% [Alien pure view (erlang) | 97 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_tmpl_subst/3, xa_air_rt_tmpl_s1/3, xa_air_rt_tmpl_s2/4, xa_air_rt_tmpl_s3/5, xa_air_rt_tmpl_s4/6, xa_air_rt_w1d_byte_strs_rev/2, xa_air_rt_w1d_u32s_to_le_rev/2, xa_air_rt_w1d_u32s_to_le/1, xa_air_rt_w1d_crc32c_s8_bytes/0, xa_air_rt_w1d_mask8_bytes/0, xa_air_rt_w1d_u32s_to_u64_le_rev/2, xa_air_rt_w1d_u32s_to_u64_le/1, xa_air_rt_w1d_sha_round_form/3, xa_air_rt_w1d_sha_rounds_loop/5, xa_air_rt_w1d_sha256_block_routine/0, xa_air_rt_w1d_lut256_rev/3, xa_air_rt_w1d_splats32_rev/2, xa_air_rt_w1d_hmask_rev/2, xa_air_rt_w1d_rep_rev/3, xa_air_rt_w1d_concat/1, xa_air_rt_w1d_concat_rev/2, xa_air_rt_w1d_data/0, xa_air_rt_w1d_helper_routines/0, xa_air_rt_w1d_helper_routines_lazy/0, xa_air_rt_w1d_x64_ew_routine/11, xa_air_rt_w1d_x64_subst_off/2, xa_air_rt_w1d_x64_subst_sym/3, xa_air_rt_w1d_x64_subst_sym_list/3, xa_air_rt_w1d_x64_subst_walk/3, xa_air_rt_w1d_x64_ew_expand_one/1, xa_air_rt_w1d_x64_ew_routines/0, xa_air_rt_w1d_x64_ew_routines_lazy/0, xa_air_rt_w1d_a64_shared/0, xa_air_rt_w1d_share_x64_arms/3, xa_air_rt_w1d_name_count/3, xa_air_rt_w1d_all_once_p/2, xa_air_rt_w1d_has_arm_p/2, xa_air_rt_w1d_add_a64_arm/1, xa_air_rt_w1d_x64_simd_routines/0, xa_air_rt_w1d_x64_simd_routines_lazy/0, xa_air_rt_w1d_routines/0, xa_air_rt_w1d_routines_lazy/0]).

%% Look up `key` in parallel lists `keys`/`vals`, returning `(t . val)` or `nil`.
% local
xa_air_rt_tmpl_lookup(Key, Keys, Vals) ->
    case ((Keys =:= nil orelse Keys =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
        true -> nil;
        false -> case (al_car(Keys) =:= Key) of
            true -> al_cons(true, al_car(Vals));
            false -> xa_air_rt_tmpl_lookup(Key, al_cdr(Keys), al_cdr(Vals))
        end
    end.

%% Prepend reversed elements of `xs` onto `acc`.
% local
xa_air_rt_tmpl_rev_push(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_air_rt_tmpl_rev_push(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Explicit-stack tail-recursive walker for `xa-air-rt-tmpl-subst`.
%% `mode == 0`: walk list spine `xs`, accumulating reversed results in `acc`.
%% `mode == 1`: resume parent frame on `stk` with completed child value `xs`.
% local
xa_air_rt_tmpl_subst_loop(Mode, Xs, Keys, Vals, Acc, Stk) ->
    case (Mode =:= 1) of
        true ->
            case (Stk =:= nil orelse Stk =:= []) of
                true -> Xs;
                false ->
                    Fr = al_car(Stk),
                    xa_air_rt_tmpl_subst_loop(0, al_car(Fr), Keys, Vals, al_cons(Xs, al_cdr(Fr)), al_cdr(Stk))
            end;
        false ->
            case (Xs =:= nil orelse Xs =:= []) of
                true -> xa_air_rt_tmpl_subst_loop(1, lists:reverse(Acc), Keys, Vals, nil, Stk);
                false -> case (not (is_list(Xs) andalso Xs =/= [])) of
                    true -> Hit = case is_atom(Xs) of
                        true -> xa_air_rt_tmpl_lookup(Xs, Keys, Vals);
                        false -> nil
                    end,
                    Tail = case (Hit =:= nil orelse Hit =:= []) of
                        true -> Xs;
                        false -> al_cdr(Hit)
                    end,
                    xa_air_rt_tmpl_subst_loop(1, xa_air_rt_tmpl_rev_push(Acc, Tail), Keys, Vals, nil, Stk);
                    false -> H = al_car(Xs),
                    Tl = al_cdr(Xs),
                    case ((is_list(H) andalso H =/= []) andalso
                        (al_car(H) =:= '$@') andalso
                        al_pairp(al_cdr(H)) andalso
                        al_null(al_cdr(al_cdr(H)))) of
                        true -> Hit_1 = xa_air_rt_tmpl_lookup(al_car(al_cdr(H)), Keys, Vals),
                        case (Hit_1 =:= nil orelse Hit_1 =:= []) of
                            true -> xa_air_rt_tmpl_subst_loop(0, Tl, Keys, Vals, al_cons(H, Acc), Stk);
                            false -> xa_air_rt_tmpl_subst_loop(0, Tl, Keys, Vals, xa_air_rt_tmpl_rev_push(al_cdr(Hit_1), Acc), Stk)
                        end;
                        false -> case (is_list(H) andalso H =/= []) of
                            true -> xa_air_rt_tmpl_subst_loop(0, H, Keys, Vals, nil, al_cons(al_cons(Tl, Acc), Stk));
                            false -> case is_atom(H) of
                                true -> Hit_2 = xa_air_rt_tmpl_lookup(H, Keys, Vals),
                                xa_air_rt_tmpl_subst_loop(
                                    0,
                                    Tl,
                                    Keys,
                                    Vals,
                                    al_cons(case (Hit_2 =:= nil orelse Hit_2 =:= []) of
                                        true -> H;
                                        false -> al_cdr(Hit_2)
                                    end, Acc),
                                    Stk
                                );
                                false -> xa_air_rt_tmpl_subst_loop(0, Tl, Keys, Vals, al_cons(H, Acc), Stk)
                            end
                        end
                    end
                end
            end
    end.

%% Instantiate static quoted S-expression template `tmpl` by replacing symbols in `keys` with corresponding
%% values in `vals` and splicing lists at `($@ key)` markers.
xa_air_rt_tmpl_subst(Tmpl, Keys, Vals) ->
    case (is_list(Tmpl) andalso Tmpl =/= []) of
        true -> xa_air_rt_tmpl_subst_loop(0, Tmpl, Keys, Vals, nil, nil);
        false -> case is_atom(Tmpl) of
            true -> Hit = xa_air_rt_tmpl_lookup(Tmpl, Keys, Vals),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> Tmpl;
                false -> al_cdr(Hit)
            end;
            false -> Tmpl
        end
    end.

%% Direct 1-hole template substitution avoiding `(list ...)` allocation at the call site.
xa_air_rt_tmpl_s1(Tmpl, K0, V0) ->
    xa_air_rt_tmpl_subst(Tmpl, [K0], [V0]).

%% Direct 2-hole template substitution avoiding `(list ...)` allocation at the call site.
xa_air_rt_tmpl_s2(Tmpl, Keys, V0, V1) ->
    xa_air_rt_tmpl_subst(Tmpl, Keys, [V0, V1]).

%% Direct 3-hole template substitution avoiding `(list ...)` allocation at the call site.
xa_air_rt_tmpl_s3(Tmpl, Keys, V0, V1, V2) ->
    xa_air_rt_tmpl_subst(Tmpl, Keys, [V0, V1, V2]).

%% Direct 4-hole template substitution avoiding `(list ...)` allocation at the call site.
xa_air_rt_tmpl_s4(Tmpl, Keys, V0, V1, V2, V3) ->
    xa_air_rt_tmpl_subst(Tmpl, Keys, [V0, V1, V2, V3]).

%% Builds the raw byte table of 256 pre-allocated 1-byte Alien string heap objects (255..0)
%% so rt_d_byte_strs serves zero-allocation single-byte strings for byte and slice indexing.
xa_air_rt_w1d_byte_strs_rev(B, Acc) ->
    case (B < 0) of
        true -> Acc;
        false ->
            xa_air_rt_w1d_byte_strs_rev(
                (B - 1),
                [16 | al_cons(24, xa_air_rt_w1d_rep_rev(
                    0,
                    6,
                    al_cons(1, xa_air_rt_w1d_rep_rev(0, 7, al_cons(B, xa_air_rt_w1d_rep_rev(0, 7, Acc))))
                ))]
            )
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
            xa_air_rt_w1d_u32s_to_le_rev(al_cdr(Xs), [B3 | [B2 | [B1 | al_cons(B0, Acc)]]])
    end.

%% Serializes a list of 32-bit unsigned constants (SHA-256 H0 and K) to little-endian raw data bytes.
xa_air_rt_w1d_u32s_to_le(Xs) ->
    lists:reverse(xa_air_rt_w1d_u32s_to_le_rev(Xs, nil)).

%% Single bit-loop computing one entry of the Castagnoli CRC32C (0x82F63B78) lookup table.
% local
xa_air_rt_w1d_crc32c_bits(C, K) ->
    case (K =< 0) of
        true -> C;
        false ->
            xa_air_rt_w1d_crc32c_bits(
                case ((C band 1) =:= 1) of
                    true -> ((C bsr 1) bxor 2197175160);
                    false -> (C bsr 1)
                end,
                al_wrap((K - 1))
            )
    end.

%% Builds the base 256-entry Castagnoli CRC32C table T0 in a fresh mutable i64-vec.
% local
xa_air_rt_w1d_crc32c_t0(I, V) ->
    case (I >= 256) of
        true -> V;
        false -> xa_air_rt_w1d_crc32c_t0(al_wrap((I + 1)), i64_vec_set(V, I, xa_air_rt_w1d_crc32c_bits(I, 8)))
    end.

%% Derives slicing-by-8 table T_k from T0 and T_{k-1}.
% local
xa_air_rt_w1d_crc32c_next(T0, Prev, I, Out) ->
    case (I >= 256) of
        true -> Out;
        false ->
            P = al_at(Prev, I),
            Nx = (al_at(T0, (P band 255)) bxor (P bsr 8)),
            xa_air_rt_w1d_crc32c_next(T0, Prev, al_wrap((I + 1)), i64_vec_set(Out, I, Nx))
    end.

%% Appends 256 u32 entries of one CRC32C table in little-endian order onto reversed byte list acc.
% local
xa_air_rt_w1d_crc32c_ser(Tbl, I, Acc) ->
    case (I >= 256) of
        true -> Acc;
        false ->
            W = al_at(Tbl, I),
            B0 = (W band 255),
            B1 = ((W bsr 8) band 255),
            B2 = ((W bsr 16) band 255),
            B3 = ((W bsr 24) band 255),
            xa_air_rt_w1d_crc32c_ser(Tbl, al_wrap((I + 1)), [B3 | [B2 | [B1 | al_cons(B0, Acc)]]])
    end.

%% Builds all 8 slicing-by-8 Castagnoli CRC32C tables (T0..T7, 8192 bytes) for static .rodata.
% local
xa_air_rt_w1d_crc32c_s8_loop(T0, Cur, K, Acc) ->
    Acc1 = xa_air_rt_w1d_crc32c_ser(Cur, 0, Acc),
    case (K >= 7) of
        true -> lists:reverse(Acc1);
        false ->
            Nxt = xa_air_rt_w1d_crc32c_next(T0, Cur, 0, al_vec(lists:duplicate(256, 0))),
            xa_air_rt_w1d_crc32c_s8_loop(T0, Nxt, al_wrap((K + 1)), Acc1)
    end.

%% Returns the 8192-byte little-endian slicing-by-8 Castagnoli CRC32C table (T0..T7).
xa_air_rt_w1d_crc32c_s8_bytes() ->
    T0 = xa_air_rt_w1d_crc32c_t0(0, al_vec(lists:duplicate(256, 0))),
    xa_air_rt_w1d_crc32c_s8_loop(T0, T0, 0, nil).

%% Builds one 8-byte row of rt_d_mask8_idx for 8-bit mask m: set bit positions 0..7 packed first, padded with 0.
% local
xa_air_rt_w1d_mask8_row(M, Bit, Cnt, Acc) ->
    case (Bit >= 8) of
        true -> xa_air_rt_w1d_mask8_pad(Cnt, Acc);
        false -> case (not (((M bsr (Bit band 63)) band 1) =:= 0)) of
            true -> xa_air_rt_w1d_mask8_row(M, al_wrap((Bit + 1)), al_wrap((Cnt + 1)), al_cons(Bit, Acc));
            false -> xa_air_rt_w1d_mask8_row(M, al_wrap((Bit + 1)), Cnt, Acc)
        end
    end.

%% Pads a reversed mask8 row to 8 bytes with trailing 0s.
% local
xa_air_rt_w1d_mask8_pad(Cnt, Acc) ->
    case (Cnt >= 8) of
        true -> Acc;
        false -> xa_air_rt_w1d_mask8_pad(al_wrap((Cnt + 1)), al_cons(0, Acc))
    end.

%% Builds the 2048-byte static LUT rt_d_mask8_idx (256 x 8 bytes) for branchless AVX2 mask unpacking.
% local
xa_air_rt_w1d_mask8_bytes_loop(M, Acc) ->
    case (M >= 256) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_w1d_mask8_bytes_loop(al_wrap((M + 1)), xa_air_rt_w1d_mask8_row(M, 0, 0, Acc))
    end.

%% Returns the 2048-byte static LUT rt_d_mask8_idx mapping each 8-bit mask to 8 packed lane indices.
xa_air_rt_w1d_mask8_bytes() ->
    xa_air_rt_w1d_mask8_bytes_loop(0, nil).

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
                [0 | [0 | [0 | [0 | [B3 | [B2 | [B1 | al_cons(B0, Acc)]]]]]]]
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
            xa_air_rt_tmpl_subst(
                [
                    [x15, i64, [zext, i64, [load, i32, wp, '$x0']]],
                    [x2, i64, [zext, i64, [load, i32, wp, '$x1']]],
                    [
                        w0,
                        i64,
                        [
                            '+',
                            [zext, i64, [load, i32, wp, '$x2']],
                            ['xor', [rotr32, x15, 7], [rotr32, x15, 18], [shr, x15, 3]],
                            [zext, i64, [load, i32, wp, '$x3']],
                            ['xor', [rotr32, x2, 17], [rotr32, x2, 19], [shr, x2, 10]]
                        ]
                    ],
                    [t1, i64, ['+', '$x4', ['xor', [rotr32, '$x5', 6], [rotr32, '$x5', 11], [rotr32, '$x5', 25]]]]
                ],
                ['$x0', '$x1', '$x2', '$x3', '$x4', '$x5'],
                [M15, M2, M16, M7, Vh, Ve]
            );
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
            xa_air_rt_tmpl_s3(
                [
                    [w0, i64, '$x0'],
                    [t1, i64, ['+', '$x1', ['xor', [rotr32, '$x2', 6], [rotr32, '$x2', 11], [rotr32, '$x2', 25]]]]
                ],
                ['$x0', '$x1', '$x2'],
                Wexpr,
                Vh,
                Ve
            )
    end,
    xa_air_rt_tmpl_subst(
        [
            'let*',
            '$x0',
            [store, i32, wp, '$x1', [trunc, i32, w0]],
            ['set!', t1, ['+', t1, ['xor', '$x2', ['and', '$x3', ['xor', '$x4', '$x2']]]]],
            ['set!', t1, ['+', t1, [load, i64, kptr, '$x5'], w0]],
            ['set!', '$x6', ['+', '$x6', t1]],
            ['set!', t1, ['+', t1, ['xor', [rotr32, '$x7', 2], [rotr32, '$x7', 13], [rotr32, '$x7', 22]]]],
            ['set!', '$x8', ['+', t1, ['or', ['and', '$x7', '$x9'], ['and', '$x10', ['or', '$x7', '$x9']]]]]
        ],
        ['$x0', '$x1', '$x2', '$x3', '$x4', '$x5', '$x6', '$x7', '$x8', '$x9', '$x10'],
        [Wbind, (Idx * 4), Vg, Ve, Vf, Koff, Vd, Va, Vh, Vb, Vc]
    ).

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
            xa_air_rt_w1d_sha_rounds_loop((Idx + 1), N, IsSched, Nst, al_cons(Frm, Acc))
    end.

%% Constructs the noguard multi-block rt_w1d_sha256_blocks_scalar(st, blk, nblks) routine with 8x-unrolled
%% 64-round compression over a stack-allocated 264-byte message schedule scratch buffer wiped once on exit.
xa_air_rt_w1d_sha256_block_routine() ->
    Stvars = [a, b, c, d, e, f, g, h],
    Stvars4 = [e, f, g, h, a, b, c, d],
    R03 = xa_air_rt_w1d_sha_rounds_loop(0, 4, nil, Stvars, nil),
    R47 = xa_air_rt_w1d_sha_rounds_loop(0, 4, nil, Stvars4, nil),
    RSched8 = xa_air_rt_w1d_sha_rounds_loop(0, 8, true, Stvars, nil),
    xa_air_rt_tmpl_s3(
        [
            routine,
            "rt_w1d_sha256_blocks_scalar",
            [[st, ptr], [blk, i64], [nblks, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['if', ['<=', nblks, 0], [ret]],
            [
                'let',
                [
                    [wbuf, ptr, [alloca, 256]],
                    [stslot, ptr, [alloca, 8]],
                    [bp, ptr, ['i64->ptr', blk]],
                    [nrem, i64, nblks]
                ],
                [store, i64, stslot, 0, ['ptr->i64', st]],
                [
                    while,
                    ['>', nrem, 0],
                    [
                        'let*',
                        [
                            [stp0, ptr, ['i64->ptr', [load, i64, stslot, 0]]],
                            [kptr, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_sha_k64"]]]],
                            [wp, ptr, wbuf],
                            [a, i64, [zext, i64, [load, i32, stp0, 0]]],
                            [b, i64, [zext, i64, [load, i32, stp0, 4]]],
                            [c, i64, [zext, i64, [load, i32, stp0, 8]]],
                            [d, i64, [zext, i64, [load, i32, stp0, 12]]],
                            [e, i64, [zext, i64, [load, i32, stp0, 16]]],
                            [f, i64, [zext, i64, [load, i32, stp0, 20]]],
                            [g, i64, [zext, i64, [load, i32, stp0, 24]]],
                            [h, i64, [zext, i64, [load, i32, stp0, 28]]],
                            [woff, i64, 0]
                        ],
                        [
                            progn,
                            [
                                while,
                                ['<', woff, 64],
                                [
                                    progn,
                                    ['set!', wp, ['ptr+', wbuf, woff]],
                                    ['let' | '$x0'],
                                    ['set!', wp, ['ptr+', wbuf, ['+', woff, 16]]],
                                    ['set!', kptr, ['ptr+', kptr, 32]],
                                    ['let' | '$x1'],
                                    ['set!', bp, ['ptr+', bp, 32]],
                                    ['set!', kptr, ['ptr+', kptr, 32]],
                                    ['set!', woff, ['+', woff, 32]]
                                ]
                            ],
                            ['set!', woff, 64],
                            [
                                while,
                                ['<', woff, 256],
                                [
                                    progn,
                                    ['set!', wp, ['ptr+', wbuf, woff]],
                                    ['$@', '$x2'],
                                    ['set!', kptr, ['ptr+', kptr, 64]],
                                    ['set!', woff, ['+', woff, 32]]
                                ]
                            ],
                            [
                                'let',
                                [[stp, ptr, ['i64->ptr', [load, i64, stslot, 0]]]],
                                [store, i32, stp, 0, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 0]], a]]],
                                [store, i32, stp, 4, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 4]], b]]],
                                [store, i32, stp, 8, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 8]], c]]],
                                [store, i32, stp, 12, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 12]], d]]],
                                [store, i32, stp, 16, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 16]], e]]],
                                [store, i32, stp, 20, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 20]], f]]],
                                [store, i32, stp, 24, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 24]], g]]],
                                [store, i32, stp, 28, [trunc, i32, ['+', [zext, i64, [load, i32, stp, 28]], h]]]
                            ],
                            ['set!', nrem, ['-', nrem, 1]]
                        ]
                    ]
                ],
                [
                    'let',
                    [[wbase, i64, ['ptr->i64', wbuf]], [wi, i64, 0]],
                    [
                        while,
                        ['<', wi, 256],
                        ['store-rel', i64, ['i64->ptr', ['+', wbase, wi]], 0, 0],
                        ['set!', wi, ['+', wi, 8]]
                    ]
                ],
                [fence]
            ]
        ],
        ['$x0', '$x1', '$x2'],
        al_cons([[q01, i64, [bswap64, [load, i64, bp, 0]]], [q23, i64, [bswap64, [load, i64, bp, 8]]]], R03),
        al_cons([[q01, i64, [bswap64, [load, i64, bp, 16]]], [q23, i64, [bswap64, [load, i64, bp, 24]]]], R47),
        RSched8
    ).

%% Builds a 256-byte 0/1 classification LUT (whitespace or S-exp delimiters) in reverse countdown order.
xa_air_rt_w1d_lut256_rev(I, Vals, Acc) ->
    case (I < 0) of
        true -> Acc;
        false ->
            V = case al_truthy(xa_air_dual_str_mem_p(I, Vals)) of
                true -> 1;
                false -> 0
            end,
            xa_air_rt_w1d_lut256_rev((I - 1), Vals, al_cons(V, Acc))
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
            W = (4294967296 - al_wrap((1 bsl (K band 63)))),
            B0 = (W band 255),
            B1 = ((W bsr 8) band 255),
            B2 = ((W bsr 16) band 255),
            B3 = ((W bsr 24) band 255),
            xa_air_rt_w1d_hmask_rev((K - 1), [B0 | [B1 | [B2 | [B3 | [0 | [0 | [0 | al_cons(0, Acc)]]]]]]])
    end.

%% Prepends n copies of byte b onto acc.
xa_air_rt_w1d_rep_rev(B, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_air_rt_w1d_rep_rev(B, (N - 1), al_cons(B, Acc))
    end.

%% Concatenates a list of routine-form lists in order; every shard aggregator uses it to splice its
%% per-part `def-` helpers back into one bundle `equal` to the original single quoted list.
xa_air_rt_w1d_concat(Parts) ->
    xa_air_rt_w1d_concat_rev(lists:reverse(Parts), nil).

%% Tail-recursive worker for xa-air-rt-w1d-concat: prepends each part, last to first, onto acc.
xa_air_rt_w1d_concat_rev(Rparts, Acc) ->
    case (Rparts =:= nil orelse Rparts =:= []) of
        true -> Acc;
        false -> xa_air_rt_w1d_concat_rev(al_cdr(Rparts), xa_append_fast(al_car(Rparts), Acc))
    end.

%% Exports Wave 1 Data static (data ...) forms: canonical empty HAMT map, 256 single-byte strings,
%% SHA-256 H0/K tables, scanner LUTs, and data-structure error/formatting strings.
xa_air_rt_w1d_data() ->
    ShaKVals = [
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
    ],
    RawTables = xa_air_rt_tmpl_subst(
        [
            [
                data,
                "rt_d_empty_map_raw",
                "raw",
                [168, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0]
            ],
            [data, "rt_d_byte_strs", "raw", '$x0'],
            [data, "rt_d_sha_h0", "raw", '$x1'],
            [data, "rt_d_sha_k", "raw", '$x2'],
            [data, "rt_d_sha_k64", "raw", '$x3'],
            [data, "rt_d_lut_ws", "raw", '$x4'],
            [data, "rt_d_lut_delim", "raw", '$x5'],
            [data, "rt_d_simd_ws", "raw", '$x6'],
            [data, "rt_d_simd_hmask", "raw", '$x7'],
            [data, "rt_d_simd_atom_k", "raw", '$x8'],
            [data, "rt_d_bit32", "raw", '$x9'],
            [data, "rt_d_hmac_consts", "raw", '$x10'],
            [data, "rt_d_crc32c_s8", "raw", '$x11'],
            [data, "rt_d_mask8_idx", "raw", '$x12']
        ],
        ['$x0', '$x1', '$x2', '$x3', '$x4', '$x5', '$x6', '$x7', '$x8', '$x9', '$x10', '$x11', '$x12'],
        [
            xa_air_rt_w1d_byte_strs_rev(255, nil),
            xa_air_rt_w1d_u32s_to_le([1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225]),
            xa_air_rt_w1d_u32s_to_le(ShaKVals),
            xa_air_rt_w1d_u32s_to_u64_le(ShaKVals),
            xa_air_rt_w1d_lut256_rev(255, [9, 10, 13, 32], nil),
            xa_air_rt_w1d_lut256_rev(255, [9, 10, 13, 32, 34, 39, 40, 41, 44, 59, 96], nil),
            xa_air_rt_w1d_splats32_rev(lists:reverse([9, 10, 13, 32]), nil),
            xa_air_rt_w1d_hmask_rev(32, nil),
            xa_air_rt_w1d_splats32_rev(lists:reverse([211, 59, 96]), nil),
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
            ),
            xa_air_rt_w1d_rep_rev(
                54,
                16,
                xa_air_rt_w1d_rep_rev(92, 16, al_cons(128, xa_air_rt_w1d_rep_rev(0, 29, [3, 0])))
            ),
            xa_air_rt_w1d_crc32c_s8_bytes(),
            xa_air_rt_w1d_mask8_bytes()
        ]
    ),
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
        [data, "rt_d_msg_map_odd", "string", "map expects even number of key/value arguments\n"],
        [data, "rt_d_fmt_map_pfx", "string", "#<map:"],
        [data, "rt_d_fmt_pid_pfx", "string", "#<pid:"],
        [data, "rt_d_fmt_fut", "string", "#<future>"],
        [data, "rt_d_fmt_f64v_pfx", "string", "#<f64-vec:"],
        [data, "rt_d_fmt_i64v_pfx", "string", "#<i64-vec:"],
        [data, "rt_d_fmt_f32v_pfx", "string", "#<f32-vec:"],
        [data, "rt_d_fmt_i32v_pfx", "string", "#<i32-vec:"],
        [data, "rt_d_fmt_u8v_pfx", "string", "#<u8-vec:"],
        [data, "rt_d_fmt_eb_pfx", "string", "#<ext-bytes len="],
        [data, "rt_d_fmt_mb", "string", "#<mut-bytes>"],
        [data, "rt_d_msg_eb_nothash", "string", "ext-bytes: not-hashable\n"],
        [data, "rt_d_ef_strbuf", "string", "strbuf: expected builder, got "],
        [data, "rt_d_fmt_gt", "string", ">"],
        [data, "rt_d_fmt_squote", "string", "'"],
        [data, "rt_d_fmt_dotch", "string", "."],
        [data, "rt_d_fmt_bar", "string", "|"],
        [data, "rt_d_fmt_esc_nl", "string", "\\n"],
        [data, "rt_d_fmt_esc_tab", "string", "\\t"],
        [data, "rt_d_fmt_esc_cr", "string", "\\r"],
        [data, "rt_d_w1d_io", "string", "File I/O error\n"]
    ],
    xa_air_rt_w1d_concat(
        [
            RawTables,
            Strs,
            xa_air_rt_w1d_html_data(),
            xa_air_rt_w1d_aead_data(),
            xa_air_rt_w1d_blake2b_data(),
            xa_air_rt_w1d_sha1_data(),
            xa_air_rt_w1d_hmac_data(),
            xa_air_rt_w1d_modexp_data(),
            xa_air_rt_w1d_siv_data()
        ]
    ).

%% Table-driven builder for Group A error traps and val-returning noreturn error trampolines.
% local
xa_air_rt_w1d_err_build_loop(Specs, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Sp = al_car(Specs),
            Tag = al_nth(0, Sp),
            Form = case (Tag =:= fatal) of
                true -> xa_air_rt_tmpl_s2(
                    [
                        routine,
                        '$x0',
                        nil,
                        '->',
                        nil,
                        [attrs, noguard, noreturn],
                        [tailcall, "rt_fatal_str", [data, '$x1']]
                    ],
                    ['$x0', '$x1'],
                    al_nth(1, Sp),
                    al_nth(2, Sp)
                );
                false -> case (Tag =:= expects) of
                    true -> xa_air_rt_tmpl_s2(
                        [
                            routine,
                            '$x0',
                            [[w, i64]],
                            '->',
                            nil,
                            [attrs, noreturn],
                            [tailcall, "rt_err_expects", [data, '$x1'], w]
                        ],
                        ['$x0', '$x1'],
                        al_nth(1, Sp),
                        al_nth(2, Sp)
                    );
                    false -> case (Tag =:= val) of
                        true -> xa_air_rt_tmpl_s3(
                            [
                                routine,
                                '$x0',
                                '$x1',
                                '->',
                                [val],
                                [attrs, noguard, noreturn],
                                ['call-void' | '$x2'],
                                [ret, [nil]]
                            ],
                            ['$x0', '$x1', '$x2'],
                            al_nth(1, Sp),
                            al_nth(2, Sp),
                            al_cons(al_nth(3, Sp), al_nth(4, Sp))
                        );
                        false -> al_nth(1, Sp)
                    end
                end
            end,
            xa_air_rt_w1d_err_build_loop(al_cdr(Specs), al_cons(Form, Acc))
    end.

%% Part 1 of the Group A helper routine bundle: error traps and val-returning noreturn error trampolines (30 routines).
% local
xa_air_rt_w1d_helper_part_01() ->
    xa_air_rt_w1d_err_build_loop(
        [
            [fatal, "rt_err_not_map", "rt_d_msg_not_map"],
            [fatal, "rt_err_not_slice", "rt_d_msg_not_slice"],
            [fatal, "rt_err_depth", "rt_d_msg_depth"],
            [fatal, "rt_err_i32_rng", "rt_d_msg_i32_rng"],
            [fatal, "rt_err_u8_rng", "rt_d_msg_u8_rng"],
            [
                raw,
                [
                    routine,
                    "rt_err_vsz",
                    [[mx, i64]],
                    '->',
                    nil,
                    [attrs, noguard, noreturn],
                    ['call-void', "rt_restore_heap_regs"],
                    ['if', ['==', mx, 33554432], [tailcall, "rt_fatal_str", [data, "rt_d_ef_vsz_33m"]]],
                    ['if', ['==', mx, 134217724], [tailcall, "rt_fatal_str", [data, "rt_d_ef_vsz_134m"]]],
                    ['if', ['==', mx, 268435456], [tailcall, "rt_fatal_str", [data, "rt_d_ef_vsz_268m"]]],
                    [tailcall, "rt_prim_oob"]
                ]
            ],
            [expects, "rt_err_not_f64", "rt_d_ef_f64"],
            [expects, "rt_err_not_i64v", "rt_d_ef_i64v"],
            [expects, "rt_err_not_f64v", "rt_d_ef_f64v"],
            [expects, "rt_err_not_f32v", "rt_d_ef_f32v"],
            [expects, "rt_err_not_i32v", "rt_d_ef_i32v"],
            [expects, "rt_err_not_u8v", "rt_d_ef_u8v"],
            [fatal, "rt_err_f32add_len", "rt_d_msg_f32add_len"],
            [fatal, "rt_err_i32add_len", "rt_d_msg_i32add_len"],
            [fatal, "rt_err_nul", "rt_d_msg_nul"],
            [fatal, "rt_err_io", "rt_d_w1d_io"],
            [val, "rt_w1d_err_not_map_val", nil, "rt_err_not_map", nil],
            [val, "rt_w1d_err_not_slice_val", nil, "rt_err_not_slice", nil],
            [val, "rt_w1d_err_not_str_val", nil, "rt_err_not_str", nil],
            [val, "rt_w1d_err_not_num_val", nil, "rt_err_not_num", nil],
            [val, "rt_w1d_err_not_i64v_val", [[w, i64]], "rt_err_not_i64v", [w]],
            [val, "rt_w1d_err_not_f64v_val", [[w, i64]], "rt_err_not_f64v", [w]],
            [val, "rt_w1d_err_not_f32v_val", [[w, i64]], "rt_err_not_f32v", [w]],
            [val, "rt_w1d_err_not_i32v_val", [[w, i64]], "rt_err_not_i32v", [w]],
            [val, "rt_w1d_err_not_u8v_val", [[w, i64]], "rt_err_not_u8v", [w]],
            [val, "rt_w1d_err_i32_rng_val", nil, "rt_err_i32_rng", nil],
            [val, "rt_w1d_err_u8_rng_val", nil, "rt_err_u8_rng", nil],
            [val, "rt_w1d_err_len_type_val", [[v, val]], "rt_err_len_type", [v]],
            [val, "rt_w1d_err_expects_val", [[pfx, val], [w, i64]], "rt_err_expects", [pfx, w]],
            [val, "rt_w1d_err_vsz_val", [[mx, i64]], "rt_err_vsz", [mx]]
        ],
        nil
    ).

%% Builds a range-checked integer lane unboxing routine (`rt_w1d_val_to_i32` / `rt_w1d_val_to_u8`).
% local
xa_air_rt_w1d_val_to_rng_routine(Rname, Err, Lo, Hi) ->
    xa_air_rt_tmpl_s4(
        [
            routine,
            '$x0',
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
                        ['if', ['==', ['and', w, 7], 6], ['call-void', '$x1'], ['call-void', "rt_err_not_num"]],
                        [ret, 0]
                    ]
                ],
                [
                    'let',
                    [[v, i64, [sar, w, 3]]],
                    ['if', ['or', ['<', v, '$x2'], ['>', v, '$x3']], [progn, ['call-void', '$x1'], [ret, 0]]],
                    [ret, v]
                ]
            ]
        ],
        ['$x0', '$x1', '$x2', '$x3'],
        Rname,
        Err,
        Lo,
        Hi
    ).

%% Builds the shared exact single-rounding RNE BigInt -> IEEE float bit extraction block for f64 and f32.
% local
xa_air_rt_w1d_big_norm_rne(ObjExpr, Zret, RemSym, Msh, Rmask, Rsh, Smask, Csh, Bias, Emax, Infb, Esh, Mmask, NegForm, RetForm) ->
    xa_air_rt_tmpl_subst(
        [
            'let*',
            [
                [obj, i64, '$x0'],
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
            ['if', ['<=', nl, 0], '$x1'],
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
                        [mant, i64, [shr, norm64, '$x2']],
                        ['$x3', i64, ['and', norm64, '$x4']],
                        [rnd, i64, [shr, '$x3', '$x5']],
                        [stk, i64, ['or', ['and', '$x3', '$x6'], ['or', rem_lo32, sticky]]]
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
                                    ['!=', [shr, mant, '$x7'], 0],
                                    [progn, ['set!', mant, [shr, mant, 1]], ['set!', exp, ['+', exp, 1]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [bexp, i64, ['+', exp, '$x8']],
                            [
                                fbits,
                                i64,
                                ['if', ['>=', bexp, '$x9'], '$x10', ['or', [shl, bexp, '$x11'], ['and', mant, '$x12']]]
                            ]
                        ],
                        ['if', ['<', sign, 0], '$x13'],
                        '$x14'
                    ]
                ]
            ]
        ],
        [
            '$x0',
            '$x1',
            '$x2',
            '$x3',
            '$x4',
            '$x5',
            '$x6',
            '$x7',
            '$x8',
            '$x9',
            '$x10',
            '$x11',
            '$x12',
            '$x13',
            '$x14'
        ],
        [ObjExpr, Zret, Msh, RemSym, Rmask, Rsh, Smask, Csh, Bias, Emax, Infb, Esh, Mmask, NegForm, RetForm]
    ).

%% Part 2 of the Group A helper routine bundle: sandbox charge, writability, BigInt/numeric conversions (10 routines).
% local
xa_air_rt_w1d_helper_part_02() ->
    [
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
            i64,
            [
                '$x8',
                [
                    ns,
                    ['tc-load', 'nursery-start'],
                    ab,
                    ['tc-load', 'arena-base'],
                    lo,
                    ['if', ['u<', ns, ab], ab, ns],
                    ne,
                    ['tc-load', 'nursery-end']
                ],
                [ret, ['if', ['and', ['u>=', obj, lo], ['u<', obj, ne]], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_w1d_vec_writable",
            [[obj, i64]],
            i64,
            [
                '$x8',
                [
                    ns,
                    ['tc-load', 'nursery-start'],
                    ab,
                    ['tc-load', 'arena-base'],
                    lo,
                    ['if', ['u<', ns, ab], ab, ns],
                    ne,
                    ['tc-load', 'nursery-end']
                ],
                ['if', ['and', ['u>=', obj, lo], ['u<', obj, ne]], [ret, 1]],
                ['if', ['or', ['!=', ab, 0], ['!=', ['tc-load', 'arena-depth'], 0]], [ret, 0]],
                [
                    'let',
                    [[sb, i64, ['tc-load', sandbox]]],
                    ['if', ['and', ['!=', sb, 0], ['!=', sb, 3]], [ret, 0]],
                    [
                        'if',
                        ['and', ['u>=', obj, ['tc-load', 'old-start']], ['u<', obj, ['tc-load', 'old-bump']]],
                        [ret, 1]
                    ],
                    ['if', ['!=', ['and', obj, 4095], 16], [ret, 0]],
                    [
                        'let',
                        [[hdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                        [
                            ret,
                            [
                                'if',
                                [
                                    'and',
                                    ['!=', ['and', hdr, 4], 0],
                                    ['==', ['load-acq', i64, ['i64->ptr', obj], -8], 1],
                                    ['==', ['$x6', ['+', obj, [shr, hdr, 8]], 0], 0]
                                ],
                                1,
                                0
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_alloc_big2",
            [['$x7', sign, lo]],
            '->',
            [val],
            [
                'let*',
                [[p, i64, [call, "rt_alloc", 32]], [pp, ptr, ['i64->ptr', p]]],
                ['$x3', pp, 0, 8240, 8, sign, 16, 2],
                [store, i32, pp, 24, [trunc, i32, lo]],
                [store, i32, pp, 28, [trunc, i32, [shr, lo, 32]]],
                [ret, ['i64->val', ['or', p, 6]]]
            ]
        ],
        [
            routine,
            "rt_w1d_u64_to_val",
            [[u, i64]],
            val,
            ['if', ['==', [shr, u, 60], 0], [ret, ['fix-word', [shl, u, 3]]]],
            [tailcall, "rt_w1d_alloc_big2", 1, u]
        ],
        [
            routine,
            "rt_w1d_i64_to_val",
            [[x, i64]],
            val,
            ['let', [[sx, i64, [shl, x, 3]]], ['if', ['==', [sar, sx, 3], x], [ret, ['fix-word', sx]]]],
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
            [['$x7', lo, hi]],
            '->',
            [val],
            ['$x16', ['==', hi, [sar, lo, 63]], "rt_w1d_i64_to_val", lo],
            [
                '$x9',
                [sign, 1, mlo, lo, mhi, hi],
                [
                    '$x11',
                    ['<', hi, 0],
                    ['set!', sign, -1],
                    [
                        '$x9',
                        [nlo, ['xor', lo, -1], nhi, ['xor', hi, -1]],
                        ['$x10', mlo, ['+', nlo, 1], mhi, ['+', nhi, ['if', ['u<', mlo, nlo], 1, 0]]]
                    ]
                ],
                [
                    'let*',
                    [
                        [
                            '$x2',
                            nl,
                            ['$x13', mhi, 2, ['$x13', [shr, mhi, 32], 3, 4]],
                            totb,
                            ['and', ['+', 24, ['*', nl, 4], 7], -8],
                            p,
                            [call, "rt_alloc", totb]
                        ],
                        [pp, ptr, ['i64->ptr', p]]
                    ],
                    ['$x3', pp, 0, ['or', [shl, totb, 8], 48], 8, sign, 16, nl],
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
            i64,
            [
                '$x8',
                [w, ['val->i64', x], tg, ['and', w, 7]],
                ['if', ['==', tg, 0], [ret, [sar, w, 3]]],
                ['if', ['!=', tg, 6], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [
                    'let*',
                    [[op, ptr, ['i64->ptr', ['-', w, 6]]], ['$x2', sign, [load, i64, op, 8], nl, [load, i64, op, 16]]],
                    ['if', ['<=', nl, 0], [ret, 0]],
                    [
                        '$x9',
                        [mag, ['$x29', op, 24]],
                        ['$x15', ['>', nl, 1], mag, ['$x20', mag, ['$x29', op, 28], 32]],
                        [ret, ['if', ['<', sign, 0], ['-', 0, mag], mag]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_val_to_i64_slow",
            [[x, val]],
            i64,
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
            "rt_w1d_val_to_i64",
            [[x, val]],
            i64,
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['if', ['==', ['and', w, 7], 0], [ret, [sar, w, 3]]],
                [tailcall, "rt_w1d_val_to_i64_slow", ['i64->val', w]]
            ]
        ]
    ].

%% Part 3 of the Group A helper routine bundle: range-checked i32/u8 unboxers, exact f64/f32 RNE converters,
%% index bounds and u64 decimal formatter (8 routines).
% local
xa_air_rt_w1d_helper_part_03() ->
    xa_air_rt_tmpl_s4(
        [
            '$x0',
            '$x1',
            [routine, "rt_w1d_big_to_f64", [[x, val]], '->', [f64], [attrs, noguard], '$x2'],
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
                    ['if', ['==', tg, 6], '$x3'],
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
        ],
        ['$x0', '$x1', '$x2', '$x3'],
        xa_air_rt_w1d_val_to_rng_routine("rt_w1d_val_to_i32", "rt_err_i32_rng", -2147483648, 2147483647),
        xa_air_rt_w1d_val_to_rng_routine("rt_w1d_val_to_u8", "rt_err_u8_rng", 0, 255),
        xa_air_rt_w1d_big_norm_rne(
            ['-', ['val->i64', x], 6],
            [
                'let',
                [[zbits, i64, ['if', ['<', sign, 0], -9223372036854775808, 0]]],
                [ret, ['bits->f64', zbits]]
            ],
            rem11,
            11,
            2047,
            10,
            1023,
            53,
            1023,
            2047,
            9218868437227405312,
            52,
            4503599627370495,
            ['set!', fbits, ['xor', fbits, -9223372036854775808]],
            [ret, ['bits->f64', fbits]]
        ),
        xa_air_rt_w1d_big_norm_rne(
            ['-', w, 6],
            [ret, [trunc, i32, ['if', ['<', sign, 0], -2147483648, 0]]],
            rem40,
            40,
            1099511627775,
            39,
            549755813887,
            24,
            127,
            255,
            2139095040,
            23,
            8388607,
            ['set!', fbits, ['or', fbits, 2147483648]],
            [ret, [trunc, i32, fbits]]
        )
    ).

%% Table-driven builder for all 25 native wrapping 64-bit u64 ALU runtime fallback routines.
% local
xa_air_rt_w1d_u64_build_loop(Specs, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Sp = al_cdr(al_car(Specs)),
            Nm = al_nth(0, Sp),
            Kind = al_nth(1, Sp),
            BinBinds = [[ua, i64, [call, "rt_w1d_val_to_low_u64", a]], [ub, i64, [call, "rt_w1d_val_to_low_u64", b]]],
            Form = case (Kind =:= un) of
                true -> xa_air_rt_tmpl_s3(
                    [routine, '$x0', [[x, val]], '->', [val], [attrs, noguard], [tailcall, '$x1', '$x2']],
                    ['$x0', '$x1', '$x2'],
                    Nm,
                    al_nth(2, Sp),
                    al_nth(3, Sp)
                );
                false -> case (Kind =:= bin) of
                    true -> xa_air_rt_tmpl_s3(
                        [
                            routine,
                            '$x0',
                            [[a, val], [b, val]],
                            '->',
                            [val],
                            [attrs, noguard],
                            ['let*', '$x1', [tailcall, "rt_w1d_u64_to_val", ['$x2', ua, ub]]]
                        ],
                        ['$x0', '$x1', '$x2'],
                        Nm,
                        BinBinds,
                        al_nth(2, Sp)
                    );
                    false -> case (Kind =:= 'div') of
                        true -> xa_air_rt_tmpl_s3(
                            [
                                routine,
                                '$x0',
                                [[a, val], [b, val]],
                                '->',
                                [val],
                                [attrs, noguard],
                                [
                                    'let*',
                                    '$x1',
                                    ['if', ['==', ub, 0], [progn, ['call-void', "rt_div_zero"], [ret, [nil]]]],
                                    [tailcall, "rt_w1d_u64_to_val", ['$x2', ua, ub]]
                                ]
                            ],
                            ['$x0', '$x1', '$x2'],
                            Nm,
                            BinBinds,
                            al_nth(2, Sp)
                        );
                        false -> case (Kind =:= flag) of
                            true -> xa_air_rt_tmpl_s3(
                                [
                                    routine,
                                    '$x0',
                                    [[a, val], [b, val]],
                                    '->',
                                    [val],
                                    [attrs, noguard],
                                    ['let*', '$x1', [ret, ['if', '$x2', ['fix-word', 8], ['fix-word', 0]]]]
                                ],
                                ['$x0', '$x1', '$x2'],
                                Nm,
                                BinBinds,
                                al_nth(2, Sp)
                            );
                            false -> case (Kind =:= rot) of
                                true -> xa_air_rt_tmpl_s3(
                                    [
                                        routine,
                                        '$x0',
                                        [[a, val], [b, val]],
                                        '->',
                                        [val],
                                        [attrs, noguard],
                                        [
                                            'let*',
                                            [
                                                [ua, i64, [call, "rt_w1d_val_to_low_u64", a]],
                                                [k, i64, ['and', [call, "rt_w1d_val_to_low_u64", b], 63]]
                                            ],
                                            [tailcall, "rt_w1d_u64_to_val", ['or', ['$x1', ua, k], ['$x2', ua, ['-', 0, k]]]]
                                        ]
                                    ],
                                    ['$x0', '$x1', '$x2'],
                                    Nm,
                                    al_nth(2, Sp),
                                    al_nth(3, Sp)
                                );
                                false -> xa_air_rt_tmpl_s3(
                                    [
                                        routine,
                                        '$x0',
                                        [[a, val], [b, val]],
                                        '->',
                                        [val],
                                        [attrs, noguard],
                                        ['let*', '$x1', [ret, ['if', ['$x2', ua, ub], ['$alien:sym:true'], [nil]]]]
                                    ],
                                    ['$x0', '$x1', '$x2'],
                                    Nm,
                                    BinBinds,
                                    al_nth(2, Sp)
                                )
                            end
                        end
                    end
                end
            end,
            xa_air_rt_w1d_u64_build_loop(al_cdr(Specs), al_cons(Form, Acc))
    end.

%% Part 4 of the Group A helper routine bundle: all 25 wrapping 64-bit u64 ALU/compare runtime fallbacks.
% local
xa_air_rt_w1d_helper_part_04() ->
    xa_air_rt_w1d_u64_build_loop(
        [
            [routine, "rt_b_u64", un, "rt_w1d_u64_to_val", [call, "rt_w1d_val_to_low_u64", x]],
            [routine, "rt_b_u64_to_i64", un, "rt_w1d_i64_to_val", [call, "rt_w1d_val_to_low_u64", x]],
            [routine, "rt_b_u64_not", un, "rt_w1d_u64_to_val", ['xor', [call, "rt_w1d_val_to_low_u64", x], -1]],
            [routine, "rt_b_u64_bswap", un, "rt_w1d_u64_to_val", [bswap64, [call, "rt_w1d_val_to_low_u64", x]]],
            [routine, "rt_b_u64_add", bin, '+'],
            [routine, "rt_b_u64_sub", bin, '-'],
            [routine, "rt_b_u64_mul", bin, '*'],
            [routine, "rt_b_u64_mulhi", bin, umulh],
            [routine, "rt_b_u64_div", 'div', udiv],
            [routine, "rt_b_u64_rem", 'div', urem],
            [routine, "rt_b_u64_add_carry", flag, ['u<', ['+', ua, ub], ua]],
            [routine, "rt_b_u64_sub_borrow", flag, ['u<', ua, ub]],
            [routine, "rt_b_u64_and", bin, 'and'],
            [routine, "rt_b_u64_or", bin, 'or'],
            [routine, "rt_b_u64_xor", bin, 'xor'],
            [routine, "rt_b_u64_shl", bin, shl],
            [routine, "rt_b_u64_shr", bin, shr],
            [routine, "rt_b_u64_sar", bin, sar],
            [routine, "rt_b_u64_rotl", rot, shl, shr],
            [routine, "rt_b_u64_rotr", rot, shr, shl],
            [routine, "rt_b_u64_eq", cmp, '=='],
            [routine, "rt_b_u64_lt", cmp, 'u<'],
            [routine, "rt_b_u64_le", cmp, 'u<='],
            [routine, "rt_b_u64_gt", cmp, 'u>'],
            [routine, "rt_b_u64_ge", cmp, 'u>=']
        ],
        nil
    ).

%% Returns Wave 1 Data error traps, sandbox-tick/nursery checks, bounds validation,
%% and numeric/BigInt/f64/f32 value conversion helper routines.
%% Assemble helper routines with caller-supplied part-02 (eager or lazy).
% local
xa_air_rt_w1d_helper_with(P02) ->
    xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_helper_part_01(),
            P02,
            xa_air_rt_w1d_helper_part_03(),
            xa_air_rt_w1d_helper_part_04()
        ]
    ).

%% Public export assembling Wave 1 Data helper routines (eagerly expanded).
xa_air_rt_w1d_helper_routines() ->
    xa_air_rt_w1d_helper_with(xa_air_rt_w1n_expand_list(xa_air_rt_w1d_helper_part_02(), nil, xa_air_rt_w1n_stmpl(), nil)).

%% Lazy helper routines keeping compacted part-02 unexpanded until reachable.
xa_air_rt_w1d_helper_routines_lazy() ->
    xa_air_rt_w1d_helper_with(xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_helper_part_02(), w2p, nil, nil)).

%% Builds an x86-64 elementwise kernel d[i] = x[i] OP y[i] (or x[i] OP s, s broadcast from the expression `bcast` over
%% the f64 param sc) over n lanes: four W-byte vector steps per iteration, single vector steps, then scalar lanes via
%% `tail`. W = 32 (AVX/AVX2, ending in vzeroupper) or 16 (SSE2); when `ret-res` is true, carries and returns `res` for
%% frameless tail-call dispatch. The 16-byte body is also the AArch64 arm (NEON).
xa_air_rt_w1d_x64_ew_routine(Rname, Vop, Vt, W, ShGrp, ShVec, Msk, Esz, Bcast, Tail, RetRes) ->
    Step = case al_truthy(Bcast) of
        true ->
            xa_air_rt_tmpl_s2(
                [vstore, '$x0', d, off, ['$x1', [vload, '$x0', x, off], vs]],
                ['$x0', '$x1'],
                Vt,
                Vop
            );
        false ->
            xa_air_rt_tmpl_s2(
                [vstore, '$x0', d, off, ['$x1', [vload, '$x0', x, off], [vload, '$x0', y, off]]],
                ['$x0', '$x1'],
                Vt,
                Vop
            )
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
        true -> xa_air_rt_tmpl_s1([['set!', d, ['ptr+', d, '$x0']], ['set!', x, ['ptr+', x, '$x0']]], '$x0', Esz);
        false ->
            xa_air_rt_tmpl_s1(
                [['set!', d, ['ptr+', d, '$x0']], ['set!', x, ['ptr+', x, '$x0']], ['set!', y, ['ptr+', y, '$x0']]],
                '$x0',
                Esz
            )
    end,
    GrpLoop = xa_air_rt_tmpl_subst(
        [while, ['>', k, 0], '$x0', '$x1', '$x2', '$x3', ['$@', '$x4'], ['set!', k, ['-', k, 1]]],
        ['$x0', '$x1', '$x2', '$x3', '$x4'],
        [S0, S1, S2, S3, xa_air_rt_w1d_x64_subst_sym_list(Adv4, grp, (4 * W))]
    ),
    VecLoop = xa_air_rt_tmpl_s2(
        [while, ['>', k, 0], '$x0', ['$@', '$x1'], ['set!', k, ['-', k, 1]]],
        ['$x0', '$x1'],
        S0,
        xa_air_rt_w1d_x64_subst_sym_list(Adv1, vw, W)
    ),
    TailLoop = xa_air_rt_tmpl_s2(
        [while, ['>', k, 0], '$x0', ['$@', '$x1'], ['set!', k, ['-', k, 1]]],
        ['$x0', '$x1'],
        Tail,
        Adve
    ),
    VsBind = case al_truthy(Bcast) of
        true -> xa_air_rt_tmpl_s2([[vs, '$x0', [vbcast, '$x0', '$x1']]], ['$x0', '$x1'], Vt, Bcast);
        false -> nil
    end,
    RetForm = case al_truthy(RetRes) of
        true -> [ret, res];
        false -> [ret]
    end,
    Rets = case al_truthy(RetRes) of
        true -> [val];
        false -> nil
    end,
    Body = xa_air_rt_tmpl_subst(
        [
            ['set!', k, [shr, n, '$x0']],
            '$x1',
            ['set!', k, ['and', [shr, n, '$x2'], 3]],
            '$x3',
            ['$@', '$x4'],
            ['set!', k, ['and', n, '$x5']],
            '$x6',
            '$x7'
        ],
        ['$x0', '$x1', '$x2', '$x3', '$x4', '$x5', '$x6', '$x7'],
        [
            ShGrp,
            GrpLoop,
            ShVec,
            VecLoop,
            case (W == 32) of
                true -> [[vzeroupper]];
                false -> nil
            end,
            Msk,
            TailLoop,
            RetForm
        ]
    ),
    BaseParams = case al_truthy(Bcast) of
        true -> [[dp, i64], [xp, i64], [n, i64], [sc, f64]];
        false -> [[dp, i64], [xp, i64], [yp, i64], [n, i64]]
    end,
    Params = case al_truthy(RetRes) of
        true -> (BaseParams ++ [[res, val]]);
        false -> BaseParams
    end,
    Binds = xa_air_rt_tmpl_s2(
        [[d, ptr, ['i64->ptr', dp]], [x, ptr, ['i64->ptr', xp]], ['$@', '$x0'], [k, i64, 0], ['$@', '$x1']],
        ['$x0', '$x1'],
        case al_truthy(Bcast) of
            true -> nil;
            false -> [[y, ptr, ['i64->ptr', yp]]]
        end,
        VsBind
    ),
    xa_air_rt_tmpl_s4(
        [routine, '$x0', '$x1', '->', '$x2', [attrs, noguard], [impl | '$x3']],
        ['$x0', '$x1', '$x2', '$x3'],
        Rname,
        Params,
        Rets,
        xa_air_rt_tmpl_s2(
            [['x86-64', ['let' | '$x0']] | '$x1'],
            ['$x0', '$x1'],
            al_cons(Binds, Body),
            case (W == 16) of
                true ->
                    xa_air_rt_tmpl_s2(
                        [[aarch64, ['let' | '$x0']], [portable, '$x1']],
                        ['$x0', '$x1'],
                        al_cons(Binds, Body),
                        RetForm
                    );
                false -> [[portable, RetForm]]
            end
        )
    ).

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
                xa_air_rt_w1d_x64_subst_walk(
                    al_cons([al_car(Up) | al_cons(Built, al_cdr(Up))], al_cdr(al_cdr(Stk))),
                    From,
                    To
                )
        end;
        false -> case al_pairp(al_car(Pending)) of
            true -> xa_air_rt_w1d_x64_subst_walk(
                [[al_car(Pending)] | al_cons(al_cons(al_cdr(Pending), Done), al_cdr(Stk))],
                From,
                To
            );
            false -> X = al_car(Pending),
            xa_air_rt_w1d_x64_subst_walk(
                al_cons([al_cdr(Pending) | al_cons(case (X =:= From) of
                    true -> To;
                    false -> X
                end, Done)], al_cdr(Stk)),
                From,
                To
            )
        end
    end.

%% Static parameter specs for the 12 generated x86-64 elementwise SIMD kernels.
% local
xa_air_rt_w1d_x64_ew_specs() ->
    [
        [
            "rt_w1x_f64_add_avx",
            vadd,
            [vec, f64, 4],
            32,
            4,
            2,
            3,
            8,
            nil,
            [store, f64, d, 0, [fadd, [load, f64, x, 0], [load, f64, y, 0]]],
            true
        ],
        [
            "rt_w1x_f64_add_sse",
            vadd,
            [vec, f64, 2],
            16,
            3,
            1,
            1,
            8,
            nil,
            [store, f64, d, 0, [fadd, [load, f64, x, 0], [load, f64, y, 0]]],
            true
        ],
        [
            "rt_w1x_f64_mul_avx",
            vmul,
            [vec, f64, 4],
            32,
            4,
            2,
            3,
            8,
            nil,
            [store, f64, d, 0, [fmul, [load, f64, x, 0], [load, f64, y, 0]]],
            true
        ],
        [
            "rt_w1x_f64_mul_sse",
            vmul,
            [vec, f64, 2],
            16,
            3,
            1,
            1,
            8,
            nil,
            [store, f64, d, 0, [fmul, [load, f64, x, 0], [load, f64, y, 0]]],
            true
        ],
        [
            "rt_w1x_f64_scale_avx",
            vmul,
            [vec, f64, 4],
            32,
            4,
            2,
            3,
            8,
            sc,
            [store, f64, d, 0, [fmul, [load, f64, x, 0], sc]],
            nil
        ],
        [
            "rt_w1x_f64_scale_sse",
            vmul,
            [vec, f64, 2],
            16,
            3,
            1,
            1,
            8,
            sc,
            [store, f64, d, 0, [fmul, [load, f64, x, 0], sc]],
            nil
        ],
        [
            "rt_w1x_f32_add_avx",
            vadd,
            [vec, f32, 8],
            32,
            5,
            3,
            7,
            4,
            nil,
            [store, f32, d, 0, ['f32-add', [load, f32, x, 0], [load, f32, y, 0]]],
            true
        ],
        [
            "rt_w1x_f32_add_sse",
            vadd,
            [vec, f32, 4],
            16,
            4,
            2,
            3,
            4,
            nil,
            [store, f32, d, 0, ['f32-add', [load, f32, x, 0], [load, f32, y, 0]]],
            true
        ],
        [
            "rt_w1x_f32_scale_avx",
            vmul,
            [vec, f32, 8],
            32,
            5,
            3,
            7,
            4,
            ['f64->f32', sc],
            [store, f32, d, 0, ['f32-mul', [load, f32, x, 0], ['f64->f32', sc]]],
            true
        ],
        [
            "rt_w1x_f32_scale_sse",
            vmul,
            [vec, f32, 4],
            16,
            4,
            2,
            3,
            4,
            ['f64->f32', sc],
            [store, f32, d, 0, ['f32-mul', [load, f32, x, 0], ['f64->f32', sc]]],
            true
        ],
        [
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
            ],
            true
        ],
        [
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
            ],
            true
        ]
    ].

%% Public helper expanding one x86-64 elementwise SIMD kernel spec on demand.
xa_air_rt_w1d_x64_ew_expand_one(S) ->
    xa_air_rt_w1d_x64_ew_routine(
        al_nth(0, S),
        al_nth(1, S),
        al_nth(2, S),
        al_nth(3, S),
        al_nth(4, S),
        al_nth(5, S),
        al_nth(6, S),
        al_nth(7, S),
        al_nth(8, S),
        al_nth(9, S),
        al_nth(10, S)
    ).

%% Eagerly expand x86-64 elementwise kernel specs into AIR routines.
% local
xa_air_rt_w1d_x64_ew_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_w1d_x64_ew_loop(al_cdr(Xs), al_cons(xa_air_rt_w1d_x64_ew_expand_one(al_car(Xs)), Acc))
    end.

%% Wrap x86-64 elementwise kernel specs as lazy `'x64-ew` routine shells preserving exact ABI headers.
% local
xa_air_rt_w1d_x64_ew_lazy_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Xs),
            Bcast = al_nth(8, S),
            RetRes = al_nth(10, S),
            BasePs = case al_truthy(Bcast) of
                true -> [[dp, i64], [xp, i64], [n, i64], [sc, f64]];
                false -> [[dp, i64], [xp, i64], [yp, i64], [n, i64]]
            end,
            Ps = case al_truthy(RetRes) of
                true -> (BasePs ++ [[res, val]]);
                false -> BasePs
            end,
            Rets = case al_truthy(RetRes) of
                true -> [val];
                false -> nil
            end,
            xa_air_rt_w1d_x64_ew_lazy_loop(
                al_cdr(Xs),
                al_cons([routine, al_car(S), Ps, '->', Rets, [attrs, noguard], ['xa-lazy-rt', 'x64-ew', S]], Acc)
            )
    end.

%% Returns the generated x86-64 elementwise kernels (AVX2 and SSE2 variants) eagerly expanded.
xa_air_rt_w1d_x64_ew_routines() ->
    xa_air_rt_w1d_x64_ew_loop(xa_air_rt_w1d_x64_ew_specs(), nil).

%% Lazy x86-64 elementwise kernels deferring kernel construction until actually reachable.
xa_air_rt_w1d_x64_ew_routines_lazy() ->
    xa_air_rt_w1d_x64_ew_lazy_loop(xa_air_rt_w1d_x64_ew_specs(), nil).

%% Names of the 16-byte SSE2 kernels whose x86-64 body is also their AArch64 (NEON) arm, unchanged.
xa_air_rt_w1d_a64_shared() ->
    ["rt_w1x_f64_sum_sse", "rt_w1x_f64_dot_sse", "rt_w1x_f64_axpy_sse", "rt_w1x_f64_mul_add1_sse"].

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
                al_cons(case al_truthy(xa_air_dual_str_mem_p(al_nth(1, F), Names)) of
                    true -> xa_air_rt_w1d_add_a64_arm(F);
                    false -> F
                end, Acc)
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
                [impl | [X86 | al_cons(al_cons(aarch64, al_cdr(X86)), al_cdr(al_cdr(Impl)))]]
            ]
    end.

%% Builds one loaded/widened f64 vector operand for AVX2 (w=4) or NEON (w=2) reduction kernels.
% local
xa_air_rt_w1d_simd_red_load(P, Off, F32P, W) ->
    case al_truthy(F32P) of
        true ->
            xa_air_rt_tmpl_s3(
                [vwiden, [vec, f64, '$x0'], [vload, [vec, f32, '$x0'], '$x1', '$x2']],
                ['$x0', '$x1', '$x2'],
                W,
                P,
                Off
            );
        false -> xa_air_rt_tmpl_s3([vload, [vec, f64, '$x0'], '$x1', '$x2'], ['$x0', '$x1', '$x2'], W, P, Off)
    end.

%% Emits one reduction step `(set! acc ...)` per accumulator in `accs`, advancing byte offset by `stride`.
% local
xa_air_rt_w1d_simd_red_steps(Accs, Off, Stride, DotP, F32P, W, R) ->
    case (Accs =:= nil orelse Accs =:= []) of
        true -> lists:reverse(R);
        false ->
            A = al_car(Accs),
            Rhs = case al_truthy(DotP) of
                true ->
                    [
                        vfma,
                        xa_air_rt_w1d_simd_red_load(ca, Off, F32P, W),
                        xa_air_rt_w1d_simd_red_load(cb, Off, F32P, W),
                        A
                    ];
                false -> [vadd, A, xa_air_rt_w1d_simd_red_load(cur, Off, F32P, W)]
            end,
            xa_air_rt_w1d_simd_red_steps(
                al_cdr(Accs),
                al_wrap((Off + Stride)),
                Stride,
                DotP,
                F32P,
                W,
                xa_air_rt_tmpl_s3([['set!', '$x0', '$x1'] | '$x2'], ['$x0', '$x1', '$x2'], A, Rhs, R)
            )
    end.

%% Emits pointer-advance statement(s) for 1-pointer (sum) or 2-pointer (dot) reduction loops.
% local
xa_air_rt_w1d_simd_red_adv(DotP, Delta) ->
    case al_truthy(DotP) of
        true ->
            xa_air_rt_tmpl_s1(
                [['set!', ca, ['ptr+', ca, '$x0']], ['set!', cb, ['ptr+', cb, '$x0']]],
                '$x0',
                Delta
            );
        false -> xa_air_rt_tmpl_s1([['set!', cur, ['ptr+', cur, '$x0']]], '$x0', Delta)
    end.

%% Emits `(acc (vec f64 w) (vzero (vec f64 w)))` bindings for every accumulator name in `names`.
% local
xa_air_rt_w1d_simd_vzero_binds(Names, W, R) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(R);
        false ->
            Vt = [vec, f64, W],
            xa_air_rt_w1d_simd_vzero_binds(
                al_cdr(Names),
                W,
                xa_air_rt_tmpl_s3(
                    [['$x0', '$x1', [vzero, '$x1']] | '$x2'],
                    ['$x0', '$x1', '$x2'],
                    al_car(Names),
                    Vt,
                    R
                )
            )
    end.

%% Builds the horizontal-reduction and scalar tail for f64 (16B step + pair sum + 1 scalar) or f32 (hsum + scalar loop).
% local
xa_air_rt_w1d_simd_red_tail(DotP, F32P, X86P) ->
    case al_truthy(F32P) of
        true ->
            Hsum = case al_truthy(X86P) of
                true ->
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
                    ];
                false ->
                    [
                        'set!',
                        acc,
                        [
                            fadd,
                            [fadd, [fadd, [fadd, acc, [vget, f64, a0, 0]], [vget, f64, a0, 1]], [vget, f64, b0, 0]],
                            [vget, f64, b0, 1]
                        ]
                    ]
            end,
            ScStep = case al_truthy(DotP) of
                true ->
                    [
                        'set!',
                        acc,
                        [fadd, acc, [fmul, ['f32->f64', [load, f32, ca, 0]], ['f32->f64', [load, f32, cb, 0]]]]
                    ];
                false -> ['set!', acc, [fadd, acc, ['f32->f64', [load, f32, cur, 0]]]]
            end,
            xa_air_rt_tmpl_s3(
                ['$x0', [while, ['<', k, m], '$x1', ['$@', '$x2'], ['set!', k, ['+', k, 1]]], [ret, acc]],
                ['$x0', '$x1', '$x2'],
                Hsum,
                ScStep,
                xa_air_rt_w1d_simd_red_adv(DotP, 4)
            );
        false ->
            V2Step = case al_truthy(DotP) of
                true -> ['set!', x, [vadd, x, [vmul, [vload, [vec, f64, 2], ca, 0], [vload, [vec, f64, 2], cb, 0]]]];
                false -> ['set!', x, [vadd, x, [vload, [vec, f64, 2], cur, 0]]]
            end,
            ScStep_1 = case al_truthy(DotP) of
                true -> ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]];
                false -> ['if', ['<', k, m], ['set!', res, [fadd, res, [load, f64, cur, 0]]]]
            end,
            XLet = xa_air_rt_tmpl_s4(
                [
                    'let',
                    [[x, [vec, f64, 2], '$x0']],
                    ['if', ['<=', ['+', k, 2], m], [progn, '$x1', ['$@', '$x2'], ['set!', k, ['+', k, 2]]]],
                    ['set!', res, [fadd, [vget, f64, x, 0], [vget, f64, x, 1]]],
                    '$x3'
                ],
                ['$x0', '$x1', '$x2', '$x3'],
                case al_truthy(X86P) of
                    true -> [vadd, lo, hi];
                    false -> [vadd, a0, b0]
                end,
                V2Step,
                xa_air_rt_w1d_simd_red_adv(DotP, 16),
                ScStep_1
            ),
            [
                case al_truthy(X86P) of
                    true ->
                        [
                            'let*',
                            [
                                [hi, [vec, f64, 2], [vget, [vec, f64, 2], y0, 1]],
                                [lo, [vec, f64, 2], [vget, [vec, f64, 2], y0, 0]]
                            ],
                            [vzeroupper],
                            XLet
                        ];
                    false -> XLet
                end,
                [ret, res]
            ]
    end.

%% Parameterized builder for all four AVX2+FMA / NEON 4-accumulator reduction kernels
%% (`rt_w1x_f64_sum_avx`, `rt_w1x_f64_dot_avx`, `rt_w1x_f32_sum_avx`, `rt_w1x_f32_dot_avx`).
% local
xa_air_rt_w1d_simd_red_avx(Rname, DotP, F32P) ->
    Pt = case al_truthy(F32P) of
        true -> i64;
        false -> ptr
    end,
    Params = case al_truthy(DotP) of
        true -> xa_air_rt_tmpl_s1([[pa, '$x0'], [pb, '$x0'], [m, i64]], '$x0', Pt);
        false -> xa_air_rt_tmpl_s1([[p, '$x0'], [m, i64]], '$x0', Pt)
    end,
    PBinds = case al_truthy(DotP) of
        true ->
            case al_truthy(F32P) of
                true -> [[ca, ptr, ['i64->ptr', pa]], [cb, ptr, ['i64->ptr', pb]]];
                false -> [[ca, ptr, pa], [cb, ptr, pb]]
            end;
        false ->
            case al_truthy(F32P) of
                true -> [[cur, ptr, ['i64->ptr', p]]];
                false -> [[cur, ptr, p]]
            end
    end,
    RBind = [
        case al_truthy(F32P) of
            true -> [acc, f64, [f, 0.0]];
            false -> [res, f64, [f, 0.0]]
        end
    ],
    St86 = case al_truthy(F32P) of
        true -> 16;
        false -> 32
    end,
    Sta64 = case al_truthy(F32P) of
        true -> 8;
        false -> 16
    end,
    X86Binds = xa_air_rt_tmpl_s3(
        [
            ['$@', '$x0'],
            ['$@', '$x1'],
            [k, i64, 0],
            [lim16, i64, ['and', m, -16]],
            [lim32, i64, ['and', m, -32]],
            ['$@', '$x2']
        ],
        ['$x0', '$x1', '$x2'],
        xa_air_rt_w1d_simd_vzero_binds([y0, y1, y2, y3], 4, nil),
        PBinds,
        RBind
    ),
    X86Body = xa_air_rt_tmpl_subst(
        [
            [while, ['<', k, lim32], ['$@', '$x0'], ['$@', '$x1'], ['set!', k, ['+', k, 32]]],
            ['if', ['<', k, lim16], [progn, ['$@', '$x2'], ['$@', '$x3'], ['set!', k, ['+', k, 16]]]],
            ['set!', y0, [vadd, y0, y1]],
            ['set!', y2, [vadd, y2, y3]],
            ['set!', y0, [vadd, y0, y2]],
            [while, ['<=', ['+', k, 4], m], ['$@', '$x4'], ['$@', '$x5'], ['set!', k, ['+', k, 4]]],
            ['$@', '$x6']
        ],
        ['$x0', '$x1', '$x2', '$x3', '$x4', '$x5', '$x6'],
        [
            xa_air_rt_w1d_simd_red_steps([y0, y1, y2, y3, y0, y1, y2, y3], 0, St86, DotP, F32P, 4, nil),
            xa_air_rt_w1d_simd_red_adv(DotP, al_wrap((8 * St86))),
            xa_air_rt_w1d_simd_red_steps([y0, y1, y2, y3], 0, St86, DotP, F32P, 4, nil),
            xa_air_rt_w1d_simd_red_adv(DotP, al_wrap((4 * St86))),
            xa_air_rt_w1d_simd_red_steps([y0], 0, St86, DotP, F32P, 4, nil),
            xa_air_rt_w1d_simd_red_adv(DotP, St86),
            xa_air_rt_w1d_simd_red_tail(DotP, F32P, true)
        ]
    ),
    A64Binds = xa_air_rt_tmpl_s3(
        [['$@', '$x0'], ['$@', '$x1'], [k, i64, 0], [lim16, i64, ['and', m, -16]], ['$@', '$x2']],
        ['$x0', '$x1', '$x2'],
        xa_air_rt_w1d_simd_vzero_binds([a0, b0, a1, b1, a2, b2, a3, b3], 2, nil),
        PBinds,
        RBind
    ),
    A64Body = xa_air_rt_tmpl_subst(
        [
            [while, ['<', k, lim16], ['$@', '$x0'], ['$@', '$x1'], ['set!', k, ['+', k, 16]]],
            ['set!', a0, [vadd, a0, a1]],
            ['set!', b0, [vadd, b0, b1]],
            ['set!', a2, [vadd, a2, a3]],
            ['set!', b2, [vadd, b2, b3]],
            ['set!', a0, [vadd, a0, a2]],
            ['set!', b0, [vadd, b0, b2]],
            [while, ['<=', ['+', k, 4], m], ['$@', '$x2'], ['$@', '$x3'], ['set!', k, ['+', k, 4]]],
            ['$@', '$x4']
        ],
        ['$x0', '$x1', '$x2', '$x3', '$x4'],
        [
            xa_air_rt_w1d_simd_red_steps([a0, b0, a1, b1, a2, b2, a3, b3], 0, Sta64, DotP, F32P, 2, nil),
            xa_air_rt_w1d_simd_red_adv(DotP, al_wrap((8 * Sta64))),
            xa_air_rt_w1d_simd_red_steps([a0, b0], 0, Sta64, DotP, F32P, 2, nil),
            xa_air_rt_w1d_simd_red_adv(DotP, al_wrap((2 * Sta64))),
            xa_air_rt_w1d_simd_red_tail(DotP, F32P, nil)
        ]
    ),
    xa_air_rt_tmpl_s4(
        [
            routine,
            '$x0',
            '$x1',
            '->',
            [f64],
            [attrs, noguard],
            [impl, ['x86-64', ['let' | '$x2']], [aarch64, ['let' | '$x3']], [portable, [ret, [f, 0.0]]]]
        ],
        ['$x0', '$x1', '$x2', '$x3'],
        Rname,
        Params,
        al_cons(X86Binds, X86Body),
        al_cons(A64Binds, A64Body)
    ).

%% Emits SSE2 2-lane reduction step(s) for `rt_w1x_f64_sum_sse` and `rt_w1x_f64_dot_sse`.
% local
xa_air_rt_w1d_simd_sse_steps(Accs, Off, DotP, R) ->
    case (Accs =:= nil orelse Accs =:= []) of
        true -> lists:reverse(R);
        false ->
            A = al_car(Accs),
            Rhs = case al_truthy(DotP) of
                true ->
                    xa_air_rt_tmpl_s2(
                        [vadd, '$x0', [vmul, [vload, [vec, f64, 2], ca, '$x1'], [vload, [vec, f64, 2], cb, '$x1']]],
                        ['$x0', '$x1'],
                        A,
                        Off
                    );
                false -> xa_air_rt_tmpl_s2([vadd, '$x0', [vload, [vec, f64, 2], cur, '$x1']], ['$x0', '$x1'], A, Off)
            end,
            xa_air_rt_w1d_simd_sse_steps(
                al_cdr(Accs),
                al_wrap((Off + 16)),
                DotP,
                xa_air_rt_tmpl_s3([['set!', '$x0', '$x1'] | '$x2'], ['$x0', '$x1', '$x2'], A, Rhs, R)
            )
    end.

%% Parameterized builder for SSE2 4-accumulator f64 reduction kernels (`rt_w1x_f64_sum_sse` / `rt_w1x_f64_dot_sse`).
% local
xa_air_rt_w1d_simd_red_sse(Rname, DotP) ->
    Params = case al_truthy(DotP) of
        true -> [[pa, ptr], [pb, ptr], [m, i64]];
        false -> [[p, ptr], [m, i64]]
    end,
    PBinds = case al_truthy(DotP) of
        true -> [[ca, ptr, pa], [cb, ptr, pb]];
        false -> [[cur, ptr, p]]
    end,
    Binds = xa_air_rt_tmpl_s2(
        [['$@', '$x0'], ['$@', '$x1'], [k, i64, 0], [lim8, i64, ['and', m, -8]], [res, f64, [f, 0.0]]],
        ['$x0', '$x1'],
        xa_air_rt_w1d_simd_vzero_binds([x0, x1, x2, x3], 2, nil),
        PBinds
    ),
    ScStep = case al_truthy(DotP) of
        true -> ['if', ['<', k, m], ['set!', res, [fadd, res, [fmul, [load, f64, ca, 0], [load, f64, cb, 0]]]]];
        false -> ['if', ['<', k, m], ['set!', res, [fadd, res, [load, f64, cur, 0]]]]
    end,
    xa_air_rt_tmpl_subst(
        [
            routine,
            '$x0',
            '$x1',
            '->',
            [f64],
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        'let',
                        '$x2',
                        [while, ['<', k, lim8], ['$@', '$x3'], ['$@', '$x4'], ['set!', k, ['+', k, 8]]],
                        ['set!', x0, [vadd, x0, x1]],
                        ['set!', x2, [vadd, x2, x3]],
                        ['set!', x0, [vadd, x0, x2]],
                        [while, ['<=', ['+', k, 2], m], ['$@', '$x5'], ['$@', '$x6'], ['set!', k, ['+', k, 2]]],
                        ['set!', res, [fadd, [vget, f64, x0, 0], [vget, f64, x0, 1]]],
                        '$x7',
                        [ret, res]
                    ]
                ],
                [portable, [ret, [f, 0.0]]]
            ]
        ],
        ['$x0', '$x1', '$x2', '$x3', '$x4', '$x5', '$x6', '$x7'],
        [
            Rname,
            Params,
            Binds,
            xa_air_rt_w1d_simd_sse_steps([x0, x1, x2, x3], 0, DotP, nil),
            xa_air_rt_w1d_simd_red_adv(DotP, 64),
            xa_air_rt_w1d_simd_sse_steps([x0], 0, DotP, nil),
            xa_air_rt_w1d_simd_red_adv(DotP, 16),
            ScStep
        ]
    ).

%% Parts 1-6 of the register-resident SIMD kernel bundle: f64/f32 sum/dot (AVX2+NEON and SSE2) and f64 axpy.
% local
xa_air_rt_w1d_simd_part_01_06() ->
    [
        xa_air_rt_w1d_simd_red_avx("rt_w1x_f64_sum_avx", nil, nil),
        xa_air_rt_w1d_simd_red_sse("rt_w1x_f64_sum_sse", nil),
        xa_air_rt_w1d_simd_red_avx("rt_w1x_f64_dot_avx", true, nil),
        xa_air_rt_w1d_simd_red_sse("rt_w1x_f64_dot_sse", true),
        [
            routine,
            "rt_w1x_f64_axpy_avx",
            [[dp, i64], [px, i64], [py, i64], [nf, i64], [nu, i64], [sc, f64], [res, val]],
            '->',
            [val],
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
                        [ret, res]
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
                        [ret, res]
                    ]
                ],
                [portable, [ret, res]]
            ]
        ],
        [
            routine,
            "rt_w1x_f64_axpy_sse",
            [[dp, i64], [px, i64], [py, i64], [nu, i64], [sc, f64], [res, val]],
            '->',
            [val],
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
                        [ret, res]
                    ]
                ],
                [portable, [ret, res]]
            ]
        ],
        xa_air_rt_w1d_simd_red_avx("rt_w1x_f32_sum_avx", nil, true),
        xa_air_rt_w1d_simd_red_avx("rt_w1x_f32_dot_avx", true, true)
    ].

%% Part 7 of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
%% `rt_w1x_i32_sum_avx` .. `rt_w1x_find_byte_avx` (3 routines), verbatim in template order.
% local
xa_air_rt_w1d_simd_part_07() ->
    [
        [
            routine,
            "rt_w1x_i32_sum_avx",
            [['$x7', p, n]],
            i64,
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
                            [
                                '$x10',
                                s0,
                                [vadd, s0, [vwiden, [vec, i64, 4], [vload, [vec, i32, 4], c, 0]]],
                                s1,
                                [vadd, s1, [vwiden, [vec, i64, 4], [vload, [vec, i32, 4], c, 16]]],
                                s2,
                                [vadd, s2, [vwiden, [vec, i64, 4], [vload, [vec, i32, 4], c, 32]]],
                                s3,
                                [vadd, s3, [vwiden, [vec, i64, 4], [vload, [vec, i32, 4], c, 48]]],
                                c,
                                ['ptr+', c, 64]
                            ],
                            ['set!', k, ['-', k, 1]]
                        ],
                        ['set!', k, ['and', [shr, n, 2], 3]],
                        [
                            while,
                            ['>', k, 0],
                            ['$x10', s0, [vadd, s0, [vwiden, [vec, i64, 4], [vload, [vec, i32, 4], c, 0]]], c, ['ptr+', c, 16]],
                            ['set!', k, ['-', k, 1]]
                        ],
                        [vstore, [vec, i64, 4], buf, 0, [vadd, [vadd, s0, s1], [vadd, s2, s3]]],
                        [vzeroupper],
                        [
                            '$x10',
                            s,
                            [
                                '$x40',
                                [load, i64, buf, 0],
                                [load, i64, buf, 8],
                                ['+', [load, i64, buf, 16], [load, i64, buf, 24]]
                            ],
                            k,
                            ['and', n, 3]
                        ],
                        [
                            while,
                            ['>', k, 0],
                            ['$x23', s, [sext, i64, [load, i32, c, 0]]],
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
                            ['$x2', k, [shr, n, 3], s, 0]
                        ],
                        [
                            while,
                            ['>', k, 0],
                            [
                                '$x10',
                                s0,
                                [vadd, s0, [vwiden, [vec, i64, 2], [vload, [vec, i32, 2], c, 0]]],
                                s1,
                                [vadd, s1, [vwiden, [vec, i64, 2], [vload, [vec, i32, 2], c, 8]]],
                                s2,
                                [vadd, s2, [vwiden, [vec, i64, 2], [vload, [vec, i32, 2], c, 16]]],
                                s3,
                                [vadd, s3, [vwiden, [vec, i64, 2], [vload, [vec, i32, 2], c, 24]]],
                                c,
                                ['ptr+', c, 32]
                            ],
                            ['set!', k, ['-', k, 1]]
                        ],
                        ['$x10', s, [vred, add, [vadd, [vadd, s0, s1], [vadd, s2, s3]]], k, ['and', n, 7]],
                        [
                            while,
                            ['>', k, 0],
                            ['$x23', s, [sext, i64, [load, i32, c, 0]]],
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
            [['$x7', pa, n, pb, lb]],
            i64,
            [
                impl,
                [
                    'x86-64',
                    ['if', ['!=', n, lb], [ret, 0]],
                    ['if', ['==', pa, pb], [ret, 1]],
                    [
                        'if',
                        ['>=', n, 16],
                        [
                            'let',
                            [[a, ptr, ['i64->ptr', pa]], [b, ptr, ['i64->ptr', pb]]],
                            [
                                '$x14',
                                ['<=', n, 32],
                                [
                                    select,
                                    [
                                        '==',
                                        [
                                            'and',
                                            [vmask, [veq, [vload, [vec, i8, 16], a, 0], [vload, [vec, i8, 16], b, 0]]],
                                            [vmask, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]]
                                        ],
                                        65535
                                    ],
                                    1,
                                    0
                                ]
                            ],
                            [
                                '$x16',
                                ['and', ['>=', n, 64], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_has_avx2_fma"]], 0], 0]],
                                "rt_w1x_eq_bytes_avx",
                                pa,
                                pb,
                                n
                            ],
                            [
                                'let',
                                [[a0, ptr, a], [b0, ptr, b], [k, i64, [shr, ['-', n, 1], 5]]],
                                [
                                    'if',
                                    [
                                        '!=',
                                        [
                                            'and',
                                            [vmask, [veq, [vload, [vec, i8, 16], a, ['-', n, 32]], [vload, [vec, i8, 16], b, ['-', n, 32]]]],
                                            [vmask, [veq, [vload, [vec, i8, 16], a, ['-', n, 16]], [vload, [vec, i8, 16], b, ['-', n, 16]]]]
                                        ],
                                        65535
                                    ],
                                    [ret, 0]
                                ],
                                [
                                    while,
                                    ['>', k, 0],
                                    [
                                        'if',
                                        [
                                            '!=',
                                            [
                                                'and',
                                                [vmask, [veq, [vload, [vec, i8, 16], a, 0], [vload, [vec, i8, 16], b, 0]]],
                                                [vmask, [veq, [vload, [vec, i8, 16], a, 16], [vload, [vec, i8, 16], b, 16]]]
                                            ],
                                            65535
                                        ],
                                        [ret, 0]
                                    ],
                                    ['$x10', a, ['ptr+', a, 32], b, ['ptr+', b, 32]],
                                    ['set!', k, ['-', k, 1]]
                                ],
                                [ret, 1]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[a, ptr, ['i64->ptr', pa]], [b, ptr, ['i64->ptr', pb]]],
                        [
                            '$x14',
                            ['>=', n, 8],
                            [
                                select,
                                [
                                    '==',
                                    [
                                        'or',
                                        ['xor', [load, i64, a, 0], [load, i64, b, 0]],
                                        ['xor', [load, i64, a, ['-', n, 8]], [load, i64, b, ['-', n, 8]]]
                                    ],
                                    0
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            '$x14',
                            ['>=', n, 4],
                            [
                                select,
                                [
                                    '==',
                                    [
                                        'or',
                                        ['xor', [zext, i64, [load, i32, a, 0]], [zext, i64, [load, i32, b, 0]]],
                                        ['xor', [zext, i64, [load, i32, a, ['-', n, 4]]], [zext, i64, [load, i32, b, ['-', n, 4]]]]
                                    ],
                                    0
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            '$x14',
                            ['>=', n, 2],
                            [
                                select,
                                [
                                    '==',
                                    [
                                        'or',
                                        ['xor', [zext, i64, [load, i16, a, 0]], [zext, i64, [load, i16, b, 0]]],
                                        ['xor', [zext, i64, [load, i16, a, ['-', n, 2]]], [zext, i64, [load, i16, b, ['-', n, 2]]]]
                                    ],
                                    0
                                ],
                                1,
                                0
                            ]
                        ],
                        [
                            '$x14',
                            ['==', n, 1],
                            [select, ['==', [zext, i64, [load, i8, a, 0]], [zext, i64, [load, i8, b, 0]]], 1, 0]
                        ],
                        [ret, 1]
                    ]
                ],
                [portable, [ret, 0]]
            ]
        ]
    ].

%% Part 7b of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
%% `rt_w1x_find_byte_avx`, verbatim in template order.
% local
xa_air_rt_w1d_simd_part_07b() ->
    [
        [
            routine,
            "rt_w1x_find_byte_avx",
            [[sp, ptr], ['$x7', start, slen, target]],
            val,
            [
                impl,
                [
                    'x86-64',
                    [
                        'let*',
                        [
                            [tv, [vec, i8, 32], [vbcast, [vec, i8, 32], target]],
                            [cur, ptr, ['ptr+', sp, start]],
                            [m0, i64, [vmask, [veq, [vload, [vec, i8, 32], cur, 0], tv]]]
                        ],
                        ['$x11', ['!=', m0, 0], [vzeroupper], [ret, ['fix-word', [shl, ['+', start, [ctz, m0]], 3]]]],
                        [
                            '$x9',
                            [m1, [vmask, [veq, [vload, [vec, i8, 32], cur, 32], tv]]],
                            ['$x12', m1, [progn, [vzeroupper], [ret, ['fix-word', [shl, ['$x40', start, 32, [ctz, m1]], 3]]]]]
                        ],
                        ['set!', cur, ['ptr+', cur, 64]],
                        [
                            'if',
                            ['<=', ['+', start, 96], slen],
                            [
                                '$x9',
                                [m2, [vmask, [veq, [vload, [vec, i8, 32], cur, 0], tv]]],
                                ['$x12', m2, [progn, [vzeroupper], [ret, ['fix-word', [shl, ['$x40', start, 64, [ctz, m2]], 3]]]]],
                                ['set!', cur, ['ptr+', cur, 32]]
                            ]
                        ],
                        [
                            '$x9',
                            [k, [shr, ['-', slen, ['-', ['ptr->i64', cur], ['ptr->i64', sp]]], 7]],
                            [
                                while,
                                ['>', k, 0],
                                [
                                    'let*',
                                    [
                                        [
                                            e01,
                                            [vec, i8, 32],
                                            [vor, [veq, [vload, [vec, i8, 32], cur, 0], tv], [veq, [vload, [vec, i8, 32], cur, 32], tv]]
                                        ],
                                        [
                                            e23,
                                            [vec, i8, 32],
                                            [vor, [veq, [vload, [vec, i8, 32], cur, 64], tv], [veq, [vload, [vec, i8, 32], cur, 96], tv]]
                                        ]
                                    ],
                                    [
                                        '$x12',
                                        [vmask, [vor, e01, e23]],
                                        [progn, ['$x13', [vmask, e01], ['set!', cur, ['ptr+', cur, 64]]], [break]]
                                    ]
                                ],
                                ['set!', cur, ['ptr+', cur, 128]],
                                ['set!', k, ['-', k, 1]]
                            ]
                        ],
                        [
                            '$x9',
                            [pos, ['-', ['ptr->i64', cur], ['ptr->i64', sp]]],
                            [
                                while,
                                ['<=', ['+', pos, 32], slen],
                                [
                                    '$x9',
                                    [m, [vmask, [veq, [vload, [vec, i8, 32], sp, pos], tv]]],
                                    ['$x11', ['!=', m, 0], [vzeroupper], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]]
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
                                    ['$x11', ['!=', m, 0], [vzeroupper], [ret, ['fix-word', [shl, ['+', last, [ctz, m]], 3]]]]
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
            "rt_w1x_find_non_ascii_avx",
            [[sp, ptr], ['$x7', pos, n]],
            val,
            [
                impl,
                [
                    'x86-64',
                    [
                        while,
                        ['<=', ['+', pos, 128], n],
                        [
                            'let*',
                            [
                                [
                                    v01,
                                    [vec, i8, 32],
                                    [vor, [vload, [vec, i8, 32], sp, pos], [vload, [vec, i8, 32], sp, ['+', pos, 32]]]
                                ],
                                [
                                    v23,
                                    [vec, i8, 32],
                                    [vor, [vload, [vec, i8, 32], sp, ['+', pos, 64]], [vload, [vec, i8, 32], sp, ['+', pos, 96]]]
                                ]
                            ],
                            [
                                '$x12',
                                [vmask, [vor, v01, v23]],
                                [progn, ['$x13', [vmask, v01], ['set!', pos, ['+', pos, 64]]], [break]]
                            ]
                        ],
                        ['set!', pos, ['+', pos, 128]]
                    ],
                    [
                        while,
                        ['<=', ['+', pos, 32], n],
                        [
                            '$x9',
                            [m, [vmask, [vload, [vec, i8, 32], sp, pos]]],
                            ['$x11', ['!=', m, 0], [vzeroupper], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]]
                        ],
                        ['set!', pos, ['+', pos, 32]]
                    ],
                    [
                        'if',
                        ['<', pos, n],
                        [
                            '$x8',
                            [last, ['-', n, 32], m, [shr, [vmask, [vload, [vec, i8, 32], sp, last]], ['-', pos, last]]],
                            ['$x11', ['!=', m, 0], [vzeroupper], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]]
                        ]
                    ],
                    [vzeroupper],
                    [ret, ['fix-word', [shl, n, 3]]]
                ],
                [
                    portable,
                    [
                        while,
                        ['<', pos, n],
                        ['if', ['u>=', [zext, i64, [load, i8, sp, pos]], 128], [ret, ['fix-word', [shl, pos, 3]]]],
                        ['set!', pos, ['+', pos, 1]]
                    ],
                    [ret, ['fix-word', [shl, n, 3]]]
                ]
            ]
        ]
    ].

%% Part 8 of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
%% `rt_w1x_find_byte_sse`, verbatim in template order.
% local
xa_air_rt_w1d_simd_part_08() ->
    [[routine, "rt_w1x_find_byte_sse", [[sp, ptr], ['$x7', start, slen, target]], val, [
        impl,
        [
            'x86-64',
            [
                '$x9',
                ['rem', ['-', slen, start]],
                [
                    'if',
                    ['<', 'rem', 8],
                    [
                        '$x9',
                        [pos, start],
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
                    'if',
                    ['<', 'rem', 16],
                    [
                        '$x8',
                        [
                            ones,
                            72340172838076673,
                            highs,
                            -9187201950435737472,
                            pat,
                            ['*', target, ones],
                            x0,
                            ['xor', [load, i64, sp, start], pat],
                            hz0,
                            ['and', ['and', ['-', x0, ones], ['xor', x0, -1]], highs]
                        ],
                        ['$x14', ['!=', hz0, 0], ['fix-word', [shl, ['+', start, [shr, [ctz, hz0], 3]], 3]]],
                        [
                            '$x8',
                            [
                                last8,
                                ['-', slen, 8],
                                x1,
                                ['xor', [load, i64, sp, last8], pat],
                                hz1,
                                ['and', ['and', ['-', x1, ones], ['xor', x1, -1]], highs]
                            ],
                            ['$x12', hz1, [ret, ['fix-word', [shl, ['+', last8, [shr, [ctz, hz1], 3]], 3]]]],
                            [ret, ['i64->val', -8]]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [tv, [vec, i8, 16], [vbcast, [vec, i8, 16], target]],
                        [cur, ptr, ['ptr+', sp, start]],
                        [k, i64, [shr, 'rem', 5]]
                    ],
                    [
                        'if',
                        ['>', k, 0],
                        [
                            while,
                            ['==', 0, 0],
                            [
                                '$x9',
                                [
                                    m,
                                    [
                                        '$x20',
                                        [vmask, [veq, [vload, [vec, i8, 16], cur, 0], tv]],
                                        [vmask, [veq, [vload, [vec, i8, 16], cur, 16], tv]],
                                        16
                                    ]
                                ],
                                [
                                    '$x14',
                                    ['!=', m, 0],
                                    ['fix-word', [shl, ['+', ['-', ['ptr->i64', cur], ['ptr->i64', sp]], [ctz, m]], 3]]
                                ]
                            ],
                            ['set!', cur, ['ptr+', cur, 32]],
                            ['set!', k, ['-', k, 1]],
                            ['if', ['==', k, 0], [break]]
                        ]
                    ],
                    [
                        '$x9',
                        [pos, ['-', ['ptr->i64', cur], ['ptr->i64', sp]]],
                        [
                            'if',
                            ['<=', ['+', pos, 16], slen],
                            [
                                '$x9',
                                [m, [vmask, [veq, [vload, [vec, i8, 16], cur, 0], tv]]],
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
            ]
        ],
        [
            aarch64,
            [
                'if',
                ['>', ['+', start, 16], slen],
                [
                    '$x9',
                    [pos, start],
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
                            '$x12',
                            [vred, min, [vor, e0, e1]],
                            [
                                '$x9',
                                [at, ['-', ['ptr->i64', cur], ['ptr->i64', sp]], m0, [vmask, e0]],
                                ['$x14', ['!=', m0, 0], ['fix-word', [shl, ['+', at, [ctz, m0]], 3]]],
                                [ret, ['fix-word', [shl, ['$x40', at, 16, [ctz, [vmask, e1]]], 3]]]
                            ]
                        ]
                    ],
                    ['set!', cur, ['ptr+', cur, 32]],
                    ['set!', k, ['-', k, 1]]
                ],
                [
                    '$x9',
                    [pos, ['-', ['ptr->i64', cur], ['ptr->i64', sp]]],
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
    ]]].

%% Builds the 4-splat whitespace classifier expression `(vor (vor (veq v k0) (veq v k1)) (vor (veq v k2) (veq v k3)))`.
% local
xa_air_rt_w1d_ws_pred(V) ->
    xa_air_rt_tmpl_s1(
        [vor, [vor, [veq, '$x0', k0], [veq, '$x0', k1]], [vor, [veq, '$x0', k2], [veq, '$x0', k3]]],
        '$x0',
        V
    ).

%% Builds the shared 16-byte loop + masked overlapping tail arm of `rt_w1x_skip_ws_avx` for Windows SSE2 and AArch64 NEON.
% local
xa_air_rt_w1d_skip_ws_16b_arm(LoopCheck) ->
    Wp = xa_air_rt_w1d_ws_pred(v),
    xa_air_rt_tmpl_s2(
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
                '$x0',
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
                        [m, i64, ['and', ['xor', [vmask, '$x1'], 65535], [load, i64, hm, [shl, ['-', pos, last], 3]]]]
                    ],
                    ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', last, [ctz, m]], 3]]]]
                ]
            ],
            [ret, ['fix-word', [shl, slen, 3]]]
        ],
        ['$x0', '$x1'],
        LoopCheck,
        Wp
    ).

%% Part 8b of the register-resident SIMD kernel bundle: `rt_w1x_skip_ws_avx`.
% local
xa_air_rt_w1d_simd_part_08b() ->
    Wp = xa_air_rt_w1d_ws_pred(v),
    xa_air_rt_tmpl_subst(
        [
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
                                [cur, ptr, ['ptr+', sp, pos]],
                                [k, i64, [shr, ['-', slen, pos], 6]]
                            ],
                            [
                                while,
                                ['>', k, 0],
                                [
                                    'let*',
                                    [
                                        [v0, [vec, i8, 32], [vload, [vec, i8, 32], cur, 0]],
                                        [v1, [vec, i8, 32], [vload, [vec, i8, 32], cur, 32]],
                                        [m0, i64, [vmask, '$x0']],
                                        [m1, i64, [vmask, '$x1']]
                                    ],
                                    [
                                        'if',
                                        ['!=', ['and', m0, m1], all],
                                        [
                                            'let',
                                            [[at, i64, ['-', ['ptr->i64', cur], ['ptr->i64', sp]]]],
                                            [vzeroupper],
                                            ['if', ['!=', m0, all], [ret, ['fix-word', [shl, ['+', at, [ctz, ['xor', m0, all]]], 3]]]],
                                            [ret, ['fix-word', [shl, ['+', ['+', at, 32], [ctz, ['xor', m1, all]]], 3]]]
                                        ]
                                    ]
                                ],
                                ['set!', cur, ['ptr+', cur, 64]],
                                ['set!', k, ['-', k, 1]]
                            ],
                            ['set!', pos, ['-', ['ptr->i64', cur], ['ptr->i64', sp]]],
                            [
                                'if',
                                ['<=', ['+', pos, 32], slen],
                                [
                                    'let*',
                                    [[v, [vec, i8, 32], [vload, [vec, i8, 32], cur, 0]], [m, i64, [vmask, '$x2']]],
                                    [
                                        'if',
                                        ['!=', m, all],
                                        [progn, [vzeroupper], [ret, ['fix-word', [shl, ['+', pos, [ctz, ['xor', m, all]]], 3]]]]
                                    ],
                                    ['set!', pos, ['+', pos, 32]]
                                ]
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
                                        [m, i64, ['and', ['xor', [vmask, '$x2'], all], [load, i64, hm, [shl, ['-', pos, last], 3]]]]
                                    ],
                                    ['if', ['!=', m, 0], [progn, [vzeroupper], [ret, ['fix-word', [shl, ['+', last, [ctz, m]], 3]]]]]
                                ]
                            ],
                            [vzeroupper],
                            [ret, ['fix-word', [shl, slen, 3]]]
                        ]
                    ],
                    [windows, '$x3'],
                    [aarch64, '$x4'],
                    [portable, [ret, [nil]]]
                ]
            ]
        ],
        ['$x0', '$x1', '$x2', '$x3', '$x4'],
        [
            xa_air_rt_w1d_ws_pred(v0),
            xa_air_rt_w1d_ws_pred(v1),
            Wp,
            xa_air_rt_w1d_skip_ws_16b_arm(
                xa_air_rt_tmpl_s1(
                    [
                        'let*',
                        [[v, [vec, i8, 16], [vload, [vec, i8, 16], cur, 0]], [m, i64, ['xor', [vmask, '$x0'], 65535]]],
                        ['if', ['!=', m, 0], [ret, ['fix-word', [shl, ['+', pos, [ctz, m]], 3]]]]
                    ],
                    '$x0',
                    Wp
                )
            ),
            xa_air_rt_w1d_skip_ws_16b_arm(
                xa_air_rt_tmpl_s1(
                    [
                        'let*',
                        [[v, [vec, i8, 16], [vload, [vec, i8, 16], cur, 0]], [w, [vec, i8, 16], '$x0']],
                        [
                            'if',
                            ['==', [vred, max, w], 0],
                            [ret, ['fix-word', [shl, ['+', pos, [ctz, ['xor', [vmask, w], 65535]]], 3]]]
                        ]
                    ],
                    '$x0',
                    Wp
                )
            )
        ]
    ).

%% Builds the candidate bitmask LUT confirmation loop for `rt_w1x_scan_atom_avx`.
% local
xa_air_rt_w1d_atom_confirm(Mvar, BaseExpr, VzP) ->
    xa_air_rt_tmpl_s3(
        [
            while,
            ['!=', '$x0', 0],
            [
                'let',
                [[idx, i64, ['+', '$x1', [ctz, '$x0']]]],
                ['if', ['!=', [zext, i64, [load, i8, lut, [zext, i64, [load, i8, sp, idx]]]], 0], '$x2'],
                ['set!', '$x0', ['and', '$x0', ['-', '$x0', 1]]]
            ]
        ],
        ['$x0', '$x1', '$x2'],
        Mvar,
        BaseExpr,
        case al_truthy(VzP) of
            true -> [progn, [vzeroupper], [ret, ['fix-word', [shl, idx, 3]]]];
            false -> [ret, ['fix-word', [shl, idx, 3]]]
        end
    ).

%% Builds the shared 16-byte Windows SSE2 / AArch64 NEON arm of `rt_w1x_scan_atom_avx`.
% local
xa_air_rt_w1d_scan_atom_16b_arm(LoopBody) ->
    Cls = [vor, [vor, [vadd, v, k211], v], [vor, [veq, v, k59], [veq, v, k96]]],
    xa_air_rt_tmpl_s3(
        [
            'let*',
            [
                [ak, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_atom_k"]]]],
                [k211, [vec, i8, 16], [vload, [vec, i8, 16], ak, 0]],
                [k59, [vec, i8, 16], [vload, [vec, i8, 16], ak, 32]],
                [k96, [vec, i8, 16], [vload, [vec, i8, 16], ak, 64]],
                [lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_delim"]]]]
            ],
            [while, ['<=', ['+', pos, 16], slen], '$x0', ['set!', pos, ['+', pos, 16]]],
            [
                'if',
                ['<', pos, slen],
                [
                    'let*',
                    [
                        [last, i64, ['-', slen, 16]],
                        [v, [vec, i8, 16], [vload, [vec, i8, 16], sp, last]],
                        [hm, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_hmask"]]]],
                        [m, i64, ['and', [vmask, '$x1'], [load, i64, hm, [shl, ['-', pos, last], 3]]]]
                    ],
                    '$x2'
                ]
            ],
            [ret, ['fix-word', [shl, slen, 3]]]
        ],
        ['$x0', '$x1', '$x2'],
        LoopBody,
        Cls,
        xa_air_rt_w1d_atom_confirm(m, last, nil)
    ).

%% Part 9 of the register-resident SIMD kernel bundle: `rt_w1x_scan_atom_avx`.
% local
xa_air_rt_w1d_simd_part_09() ->
    Cls16 = [vor, [vor, [vadd, v, k211], v], [vor, [veq, v, k59], [veq, v, k96]]],
    xa_air_rt_tmpl_subst(
        [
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
                                [ak, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_atom_k"]]]],
                                [c45, i64, ['or', 45, ['and', pos, 0]]],
                                [k45, [vec, i8, 32], [vbcast, [vec, i8, 32], c45]],
                                [k59, [vec, i8, 32], [vload, [vec, i8, 32], ak, 32]],
                                [k96, [vec, i8, 32], [vload, [vec, i8, 32], ak, 64]],
                                [lut, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_lut_delim"]]]]
                            ],
                            [
                                while,
                                ['<=', ['+', pos, 64], slen],
                                [
                                    'let*',
                                    [
                                        [v0, [vec, i8, 32], [vload, [vec, i8, 32], sp, pos]],
                                        [v1, [vec, i8, 32], [vload, [vec, i8, 32], sp, ['+', pos, 32]]],
                                        [a0, [vec, i8, 32], [vor, [vgt, k45, v0], [vor, [veq, v0, k59], [veq, v0, k96]]]],
                                        [a1, [vec, i8, 32], [vor, [vgt, k45, v1], [vor, [veq, v1, k59], [veq, v1, k96]]]]
                                    ],
                                    [
                                        'if',
                                        ['!=', [vmask, [vor, a0, a1]], 0],
                                        ['let', [[m0, i64, [vmask, a0]]], '$x0', ['let', [[m1, i64, [vmask, a1]]], '$x1']]
                                    ]
                                ],
                                ['set!', pos, ['+', pos, 64]]
                            ],
                            [
                                'if',
                                ['<=', ['+', pos, 32], slen],
                                [
                                    'let*',
                                    [
                                        [v, [vec, i8, 32], [vload, [vec, i8, 32], sp, pos]],
                                        [m, i64, [vmask, [vor, [vgt, k45, v], [vor, [veq, v, k59], [veq, v, k96]]]]]
                                    ],
                                    '$x2',
                                    ['set!', pos, ['+', pos, 32]]
                                ]
                            ],
                            [
                                'if',
                                ['<', pos, slen],
                                [
                                    'let*',
                                    [
                                        [last, i64, ['-', slen, 32]],
                                        [v, [vec, i8, 32], [vload, [vec, i8, 32], sp, last]],
                                        [hm, ptr, ['i64->ptr', ['val->i64', [data, "rt_d_simd_hmask"]]]],
                                        [
                                            m,
                                            i64,
                                            [
                                                'and',
                                                [vmask, [vor, [vgt, k45, v], [vor, [veq, v, k59], [veq, v, k96]]]],
                                                [load, i64, hm, [shl, ['-', pos, last], 3]]
                                            ]
                                        ]
                                    ],
                                    '$x3'
                                ]
                            ],
                            [vzeroupper],
                            [ret, ['fix-word', [shl, slen, 3]]]
                        ]
                    ],
                    [windows, '$x4'],
                    [aarch64, '$x5'],
                    [portable, [ret, [nil]]]
                ]
            ]
        ],
        ['$x0', '$x1', '$x2', '$x3', '$x4', '$x5'],
        [
            xa_air_rt_w1d_atom_confirm(m0, pos, true),
            xa_air_rt_w1d_atom_confirm(m1, ['+', pos, 32], true),
            xa_air_rt_w1d_atom_confirm(m, pos, true),
            xa_air_rt_w1d_atom_confirm(m, last, true),
            xa_air_rt_w1d_scan_atom_16b_arm(
                xa_air_rt_tmpl_s2(
                    ['let*', [[v, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]], [m, i64, [vmask, '$x0']]], '$x1'],
                    ['$x0', '$x1'],
                    Cls16,
                    xa_air_rt_w1d_atom_confirm(m, pos, nil)
                )
            ),
            xa_air_rt_w1d_scan_atom_16b_arm(
                xa_air_rt_tmpl_s2(
                    [
                        'let*',
                        [[v, [vec, i8, 16], [vload, [vec, i8, 16], sp, pos]], [acc, [vec, i8, 16], '$x0']],
                        ['if', ['<', [vred, min, acc], 0], ['let', [[m, i64, [vmask, acc]]], '$x1']]
                    ],
                    ['$x0', '$x1'],
                    Cls16,
                    xa_air_rt_w1d_atom_confirm(m, pos, nil)
                )
            )
        ]
    ).

%% Returns the register-resident SIMD kernels behind the f64/f32/i32/u8 vector primitives and byte scans. Each keeps the
%% exact lane grouping and reduction order of its portable caller, so results are
%% bit-identical; 256-bit (AVX2) regions end in a single vzeroupper. AArch64 mirrors the AVX2+FMA order
%% (rt_has_avx2_fma = 1): the `_avx` routines carry 128-bit NEON arms of the same order and the 16-byte SSE2 bodies
%% double as NEON arms (xa-air-rt-w1d-a64-shared). Only the x86-64 and aarch64 arms of the callers' `impl` forms reach
%% them, so their portable arms are unreachable stubs.
%% AVX2 range-filter count & write kernels for i32-vec (8/16 lanes per iter via vpcmpgtd + vmovmskps).
% local
xa_air_rt_w1d_simd_filter_i32() ->
    [[
        routine,
        "rt_w1x_i32_filter_count_avx",
        [[vp, ptr], ['$x7', lo, hi, mn, mx]],
        i64,
        [
            impl,
            [
                'x86-64',
                [
                    'let',
                    [
                        [vmn, [vec, i32, 8], [vbcast, [vec, i32, 8], mn]],
                        [vmx, [vec, i32, 8], [vbcast, [vec, i32, 8], mx]],
                        [cur, ptr, ['ptr+', vp, [shl, lo, 2]]],
                        ['$x2', i, lo, lim16, ['-', hi, 15], k, 0]
                    ],
                    [
                        while,
                        ['<', i, lim16],
                        [
                            'let*',
                            [
                                [x0, [vec, i32, 8], [vload, [vec, i32, 8], cur, 0]],
                                [x1, [vec, i32, 8], [vload, [vec, i32, 8], cur, 32]],
                                [
                                    '$x2',
                                    m0,
                                    ['xor', [vmask, [vor, [vgt, vmn, x0], [vgt, x0, vmx]]], 255],
                                    m1,
                                    ['xor', [vmask, [vor, [vgt, vmn, x1], [vgt, x1, vmx]]], 255]
                                ]
                            ],
                            ['$x23', k, [popcnt, ['$x20', m0, m1, 8]]],
                            ['set!', cur, ['ptr+', cur, 64]],
                            ['set!', i, ['+', i, 16]]
                        ]
                    ],
                    [vzeroupper],
                    [
                        'let',
                        [[span, i64, ['-', mx, mn]]],
                        [
                            while,
                            ['<', i, hi],
                            ['$x23', k, [select, ['u<=', ['-', [sext, i64, [loadx, i32, vp, i, 4, 0]], mn], span], 1, 0]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret, k]
                ]
            ],
            [
                aarch64,
                [
                    'let',
                    [
                        [vmn, [vec, i32, 4], [vbcast, [vec, i32, 4], mn]],
                        [vmx, [vec, i32, 4], [vbcast, [vec, i32, 4], mx]],
                        [cur, ptr, ['ptr+', vp, [shl, lo, 2]]],
                        ['$x2', i, lo, lim8, ['-', hi, 7], k, 0]
                    ],
                    [
                        while,
                        ['<', i, lim8],
                        [
                            'let*',
                            [
                                [x0, [vec, i32, 4], [vload, [vec, i32, 4], cur, 0]],
                                [x1, [vec, i32, 4], [vload, [vec, i32, 4], cur, 16]],
                                [
                                    '$x2',
                                    m0,
                                    ['xor', [vmask, [vor, [vgt, vmn, x0], [vgt, x0, vmx]]], 15],
                                    m1,
                                    ['xor', [vmask, [vor, [vgt, vmn, x1], [vgt, x1, vmx]]], 15]
                                ]
                            ],
                            ['$x23', k, [popcnt, ['or', m0, [shl, m1, 4]]]],
                            ['set!', cur, ['ptr+', cur, 32]],
                            ['set!', i, ['+', i, 8]]
                        ]
                    ],
                    [
                        'let',
                        [[span, i64, ['-', mx, mn]]],
                        [
                            while,
                            ['<', i, hi],
                            ['$x23', k, [select, ['u<=', ['-', [sext, i64, [loadx, i32, vp, i, 4, 0]], mn], span], 1, 0]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret, k]
                ]
            ],
            [portable, [ret, 0]]
        ]
    ], [
        routine,
        "rt_w1x_i32_filter_write_avx",
        [[vp, ptr], [dst, ptr], ['$x7', lo, hi, mn, mx, k_lim]],
        i64,
        [
            impl,
            [
                'x86-64',
                [
                    'let',
                    [
                        [vmn, [vec, i32, 8], [vbcast, [vec, i32, 8], mn]],
                        [vmx, [vec, i32, 8], [vbcast, [vec, i32, 8], mx]],
                        [lut, i64, ['val->i64', [data, "rt_d_mask8_idx"]]],
                        [cur, ptr, ['ptr+', vp, [shl, lo, 2]]],
                        ['$x2', i, lo, lim8, ['-', hi, 7], k, 0]
                    ],
                    [
                        while,
                        ['<', i, lim8],
                        [
                            'let*',
                            [
                                [x0, [vec, i32, 8], [vload, [vec, i32, 8], cur, 0]],
                                [m, i64, ['xor', [vmask, [vor, [vgt, vmn, x0], [vgt, x0, vmx]]], 255]]
                            ],
                            [
                                '$x12',
                                m,
                                [
                                    '$x9',
                                    [cnt, [popcnt, m], w, ['$x6', ['+', lut, [shl, m, 3]], 0]],
                                    [
                                        'if',
                                        ['u<=', ['+', k, 8], k_lim],
                                        [
                                            progn,
                                            [storex, i32, dst, k, 4, 0, [trunc, i32, ['+', i, ['and', w, 7]]]],
                                            [storex, i32, dst, k, 4, 4, [trunc, i32, ['+', i, ['and', [shr, w, 8], 7]]]],
                                            [storex, i32, dst, k, 4, 8, [trunc, i32, ['+', i, ['and', [shr, w, 16], 7]]]],
                                            [storex, i32, dst, k, 4, 12, [trunc, i32, ['+', i, ['and', [shr, w, 24], 7]]]],
                                            [storex, i32, dst, k, 4, 16, [trunc, i32, ['+', i, ['and', [shr, w, 32], 7]]]],
                                            [storex, i32, dst, k, 4, 20, [trunc, i32, ['+', i, ['and', [shr, w, 40], 7]]]],
                                            [storex, i32, dst, k, 4, 24, [trunc, i32, ['+', i, ['and', [shr, w, 48], 7]]]],
                                            [storex, i32, dst, k, 4, 28, [trunc, i32, ['+', i, ['and', [shr, w, 56], 7]]]],
                                            ['$x23', k, cnt]
                                        ],
                                        [
                                            'let',
                                            [['rem', i64, cnt]],
                                            [
                                                while,
                                                ['>', 'rem', 0],
                                                [storex, i32, dst, k, 4, 0, [trunc, i32, ['+', i, ['and', w, 7]]]],
                                                ['set!', w, [shr, w, 8]],
                                                ['set!', k, ['+', k, 1]],
                                                ['set!', 'rem', ['-', 'rem', 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', cur, ['ptr+', cur, 32]],
                            ['set!', i, ['+', i, 8]]
                        ]
                    ],
                    [vzeroupper],
                    [
                        'let',
                        [[span, i64, ['-', mx, mn]]],
                        [
                            while,
                            ['<', i, hi],
                            [
                                'if',
                                ['u<=', ['-', [sext, i64, [loadx, i32, vp, i, 4, 0]], mn], span],
                                [progn, [storex, i32, dst, k, 4, 0, [trunc, i32, i]], ['set!', k, ['+', k, 1]]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret, k]
                ]
            ],
            [
                aarch64,
                [
                    'let',
                    [
                        [vmn, [vec, i32, 4], [vbcast, [vec, i32, 4], mn]],
                        [vmx, [vec, i32, 4], [vbcast, [vec, i32, 4], mx]],
                        [lut, i64, ['val->i64', [data, "rt_d_mask8_idx"]]],
                        [cur, ptr, ['ptr+', vp, [shl, lo, 2]]],
                        ['$x2', i, lo, lim8, ['-', hi, 7], k, 0]
                    ],
                    [
                        while,
                        ['<', i, lim8],
                        [
                            'let*',
                            [
                                [x0, [vec, i32, 4], [vload, [vec, i32, 4], cur, 0]],
                                [x1, [vec, i32, 4], [vload, [vec, i32, 4], cur, 16]],
                                [
                                    '$x2',
                                    m0,
                                    ['xor', [vmask, [vor, [vgt, vmn, x0], [vgt, x0, vmx]]], 15],
                                    m1,
                                    ['xor', [vmask, [vor, [vgt, vmn, x1], [vgt, x1, vmx]]], 15],
                                    m,
                                    ['or', m0, [shl, m1, 4]]
                                ]
                            ],
                            [
                                '$x12',
                                m,
                                [
                                    '$x9',
                                    [cnt, [popcnt, m], w, ['$x6', ['+', lut, [shl, m, 3]], 0]],
                                    [
                                        'if',
                                        ['u<=', ['+', k, 8], k_lim],
                                        [
                                            progn,
                                            [storex, i32, dst, k, 4, 0, [trunc, i32, ['+', i, ['and', w, 7]]]],
                                            [storex, i32, dst, k, 4, 4, [trunc, i32, ['+', i, ['and', [shr, w, 8], 7]]]],
                                            [storex, i32, dst, k, 4, 8, [trunc, i32, ['+', i, ['and', [shr, w, 16], 7]]]],
                                            [storex, i32, dst, k, 4, 12, [trunc, i32, ['+', i, ['and', [shr, w, 24], 7]]]],
                                            [storex, i32, dst, k, 4, 16, [trunc, i32, ['+', i, ['and', [shr, w, 32], 7]]]],
                                            [storex, i32, dst, k, 4, 20, [trunc, i32, ['+', i, ['and', [shr, w, 40], 7]]]],
                                            [storex, i32, dst, k, 4, 24, [trunc, i32, ['+', i, ['and', [shr, w, 48], 7]]]],
                                            [storex, i32, dst, k, 4, 28, [trunc, i32, ['+', i, ['and', [shr, w, 56], 7]]]],
                                            ['$x23', k, cnt]
                                        ],
                                        [
                                            'let',
                                            [['rem', i64, cnt]],
                                            [
                                                while,
                                                ['>', 'rem', 0],
                                                [storex, i32, dst, k, 4, 0, [trunc, i32, ['+', i, ['and', w, 7]]]],
                                                ['set!', w, [shr, w, 8]],
                                                ['set!', k, ['+', k, 1]],
                                                ['set!', 'rem', ['-', 'rem', 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', cur, ['ptr+', cur, 32]],
                            ['set!', i, ['+', i, 8]]
                        ]
                    ],
                    [
                        'let',
                        [[span, i64, ['-', mx, mn]]],
                        [
                            while,
                            ['<', i, hi],
                            [
                                'if',
                                ['u<=', ['-', [sext, i64, [loadx, i32, vp, i, 4, 0]], mn], span],
                                [progn, [storex, i32, dst, k, 4, 0, [trunc, i32, i]], ['set!', k, ['+', k, 1]]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret, k]
                ]
            ],
            [portable, [ret, 0]]
        ]
    ]].

%% AVX2 32B/iter unsigned lexicographic byte comparator kernel for rt_w1d_cmp_bytes (returns -1/0/1).
% local
xa_air_rt_w1d_simd_cmp_bytes() ->
    [
        [
            routine,
            "rt_w1x_cmp_bytes_avx",
            [[pa, ptr], [pb, ptr], ['$x7', lim, tie]],
            i64,
            [
                impl,
                [
                    'x86-64',
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['<=', ['+', i, 32], lim],
                            [
                                '$x9',
                                [m, [vmask, [veq, [vload, [vec, i8, 32], pa, i], [vload, [vec, i8, 32], pb, i]]]],
                                [
                                    'if',
                                    ['!=', m, 4294967295],
                                    [
                                        '$x9',
                                        [k, ['+', i, [ctz, ['xor', m, 4294967295]]]],
                                        [vzeroupper],
                                        [ret, [select, ['<', ['$x5', pa, k], ['$x5', pb, k]], -1, 1]]
                                    ]
                                ]
                            ],
                            ['set!', i, ['+', i, 32]]
                        ],
                        [vzeroupper],
                        [
                            'if',
                            ['<=', ['+', i, 16], lim],
                            [
                                'let',
                                [[m, i64, [vmask, [veq, [vload, [vec, i8, 16], pa, i], [vload, [vec, i8, 16], pb, i]]]]],
                                [
                                    'if',
                                    ['!=', m, 65535],
                                    [
                                        '$x9',
                                        [k, ['+', i, [ctz, ['xor', m, 65535]]]],
                                        [ret, [select, ['<', ['$x5', pa, k], ['$x5', pb, k]], -1, 1]]
                                    ]
                                ],
                                ['set!', i, ['+', i, 16]]
                            ]
                        ],
                        [
                            while,
                            ['<=', ['+', i, 8], lim],
                            [
                                '$x9',
                                [wa, [load, i64, pa, i], wb, [load, i64, pb, i]],
                                [
                                    'if',
                                    ['!=', wa, wb],
                                    [
                                        '$x9',
                                        [k, ['+', i, [shr, [ctz, ['xor', wa, wb]], 3]]],
                                        [ret, [select, ['<', ['$x5', pa, k], ['$x5', pb, k]], -1, 1]]
                                    ]
                                ]
                            ],
                            ['set!', i, ['+', i, 8]]
                        ],
                        [
                            while,
                            ['<', i, lim],
                            [
                                'let',
                                [[ca, i64, [zext, i64, [load, i8, pa, i]]], [cb, i64, [zext, i64, [load, i8, pb, i]]]],
                                ['if', ['!=', ca, cb], [ret, [select, ['<', ca, cb], -1, 1]]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [ret, tie]
                    ]
                ],
                [portable, [ret, 0]]
            ]
        ]
    ].

%% Packed i32 range bitmask & f64 mul-add1 SIMD kernels (AVX2 + AArch64 NEON + x86-64 SSE2).
% local
xa_air_rt_w1d_simd_filter_i32b() ->
    [
        [
            routine,
            "rt_w1x_i32_mask_range_avx",
            [[vp, ptr], [dst, ptr], ['$x7', lo, hi, mn, mx]],
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [
                    'x86-64',
                    [
                        'let*',
                        [
                            [vmn, [vec, i32, 8], [vbcast, [vec, i32, 8], mn]],
                            [vmx, [vec, i32, 8], [vbcast, [vec, i32, 8], mx]],
                            [cur, ptr, ['ptr+', vp, [shl, lo, 2]]],
                            [dp, ptr, dst],
                            ['$x2', n, ['-', hi, lo], k, [shr, n, 4]]
                        ],
                        [
                            while,
                            ['>', k, 0],
                            [
                                'let*',
                                [
                                    [x0, [vec, i32, 8], [vload, [vec, i32, 8], cur, 0]],
                                    [x1, [vec, i32, 8], [vload, [vec, i32, 8], cur, 32]],
                                    [
                                        '$x2',
                                        m0,
                                        ['xor', [vmask, [vor, [vgt, vmn, x0], [vgt, x0, vmx]]], 255],
                                        m1,
                                        ['xor', [vmask, [vor, [vgt, vmn, x1], [vgt, x1, vmx]]], 255]
                                    ]
                                ],
                                ['$x4', dp, 0, m0],
                                ['$x4', dp, 1, m1],
                                ['$x10', dp, ['ptr+', dp, 2], cur, ['ptr+', cur, 64]],
                                ['set!', k, ['-', k, 1]]
                            ]
                        ],
                        [vzeroupper],
                        [
                            '$x9',
                            [rem_b, ['and', n, -16], span, ['-', mx, mn]],
                            [
                                while,
                                ['<', rem_b, n],
                                [
                                    '$x9',
                                    [b, 0, bit, 0, lim, [select, ['<', ['+', rem_b, 8], n], ['+', rem_b, 8], n]],
                                    [
                                        while,
                                        ['<', ['+', rem_b, bit], lim],
                                        [
                                            'if',
                                            ['u<=', ['-', [sext, i64, [loadx, i32, vp, ['+', lo, ['+', rem_b, bit]], 4, 0]], mn], span],
                                            ['set!', b, ['or', b, [shl, 1, bit]]]
                                        ],
                                        ['set!', bit, ['+', bit, 1]]
                                    ],
                                    [store, i8, dp, 0, [trunc, i8, b]],
                                    ['set!', dp, ['ptr+', dp, 1]],
                                    ['$x23', rem_b, 8]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    aarch64,
                    [
                        'let*',
                        [
                            [vmn, [vec, i32, 4], [vbcast, [vec, i32, 4], mn]],
                            [vmx, [vec, i32, 4], [vbcast, [vec, i32, 4], mx]],
                            [cur, ptr, ['ptr+', vp, [shl, lo, 2]]],
                            [dp, ptr, dst],
                            ['$x2', n, ['-', hi, lo], k, [shr, n, 3]]
                        ],
                        [
                            while,
                            ['>', k, 0],
                            [
                                'let*',
                                [
                                    [x0, [vec, i32, 4], [vload, [vec, i32, 4], cur, 0]],
                                    [x1, [vec, i32, 4], [vload, [vec, i32, 4], cur, 16]],
                                    [
                                        '$x2',
                                        m0,
                                        ['xor', [vmask, [vor, [vgt, vmn, x0], [vgt, x0, vmx]]], 15],
                                        m1,
                                        ['xor', [vmask, [vor, [vgt, vmn, x1], [vgt, x1, vmx]]], 15]
                                    ]
                                ],
                                ['$x4', dp, 0, ['or', m0, [shl, m1, 4]]],
                                ['$x10', dp, ['ptr+', dp, 1], cur, ['ptr+', cur, 32]],
                                ['set!', k, ['-', k, 1]]
                            ]
                        ],
                        [
                            '$x9',
                            ['rem', ['and', n, -8], span, ['-', mx, mn]],
                            [
                                'if',
                                ['<', 'rem', n],
                                [
                                    '$x9',
                                    [b, 0, bit, 0],
                                    [
                                        while,
                                        ['<', ['+', 'rem', bit], n],
                                        [
                                            'if',
                                            ['u<=', ['-', [sext, i64, [loadx, i32, vp, ['+', lo, ['+', 'rem', bit]], 4, 0]], mn], span],
                                            ['set!', b, ['or', b, [shl, 1, bit]]]
                                        ],
                                        ['set!', bit, ['+', bit, 1]]
                                    ],
                                    [store, i8, dp, 0, [trunc, i8, b]]
                                ]
                            ]
                        ]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_w1x_f64_mul_add1_avx",
            [[pa, ptr], [pb, ptr], [pd, ptr], [n, i64], [alpha, f64], [one, f64]],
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
                            [va, [vec, f64, 4], [vbcast, [vec, f64, 4], alpha]],
                            [v1, [vec, f64, 4], [vbcast, [vec, f64, 4], one]],
                            [ca, ptr, pa],
                            [cb, ptr, pb],
                            [cd, ptr, pd],
                            [k, i64, [shr, n, 3]]
                        ],
                        [
                            while,
                            ['>', k, 0],
                            [
                                'let',
                                [
                                    [a0, [vec, f64, 4], [vload, [vec, f64, 4], ca, 0]],
                                    [a1, [vec, f64, 4], [vload, [vec, f64, 4], ca, 32]],
                                    [b0, [vec, f64, 4], [vload, [vec, f64, 4], cb, 0]],
                                    [b1, [vec, f64, 4], [vload, [vec, f64, 4], cb, 32]]
                                ],
                                [vstore, [vec, f64, 4], cd, 0, [vmul, a0, [vadd, v1, [vmul, va, b0]]]],
                                [vstore, [vec, f64, 4], cd, 32, [vmul, a1, [vadd, v1, [vmul, va, b1]]]],
                                ['$x10', ca, ['ptr+', ca, 64], cb, ['ptr+', cb, 64], cd, ['ptr+', cd, 64]],
                                ['set!', k, ['-', k, 1]]
                            ]
                        ],
                        [vzeroupper],
                        [
                            '$x9',
                            [i, ['and', n, -8]],
                            [
                                while,
                                ['<', i, n],
                                [
                                    storex,
                                    f64,
                                    pd,
                                    i,
                                    8,
                                    0,
                                    [fmul, [loadx, f64, pa, i, 8, 0], [fadd, 1.0, [fmul, alpha, [loadx, f64, pb, i, 8, 0]]]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_w1x_f64_mul_add1_sse",
            [[pa, ptr], [pb, ptr], [pd, ptr], [n, i64], [alpha, f64], [one, f64]],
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
                            [va, [vec, f64, 2], [vbcast, [vec, f64, 2], alpha]],
                            [v1, [vec, f64, 2], [vbcast, [vec, f64, 2], one]],
                            [ca, ptr, pa],
                            [cb, ptr, pb],
                            [cd, ptr, pd],
                            [k, i64, [shr, n, 2]]
                        ],
                        [
                            while,
                            ['>', k, 0],
                            [
                                'let',
                                [
                                    [a0, [vec, f64, 2], [vload, [vec, f64, 2], ca, 0]],
                                    [a1, [vec, f64, 2], [vload, [vec, f64, 2], ca, 16]],
                                    [b0, [vec, f64, 2], [vload, [vec, f64, 2], cb, 0]],
                                    [b1, [vec, f64, 2], [vload, [vec, f64, 2], cb, 16]]
                                ],
                                [vstore, [vec, f64, 2], cd, 0, [vmul, a0, [vadd, v1, [vmul, va, b0]]]],
                                [vstore, [vec, f64, 2], cd, 16, [vmul, a1, [vadd, v1, [vmul, va, b1]]]],
                                ['$x10', ca, ['ptr+', ca, 32], cb, ['ptr+', cb, 32], cd, ['ptr+', cd, 32]],
                                ['set!', k, ['-', k, 1]]
                            ]
                        ],
                        [
                            '$x9',
                            [i, ['and', n, -4]],
                            [
                                while,
                                ['<', i, n],
                                [
                                    storex,
                                    f64,
                                    pd,
                                    i,
                                    8,
                                    0,
                                    [fmul, [loadx, f64, pa, i, 8, 0], [fadd, 1.0, [fmul, alpha, [loadx, f64, pb, i, 8, 0]]]]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ]
                ],
                [portable, [ret]]
            ]
        ]
    ].

%% Assembles all register-resident SIMD kernels behind the vector, equality, fill, and byte-scan primitives.
%% Raw compacted x64 SIMD prefix routines before mask-f64 (after share-x64-arms).
% local
xa_air_rt_w1d_x64_simd_head_raw() ->
    xa_air_rt_w1d_share_x64_arms(
        xa_air_rt_w1d_a64_shared(),
        xa_air_rt_w1d_concat(
            [
                xa_air_rt_w1d_simd_part_01_06(),
                xa_air_rt_w1d_simd_part_07(),
                xa_air_rt_w1d_simd_part_07b(),
                xa_air_rt_w1d_simd_part_08(),
                xa_air_rt_w1d_simd_part_08b(),
                xa_air_rt_w1d_simd_part_09(),
                xa_air_rt_w1d_simd_filter_i32(),
                xa_air_rt_w1d_simd_cmp_bytes(),
                xa_air_rt_w1d_simd_filter_i32b()
            ]
        ),
        nil
    ).

%% Raw compacted x64 SIMD suffix routines after mask-f64.
% local
xa_air_rt_w1d_x64_simd_extra_raw() ->
    xa_append_fast(xa_air_rt_w1d_simd_extra_a(), xa_air_rt_w1d_simd_extra_b()).

%% Public export assembling x64 SIMD routines in exact template order (eagerly expanded).
xa_air_rt_w1d_x64_simd_routines() ->
    xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_x64_ew_routines(),
            xa_air_rt_w1n_expand_list(xa_air_rt_w1d_x64_simd_head_raw(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_w1d_simd_mask_f64(),
            xa_air_rt_w1n_expand_list(xa_air_rt_w1d_x64_simd_extra_raw(), nil, xa_air_rt_w1n_stmpl(), nil)
        ]
    ).

%% Lazy x64 SIMD routines keeping ew, head, mask-f64, and extra bodies unexpanded until reachable (exact order).
xa_air_rt_w1d_x64_simd_routines_lazy() ->
    xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_x64_ew_routines_lazy(),
            xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_x64_simd_head_raw(), w2p, nil, nil),
            xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_simd_mask_f64_raw(), w1d, xa_air_rt_w1d_bytes_ntbl(), nil),
            xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_x64_simd_extra_raw(), w2p, nil, nil)
        ]
    ).

%% Maps f64 symbol `v` to its signed-orderable raw bit representation (NaN last).
% local
xa_air_rt_w1d_f64_ord(V) ->
    xa_air_rt_tmpl_s1(
        [select, ['f-ord', '$x0', '$x0'], ['f64->bits', '$x0'], 9223372036854775807],
        '$x0',
        V
    ).

%% Builds the exact IEEE total-order tie-breaker on `(k1, p1)` vs `(k2, p2)` for `rt_w1d_heap_down_max`.
% local
xa_air_rt_w1d_f64_pair_tie(K1, P1, K2, P2, ExtraBinds, TailForms) ->
    Cmp = [
        ['set!', ta, ['xor', ta, [shr, [sar, ta, 63], 1]]],
        ['set!', tb, ['xor', tb, [shr, [sar, tb, 63], 1]]],
        ['set!', d, [select, ['==', ta, tb], 0, 1]],
        ['if', ['<', ta, tb], ['set!', d, -1]]
    ],
    xa_air_rt_tmpl_subst(
        [
            'let',
            [[ta, i64, '$x0'], [tb, i64, '$x1'], ['$@', '$x2']],
            ['$@', '$x3'],
            ['if', ['==', d, 0], [progn | '$x4']],
            [
                'if',
                ['==', d, 0],
                [
                    progn,
                    ['set!', ta, ['f64->bits', '$x5']],
                    ['set!', tb, ['f64->bits', '$x6']],
                    ['set!', d, [select, ['==', ta, tb], 0, 1]],
                    ['if', ['<', ta, tb], ['set!', d, -1]]
                ]
            ],
            ['if', ['and', ['==', d, 0], ['<', ['f64->bits', '$x7'], ['f64->bits', '$x8']]], ['set!', d, -1]],
            ['$@', '$x9']
        ],
        ['$x0', '$x1', '$x2', '$x3', '$x4', '$x5', '$x6', '$x7', '$x8', '$x9'],
        [
            xa_air_rt_w1d_f64_ord(K1),
            xa_air_rt_w1d_f64_ord(K2),
            ExtraBinds,
            Cmp,
            xa_air_rt_tmpl_s2(
                [['set!', ta, '$x0'] | '$x1'],
                ['$x0', '$x1'],
                xa_air_rt_w1d_f64_ord(P1),
                xa_air_rt_tmpl_s2([['set!', tb, '$x0'] | '$x1'], ['$x0', '$x1'], xa_air_rt_w1d_f64_ord(P2), Cmp)
            ),
            K1,
            K2,
            P1,
            P2,
            TailForms
        ]
    ).

%% Beam-block checks and the pair kernels (reversal and the result max-heap sift) shared by the beam builtins.
% local
xa_air_rt_w1d_beam_core() ->
    xa_air_rt_tmpl_s2([
        [
            routine,
            "rt_w1d_beam_chk",
            [[s, val], [beam_v, val]],
            '->',
            [i64],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wb, i64, ['val->i64', beam_v]]],
                [
                    'if',
                    ['or', ['!=', ['and', ws, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', ws], -5], 248], 56]],
                    [progn, ['call-void', "rt_err_not_f64v", ws], [ret, 0]]
                ],
                ['if', ['!=', ['and', wb, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [
                    'let',
                    [[n, i64, [load, i64, ['i64->ptr', ws], 3]], [b, i64, [sar, wb, 3]]],
                    [
                        'if',
                        ['or', ['<', b, 0], ['>', b, n], ['>', ['+', b, 4], n]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, 0]]
                    ],
                    [
                        'let*',
                        [
                            [sp, ptr, ['i64->ptr', ['+', ws, 11]]],
                            [kf, f64, [loadx, f64, sp, b, 8, 0]],
                            [cf, f64, [loadx, f64, sp, b, 8, 8]],
                            [af, f64, [loadx, f64, sp, b, 8, 16]],
                            [k, i64, ['f64->i64', kf]],
                            [c, i64, ['f64->i64', cf]],
                            [a, i64, ['f64->i64', af]]
                        ],
                        [
                            'if',
                            [
                                'or',
                                ['!=', ['f64->bits', ['i64->f64', k]], ['f64->bits', kf]],
                                ['!=', ['f64->bits', ['i64->f64', c]], ['f64->bits', cf]],
                                ['!=', ['f64->bits', ['i64->f64', a]], ['f64->bits', af]],
                                ['<', k, 0],
                                ['<', c, 0],
                                ['<', a, 0],
                                ['>', c, a],
                                ['>', k, n],
                                ['>', a, n],
                                ['>', ['+', ['+', b, 4], [shl, ['+', k, a], 1]], n]
                            ],
                            [progn, ['call-void', "rt_prim_oob"], [ret, 0]]
                        ],
                        [ret, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_pairs_reverse",
            [[h, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[hp, ptr, ['i64->ptr', h]], [i, i64, 0], [j, i64, ['-', n, 1]]],
                [
                    while,
                    ['<', i, j],
                    [
                        'let',
                        [[ka, f64, [loadx, f64, hp, i, 16, 0]], [pa, f64, [loadx, f64, hp, i, 16, 8]]],
                        [storex, f64, hp, i, 16, 0, [loadx, f64, hp, j, 16, 0]],
                        [storex, f64, hp, i, 16, 8, [loadx, f64, hp, j, 16, 8]],
                        [storex, f64, hp, j, 16, 0, ka],
                        [storex, f64, hp, j, 16, 8, pa]
                    ],
                    ['set!', i, ['+', i, 1]],
                    ['set!', j, ['-', j, 1]]
                ],
                [ret]
            ]
        ],
        [
            routine,
            "rt_w1d_heap_down_max",
            [[h, i64], [n, i64], [i, i64], [key, f64], [pay, f64], [e, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [pe, i64, ['+', h, [shl, n, 4]]],
                    [dh, i64, ['-', 16, h]],
                    [pj, i64, ['+', h, [shl, i, 4]]],
                    [pl, i64, ['+', ['+', pj, pj], dh]],
                    [x, f64, key],
                    [y, f64, pay],
                    [left, i64, e]
                ],
                [
                    while,
                    ['>=', left, 0],
                    [
                        while,
                        ['u<', pl, pe],
                        [
                            'let',
                            [[pc, i64, pl], [tie, i64, 0]],
                            [
                                'if',
                                ['<', ['+', pl, 16], pe],
                                [
                                    'let',
                                    [[ck, f64, [load, f64, ['i64->ptr', pl], 0]], [rk, f64, [load, f64, ['i64->ptr', pl], 16]]],
                                    ['set!', tie, [select, ['f<', ck, rk], 0, [select, ['f<', rk, ck], 0, 1]]],
                                    ['set!', pc, [select, ['f<', ck, rk], ['+', pl, 16], pl]]
                                ]
                            ],
                            [
                                'let',
                                [[ck, f64, [load, f64, ['i64->ptr', pc], 0]]],
                                [
                                    'if',
                                    ['and', ['==', tie, 0], ['f<', x, ck]],
                                    [
                                        progn,
                                        [store, f64, ['i64->ptr', pj], 0, ck],
                                        [store, f64, ['i64->ptr', pj], 8, [load, f64, ['i64->ptr', pc], 8]],
                                        ['set!', pj, pc],
                                        ['set!', pl, ['+', ['+', pc, pc], dh]]
                                    ],
                                    ['set!', pl, [select, ['and', ['==', tie, 0], ['f<', ck, x]], pe, ['-', 0, pl]]]
                                ]
                            ]
                        ]
                    ],
                    ['if', ['<', pl, 0], ['set!', pl, ['-', 0, pl]]],
                    [
                        while,
                        ['<', pl, pe],
                        [
                            'let',
                            [[pc, i64, pl], [d, i64, 1]],
                            [
                                'if',
                                ['<', ['+', pl, 16], pe],
                                [
                                    'let',
                                    [[ck, f64, [load, f64, ['i64->ptr', pl], 0]], [rk, f64, [load, f64, ['i64->ptr', pl], 16]]],
                                    [
                                        'if',
                                        ['==', ['or', [select, ['f<', ck, rk], 1, 0], [select, ['f<', rk, ck], 1, 0]], 0],
                                        '$x0',
                                        ['set!', pc, [select, ['f<', ck, rk], ['+', pl, 16], pl]]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[ck, f64, [load, f64, ['i64->ptr', pc], 0]]],
                                ['set!', d, 1],
                                ['if', ['f<', x, ck], ['set!', d, -1], ['if', ['not', ['f<', ck, x]], '$x1']],
                                [
                                    'if',
                                    ['<', d, 0],
                                    [
                                        progn,
                                        [store, f64, ['i64->ptr', pj], 0, ck],
                                        [store, f64, ['i64->ptr', pj], 8, [load, f64, ['i64->ptr', pc], 8]],
                                        ['set!', pj, pc],
                                        ['set!', pl, ['+', ['+', pc, pc], dh]]
                                    ],
                                    ['set!', pl, pe]
                                ]
                            ]
                        ]
                    ],
                    [store, f64, ['i64->ptr', pj], 0, x],
                    [store, f64, ['i64->ptr', pj], 8, y],
                    ['set!', left, ['-', left, 1]],
                    [
                        'if',
                        ['>=', left, 0],
                        [
                            progn,
                            ['set!', pe, ['-', pe, 16]],
                            ['set!', pj, ['-', 16, dh]],
                            ['set!', x, [load, f64, ['i64->ptr', pe], 0]],
                            ['set!', y, [load, f64, ['i64->ptr', pe], 8]],
                            [store, f64, ['i64->ptr', pe], 0, [load, f64, ['i64->ptr', pj], 0]],
                            [store, f64, ['i64->ptr', pe], 8, [load, f64, ['i64->ptr', pj], 8]],
                            ['set!', pl, ['+', pj, 16]]
                        ]
                    ]
                ],
                [ret]
            ]
        ]
    ], ['$x0', '$x1'], xa_air_rt_w1d_f64_pair_tie(
        ck,
        cp,
        rk,
        rp,
        [[cp, f64, [load, f64, ['i64->ptr', pl], 8]], [rp, f64, [load, f64, ['i64->ptr', pl], 24]]],
        [['set!', pc, [select, ['<', d, 0], ['+', pl, 16], pl]]]
    ), xa_air_rt_w1d_f64_pair_tie(x, y, ck, cp, [[cp, f64, [load, f64, ['i64->ptr', pc], 8]]], nil)).

%% Builds a pair-heap sift-up insertion block for candidate min-heap (`cp`, `f>`, `cn`) or result max-heap (`rp`, `f<`, `rn`).
% local
xa_air_rt_w1d_heap_sift_up(PtrSym, CmpOp, CntSym) ->
    xa_air_rt_tmpl_s3(
        [
            'let',
            [[j, i64, '$x0'], [go, i64, 1]],
            [
                while,
                ['and', ['!=', go, 0], ['>', j, 0]],
                [
                    'let',
                    [[pj, i64, [shr, ['-', j, 1], 1]]],
                    [
                        'if',
                        ['$x1', [loadx, f64, '$x2', pj, 16, 0], key],
                        [
                            progn,
                            [storex, f64, '$x2', j, 16, 0, [loadx, f64, '$x2', pj, 16, 0]],
                            [storex, f64, '$x2', j, 16, 8, [loadx, f64, '$x2', pj, 16, 8]],
                            ['set!', j, pj]
                        ],
                        ['set!', go, 0]
                    ]
                ]
            ],
            [storex, f64, '$x2', j, 16, 0, key],
            [storex, f64, '$x2', j, 16, 8, pf],
            ['set!', '$x0', ['+', '$x0', 1]]
        ],
        ['$x0', '$x1', '$x2'],
        CntSym,
        CmpOp,
        PtrSym
    ).

%% Builds a pair-heap sift-down loop for result max-heap (`rp`, `f>`, `k`) or candidate min-heap (`hp`, `f<`, `n`).
% local
xa_air_rt_w1d_heap_sift_down_loop(PtrSym, CmpOp, LimSym) ->
    xa_air_rt_tmpl_s3(
        [
            while,
            ['!=', go, 0],
            [
                'let',
                [[l, i64, ['+', [shl, j, 1], 1]]],
                [
                    'if',
                    ['>=', l, '$x0'],
                    ['set!', go, 0],
                    [
                        'let*',
                        [
                            [
                                c,
                                i64,
                                [
                                    'if',
                                    ['<', ['+', l, 1], '$x0'],
                                    [
                                        select,
                                        ['$x1', [loadx, f64, '$x2', ['+', l, 1], 16, 0], [loadx, f64, '$x2', l, 16, 0]],
                                        ['+', l, 1],
                                        l
                                    ],
                                    l
                                ]
                            ],
                            [ck, f64, [loadx, f64, '$x2', c, 16, 0]]
                        ],
                        [
                            'if',
                            ['$x1', ck, key],
                            [
                                progn,
                                [storex, f64, '$x2', j, 16, 0, ck],
                                [storex, f64, '$x2', j, 16, 8, [loadx, f64, '$x2', c, 16, 8]],
                                ['set!', j, c]
                            ],
                            ['set!', go, 0]
                        ]
                    ]
                ]
            ]
        ],
        ['$x0', '$x1', '$x2'],
        LimSym,
        CmpOp,
        PtrSym
    ).

%% Beam merge kernels: keys and payloads into a beam block's result heap and candidate heap (min-heap sift).
% local
xa_air_rt_w1d_beam_merge() ->
    xa_air_rt_tmpl_s4(
        [
            [
                routine,
                "rt_w1d_beam_merge_run",
                [[ws, i64], [ko, i64], [wi, i64], [io, i64], [cnt, i64], [b, i64], [wk, i64]],
                '->',
                nil,
                [attrs, noguard],
                [
                    'call-void',
                    "rt_w1d_beam_merge_core",
                    ws,
                    ['+', ['+', ws, 11], [shl, ko, 3]],
                    ['if', ['==', [load, i64, ['i64->ptr', wi], 3], 0], 0, ['+', ['+', wi, 11], [shl, io, 2]]],
                    io,
                    cnt,
                    b,
                    wk
                ],
                [ret]
            ],
            [
                routine,
                "rt_w1d_beam_merge_core",
                [[ws, i64], [kp, i64], [ip, i64], [io, i64], [cnt, i64], [b, i64], [wk, i64]],
                '->',
                nil,
                [attrs, noguard],
                [
                    'let*',
                    [
                        [sp, ptr, ['i64->ptr', ['+', ws, 11]]],
                        [k, i64, ['f64->i64', [loadx, f64, sp, b, 8, 0]]],
                        [cn, i64, ['f64->i64', [loadx, f64, sp, b, 8, 8]]],
                        [ccap, i64, ['f64->i64', [loadx, f64, sp, b, 8, 16]]],
                        [rn, i64, ['f64->i64', [loadx, f64, sp, b, 8, 24]]],
                        [rb, i64, ['+', ['+', ws, 11], [shl, ['+', b, 4], 3]]],
                        [rp, ptr, ['i64->ptr', rb]],
                        [cp, ptr, ['i64->ptr', ['+', rb, [shl, k, 4]]]],
                        [nk, i64, [load, i64, ['i64->ptr', wk], 3]],
                        [i, i64, 0]
                    ],
                    ['if', ['or', ['<', rn, 0], ['>', rn, k]], ['set!', rn, k]],
                    ['if', ['<=', k, 0], ['set!', i, cnt]],
                    [
                        while,
                        ['<', i, cnt],
                        [
                            'let',
                            [[kr, f64, [loadx, f64, ['i64->ptr', kp], i, 8, 0]]],
                            [
                                'if',
                                ['or', ['<', rn, k], ['f<', kr, [load, f64, rp, 0]]],
                                [
                                    'let*',
                                    [
                                        [key, f64, ['if', ['f==', kr, kr], kr, ['bits->f64', 9218868437227405312]]],
                                        [p, i64, ['if', ['==', ip, 0], ['+', io, i], [sext, i64, [loadx, i32, ['i64->ptr', ip], i, 4, 0]]]],
                                        [pf, f64, ['i64->f64', p]]
                                    ],
                                    ['if', ['<', cn, ccap], '$x0'],
                                    [
                                        'if',
                                        ['or', ['==', nk, 0], ['==', [zext, i64, [loadx, i8, ['i64->ptr', ['+', wk, 11]], p, 1, 0]], 0]],
                                        [
                                            'if',
                                            ['<', rn, k],
                                            '$x1',
                                            [
                                                'let',
                                                [[j, i64, 0], [go, i64, 1]],
                                                '$x2',
                                                [storex, f64, rp, j, 16, 0, key],
                                                [storex, f64, rp, j, 16, 8, pf]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [storex, f64, sp, b, 8, 8, ['i64->f64', cn]],
                    [storex, f64, sp, b, 8, 24, ['i64->f64', rn]],
                    [ret]
                ]
            ],
            [
                routine,
                "rt_w1d_heap_down_min",
                [[h, i64], [n, i64], [i, i64], [key, f64], [pay, f64]],
                '->',
                nil,
                [attrs, noguard],
                [
                    'let',
                    [[hp, ptr, ['i64->ptr', h]], [j, i64, i], [go, i64, 1]],
                    '$x3',
                    [storex, f64, hp, j, 16, 0, key],
                    [storex, f64, hp, j, 16, 8, pay],
                    [ret]
                ]
            ]
        ],
        ['$x0', '$x1', '$x2', '$x3'],
        xa_air_rt_w1d_heap_sift_up(cp, 'f>', cn),
        xa_air_rt_w1d_heap_sift_up(rp, 'f<', rn),
        xa_air_rt_w1d_heap_sift_down_loop(rp, 'f>', k),
        xa_air_rt_w1d_heap_sift_down_loop(hp, 'f<', n)
    ).

%% Beam-block argument checks and in-place runners.
% local
xa_air_rt_w1d_beam_run() ->
    [
        [
            routine,
            "rt_w1d_f64v_copy",
            [[s, val]],
            '->',
            [val],
            [
                '$x8',
                [
                    n,
                    [load, i64, ['i64->ptr', ['val->i64', s]], 3],
                    totb,
                    ['+', 16, [shl, n, 3]],
                    p,
                    [call, "rt_alloc", totb]
                ],
                [memcpy, ['i64->ptr', p], ['i64->ptr', ['-', ['val->i64', s], 5]], totb],
                [store, i64, ['i64->ptr', p], 0, ['or', [shl, totb, 8], 56]],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_w1d_f64v_inplace",
            [[s, val]],
            i64,
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                [
                    'if',
                    [
                        'or',
                        ['==', ['tc-load', sandbox], 2],
                        ['!=', ['and', ws, 7], 5],
                        ['!=', ['and', [load, i64, ['i64->ptr', ws], -5], 248], 56]
                    ],
                    [ret, 0]
                ],
                [ret, [call, "rt_w1d_vec_writable", ['-', ws, 5]]]
            ]
        ],
        [
            routine,
            "rt_w1d_beam_reset_chk",
            [[s, val], [beam_v, val], [k_v, val], [a_v, val]],
            '->',
            [i64],
            [
                '$x9',
                [ws, ['val->i64', s], wb, ['val->i64', beam_v], wk, ['val->i64', k_v], wa, ['val->i64', a_v]],
                [
                    'if',
                    ['or', ['!=', ['and', ws, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', ws], -5], 248], 56]],
                    [progn, ['call-void', "rt_err_not_f64v", ws], [ret, 0]]
                ],
                ['$x12', ['and', ['or', wb, ['or', wk, wa]], 7], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [
                    '$x9',
                    [n, [load, i64, ['i64->ptr', ws], 3], b, [sar, wb, 3], k, [sar, wk, 3], a, [sar, wa, 3]],
                    [
                        'if',
                        [
                            'or',
                            ['<', b, 0],
                            ['<', k, 0],
                            ['<', a, 0],
                            ['>', b, n],
                            ['>', k, n],
                            ['>', a, n],
                            ['>', ['+', ['+', b, 4], [shl, ['+', k, a], 1]], n]
                        ],
                        [progn, ['call-void', "rt_prim_oob"], [ret, 0]]
                    ],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', k, 1]]],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_beam_reset_run",
            [['$x7', ws, b, k, a]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [sp, ptr, ['i64->ptr', ['+', ws, 11]]],
                    [p, ptr, ['i64->ptr', ['+', ['+', ws, 11], [shl, ['+', b, 4], 3]]]],
                    [big, f64, [f, 1.0e+300]],
                    [neg, f64, [f, -1.0]],
                    [i, i64, 0]
                ],
                [storex, f64, sp, b, 8, 0, ['i64->f64', k]],
                [storex, f64, sp, b, 8, 8, [f, 0.0]],
                [storex, f64, sp, b, 8, 16, ['i64->f64', a]],
                [storex, f64, sp, b, 8, 24, [f, 0.0]],
                [
                    while,
                    ['<', i, k],
                    [store, f64, p, 0, big],
                    [store, f64, p, 8, neg],
                    ['set!', p, ['ptr+', p, 16]],
                    ['set!', i, ['+', i, 1]]
                ],
                [ret]
            ]
        ],
        [
            routine,
            "rt_w1d_beam_merge_chk",
            [[s, val], [ko_v, val], [ids, val], [io_v, val], [cnt_v, val], [beam_v, val], [skip, val]],
            '->',
            [i64],
            ['if', ['==', [call, "rt_w1d_beam_chk", s, beam_v], 0], [ret, 0]],
            [
                '$x9',
                [
                    wi,
                    ['val->i64', ids],
                    wk,
                    ['val->i64', skip],
                    wo,
                    ['val->i64', ko_v],
                    wio,
                    ['val->i64', io_v],
                    wc,
                    ['val->i64', cnt_v]
                ],
                [
                    'if',
                    ['or', ['!=', ['and', wi, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wi], -5], 248], 184]],
                    [progn, ['call-void', "rt_err_not_i32v", wi], [ret, 0]]
                ],
                [
                    '$x11',
                    ['or', ['!=', ['and', wk, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', wk], -5], 248], 248]],
                    ['call-void', "rt_err_not_u8v", wk],
                    [ret, 0]
                ],
                [
                    '$x12',
                    ['and', ['or', wo, ['or', wio, wc]], 7],
                    [progn, ['call-void', "rt_err_not_num"], [ret, 0]]
                ],
                [
                    '$x9',
                    [
                        n,
                        [load, i64, ['i64->ptr', ['val->i64', s]], 3],
                        ni,
                        [load, i64, ['i64->ptr', wi], 3],
                        nk,
                        [load, i64, ['i64->ptr', wk], 3],
                        ko,
                        [sar, wo, 3],
                        io,
                        [sar, wio, 3],
                        cnt,
                        [sar, wc, 3],
                        i,
                        0
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['<', ko, 0],
                            ['<', io, 0],
                            ['<', cnt, 0],
                            ['>', ko, n],
                            ['>', cnt, n],
                            ['>', ['+', ko, cnt], n],
                            ['and', ['>', ni, 0], ['or', ['>', io, ni], ['>', ['+', io, cnt], ni]]],
                            ['and', ['==', ni, 0], ['or', ['>', io, 4503599627370496], ['>', ['+', io, cnt], 4503599627370496]]]
                        ],
                        [progn, ['call-void', "rt_prim_oob"], [ret, 0]]
                    ],
                    [
                        'if',
                        ['>', nk, 0],
                        [
                            while,
                            ['<', i, cnt],
                            [
                                '$x9',
                                [
                                    p,
                                    [
                                        'if',
                                        ['==', ni, 0],
                                        ['+', io, i],
                                        [sext, i64, [loadx, i32, ['i64->ptr', ['+', wi, 11]], ['+', io, i], 4, 0]]
                                    ]
                                ],
                                ['if', ['or', ['<', p, 0], ['>=', p, nk]], [progn, ['call-void', "rt_prim_oob"], [ret, 0]]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_w1d_sb_charge", ['+', cnt, 1]]],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_beam_pop_run",
            [['$x7', ws, b]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [sp, ptr, ['i64->ptr', ['+', ws, 11]]],
                    [
                        '$x2',
                        k,
                        ['f64->i64', [loadx, f64, sp, b, 8, 0]],
                        cn,
                        ['f64->i64', [loadx, f64, sp, b, 8, 8]],
                        cb,
                        ['+', ['+', ws, 11], [shl, ['+', ['+', b, 4], [shl, k, 1]], 3]]
                    ]
                ],
                [
                    'if',
                    ['>', cn, 0],
                    [
                        '$x9',
                        [m, ['-', cn, 1]],
                        [storex, f64, sp, b, 8, 8, ['i64->f64', m]],
                        [
                            'call-void',
                            "rt_w1d_heap_down_min",
                            cb,
                            m,
                            0,
                            [loadx, f64, ['i64->ptr', cb], m, 16, 0],
                            [loadx, f64, ['i64->ptr', cb], m, 16, 8]
                        ]
                    ]
                ],
                [ret]
            ]
        ]
    ].

%% The f64 beam-block routine bundle with caller-supplied beam-run, beam-search, and code-scan groups (eager or lazy).
% local
xa_air_rt_w1d_beam_with(BrRs, BsRs, CsRs) ->
    xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_beam_core(),
            xa_air_rt_w1d_beam_merge(),
            BrRs,
            xa_air_rt_w1d_beam_sort(),
            xa_air_rt_w1d_beam_pub(),
            xa_air_rt_w1d_beam_step(),
            BsRs,
            CsRs
        ]
    ).

%% Internal helper assembling Wave 1 Data routines with caller-supplied eager or lazy groups.
% local
xa_air_rt_w1d_routines_with(HlpRs, MapRs, SliceRs, VecRs, PvecRs, U82dRs, SimdRs, BytesRs, BeamRs, CryptoRs, AeadRs) ->
    _Th1 = HlpRs,
    _Th2 = xa_append_fast(MapRs, _Th1),
    _Th3 = xa_append_fast(SliceRs, _Th2),
    _Th4 = xa_append_fast(VecRs, _Th3),
    _Th5 = xa_append_fast(xa_air_rt_w1d_strbuf_freeze_routines(), _Th4),
    _Th6 = xa_append_fast(PvecRs, _Th5),
    _Th7 = xa_append_fast(U82dRs, _Th6),
    _Th8 = xa_append_fast(SimdRs, _Th7),
    _Th9 = xa_append_fast(BytesRs, _Th8),
    _Th10 = xa_append_fast(xa_air_rt_w1d_html_scan_routines(), _Th9),
    _Th11 = xa_append_fast(BeamRs, _Th10),
    _Th12 = xa_append_fast(xa_air_rt_w1d_rng(), _Th11),
    _Th13 = xa_append_fast(CryptoRs, _Th12),
    _Th14 = xa_append_fast(xa_air_rt_w1d_poly_routines(), _Th13),
    _Th15 = xa_append_fast(AeadRs, _Th14),
    xa_append_fast(
        xa_append_fast(
            xa_air_rt_w1d_blake2b_routines(),
            xa_append_fast(
                xa_air_rt_tmpl_s4(
                    [['$@', '$x0'], ['$@', '$x1'], ['$@', '$x2'], ['$@', '$x3']],
                    ['$x0', '$x1', '$x2', '$x3'],
                    xa_air_rt_w1d_hmac_routines(),
                    xa_air_rt_w1d_sha1_routines(),
                    xa_air_rt_w1d_modexp_routines(),
                    xa_air_rt_w1d_siv_routines()
                ),
                xa_air_rt_w1d_zc_crypto_routines()
            )
        ),
        _Th15
    ).

%% Public export assembling all Wave 1 Data Alien-S v2 routine groups for AIR runtime lowering.
xa_air_rt_w1d_routines() ->
    xa_air_rt_w1d_routines_with(
        xa_air_rt_w1d_helper_routines(),
        xa_air_rt_w1d_map_routines(),
        xa_air_rt_w1d_slice_routines(),
        xa_air_rt_w1d_vec_make_routines(),
        xa_air_rt_w1d_pvec_routines(),
        xa_air_rt_w1d_u8_2d_routines(),
        xa_air_rt_w1d_x64_simd_routines(),
        xa_air_rt_w1d_bytes_routines(),
        xa_air_rt_w1d_beam_with(
            xa_air_rt_w1n_expand_list(xa_air_rt_w1d_beam_run(), nil, xa_air_rt_w1n_stmpl(), nil),
            xa_air_rt_w1d_beam_search_routines(),
            xa_air_rt_w1d_code_scan_routines()
        ),
        xa_air_rt_w1d_crypto_routines(),
        xa_air_rt_w1d_aead_routines()
    ).

%% Lazy Wave 1 Data routines keeping compacted routine bodies unexpanded until actually reachable.
xa_air_rt_w1d_routines_lazy() ->
    xa_air_rt_w1d_routines_with(
        xa_air_rt_w1d_helper_routines_lazy(),
        xa_air_rt_w1d_map_routines_lazy(),
        xa_air_rt_w1d_slice_routines_lazy(),
        xa_air_rt_w1d_vec_make_routines_lazy(),
        xa_air_rt_w1d_pvec_routines_lazy(),
        xa_air_rt_w1d_u8_2d_routines_lazy(),
        xa_air_rt_w1d_x64_simd_routines_lazy(),
        xa_air_rt_w1d_bytes_routines_lazy(),
        xa_air_rt_w1d_beam_with(
            xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_beam_run(), w2p, nil, nil),
            xa_air_rt_w1d_beam_search_routines_lazy(),
            xa_air_rt_w1d_code_scan_routines_lazy()
        ),
        xa_air_rt_w1d_crypto_routines_lazy(),
        xa_air_rt_w1d_aead_routines_lazy()
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


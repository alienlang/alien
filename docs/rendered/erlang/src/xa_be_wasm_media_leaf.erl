% [Alien pure view (erlang) | 39 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xa_be_wasm_media_leaf_rec/2, xa_be_wasm_diet_neg_selftest_cli/0]).

%% Emit a 0xFD-prefixed SIMD128 memory instruction with `(align, offset)` memarg.
% local
xa_r4w_vmem(Sub, Align, Off, Acc) ->
    xa_obj_wasm_uleb(Off, xa_obj_wasm_uleb(Align, xa_obj_wasm_simd(Sub, Acc))).

%% Emit `v128.load align=0 offset=off`.
% local
xa_r4w_vld(Off, Acc) ->
    xa_r4w_vmem(0, 0, Off, Acc).

%% Emit `v128.store align=0 offset=off`.
% local
xa_r4w_vst(Off, Acc) ->
    xa_r4w_vmem(11, 0, Off, Acc).

%% Emit `i8x16.shuffle` with 16 lane-index immediate bytes.
% local
xa_r4w_shuf(Lanes, Acc) ->
    xa_obj_wasm_simd_bytes(13, Lanes, Acc).

%% Emit `v128.const` with 16 raw immediate bytes.
% local
xa_r4w_vconst(Bs, Acc) ->
    xa_obj_wasm_simd_bytes(12, Bs, Acc).

%% Emit `v128.const` all-zero vector.
% local
xa_r4w_vzero(Acc) ->
    xa_r4w_vconst([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], Acc).

%% Emit `local.set dst (i32.wrap_i64 (local.get src))`.
% local
xa_r4w_wrap(Src, Dst, Acc) ->
    xa_be_wasm_asm(Acc, lget(Src), op(167), lset(Dst)).

%% Emit `local.set loc (i32.add (local.get loc) (i32.const imm))`.
% local
xa_r4w_add32(Loc, Imm, Acc) ->
    xa_be_wasm_asm(Acc, lget(Loc), i32(Imm), op(106), lset(Loc)).

%% Emit `if ((local.tee loc (i32.sub (local.get loc) step)) > 0) br_if 0`.
% local
xa_r4w_loop_dec(Loc, Step, Acc) ->
    xa_be_wasm_asm(Acc, lget(Loc), i32(Step), op(107), ltee(Loc), i32(0), op(74), xa_obj_wasm_br_if(0)).

%% Emit a list of `n` repeated valtype bytes onto `acc`.
% local
xa_r4w_rep(N, Vt, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_r4w_rep(al_wrap((N - 1)), Vt, al_cons(Vt, Acc))
    end.

%% Emit one 16B/iter SIMD128 byte-op loop for `rt_r4_byte_op_hw` (locals: 6=dp, 7=ap, 8=bp, 9=rem, 11=va, 12=vb, 13=vone).
% local
xa_r4w_byte_op_loop(Kind, Acc) ->
    A0 = xa_be_wasm_asm(Acc, xa_obj_wasm_loop(64), lget(6), lget(7), xa_r4w_vld(0), lget(8), xa_r4w_vld(0)),
    A1 = case (Kind =:= 0) of
        true -> xa_obj_wasm_simd(110, A0);
        false -> case (Kind =:= 1) of
            true -> xa_obj_wasm_simd(113, A0);
            false -> case (Kind =:= 2) of
                true -> xa_be_wasm_asm(
                    A0,
                    lset(12),
                    lset(11),
                    lget(11),
                    lget(12),
                    xa_obj_wasm_simd(123),
                    lget(11),
                    lget(12),
                    xa_obj_wasm_simd(81),
                    lget(13),
                    xa_obj_wasm_simd(78),
                    xa_obj_wasm_simd(113)
                );
                false -> case (Kind =:= 3) of
                    true -> xa_be_wasm_asm(
                        A0,
                        lset(12),
                        lset(11),
                        lget(11),
                        lget(12),
                        xa_obj_wasm_simd(121),
                        lget(11),
                        lget(12),
                        xa_obj_wasm_simd(119),
                        xa_obj_wasm_simd(113)
                    );
                    false -> case (Kind =:= 4) of
                        true -> xa_obj_wasm_simd(119, A0);
                        false -> xa_obj_wasm_simd(121, A0)
                    end
                end
            end
        end
    end,
    xa_be_wasm_asm(
        A1,
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_loop_dec(9, 16),
        end_()
    ).

%% Emit `rt_r4_byte_op_hw(op, dst, a, b, cnt16, mode) -> 0` using 16B/iter SIMD128 ops 0..5.
% local
xa_r4w_byte_op_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(1, 6),
        xa_r4w_wrap(2, 7),
        xa_r4w_wrap(3, 8),
        xa_r4w_wrap(4, 9),
        xa_r4w_wrap(0, 10),
        lget(10),
        op(69),
        nil,
        xa_r4w_byte_op_loop(0),
        else_(),
        lget(10),
        i32(1),
        op(70),
        nil,
        xa_r4w_byte_op_loop(1),
        else_(),
        lget(10),
        i32(2),
        op(70),
        nil,
        i32(1),
        xa_obj_wasm_simd(15),
        lset(13),
        xa_r4w_byte_op_loop(2),
        else_(),
        lget(10),
        i32(3),
        op(70),
        nil,
        xa_r4w_byte_op_loop(3),
        else_(),
        lget(10),
        i32(4),
        op(70),
        nil,
        xa_r4w_byte_op_loop(4),
        else_(),
        xa_r4w_byte_op_loop(5),
        end_(),
        end_(),
        end_(),
        end_(),
        end_(),
        i64(0)
    ),
    ["rt_r4_byte_op_hw", xa_r4w_rep(6, 126, nil), [126], [127, 127, 127, 127, 127, 123, 123, 123], Body].

%% Pack one 3-bit swizzle lane `k` (0..3) from local 7 (`perm`) into locals 9 (`idx4`) and 10 (`or4`).
% local
xa_r4w_swizzle_lane(K, Acc) ->
    Sh = al_wrap((K * 3)),
    Bsh = al_wrap((K * 8)),
    xa_be_wasm_asm(
        Acc,
        lget(7),
        i32(Sh),
        op(118),
        i32(7),
        op(113),
        ltee(11),
        i32(4),
        op(72),
        nil,
        lget(11),
        else_(),
        i32(255),
        end_(),
        i32(Bsh),
        op(116),
        lget(9),
        op(114),
        lset(9),
        lget(11),
        i32(5),
        op(70),
        nil,
        lget(10),
        i32(255),
        i32(Bsh),
        op(116),
        op(114),
        lset(10),
        end_()
    ).

%% Emit `rt_r4_swizzle4_hw(dst, src, perm, cnt_px4, mode) -> 0` using `i8x16.swizzle` + `v128.or` at 4 px/iter.
% local
xa_r4w_swizzle4_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 5),
        xa_r4w_wrap(1, 6),
        xa_r4w_wrap(2, 7),
        xa_r4w_wrap(3, 8),
        xa_r4w_swizzle_lane(0),
        xa_r4w_swizzle_lane(1),
        xa_r4w_swizzle_lane(2),
        xa_r4w_swizzle_lane(3),
        lget(9),
        xa_obj_wasm_simd(17),
        xa_r4w_vconst([0, 0, 0, 0, 4, 4, 4, 4, 8, 8, 8, 8, 12, 12, 12, 12]),
        xa_obj_wasm_simd(112),
        lset(12),
        lget(10),
        xa_obj_wasm_simd(17),
        lset(13),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(6),
        xa_r4w_vld(0),
        lget(12),
        xa_obj_wasm_simd(14),
        lget(13),
        xa_obj_wasm_simd(80),
        xa_r4w_vst(0),
        xa_r4w_add32(5, 16),
        xa_r4w_add32(6, 16),
        xa_r4w_loop_dec(8, 4),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_swizzle4_hw",
        xa_r4w_rep(5, 126, nil),
        [126],
        [127, 127, 127, 127, 127, 127, 127, 123, 123],
        Body
    ].

%% Emit the 2-channel 16-pixel deinterleave loop onto `acc` (6=d0, 7=d1, 10=sp, 11=rem, 14=v0, 15=v1).
% local
xa_r4w_deint2_loop(Acc) ->
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(10),
        xa_r4w_vld(0),
        lset(14),
        lget(10),
        xa_r4w_vld(16),
        lset(15),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30]),
        xa_r4w_vst(0),
        lget(7),
        lget(14),
        lget(15),
        xa_r4w_shuf([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31]),
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(10, 32),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit the 3-channel 16-pixel deinterleave loop onto `acc` (6..8=d0..d2, 10=sp, 11=rem, 14..16=v0..v2).
% local
xa_r4w_deint3_loop(Acc) ->
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(10),
        xa_r4w_vld(0),
        lset(14),
        lget(10),
        xa_r4w_vld(16),
        lset(15),
        lget(10),
        xa_r4w_vld(32),
        lset(16),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 17, 20, 23, 26, 29]),
        xa_r4w_vst(0),
        lget(7),
        lget(14),
        lget(15),
        xa_r4w_shuf([1, 4, 7, 10, 13, 16, 19, 22, 25, 28, 31, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 18, 21, 24, 27, 30]),
        xa_r4w_vst(0),
        lget(8),
        lget(14),
        lget(15),
        xa_r4w_shuf([2, 5, 8, 11, 14, 17, 20, 23, 26, 29, 0, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 16, 19, 22, 25, 28, 31]),
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(10, 48),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit the 4-channel 16-pixel deinterleave loop onto `acc` (6..9=d0..d3, 10=sp, 11=rem, 14..21=v0..v3,t0..t3).
% local
xa_r4w_deint4_loop(Acc) ->
    Lo8 = [0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23],
    Hi8 = [8, 9, 10, 11, 12, 13, 14, 15, 24, 25, 26, 27, 28, 29, 30, 31],
    G01 = [0, 4, 8, 12, 16, 20, 24, 28, 1, 5, 9, 13, 17, 21, 25, 29],
    G23 = [2, 6, 10, 14, 18, 22, 26, 30, 3, 7, 11, 15, 19, 23, 27, 31],
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(10),
        xa_r4w_vld(0),
        lset(14),
        lget(10),
        xa_r4w_vld(16),
        lset(15),
        lget(10),
        xa_r4w_vld(32),
        lset(16),
        lget(10),
        xa_r4w_vld(48),
        lset(17),
        lget(14),
        lget(15),
        xa_r4w_shuf(G01),
        lset(18),
        lget(16),
        lget(17),
        xa_r4w_shuf(G01),
        lset(19),
        lget(14),
        lget(15),
        xa_r4w_shuf(G23),
        lset(20),
        lget(16),
        lget(17),
        xa_r4w_shuf(G23),
        lset(21),
        lget(6),
        lget(18),
        lget(19),
        xa_r4w_shuf(Lo8),
        xa_r4w_vst(0),
        lget(7),
        lget(18),
        lget(19),
        xa_r4w_shuf(Hi8),
        xa_r4w_vst(0),
        lget(8),
        lget(20),
        lget(21),
        xa_r4w_shuf(Lo8),
        xa_r4w_vst(0),
        lget(9),
        lget(20),
        lget(21),
        xa_r4w_shuf(Hi8),
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(9, 16),
        xa_r4w_add32(10, 64),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit `rt_r4_deinterleave_hw(dst, dstr, src, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
% local
xa_r4w_deinterleave_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 13),
        xa_r4w_wrap(2, 10),
        xa_r4w_wrap(3, 12),
        xa_r4w_wrap(4, 11),
        lget(6),
        lget(13),
        op(106),
        ltee(7),
        lget(13),
        op(106),
        ltee(8),
        lget(13),
        op(106),
        lset(9),
        lget(12),
        i32(2),
        op(70),
        nil,
        xa_r4w_deint2_loop(),
        else_(),
        lget(12),
        i32(3),
        op(70),
        nil,
        xa_r4w_deint3_loop(),
        else_(),
        xa_r4w_deint4_loop(),
        end_(),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_deinterleave_hw",
        xa_r4w_rep(6, 126, nil),
        [126],
        xa_r4w_rep(8, 127, xa_r4w_rep(8, 123, nil)),
        Body
    ].

%% Emit the 2-channel 16-pixel interleave loop onto `acc` (6=dp, 7=s0, 8=s1, 11=rem, 14=c0, 15=c1).
% local
xa_r4w_int2_loop(Acc) ->
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(7),
        xa_r4w_vld(0),
        lset(14),
        lget(8),
        xa_r4w_vld(0),
        lset(15),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23]),
        xa_r4w_vst(0),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31]),
        xa_r4w_vst(16),
        xa_r4w_add32(6, 32),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit the 3-channel 16-pixel interleave loop onto `acc` (6=dp, 7..9=s0..s2, 11=rem, 14..16=c0..c2).
% local
xa_r4w_int3_loop(Acc) ->
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(7),
        xa_r4w_vld(0),
        lset(14),
        lget(8),
        xa_r4w_vld(0),
        lset(15),
        lget(9),
        xa_r4w_vld(0),
        lset(16),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([0, 16, 0, 1, 17, 0, 2, 18, 0, 3, 19, 0, 4, 20, 0, 5]),
        lget(16),
        xa_r4w_shuf([0, 1, 16, 3, 4, 17, 6, 7, 18, 9, 10, 19, 12, 13, 20, 15]),
        xa_r4w_vst(0),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([21, 0, 6, 22, 0, 7, 23, 0, 8, 24, 0, 9, 25, 0, 10, 26]),
        lget(16),
        xa_r4w_shuf([0, 21, 2, 3, 22, 5, 6, 23, 8, 9, 24, 11, 12, 25, 14, 15]),
        xa_r4w_vst(16),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([0, 11, 27, 0, 12, 28, 0, 13, 29, 0, 14, 30, 0, 15, 31, 0]),
        lget(16),
        xa_r4w_shuf([26, 1, 2, 27, 4, 5, 28, 7, 8, 29, 10, 11, 30, 13, 14, 31]),
        xa_r4w_vst(32),
        xa_r4w_add32(6, 48),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(9, 16),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit the 4-channel 16-pixel interleave loop onto `acc` (6=dp, 7..10=s0..s3, 11=rem, 14..21=c0..c3,t0..t3).
% local
xa_r4w_int4_loop(Acc) ->
    Z0 = [0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23],
    Z1 = [8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31],
    W0 = [0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23],
    W1 = [8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31],
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(7),
        xa_r4w_vld(0),
        lset(14),
        lget(8),
        xa_r4w_vld(0),
        lset(15),
        lget(9),
        xa_r4w_vld(0),
        lset(16),
        lget(10),
        xa_r4w_vld(0),
        lset(17),
        lget(14),
        lget(15),
        xa_r4w_shuf(Z0),
        lset(18),
        lget(14),
        lget(15),
        xa_r4w_shuf(Z1),
        lset(19),
        lget(16),
        lget(17),
        xa_r4w_shuf(Z0),
        lset(20),
        lget(16),
        lget(17),
        xa_r4w_shuf(Z1),
        lset(21),
        lget(6),
        lget(18),
        lget(20),
        xa_r4w_shuf(W0),
        xa_r4w_vst(0),
        lget(6),
        lget(18),
        lget(20),
        xa_r4w_shuf(W1),
        xa_r4w_vst(16),
        lget(6),
        lget(19),
        lget(21),
        xa_r4w_shuf(W0),
        xa_r4w_vst(32),
        lget(6),
        lget(19),
        lget(21),
        xa_r4w_shuf(W1),
        xa_r4w_vst(48),
        xa_r4w_add32(6, 64),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(9, 16),
        xa_r4w_add32(10, 16),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit `rt_r4_interleave_hw(dst, src, sstr, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
% local
xa_r4w_interleave_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 7),
        xa_r4w_wrap(2, 13),
        xa_r4w_wrap(3, 12),
        xa_r4w_wrap(4, 11),
        lget(7),
        lget(13),
        op(106),
        ltee(8),
        lget(13),
        op(106),
        ltee(9),
        lget(13),
        op(106),
        lset(10),
        lget(12),
        i32(2),
        op(70),
        nil,
        xa_r4w_int2_loop(),
        else_(),
        lget(12),
        i32(3),
        op(70),
        nil,
        xa_r4w_int3_loop(),
        else_(),
        xa_r4w_int4_loop(),
        end_(),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_interleave_hw",
        xa_r4w_rep(6, 126, nil),
        [126],
        xa_r4w_rep(8, 127, xa_r4w_rep(8, 123, nil)),
        Body
    ].

%% Emit the 7-stride 16B lane loader for `rt_r4_macc_u8_hw` (12=cur_p, 13=stk, 23=v, 27=t0, 28=t1).
% local
xa_r4w_macc_load(Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(13),
        i32(1),
        op(70),
        nil,
        lget(12),
        xa_r4w_vld(0),
        lset(23),
        xa_r4w_add32(12, 16),
        else_(),
        lget(13),
        i32(-4),
        op(70),
        nil,
        lget(12),
        xa_r4w_vld(0),
        ltee(27),
        lget(27),
        xa_r4w_shuf([0, 0, 2, 2, 4, 4, 6, 6, 8, 8, 10, 10, 12, 12, 14, 14]),
        lset(23),
        xa_r4w_add32(12, 16),
        else_(),
        lget(13),
        i32(-2),
        op(70),
        nil,
        lget(12),
        xa_r4w_vmem(93, 0, 0),
        ltee(27),
        lget(27),
        xa_r4w_shuf([0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7]),
        lset(23),
        xa_r4w_add32(12, 8),
        else_(),
        lget(13),
        op(69),
        nil,
        lget(12),
        xa_r4w_vmem(7, 0, 0),
        lset(23),
        else_(),
        lget(13),
        i32(2),
        op(70),
        nil,
        lget(12),
        xa_r4w_vld(0),
        lget(12),
        xa_r4w_vld(16),
        xa_r4w_shuf([0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30]),
        lset(23),
        xa_r4w_add32(12, 32),
        else_(),
        lget(13),
        i32(3),
        op(70),
        nil,
        lget(12),
        xa_r4w_vld(0),
        lget(12),
        xa_r4w_vld(16),
        xa_r4w_shuf([0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 0, 0, 0, 0, 0]),
        lget(12),
        xa_r4w_vld(32),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 17, 20, 23, 26, 29]),
        lset(23),
        xa_r4w_add32(12, 48),
        else_(),
        lget(12),
        xa_r4w_vld(0),
        lget(12),
        xa_r4w_vld(16),
        xa_r4w_shuf([0, 4, 8, 12, 16, 20, 24, 28, 0, 0, 0, 0, 0, 0, 0, 0]),
        lset(27),
        lget(12),
        xa_r4w_vld(32),
        lget(12),
        xa_r4w_vld(48),
        xa_r4w_shuf([0, 4, 8, 12, 16, 20, 24, 28, 0, 0, 0, 0, 0, 0, 0, 0]),
        lset(28),
        lget(27),
        lget(28),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23]),
        lset(23),
        xa_r4w_add32(12, 64),
        end_(),
        end_(),
        end_(),
        end_(),
        end_(),
        end_()
    ).

%% Emit `acc_loc = i32x4.add(acc_loc, i32x4.mul(extend(src_loc), vc))` for one quarter of 16 bytes.
% local
xa_r4w_macc_q(AccLoc, SrcLoc, ExtOp, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(AccLoc),
        lget(SrcLoc),
        xa_obj_wasm_simd(ExtOp),
        lget(24),
        xa_obj_wasm_simd(181),
        xa_obj_wasm_simd(174),
        lset(AccLoc)
    ).

%% Emit `rt_r4_macc_u8_hw(dst, ptrs, spec, cnt16, mode) -> 0` with exact 32-bit SIMD128 accumulation at 16 B/iter.
% local
xa_r4w_macc_u8_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 5),
        xa_r4w_wrap(1, 6),
        xa_r4w_wrap(2, 7),
        xa_r4w_wrap(3, 8),
        lget(6),
        mem(40, 2, 0),
        lset(14),
        lget(6),
        mem(40, 2, 8),
        lset(15),
        lget(6),
        mem(40, 2, 16),
        lset(16),
        lget(6),
        mem(40, 2, 24),
        lset(17),
        lget(7),
        mem(40, 2, 0),
        lset(9),
        lget(7),
        mem(40, 2, 80),
        xa_obj_wasm_simd(17),
        lset(18),
        lget(7),
        mem(40, 2, 88),
        lset(10),
        xa_obj_wasm_loop(64),
        lget(18),
        lset(19),
        lget(18),
        lset(20),
        lget(18),
        lset(21),
        lget(18),
        lset(22),
        i32(0),
        lset(11),
        xa_obj_wasm_loop(64),
        lget(11),
        op(69),
        nil,
        lget(14),
        else_(),
        lget(11),
        i32(1),
        op(70),
        nil,
        lget(15),
        else_(),
        lget(11),
        i32(2),
        op(70),
        nil,
        lget(16),
        else_(),
        lget(17),
        end_(),
        end_(),
        end_(),
        lset(12),
        lget(7),
        lget(11),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 48),
        lset(13),
        xa_r4w_macc_load(),
        lget(11),
        op(69),
        nil,
        lget(12),
        lset(14),
        else_(),
        lget(11),
        i32(1),
        op(70),
        nil,
        lget(12),
        lset(15),
        else_(),
        lget(11),
        i32(2),
        op(70),
        nil,
        lget(12),
        lset(16),
        else_(),
        lget(12),
        lset(17),
        end_(),
        end_(),
        end_(),
        lget(7),
        lget(11),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 16),
        xa_obj_wasm_simd(17),
        lset(24),
        lget(23),
        xa_obj_wasm_simd(137),
        lset(25),
        lget(23),
        xa_obj_wasm_simd(138),
        lset(26),
        xa_r4w_macc_q(19, 25, 169),
        xa_r4w_macc_q(20, 25, 170),
        xa_r4w_macc_q(21, 26, 169),
        xa_r4w_macc_q(22, 26, 170),
        lget(11),
        i32(1),
        op(106),
        ltee(11),
        lget(9),
        op(72),
        xa_obj_wasm_br_if(0),
        end_(),
        lget(5),
        lget(19),
        lget(10),
        xa_obj_wasm_simd(172),
        lget(20),
        lget(10),
        xa_obj_wasm_simd(172),
        xa_obj_wasm_simd(133),
        lget(21),
        lget(10),
        xa_obj_wasm_simd(172),
        lget(22),
        lget(10),
        xa_obj_wasm_simd(172),
        xa_obj_wasm_simd(133),
        xa_obj_wasm_simd(102),
        xa_r4w_vst(0),
        xa_r4w_add32(5, 16),
        xa_r4w_loop_dec(8, 16),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_macc_u8_hw",
        xa_r4w_rep(5, 126, nil),
        [126],
        xa_r4w_rep(13, 127, xa_r4w_rep(11, 123, nil)),
        Body
    ].

%% Finalize one 64-bit accumulator lane of `rt_r4_resample_h_hw` and store clamped i32 at `[dp + off]`.
% local
xa_r4w_rh_store_lane(Vloc, Lane, Off, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(6),
        lget(Vloc),
        xa_obj_wasm_simd_lane(29, Lane),
        lset(19),
        lget(13),
        nil,
        lget(19),
        i64(8),
        op(134),
        lget(17),
        op(124),
        lget(18),
        op(128),
        else_(),
        lget(19),
        lget(17),
        op(124),
        lget(18),
        op(135),
        end_(),
        ltee(19),
        i64(-2147483648),
        op(83),
        nil,
        i64(-2147483648),
        else_(),
        lget(19),
        i64(2147483647),
        op(85),
        nil,
        i64(2147483647),
        else_(),
        lget(19),
        end_(),
        end_(),
        op(167),
        mem(54, 2, Off)
    ).

%% Emit `rt_r4_resample_h_hw(dst16, src, tidx, tw, toff, params) -> 0` using exact 64-bit `i64x2.extmul` (ch == 4).
% local
xa_r4w_resample_h_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 7),
        xa_r4w_wrap(2, 8),
        xa_r4w_wrap(3, 9),
        xa_r4w_wrap(4, 10),
        xa_r4w_wrap(5, 11),
        lget(11),
        mem(40, 2, 0),
        lset(12),
        lget(11),
        mem(40, 2, 16),
        lset(13),
        lget(11),
        mem(41, 3, 24),
        lset(17),
        lget(11),
        mem(41, 3, 32),
        lset(18),
        i32(0),
        lset(14),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(14),
        lget(12),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(10),
        lget(14),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        lset(15),
        lget(10),
        lget(14),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 8),
        lset(16),
        xa_r4w_vzero(),
        lset(20),
        xa_r4w_vzero(),
        lset(21),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(15),
        lget(16),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(7),
        lget(8),
        lget(15),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        i32(2),
        op(116),
        op(106),
        xa_r4w_vmem(92, 0, 0),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(169),
        lset(22),
        lget(9),
        lget(15),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        xa_obj_wasm_simd(17),
        lset(23),
        lget(20),
        lget(22),
        lget(23),
        xa_obj_wasm_simd(220),
        xa_obj_wasm_simd(206),
        lset(20),
        lget(21),
        lget(22),
        lget(23),
        xa_obj_wasm_simd(221),
        xa_obj_wasm_simd(206),
        lset(21),
        xa_r4w_add32(15, 1),
        br(0),
        end_(),
        end_(),
        xa_r4w_rh_store_lane(20, 0, 0),
        xa_r4w_rh_store_lane(20, 1, 4),
        xa_r4w_rh_store_lane(21, 0, 8),
        xa_r4w_rh_store_lane(21, 1, 12),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(14, 1),
        br(0),
        end_(),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_resample_h_hw",
        xa_r4w_rep(6, 126, nil),
        [126],
        xa_r4w_rep(11, 127, xa_r4w_rep(3, 126, xa_r4w_rep(4, 123, nil))),
        Body
    ].

%% Finalize one 64-bit accumulator lane of `rt_r4_resample_v16_hw` and store clamped u8 at `[dp + off]`.
% local
xa_r4w_rv_store_lane(Vloc, Lane, Off, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(6),
        lget(Vloc),
        xa_obj_wasm_simd_lane(29, Lane),
        lget(19),
        op(124),
        lset(21),
        lget(14),
        nil,
        lget(21),
        i64(0),
        op(87),
        nil,
        i64(0),
        else_(),
        lget(21),
        lget(20),
        op(128),
        end_(),
        else_(),
        lget(21),
        lget(20),
        op(135),
        end_(),
        ltee(21),
        i64(0),
        op(83),
        nil,
        i64(0),
        else_(),
        lget(21),
        i64(255),
        op(85),
        nil,
        i64(255),
        else_(),
        lget(21),
        end_(),
        end_(),
        op(167),
        mem(58, 0, Off)
    ).

%% Emit `rt_r4_resample_v16_hw(dst, hbuf, hstr, tidx, tw, desc) -> 0` using exact 64-bit `i64x2.extmul` at 4 B/iter.
% local
xa_r4w_resample_v16_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 7),
        xa_r4w_wrap(2, 8),
        xa_r4w_wrap(3, 9),
        xa_r4w_wrap(4, 10),
        xa_r4w_wrap(5, 11),
        lget(11),
        mem(40, 2, 8),
        lset(12),
        lget(11),
        mem(40, 2, 16),
        lset(18),
        lget(11),
        mem(40, 2, 24),
        lset(17),
        lget(11),
        mem(40, 2, 32),
        lset(13),
        lget(11),
        mem(40, 2, 40),
        lset(14),
        lget(11),
        mem(41, 3, 48),
        lset(19),
        lget(11),
        mem(41, 3, 56),
        lset(20),
        i32(0),
        lset(15),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(15),
        lget(12),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(18),
        lset(16),
        xa_r4w_vzero(),
        lset(22),
        xa_r4w_vzero(),
        lset(23),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(16),
        lget(17),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(7),
        lget(9),
        lget(16),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        lget(13),
        op(107),
        lget(8),
        op(108),
        lget(15),
        op(106),
        i32(2),
        op(116),
        op(106),
        xa_r4w_vld(0),
        lset(24),
        lget(10),
        lget(16),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        xa_obj_wasm_simd(17),
        lset(25),
        lget(22),
        lget(24),
        lget(25),
        xa_obj_wasm_simd(220),
        xa_obj_wasm_simd(206),
        lset(22),
        lget(23),
        lget(24),
        lget(25),
        xa_obj_wasm_simd(221),
        xa_obj_wasm_simd(206),
        lset(23),
        xa_r4w_add32(16, 1),
        br(0),
        end_(),
        end_(),
        xa_r4w_rv_store_lane(22, 0, 0),
        xa_r4w_rv_store_lane(22, 1, 1),
        xa_r4w_rv_store_lane(23, 0, 2),
        xa_r4w_rv_store_lane(23, 1, 3),
        xa_r4w_add32(6, 4),
        xa_r4w_add32(15, 4),
        br(0),
        end_(),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_resample_v16_hw",
        xa_r4w_rep(6, 126, nil),
        [126],
        xa_r4w_rep(13, 127, xa_r4w_rep(3, 126, xa_r4w_rep(4, 123, nil))),
        Body
    ].

%% Dispatch Wasm32 SIMD128 R4 media leaf routines and `rt_media_hw_probe`; returns nil when not overridden.
xa_be_wasm_media_leaf_rec(Nm, Ns) ->
    case (Nm =:= "rt_media_hw_probe") of
        true -> [
            Nm,
            [126],
            [126],
            nil,
            xa_obj_wasm_i64_const(
                case al_truthy(Ns) of
                    true -> 0;
                    false -> 1
                end,
                nil
            )
        ];
        false -> case al_truthy(Ns) of
            true -> nil;
            false -> case (Nm =:= "rt_r4_byte_op_hw") of
                true -> xa_r4w_byte_op_rec();
                false -> case (Nm =:= "rt_r4_swizzle4_hw") of
                    true -> xa_r4w_swizzle4_rec();
                    false -> case (Nm =:= "rt_r4_deinterleave_hw") of
                        true -> xa_r4w_deinterleave_rec();
                        false -> case (Nm =:= "rt_r4_interleave_hw") of
                            true -> xa_r4w_interleave_rec();
                            false -> case (Nm =:= "rt_r4_macc_u8_hw") of
                                true -> xa_r4w_macc_u8_rec();
                                false -> case (Nm =:= "rt_r4_resample_h_hw") of
                                    true -> xa_r4w_resample_h_rec();
                                    false -> case (Nm =:= "rt_r4_resample_v16_hw") of
                                        true -> xa_r4w_resample_v16_rec();
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% AIR fixture (part A) with negative diamond/bounds/strbuf/veclen counterexamples that MUST NOT outline.
% local
xa_be_wasm_diet_neg_fixture_a() ->
    [
        'air-module',
        wasmdietnega,
        [
            func,
            neg_stricter_bounds,
            [[v, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[v, val]],
                ['=', [c1, val], ['h.const', [i, 1]]],
                ['=', [w, i64], ['l.val.bits', v]],
                ['=', [tg, i64], ['l.and', w, [i, 7]]],
                ['=', [is5, b1], ['l.eq', tg, [i, 5]]],
                [br, is5, bsub, bc]
            ],
            [
                block,
                bsub,
                nil,
                ['=', [h, i64], ['l.load', [type, i64], v, [i, -5]]],
                ['=', [s, i64], ['l.and', h, [i, 248]]],
                ['=', [i104, b1], ['l.eq', s, [i, 104]]],
                [br, i104, bt, bc]
            ],
            [
                block,
                bt,
                nil,
                ['=', [ln, i64], ['l.load', [type, i64], v, [i, 3]]],
                ['=', [ok, b1], ['l.ult', [i, 2], ln]],
                [br, ok, bld, btr]
            ],
            [block, bld, nil, ['=', [r, val], ['l.load', [type, val], v, [i, 19]]], [jump, bj, r]],
            [block, btr, nil, [trap, [sym, bounds]]],
            [block, bc, nil, ['=', [r2, val], ['call.rt', [sym, rt_b_vec_ref], v, c1]], [jump, bj, r2]],
            [block, bj, [[res, val]], [ret, res]]
        ],
        [
            func,
            neg_k1_unrel,
            [[v, val], [p, b1]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [block, entry, [[v, val], [p, b1]], ['=', [c1, val], ['h.const', [i, 1]]], [br, p, bld, bc]],
            [block, bld, nil, ['=', [r, val], ['l.load', [type, val], v, [i, 19]]], [jump, bj, r]],
            [block, bc, nil, ['=', [r2, val], ['call.rt', [sym, rt_b_vec_ref], v, c1]], [jump, bj, r2]],
            [block, bj, [[res, val]], [ret, res]]
        ],
        [
            func,
            neg_veclen_2arg,
            [[v, val], [ex, i64]],
            '->',
            [val],
            [attrs, [effects, read], [caps]],
            [
                block,
                entry,
                [[v, val], [ex, i64]],
                ['=', [h, i64], ['l.load', [type, i64], v, [i, -5]]],
                ['=', [s, i64], ['l.and', h, [i, 248]]],
                ['=', [i104, b1], ['l.eq', s, [i, 104]]],
                [br, i104, b104, braw]
            ],
            [
                block,
                b104,
                nil,
                ['=', [d0, i64], ['l.load', [type, i64], v, [i, 3]]],
                ['=', [d1, i64], ['l.shl', d0, [i, 3]]],
                ['=', [d2, val], ['l.fix.word', d1]],
                [jump, bj, d2, ex]
            ],
            [
                block,
                braw,
                nil,
                ['=', [e0, i64], ['l.shr', h, [i, 8]]],
                ['=', [e1, i64], ['l.sub', e0, [i, 8]]],
                ['=', [e2, val], ['l.fix.word', e1]],
                [jump, bj, e2, ex]
            ],
            [block, bj, [[res, val], [y, i64]], [ret, res]]
        ],
        [
            func,
            neg_sb_extra,
            [[sb, val], [x, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[sb, val], [x, val]],
                ['=', [s0, i64], ['l.tc.load', [type, i64], [sym, sandbox]]],
                ['=', [c0, b1], ['l.ne', s0, [i, 2]]],
                [br, c0, bw, bc]
            ],
            [
                block,
                bw,
                nil,
                ['=', [vw, i64], ['l.val.bits', sb]],
                ['=', [ob, i64], ['l.sub', vw, [i, 5]]],
                ['=', [ow, i64], ['call.rt', [sym, rt_w1d_vec_writable], ob]],
                ['=', [cw, b1], ['l.ne', ow, [i, 0]]],
                [br, cw, bcap, bc]
            ],
            [
                block,
                bcap,
                nil,
                ['=', [nr, i64], ['l.load', [type, i64], sb, [i, 3]]],
                ['=', [cp, i64], ['l.load', [type, i64], sb, [i, 11]]],
                ['=', [cc, b1], ['l.ult', nr, cp]],
                [br, cc, bst, bc]
            ],
            [
                block,
                bst,
                nil,
                ['=', [b8, i8], ['l.trunc', [type, i8], [i, 99]]],
                ['l.storex', [type, i8], sb, nr, [i, 1], [i, 19], b8],
                ['=', [n1, i64], ['l.add', nr, [i, 1]]],
                ['l.store', [type, i64], sb, [i, 3], n1],
                [jump, bj, sb]
            ],
            [
                block,
                bc,
                nil,
                ['=', [r, val], ['call.rt', [sym, rt_fbip_strbuf_push_byte], sb, x]],
                [jump, bj, r]
            ],
            [block, bj, [[res, val]], [ret, res]]
        ],
        [
            func,
            neg_sb_nonpwf,
            [[sb, val], [x, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[sb, val], [x, val]],
                ['=', [s0, i64], ['l.tc.load', [type, i64], [sym, sandbox]]],
                ['=', [c0, b1], ['l.ne', s0, [i, 2]]],
                [br, c0, bw, bc]
            ],
            [
                block,
                bw,
                nil,
                ['=', [vw, i64], ['l.val.bits', sb]],
                ['=', [ob, i64], ['l.sub', vw, [i, 5]]],
                ['=', [ow, i64], ['call.rt', [sym, rt_w1d_vec_writable], ob]],
                ['=', [cw, b1], ['l.ne', ow, [i, 0]]],
                [br, cw, bcap, bc]
            ],
            [
                block,
                bcap,
                nil,
                ['=', [nr, i64], ['l.load', [type, i64], sb, [i, 3]]],
                ['=', [cp, i64], ['l.load', [type, i64], sb, [i, 11]]],
                ['=', [cc, b1], ['l.ult', nr, cp]],
                [br, cc, bst, bc]
            ],
            [
                block,
                bst,
                nil,
                ['=', [xw, i64], ['l.val.bits', x]],
                ['=', [rv, i64], ['l.sar', xw, [i, 3]]],
                ['=', [b8, i8], ['l.trunc', [type, i8], rv]],
                ['l.storex', [type, i8], sb, nr, [i, 1], [i, 19], b8],
                ['=', [n1, i64], ['l.add', nr, [i, 1]]],
                ['l.store', [type, i64], sb, [i, 3], n1],
                [jump, bj, sb, [i, 42]]
            ],
            [
                block,
                bc,
                nil,
                ['=', [r, val], ['call.rt', [sym, rt_fbip_strbuf_push_byte], sb, x]],
                [jump, bj, r, [i, 0]]
            ],
            [block, bj, [[res, val], [liveflag, i64]], [ret, res]]
        ]
    ].

%% AIR fixture (part B) with negative match2/ADT/const-ret counterexamples and valid positive patterns.
% local
xa_be_wasm_diet_neg_fixture_b() ->
    [
        'air-module',
        wasmdietnegb,
        [data, str_rt, string, "Runtime type error"],
        [data, str_ma, string, "corrupted ADT arity"],
        [data, str_mf, string, "Match failure"],
        [
            func,
            neg_match2_esc,
            [[v, val], [vl, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[v, val], [vl, val]],
                ['=', [lb, i64], ['l.val.bits', vl]],
                ['=', [c0, b1], ['l.ge', lb, [i, 8]]],
                [br, c0, brt, bmf]
            ],
            [block, brt, nil, ['=', [r, val], ['call.rt', [sym, rt_wasm_vref0], v]], [jump, bt, r]],
            [
                block,
                bt,
                [[tp, val]],
                ['=', [eb, i64], ['l.val.bits', tp]],
                ['=', [ce0, b1], ['l.eq', eb, [i, 80]]],
                [br, ce0, ch0, cx1]
            ],
            [block, ch0, nil, ['=', [ci0, b1], ['l.eq', lb, [i, 16]]], [br, ci0, a0, bma]],
            [block, cx1, nil, ['=', [xi1, b1], ['l.eq', eb, [i, 88]]], [br, xi1, ch1, bmf]],
            [block, ch1, nil, ['=', [ci1, b1], ['l.eq', lb, [i, 16]]], [br, ci1, a1, bma]],
            [block, a0, nil, [ret, tp]],
            [block, a1, nil, [ret, v]],
            [block, bma, nil, ['=', [em, val], ['h.const', [data, str_ma]]], [trap, [sym, user], em]],
            [block, bmf, nil, ['=', [ef, val], ['h.const', [data, str_mf]]], [trap, [sym, user], ef]]
        ],
        [
            func,
            neg_adt_inv,
            [[a, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[a, val]],
                ['=', [l0, i64], ['l.val.bits', a]],
                ['=', [l1, i64], ['l.and', l0, [i, 7]]],
                ['=', [l2, b1], ['l.eq', l1, [i, 5]]],
                [br, l2, lb0, els1]
            ],
            [
                block,
                lb0,
                nil,
                ['=', [l3, i64], ['l.load', [type, i64], a, [i, -5]]],
                ['=', [l4, i64], ['l.and', l3, [i, 248]]],
                ['=', [l5, b1], ['l.eq', l4, [i, 104]]],
                [br, l5, and2, els1]
            ],
            [
                block,
                and2,
                nil,
                ['=', [l8, i64], ['l.load', [type, i64], a, [i, 3]]],
                ['=', [c8, b1], ['l.ge', l8, [i, 1]]],
                [br, c8, and4, els1]
            ],
            [
                block,
                and4,
                nil,
                ['=', [v10, val], ['l.load', [type, val], a, [i, 11]]],
                ['=', [l11, i64], ['l.val.bits', v10]],
                ['=', [l12, i64], ['l.and', l11, [i, 7]]],
                ['=', [c11, b1], ['l.eq', l12, [i, 0]]],
                [br, c11, and6, lb3]
            ],
            [block, and6, nil, ['=', [c14, b1], ['l.ge', l11, [i, 80]]], [br, c14, and7, [lb4, c11]]],
            [block, and7, nil, ['=', [c16, b1], ['l.lt', l11, [i, 96]]], [br, c16, ok, [lb4, c11]]],
            [block, lb3, nil, ['=', [l18, b1], ['l.eq', l12, [i, 6]]], [br, l18, and8, els1]],
            [block, lb4, [[l19, b1]], [br, l19, and8, els1]],
            [block, and8, nil, ['=', [v19, val], ['h.const', [i, 10]]], [br, c11, lb5, lb6]],
            [block, lb5, nil, ['=', [l26, b1], ['l.ge', l11, [i, 80]]], [br, l26, and9, els1]],
            [
                block,
                lb6,
                nil,
                ['=', [l27, val], ['call.rt', [sym, rt_b_ge], v10, v19]],
                ['=', [l28, i64], ['l.val.bits', l27]],
                ['=', [l29, b1], ['l.ne', l28, [i, 7]]],
                [br, l29, and9, els1]
            ],
            [
                block,
                and9,
                nil,
                ['=', [v21, val], ['h.const', [i, 12]]],
                ['=', [l30, i64], ['l.val.bits', v10]],
                ['=', [l31, i64], ['l.and', l30, [i, 7]]],
                ['=', [l32, b1], ['l.eq', l31, [i, 0]]],
                [br, l32, lb8, lb9]
            ],
            [block, lb8, nil, ['=', [l33, b1], ['l.lt', l30, [i, 96]]], [br, l33, ok, els1]],
            [
                block,
                lb9,
                nil,
                ['=', [l34, val], ['call.rt', [sym, rt_b_lt], v10, v21]],
                ['=', [l35, i64], ['l.val.bits', l34]],
                ['=', [l36, b1], ['l.eq', l35, [i, 7]]],
                [br, l36, ok, els1]
            ],
            [block, ok, nil, [ret, a]],
            [block, els1, nil, ['=', [er, val], ['h.const', [data, str_rt]]], [trap, [sym, user], er]]
        ],
        [
            func,
            neg_constret_coll,
            [[p, b1]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [block, entry, [[p, b1]], [br, p, b0, b1]],
            [
                block,
                b0,
                nil,
                ['=', [x0, val], ['h.const', [sym, 'a,s:b']]],
                ['=', [x1, val], ['h.const', [sym, c]]],
                ['=', [r0, val], ['call.rt', [sym, rt_alloc_vec2_wasm], x0, x1]],
                [ret, r0]
            ],
            [
                block,
                b1,
                nil,
                ['=', [y0, val], ['h.const', [sym, a]]],
                ['=', [y1, val], ['h.const', [sym, 'b,s:c']]],
                ['=', [r1, val], ['call.rt', [sym, rt_alloc_vec2_wasm], y0, y1]],
                [ret, r1]
            ]
        ],
        [
            func,
            pos_constret_same,
            [[p, b1]],
            '->',
            [val],
            [attrs, [effects], [caps]],
            [block, entry, [[p, b1]], [br, p, b0, b1]],
            [block, b0, nil, ['=', [x0, val], ['h.const', [i, 7]]], [ret, x0]],
            [block, b1, nil, ['=', [x1, val], ['h.const', [i, 7]]], [ret, x1]]
        ],
        [
            func,
            pos_match2_ok,
            [[v, val], [vl, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[v, val], [vl, val]],
                ['=', [lb, i64], ['l.val.bits', vl]],
                ['=', [c0, b1], ['l.ge', lb, [i, 8]]],
                [br, c0, brt, bmf]
            ],
            [block, brt, nil, ['=', [r, val], ['call.rt', [sym, rt_wasm_vref0], v]], [jump, bt, r]],
            [
                block,
                bt,
                [[tp, val]],
                ['=', [eb, i64], ['l.val.bits', tp]],
                ['=', [ce0, b1], ['l.eq', eb, [i, 80]]],
                [br, ce0, ch0, cx1]
            ],
            [block, ch0, nil, ['=', [ci0, b1], ['l.eq', lb, [i, 16]]], [br, ci0, a0, bma]],
            [block, cx1, nil, ['=', [xi1, b1], ['l.eq', eb, [i, 88]]], [br, xi1, ch1, bmf]],
            [block, ch1, nil, ['=', [ci1, b1], ['l.eq', lb, [i, 16]]], [br, ci1, a1, bma]],
            [block, a0, nil, [ret, v]],
            [block, a1, nil, [ret, vl]],
            [block, bma, nil, ['=', [em, val], ['h.const', [data, str_ma]]], [trap, [sym, user], em]],
            [block, bmf, nil, ['=', [ef, val], ['h.const', [data, str_mf]]], [trap, [sym, user], ef]]
        ]
    ].

%% Return true iff AIR function `fn` contains a `call.rt` to `callee`.
% local
xa_be_wasm_diet_fn_calls_p(Fn, Callee) ->
    Blks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blks),
    xa_be_wasm_diet_blks_call_p(Blks, 0, Nb, Callee).

%% Scan `blks[bi..nb-1]` for a `call.rt` to `callee`.
% local
xa_be_wasm_diet_blks_call_p(Blks, Bi, Nb, Callee) ->
    case (Bi >= Nb) of
        true -> nil;
        false ->
            Is = xa_air_blk_insts(xa_air_v_blk_at(Blks, Bi)),
            Ni = xa_air_v_ninsts(Is),
            case al_truthy(xa_be_wasm_diet_insts_call_p(Is, 0, Ni, Callee)) of
                true -> true;
                false -> xa_be_wasm_diet_blks_call_p(Blks, al_wrap((Bi + 1)), Nb, Callee)
            end
    end.

%% Scan `insts[i..ni-1]` for a `call.rt` to `callee`.
% local
xa_be_wasm_diet_insts_call_p(Insts, I, Ni, Callee) ->
    case (I >= Ni) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            A = xa_air_inst_args(Ins),
            case ((al_str(xa_air_inst_op(Ins)) =:= "call.rt") andalso
                (is_list(A) andalso A =/= []) andalso
                (xa_air_v_op_tag(al_car(A)) =:= 'imm-sym') andalso
                (al_str(xa_air_v_op_arg1(al_car(A))) =:= Callee)) of
                true -> true;
                false -> xa_be_wasm_diet_insts_call_p(Insts, al_wrap((I + 1)), Ni, Callee)
            end
    end.

%% Normalize internal `"user_str"` traps back to `"user"` across `blks[bi..nb-1]` for post-diet AIR verification.
% local
xa_be_wasm_diet_norm_ustr_blks(Blks, Bi, Nb, Acc) ->
    case (Bi >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Tm = xa_air_blk_term(B),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "trap")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            Ntm = case ((xa_list_len(Ta) =:= 2) andalso (al_str(xa_air_v_op_arg1(al_car(Ta))) =:= "user_str")) of
                true ->
                    xa_air_mk_term(
                        "trap",
                        [['imm-sym', "user"], al_nth(1, Ta)],
                        xa_air_term_src(Tm),
                        xa_air_term_attrs(Tm)
                    );
                false -> Tm
            end,
            xa_be_wasm_diet_norm_ustr_blks(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                al_cons(xa_air_mk_blk(
                    xa_air_blk_id(B),
                    xa_air_blk_name(B),
                    xa_air_blk_params(B),
                    xa_air_blk_insts(B),
                    Ntm,
                    xa_air_blk_attrs(B)
                ), Acc)
            )
    end.

%% Normalize `"user_str"` traps across all functions in `fns` for post-diet AIR verification.
% local
xa_be_wasm_diet_norm_ustr_fns(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Fns),
            Bs = xa_air_fn_blocks(Fn),
            xa_be_wasm_diet_norm_ustr_fns(
                al_cdr(Fns),
                al_cons(xa_air_mk_fn(
                    xa_air_fn_name(Fn),
                    xa_air_fn_params(Fn),
                    xa_air_fn_rets(Fn),
                    xa_air_fn_effects(Fn),
                    xa_air_fn_caps(Fn),
                    xa_be_wasm_diet_norm_ustr_blks(Bs, 0, xa_air_v_nblks(Bs), nil),
                    xa_air_fn_valtbl(Fn),
                    xa_air_fn_valord(Fn),
                    xa_air_fn_blkidx(Fn),
                    xa_air_fn_attrs(Fn)
                ), Acc)
            )
    end.

%% Verify post-diet AIR module `m` with `xa-air-verify-mod-opts` after normalizing internal `user_str` traps.
% local
xa_be_wasm_diet_verify_post(M) ->
    M1 = xa_air_mk_mod(
        xa_air_mod_name(M),
        xa_air_mod_data(M),
        xa_be_wasm_diet_norm_ustr_fns(xa_air_mod_funcs(M), nil),
        xa_air_mod_attrs(M)
    ),
    Chk = xa_air_verify_mod_opts(M1, true),
    case al_truthy(al_car(Chk)) of
        true -> true;
        false -> error(("post-diet AIR verify failed: " ++ xa_air_drv_join_errs(al_nth(1, Chk), "")))
    end.

%% CLI self-test (`alien-compiler --call xa-be-wasm-diet-neg-selftest-cli`) verifying all negative diamond/guard/dedup
%% counterexamples stay un-rewritten and positive rewrites pass `xa-air-verify-mod-opts` post-diet.
% !caps: (!io !try)
xa_be_wasm_diet_neg_selftest_cli() ->
    Pa = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_a()),
    Ma = case al_truthy(xa_air_err_p(Pa)) of
        true -> error(al_cdr(Pa));
        false -> al_cdr(Pa)
    end,
    Ca = xa_air_verify_mod_opts(Ma, true),
    _A0 = case al_truthy(al_car(Ca)) of
        true -> true;
        false -> error(xa_air_drv_join_errs(al_nth(1, Ca), ""))
    end,
    Pb = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_b()),
    Mb0 = case al_truthy(xa_air_err_p(Pb)) of
        true -> error(al_cdr(Pb));
        false -> al_cdr(Pb)
    end,
    Cb = xa_air_verify_mod_opts(Mb0, true),
    _B0 = case al_truthy(al_car(Cb)) of
        true -> true;
        false -> error(xa_air_drv_join_errs(al_nth(1, Cb), ""))
    end,
    Dmb = xa_air_build_data_map_loop(xa_air_mod_data(Mb0), #{}),
    Mb = xa_be_wasm_spec_print_mod(Mb0, Dmb),
    TdCmp = [nil, nil, nil, nil, nil, nil, nil, nil, al_put(#{}, "compact", true)],
    TdDbg = [nil, nil, nil, nil, nil, nil, nil, nil, al_put(al_put(#{}, "compact", true), "dbg", true)],
    Oa = xa_be_wasm_spec_f64_mod(Ma, nil, TdCmp),
    Ob = xa_be_wasm_spec_f64_mod(Mb, nil, TdCmp),
    Obd = xa_be_wasm_spec_f64_mod(Mb, nil, TdDbg),
    _V1 = xa_be_wasm_diet_verify_post(Oa),
    _V2 = xa_be_wasm_diet_verify_post(Ob),
    _V3 = xa_be_wasm_diet_verify_post(Obd),
    Fa = xa_air_mod_funcs(Oa),
    Fb = xa_air_mod_funcs(Ob),
    Fbd = xa_air_mod_funcs(Obd),
    Ok = case (not al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(0, Fa), "rt_wasm_vref1"))) of
        true ->
            case (not al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(1, Fa), "rt_wasm_vref1"))) of
                true ->
                    case (not al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(2, Fa), "rt_b_vec_len"))) of
                        true ->
                            case (xa_air_v_nblks(xa_air_fn_blocks(al_nth(3, Fa))) =:= 6) of
                                true ->
                                    case (xa_air_v_nblks(xa_air_fn_blocks(al_nth(4, Fa))) =:= 6) of
                                        true ->
                                            case (not al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(0, Fb), "rt_wasm_match_adt2"))) of
                                                true ->
                                                    case (not al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(1, Fb), "rt_wasm_chk_adt"))) of
                                                        true ->
                                                            case (xa_air_v_nblks(xa_air_fn_blocks(al_nth(2, Fb))) =:= 3) of
                                                                true ->
                                                                    case (xa_air_v_nblks(xa_air_fn_blocks(al_nth(3, Fb))) =:= 2) of
                                                                        true ->
                                                                            case (xa_air_v_nblks(xa_air_fn_blocks(al_nth(3, Fbd))) =:= 3) of
                                                                                true ->
                                                                                    xa_be_wasm_diet_fn_calls_p(al_nth(4, Fb), "rt_wasm_match_adt2");
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    case al_truthy(Ok) of
        true ->
            print("[PASS] wasm compact diet negative/positive + post-diet AIR verify self-test"),
            0;
        false -> error("wasm compact diet negative/positive assertion failed")
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).


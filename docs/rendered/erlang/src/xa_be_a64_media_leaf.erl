% [Alien pure view (erlang) | 77 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_r4a_r3/4, xa_r4a_r2/3, xa_a64_r4_media_leaf_ir/2, xa_be_a64_swap_rel_cc/1, xa_be_a64_pp_fold_shift_cmp_l/9, xa_be_a64_pp_fold_mul_one/8, xa_be_a64_pp_fold_mov_memrx/9, xa_be_a64_pp_ext_rule_w2/8, xa_be_a64_pp_ext_multi/8, xa_be_a64_pp_clean_rev_mov/1, xa_be_a64_pp_gap1_load/3, xa_be_a64_pp_fold_dead_fp_st/2, xa_be_a64_cd_jsrc/4, xa_be_a64_cold_diam_info/7, xa_be_a64_cd_check_jumps/13, xa_be_a64_lh_check_entries/12, xa_be_a64_pp_hoist_seg_base/6, xa_r5a_vp8_p0_row_onto/1, xa_r5a_vp8_lpf_plane_onto/1, xa_r5a_vp8_res_onto/1]).

%% Encode a 3-register ARMv8 instruction word `(base | rm<<16 | rn<<5 | rd)` as `(raw-u32 w)`.
xa_r4a_r3(Base, Rd, Rn, Rm) ->
    ['raw-u32', (Base bor (al_wrap((Rm bsl 16)) bor (al_wrap((Rn bsl 5)) bor Rd)))].

%% Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`.
xa_r4a_r2(Base, Rd, Rn) ->
    ['raw-u32', (Base bor (al_wrap((Rn bsl 5)) bor Rd))].

%% Emit one NEON 16B/iter byte-op loop onto reversed accumulator `acc` (x1=dst, x2=a, x3=b, x4=cnt16).
% local
xa_r4a_byte_op_arm(Acc, Lhead, Ins, Ldone) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, Lhead], _Th1),
    _Th3 = al_cons(xa_r4a_r2(1019282432, 0, 2), _Th2),
    _Th4 = al_cons(xa_r4a_r2(1019282432, 1, 3), _Th3),
    _Th5 = al_cons(Ins, _Th4),
    _Th6 = al_cons(xa_r4a_r2(1015088128, 0, 1), _Th5),
    _Th7 = al_cons(['sub-i', 4, 4, 16], _Th6),
    _Th8 = al_cons([cbnz, 4, Lhead], _Th7),
    al_cons([b, Ldone], _Th8).

%% Emit `rt_r4_byte_op_hw(x0=op, x1=dst, x2=a, x3=b, x4=cnt16, x5=mode) -> x0=0`.
% local
xa_r4a_byte_op_ir(Lbl) ->
    A0 = begin
        _Th1 = [[lbl, Lbl]],
        _Th2 = al_cons(['cmp-i', 0, 0], _Th1),
        _Th3 = al_cons([bcond, "eq", ".Lr4b_0"], _Th2),
        _Th4 = al_cons(['cmp-i', 0, 1], _Th3),
        _Th5 = al_cons([bcond, "eq", ".Lr4b_1"], _Th4),
        _Th6 = al_cons(['cmp-i', 0, 2], _Th5),
        _Th7 = al_cons([bcond, "eq", ".Lr4b_2"], _Th6),
        _Th8 = al_cons(['cmp-i', 0, 3], _Th7),
        _Th9 = al_cons([bcond, "eq", ".Lr4b_3"], _Th8),
        _Th10 = al_cons(['cmp-i', 0, 4], _Th9),
        _Th11 = al_cons([bcond, "eq", ".Lr4b_4"], _Th10),
        al_cons([b, ".Lr4b_5"], _Th11)
    end,
    A1 = xa_r4a_byte_op_arm(A0, ".Lr4b_0", ['v-add', b16, 0, 0, 1], ".Lr4b_done"),
    A2 = xa_r4a_byte_op_arm(A1, ".Lr4b_1", ['v-sub', b16, 0, 0, 1], ".Lr4b_done"),
    A3 = xa_r4a_byte_op_arm(A2, ".Lr4b_2", xa_r4a_r3(1847591936, 0, 0, 1), ".Lr4b_done"),
    A4 = xa_r4a_byte_op_arm(A3, ".Lr4b_3", xa_r4a_r3(1847620608, 0, 0, 1), ".Lr4b_done"),
    A5 = xa_r4a_byte_op_arm(A4, ".Lr4b_4", xa_r4a_r3(1847618560, 0, 0, 1), ".Lr4b_done"),
    A6 = xa_r4a_byte_op_arm(A5, ".Lr4b_5", xa_r4a_r3(1847616512, 0, 0, 1), ".Lr4b_done"),
    lists:reverse(begin
    _Th1_1 = A6,
    _Th2_1 = al_cons([lbl, ".Lr4b_done"], _Th1_1),
    _Th3_1 = al_cons([movz, 0, 0, 0], _Th2_1),
    _Th4_1 = al_cons(['str-x', 31, 28, 224], _Th3_1),
    al_cons([ret], _Th4_1)
end).

%% Emit `rt_r4_swizzle4_hw(x0=dst, x1=src, x2=perm, x3=cnt_px4, x4=mode) -> x0=0`.
%% Builds 16B TBL index mask (`[sp..sp+15]`) and OR-0xff mask (`[sp+16..sp+31]`), then runs NEON 4 px/iter.
% local
xa_r4a_swizzle4_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = al_cons(['sub-i', 31, 31, 32], _Th1),
    _Th3 = al_cons(['add-i', 17, 31, 0], _Th2),
    _Th4 = al_cons([movz, 5, 0, 0], _Th3),
    _Th5 = al_cons([lbl, ".Lr4sw_m"], _Th4),
    _Th6 = al_cons([ubfm, 6, 5, 0, 1], _Th5),
    _Th7 = al_cons(['add-r', 7, 6, 6], _Th6),
    _Th8 = al_cons(['add-r', 7, 7, 6], _Th7),
    _Th9 = al_cons([lsrv, 8, 2, 7], _Th8),
    _Th10 = al_cons([ubfm, 8, 8, 0, 2], _Th9),
    _Th11 = al_cons([ubfm, 9, 5, 2, 63], _Th10),
    _Th12 = al_cons([ubfm, 9, 9, 62, 61], _Th11),
    _Th13 = al_cons(['cmp-i', 8, 4], _Th12),
    _Th14 = al_cons([bcond, "ge", ".Lr4sw_c"], _Th13),
    _Th15 = al_cons(['add-r', 8, 8, 9], _Th14),
    _Th16 = al_cons(['add-r', 10, 17, 5], _Th15),
    _Th17 = al_cons(['str-b', 8, 10, 0], _Th16),
    _Th18 = al_cons(['str-b', 31, 10, 16], _Th17),
    _Th19 = al_cons([b, ".Lr4sw_n"], _Th18),
    _Th20 = al_cons([lbl, ".Lr4sw_c"], _Th19),
    _Th21 = al_cons([movz, 11, 255, 0], _Th20),
    _Th22 = al_cons(['add-r', 10, 17, 5], _Th21),
    _Th23 = al_cons(['str-b', 11, 10, 0], _Th22),
    _Th24 = al_cons(['cmp-i', 8, 5], _Th23),
    _Th25 = al_cons([bcond, "eq", ".Lr4sw_ff"], _Th24),
    _Th26 = al_cons(['str-b', 31, 10, 16], _Th25),
    _Th27 = al_cons([b, ".Lr4sw_n"], _Th26),
    _Th28 = al_cons([lbl, ".Lr4sw_ff"], _Th27),
    _Th29 = al_cons(['str-b', 11, 10, 16], _Th28),
    _Th30 = al_cons([lbl, ".Lr4sw_n"], _Th29),
    _Th31 = al_cons(['add-i', 5, 5, 1], _Th30),
    _Th32 = al_cons(['cmp-i', 5, 16], _Th31),
    _Th33 = al_cons([bcond, "lo", ".Lr4sw_m"], _Th32),
    _Th34 = al_cons(['ldr-q', 1, 31, 0], _Th33),
    _Th35 = al_cons(['ldr-q', 2, 31, 16], _Th34),
    _Th36 = al_cons([lbl, ".Lr4sw_lp"], _Th35),
    _Th37 = al_cons(xa_r4a_r2(1019282432, 0, 1), _Th36),
    _Th38 = al_cons(xa_r4a_r3(1308622848, 0, 0, 1), _Th37),
    _Th39 = al_cons(['v-orr', b16, 0, 0, 2], _Th38),
    _Th40 = al_cons(xa_r4a_r2(1015088128, 0, 0), _Th39),
    _Th41 = al_cons(['sub-i', 3, 3, 4], _Th40),
    _Th42 = al_cons([cbnz, 3, ".Lr4sw_lp"], _Th41),
    _Th43 = al_cons(['add-i', 31, 31, 32], _Th42),
    _Th44 = al_cons([movz, 0, 0, 0], _Th43),
    _Th45 = al_cons(['str-x', 31, 28, 224], _Th44),
    al_cons([ret], _Th45)
end).

%% Emit `rt_r4_deinterleave_hw(x0=dst, x1=dstr, x2=src, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
%% Native ARMv8 NEON `ld2`/`ld3`/`ld4` 16 pixels/iter.
% local
xa_r4a_deinterleave_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = al_cons(['add-r', 6, 0, 1], _Th1),
    _Th3 = al_cons(['add-r', 7, 6, 1], _Th2),
    _Th4 = al_cons(['add-r', 8, 7, 1], _Th3),
    _Th5 = al_cons(['cmp-i', 3, 2], _Th4),
    _Th6 = al_cons([bcond, "eq", ".Lr4d_2"], _Th5),
    _Th7 = al_cons(['cmp-i', 3, 3], _Th6),
    _Th8 = al_cons([bcond, "eq", ".Lr4d_3"], _Th7),
    _Th9 = al_cons([lbl, ".Lr4d_4"], _Th8),
    _Th10 = al_cons(xa_r4a_r2(1289682944, 0, 2), _Th9),
    _Th11 = al_cons(xa_r4a_r2(1015088128, 0, 0), _Th10),
    _Th12 = al_cons(xa_r4a_r2(1015088128, 1, 6), _Th11),
    _Th13 = al_cons(xa_r4a_r2(1015088128, 2, 7), _Th12),
    _Th14 = al_cons(xa_r4a_r2(1015088128, 3, 8), _Th13),
    _Th15 = al_cons(['sub-i', 4, 4, 16], _Th14),
    _Th16 = al_cons([cbnz, 4, ".Lr4d_4"], _Th15),
    _Th17 = al_cons([b, ".Lr4d_ok"], _Th16),
    _Th18 = al_cons([lbl, ".Lr4d_2"], _Th17),
    _Th19 = al_cons(xa_r4a_r2(1289715712, 0, 2), _Th18),
    _Th20 = al_cons(xa_r4a_r2(1015088128, 0, 0), _Th19),
    _Th21 = al_cons(xa_r4a_r2(1015088128, 1, 6), _Th20),
    _Th22 = al_cons(['sub-i', 4, 4, 16], _Th21),
    _Th23 = al_cons([cbnz, 4, ".Lr4d_2"], _Th22),
    _Th24 = al_cons([b, ".Lr4d_ok"], _Th23),
    _Th25 = al_cons([lbl, ".Lr4d_3"], _Th24),
    _Th26 = al_cons(xa_r4a_r2(1289699328, 0, 2), _Th25),
    _Th27 = al_cons(xa_r4a_r2(1015088128, 0, 0), _Th26),
    _Th28 = al_cons(xa_r4a_r2(1015088128, 1, 6), _Th27),
    _Th29 = al_cons(xa_r4a_r2(1015088128, 2, 7), _Th28),
    _Th30 = al_cons(['sub-i', 4, 4, 16], _Th29),
    _Th31 = al_cons([cbnz, 4, ".Lr4d_3"], _Th30),
    _Th32 = al_cons([lbl, ".Lr4d_ok"], _Th31),
    _Th33 = al_cons([movz, 0, 0, 0], _Th32),
    _Th34 = al_cons(['str-x', 31, 28, 224], _Th33),
    al_cons([ret], _Th34)
end).

%% Emit `rt_r4_interleave_hw(x0=dst, x1=src, x2=sstr, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
%% Native ARMv8 NEON `st2`/`st3`/`st4` 16 pixels/iter.
% local
xa_r4a_interleave_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = al_cons(['add-r', 6, 1, 2], _Th1),
    _Th3 = al_cons(['add-r', 7, 6, 2], _Th2),
    _Th4 = al_cons(['add-r', 8, 7, 2], _Th3),
    _Th5 = al_cons(['cmp-i', 3, 2], _Th4),
    _Th6 = al_cons([bcond, "eq", ".Lr4i_2"], _Th5),
    _Th7 = al_cons(['cmp-i', 3, 3], _Th6),
    _Th8 = al_cons([bcond, "eq", ".Lr4i_3"], _Th7),
    _Th9 = al_cons([lbl, ".Lr4i_4"], _Th8),
    _Th10 = al_cons(xa_r4a_r2(1019282432, 0, 1), _Th9),
    _Th11 = al_cons(xa_r4a_r2(1019282432, 1, 6), _Th10),
    _Th12 = al_cons(xa_r4a_r2(1019282432, 2, 7), _Th11),
    _Th13 = al_cons(xa_r4a_r2(1019282432, 3, 8), _Th12),
    _Th14 = al_cons(xa_r4a_r2(1285488640, 0, 0), _Th13),
    _Th15 = al_cons(['sub-i', 4, 4, 16], _Th14),
    _Th16 = al_cons([cbnz, 4, ".Lr4i_4"], _Th15),
    _Th17 = al_cons([b, ".Lr4i_ok"], _Th16),
    _Th18 = al_cons([lbl, ".Lr4i_2"], _Th17),
    _Th19 = al_cons(xa_r4a_r2(1019282432, 0, 1), _Th18),
    _Th20 = al_cons(xa_r4a_r2(1019282432, 1, 6), _Th19),
    _Th21 = al_cons(xa_r4a_r2(1285521408, 0, 0), _Th20),
    _Th22 = al_cons(['sub-i', 4, 4, 16], _Th21),
    _Th23 = al_cons([cbnz, 4, ".Lr4i_2"], _Th22),
    _Th24 = al_cons([b, ".Lr4i_ok"], _Th23),
    _Th25 = al_cons([lbl, ".Lr4i_3"], _Th24),
    _Th26 = al_cons(xa_r4a_r2(1019282432, 0, 1), _Th25),
    _Th27 = al_cons(xa_r4a_r2(1019282432, 1, 6), _Th26),
    _Th28 = al_cons(xa_r4a_r2(1019282432, 2, 7), _Th27),
    _Th29 = al_cons(xa_r4a_r2(1285505024, 0, 0), _Th28),
    _Th30 = al_cons(['sub-i', 4, 4, 16], _Th29),
    _Th31 = al_cons([cbnz, 4, ".Lr4i_3"], _Th30),
    _Th32 = al_cons([lbl, ".Lr4i_ok"], _Th31),
    _Th33 = al_cons([movz, 0, 0, 0], _Th32),
    _Th34 = al_cons(['str-x', 31, 28, 224], _Th33),
    al_cons([ret], _Th34)
end).

%% Emit NEON lane-loader for `rt_r4_macc_u8_hw`: loads 16 u8s from `[x9]` with stride `x10` into `v16`.
% local
xa_r4a_macc_load(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(['cmp-i', 10, 1], _Th1),
    _Th3 = al_cons([bcond, "eq", ".Lr4m_s1"], _Th2),
    _Th4 = al_cons(['add-i', 11, 10, 4], _Th3),
    _Th5 = al_cons([cbz, 11, ".Lr4m_sm4"], _Th4),
    _Th6 = al_cons(['add-i', 11, 10, 2], _Th5),
    _Th7 = al_cons([cbz, 11, ".Lr4m_sm2"], _Th6),
    _Th8 = al_cons(['cmp-i', 10, 0], _Th7),
    _Th9 = al_cons([bcond, "eq", ".Lr4m_s0"], _Th8),
    _Th10 = al_cons(['cmp-i', 10, 2], _Th9),
    _Th11 = al_cons([bcond, "eq", ".Lr4m_s2"], _Th10),
    _Th12 = al_cons(['cmp-i', 10, 3], _Th11),
    _Th13 = al_cons([bcond, "eq", ".Lr4m_s3"], _Th12),
    _Th14 = al_cons(xa_r4a_r2(1289682944, 16, 9), _Th13),
    _Th15 = al_cons([b, ".Lr4m_ld"], _Th14),
    _Th16 = al_cons([lbl, ".Lr4m_s1"], _Th15),
    _Th17 = al_cons(xa_r4a_r2(1019282432, 16, 9), _Th16),
    _Th18 = al_cons([b, ".Lr4m_ld"], _Th17),
    _Th19 = al_cons([lbl, ".Lr4m_sm4"], _Th18),
    _Th20 = al_cons(xa_r4a_r2(1019282432, 16, 9), _Th19),
    _Th21 = al_cons(xa_r4a_r3(1308622848, 16, 16, 7), _Th20),
    _Th22 = al_cons([b, ".Lr4m_ld"], _Th21),
    _Th23 = al_cons([lbl, ".Lr4m_sm2"], _Th22),
    _Th24 = al_cons(xa_r4a_r2(4232086528, 16, 9), _Th23),
    _Th25 = al_cons(xa_r4a_r3(1308637184, 16, 16, 16), _Th24),
    _Th26 = al_cons([b, ".Lr4m_ld"], _Th25),
    _Th27 = al_cons([lbl, ".Lr4m_s0"], _Th26),
    _Th28 = al_cons(['ldr-b', 11, 9, 0], _Th27),
    _Th29 = al_cons(xa_r4a_r2(1308691456, 16, 11), _Th28),
    _Th30 = al_cons([b, ".Lr4m_ld"], _Th29),
    _Th31 = al_cons([lbl, ".Lr4m_s2"], _Th30),
    _Th32 = al_cons(xa_r4a_r2(1289715712, 16, 9), _Th31),
    _Th33 = al_cons([b, ".Lr4m_ld"], _Th32),
    _Th34 = al_cons([lbl, ".Lr4m_s3"], _Th33),
    _Th35 = al_cons(xa_r4a_r2(1289699328, 16, 9), _Th34),
    al_cons([lbl, ".Lr4m_ld"], _Th35).

%% Accumulate one 16-byte channel `src-v` multiplied by broadcasted `i32` coeff `c-v` into `v0..v3` using scratch `v21..v22,v26..v29`.
% local
xa_r4a_macc_acc_ch(Acc, SrcV, CV) ->
    _Th1 = Acc,
    _Th2 = al_cons(xa_r4a_r2(789095424, 21, SrcV), _Th1),
    _Th3 = al_cons(xa_r4a_r2(1862837248, 22, SrcV), _Th2),
    _Th4 = al_cons(xa_r4a_r2(789619712, 26, 21), _Th3),
    _Th5 = al_cons(['v-mla', s4, 0, 26, CV], _Th4),
    _Th6 = al_cons(xa_r4a_r2(1863361536, 27, 21), _Th5),
    _Th7 = al_cons(['v-mla', s4, 1, 27, CV], _Th6),
    _Th8 = al_cons(xa_r4a_r2(789619712, 28, 22), _Th7),
    _Th9 = al_cons(['v-mla', s4, 2, 28, CV], _Th8),
    _Th10 = al_cons(xa_r4a_r2(1863361536, 29, 22), _Th9),
    al_cons(['v-mla', s4, 3, 29, CV], _Th10).

%% Emit single-pass packed RGB24 (`ld3`) & RGBA (`ld4`) 3-lane NEON fast path for `rt_r4_macc_u8_hw` (all |c_k| <= 65535).
% local
xa_r4a_macc_rgb_fast(Acc) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons(['cmp-i', 12, 3], _Th1),
        _Th3 = al_cons([bcond, "ne", ".Lr4m_gen"], _Th2),
        _Th4 = al_cons(['ldr-x', 10, 2, 48], _Th3),
        _Th5 = al_cons(['ldr-x', 11, 2, 56], _Th4),
        _Th6 = al_cons(['cmp-r', 10, 11], _Th5),
        _Th7 = al_cons([bcond, "ne", ".Lr4m_gen"], _Th6),
        _Th8 = al_cons(['ldr-x', 11, 2, 64], _Th7),
        _Th9 = al_cons(['cmp-r', 10, 11], _Th8),
        _Th10 = al_cons([bcond, "ne", ".Lr4m_gen"], _Th9),
        _Th11 = al_cons(['cmp-i', 10, 3], _Th10),
        _Th12 = al_cons([bcond, "eq", ".Lr4m_rchk"], _Th11),
        _Th13 = al_cons(['cmp-i', 10, 4], _Th12),
        _Th14 = al_cons([bcond, "ne", ".Lr4m_gen"], _Th13),
        _Th15 = al_cons([lbl, ".Lr4m_rchk"], _Th14),
        _Th16 = al_cons(['ldr-x', 9, 1, 0], _Th15),
        _Th17 = al_cons(['ldr-x', 13, 1, 8], _Th16),
        _Th18 = al_cons(['ldr-x', 14, 1, 16], _Th17),
        _Th19 = al_cons(['add-i', 11, 9, 1], _Th18),
        _Th20 = al_cons(['cmp-r', 13, 11], _Th19),
        _Th21 = al_cons([bcond, "ne", ".Lr4m_bgr"], _Th20),
        _Th22 = al_cons(['add-i', 11, 9, 2], _Th21),
        _Th23 = al_cons(['cmp-r', 14, 11], _Th22),
        _Th24 = al_cons([bcond, "ne", ".Lr4m_gen"], _Th23),
        _Th25 = al_cons(['ldr-x', 11, 2, 16], _Th24),
        _Th26 = al_cons(['ldr-x', 13, 2, 24], _Th25),
        _Th27 = al_cons(['ldr-x', 14, 2, 32], _Th26),
        _Th28 = al_cons([b, ".Lr4m_rgo"], _Th27),
        _Th29 = al_cons([lbl, ".Lr4m_bgr"], _Th28),
        _Th30 = al_cons(['add-i', 11, 14, 1], _Th29),
        _Th31 = al_cons(['cmp-r', 13, 11], _Th30),
        _Th32 = al_cons([bcond, "ne", ".Lr4m_gen"], _Th31),
        _Th33 = al_cons(['add-i', 11, 14, 2], _Th32),
        _Th34 = al_cons(['cmp-r', 9, 11], _Th33),
        _Th35 = al_cons([bcond, "ne", ".Lr4m_gen"], _Th34),
        _Th36 = al_cons(['mov-rr', 9, 14], _Th35),
        _Th37 = al_cons(['ldr-x', 11, 2, 32], _Th36),
        _Th38 = al_cons(['ldr-x', 13, 2, 24], _Th37),
        _Th39 = al_cons(['ldr-x', 14, 2, 16], _Th38),
        _Th40 = al_cons([lbl, ".Lr4m_rgo"], _Th39),
        _Th41 = al_cons(xa_r4a_r2(1308888064, 23, 11), _Th40),
        _Th42 = al_cons(xa_r4a_r2(1308888064, 24, 13), _Th41),
        _Th43 = al_cons(xa_r4a_r2(1308888064, 25, 14), _Th42),
        _Th44 = al_cons([lbl, ".Lr4m_rlp"], _Th43),
        _Th45 = al_cons(['v-mov', 0, 5], _Th44),
        _Th46 = al_cons(['v-mov', 1, 5], _Th45),
        _Th47 = al_cons(['v-mov', 2, 5], _Th46),
        _Th48 = al_cons(['v-mov', 3, 5], _Th47),
        _Th49 = al_cons(['cmp-i', 10, 4], _Th48),
        _Th50 = al_cons([bcond, "eq", ".Lr4m_rld4"], _Th49),
        _Th51 = al_cons(xa_r4a_r2(1289699328, 16, 9), _Th50),
        _Th52 = al_cons([b, ".Lr4m_racc"], _Th51),
        _Th53 = al_cons([lbl, ".Lr4m_rld4"], _Th52),
        _Th54 = al_cons(xa_r4a_r2(1289682944, 16, 9), _Th53),
        al_cons([lbl, ".Lr4m_racc"], _Th54)
    end,
    A1 = xa_r4a_macc_acc_ch(xa_r4a_macc_acc_ch(xa_r4a_macc_acc_ch(A0, 16, 23), 17, 24), 18, 25),
    _Th1_1 = A1,
    _Th2_1 = al_cons(xa_r4a_r3(1319126016, 0, 0, 6), _Th1_1),
    _Th3_1 = al_cons(xa_r4a_r3(1319126016, 1, 1, 6), _Th2_1),
    _Th4_1 = al_cons(xa_r4a_r3(1319126016, 2, 2, 6), _Th3_1),
    _Th5_1 = al_cons(xa_r4a_r3(1319126016, 3, 3, 6), _Th4_1),
    _Th6_1 = al_cons(xa_r4a_r2(241256448, 0, 0), _Th5_1),
    _Th7_1 = al_cons(xa_r4a_r2(1314998272, 0, 1), _Th6_1),
    _Th8_1 = al_cons(xa_r4a_r2(241256448, 2, 2), _Th7_1),
    _Th9_1 = al_cons(xa_r4a_r2(1314998272, 2, 3), _Th8_1),
    _Th10_1 = al_cons(xa_r4a_r2(773924864, 0, 0), _Th9_1),
    _Th11_1 = al_cons(xa_r4a_r2(1847666688, 0, 2), _Th10_1),
    _Th12_1 = al_cons(xa_r4a_r2(1015088128, 0, 0), _Th11_1),
    _Th13_1 = al_cons(['sub-i', 3, 3, 16], _Th12_1),
    _Th14_1 = al_cons([cbnz, 3, ".Lr4m_rlp"], _Th13_1),
    _Th15_1 = al_cons([b, ".Lr4m_done"], _Th14_1),
    al_cons([lbl, ".Lr4m_gen"], _Th15_1).

%% Emit `rt_r4_macc_u8_hw(x0=dst, x1=ptrs, x2=spec, x3=cnt16, x4=mode) -> x0=0`.
%% Unified 32-bit NEON `mla.4s` handling all |c_k| <= 65535 and all st_k in {0,1,2,3,4,-2,-4} at 16 B/iter,
%% with a single-pass `ld3`/`ld4` fast path for packed 3-channel RGB24/BGR24/RGBA/BGRA.
% local
xa_r4a_macc_u8_ir(Lbl) ->
    A0 = begin
        _Th1 = [[lbl, Lbl]],
        _Th2 = al_cons(['sub-i', 31, 31, 48], _Th1),
        _Th3 = al_cons(['ldr-x', 5, 2, 80], _Th2),
        _Th4 = al_cons(xa_r4a_r2(1308888064, 5, 5), _Th3),
        _Th5 = al_cons(['ldr-x', 6, 2, 88], _Th4),
        _Th6 = al_cons(['sub-r', 6, 31, 6], _Th5),
        _Th7 = al_cons(xa_r4a_r2(1308888064, 6, 6), _Th6),
        al_cons(['ldr-x', 12, 2, 0], _Th7)
    end,
    A0b = xa_be_a64_emit_imm64_onto(
        6,
        1012760212052510728,
        xa_be_a64_emit_imm64_onto(5, 434038829347897344, xa_r4a_macc_rgb_fast(A0))
    ),
    A1 = begin
        _Th1_1 = A0b,
        _Th2_1 = al_cons(['add-i', 17, 31, 0], _Th1_1),
        _Th3_1 = al_cons(['str-x', 5, 31, 32], _Th2_1),
        _Th4_1 = al_cons(['str-x', 6, 31, 40], _Th3_1),
        _Th5_1 = al_cons(['ldr-q', 7, 31, 32], _Th4_1),
        _Th6_1 = al_cons(['ldr-x', 5, 1, 0], _Th5_1),
        _Th7_1 = al_cons(['str-x', 5, 31, 0], _Th6_1),
        _Th8 = al_cons(['ldr-x', 5, 1, 8], _Th7_1),
        _Th9 = al_cons(['str-x', 5, 31, 8], _Th8),
        _Th10 = al_cons(['ldr-x', 5, 1, 16], _Th9),
        _Th11 = al_cons(['str-x', 5, 31, 16], _Th10),
        _Th12 = al_cons(['ldr-x', 5, 1, 24], _Th11),
        _Th13 = al_cons(['str-x', 5, 31, 24], _Th12),
        _Th14 = al_cons([lbl, ".Lr4m_out"], _Th13),
        _Th15 = al_cons(['v-mov', 0, 5], _Th14),
        _Th16 = al_cons(['v-mov', 1, 5], _Th15),
        _Th17 = al_cons(['v-mov', 2, 5], _Th16),
        _Th18 = al_cons(['v-mov', 3, 5], _Th17),
        _Th19 = al_cons([movz, 8, 0, 0], _Th18),
        _Th20 = al_cons([lbl, ".Lr4m_in"], _Th19),
        _Th21 = al_cons([ubfm, 13, 8, 61, 60], _Th20),
        _Th22 = al_cons(['add-r', 14, 17, 13], _Th21),
        _Th23 = al_cons(['ldr-x', 9, 14, 0], _Th22),
        _Th24 = al_cons(['add-r', 15, 2, 13], _Th23),
        al_cons(['ldr-x', 10, 15, 48], _Th24)
    end,
    A2 = xa_r4a_macc_load(A1),
    lists:reverse(begin
    _Th1_2 = A2,
    _Th2_2 = al_cons(['str-x', 9, 14, 0], _Th1_2),
    _Th3_2 = al_cons(['ldr-x', 11, 15, 16], _Th2_2),
    _Th4_2 = al_cons(xa_r4a_r2(1308888064, 4, 11), _Th3_2),
    _Th5_2 = al_cons(xa_r4a_r2(789095424, 21, 16), _Th4_2),
    _Th6_2 = al_cons(xa_r4a_r2(1862837248, 22, 16), _Th5_2),
    _Th7_2 = al_cons(xa_r4a_r2(789619712, 17, 21), _Th6_2),
    _Th8_1 = al_cons(['v-mla', s4, 0, 17, 4], _Th7_2),
    _Th9_1 = al_cons(xa_r4a_r2(1863361536, 18, 21), _Th8_1),
    _Th10_1 = al_cons(['v-mla', s4, 1, 18, 4], _Th9_1),
    _Th11_1 = al_cons(xa_r4a_r2(789619712, 19, 22), _Th10_1),
    _Th12_1 = al_cons(['v-mla', s4, 2, 19, 4], _Th11_1),
    _Th13_1 = al_cons(xa_r4a_r2(1863361536, 20, 22), _Th12_1),
    _Th14_1 = al_cons(['v-mla', s4, 3, 20, 4], _Th13_1),
    _Th15_1 = al_cons(['add-i', 8, 8, 1], _Th14_1),
    _Th16_1 = al_cons(['cmp-r', 8, 12], _Th15_1),
    _Th17_1 = al_cons([bcond, "lo", ".Lr4m_in"], _Th16_1),
    _Th18_1 = al_cons(xa_r4a_r3(1319126016, 0, 0, 6), _Th17_1),
    _Th19_1 = al_cons(xa_r4a_r3(1319126016, 1, 1, 6), _Th18_1),
    _Th20_1 = al_cons(xa_r4a_r3(1319126016, 2, 2, 6), _Th19_1),
    _Th21_1 = al_cons(xa_r4a_r3(1319126016, 3, 3, 6), _Th20_1),
    _Th22_1 = al_cons(xa_r4a_r2(241256448, 0, 0), _Th21_1),
    _Th23_1 = al_cons(xa_r4a_r2(1314998272, 0, 1), _Th22_1),
    _Th24_1 = al_cons(xa_r4a_r2(241256448, 2, 2), _Th23_1),
    _Th25 = al_cons(xa_r4a_r2(1314998272, 2, 3), _Th24_1),
    _Th26 = al_cons(xa_r4a_r2(773924864, 0, 0), _Th25),
    _Th27 = al_cons(xa_r4a_r2(1847666688, 0, 2), _Th26),
    _Th28 = al_cons(xa_r4a_r2(1015088128, 0, 0), _Th27),
    _Th29 = al_cons(['sub-i', 3, 3, 16], _Th28),
    _Th30 = al_cons([cbnz, 3, ".Lr4m_out"], _Th29),
    _Th31 = al_cons([lbl, ".Lr4m_done"], _Th30),
    _Th32 = al_cons(['add-i', 31, 31, 48], _Th31),
    _Th33 = al_cons([movz, 0, 0, 0], _Th32),
    _Th34 = al_cons(['str-x', 31, 28, 224], _Th33),
    al_cons([ret], _Th34)
end).

%% Emit `rt_r4_resample_h_hw(x0=dst16, x1=src, x2=tidx, x3=tw, x4=toff, x5=params) -> x0=0`.
%% NEON ch==4 horizontal resampler with exact 64-bit `smlal`/`smlal2` accumulators + deterministic clamp_i32.
% local
xa_r4a_resample_h_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = al_cons(['sub-i', 31, 31, 32], _Th1),
    _Th3 = al_cons(['add-i', 17, 31, 0], _Th2),
    _Th4 = al_cons(['ldr-x', 6, 5, 0], _Th3),
    _Th5 = al_cons(['ldr-x', 7, 5, 16], _Th4),
    _Th6 = al_cons(['ldr-x', 8, 5, 24], _Th5),
    _Th7 = al_cons(['ldr-x', 9, 5, 32], _Th6),
    _Th8 = al_cons([movz, 10, 0, 0], _Th7),
    _Th9 = al_cons([lbl, ".Lr4rh_d"], _Th8),
    _Th10 = al_cons(['cmp-r', 10, 6], _Th9),
    _Th11 = al_cons([bcond, "hs", ".Lr4rh_ok"], _Th10),
    _Th12 = al_cons([ubfm, 11, 10, 61, 60], _Th11),
    _Th13 = al_cons(['add-r', 11, 4, 11], _Th12),
    _Th14 = al_cons(['ldr-x', 12, 11, 0], _Th13),
    _Th15 = al_cons(['ldr-x', 13, 11, 8], _Th14),
    _Th16 = al_cons(['v-movi0', 0], _Th15),
    _Th17 = al_cons(['v-movi0', 1], _Th16),
    _Th18 = al_cons([lbl, ".Lr4rh_t"], _Th17),
    _Th19 = al_cons(['cmp-r', 12, 13], _Th18),
    _Th20 = al_cons([bcond, "hs", ".Lr4rh_fin"], _Th19),
    _Th21 = al_cons([ubfm, 14, 12, 61, 60], _Th20),
    _Th22 = al_cons(['add-r', 15, 2, 14], _Th21),
    _Th23 = al_cons(['ldr-x', 15, 15, 0], _Th22),
    _Th24 = al_cons([ubfm, 15, 15, 62, 61], _Th23),
    _Th25 = al_cons(['add-r', 15, 1, 15], _Th24),
    _Th26 = al_cons(xa_r4a_r2(3175088128, 2, 15), _Th25),
    _Th27 = al_cons(xa_r4a_r2(789095424, 2, 2), _Th26),
    _Th28 = al_cons(xa_r4a_r2(789619712, 2, 2), _Th27),
    _Th29 = al_cons(['add-r', 15, 3, 14], _Th28),
    _Th30 = al_cons(['ldr-x', 15, 15, 0], _Th29),
    _Th31 = al_cons(xa_r4a_r2(1308888064, 3, 15), _Th30),
    _Th32 = al_cons(xa_r4a_r3(245399552, 0, 2, 3), _Th31),
    _Th33 = al_cons(xa_r4a_r3(1319141376, 1, 2, 3), _Th32),
    _Th34 = al_cons(['add-i', 12, 12, 1], _Th33),
    _Th35 = al_cons([b, ".Lr4rh_t"], _Th34),
    _Th36 = al_cons([lbl, ".Lr4rh_fin"], _Th35),
    _Th37 = al_cons(['str-q', 0, 31, 0], _Th36),
    _Th38 = al_cons(['str-q', 1, 31, 16], _Th37),
    _Th39 = al_cons([movz, 12, 0, 0], _Th38),
    _Th40 = al_cons([lbl, ".Lr4rh_c"], _Th39),
    _Th41 = al_cons([ubfm, 14, 12, 61, 60], _Th40),
    _Th42 = al_cons(['add-r', 14, 17, 14], _Th41),
    _Th43 = al_cons(['ldr-x', 15, 14, 0], _Th42),
    _Th44 = al_cons([cbnz, 7, ".Lr4rh_div"], _Th43),
    _Th45 = al_cons(['add-r', 15, 15, 8], _Th44),
    _Th46 = al_cons([asrv, 15, 15, 9], _Th45),
    _Th47 = al_cons([b, ".Lr4rh_cl"], _Th46),
    _Th48 = al_cons([lbl, ".Lr4rh_div"], _Th47),
    _Th49 = al_cons([ubfm, 15, 15, 56, 55], _Th48),
    _Th50 = al_cons(['add-r', 15, 15, 8], _Th49),
    _Th51 = al_cons([udiv, 15, 15, 9], _Th50),
    _Th52 = al_cons([lbl, ".Lr4rh_cl"], _Th51),
    _Th53 = al_cons([movn, 16, 0, 0], _Th52),
    _Th54 = al_cons([ubfm, 16, 16, 33, 32], _Th53),
    _Th55 = al_cons(['cmp-r', 15, 16], _Th54),
    _Th56 = al_cons([bcond, "ge", ".Lr4rh_hi"], _Th55),
    _Th57 = al_cons(['mov-rr', 15, 16], _Th56),
    _Th58 = al_cons([lbl, ".Lr4rh_hi"], _Th57),
    _Th59 = al_cons([movz, 16, 32767, 1], _Th58),
    _Th60 = al_cons([movk, 16, 65535, 0], _Th59),
    _Th61 = al_cons(['cmp-r', 15, 16], _Th60),
    _Th62 = al_cons([bcond, "le", ".Lr4rh_st"], _Th61),
    _Th63 = al_cons(['mov-rr', 15, 16], _Th62),
    _Th64 = al_cons([lbl, ".Lr4rh_st"], _Th63),
    _Th65 = al_cons([ubfm, 14, 10, 62, 61], _Th64),
    _Th66 = al_cons(['add-r', 14, 14, 12], _Th65),
    _Th67 = al_cons([ubfm, 14, 14, 62, 61], _Th66),
    _Th68 = al_cons(['add-r', 14, 0, 14], _Th67),
    _Th69 = al_cons(['str-w', 15, 14, 0], _Th68),
    _Th70 = al_cons(['add-i', 12, 12, 1], _Th69),
    _Th71 = al_cons(['cmp-i', 12, 4], _Th70),
    _Th72 = al_cons([bcond, "lo", ".Lr4rh_c"], _Th71),
    _Th73 = al_cons(['add-i', 10, 10, 1], _Th72),
    _Th74 = al_cons([b, ".Lr4rh_d"], _Th73),
    _Th75 = al_cons([lbl, ".Lr4rh_ok"], _Th74),
    _Th76 = al_cons(['add-i', 31, 31, 32], _Th75),
    _Th77 = al_cons([movz, 0, 0, 0], _Th76),
    _Th78 = al_cons(['str-x', 31, 28, 224], _Th77),
    al_cons([ret], _Th78)
end).

%% Emit `rt_r4_resample_v16_hw(x0=dst, x1=hbuf, x2=hstr, x3=tidx, x4=tw, x5=desc) -> x0=0`.
%% NEON vertical resampler with exact 64-bit `smlal`/`smlal2` accumulators for all i32 hbuf values.
% local
xa_r4a_resample_v16_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = al_cons(['sub-i', 31, 31, 32], _Th1),
    _Th3 = al_cons(['add-i', 17, 31, 0], _Th2),
    _Th4 = al_cons(['ldr-x', 6, 5, 8], _Th3),
    _Th5 = al_cons(['ldr-x', 7, 5, 32], _Th4),
    _Th6 = al_cons(['ldr-x', 8, 5, 40], _Th5),
    _Th7 = al_cons(['ldr-x', 9, 5, 48], _Th6),
    _Th8 = al_cons(['ldr-x', 10, 5, 56], _Th7),
    _Th9 = al_cons([movz, 11, 0, 0], _Th8),
    _Th10 = al_cons([lbl, ".Lr4rv_k"], _Th9),
    _Th11 = al_cons(['cmp-r', 11, 6], _Th10),
    _Th12 = al_cons([bcond, "hs", ".Lr4rv_ok"], _Th11),
    _Th13 = al_cons(['ldr-x', 12, 5, 16], _Th12),
    _Th14 = al_cons(['ldr-x', 13, 5, 24], _Th13),
    _Th15 = al_cons(['v-movi0', 0], _Th14),
    _Th16 = al_cons(['v-movi0', 1], _Th15),
    _Th17 = al_cons([lbl, ".Lr4rv_t"], _Th16),
    _Th18 = al_cons(['cmp-r', 12, 13], _Th17),
    _Th19 = al_cons([bcond, "hs", ".Lr4rv_fin"], _Th18),
    _Th20 = al_cons([ubfm, 14, 12, 61, 60], _Th19),
    _Th21 = al_cons(['add-r', 15, 3, 14], _Th20),
    _Th22 = al_cons(['ldr-x', 15, 15, 0], _Th21),
    _Th23 = al_cons(['sub-r', 15, 15, 7], _Th22),
    _Th24 = al_cons([mul, 15, 15, 2], _Th23),
    _Th25 = al_cons(['add-r', 15, 15, 11], _Th24),
    _Th26 = al_cons([ubfm, 15, 15, 62, 61], _Th25),
    _Th27 = al_cons(['add-r', 15, 1, 15], _Th26),
    _Th28 = al_cons(['ldr-q', 2, 15, 0], _Th27),
    _Th29 = al_cons(['add-r', 15, 4, 14], _Th28),
    _Th30 = al_cons(['ldr-x', 15, 15, 0], _Th29),
    _Th31 = al_cons(xa_r4a_r2(1308888064, 3, 15), _Th30),
    _Th32 = al_cons(xa_r4a_r3(245399552, 0, 2, 3), _Th31),
    _Th33 = al_cons(xa_r4a_r3(1319141376, 1, 2, 3), _Th32),
    _Th34 = al_cons(['add-i', 12, 12, 1], _Th33),
    _Th35 = al_cons([b, ".Lr4rv_t"], _Th34),
    _Th36 = al_cons([lbl, ".Lr4rv_fin"], _Th35),
    _Th37 = al_cons(['str-q', 0, 31, 0], _Th36),
    _Th38 = al_cons(['str-q', 1, 31, 16], _Th37),
    _Th39 = al_cons([movz, 12, 0, 0], _Th38),
    _Th40 = al_cons([lbl, ".Lr4rv_c"], _Th39),
    _Th41 = al_cons([ubfm, 14, 12, 61, 60], _Th40),
    _Th42 = al_cons(['add-r', 14, 17, 14], _Th41),
    _Th43 = al_cons(['ldr-x', 15, 14, 0], _Th42),
    _Th44 = al_cons(['add-r', 15, 15, 9], _Th43),
    _Th45 = al_cons([cbnz, 8, ".Lr4rv_div"], _Th44),
    _Th46 = al_cons([asrv, 15, 15, 10], _Th45),
    _Th47 = al_cons([b, ".Lr4rv_cl"], _Th46),
    _Th48 = al_cons([lbl, ".Lr4rv_div"], _Th47),
    _Th49 = al_cons(['cmp-i', 15, 0], _Th48),
    _Th50 = al_cons([bcond, "gt", ".Lr4rv_dp"], _Th49),
    _Th51 = al_cons([movz, 15, 0, 0], _Th50),
    _Th52 = al_cons([b, ".Lr4rv_cl"], _Th51),
    _Th53 = al_cons([lbl, ".Lr4rv_dp"], _Th52),
    _Th54 = al_cons([udiv, 15, 15, 10], _Th53),
    _Th55 = al_cons([lbl, ".Lr4rv_cl"], _Th54),
    _Th56 = al_cons(['cmp-i', 15, 0], _Th55),
    _Th57 = al_cons([bcond, "ge", ".Lr4rv_hi"], _Th56),
    _Th58 = al_cons([movz, 15, 0, 0], _Th57),
    _Th59 = al_cons([lbl, ".Lr4rv_hi"], _Th58),
    _Th60 = al_cons(['cmp-i', 15, 255], _Th59),
    _Th61 = al_cons([bcond, "le", ".Lr4rv_st"], _Th60),
    _Th62 = al_cons([movz, 15, 255, 0], _Th61),
    _Th63 = al_cons([lbl, ".Lr4rv_st"], _Th62),
    _Th64 = al_cons(['add-r', 14, 11, 12], _Th63),
    _Th65 = al_cons(['add-r', 14, 0, 14], _Th64),
    _Th66 = al_cons(['str-b', 15, 14, 0], _Th65),
    _Th67 = al_cons(['add-i', 12, 12, 1], _Th66),
    _Th68 = al_cons(['cmp-i', 12, 4], _Th67),
    _Th69 = al_cons([bcond, "lo", ".Lr4rv_c"], _Th68),
    _Th70 = al_cons(['add-i', 11, 11, 4], _Th69),
    _Th71 = al_cons([b, ".Lr4rv_k"], _Th70),
    _Th72 = al_cons([lbl, ".Lr4rv_ok"], _Th71),
    _Th73 = al_cons(['add-i', 31, 31, 32], _Th72),
    _Th74 = al_cons([movz, 0, 0, 0], _Th73),
    _Th75 = al_cons(['str-x', 31, 28, 224], _Th74),
    al_cons([ret], _Th75)
end).

%% Dispatch R4 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R4 leaf).
xa_a64_r4_media_leaf_ir(Fname, Lbl) ->
    case (Fname =:= "rt_r4_byte_op_hw") of
        true -> xa_r4a_byte_op_ir(Lbl);
        false -> case (Fname =:= "rt_r4_swizzle4_hw") of
            true -> xa_r4a_swizzle4_ir(Lbl);
            false -> case (Fname =:= "rt_r4_deinterleave_hw") of
                true -> xa_r4a_deinterleave_ir(Lbl);
                false -> case (Fname =:= "rt_r4_interleave_hw") of
                    true -> xa_r4a_interleave_ir(Lbl);
                    false -> case (Fname =:= "rt_r4_macc_u8_hw") of
                        true -> xa_r4a_macc_u8_ir(Lbl);
                        false -> case (Fname =:= "rt_r4_resample_h_hw") of
                            true -> xa_r4a_resample_h_ir(Lbl);
                            false -> case (Fname =:= "rt_r4_resample_v16_hw") of
                                true -> xa_r4a_resample_v16_ir(Lbl);
                                false -> xa_a64_r5_media_leaf_ir(Fname, Lbl)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Swap an ARMv8 relational condition code for operand-reversed `cmp b, a` (`nil` for non-relational `mi`/`pl`/`vs`/`vc`).
xa_be_a64_swap_rel_cc(Cc) ->
    case ((Cc =:= "eq") orelse (Cc =:= "e")) of
        true -> "eq";
        false -> case (Cc =:= "ne") of
            true -> "ne";
            false -> case ((Cc =:= "lt") orelse (Cc =:= "l")) of
                true -> "gt";
                false -> case ((Cc =:= "gt") orelse (Cc =:= "g")) of
                    true -> "lt";
                    false -> case (Cc =:= "le") of
                        true -> "ge";
                        false -> case (Cc =:= "ge") of
                            true -> "le";
                            false -> case ((Cc =:= "lo") orelse (Cc =:= "cc") orelse (Cc =:= "b")) of
                                true -> "hi";
                                false -> case ((Cc =:= "hi") orelse (Cc =:= "a")) of
                                    true -> "lo";
                                    false -> case ((Cc =:= "ls") orelse (Cc =:= "be")) of
                                        true -> "hs";
                                        false -> case ((Cc =:= "hs") orelse (Cc =:= "cs") orelse (Cc =:= "ae")) of
                                            true -> "ls";
                                            false -> nil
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

%% Fold `(ubfm/sbfm d rn ...) + (cmp-r d other) + <single rel-CC consumer>` -> `(cmp-r-{lsl|lsr|asr} other rn k) + <swapped consumer>`.
xa_be_a64_pp_fold_shift_cmp_l(Ins, I1, Tail, LblM, LinM, FlagM, CallUseM, SingleRetP, RawMvP) ->
    case ((Tail =:= nil orelse Tail =:= []) orelse
        (FlagM =:= nil orelse FlagM =:= []) orelse
        (not (al_car(I1) =:= 'cmp-r'))) of
        true -> nil;
        false ->
            D = al_nth(1, Ins),
            Rn = al_nth(2, Ins),
            Sk = xa_be_a64_peep_shift_kind(Ins),
            case ((Sk =:= nil orelse Sk =:= []) orelse
                (not (D < 31)) orelse
                (not (Rn < 31)) orelse
                (not (al_nth(1, I1) =:= D)) orelse
                (al_nth(2, I1) =:= D) orelse
                (not (al_nth(2, I1) < 31))) of
                true -> nil;
                false ->
                    Other = al_nth(2, I1),
                    I2 = al_car(Tail),
                    Tail2 = al_cdr(Tail),
                    Op2 = al_car(I2),
                    Cop = case al_car(Sk) of
                        lsl -> 'cmp-r-lsl';
                        lsr -> 'cmp-r-lsr';
                        _ -> 'cmp-r-asr'
                    end,
                    Ncmp = [Cop, Other, Rn, al_cdr(Sk)],
                    case (Op2 =:= bcond) of
                        true -> Scc = xa_be_a64_swap_rel_cc(al_nth(1, I2)),
                        Tgt = al_nth(2, I2),
                        case ((not (Scc =:= nil orelse Scc =:= [])) andalso
                            al_truthy(xa_be_a64_peep_flags_dead_both_p(Tail2, Tgt, FlagM)) andalso
                            al_truthy(xa_be_a64_pp_dead_at_lbl_p(D, Tgt, LblM, LinM)) andalso
                            al_truthy(xa_be_a64_pp_dead_after_p(D, Tail2, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32))) of
                            true -> al_cons([Ncmp, [bcond, Scc, Tgt]], Tail2);
                            false -> nil
                        end;
                        false -> case (Op2 =:= cset) of
                            true -> Scc_1 = xa_be_a64_swap_rel_cc(al_nth(2, I2)),
                            case ((not (Scc_1 =:= nil orelse Scc_1 =:= [])) andalso
                                al_truthy(xa_be_a64_peep_flags_dead_next_p(Tail2, FlagM, 16)) andalso
                                ((al_nth(1, I2) =:= D) orelse
                                    al_truthy(xa_be_a64_pp_dead_after_p(D, Tail2, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32)))) of
                                true -> al_cons([Ncmp, [cset, al_nth(1, I2), Scc_1]], Tail2);
                                false -> nil
                            end;
                            false -> case ((Op2 =:= csel) orelse
                                (Op2 =:= csinc) orelse
                                (Op2 =:= csinv) orelse
                                (Op2 =:= csneg) orelse
                                (Op2 =:= 'fcsel-d')) of
                                true -> Scc_2 = xa_be_a64_swap_rel_cc(al_nth(4, I2)),
                                IsFp = (Op2 =:= 'fcsel-d'),
                                ReadsD = ((not al_truthy(IsFp)) andalso ((al_nth(2, I2) =:= D) orelse (al_nth(3, I2) =:= D))),
                                case ((not (Scc_2 =:= nil orelse Scc_2 =:= [])) andalso
                                    (not al_truthy(ReadsD)) andalso
                                    al_truthy(xa_be_a64_peep_flags_dead_next_p(Tail2, FlagM, 16)) andalso
                                    (((not al_truthy(IsFp)) andalso (al_nth(1, I2) =:= D)) orelse
                                        al_truthy(xa_be_a64_pp_dead_after_p(D, Tail2, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32)))) of
                                    true -> al_cons([Ncmp, [Op2, al_nth(1, I2), al_nth(2, I2), al_nth(3, I2), Scc_2]], Tail2);
                                    false -> nil
                                end;
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% True when `mid` is a pure non-flag, non-store, non-branch op safe to hoist across `(shift/mul d r1 [r2])`.
% local
xa_be_a64_pp_g1_sink_mid_p(Mid, D, R1, R2) ->
    Op = al_car(Mid),
    case al_truthy(case Op of
        AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= movn; AlCase_1 =:= 'mov-rr'; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'add-r'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= 'and-r'; AlCase_1 =:= 'bic-r'; AlCase_1 =:= 'orr-r'; AlCase_1 =:= 'eor-r'; AlCase_1 =:= 'orn-r'; AlCase_1 =:= 'and-bm'; AlCase_1 =:= 'and-bm0'; AlCase_1 =:= 'orr-bm'; AlCase_1 =:= 'orr-bm0'; AlCase_1 =:= 'eor-bm'; AlCase_1 =:= 'eor-bm0'; AlCase_1 =:= ubfm; AlCase_1 =:= sbfm; AlCase_1 =:= 'neg-r'; AlCase_1 =:= 'mvn-r'; AlCase_1 =:= mul; AlCase_1 =:= lslv; AlCase_1 =:= lsrv; AlCase_1 =:= asrv; AlCase_1 =:= 'ror-i32'; AlCase_1 =:= 'ror-i64'; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'ldr-s'; AlCase_1 =:= 'ldur-s'; AlCase_1 =:= 'ldr-q'; AlCase_1 =:= 'ldur-q'; AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'ldr-rw'; AlCase_1 =:= 'ldrsw-rx'; AlCase_1 =:= 'ldr-rh'; AlCase_1 =:= 'ldrsh-rx'; AlCase_1 =:= 'ldr-rb'; AlCase_1 =:= 'ldrsb-rx' -> true;
        _ -> nil
    end) of
        true ->
            begin
                Ud = xa_be_a64_peep_live_ud(Mid, 0, 0, nil),
                case (Ud =:= 536870911) of
                    true -> nil;
                    false ->
                        U = (Ud band 536870911),
                        Df = (Ud bsr 29),
                        (((U band al_wrap((1 bsl (D band 63)))) =:= 0) andalso
                            ((Df band al_wrap((1 bsl (D band 63)))) =:= 0) andalso
                            ((Df band al_wrap((1 bsl (R1 band 63)))) =:= 0) andalso
                            ((R2 < 0) orelse ((Df band al_wrap((1 bsl (R2 band 63)))) =:= 0)))
                end
            end;
        false -> nil
    end.

%% Fold `(mul d ma mb)` + `(add-r/sub-r ...)` into 1-insn `(madd/msub ...)` when `d` is overwritten or dead.
xa_be_a64_pp_fold_mul_one(Ins, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    case (not ((al_car(Ins) =:= mul) andalso
        ((al_car(I1) =:= 'add-r') orelse (al_car(I1) =:= 'sub-r')) andalso
        (al_nth(1, Ins) < 31) andalso
        (al_nth(2, Ins) < 31) andalso
        (al_nth(3, Ins) < 31) andalso
        (al_nth(1, I1) < 31) andalso
        (al_nth(2, I1) < 31) andalso
        (al_nth(3, I1) < 31) andalso
        ((al_nth(1, I1) =:= al_nth(1, Ins)) orelse
            al_truthy(xa_be_a64_pp_dead_after_p(
                al_nth(1, Ins),
                Tail,
                LblM,
                LinM,
                CallUseM,
                SingleRetP,
                SingleRetP,
                RawMvP,
                32
            ))))) of
        true -> nil;
        false ->
            D = al_nth(1, Ins),
            Ma = al_nth(2, Ins),
            Mb = al_nth(3, Ins),
            Dst = al_nth(1, I1),
            X = al_nth(2, I1),
            Y = al_nth(3, I1),
            case ((al_car(I1) =:= 'add-r') andalso (X =:= D) andalso (not (Y =:= D))) of
                true -> al_cons([madd, Dst, Ma, Mb, Y], Tail);
                false -> case ((al_car(I1) =:= 'add-r') andalso (Y =:= D) andalso (not (X =:= D))) of
                    true -> al_cons([madd, Dst, Ma, Mb, X], Tail);
                    false -> case ((al_car(I1) =:= 'sub-r') andalso (Y =:= D) andalso (not (X =:= D))) of
                        true -> al_cons([msub, Dst, Ma, Mb, X], Tail);
                        false -> nil
                    end
                end
            end
    end.

%% Fold `(mov-rr r s)` into register-offset load OR store `(ldr/str-r* rt rn rm sb)` when `r` is overwritten or dead.
xa_be_a64_pp_fold_mov_memrx(R, S, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    Op1 = al_car(I1),
    case al_truthy(case Op1 of
        AlCase_1 when AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'ldr-rw'; AlCase_1 =:= 'ldrsw-rx'; AlCase_1 =:= 'ldr-rh'; AlCase_1 =:= 'ldrsh-rx'; AlCase_1 =:= 'ldr-rb'; AlCase_1 =:= 'ldrsb-rx' -> true;
        _ -> nil
    end) of
        true -> Rt = al_nth(1, I1),
        Rn = al_nth(2, I1),
        Rm = al_nth(3, I1),
        Sb = al_nth(4, I1),
        case (((Rn =:= R) orelse (Rm =:= R)) andalso
            ((Rt =:= R) orelse
                al_truthy(xa_be_a64_pp_dead_after_p(R, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32)))) of
            true ->
                al_cons([
    Op1,
    Rt,
    case (Rn =:= R) of
        true -> S;
        false -> Rn
    end,
    case (Rm =:= R) of
        true -> S;
        false -> Rm
    end,
    Sb
], Tail);
            false -> nil
        end;
        false -> case al_truthy(case Op1 of
            AlCase_2 when AlCase_2 =:= 'str-rx'; AlCase_2 =:= 'str-rw'; AlCase_2 =:= 'str-rh'; AlCase_2 =:= 'str-rb' -> true;
            _ -> nil
        end) of
            true -> Rt_1 = al_nth(1, I1),
            Rn_1 = al_nth(2, I1),
            Rm_1 = al_nth(3, I1),
            Sb_1 = al_nth(4, I1),
            case (((Rt_1 =:= R) orelse (Rn_1 =:= R) orelse (Rm_1 =:= R)) andalso
                al_truthy(xa_be_a64_pp_dead_after_p(R, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32))) of
                true ->
                    al_cons([
    Op1,
    case (Rt_1 =:= R) of
        true -> S;
        false -> Rt_1
    end,
    case (Rn_1 =:= R) of
        true -> S;
        false -> Rn_1
    end,
    case (Rm_1 =:= R) of
        true -> S;
        false -> Rm_1
    end,
    Sb_1
], Tail);
                false -> nil
            end;
            false -> nil
        end
    end.

%% Single-instruction Wave-2 extensions for `xa-be-a64-pp-ext-rule`: single-bit `and-bm + cbz/cbnz -> tbz/tbnz`,
%% all-width `movz 0 + str* -> str* xzr/wzr`, and `movz 0 + cmp-r/eor-bm`.
xa_be_a64_pp_ext_rule_w2(Ins, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    Op = al_car(Ins),
    Op1 = al_car(I1),
    case ((Op =:= 'and-bm') andalso
        (al_nth(4, Ins) =:= 0) andalso
        (al_nth(1, Ins) < 31) andalso
        (al_nth(2, Ins) < 31) andalso
        ((Op1 =:= cbz) orelse (Op1 =:= cbnz)) andalso
        (al_nth(1, I1) =:= al_nth(1, Ins)) andalso
        al_truthy(xa_be_a64_pp_dead_at_lbl_p(al_nth(1, Ins), al_nth(2, I1), LblM, LinM)) andalso
        al_truthy(xa_be_a64_pp_dead_after_p(
            al_nth(1, Ins),
            Tail,
            LblM,
            LinM,
            CallUseM,
            SingleRetP,
            SingleRetP,
            RawMvP,
            32
        ))) of
        true -> Bit = (al_wrap((64 - al_nth(3, Ins))) band 63),
        al_cons([
    case (Op1 =:= cbnz) of
        true -> tbnz;
        false -> tbz
    end,
    al_nth(2, Ins),
    Bit,
    al_nth(2, I1)
], Tail);
        false -> case ((Op =:= movz) andalso
            (al_nth(2, Ins) =:= 0) andalso
            (al_nth(3, Ins) =:= 0) andalso
            (al_nth(1, Ins) < 29) andalso
            al_truthy(case Op1 of
                AlCase_1 when AlCase_1 =:= 'str-x'; AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'str-w'; AlCase_1 =:= 'stur-w'; AlCase_1 =:= 'str-h'; AlCase_1 =:= 'stur-h'; AlCase_1 =:= 'str-b'; AlCase_1 =:= 'stur-b' -> true;
                _ -> nil
            end) andalso
            (al_nth(1, I1) =:= al_nth(1, Ins)) andalso
            (not (al_nth(2, I1) =:= al_nth(1, Ins))) andalso
            al_truthy(xa_be_a64_pp_dead_after_p(
                al_nth(1, Ins),
                Tail,
                LblM,
                LinM,
                CallUseM,
                SingleRetP,
                SingleRetP,
                RawMvP,
                32
            ))) of
            true -> al_cons([Op1, 31, al_nth(2, I1), al_nth(3, I1)], Tail);
            false -> case ((Op =:= movz) andalso
                (al_nth(2, Ins) =:= 0) andalso
                (al_nth(3, Ins) =:= 0) andalso
                (al_nth(1, Ins) < 29) andalso
                al_truthy(case Op1 of
                    AlCase_2 when AlCase_2 =:= 'str-rx'; AlCase_2 =:= 'str-rw'; AlCase_2 =:= 'str-rh'; AlCase_2 =:= 'str-rb' -> true;
                    _ -> nil
                end) andalso
                (al_nth(1, I1) =:= al_nth(1, Ins)) andalso
                (not (al_nth(2, I1) =:= al_nth(1, Ins))) andalso
                (not (al_nth(3, I1) =:= al_nth(1, Ins))) andalso
                al_truthy(xa_be_a64_pp_dead_after_p(
                    al_nth(1, Ins),
                    Tail,
                    LblM,
                    LinM,
                    CallUseM,
                    SingleRetP,
                    SingleRetP,
                    RawMvP,
                    32
                ))) of
                true -> al_cons([Op1, 31, al_nth(2, I1), al_nth(3, I1), al_nth(4, I1)], Tail);
                false -> case ((Op =:= movz) andalso
                    (al_nth(2, Ins) =:= 0) andalso
                    (al_nth(3, Ins) =:= 0) andalso
                    (al_nth(1, Ins) < 29) andalso
                    (Op1 =:= 'cmp-r') andalso
                    (al_nth(2, I1) =:= al_nth(1, Ins)) andalso
                    (not (al_nth(1, I1) =:= al_nth(1, Ins))) andalso
                    (al_nth(1, I1) < 31) andalso
                    al_truthy(xa_be_a64_pp_dead_after_p(
                        al_nth(1, Ins),
                        Tail,
                        LblM,
                        LinM,
                        CallUseM,
                        SingleRetP,
                        SingleRetP,
                        RawMvP,
                        32
                    ))) of
                    true -> al_cons(['cmp-i', al_nth(1, I1), 0], Tail);
                    false -> case ((Op =:= movz) andalso
                        (al_nth(2, Ins) =:= 0) andalso
                        (al_nth(3, Ins) =:= 0) andalso
                        (al_nth(1, Ins) < 29) andalso
                        ((Op1 =:= 'eor-bm') orelse (Op1 =:= 'eor-bm0')) andalso
                        (al_nth(2, I1) =:= al_nth(1, Ins)) andalso
                        (al_nth(1, I1) < 29) andalso
                        ((al_nth(1, I1) =:= al_nth(1, Ins)) orelse
                            al_truthy(xa_be_a64_pp_dead_after_p(
                                al_nth(1, Ins),
                                Tail,
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                SingleRetP,
                                RawMvP,
                                32
                            )))) of
                        true -> al_cons([
    case (Op1 =:= 'eor-bm') of
        true -> 'orr-bm';
        false -> 'orr-bm0'
    end,
    al_nth(1, I1),
    31,
    al_nth(3, I1),
    al_nth(4, I1)
], Tail);
                        false -> nil
                    end
                end
            end
        end
    end.

%% Fold `(cset c cc); <0..2 flag-preserving ops not touching c>; (add-r dst a b)` (where a or b == c) -> `<ops>; (csinc dst other other (inv cc))`.
% local
xa_be_a64_pp_fold_cset_add(C, Cc, Xs, Mids, Rem, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            I0 = al_car(Xs),
            Tail = al_cdr(Xs),
            case ((al_car(I0) =:= 'add-r') andalso
                (al_nth(1, I0) < 31) andalso
                (al_nth(2, I0) < 31) andalso
                (al_nth(3, I0) < 31) andalso
                ((al_nth(2, I0) =:= C) orelse (al_nth(3, I0) =:= C))) of
                true -> Dst = al_nth(1, I0),
                A = al_nth(2, I0),
                B = al_nth(3, I0),
                Other = case ((B =:= C) andalso (not (A =:= C))) of
                    true -> A;
                    false -> case ((A =:= C) andalso (not (B =:= C))) of
                        true -> B;
                        false -> -1
                    end
                end,
                case ((Other >= 0) andalso
                    ((Dst =:= C) orelse
                        al_truthy(xa_be_a64_pp_dead_after_p(C, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32)))) of
                    true -> al_cons(xa_append_fast(lists:reverse(Mids), [[csinc, Dst, Other, Other, xa_be_a64_invert_cc(Cc)]]), Tail);
                    false -> nil
                end;
                false -> case ((Rem > 0) andalso al_truthy(xa_be_a64_pp_g1_sink_mid_p(I0, C, C, -1))) of
                    true -> xa_be_a64_pp_fold_cset_add(
                        C,
                        Cc,
                        Tail,
                        al_cons(I0, Mids),
                        al_wrap((Rem - 1)),
                        LblM,
                        LinM,
                        CallUseM,
                        SingleRetP,
                        RawMvP
                    );
                    false -> nil
                end
            end
    end.

%% Multi-instruction Wave-2 post-peephole fusions: left-operand shifted `cmp`, gap-1 `shift/mul/mov-rr`, and `cset..add -> csinc`.
%% Returns `(out-xs . tail)` (strictly shorter than consumed input) or nil.
xa_be_a64_pp_ext_multi(Ins, R1, LblM, LinM, FlagM, CallUseM, SingleRetP, RawMvP) ->
    case (R1 =:= nil orelse R1 =:= []) of
        true -> nil;
        false ->
            Op = al_car(Ins),
            I1 = al_car(R1),
            Tail = al_cdr(R1),
            case ((Op =:= cset) andalso (al_nth(1, Ins) < 29) andalso (xa_be_a64_cc_code(al_nth(2, Ins)) < 14)) of
                true -> xa_be_a64_pp_fold_cset_add(
                    al_nth(1, Ins),
                    al_nth(2, Ins),
                    R1,
                    nil,
                    2,
                    LblM,
                    LinM,
                    CallUseM,
                    SingleRetP,
                    RawMvP
                );
                false -> case ((Op =:= ubfm) orelse (Op =:= sbfm)) of
                    true -> Cl = xa_be_a64_pp_fold_shift_cmp_l(Ins, I1, Tail, LblM, LinM, FlagM, CallUseM, SingleRetP, RawMvP),
                    case (not (Cl =:= nil orelse Cl =:= [])) of
                        true -> Cl;
                        false -> case ((is_list(Tail) andalso Tail =/= []) andalso
                            (al_nth(1, Ins) < 29) andalso
                            (al_nth(2, Ins) < 29) andalso
                            (not al_null(xa_be_a64_peep_shift_kind(Ins))) andalso
                            al_truthy(xa_be_a64_pp_g1_sink_mid_p(I1, al_nth(1, Ins), al_nth(2, Ins), -1))) of
                            true -> F1 = xa_be_a64_pp_fold_shift_pub(
                                Ins,
                                al_car(Tail),
                                al_cdr(Tail),
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                RawMvP
                            ),
                            case (not (F1 =:= nil orelse F1 =:= [])) of
                                true -> al_cons([I1, al_car(F1)], al_cdr(F1));
                                false ->
                                    F2 = xa_be_a64_pp_fold_shift_cmp_l(
                                        Ins,
                                        al_car(Tail),
                                        al_cdr(Tail),
                                        LblM,
                                        LinM,
                                        FlagM,
                                        CallUseM,
                                        SingleRetP,
                                        RawMvP
                                    ),
                                    case (not (F2 =:= nil orelse F2 =:= [])) of
                                        true -> al_cons(al_cons(I1, al_car(F2)), al_cdr(F2));
                                        false -> nil
                                    end
                            end;
                            false -> nil
                        end
                    end;
                    false -> case ((Op =:= mul) andalso
                        (is_list(Tail) andalso Tail =/= []) andalso
                        (al_nth(1, Ins) < 29) andalso
                        (al_nth(2, Ins) < 29) andalso
                        (al_nth(3, Ins) < 29) andalso
                        al_truthy(xa_be_a64_pp_g1_sink_mid_p(I1, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins)))) of
                        true -> Fm = xa_be_a64_pp_fold_mul_one(Ins, al_car(Tail), al_cdr(Tail), LblM, LinM, CallUseM, SingleRetP, RawMvP),
                        case (not (Fm =:= nil orelse Fm =:= [])) of
                            true -> al_cons([I1, al_car(Fm)], al_cdr(Fm));
                            false -> nil
                        end;
                        false -> case ((Op =:= 'mov-rr') andalso
                            (is_list(Tail) andalso Tail =/= []) andalso
                            (al_nth(1, Ins) < 29) andalso
                            (al_nth(2, Ins) < 29) andalso
                            (not (al_nth(1, Ins) =:= al_nth(2, Ins))) andalso
                            al_truthy(xa_be_a64_pp_g1_sink_mid_p(I1, al_nth(1, Ins), al_nth(2, Ins), -1))) of
                            true -> Fm_1 = xa_be_a64_pp_fold_mov_memrx(
                                al_nth(1, Ins),
                                al_nth(2, Ins),
                                al_car(Tail),
                                al_cdr(Tail),
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                RawMvP
                            ),
                            case (not (Fm_1 =:= nil orelse Fm_1 =:= [])) of
                                true -> al_cons([I1, al_car(Fm_1)], al_cdr(Fm_1));
                                false -> nil
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Fast intra-block reverse/duplicate copy cleanup (`mov A, B; mov B, A` -> `mov A, B`, `mov A, A` -> drop).
% local
xa_be_a64_pp_clean_rev_mov_loop(Xs, PrevD, PrevS, Acc, Chg) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case al_truthy(Chg) of
                true -> lists:reverse(Acc);
                false -> nil
            end;
        false ->
            Ins = al_car(Xs),
            case ((al_car(Ins) =:= 'mov-rr') andalso (al_nth(1, Ins) < 31) andalso (al_nth(2, Ins) < 31)) of
                true ->
                    D = al_nth(1, Ins),
                    S = al_nth(2, Ins),
                    case (D =:= S) of
                        true -> xa_be_a64_pp_clean_rev_mov_loop(al_cdr(Xs), PrevD, PrevS, Acc, true);
                        false -> case ((PrevD >= 0) andalso
                            (((D =:= PrevS) andalso (S =:= PrevD)) orelse ((D =:= PrevD) andalso (S =:= PrevS)))) of
                            true -> xa_be_a64_pp_clean_rev_mov_loop(al_cdr(Xs), PrevD, PrevS, Acc, true);
                            false -> xa_be_a64_pp_clean_rev_mov_loop(al_cdr(Xs), D, S, al_cons(Ins, Acc), Chg)
                        end
                    end;
                false -> xa_be_a64_pp_clean_rev_mov_loop(al_cdr(Xs), -1, -1, al_cons(Ins, Acc), Chg)
            end
    end.

%% Clean trivial redundant/reverse `mov-rr` pairs exposed by frame-reload forwarding (returns `xs` eq-identical if unchanged).
xa_be_a64_pp_clean_rev_mov(Xs) ->
    R = xa_be_a64_pp_clean_rev_mov_loop(Xs, -1, -1, nil, nil),
    case (R =:= nil orelse R =:= []) of
        true -> Xs;
        false -> R
    end.

%% Gap-1 `ldp` load pairing: `(ldr/ldur r0 b o0); mid; (ldr/ldur r2 b o2)` -> `(ldp-off rlo rhi b q); mid`, or nil.
xa_be_a64_pp_gap1_load(Xs, FpOnly, SafeMin) ->
    case (not ((is_list(Xs) andalso Xs =/= []) andalso
        al_pairp(al_cdr(Xs)) andalso
        al_pairp(al_cdr(al_cdr(Xs))))) of
        true -> nil;
        false ->
            I0 = al_nth(0, Xs),
            I1 = al_nth(1, Xs),
            I2 = al_nth(2, Xs),
            Tail = al_cdr(al_cdr(al_cdr(Xs))),
            M0 = xa_be_a64_peep_mem_info(I0),
            M2 = xa_be_a64_peep_mem_info(I2),
            case (not ((not (M0 =:= nil orelse M0 =:= [])) andalso
                (not (M2 =:= nil orelse M2 =:= [])) andalso
                (al_nth(0, M0) =:= x) andalso
                (al_nth(0, M2) =:= x) andalso
                al_truthy(al_nth(1, M0)) andalso
                al_truthy(al_nth(1, M2)) andalso
                (al_nth(3, M0) =:= al_nth(3, M2)))) of
                true -> nil;
                false ->
                    R0 = al_nth(2, M0),
                    R2 = al_nth(2, M2),
                    B = al_nth(3, M0),
                    O0 = al_nth(4, M0),
                    O2 = al_nth(4, M2),
                    Fwd = (O2 =:= al_wrap((O0 + 8))),
                    Rev = ((not al_truthy(Fwd)) andalso (O0 =:= al_wrap((O2 + 8)))),
                    Lo = case al_truthy(Fwd) of
                        true -> O0;
                        false -> O2
                    end,
                    OkAl = case (al_truthy(Fwd) orelse al_truthy(Rev)) of true -> ((Lo band 7) =:= 0); false -> nil end,
                    Q = case al_truthy(OkAl) of
                        true -> al_div(Lo, 8);
                        false -> 999
                    end,
                    MidOk = case al_truthy(OkAl) of
                        true ->
                            case (Q >= -64) of
                                true ->
                                    case (Q =< 63) of
                                        true ->
                                            case ((not al_truthy(FpOnly)) orelse (B =:= 29)) of
                                                true ->
                                                    case (not (R0 =:= R2)) of
                                                        true ->
                                                            case (R0 < 29) of
                                                                true ->
                                                                    case (R2 < 29) of
                                                                        true ->
                                                                            case (B < 30) of
                                                                                true ->
                                                                                    case (not (B =:= 16)) of
                                                                                        true ->
                                                                                            case (not (B =:= 17)) of
                                                                                                true ->
                                                                                                    case (not (R0 =:= B)) of
                                                                                                        true ->
                                                                                                            case (not (R2 =:= B)) of
                                                                                                                true ->
                                                                                                                    case xa_be_a64_peep_pure_reg_mid_p(I1) of
                                                                                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                                                        _ ->
                                                                                                                            case (B =:= 29) of
                                                                                                                                true ->
                                                                                                                                    case (Lo >= SafeMin) of
                                                                                                                                        true ->
                                                                                                                                            case (Lo < -16) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(case al_car(I1) of
                                                                                                                                                        AlCase_1 when AlCase_1 =:= 'str-x'; AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'str-w'; AlCase_1 =:= 'stur-w'; AlCase_1 =:= 'str-h'; AlCase_1 =:= 'stur-h'; AlCase_1 =:= 'str-b'; AlCase_1 =:= 'stur-b' -> true;
                                                                                                                                                        _ -> nil
                                                                                                                                                    end) of
                                                                                                                                                        true ->
                                                                                                                                                            ((al_nth(2, I1) < 29) andalso (not (al_nth(2, I1) =:= 16)) andalso (not (al_nth(2, I1) =:= 17)));
                                                                                                                                                        false -> nil
                                                                                                                                                    end;
                                                                                                                                                false -> nil
                                                                                                                                            end;
                                                                                                                                        false -> nil
                                                                                                                                    end;
                                                                                                                                false -> nil
                                                                                                                            end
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
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    case (not al_truthy(MidOk)) of
                        true -> nil;
                        false ->
                            Ud = xa_be_a64_peep_live_ud(I1, 0, 0, nil),
                            case (Ud =:= 536870911) of
                                true -> nil;
                                false ->
                                    U = (Ud band 536870911),
                                    Df0 = (Ud bsr 29),
                                    Df = case ((al_car(I1) =:= movk) andalso (al_nth(1, I1) < 29)) of
                                        true -> (Df0 bor al_wrap((1 bsl (al_nth(1, I1) band 63))));
                                        false -> Df0
                                    end,
                                    case (((U band al_wrap((1 bsl (R2 band 63)))) =:= 0) andalso
                                        ((Df band al_wrap((1 bsl (R2 band 63)))) =:= 0) andalso
                                        ((Df band al_wrap((1 bsl (B band 63)))) =:= 0)) of
                                        true ->
                                            Rlo = case al_truthy(Fwd) of
                                                true -> R0;
                                                false -> R2
                                            end,
                                            Rhi = case al_truthy(Fwd) of
                                                true -> R2;
                                                false -> R0
                                            end,
                                            [Tail | [['ldp-off', Rlo, Rhi, B, Q], I1]];
                                        false -> nil
                                    end
                            end
                    end
            end
    end.

%% Scan up to `rem` straight-line prologue ops for an overwriting `(stur-x/str-x rNew 29 o1|o2)` after `(stp-off rA rB 29 q)`.
% local
xa_be_a64_dfp_scan(Xs, O1, O2, Wmask, Seen, Rem, Prev) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Rem =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 'stur-x') orelse (Op =:= 'str-x')) andalso (al_nth(2, Ins) =:= 29)) of
                true -> Rv = al_nth(1, Ins),
                Off = al_nth(3, Ins),
                case (not ((Off band 7) =:= 0)) of
                    true -> nil;
                    false -> case (((Off =:= O1) orelse (Off =:= O2)) andalso
                        al_null(maps:get(Off, Seen, nil)) andalso
                        (Rv < 29) andalso
                        (not (Rv =:= 16)) andalso
                        (not (Rv =:= 17)) andalso
                        ((Wmask band al_wrap((1 bsl (Rv band 63)))) =:= 0)) of
                        true -> [Off, Rv, xa_rev_prepend(Prev, al_cdr(Xs))];
                        false -> xa_be_a64_dfp_scan(
                            al_cdr(Xs),
                            O1,
                            O2,
                            Wmask,
                            al_put(Seen, Off, true),
                            al_wrap((Rem - 1)),
                            al_cons(Ins, Prev)
                        )
                    end
                end;
                false -> case ((Op =:= 'stp-off') andalso (al_nth(3, Ins) =:= 29)) of
                    true -> S1 = al_wrap((al_nth(4, Ins) * 8)),
                    xa_be_a64_dfp_scan(
                        al_cdr(Xs),
                        O1,
                        O2,
                        Wmask,
                        al_put(al_put(Seen, S1, true), al_wrap((S1 + 8)), true),
                        al_wrap((Rem - 1)),
                        al_cons(Ins, Prev)
                    );
                    false -> case ((Op =:= 'mov-rr') andalso (al_nth(1, Ins) < 29) andalso (al_nth(2, Ins) < 31)) of
                        true -> xa_be_a64_dfp_scan(
                            al_cdr(Xs),
                            O1,
                            O2,
                            (Wmask bor al_wrap((1 bsl (al_nth(1, Ins) band 63)))),
                            Seen,
                            al_wrap((Rem - 1)),
                            al_cons(Ins, Prev)
                        );
                        false -> nil
                    end
                end
            end
    end.

%% Fold dead prologue `nil`-slot stores strictly within the initial frame setup (after `stp-pre 29 30 31 -2; mov-rr 29 31`,
%% stopping permanently at the first call/branch/label so post-call `[A-CSP]` GC-slot nil scrubs are NEVER altered).
% local
xa_be_a64_dfp_loop(Xs, SafeMin, Mode, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (Mode =:= 2) of
            true -> xa_rev_prepend(Acc, Xs);
            false -> Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Mode =:= 0) of
                true -> case ((Op =:= 'stp-pre') andalso
                    (al_nth(1, Ins) =:= 29) andalso
                    (al_nth(2, Ins) =:= 30) andalso
                    (al_nth(3, Ins) =:= 31) andalso
                    al_pairp(al_cdr(Xs)) andalso
                    (al_car(al_cdr(Xs)) =:= ['mov-rr', 29, 31])) of
                    true -> xa_be_a64_dfp_loop(al_cdr(al_cdr(Xs)), SafeMin, 1, [al_car(al_cdr(Xs)) | al_cons(Ins, Acc)]);
                    false -> xa_be_a64_dfp_loop(al_cdr(Xs), SafeMin, 0, al_cons(Ins, Acc))
                end;
                false -> case al_truthy(case Op of
                    AlCase_1 when AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= svc; AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= brk -> true;
                    _ -> nil
                end) of
                    true -> xa_rev_prepend(Acc, Xs);
                    false -> case ((Op =:= 'stp-off') andalso (al_nth(3, Ins) =:= 29)) of
                        true -> Ra = al_nth(1, Ins),
                        Rb = al_nth(2, Ins),
                        Q = al_nth(4, Ins),
                        O1 = al_wrap((Q * 8)),
                        O2 = al_wrap((O1 + 8)),
                        C1 = ((Ra =:= 16) andalso (O1 >= SafeMin) andalso (O1 < -16)),
                        C2 = ((Rb =:= 16) andalso (O2 >= SafeMin) andalso (O2 < -16)),
                        case (not (al_truthy(C1) orelse al_truthy(C2))) of
                            true -> xa_be_a64_dfp_loop(al_cdr(Xs), SafeMin, 1, al_cons(Ins, Acc));
                            false ->
                                M = xa_be_a64_dfp_scan(
                                    al_cdr(Xs),
                                    case al_truthy(C1) of
                                        true -> O1;
                                        false -> 999999
                                    end,
                                    case al_truthy(C2) of
                                        true -> O2;
                                        false -> 999999
                                    end,
                                    0,
                                    #{},
                                    10,
                                    nil
                                ),
                                case (M =:= nil orelse M =:= []) of
                                    true -> xa_be_a64_dfp_loop(al_cdr(Xs), SafeMin, 1, al_cons(Ins, Acc));
                                    false ->
                                        Mo = al_nth(0, M),
                                        Rv = al_nth(1, M),
                                        Nins = [
                                            'stp-off',
                                            case (Mo =:= O1) of
                                                true -> Rv;
                                                false -> Ra
                                            end,
                                            case (Mo =:= O2) of
                                                true -> Rv;
                                                false -> Rb
                                            end,
                                            29,
                                            Q
                                        ],
                                        xa_be_a64_dfp_loop(al_cons(Nins, al_nth(2, M)), SafeMin, 1, Acc)
                                end
                        end;
                        false -> xa_be_a64_dfp_loop(al_cdr(Xs), SafeMin, 1, al_cons(Ins, Acc))
                    end
                end
            end
        end
    end.

%% Run entry-prologue-only dead private frame-slot `nil`-store folding when `safe-min < -16` (preserves all post-call `[A-CSP]` scrubs).
xa_be_a64_pp_fold_dead_fp_st(Xs, SafeMin) ->
    case (SafeMin >= -16) of
        true -> Xs;
        false -> xa_be_a64_dfp_loop(Xs, SafeMin, 0, nil)
    end.

%% Build `lbl -> list-of-jump-indices` map across IR vector `v[0..n)`.
xa_be_a64_cd_jsrc(V, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Tgt = xa_be_a64_lh_jmp_tgt(al_at(V, I)),
            xa_be_a64_cd_jsrc(
                V,
                al_wrap((I + 1)),
                N,
                case (Tgt =:= nil orelse Tgt =:= []) of
                    true -> M;
                    false ->
                        al_put(M, Tgt, al_cons(I, case maps:is_key(Tgt, M) of
                    true -> maps:get(Tgt, M, nil);
                    false -> nil
                end))
                end
            )
    end.

%% True when instruction `ins` is a pure non-call, non-store op allowed inside a cold negative-index adjustment block.
% local
xa_be_a64_cd_op_ok_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 'add-r'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'cmp-r'; AlCase_1 =:= 'cmp-i'; AlCase_1 =:= 'cmn-i'; AlCase_1 =:= 'mov-rr'; AlCase_1 =:= ubfm; AlCase_1 =:= sbfm; AlCase_1 =:= 'and-bm'; AlCase_1 =:= 'and-bm0'; AlCase_1 =:= 'orr-bm'; AlCase_1 =:= 'orr-bm0'; AlCase_1 =:= movz; AlCase_1 =:= movn -> true;
        _ -> nil
    end.

%% True when instruction `ins` is an unconditional terminator preventing fallthrough into the following label.
% local
xa_be_a64_cd_uncond_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
        _ -> nil
    end.

%% Walk backward from `k` (up to `rem` steps) to find the opening `(lbl clbl)` of a pure cold side-block, accumulating `(use . def)`.
% local
xa_be_a64_cd_scan_back(V, K, Rem, UM, DM) ->
    case ((K < 0) orelse (Rem =< 0)) of
        true -> nil;
        false -> case (al_car(al_at(V, K)) =:= lbl) of
            true -> case ((K > 0) andalso al_truthy(xa_be_a64_cd_uncond_p(al_at(V, al_wrap((K - 1)))))) of
                true -> [al_car(al_cdr(al_at(V, K))), UM, DM];
                false -> nil
            end;
            false -> case al_truthy(xa_be_a64_cd_op_ok_p(al_at(V, K))) of
                true -> Ud = xa_be_a64_peep_live_ud(al_at(V, K), 0, 0, nil),
                case (Ud =:= 536870911) of
                    true -> nil;
                    false ->
                        xa_be_a64_cd_scan_back(
                            V,
                            al_wrap((K - 1)),
                            al_wrap((Rem - 1)),
                            (UM bor (Ud band 536870911)),
                            (DM bor (Ud bsr 29))
                        )
                end;
                false -> nil
            end
        end
    end.

%% Verify external jump `j` targeting `ret-pos` in `[in-s..in-e]` is a single-entry pure cold diamond entered strictly
%% from `[in-s..src-hi]`. Returns `(list use-m def-m ft-tgt)` or nil.
xa_be_a64_cold_diam_info(V, J, N, InS, SrcHi, Jcnt, Jsrc) ->
    Jins = al_at(V, J),
    Jud = xa_be_a64_peep_live_ud(Jins, 0, 0, nil),
    Sb = case (Jud =:= 536870911) of
        true -> nil;
        false -> xa_be_a64_cd_scan_back(V, al_wrap((J - 1)), 8, (Jud band 536870911), (Jud bsr 29))
    end,
    case (Sb =:= nil orelse Sb =:= []) of
        true -> nil;
        false ->
            Clbl = al_nth(0, Sb),
            Srcs = case maps:is_key(Clbl, Jsrc) of
                true -> maps:get(Clbl, Jsrc, nil);
                false -> nil
            end,
            case (not (maps:is_key(Clbl, Jcnt) andalso
                (maps:get(Clbl, Jcnt, nil) =:= 1) andalso
                (is_list(Srcs) andalso Srcs =/= []) andalso
                al_null(al_cdr(Srcs)) andalso
                (al_car(Srcs) >= InS) andalso
                (al_car(Srcs) =< SrcHi))) of
                true -> nil;
                false ->
                    Jop = al_car(Jins),
                    case (Jop =:= b) of
                        true -> [al_nth(1, Sb), al_nth(2, Sb), nil];
                        false -> case ((al_wrap((J + 1)) < N) andalso (al_car(al_at(V, al_wrap((J + 1)))) =:= b)) of
                            true -> [al_nth(1, Sb), al_nth(2, Sb), al_car(al_cdr(al_at(V, al_wrap((J + 1)))))];
                            false -> case ((al_wrap((J + 2)) < N) andalso
                                (al_car(al_at(V, al_wrap((J + 1)))) =:= bl) andalso
                                al_truthy(xa_be_a64_compact_exit_trap_p(al_car(al_cdr(al_at(V, al_wrap((J + 1))))))) andalso
                                (al_car(al_at(V, al_wrap((J + 2)))) =:= brk)) of
                                true -> [al_nth(1, Sb), al_nth(2, Sb), nil];
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Verify every jump in `js` targeting a label inside `[in-s..in-e]` is either internal or a valid pure cold diamond.
%% Returns `(list extra-use extra-def extra-ex-m)` or nil.
xa_be_a64_cd_check_jumps(V, Js, N, InS, InE, SrcHi, Jcnt, Jsrc, LblM, LinM, Eu, Ed, Ex) ->
    case (Js =:= nil orelse Js =:= []) of
        true -> [Eu, Ed, Ex];
        false ->
            J = al_car(Js),
            case ((J >= InS) andalso (J =< InE)) of
                true -> xa_be_a64_cd_check_jumps(V, al_cdr(Js), N, InS, InE, SrcHi, Jcnt, Jsrc, LblM, LinM, Eu, Ed, Ex);
                false ->
                    Ci = xa_be_a64_cold_diam_info(V, J, N, InS, SrcHi, Jcnt, Jsrc),
                    case (Ci =:= nil orelse Ci =:= []) of
                        true -> nil;
                        false ->
                            Et = al_nth(2, Ci),
                            xa_be_a64_cd_check_jumps(
                                V,
                                al_cdr(Js),
                                N,
                                InS,
                                InE,
                                SrcHi,
                                Jcnt,
                                Jsrc,
                                LblM,
                                LinM,
                                (Eu bor al_nth(0, Ci)),
                                (Ed bor al_nth(1, Ci)),
                                case (Et =:= nil orelse Et =:= []) of
                                    true -> Ex;
                                    false -> (Ex bor xa_be_a64_lh_live_at(Et, LblM, LinM))
                                end
                            )
                    end
            end
    end.

%% Verify every label in `llist` inside `[h..be]` receives jumps ONLY from `[h..be]` or valid pure cold diamonds.
xa_be_a64_lh_check_entries(V, Llist, N, H, Be, Jcnt, Jsrc, LblM, LinM, Eu, Ed, Ex) ->
    case (Llist =:= nil orelse Llist =:= []) of
        true -> [Eu, Ed, Ex];
        false ->
            L = al_car(Llist),
            Js = case maps:is_key(L, Jsrc) of
                true -> maps:get(L, Jsrc, nil);
                false -> nil
            end,
            R = xa_be_a64_cd_check_jumps(V, Js, N, H, Be, Be, Jcnt, Jsrc, LblM, LinM, Eu, Ed, Ex),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false ->
                    xa_be_a64_lh_check_entries(
                        V,
                        al_cdr(Llist),
                        N,
                        H,
                        Be,
                        Jcnt,
                        Jsrc,
                        LblM,
                        LinM,
                        al_nth(0, R),
                        al_nth(1, R),
                        al_nth(2, R)
                    )
            end
    end.

%% True when instruction `ins` terminates a call-free segment (allows `lbl` when verified as a cold diamond).
% local
xa_be_a64_sb_barrier_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= svc; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= brk; AlCase_1 =:= 'stp-pre'; AlCase_1 =:= 'ldp-post'; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add'; AlCase_1 =:= 'adr-ldr-x'; AlCase_1 =:= 'adr-str-x' -> true;
        _ -> nil
    end.

%% Compute OR of all `use|def` GPR masks and non-diamond conditional-branch target live-in masks across `v[i..end]`,
%% including cold-diamond `use|def|exit` masks for any verified cold-diamond `(lbl ...)` inside `[i..end]`.
% local
xa_be_a64_sb_busy(V, I, End, N, SegS, Jcnt, Jsrc, LblM, LinM, Mask) ->
    case (I > End) of
        true -> Mask;
        false ->
            Ins = al_at(V, I),
            case (al_car(Ins) =:= lbl) of
                true ->
                    L = al_car(al_cdr(Ins)),
                    Js = case maps:is_key(L, Jsrc) of
                        true -> maps:get(L, Jsrc, nil);
                        false -> nil
                    end,
                    Ci = xa_be_a64_cd_check_jumps(V, Js, N, SegS, End, al_wrap((I - 1)), Jcnt, Jsrc, LblM, LinM, 0, 0, 0),
                    case (Ci =:= nil orelse Ci =:= []) of
                        true -> 536870911;
                        false ->
                            xa_be_a64_sb_busy(
                                V,
                                al_wrap((I + 1)),
                                End,
                                N,
                                SegS,
                                Jcnt,
                                Jsrc,
                                LblM,
                                LinM,
                                (Mask bor (al_nth(0, Ci) bor (al_nth(1, Ci) bor al_nth(2, Ci))))
                            )
                    end;
                false ->
                    Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
                    case (Ud =:= 536870911) of
                        true -> 536870911;
                        false ->
                            U = (Ud band 536870911),
                            D0 = (Ud bsr 29),
                            D = case ((al_car(Ins) =:= movk) andalso (al_nth(1, Ins) < 29)) of
                                true -> (D0 bor al_wrap((1 bsl (al_nth(1, Ins) band 63))));
                                false -> D0
                            end,
                            Tgt = xa_be_a64_lh_jmp_tgt(Ins),
                            Tm = case (Tgt =:= nil orelse Tgt =:= []) of
                                true -> 0;
                                false -> xa_be_a64_lh_live_at(Tgt, LblM, LinM)
                            end,
                            xa_be_a64_sb_busy(
                                V,
                                al_wrap((I + 1)),
                                End,
                                N,
                                SegS,
                                Jcnt,
                                Jsrc,
                                LblM,
                                LinM,
                                (Mask bor (U bor (D bor Tm)))
                            )
                    end
            end
    end.

%% True when `base` is never written anywhere in `v[i..end]` or in any cold diamond re-entering `v[i..end]`.
% local
xa_be_a64_sb_base_inv_p(V, I, End, N, SegS, Jcnt, Jsrc, LblM, LinM, Base) ->
    case (I > End) of
        true -> true;
        false ->
            Ins = al_at(V, I),
            case (al_car(Ins) =:= lbl) of
                true ->
                    L = al_car(al_cdr(Ins)),
                    Js = case maps:is_key(L, Jsrc) of
                        true -> maps:get(L, Jsrc, nil);
                        false -> nil
                    end,
                    Ci = xa_be_a64_cd_check_jumps(V, Js, N, SegS, End, al_wrap((I - 1)), Jcnt, Jsrc, LblM, LinM, 0, 0, 0),
                    case ((Ci =:= nil orelse Ci =:= []) orelse
                        (not ((al_nth(1, Ci) band al_wrap((1 bsl (Base band 63)))) =:= 0))) of
                        true -> nil;
                        false -> xa_be_a64_sb_base_inv_p(V, al_wrap((I + 1)), End, N, SegS, Jcnt, Jsrc, LblM, LinM, Base)
                    end;
                false ->
                    Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
                    case (Ud =:= 536870911) of
                        true -> nil;
                        false ->
                            D0 = (Ud bsr 29),
                            D = case ((al_car(Ins) =:= movk) andalso (al_nth(1, Ins) < 29)) of
                                true -> (D0 bor al_wrap((1 bsl (al_nth(1, Ins) band 63))));
                                false -> D0
                            end,
                            case (not ((D band al_wrap((1 bsl (Base band 63)))) =:= 0)) of
                                true -> nil;
                                false -> xa_be_a64_sb_base_inv_p(V, al_wrap((I + 1)), End, N, SegS, Jcnt, Jsrc, LblM, LinM, Base)
                            end
                    end
            end
    end.

%% Flush active runs matching `def-m` (`def-m < 0` flushes all) into `done` when they have `>= 2` positions.
% local
xa_be_a64_sb_flush(Ks, DefM, Active, Done) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(Active, Done);
        false ->
            K = al_car(Ks),
            Ent = maps:get(K, Active, nil),
            Base = al_car(Ent),
            Ps = al_cdr(Ent),
            Hit = ((DefM < 0) orelse (not ((DefM band al_wrap((1 bsl (Base band 63)))) =:= 0))),
            case (not al_truthy(Hit)) of
                true -> xa_be_a64_sb_flush(al_cdr(Ks), DefM, Active, Done);
                false ->
                    Done1 = case ((is_list(Ps) andalso Ps =/= []) andalso al_pairp(al_cdr(Ps))) of
                        true -> al_cons(al_cons(Base, lists:reverse(Ps)), Done);
                        false -> Done
                    end,
                    xa_be_a64_sb_flush(al_cdr(Ks), DefM, maps:remove(K, Active), Done1)
            end
    end.

%% Scan segment `v[i..end]` collecting candidate `(op base disp)` runs `(base . asc-pos-list)`, breaking on base writes.
% local
xa_be_a64_sb_collect(V, I, End, N, LblM, LinM, CallUseM, SingleRetP, RawMvP, Active, Done) ->
    case (I > End) of
        true -> al_cdr(xa_be_a64_sb_flush(maps:keys(Active), -1, Active, Done));
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
            D0 = case (Ud =:= 536870911) of
                true -> 536870911;
                false -> (Ud bsr 29)
            end,
            D = case ((not (Ud =:= 536870911)) andalso (Op =:= movk) andalso (al_nth(1, Ins) < 29)) of
                true -> (D0 bor al_wrap((1 bsl (al_nth(1, Ins) band 63))));
                false -> D0
            end,
            Hit = case ((Op =:= 'add-i') orelse (Op =:= 'sub-i')) of
                true ->
                    case (al_nth(1, Ins) =:= 16) of
                        true ->
                            case (al_nth(2, Ins) < 29) of
                                true ->
                                    case (not (al_nth(2, Ins) =:= 16)) of
                                        true ->
                                            case (not (al_nth(2, Ins) =:= 17)) of
                                                true ->
                                                    case (I < End) of
                                                        true ->
                                                            begin
                                                                Nx = al_at(V, al_wrap((I + 1))),
                                                                case al_truthy(xa_be_a64_lh_regoff_op_p(al_car(Nx))) of
                                                                    true ->
                                                                        case (al_nth(2, Nx) =:= 16) of
                                                                            true ->
                                                                                case (not (al_nth(3, Nx) =:= 16)) of
                                                                                    true ->
                                                                                        case ((not al_truthy(xa_be_a64_lh_regoff_st_p(al_car(Nx)))) orelse (not (al_nth(1, Nx) =:= 16))) of
                                                                                            true ->
                                                                                                case case al_truthy(case al_car(Nx) of
                                                                                                    AlCase_1 when AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'ldr-rw'; AlCase_1 =:= 'ldrsw-rx'; AlCase_1 =:= 'ldr-rh'; AlCase_1 =:= 'ldrsh-rx'; AlCase_1 =:= 'ldr-rb'; AlCase_1 =:= 'ldrsb-rx' -> true;
                                                                                                    _ -> nil
                                                                                                end) of
                                                                                                    true ->
                                                                                                        (al_nth(1, Nx) =:= 16);
                                                                                                    false -> nil
                                                                                                end of
                                                                                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                                    _ ->
                                                                                                        begin
                                                                                                            P2 = al_wrap((I + 2)),
                                                                                                            E2 = case (al_wrap((P2 + 130)) < N) of
                                                                                                                true -> al_wrap((P2 + 130));
                                                                                                                false -> N
                                                                                                            end,
                                                                                                            xa_be_a64_pp_dead_after_p(
                                                                                                                16,
                                                                                                                xa_air_opt_lv_vec_to_list(V, P2, E2, nil),
                                                                                                                LblM,
                                                                                                                LinM,
                                                                                                                CallUseM,
                                                                                                                SingleRetP,
                                                                                                                SingleRetP,
                                                                                                                RawMvP,
                                                                                                                128
                                                                                                            )
                                                                                                        end
                                                                                                end;
                                                                                            false -> nil
                                                                                        end;
                                                                                    false -> nil
                                                                                end;
                                                                            false -> nil
                                                                        end;
                                                                    false -> nil
                                                                end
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
            case al_truthy(Hit) of
                true ->
                    Base = al_nth(2, Ins),
                    Disp = al_nth(3, Ins),
                    K = (case (Op =:= 'add-i') of
    true -> "+";
    false -> "-"
end ++ (al_str(Base) ++ (":" ++ al_str(Disp)))),
                    Prev = maps:get(K, Active, nil),
                    Ps1 = al_cons(I, case (Prev =:= nil orelse Prev =:= []) of
    true -> nil;
    false -> al_cdr(Prev)
end),
                    Nx_1 = al_at(V, al_wrap((I + 1))),
                    NxUd = xa_be_a64_peep_live_ud(Nx_1, 0, 0, nil),
                    NxD = case (NxUd =:= 536870911) of
                        true -> 536870911;
                        false -> (NxUd bsr 29)
                    end,
                    A1 = al_put(Active, K, al_cons(Base, Ps1)),
                    Fl = xa_be_a64_sb_flush(maps:keys(A1), NxD, A1, Done),
                    xa_be_a64_sb_collect(
                        V,
                        al_wrap((I + 2)),
                        End,
                        N,
                        LblM,
                        LinM,
                        CallUseM,
                        SingleRetP,
                        RawMvP,
                        al_car(Fl),
                        al_cdr(Fl)
                    );
                false ->
                    Fl_1 = case (D =:= 0) of
                        true -> al_cons(Active, Done);
                        false -> xa_be_a64_sb_flush(maps:keys(Active), D, Active, Done)
                    end,
                    xa_be_a64_sb_collect(
                        V,
                        al_wrap((I + 1)),
                        End,
                        N,
                        LblM,
                        LinM,
                        CallUseM,
                        SingleRetP,
                        RawMvP,
                        al_car(Fl_1),
                        al_cdr(Fl_1)
                    )
            end
    end.

%% Find first caller-saved GPR `r in [0..15]` not in `busy-m` and proven dead after non-empty `tail`.
% local
xa_be_a64_sb_find_free(R, BusyM, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    case ((R >= 16) orelse (Tail =:= nil orelse Tail =:= [])) of
        true -> -1;
        false -> case (((BusyM band al_wrap((1 bsl (R band 63)))) =:= 0) andalso
            al_truthy(xa_be_a64_pp_dead_after_p(R, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32))) of
            true -> R;
            false -> xa_be_a64_sb_find_free(al_wrap((R + 1)), BusyM, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP)
        end
    end.

%% Assign free caller-saved GPRs `x0..x15` to collected segment runs, returning `(list first-m drop-m seg-used)`.
% local
xa_be_a64_sb_assign(Runs, V, N, SegS, Jcnt, Jsrc, LblM, LinM, CallUseM, SingleRetP, RawMvP, SegUsed, FirstM, DropM) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> [FirstM, DropM, SegUsed];
        false ->
            Run = al_car(Runs),
            Base = al_car(Run),
            Ps = al_cdr(Run),
            P0 = al_car(Ps),
            Pl = xa_word_ziv_last(Ps),
            case (not al_truthy(xa_be_a64_sb_base_inv_p(V, P0, Pl, N, P0, Jcnt, Jsrc, LblM, LinM, Base))) of
                true ->
                    xa_be_a64_sb_assign(
                        al_cdr(Runs),
                        V,
                        N,
                        SegS,
                        Jcnt,
                        Jsrc,
                        LblM,
                        LinM,
                        CallUseM,
                        SingleRetP,
                        RawMvP,
                        SegUsed,
                        FirstM,
                        DropM
                    );
                false ->
                    Busy = (SegUsed bor xa_be_a64_sb_busy(V, P0, al_wrap((Pl + 1)), N, P0, Jcnt, Jsrc, LblM, LinM, 0)),
                    P2 = al_wrap((Pl + 2)),
                    E2 = case (al_wrap((P2 + 36)) < N) of
                        true -> al_wrap((P2 + 36));
                        false -> N
                    end,
                    Tail = case (P2 < N) of
                        true -> xa_air_opt_lv_vec_to_list(V, P2, E2, nil);
                        false -> nil
                    end,
                    Xt = xa_be_a64_sb_find_free(0, Busy, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP),
                    case (Xt < 0) of
                        true ->
                            xa_be_a64_sb_assign(
                                al_cdr(Runs),
                                V,
                                N,
                                SegS,
                                Jcnt,
                                Jsrc,
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                RawMvP,
                                SegUsed,
                                FirstM,
                                DropM
                            );
                        false ->
                            xa_be_a64_sb_assign(
                                al_cdr(Runs),
                                V,
                                N,
                                SegS,
                                Jcnt,
                                Jsrc,
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                RawMvP,
                                (SegUsed bor al_wrap((1 bsl (Xt band 63)))),
                                al_put(FirstM, P0, Xt),
                                xa_air_sroa_clo_alias_ps(al_cdr(Ps), Xt, DropM)
                            )
                    end
            end
    end.

%% Find end index of the maximal barrier-free segment starting at `seg-s`, crossing only unreferenced or cold-diamond labels.
% local
xa_be_a64_sb_seg_end(V, I, SegS, N, Jcnt, Jsrc, LblM, LinM) ->
    case (I >= N) of
        true -> al_wrap((I - 1));
        false -> case al_truthy(xa_be_a64_sb_barrier_p(al_at(V, I))) of
            true -> al_wrap((I - 1));
            false -> case ((I > SegS) andalso (al_car(al_at(V, I)) =:= lbl)) of
                true -> L = al_car(al_cdr(al_at(V, I))),
                Js = case maps:is_key(L, Jsrc) of
                    true -> maps:get(L, Jsrc, nil);
                    false -> nil
                end,
                case ((Js =:= nil orelse Js =:= []) orelse
                    (not al_null(xa_be_a64_cd_check_jumps(
                        V,
                        Js,
                        N,
                        SegS,
                        al_wrap((I - 1)),
                        al_wrap((I - 1)),
                        Jcnt,
                        Jsrc,
                        LblM,
                        LinM,
                        0,
                        0,
                        0
                    )))) of
                    true -> xa_be_a64_sb_seg_end(V, al_wrap((I + 1)), SegS, N, Jcnt, Jsrc, LblM, LinM);
                    false -> al_wrap((I - 1))
                end;
                false -> xa_be_a64_sb_seg_end(V, al_wrap((I + 1)), SegS, N, Jcnt, Jsrc, LblM, LinM)
            end
        end
    end.

%% Walk all call-free segments of `v[0..n)` (crossing verified cold negative-index diamonds) collecting `(first-m . drop-m)`.
% local
xa_be_a64_sb_walk(V, I, N, Jcnt, Jsrc, LblM, LinM, CallUseM, SingleRetP, RawMvP, FirstM, DropM) ->
    case (I >= N) of
        true -> al_cons(FirstM, DropM);
        false -> case al_truthy(xa_be_a64_sb_barrier_p(al_at(V, I))) of
            true -> xa_be_a64_sb_walk(
                V,
                al_wrap((I + 1)),
                N,
                Jcnt,
                Jsrc,
                LblM,
                LinM,
                CallUseM,
                SingleRetP,
                RawMvP,
                FirstM,
                DropM
            );
            false -> E = xa_be_a64_sb_seg_end(V, I, I, N, Jcnt, Jsrc, LblM, LinM),
            case (al_wrap((E - I)) < 3) of
                true ->
                    xa_be_a64_sb_walk(
                        V,
                        al_wrap((E + 1)),
                        N,
                        Jcnt,
                        Jsrc,
                        LblM,
                        LinM,
                        CallUseM,
                        SingleRetP,
                        RawMvP,
                        FirstM,
                        DropM
                    );
                false ->
                    Runs = xa_be_a64_sb_collect(V, I, E, N, LblM, LinM, CallUseM, SingleRetP, RawMvP, #{}, nil),
                    case (Runs =:= nil orelse Runs =:= []) of
                        true ->
                            xa_be_a64_sb_walk(
                                V,
                                al_wrap((E + 1)),
                                N,
                                Jcnt,
                                Jsrc,
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                RawMvP,
                                FirstM,
                                DropM
                            );
                        false ->
                            As = xa_be_a64_sb_assign(
                                Runs,
                                V,
                                N,
                                I,
                                Jcnt,
                                Jsrc,
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                RawMvP,
                                0,
                                FirstM,
                                DropM
                            ),
                            xa_be_a64_sb_walk(
                                V,
                                al_wrap((E + 1)),
                                N,
                                Jcnt,
                                Jsrc,
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                RawMvP,
                                al_nth(0, As),
                                al_nth(1, As)
                            )
                    end
            end
        end
    end.

%% Emit rewritten IR from `v[0..n)` using `(first-m, drop-m)`.
% local
xa_be_a64_sb_emit(V, I, N, FirstM, DropM, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_at(V, I),
            case (maps:is_key(I, FirstM) andalso (al_wrap((I + 1)) < N)) of
                true -> Xt = maps:get(I, FirstM, nil),
                Nx = al_at(V, al_wrap((I + 1))),
                xa_be_a64_sb_emit(
                    V,
                    al_wrap((I + 2)),
                    N,
                    FirstM,
                    DropM,
                    [[al_car(Nx), al_nth(1, Nx), Xt, al_nth(3, Nx), al_nth(4, Nx)] | al_cons([al_car(Ins), Xt, al_nth(2, Ins), al_nth(3, Ins)], Acc)]
                );
                false -> case (maps:is_key(I, DropM) andalso (al_wrap((I + 1)) < N)) of
                    true -> Xt_1 = maps:get(I, DropM, nil),
                    Nx_1 = al_at(V, al_wrap((I + 1))),
                    xa_be_a64_sb_emit(
                        V,
                        al_wrap((I + 2)),
                        N,
                        FirstM,
                        DropM,
                        al_cons([al_car(Nx_1), al_nth(1, Nx_1), Xt_1, al_nth(3, Nx_1), al_nth(4, Nx_1)], Acc)
                    );
                    false -> xa_be_a64_sb_emit(V, al_wrap((I + 1)), N, FirstM, DropM, al_cons(Ins, Acc))
                end
            end
    end.

%% Intra-segment call-free base-offset hoisting across verified cold negative-index diamonds (100% veneer-safe & GC-safe).
xa_be_a64_pp_hoist_seg_base(Ir, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    V = xa_air_list_to_vec(Ir),
    N = al_len(V),
    case (N < 6) of
        true -> Ir;
        false ->
            Ix = xa_be_a64_lh_index_pub(V, 0, N, #{}, #{}),
            Jsrc = xa_be_a64_cd_jsrc(V, 0, N, #{}),
            Rw = xa_be_a64_sb_walk(V, 0, N, al_cdr(Ix), Jsrc, LblM, LinM, CallUseM, SingleRetP, RawMvP, #{}, #{}),
            case (al_len(al_car(Rw)) =:= 0) of
                true -> Ir;
                false -> xa_be_a64_sb_emit(V, 0, N, al_car(Rw), al_cdr(Rw), nil)
            end
    end.

%% Emit AArch64 VP8 32-bit big-endian bool refill (`rev w0, w0`) into MSB-aligned (x24=val, x26=bits, x23=src_p, x22=s_lim).
% local
xa_r5a_vp8_refill(Minb, Leof, Lbl, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(['cmp-i', 26, Minb], _Th1),
    _Th3 = al_cons([bcond, "ge", Lbl], _Th2),
    _Th4 = al_cons(['cmp-r', 23, 22], _Th3),
    _Th5 = al_cons([bcond, "hi", Leof], _Th4),
    _Th6 = al_cons(['ldr-w', 0, 23, 0], _Th5),
    _Th7 = al_cons(['raw-u32', 1522534400], _Th6),
    _Th8 = al_cons([movz, 1, 24, 0], _Th7),
    _Th9 = al_cons(['sub-r', 1, 1, 26], _Th8),
    _Th10 = al_cons([lslv, 0, 0, 1], _Th9),
    _Th11 = al_cons(['orr-r', 24, 24, 0], _Th10),
    _Th12 = al_cons(['add-i', 26, 26, 32], _Th11),
    _Th13 = al_cons(['add-i', 23, 23, 4], _Th12),
    al_cons([lbl, Lbl], _Th13).

%% Emit cold 2-insn refill check calling shared `.Lr5a_vd_rf32` stub (saves 40B/site on rare >1/CAT/sign paths).
% local
xa_r5a_vp8_refill_c(Minb, Lbl, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(['cmp-i', 26, Minb], _Th1),
    _Th3 = al_cons([bcond, "ge", Lbl], _Th2),
    _Th4 = al_cons([bl, ".Lr5a_vd_rf32"], _Th3),
    al_cons([lbl, Lbl], _Th4).

%% Emit single-branch ARMv8 VP8 bool bit decode using fused `subs x2, x24, x1, lsl #56` + 1-cycle `clz`.
%% Input: x0=prob (0..255); jumps to lzero on bit=0, falls through on bit=1. Clobbers x0, x1, x2.
% local
xa_r5a_vp8_bit_j0(Lzero, Lone, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([mul, 0, 0, 25], _Th1),
    _Th3 = al_cons([ubfm, 0, 0, 8, 63], _Th2),
    _Th4 = al_cons(['add-i', 1, 0, 1], _Th3),
    _Th5 = al_cons(['raw-u32', 3942769410], _Th4),
    _Th6 = al_cons([bcond, "hs", Lone], _Th5),
    _Th7 = al_cons(['raw-u32', 1522536482], _Th6),
    _Th8 = al_cons(['sub-i', 2, 2, 24], _Th7),
    _Th9 = al_cons([lslv, 25, 1, 2], _Th8),
    _Th10 = al_cons(['sub-i', 25, 25, 1], _Th9),
    _Th11 = al_cons([lslv, 24, 24, 2], _Th10),
    _Th12 = al_cons(['sub-r', 26, 26, 2], _Th11),
    _Th13 = al_cons([b, Lzero], _Th12),
    _Th14 = al_cons([lbl, Lone], _Th13),
    _Th15 = al_cons(['mov-rr', 24, 2], _Th14),
    _Th16 = al_cons(['sub-r', 25, 25, 0], _Th15),
    _Th17 = al_cons(['raw-u32', 1522537249], _Th16),
    _Th18 = al_cons(['sub-i', 1, 1, 24], _Th17),
    _Th19 = al_cons([lslv, 25, 25, 1], _Th18),
    _Th20 = al_cons(['sub-i', 25, 25, 1], _Th19),
    _Th21 = al_cons([lslv, 24, 24, 1], _Th20),
    al_cons(['sub-r', 26, 26, 1], _Th21).

%% Emit mirror single-branch ARMv8 VP8 bool bit decode: jumps to lone on bit=1, falls through on bit=0. Clobbers x0, x1, x2.
% local
xa_r5a_vp8_bit_j1(Lone, Lzero, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([mul, 0, 0, 25], _Th1),
    _Th3 = al_cons([ubfm, 0, 0, 8, 63], _Th2),
    _Th4 = al_cons(['add-i', 1, 0, 1], _Th3),
    _Th5 = al_cons(['raw-u32', 3942769410], _Th4),
    _Th6 = al_cons([bcond, "lo", Lzero], _Th5),
    _Th7 = al_cons(['mov-rr', 24, 2], _Th6),
    _Th8 = al_cons(['sub-r', 25, 25, 0], _Th7),
    _Th9 = al_cons(['raw-u32', 1522537249], _Th8),
    _Th10 = al_cons(['sub-i', 1, 1, 24], _Th9),
    _Th11 = al_cons([lslv, 25, 25, 1], _Th10),
    _Th12 = al_cons(['sub-i', 25, 25, 1], _Th11),
    _Th13 = al_cons([lslv, 24, 24, 1], _Th12),
    _Th14 = al_cons(['sub-r', 26, 26, 1], _Th13),
    _Th15 = al_cons([b, Lone], _Th14),
    _Th16 = al_cons([lbl, Lzero], _Th15),
    _Th17 = al_cons(['raw-u32', 1522536482], _Th16),
    _Th18 = al_cons(['sub-i', 2, 2, 24], _Th17),
    _Th19 = al_cons([lslv, 25, 1, 2], _Th18),
    _Th20 = al_cons(['sub-i', 25, 25, 1], _Th19),
    _Th21 = al_cons([lslv, 24, 24, 2], _Th20),
    al_cons(['sub-r', 26, 26, 2], _Th21).

%% Helper: save or restore consecutive GP registers r0..r1 at [sp + off] (+8 each).
% local
xa_r5a_lpf16_sp_regs(Op, R0, R1, Off, Acc) ->
    case (R0 > R1) of
        true -> Acc;
        false -> xa_r5a_lpf16_sp_regs(Op, (R0 + 1), R1, (Off + 8), al_cons([Op, R0, 31, Off], Acc))
    end.

%% Emit AArch64 whole-row VP8 Partition 0 intra-mode bool decoder `.Lr5a_vp8_p0` (`rt_r5_vp8_lpf_hw` bits16..19 == 9).
%% Entry: x0=0x90000|(send<<20), x1=v8tab, x2=s_base, x3=p0_off. Writes meta[mb_w*20] into v8tab[1456..], atomic top commit!
xa_r5a_vp8_p0_row_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_vp8_p0"], _Th1),
    _Th3 = al_cons(['sub-i', 31, 31, 144], _Th2),
    _Th4 = xa_r5a_lpf16_sp_regs('str-x', 19, 27, 64, _Th3),
    _Th5 = al_cons(['mov-rr', 19, 1], _Th4),
    _Th6 = al_cons(['add-r', 20, 1, 3], _Th5),
    _Th7 = al_cons(['str-x', 2, 31, 0], _Th6),
    _Th8 = al_cons([ubfm, 0, 0, 20, 63], _Th7),
    _Th9 = al_cons(['add-r', 22, 2, 0], _Th8),
    _Th10 = al_cons(['sub-i', 22, 22, 4], _Th9),
    _Th11 = al_cons(['ldr-x', 23, 20, 0], _Th10),
    _Th12 = al_cons(['add-r', 23, 23, 2], _Th11),
    _Th13 = al_cons(['ldr-x', 24, 20, 8], _Th12),
    _Th14 = al_cons(['ldr-x', 25, 20, 16], _Th13),
    _Th15 = al_cons(['sub-i', 25, 25, 1], _Th14),
    _Th16 = al_cons(['ldr-x', 26, 20, 24], _Th15),
    _Th17 = al_cons([movn, 1, 6, 0], _Th16),
    _Th18 = al_cons(['cmp-r', 26, 1], _Th17),
    _Th19 = al_cons([bcond, "ge", ".Lr5ap_shi"], _Th18),
    _Th20 = al_cons([movz, 24, 0, 0], _Th19),
    _Th21 = al_cons([b, ".Lr5ap_shd"], _Th20),
    _Th22 = al_cons([lbl, ".Lr5ap_shi"], _Th21),
    _Th23 = al_cons([movz, 1, 56, 0], _Th22),
    _Th24 = al_cons(['sub-r', 1, 1, 26], _Th23),
    _Th25 = al_cons([lslv, 24, 24, 1], _Th24),
    _Th26 = al_cons([lbl, ".Lr5ap_shd"], _Th25),
    _Th27 = al_cons(['str-x', 23, 31, 24], _Th26),
    _Th28 = al_cons(['str-x', 24, 31, 32], _Th27),
    _Th29 = al_cons(['str-x', 25, 31, 40], _Th28),
    _Th30 = al_cons(['str-x', 26, 31, 48], _Th29),
    _Th31 = al_cons(['ldr-x', 27, 20, 32], _Th30),
    _Th32 = al_cons(['ldr-x', 0, 20, 40], _Th31),
    _Th33 = al_cons(['str-x', 0, 31, 8], _Th32),
    _Th34 = al_cons(['str-w', 31, 31, 60], _Th33),
    _Th35 = al_cons(['str-x', 31, 31, 16], _Th34),
    _Th36 = al_cons(['add-i', 21, 19, 1456], _Th35),
    _Th37 = al_cons([lbl, ".Lr5ap_mlp"], _Th36),
    _Th38 = al_cons(['ldr-x', 0, 31, 16], _Th37),
    _Th39 = al_cons(['ldr-x', 1, 31, 8], _Th38),
    _Th40 = al_cons(['cmp-r', 0, 1], _Th39),
    _Th41 = al_cons([bcond, "hs", ".Lr5ap_ok"], _Th40),
    _Th42 = al_cons(['add-i', 6, 20, 984], _Th41),
    _Th43 = al_cons(['ldr-rw', 7, 6, 0, 1], _Th42),
    _Th44 = al_cons(['str-w', 7, 31, 56], _Th43),
    _Th45 = xa_r5a_vp8_refill(21, ".Lr5ap_eof", ".Lr5ap_rfa", _Th44),
    _Th46 = al_cons([movz, 2, 0, 0], _Th45),
    _Th47 = al_cons([ubfm, 0, 27, 0, 0], _Th46),
    _Th48 = al_cons([cbz, 0, ".Lr5ap_segd"], _Th47),
    _Th49 = al_cons([ubfm, 0, 27, 16, 23], _Th48),
    _Th50 = xa_r5a_vp8_bool_val(".Lr5ap_psg", _Th49),
    _Th51 = al_cons([ubfm, 0, 27, 24, 31], _Th50),
    _Th52 = al_cons([ubfm, 1, 27, 32, 39], _Th51),
    _Th53 = al_cons(['cmp-i', 2, 0], _Th52),
    _Th54 = al_cons([csel, 0, 1, 0, "ne"], _Th53),
    _Th55 = al_cons(['mov-rr', 8, 2], _Th54),
    _Th56 = xa_r5a_vp8_bool_val(".Lr5ap_psa", _Th55),
    _Th57 = al_cons(['add-r-lsl', 2, 2, 8, 1], _Th56),
    _Th58 = al_cons([lbl, ".Lr5ap_segd"], _Th57),
    _Th59 = al_cons(['str-b', 2, 21, 0], _Th58),
    _Th60 = al_cons([movz, 2, 0, 0], _Th59),
    _Th61 = al_cons([ubfm, 0, 27, 1, 1], _Th60),
    _Th62 = al_cons([cbz, 0, ".Lr5ap_skd"], _Th61),
    _Th63 = al_cons([ubfm, 0, 27, 8, 15], _Th62),
    _Th64 = xa_r5a_vp8_bool_val(".Lr5ap_psk", _Th63),
    _Th65 = al_cons([lbl, ".Lr5ap_skd"], _Th64),
    _Th66 = al_cons(['str-b', 2, 21, 1], _Th65),
    _Th67 = xa_r5a_vp8_refill(21, ".Lr5ap_eof", ".Lr5ap_rfy", _Th66),
    _Th68 = al_cons([movz, 0, 145, 0], _Th67),
    _Th69 = xa_r5a_vp8_bit_j0(".Lr5ap_i4", ".Lr5ap_pym", _Th68),
    _Th70 = al_cons(['str-b', 31, 21, 2], _Th69),
    _Th71 = al_cons([movz, 0, 156, 0], _Th70),
    _Th72 = xa_r5a_vp8_bool_val(".Lr5ap_pya", _Th71),
    _Th73 = al_cons([movz, 0, 163, 0], _Th72),
    _Th74 = al_cons([movz, 1, 128, 0], _Th73),
    _Th75 = al_cons(['cmp-i', 2, 0], _Th74),
    _Th76 = al_cons([csel, 0, 1, 0, "ne"], _Th75),
    _Th77 = al_cons(['mov-rr', 8, 2], _Th76),
    _Th78 = xa_r5a_vp8_bool_val(".Lr5ap_pyb", _Th77),
    _Th79 = al_cons([cbnz, 8, ".Lr5ap_ymb"], _Th78),
    _Th80 = al_cons(['add-r', 2, 2, 2], _Th79),
    _Th81 = al_cons([b, ".Lr5ap_ymst"], _Th80),
    _Th82 = al_cons([lbl, ".Lr5ap_ymb"], _Th81),
    _Th83 = al_cons([movz, 0, 3, 0], _Th82),
    _Th84 = al_cons(['sub-r-lsl', 2, 0, 2, 1], _Th83),
    _Th85 = al_cons([lbl, ".Lr5ap_ymst"], _Th84),
    _Th86 = al_cons(['str-b', 2, 21, 4], _Th85),
    _Th87 = al_cons(['orr-r-lsl', 2, 2, 2, 8], _Th86),
    _Th88 = al_cons(['orr-r-lsl', 2, 2, 2, 16], _Th87),
    _Th89 = al_cons(['str-w', 2, 31, 60], _Th88),
    _Th90 = al_cons([b, ".Lr5ap_uv"], _Th89),
    _Th91 = al_cons([lbl, ".Lr5ap_i4"], _Th90),
    _Th92 = al_cons([movz, 0, 1, 0], _Th91),
    _Th93 = al_cons(['str-b', 0, 21, 2], _Th92),
    _Th94 = al_cons([movz, 8, 0, 0], _Th93),
    _Th95 = al_cons([lbl, ".Lr5ap_blp"], _Th94),
    _Th96 = al_cons(['cmp-i', 8, 16], _Th95),
    _Th97 = al_cons([bcond, "hs", ".Lr5ap_uv"], _Th96),
    _Th98 = al_cons([ubfm, 0, 8, 0, 1], _Th97),
    _Th99 = al_cons(['add-i', 6, 31, 56], _Th98),
    _Th100 = al_cons(['ldr-rb', 7, 6, 0, 0], _Th99),
    _Th101 = al_cons([cbnz, 0, ".Lr5ap_lmok"], _Th100),
    _Th102 = al_cons([ubfm, 1, 8, 2, 3], _Th101),
    _Th103 = al_cons(['add-i', 6, 31, 60], _Th102),
    _Th104 = al_cons(['ldr-rb', 9, 6, 1, 0], _Th103),
    _Th105 = al_cons([lbl, ".Lr5ap_lmok"], _Th104),
    _Th106 = al_cons(['add-r-lsl', 0, 7, 7, 2], _Th105),
    _Th107 = al_cons(['add-r', 0, 0, 0], _Th106),
    _Th108 = al_cons(['add-r', 0, 0, 9], _Th107),
    _Th109 = al_cons(['add-r-lsl', 7, 0, 0, 3], _Th108),
    _Th110 = al_cons(['add-r', 7, 7, 20], _Th109),
    _Th111 = al_cons(['add-i', 7, 7, 64], _Th110),
    _Th112 = xa_r5a_vp8_refill(8, ".Lr5ap_eof", ".Lr5ap_rf0", _Th111),
    _Th113 = al_cons(['ldr-b', 0, 7, 0], _Th112),
    _Th114 = xa_r5a_vp8_bit_j0(".Lr5ap_bmdc", ".Lr5ap_pb0", _Th113),
    _Th115 = al_cons([movz, 10, 1, 0], _Th114),
    _Th116 = al_cons([lbl, ".Lr5ap_tlp"], _Th115),
    _Th117 = xa_r5a_vp8_refill(8, ".Lr5ap_eof", ".Lr5ap_rfb", _Th116),
    _Th118 = al_cons(['ldr-rb', 0, 7, 10, 0], _Th117),
    _Th119 = xa_r5a_vp8_bit_j0(".Lr5ap_bmz", ".Lr5ap_bmo", _Th118),
    _Th120 = al_cons(['add-i', 6, 20, 965], _Th119),
    _Th121 = al_cons(['add-r-lsl', 6, 6, 10, 1], _Th120),
    _Th122 = al_cons(['ldr-b', 10, 6, 0], _Th121),
    _Th123 = al_cons([b, ".Lr5ap_bmg"], _Th122),
    _Th124 = al_cons([lbl, ".Lr5ap_bmz"], _Th123),
    _Th125 = al_cons(['add-i', 6, 20, 964], _Th124),
    _Th126 = al_cons(['add-r-lsl', 6, 6, 10, 1], _Th125),
    _Th127 = al_cons(['ldr-b', 10, 6, 0], _Th126),
    _Th128 = al_cons([lbl, ".Lr5ap_bmg"], _Th127),
    _Th129 = al_cons([sbfm, 10, 10, 0, 7], _Th128),
    _Th130 = al_cons(['cmp-i', 10, 0], _Th129),
    _Th131 = al_cons([bcond, "gt", ".Lr5ap_tlp"], _Th130),
    _Th132 = al_cons(['sub-r', 9, 31, 10], _Th131),
    _Th133 = al_cons([b, ".Lr5ap_bmst"], _Th132),
    _Th134 = al_cons([lbl, ".Lr5ap_bmdc"], _Th133),
    _Th135 = al_cons([movz, 9, 0, 0], _Th134),
    _Th136 = al_cons([lbl, ".Lr5ap_bmst"], _Th135),
    _Th137 = al_cons(['add-i', 6, 21, 4], _Th136),
    _Th138 = al_cons(['str-rb', 9, 6, 8, 0], _Th137),
    _Th139 = al_cons([ubfm, 0, 8, 0, 1], _Th138),
    _Th140 = al_cons(['add-i', 6, 31, 56], _Th139),
    _Th141 = al_cons(['str-rb', 9, 6, 0, 0], _Th140),
    _Th142 = al_cons(['cmp-i', 0, 3], _Th141),
    _Th143 = al_cons([bcond, "ne", ".Lr5ap_bnx"], _Th142),
    _Th144 = al_cons([ubfm, 1, 8, 2, 3], _Th143),
    _Th145 = al_cons(['add-i', 6, 31, 60], _Th144),
    _Th146 = al_cons(['str-rb', 9, 6, 1, 0], _Th145),
    _Th147 = al_cons([lbl, ".Lr5ap_bnx"], _Th146),
    _Th148 = al_cons(['add-i', 8, 8, 1], _Th147),
    _Th149 = al_cons([b, ".Lr5ap_blp"], _Th148),
    _Th150 = al_cons([lbl, ".Lr5ap_uv"], _Th149),
    _Th151 = xa_r5a_vp8_refill(21, ".Lr5ap_eof", ".Lr5ap_rfc", _Th150),
    _Th152 = al_cons([movz, 0, 142, 0], _Th151),
    _Th153 = xa_r5a_vp8_bool_val(".Lr5ap_pua", _Th152),
    _Th154 = al_cons([cbz, 2, ".Lr5ap_uvst"], _Th153),
    _Th155 = al_cons([movz, 0, 114, 0], _Th154),
    _Th156 = xa_r5a_vp8_bool_val(".Lr5ap_pub", _Th155),
    _Th157 = al_cons([cbnz, 2, ".Lr5ap_uvh"], _Th156),
    _Th158 = al_cons([movz, 2, 2, 0], _Th157),
    _Th159 = al_cons([b, ".Lr5ap_uvst"], _Th158),
    _Th160 = al_cons([lbl, ".Lr5ap_uvh"], _Th159),
    _Th161 = al_cons([movz, 0, 183, 0], _Th160),
    _Th162 = xa_r5a_vp8_bool_val(".Lr5ap_puc", _Th161),
    _Th163 = al_cons([movz, 0, 3, 0], _Th162),
    _Th164 = al_cons(['sub-r-lsl', 2, 0, 2, 1], _Th163),
    _Th165 = al_cons([lbl, ".Lr5ap_uvst"], _Th164),
    _Th166 = al_cons(['str-b', 2, 21, 3], _Th165),
    _Th167 = al_cons(['add-i', 21, 21, 20], _Th166),
    _Th168 = al_cons(['ldr-x', 0, 31, 16], _Th167),
    _Th169 = al_cons(['add-i', 0, 0, 1], _Th168),
    _Th170 = al_cons(['str-x', 0, 31, 16], _Th169),
    _Th171 = al_cons([b, ".Lr5ap_mlp"], _Th170),
    _Th172 = al_cons([lbl, ".Lr5ap_eof"], _Th171),
    _Th173 = al_cons(['ldr-x', 23, 31, 24], _Th172),
    _Th174 = al_cons(['ldr-x', 24, 31, 32], _Th173),
    _Th175 = al_cons(['ldr-x', 25, 31, 40], _Th174),
    _Th176 = al_cons(['ldr-x', 26, 31, 48], _Th175),
    _Th177 = al_cons([movz, 7, 2, 0], _Th176),
    _Th178 = al_cons([b, ".Lr5ap_fin"], _Th177),
    _Th179 = al_cons([lbl, ".Lr5ap_ok"], _Th178),
    _Th180 = al_cons([movz, 0, 0, 0], _Th179),
    _Th181 = al_cons(['ldr-x', 1, 31, 8], _Th180),
    _Th182 = al_cons(['add-i', 6, 19, 1456], _Th181),
    _Th183 = al_cons(['add-i', 8, 20, 984], _Th182),
    _Th184 = al_cons([lbl, ".Lr5ap_cmtlp"], _Th183),
    _Th185 = al_cons(['cmp-r', 0, 1], _Th184),
    _Th186 = al_cons([bcond, "hs", ".Lr5ap_cmtdn"], _Th185),
    _Th187 = al_cons(['ldr-b', 2, 6, 2], _Th186),
    _Th188 = al_cons([cbnz, 2, ".Lr5ap_cmti"], _Th187),
    _Th189 = al_cons(['ldr-b', 2, 6, 4], _Th188),
    _Th190 = al_cons(['orr-r-lsl', 2, 2, 2, 8], _Th189),
    _Th191 = al_cons(['orr-r-lsl', 2, 2, 2, 16], _Th190),
    _Th192 = al_cons([b, ".Lr5ap_cmtst"], _Th191),
    _Th193 = al_cons([lbl, ".Lr5ap_cmti"], _Th192),
    _Th194 = al_cons(['ldr-w', 2, 6, 16], _Th193),
    _Th195 = al_cons([lbl, ".Lr5ap_cmtst"], _Th194),
    _Th196 = al_cons(['str-w', 2, 8, 0], _Th195),
    _Th197 = al_cons(['add-i', 6, 6, 20], _Th196),
    _Th198 = al_cons(['add-i', 8, 8, 4], _Th197),
    _Th199 = al_cons(['add-i', 0, 0, 1], _Th198),
    _Th200 = al_cons([b, ".Lr5ap_cmtlp"], _Th199),
    _Th201 = al_cons([lbl, ".Lr5ap_cmtdn"], _Th200),
    _Th202 = al_cons([movz, 7, 1, 0], _Th201),
    _Th203 = al_cons([lbl, ".Lr5ap_fin"], _Th202),
    _Th204 = al_cons([movn, 1, 6, 0], _Th203),
    _Th205 = al_cons(['cmp-r', 26, 1], _Th204),
    _Th206 = al_cons([bcond, "ge", ".Lr5ap_sho"], _Th205),
    _Th207 = al_cons([movz, 24, 0, 0], _Th206),
    _Th208 = al_cons([b, ".Lr5ap_shod"], _Th207),
    _Th209 = al_cons([lbl, ".Lr5ap_sho"], _Th208),
    _Th210 = al_cons([movz, 1, 56, 0], _Th209),
    _Th211 = al_cons(['sub-r', 1, 1, 26], _Th210),
    _Th212 = al_cons([lsrv, 24, 24, 1], _Th211),
    _Th213 = al_cons([lbl, ".Lr5ap_shod"], _Th212),
    _Th214 = al_cons(['ldr-x', 2, 31, 0], _Th213),
    _Th215 = al_cons(['sub-r', 23, 23, 2], _Th214),
    _Th216 = al_cons(['add-i', 25, 25, 1], _Th215),
    _Th217 = al_cons(['str-x', 23, 20, 0], _Th216),
    _Th218 = al_cons(['str-x', 24, 20, 8], _Th217),
    _Th219 = al_cons(['str-x', 25, 20, 16], _Th218),
    _Th220 = al_cons(['str-x', 26, 20, 24], _Th219),
    _Th221 = al_cons(['str-x', 7, 20, 56], _Th220),
    _Th222 = xa_r5a_lpf16_sp_regs('ldr-x', 19, 27, 64, _Th221),
    _Th223 = al_cons(['add-i', 31, 31, 144], _Th222),
    _Th224 = al_cons([movz, 0, 1, 0], _Th223),
    al_cons([b, ".Lr5l_exit"], _Th224).

%% Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with hoisted v29): add when add-p, else sub.
% local
xa_r5a_lpf16_apply(R, D, AddP, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(['v-eor', b16, R, R, 29], _Th1),
    _Th3 = al_cons(xa_r4a_r3(
    case al_truthy(AddP) of
        true -> 1310723072;
        false -> 1310731264
    end,
    R,
    R,
    D
), _Th2),
    al_cons(['v-eor', b16, R, R, 29], _Th3).

%% Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)).
% local
xa_r5a_lpf16_mb_delta(Fac, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([movz, 14, Fac, 0], _Th1),
    _Th3 = al_cons(xa_r4a_r2(1308756992, 28, 14), _Th2),
    _Th4 = al_cons(xa_r4a_r3(1314954240, 20, 18, 28), _Th3),
    _Th5 = al_cons(xa_r4a_r3(1314954240, 28, 19, 28), _Th4),
    _Th6 = al_cons(['v-add', h8, 20, 20, 21], _Th5),
    _Th7 = al_cons(['v-add', h8, 28, 28, 21], _Th6),
    _Th8 = al_cons(xa_r4a_r2(1327039488, 20, 20), _Th7),
    _Th9 = al_cons(xa_r4a_r2(1327039488, 28, 28), _Th8),
    _Th10 = al_cons(xa_r4a_r2(237062144, 20, 20), _Th9),
    al_cons(xa_r4a_r2(1310803968, 20, 28), _Th10).

%% Helper: emit all 3 dual-8x8 transpose stages of `.Lr5alp_tr16` (st=0: 8b, st=1: 16b, st=2: 32b+vmov) with zero quoted data.
% local
xa_r5a_tr16_emit(St, K, Acc) ->
    case (St >= 3) of
        true -> Acc;
        false -> case (K >= 4) of
            true -> xa_r5a_tr16_emit((St + 1), 0, Acc);
            false -> case (St == 0) of
                true -> S = (K * 2),
                xa_r5a_tr16_emit(
                    0,
                    (K + 1),
                    [xa_r4a_r3(1308649472, (17 + S), S, (S + 1)) | al_cons(xa_r4a_r3(1308633088, (16 + S), S, (S + 1)), Acc)]
                );
                false -> case (St == 1) of
                    true -> D0 = ((al_div(K, 2) * 4) + al_mod(K, 2)),
                    S0 = (16 + D0),
                    xa_r5a_tr16_emit(
                        1,
                        (K + 1),
                        [xa_r4a_r3(1312843776, (D0 + 2), S0, (S0 + 2)) | al_cons(xa_r4a_r3(1312827392, D0, S0, (S0 + 2)), Acc)]
                    );
                    false -> xa_r5a_tr16_emit(
                        2,
                        (K + 1),
                        [['v-mov', K, (K + 16)] | [xa_r4a_r3(1317038080, (K + 4), K, (K + 4)) | al_cons(xa_r4a_r3(1317021696, (K + 16), K, (K + 4)), Acc)]]
                    )
                end
            end
        end
    end.

%% Helper: emit vertical LPF write-back loop body (shift sh, store op1 + optional str-h, for [x7] & [x11]) + step.
% local
xa_r5a_lpf16_v_loop(Lbl, Sh, Op1, H4P, RetP, Acc) ->
    A1 = begin
        _Th1 = al_cons([lbl, Lbl], Acc),
        _Th2 = al_cons(['ldr-x', 0, 9, 0], _Th1),
        _Th3 = al_cons([ubfm, 0, 0, Sh, 63], _Th2),
        al_cons([Op1, 0, 7, 0], _Th3)
    end,
    A2 = case al_truthy(H4P) of
        true -> [['str-h', 0, 7, 4] | al_cons([ubfm, 0, 0, 32, 63], A1)];
        false -> A1
    end,
    A3 = begin
        _Th1_1 = A2,
        _Th2_1 = al_cons(['ldr-x', 0, 9, 64], _Th1_1),
        _Th3_1 = al_cons([ubfm, 0, 0, Sh, 63], _Th2_1),
        al_cons([Op1, 0, 11, 0], _Th3_1)
    end,
    A4 = case al_truthy(H4P) of
        true -> [['str-h', 0, 11, 4] | al_cons([ubfm, 0, 0, 32, 63], A3)];
        false -> A3
    end,
    A5 = begin
        _Th1_2 = A4,
        _Th2_2 = al_cons(['add-i', 9, 9, 8], _Th1_2),
        _Th3_2 = al_cons(['add-r', 7, 7, 20], _Th2_2),
        _Th4 = al_cons(['add-r', 11, 11, 20], _Th3_2),
        _Th5 = al_cons(['sub-i', 4, 4, 1], _Th4),
        al_cons([cbnz, 4, Lbl], _Th5)
    end,
    case al_truthy(RetP) of
        true -> al_cons([b, ".Lr5alp_vret"], A5);
        false -> A5
    end.

%% Emit shared full-16-wide NEON LPF core `.Lr5alp_core` + dual-8x8 16B transpose `.Lr5alp_tr16`.
%% Core inputs: v0..v7 (16 lanes p3..q3), v29=dup(128), x5=lim, x6=thresh2, x8=hev, x10=is_mb.
%% Core outputs: x14=fmask_any (0 => unmodified), x12=nonhev_any (0 => all-HEV p0/q0 only), v1..v6 updated in-place.
% local
xa_r5a_lpf16_core_and_tr(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5alp_core"], _Th1),
    _Th3 = al_cons(xa_r4a_r3(1847620608, 16, 2, 3), _Th2),
    _Th4 = al_cons(xa_r4a_r3(1847620608, 17, 4, 5), _Th3),
    _Th5 = al_cons(xa_r4a_r3(1847616512, 18, 16, 17), _Th4),
    _Th6 = al_cons(xa_r4a_r2(1308691456, 28, 8), _Th5),
    _Th7 = al_cons(xa_r4a_r3(1847604224, 24, 18, 28), _Th6),
    _Th8 = al_cons(xa_r4a_r3(1847620608, 16, 1, 2), _Th7),
    _Th9 = al_cons(xa_r4a_r3(1847616512, 18, 18, 16), _Th8),
    _Th10 = al_cons(xa_r4a_r3(1847620608, 16, 5, 6), _Th9),
    _Th11 = al_cons(xa_r4a_r3(1847616512, 18, 18, 16), _Th10),
    _Th12 = al_cons(xa_r4a_r3(1847620608, 16, 0, 1), _Th11),
    _Th13 = al_cons(xa_r4a_r3(1847616512, 18, 18, 16), _Th12),
    _Th14 = al_cons(xa_r4a_r3(1847620608, 16, 6, 7), _Th13),
    _Th15 = al_cons(xa_r4a_r3(1847616512, 18, 18, 16), _Th14),
    _Th16 = al_cons(xa_r4a_r2(1308691456, 28, 5), _Th15),
    _Th17 = al_cons(xa_r4a_r3(1847606272, 25, 28, 18), _Th16),
    _Th18 = al_cons(xa_r4a_r3(1847620608, 16, 3, 4), _Th17),
    _Th19 = al_cons(xa_r4a_r3(1847620608, 17, 2, 5), _Th18),
    _Th20 = al_cons(['add-i', 14, 6, 1], _Th19),
    _Th21 = al_cons(xa_r4a_r2(1308756992, 28, 14), _Th20),
    _Th22 = al_cons(xa_r4a_r2(789095424, 18, 16), _Th21),
    _Th23 = al_cons(xa_r4a_r2(789095424, 19, 17), _Th22),
    _Th24 = al_cons(xa_r4a_r2(1326601216, 18, 18), _Th23),
    _Th25 = al_cons(['v-add', h8, 18, 18, 19], _Th24),
    _Th26 = al_cons(xa_r4a_r3(1314927616, 20, 28, 18), _Th25),
    _Th27 = al_cons(xa_r4a_r2(1862837248, 18, 16), _Th26),
    _Th28 = al_cons(xa_r4a_r2(1862837248, 19, 17), _Th27),
    _Th29 = al_cons(xa_r4a_r2(1326601216, 18, 18), _Th28),
    _Th30 = al_cons(['v-add', h8, 18, 18, 19], _Th29),
    _Th31 = al_cons(xa_r4a_r3(1314927616, 21, 28, 18), _Th30),
    _Th32 = al_cons(xa_r4a_r2(237062144, 26, 20), _Th31),
    _Th33 = al_cons(xa_r4a_r2(1310803968, 26, 21), _Th32),
    _Th34 = al_cons(['v-and', b16, 25, 25, 26], _Th33),
    _Th35 = al_cons(xa_r4a_r2(1848682496, 28, 25), _Th34),
    _Th36 = al_cons(['v-umov-s', 14, 28, 0], _Th35),
    _Th37 = al_cons([cbz, 14, ".Lr5alp_cret"], _Th36),
    _Th38 = al_cons(xa_r4a_r3(1314921472, 26, 25, 24), _Th37),
    _Th39 = al_cons(xa_r4a_r2(1848682496, 28, 26), _Th38),
    _Th40 = al_cons(['v-umov-s', 12, 28, 0], _Th39),
    _Th41 = al_cons(['v-eor', b16, 18, 2, 29], _Th40),
    _Th42 = al_cons(['v-eor', b16, 19, 5, 29], _Th41),
    _Th43 = al_cons(xa_r4a_r3(1310731264, 20, 18, 19), _Th42),
    _Th44 = al_cons(xa_r4a_r2(252224512, 18, 20), _Th43),
    _Th45 = al_cons(xa_r4a_r2(1325966336, 19, 20), _Th44),
    _Th46 = al_cons([movz, 14, 3, 0], _Th45),
    _Th47 = al_cons(xa_r4a_r2(1308756992, 28, 14), _Th46),
    _Th48 = al_cons(xa_r4a_r2(789095424, 16, 4), _Th47),
    _Th49 = al_cons(xa_r4a_r2(789095424, 20, 3), _Th48),
    _Th50 = al_cons(['v-sub', h8, 16, 16, 20], _Th49),
    _Th51 = al_cons(xa_r4a_r3(1314954240, 16, 16, 28), _Th50),
    _Th52 = al_cons(xa_r4a_r2(1862837248, 17, 4), _Th51),
    _Th53 = al_cons(xa_r4a_r2(1862837248, 20, 3), _Th52),
    _Th54 = al_cons(['v-sub', h8, 17, 17, 20], _Th53),
    _Th55 = al_cons(xa_r4a_r3(1314954240, 17, 17, 28), _Th54),
    _Th56 = al_cons(['v-add', h8, 18, 18, 16], _Th55),
    _Th57 = al_cons(['v-add', h8, 19, 19, 17], _Th56),
    _Th58 = al_cons(xa_r4a_r2(237062144, 27, 18), _Th57),
    _Th59 = al_cons(xa_r4a_r2(1310803968, 27, 19), _Th58),
    _Th60 = al_cons(['v-and', b16, 27, 27, 25], _Th59),
    _Th61 = al_cons([movz, 14, 4, 0], _Th60),
    _Th62 = al_cons(xa_r4a_r2(1308691456, 28, 14), _Th61),
    _Th63 = al_cons(xa_r4a_r3(1310723072, 22, 27, 28), _Th62),
    _Th64 = al_cons(xa_r4a_r2(1326253056, 22, 22), _Th63),
    _Th65 = al_cons([movz, 14, 3, 0], _Th64),
    _Th66 = al_cons(xa_r4a_r2(1308691456, 28, 14), _Th65),
    _Th67 = al_cons(xa_r4a_r3(1310723072, 23, 27, 28), _Th66),
    _Th68 = al_cons(xa_r4a_r2(1326253056, 23, 23), _Th67),
    _Th69 = al_cons([cbz, 10, ".Lr5alp_cin"], _Th68),
    _Th70 = al_cons(xa_r4a_r3(1314921472, 26, 27, 24), _Th69),
    _Th71 = al_cons(xa_r4a_r2(252224512, 18, 26), _Th70),
    _Th72 = al_cons(xa_r4a_r2(1325966336, 19, 26), _Th71),
    _Th73 = al_cons([movz, 14, 63, 0], _Th72),
    _Th74 = al_cons(xa_r4a_r2(1308756992, 21, 14), _Th73),
    _Th75 = xa_r5a_lpf16_mb_delta(27, _Th74),
    _Th76 = al_cons(['v-mov', 28, 24], _Th75),
    _Th77 = al_cons(['v-bsl', b16, 28, 23, 20], _Th76),
    _Th78 = xa_r5a_lpf16_apply(3, 28, true, _Th77),
    _Th79 = al_cons(['v-mov', 28, 24], _Th78),
    _Th80 = al_cons(['v-bsl', b16, 28, 22, 20], _Th79),
    _Th81 = xa_r5a_lpf16_apply(4, 28, nil, _Th80),
    _Th82 = al_cons([cbz, 12, ".Lr5alp_cnz"], _Th81),
    _Th83 = xa_r5a_lpf16_mb_delta(18, _Th82),
    _Th84 = xa_r5a_lpf16_apply(2, 20, true, _Th83),
    _Th85 = xa_r5a_lpf16_apply(5, 20, nil, _Th84),
    _Th86 = xa_r5a_lpf16_mb_delta(9, _Th85),
    _Th87 = xa_r5a_lpf16_apply(1, 20, true, _Th86),
    _Th88 = xa_r5a_lpf16_apply(6, 20, nil, _Th87),
    _Th89 = al_cons([lbl, ".Lr5alp_cnz"], _Th88),
    _Th90 = al_cons([movz, 14, 1, 0], _Th89),
    _Th91 = al_cons([lbl, ".Lr5alp_cret"], _Th90),
    _Th92 = al_cons([ret], _Th91),
    _Th93 = al_cons([lbl, ".Lr5alp_cin"], _Th92),
    _Th94 = al_cons(xa_r4a_r2(237062144, 27, 16), _Th93),
    _Th95 = al_cons(xa_r4a_r2(1310803968, 27, 17), _Th94),
    _Th96 = al_cons(['v-and', b16, 27, 27, 26], _Th95),
    _Th97 = al_cons([movz, 14, 4, 0], _Th96),
    _Th98 = al_cons(xa_r4a_r2(1308691456, 28, 14), _Th97),
    _Th99 = al_cons(xa_r4a_r3(1310723072, 20, 27, 28), _Th98),
    _Th100 = al_cons(xa_r4a_r2(1326253056, 20, 20), _Th99),
    _Th101 = al_cons([movz, 14, 3, 0], _Th100),
    _Th102 = al_cons(xa_r4a_r2(1308691456, 28, 14), _Th101),
    _Th103 = al_cons(xa_r4a_r3(1310723072, 21, 27, 28), _Th102),
    _Th104 = al_cons(xa_r4a_r2(1326253056, 21, 21), _Th103),
    _Th105 = al_cons(['v-mov', 28, 24], _Th104),
    _Th106 = al_cons(['v-bsl', b16, 28, 23, 21], _Th105),
    _Th107 = xa_r5a_lpf16_apply(3, 28, true, _Th106),
    _Th108 = al_cons(['v-mov', 28, 24], _Th107),
    _Th109 = al_cons(['v-bsl', b16, 28, 22, 20], _Th108),
    _Th110 = xa_r5a_lpf16_apply(4, 28, nil, _Th109),
    _Th111 = al_cons([cbz, 12, ".Lr5alp_cnz"], _Th110),
    _Th112 = al_cons([movz, 14, 1, 0], _Th111),
    _Th113 = al_cons(xa_r4a_r2(1308756992, 28, 14), _Th112),
    _Th114 = al_cons(xa_r4a_r2(252224512, 18, 20), _Th113),
    _Th115 = al_cons(xa_r4a_r2(1325966336, 19, 20), _Th114),
    _Th116 = al_cons(['v-add', h8, 18, 18, 28], _Th115),
    _Th117 = al_cons(['v-add', h8, 19, 19, 28], _Th116),
    _Th118 = al_cons(xa_r4a_r2(1327432704, 18, 18), _Th117),
    _Th119 = al_cons(xa_r4a_r2(1327432704, 19, 19), _Th118),
    _Th120 = al_cons(xa_r4a_r2(237062144, 20, 18), _Th119),
    _Th121 = al_cons(xa_r4a_r2(1310803968, 20, 19), _Th120),
    _Th122 = xa_r5a_lpf16_apply(2, 20, true, _Th121),
    _Th123 = xa_r5a_lpf16_apply(5, 20, nil, _Th122),
    _Th124 = al_cons([b, ".Lr5alp_cnz"], _Th123),
    _Th125 = al_cons([lbl, ".Lr5alp_tr16"], _Th124),
    _Th126 = xa_r5a_tr16_emit(0, 0, _Th125),
    al_cons([ret], _Th126).

%% Helper: load (ld-p=t) or store (ld-p=nil) `n` paired 8B rows v[r0..r0+n-1] at [x7]/[x11], advancing by x20.
% local
xa_r5a_lpf16_pair(LdP, R0, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            xa_r5a_lpf16_pair(
                LdP,
                (R0 + 1),
                (N - 1),
                begin
                    _Th1 = Acc,
                    _Th2 = al_cons([
                    case al_truthy(LdP) of
                        true -> 'ldr-d';
                        false -> 'str-d'
                    end,
                    R0,
                    7,
                    0
                ], _Th1),
                    _Th3 = al_cons(xa_r4a_r2(
                    case al_truthy(LdP) of
                        true -> 1296073728;
                        false -> 1291879424
                    end,
                    R0,
                    11
                ), _Th2),
                    _Th4 = al_cons(['add-r', 7, 7, 20], _Th3),
                    al_cons(['add-r', 11, 11, 20], _Th4)
                end
            )
    end.

%% Helper: spill v0..v7 low 64b to [sp+0..63] and high 64b to [sp+64..127] (aligned 8B stores -> 0-cycle STLF!).
% local
xa_r5a_lpf16_spill_v8(R, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            xa_r5a_lpf16_spill_v8(
                (R + 1),
                begin
                    _Th1 = Acc,
                    _Th2 = al_cons(['str-d', R, 31, (R * 8)], _Th1),
                    _Th3 = al_cons(xa_r4a_r2(1291879424, R, 9), _Th2),
                    al_cons(['add-i', 9, 9, 8], _Th3)
                end
            )
    end.

%% Emit shared 16-wide Vertical LPF helper `.Lr5alp_v16` (handles BOTH 16-row Y AND paired 8-row U+V!).
%% Inputs: x1=p_lo, x20=st, x27=v_off (8*st for Y, 24*st for U+V), x5=lim, x6=thresh2, x8=hev, x10=is_mb.
% local
xa_r5a_lpf16_v_sub(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5alp_v16"], _Th1),
    _Th3 = al_cons(['mov-rr', 15, 30], _Th2),
    _Th4 = al_cons(['sub-i', 7, 1, 4], _Th3),
    _Th5 = al_cons(['add-r', 11, 7, 27], _Th4),
    _Th6 = xa_r5a_lpf16_pair(true, 0, 8, _Th5),
    _Th7 = al_cons([bl, ".Lr5alp_tr16"], _Th6),
    _Th8 = al_cons([bl, ".Lr5alp_core"], _Th7),
    _Th9 = al_cons([cbz, 14, ".Lr5alp_vret"], _Th8),
    _Th10 = al_cons([bl, ".Lr5alp_tr16"], _Th9),
    _Th11 = al_cons(['add-i', 9, 31, 64], _Th10),
    _Th12 = xa_r5a_lpf16_spill_v8(0, _Th11),
    _Th13 = al_cons(['mov-rr', 7, 1], _Th12),
    _Th14 = al_cons(['add-r', 11, 1, 27], _Th13),
    _Th15 = al_cons(['mov-rr', 9, 31], _Th14),
    _Th16 = al_cons([movz, 4, 8, 0], _Th15),
    _Th17 = al_cons([cbz, 12, ".Lr5alp_vhev"], _Th16),
    _Th18 = al_cons([cbz, 10, ".Lr5alp_vin"], _Th17),
    _Th19 = al_cons(['sub-i', 7, 7, 3], _Th18),
    _Th20 = al_cons(['sub-i', 11, 11, 3], _Th19),
    _Th21 = xa_r5a_lpf16_v_loop(".Lr5alp_vmblp", 8, 'str-w', true, true, _Th20),
    _Th22 = al_cons([lbl, ".Lr5alp_vin"], _Th21),
    _Th23 = al_cons(['sub-i', 7, 7, 2], _Th22),
    _Th24 = al_cons(['sub-i', 11, 11, 2], _Th23),
    _Th25 = xa_r5a_lpf16_v_loop(".Lr5alp_vinlp", 16, 'str-w', nil, true, _Th24),
    _Th26 = al_cons([lbl, ".Lr5alp_vhev"], _Th25),
    _Th27 = al_cons(['sub-i', 7, 7, 1], _Th26),
    _Th28 = al_cons(['sub-i', 11, 11, 1], _Th27),
    _Th29 = xa_r5a_lpf16_v_loop(".Lr5alp_vhlp", 24, 'str-h', nil, nil, _Th28),
    _Th30 = al_cons([lbl, ".Lr5alp_vret"], _Th29),
    _Th31 = al_cons(['mov-rr', 30, 15], _Th30),
    al_cons([ret], _Th31).

%% Helper: load/store `n` 16B Q rows at [x7] (op='ldr-q/'str-q), or shift v4..v7 -> v0..v3 when op='v-mov.
% local
xa_r5a_lpf16_q_rows(Op, R0, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            xa_r5a_lpf16_q_rows(
                Op,
                (R0 + 1),
                (N - 1),
                case (Op =:= 'v-mov') of
                    true -> al_cons(['v-mov', R0, (R0 + 4)], Acc);
                    false -> case (N == 1) of
                        true -> al_cons([Op, R0, 7, 0], Acc);
                        false -> [['add-r', 7, 7, 20] | al_cons([Op, R0, 7, 0], Acc)]
                    end
                end
            )
    end.

%% Emit zero-reload 4-edge Horizontal Y LPF + 2-edge Paired U+V Horizontal LPF inside `.Lr5a_vp8_lpfp`.
% local
xa_r5a_lpf16_h_edges(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5alp_hy"], _Th1),
    _Th3 = al_cons(['ldr-x', 1, 31, 152], _Th2),
    _Th4 = al_cons(['ldr-x', 6, 31, 128], _Th3),
    _Th5 = al_cons(['orr-r', 6, 6, 25], _Th4),
    _Th6 = al_cons([cbz, 6, ".Lr5alp_hy_nomb"], _Th5),
    _Th7 = al_cons(['sub-r-lsl', 7, 1, 20, 2], _Th6),
    _Th8 = xa_r5a_lpf16_q_rows('ldr-q', 0, 8, _Th7),
    _Th9 = al_cons([ubfm, 6, 16, 16, 31], _Th8),
    _Th10 = al_cons([movz, 10, 1, 0], _Th9),
    _Th11 = al_cons([bl, ".Lr5alp_core"], _Th10),
    _Th12 = al_cons([cbz, 14, ".Lr5alp_hy_mbsk"], _Th11),
    _Th13 = al_cons(['sub-r-lsl', 7, 1, 20, 2], _Th12),
    _Th14 = al_cons(['add-r', 7, 7, 20], _Th13),
    _Th15 = al_cons([cbz, 12, ".Lr5alp_hy_mbh"], _Th14),
    _Th16 = xa_r5a_lpf16_q_rows('str-q', 1, 6, _Th15),
    _Th17 = al_cons([b, ".Lr5alp_hy_mbsk"], _Th16),
    _Th18 = al_cons([lbl, ".Lr5alp_hy_mbh"], _Th17),
    _Th19 = al_cons(['add-r', 7, 7, 20], _Th18),
    _Th20 = al_cons(['add-r', 7, 7, 20], _Th19),
    _Th21 = xa_r5a_lpf16_q_rows('str-q', 3, 2, _Th20),
    _Th22 = al_cons([lbl, ".Lr5alp_hy_mbsk"], _Th21),
    _Th23 = al_cons([cbnz, 17, ".Lr5alp_xnx"], _Th22),
    _Th24 = xa_r5a_lpf16_q_rows('v-mov', 0, 4, _Th23),
    _Th25 = al_cons([b, ".Lr5alp_hy_in"], _Th24),
    _Th26 = al_cons([lbl, ".Lr5alp_hy_nomb"], _Th25),
    _Th27 = al_cons([cbnz, 17, ".Lr5alp_xnx"], _Th26),
    _Th28 = al_cons(['mov-rr', 7, 1], _Th27),
    _Th29 = xa_r5a_lpf16_q_rows('ldr-q', 0, 4, _Th28),
    _Th30 = al_cons([lbl, ".Lr5alp_hy_in"], _Th29),
    _Th31 = al_cons(['add-r-lsl', 11, 1, 20, 2], _Th30),
    _Th32 = al_cons([movz, 9, 3, 0], _Th31),
    _Th33 = al_cons([ubfm, 6, 16, 0, 15], _Th32),
    _Th34 = al_cons([movz, 10, 0, 0], _Th33),
    _Th35 = al_cons([lbl, ".Lr5alp_hy_ilp"], _Th34),
    _Th36 = al_cons(['mov-rr', 7, 11], _Th35),
    _Th37 = xa_r5a_lpf16_q_rows('ldr-q', 4, 4, _Th36),
    _Th38 = al_cons([bl, ".Lr5alp_core"], _Th37),
    _Th39 = al_cons([cbz, 14, ".Lr5alp_hy_istd"], _Th38),
    _Th40 = al_cons(['sub-r-lsl', 7, 11, 20, 1], _Th39),
    _Th41 = al_cons([cbz, 12, ".Lr5alp_hy_ih"], _Th40),
    _Th42 = xa_r5a_lpf16_q_rows('str-q', 2, 4, _Th41),
    _Th43 = al_cons([b, ".Lr5alp_hy_istd"], _Th42),
    _Th44 = al_cons([lbl, ".Lr5alp_hy_ih"], _Th43),
    _Th45 = al_cons(['add-r', 7, 7, 20], _Th44),
    _Th46 = xa_r5a_lpf16_q_rows('str-q', 3, 2, _Th45),
    _Th47 = al_cons([lbl, ".Lr5alp_hy_istd"], _Th46),
    _Th48 = al_cons(['sub-i', 9, 9, 1], _Th47),
    _Th49 = al_cons([cbz, 9, ".Lr5alp_xnx"], _Th48),
    _Th50 = xa_r5a_lpf16_q_rows('v-mov', 0, 4, _Th49),
    _Th51 = al_cons(['add-r-lsl', 11, 11, 20, 2], _Th50),
    _Th52 = al_cons([b, ".Lr5alp_hy_ilp"], _Th51),
    _Th53 = al_cons([lbl, ".Lr5alp_huv"], _Th52),
    _Th54 = al_cons(['ldr-x', 1, 31, 152], _Th53),
    _Th55 = al_cons(['ldr-x', 6, 31, 128], _Th54),
    _Th56 = al_cons(['orr-r', 6, 6, 25], _Th55),
    _Th57 = al_cons([cbz, 6, ".Lr5alp_huv_nomb"], _Th56),
    _Th58 = al_cons(['sub-r-lsl', 7, 1, 20, 2], _Th57),
    _Th59 = al_cons(['add-r', 11, 7, 27], _Th58),
    _Th60 = xa_r5a_lpf16_pair(true, 0, 8, _Th59),
    _Th61 = al_cons([ubfm, 6, 16, 16, 31], _Th60),
    _Th62 = al_cons([movz, 10, 1, 0], _Th61),
    _Th63 = al_cons([bl, ".Lr5alp_core"], _Th62),
    _Th64 = al_cons([cbz, 14, ".Lr5alp_huv_mbsk"], _Th63),
    _Th65 = al_cons(['sub-r-lsl', 7, 1, 20, 2], _Th64),
    _Th66 = al_cons(['add-r', 7, 7, 20], _Th65),
    _Th67 = al_cons(['add-r', 11, 7, 27], _Th66),
    _Th68 = al_cons([cbz, 12, ".Lr5alp_huv_mbh"], _Th67),
    _Th69 = xa_r5a_lpf16_pair(nil, 1, 6, _Th68),
    _Th70 = al_cons([b, ".Lr5alp_huv_mbsk"], _Th69),
    _Th71 = al_cons([lbl, ".Lr5alp_huv_mbh"], _Th70),
    _Th72 = al_cons(['add-r-lsl', 7, 7, 20, 1], _Th71),
    _Th73 = al_cons(['add-r-lsl', 11, 11, 20, 1], _Th72),
    _Th74 = xa_r5a_lpf16_pair(nil, 3, 2, _Th73),
    _Th75 = al_cons([lbl, ".Lr5alp_huv_mbsk"], _Th74),
    _Th76 = al_cons([cbnz, 17, ".Lr5alp_xnx"], _Th75),
    _Th77 = xa_r5a_lpf16_q_rows('v-mov', 0, 4, _Th76),
    _Th78 = al_cons([b, ".Lr5alp_huv_in"], _Th77),
    _Th79 = al_cons([lbl, ".Lr5alp_huv_nomb"], _Th78),
    _Th80 = al_cons([cbnz, 17, ".Lr5alp_xnx"], _Th79),
    _Th81 = al_cons(['mov-rr', 7, 1], _Th80),
    _Th82 = al_cons(['add-r', 11, 7, 27], _Th81),
    _Th83 = xa_r5a_lpf16_pair(true, 0, 4, _Th82),
    _Th84 = al_cons([lbl, ".Lr5alp_huv_in"], _Th83),
    _Th85 = al_cons(['add-r-lsl', 7, 1, 20, 2], _Th84),
    _Th86 = al_cons(['add-r', 11, 7, 27], _Th85),
    _Th87 = xa_r5a_lpf16_pair(true, 4, 4, _Th86),
    _Th88 = al_cons([ubfm, 6, 16, 0, 15], _Th87),
    _Th89 = al_cons([movz, 10, 0, 0], _Th88),
    _Th90 = al_cons([bl, ".Lr5alp_core"], _Th89),
    _Th91 = al_cons([cbz, 14, ".Lr5alp_xnx"], _Th90),
    _Th92 = al_cons(['add-r-lsl', 7, 1, 20, 1], _Th91),
    _Th93 = al_cons(['add-r', 11, 7, 27], _Th92),
    _Th94 = al_cons([cbz, 12, ".Lr5alp_huv_ih"], _Th93),
    _Th95 = xa_r5a_lpf16_pair(nil, 2, 4, _Th94),
    _Th96 = al_cons([b, ".Lr5alp_xnx"], _Th95),
    _Th97 = al_cons([lbl, ".Lr5alp_huv_ih"], _Th96),
    _Th98 = al_cons(['add-r', 7, 7, 20], _Th97),
    _Th99 = al_cons(['add-r', 11, 11, 20], _Th98),
    _Th100 = xa_r5a_lpf16_pair(nil, 3, 2, _Th99),
    al_cons([b, ".Lr5alp_xnx"], _Th100).

%% Emit AArch64 whole-plane / sliding-window VP8 NEON LPF `.Lr5a_vp8_lpfp` (`rt_r5_vp8_lpf_hw` bits16..19 == 11).
%% Full 16-wide NEON for Y (16B V + zero-reload 4-edge H) AND paired U+V (8B U + 8B V in 16B!), plus unpaired 8x8 fallback.
%% Entry: x0=0xB0000|(is_y<<20)|(mbw<<21)|(rows<<32)|(ft<<43)|(paired<<44), x1=base_p, x2=stride, x3=mp_b.
xa_r5a_vp8_lpf_plane_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_vp8_lpfp"], _Th1),
    _Th3 = al_cons(['sub-i', 31, 31, 240], _Th2),
    _Th4 = xa_r5a_lpf16_sp_regs('str-x', 19, 27, 160, _Th3),
    _Th5 = al_cons(['str-x', 30, 31, 232], _Th4),
    _Th6 = al_cons(['mov-rr', 19, 1], _Th5),
    _Th7 = al_cons(['mov-rr', 20, 2], _Th6),
    _Th8 = al_cons(['mov-rr', 21, 3], _Th7),
    _Th9 = al_cons([ubfm, 22, 0, 20, 20], _Th8),
    _Th10 = al_cons([ubfm, 23, 0, 21, 31], _Th9),
    _Th11 = al_cons([ubfm, 24, 0, 32, 42], _Th10),
    _Th12 = al_cons([ubfm, 25, 0, 43, 43], _Th11),
    _Th13 = al_cons([ubfm, 26, 0, 44, 44], _Th12),
    _Th14 = al_cons([movz, 14, 128, 0], _Th13),
    _Th15 = al_cons(xa_r4a_r2(1308691456, 29, 14), _Th14),
    _Th16 = al_cons([movz, 27, 0, 0], _Th15),
    _Th17 = al_cons([cbnz, 22, ".Lr5alp_vy"], _Th16),
    _Th18 = al_cons([cbz, 26, ".Lr5alp_ygo"], _Th17),
    _Th19 = al_cons([ubfm, 27, 20, 61, 60], _Th18),
    _Th20 = al_cons(['add-r-lsl', 27, 27, 27, 1], _Th19),
    _Th21 = al_cons([b, ".Lr5alp_ygo"], _Th20),
    _Th22 = al_cons([lbl, ".Lr5alp_vy"], _Th21),
    _Th23 = al_cons([ubfm, 27, 20, 61, 60], _Th22),
    _Th24 = al_cons([lbl, ".Lr5alp_ygo"], _Th23),
    _Th25 = al_cons(['str-x', 31, 31, 128], _Th24),
    _Th26 = al_cons([lbl, ".Lr5alp_ylp"], _Th25),
    _Th27 = al_cons(['ldr-x', 6, 31, 128], _Th26),
    _Th28 = al_cons(['cmp-r', 6, 24], _Th27),
    _Th29 = al_cons([bcond, "hs", ".Lr5alp_dn"], _Th28),
    _Th30 = al_cons([ubfm, 7, 20, 61, 60], _Th29),
    _Th31 = al_cons([cbz, 22, ".Lr5alp_rs8"], _Th30),
    _Th32 = al_cons(['add-r', 7, 7, 7], _Th31),
    _Th33 = al_cons([lbl, ".Lr5alp_rs8"], _Th32),
    _Th34 = al_cons([mul, 7, 7, 6], _Th33),
    _Th35 = al_cons(['add-r', 7, 19, 7], _Th34),
    _Th36 = al_cons(['str-x', 7, 31, 144], _Th35),
    _Th37 = al_cons(['str-x', 31, 31, 136], _Th36),
    _Th38 = al_cons([lbl, ".Lr5alp_xlp"], _Th37),
    _Th39 = al_cons(['ldr-x', 6, 31, 136], _Th38),
    _Th40 = al_cons(['cmp-r', 6, 23], _Th39),
    _Th41 = al_cons([bcond, "hs", ".Lr5alp_ynx"], _Th40),
    _Th42 = al_cons(['ldr-x', 7, 31, 128], _Th41),
    _Th43 = al_cons([mul, 7, 7, 23], _Th42),
    _Th44 = al_cons(['add-r', 7, 7, 6], _Th43),
    _Th45 = al_cons([ubfm, 7, 7, 62, 61], _Th44),
    _Th46 = al_cons(['add-r', 7, 21, 7], _Th45),
    _Th47 = al_cons(['ldr-b', 9, 7, 0], _Th46),
    _Th48 = al_cons([cbz, 9, ".Lr5alp_xnx"], _Th47),
    _Th49 = al_cons(['ldr-b', 5, 7, 1], _Th48),
    _Th50 = al_cons(['ldr-b', 8, 7, 2], _Th49),
    _Th51 = al_cons(['ldr-b', 17, 7, 3], _Th50),
    _Th52 = al_cons(['add-r-lsl', 16, 5, 9, 1], _Th51),
    _Th53 = al_cons(['add-i', 7, 16, 4], _Th52),
    _Th54 = al_cons([ubfm, 16, 16, 0, 7], _Th53),
    _Th55 = al_cons([ubfm, 7, 7, 0, 7], _Th54),
    _Th56 = al_cons(['add-r', 16, 16, 16], _Th55),
    _Th57 = al_cons(['add-i', 16, 16, 1], _Th56),
    _Th58 = al_cons(['add-r', 7, 7, 7], _Th57),
    _Th59 = al_cons(['add-i', 7, 7, 1], _Th58),
    _Th60 = al_cons(['orr-r-lsl', 16, 16, 7, 16], _Th59),
    _Th61 = al_cons(['ldr-x', 1, 31, 144], _Th60),
    _Th62 = al_cons([ubfm, 7, 6, 61, 60], _Th61),
    _Th63 = al_cons([cbz, 22, ".Lr5alp_ps8"], _Th62),
    _Th64 = al_cons(['add-r', 7, 7, 7], _Th63),
    _Th65 = al_cons([lbl, ".Lr5alp_ps8"], _Th64),
    _Th66 = al_cons(['add-r', 1, 1, 7], _Th65),
    _Th67 = al_cons(['str-x', 1, 31, 152], _Th66),
    _Th68 = al_cons([cbz, 6, ".Lr5alp_vi"], _Th67),
    _Th69 = al_cons([ubfm, 6, 16, 16, 31], _Th68),
    _Th70 = al_cons([movz, 10, 1, 0], _Th69),
    _Th71 = al_cons([bl, ".Lr5alp_v16"], _Th70),
    _Th72 = al_cons([lbl, ".Lr5alp_vi"], _Th71),
    _Th73 = al_cons([cbnz, 17, ".Lr5alp_hgo"], _Th72),
    _Th74 = al_cons(['ldr-x', 1, 31, 152], _Th73),
    _Th75 = al_cons(['add-i', 1, 1, 4], _Th74),
    _Th76 = al_cons([ubfm, 6, 16, 0, 15], _Th75),
    _Th77 = al_cons([movz, 10, 0, 0], _Th76),
    _Th78 = al_cons([bl, ".Lr5alp_v16"], _Th77),
    _Th79 = al_cons([cbz, 22, ".Lr5alp_huv"], _Th78),
    _Th80 = al_cons(['ldr-x', 1, 31, 152], _Th79),
    _Th81 = al_cons(['add-i', 1, 1, 8], _Th80),
    _Th82 = al_cons([bl, ".Lr5alp_v16"], _Th81),
    _Th83 = al_cons(['ldr-x', 1, 31, 152], _Th82),
    _Th84 = al_cons(['add-i', 1, 1, 12], _Th83),
    _Th85 = al_cons([bl, ".Lr5alp_v16"], _Th84),
    _Th86 = al_cons([b, ".Lr5alp_hy"], _Th85),
    _Th87 = al_cons([lbl, ".Lr5alp_hgo"], _Th86),
    _Th88 = al_cons([cbnz, 22, ".Lr5alp_hy"], _Th87),
    _Th89 = al_cons([b, ".Lr5alp_huv"], _Th88),
    _Th90 = xa_r5a_lpf16_h_edges(_Th89),
    _Th91 = al_cons([lbl, ".Lr5alp_xnx"], _Th90),
    _Th92 = al_cons(['ldr-x', 6, 31, 136], _Th91),
    _Th93 = al_cons(['add-i', 6, 6, 1], _Th92),
    _Th94 = al_cons(['str-x', 6, 31, 136], _Th93),
    _Th95 = al_cons([b, ".Lr5alp_xlp"], _Th94),
    _Th96 = al_cons([lbl, ".Lr5alp_ynx"], _Th95),
    _Th97 = al_cons(['ldr-x', 6, 31, 128], _Th96),
    _Th98 = al_cons(['add-i', 6, 6, 1], _Th97),
    _Th99 = al_cons(['str-x', 6, 31, 128], _Th98),
    _Th100 = al_cons([b, ".Lr5alp_ylp"], _Th99),
    _Th101 = al_cons([lbl, ".Lr5alp_dn"], _Th100),
    _Th102 = xa_r5a_lpf16_sp_regs('ldr-x', 19, 27, 160, _Th101),
    _Th103 = al_cons(['ldr-x', 30, 31, 232], _Th102),
    _Th104 = al_cons(['add-i', 31, 31, 240], _Th103),
    _Th105 = al_cons([movz, 0, 1, 0], _Th104),
    _Th106 = al_cons([b, ".Lr5l_exit"], _Th105),
    _Th107 = xa_r5a_lpf16_core_and_tr(_Th106),
    xa_r5a_lpf16_v_sub(_Th107).

%% Emit 100% branchless ARMv8 VP8 bool bit decode returning 0/1 in x2 using `subs` + `csel` + `clz`. Clobbers x0, x1, x2, x6.
% local
xa_r5a_vp8_bool_val(Pfx, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([mul, 0, 0, 25], _Th1),
    _Th3 = al_cons([ubfm, 0, 0, 8, 63], _Th2),
    _Th4 = al_cons(['add-i', 1, 0, 1], _Th3),
    _Th5 = al_cons(['sub-r', 6, 25, 0], _Th4),
    _Th6 = al_cons(['raw-u32', 3942769410], _Th5),
    _Th7 = al_cons([csel, 24, 2, 24, "hs"], _Th6),
    _Th8 = al_cons([csel, 25, 6, 1, "hs"], _Th7),
    _Th9 = al_cons([cset, 2, "hs"], _Th8),
    _Th10 = al_cons(['raw-u32', 1522537249], _Th9),
    _Th11 = al_cons(['sub-i', 1, 1, 24], _Th10),
    _Th12 = al_cons([lslv, 25, 25, 1], _Th11),
    _Th13 = al_cons(['sub-i', 25, 25, 1], _Th12),
    _Th14 = al_cons([lslv, 24, 24, 1], _Th13),
    al_cons(['sub-r', 26, 26, 1], _Th14).

%% Emit exact RFC 6386 single-block VP8 token decoder `.Lr5a_vf_dec` (straight-line fallthrough on EOB=1 -> ZERO=1 -> ONE=0 -> sign -> cblp!).
%% Inputs: x3=cptr, x4=dq_dc, x5=dq_ac, x8=first_k(0/1), x9=ctx*11, x10=probs_base, x15=bands33, x16=zz,
%% x20=v8tab, x22=s_lim, x23=src_p, x24=val, x25=rng_m1, x26=bits. Returns eob in x8 via `.Lr5a_vf_bret` (or `.Lr5a_vf_eof`).
% local
xa_r5a_vp8_dec_blk(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_vf_dec"], _Th1),
    _Th3 = xa_r5a_vp8_refill(22, ".Lr5a_vf_eof", ".Lr5a_vd_rff", _Th2),
    _Th4 = al_cons(['ldr-rb', 7, 15, 8, 0], _Th3),
    _Th5 = al_cons(['add-r', 7, 7, 9], _Th4),
    _Th6 = al_cons(['add-r', 7, 7, 10], _Th5),
    _Th7 = al_cons(['ldr-b', 0, 7, 0], _Th6),
    _Th8 = xa_r5a_vp8_bit_j0(".Lr5a_vf_emp", ".Lr5a_vd_pzf", _Th7),
    _Th9 = al_cons(['stp-off', 31, 31, 3, 0], _Th8),
    _Th10 = al_cons(['stp-off', 31, 31, 3, 2], _Th9),
    _Th11 = al_cons([lbl, ".Lr5a_vd_cbpa"], _Th10),
    _Th12 = al_cons(['ldr-b', 0, 7, 1], _Th11),
    _Th13 = xa_r5a_vp8_bit_j0(".Lr5a_vd_cbz", ".Lr5a_vd_pzb", _Th12),
    _Th14 = al_cons(['ldr-b', 0, 7, 2], _Th13),
    _Th15 = xa_r5a_vp8_bit_j1(".Lr5a_vd_cbgea", ".Lr5a_vd_pzc", _Th14),
    _Th16 = al_cons([movz, 9, 11, 0], _Th15),
    _Th17 = al_cons(['cmp-i', 8, 0], _Th16),
    _Th18 = al_cons([csel, 11, 4, 5, "eq"], _Th17),
    _Th19 = al_cons([lbl, ".Lr5a_vd_rfo"], _Th18),
    _Th20 = al_cons(['add-i', 6, 25, 2], _Th19),
    _Th21 = al_cons([ubfm, 6, 6, 1, 63], _Th20),
    _Th22 = al_cons(['sub-i', 0, 25, 1], _Th21),
    _Th23 = al_cons(['raw-u32', 3943097089], _Th22),
    _Th24 = al_cons([csel, 24, 1, 24, "hs"], _Th23),
    _Th25 = al_cons([csel, 25, 0, 25, "hs"], _Th24),
    _Th26 = al_cons(['orr-bm', 25, 25, 0, 0], _Th25),
    _Th27 = al_cons([csneg, 11, 11, 11, "lo"], _Th26),
    _Th28 = al_cons(['add-r', 24, 24, 24], _Th27),
    _Th29 = al_cons(['sub-i', 26, 26, 1], _Th28),
    _Th30 = al_cons(['ldr-rb', 6, 16, 8, 0], _Th29),
    _Th31 = al_cons(['add-r-lsl', 2, 3, 6, 1], _Th30),
    _Th32 = al_cons(['str-h', 11, 2, 0], _Th31),
    _Th33 = al_cons(['add-i', 8, 8, 1], _Th32),
    _Th34 = al_cons([lbl, ".Lr5a_vd_cblp"], _Th33),
    _Th35 = al_cons(['cmp-i', 8, 16], _Th34),
    _Th36 = al_cons([bcond, "hs", ".Lr5a_vf_bret"], _Th35),
    _Th37 = xa_r5a_vp8_refill(22, ".Lr5a_vf_eof", ".Lr5a_vd_rfa", _Th36),
    _Th38 = al_cons(['ldr-rb', 7, 15, 8, 0], _Th37),
    _Th39 = al_cons(['add-r', 7, 7, 9], _Th38),
    _Th40 = al_cons(['add-r', 7, 7, 10], _Th39),
    _Th41 = al_cons(['ldr-b', 0, 7, 0], _Th40),
    _Th42 = xa_r5a_vp8_bit_j0(".Lr5a_vf_bret", ".Lr5a_vd_pza", _Th41),
    _Th43 = al_cons([b, ".Lr5a_vd_cbpa"], _Th42),
    _Th44 = al_cons([lbl, ".Lr5a_vd_cbz"], _Th43),
    _Th45 = al_cons(['add-i', 8, 8, 1], _Th44),
    _Th46 = al_cons(['cmp-i', 8, 16], _Th45),
    _Th47 = al_cons([bcond, "hs", ".Lr5a_vf_bret"], _Th46),
    _Th48 = xa_r5a_vp8_refill(15, ".Lr5a_vf_eof", ".Lr5a_vd_rfe", _Th47),
    _Th49 = al_cons(['ldr-rb', 7, 15, 8, 0], _Th48),
    _Th50 = al_cons(['add-r', 7, 7, 10], _Th49),
    _Th51 = al_cons([b, ".Lr5a_vd_cbpa"], _Th50),
    _Th52 = al_cons([lbl, ".Lr5a_vd_rf32"], _Th51),
    _Th53 = al_cons(['cmp-r', 23, 22], _Th52),
    _Th54 = al_cons([bcond, "hi", ".Lr5a_vf_eof"], _Th53),
    _Th55 = al_cons(['ldr-w', 0, 23, 0], _Th54),
    _Th56 = al_cons(['raw-u32', 1522534400], _Th55),
    _Th57 = al_cons([movz, 1, 24, 0], _Th56),
    _Th58 = al_cons(['sub-r', 1, 1, 26], _Th57),
    _Th59 = al_cons([lslv, 0, 0, 1], _Th58),
    _Th60 = al_cons(['orr-r', 24, 24, 0], _Th59),
    _Th61 = al_cons(['add-i', 26, 26, 32], _Th60),
    _Th62 = al_cons(['add-i', 23, 23, 4], _Th61),
    _Th63 = al_cons([ret], _Th62),
    _Th64 = al_cons([lbl, ".Lr5a_vd_cbgea"], _Th63),
    _Th65 = al_cons([movz, 9, 22, 0], _Th64),
    _Th66 = xa_r5a_vp8_refill_c(22, ".Lr5a_vd_rfg", _Th65),
    _Th67 = al_cons(['ldr-b', 0, 7, 3], _Th66),
    _Th68 = xa_r5a_vp8_bit_j0(".Lr5a_vd_cbtfa", ".Lr5a_vd_pda", _Th67),
    _Th69 = al_cons([b, ".Lr5a_vd_cbgeb"], _Th68),
    _Th70 = al_cons([lbl, ".Lr5a_vd_cbtfa"], _Th69),
    _Th71 = al_cons(['ldr-b', 0, 7, 4], _Th70),
    _Th72 = xa_r5a_vp8_bit_j0(".Lr5a_vd_cbtw", ".Lr5a_vd_pdb", _Th71),
    _Th73 = al_cons(['ldr-b', 0, 7, 5], _Th72),
    _Th74 = al_cons([b, ".Lr5a_vd_cbtf"], _Th73),
    _Th75 = al_cons([lbl, ".Lr5a_vd_cbtw"], _Th74),
    _Th76 = al_cons([movz, 11, 2, 0], _Th75),
    _Th77 = al_cons([b, ".Lr5a_vd_sign"], _Th76),
    _Th78 = al_cons([lbl, ".Lr5a_vd_cbtf"], _Th77),
    _Th79 = xa_r5a_vp8_bool_val(".Lr5a_vd_pdc", _Th78),
    _Th80 = al_cons(['add-i', 11, 2, 3], _Th79),
    _Th81 = al_cons([b, ".Lr5a_vd_sign"], _Th80),
    _Th82 = al_cons([lbl, ".Lr5a_vd_cbgeb"], _Th81),
    _Th83 = xa_r5a_vp8_refill_c(22, ".Lr5a_vd_rfb", _Th82),
    _Th84 = al_cons(['ldr-b', 0, 7, 6], _Th83),
    _Th85 = xa_r5a_vp8_bit_j0(".Lr5a_vd_cbfx", ".Lr5a_vd_pdd", _Th84),
    _Th86 = al_cons([b, ".Lr5a_vd_cbcat"], _Th85),
    _Th87 = al_cons([lbl, ".Lr5a_vd_cbfx"], _Th86),
    _Th88 = al_cons(['ldr-b', 0, 7, 7], _Th87),
    _Th89 = xa_r5a_vp8_bit_j0(".Lr5a_vd_cbfs", ".Lr5a_vd_pde", _Th88),
    _Th90 = al_cons([b, ".Lr5a_vd_cbst"], _Th89),
    _Th91 = al_cons([lbl, ".Lr5a_vd_cbfs"], _Th90),
    _Th92 = al_cons([movz, 0, 159, 0], _Th91),
    _Th93 = xa_r5a_vp8_bool_val(".Lr5a_vd_pdf", _Th92),
    _Th94 = al_cons(['add-i', 11, 2, 5], _Th93),
    _Th95 = al_cons([b, ".Lr5a_vd_sign"], _Th94),
    _Th96 = al_cons([lbl, ".Lr5a_vd_cbst"], _Th95),
    _Th97 = xa_r5a_vp8_refill_c(22, ".Lr5a_vd_rfh", _Th96),
    _Th98 = al_cons([movz, 0, 165, 0], _Th97),
    _Th99 = xa_r5a_vp8_bool_val(".Lr5a_vd_c2a", _Th98),
    _Th100 = al_cons(['add-r', 11, 2, 2], _Th99),
    _Th101 = al_cons(['add-i', 11, 11, 7], _Th100),
    _Th102 = al_cons([movz, 0, 145, 0], _Th101),
    _Th103 = xa_r5a_vp8_bool_val(".Lr5a_vd_c2b", _Th102),
    _Th104 = al_cons(['add-r', 11, 11, 2], _Th103),
    _Th105 = al_cons([b, ".Lr5a_vd_sign"], _Th104),
    _Th106 = al_cons([lbl, ".Lr5a_vd_cbcat"], _Th105),
    _Th107 = al_cons(['ldr-b', 0, 7, 8], _Th106),
    _Th108 = xa_r5a_vp8_bool_val(".Lr5a_vd_cca", _Th107),
    _Th109 = al_cons(['mov-rr', 12, 2], _Th108),
    _Th110 = al_cons(['add-r', 7, 7, 2], _Th109),
    _Th111 = al_cons(['ldr-b', 0, 7, 9], _Th110),
    _Th112 = xa_r5a_vp8_bool_val(".Lr5a_vd_ccb", _Th111),
    _Th113 = al_cons(['add-r-lsl', 12, 2, 12, 1], _Th112),
    _Th114 = al_cons([cbnz, 12, ".Lr5a_vd_ctb"], _Th113),
    _Th115 = al_cons([movz, 7, 1376, 0], _Th114),
    _Th116 = al_cons([movz, 13, 3, 0], _Th115),
    _Th117 = al_cons([movz, 14, 11, 0], _Th116),
    _Th118 = al_cons([b, ".Lr5a_vd_ctgo"], _Th117),
    _Th119 = al_cons([lbl, ".Lr5a_vd_ctb"], _Th118),
    _Th120 = al_cons(['cmp-i', 12, 1], _Th119),
    _Th121 = al_cons([bcond, "ne", ".Lr5a_vd_ctc"], _Th120),
    _Th122 = al_cons([movz, 7, 1380, 0], _Th121),
    _Th123 = al_cons([movz, 13, 4, 0], _Th122),
    _Th124 = al_cons([movz, 14, 19, 0], _Th123),
    _Th125 = al_cons([b, ".Lr5a_vd_ctgo"], _Th124),
    _Th126 = al_cons([lbl, ".Lr5a_vd_ctc"], _Th125),
    _Th127 = al_cons(['cmp-i', 12, 2], _Th126),
    _Th128 = al_cons([bcond, "ne", ".Lr5a_vd_ctd"], _Th127),
    _Th129 = al_cons([movz, 7, 1384, 0], _Th128),
    _Th130 = al_cons([movz, 13, 5, 0], _Th129),
    _Th131 = al_cons([movz, 14, 35, 0], _Th130),
    _Th132 = al_cons([b, ".Lr5a_vd_ctgo"], _Th131),
    _Th133 = al_cons([lbl, ".Lr5a_vd_ctd"], _Th132),
    _Th134 = al_cons([movz, 7, 1392, 0], _Th133),
    _Th135 = al_cons([movz, 13, 11, 0], _Th134),
    _Th136 = al_cons([movz, 14, 67, 0], _Th135),
    _Th137 = al_cons([lbl, ".Lr5a_vd_ctgo"], _Th136),
    _Th138 = al_cons(['add-r', 7, 7, 20], _Th137),
    _Th139 = al_cons([movz, 11, 0, 0], _Th138),
    _Th140 = al_cons([lbl, ".Lr5a_vd_ctlp"], _Th139),
    _Th141 = al_cons([cbz, 13, ".Lr5a_vd_ctdn"], _Th140),
    _Th142 = al_cons(['sub-i', 13, 13, 1], _Th141),
    _Th143 = xa_r5a_vp8_refill_c(22, ".Lr5a_vd_rfc", _Th142),
    _Th144 = al_cons(['ldr-b', 0, 7, 0], _Th143),
    _Th145 = al_cons(['add-i', 7, 7, 1], _Th144),
    _Th146 = xa_r5a_vp8_bool_val(".Lr5a_vd_ctb1", _Th145),
    _Th147 = al_cons(['add-r-lsl', 11, 2, 11, 1], _Th146),
    _Th148 = al_cons([b, ".Lr5a_vd_ctlp"], _Th147),
    _Th149 = al_cons([lbl, ".Lr5a_vd_ctdn"], _Th148),
    _Th150 = al_cons(['add-r', 11, 11, 14], _Th149),
    _Th151 = al_cons([lbl, ".Lr5a_vd_sign"], _Th150),
    _Th152 = xa_r5a_vp8_refill_c(1, ".Lr5a_vd_rfd", _Th151),
    _Th153 = al_cons(['cmp-i', 8, 0], _Th152),
    _Th154 = al_cons([csel, 0, 4, 5, "eq"], _Th153),
    _Th155 = al_cons([mul, 11, 11, 0], _Th154),
    al_cons([b, ".Lr5a_vd_rfo"], _Th155).

%% Emit in-register 4x4 s32 NEON transpose on v0..v3 using caller-saved v4..v7 scratch.
% local
xa_r5a_vp8_trn4(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(xa_r4a_r3(1317021696, 4, 0, 1), _Th1),
    _Th3 = al_cons(xa_r4a_r3(1317038080, 5, 0, 1), _Th2),
    _Th4 = al_cons(xa_r4a_r3(1317021696, 6, 2, 3), _Th3),
    _Th5 = al_cons(xa_r4a_r3(1317038080, 7, 2, 3), _Th4),
    _Th6 = al_cons(xa_r4a_r3(1321216000, 0, 4, 6), _Th5),
    _Th7 = al_cons(xa_r4a_r3(1321216000, 1, 5, 7), _Th6),
    _Th8 = al_cons(xa_r4a_r3(1321232384, 2, 4, 6), _Th7),
    al_cons(xa_r4a_r3(1321232384, 3, 5, 7), _Th8).

%% Emit overflow-free 64-bit widening multiply-shift-right-16: `vd.4s = (vn.4s * vc.4s) >> 16` via smull/smull2 + shrn/shrn2.
% local
xa_r5a_vp8_smul16(Vd, Vn, Vc, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(xa_r4a_r3(245415936, 16, Vn, Vc), _Th1),
    _Th3 = al_cons(xa_r4a_r3(1319157760, 17, Vn, Vc), _Th2),
    _Th4 = al_cons(xa_r4a_r2(254837760, Vd, 16), _Th3),
    al_cons(xa_r4a_r2(1328579584, Vd, 17), _Th4).

%% Emit exact RFC 6386 4x4 VP8 IDCT add `.Lr5a_vi_sub(x0=cptr, x1=dst, x2=stride, x3=eob)`.
%% Frameless NEON DC-only fast path (eob <= 1) + ZERO-STACK 4-wide NEON full IDCT (exact for all i16 [-32768..32767]!).
% local
xa_r5a_vp8_idct_one(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_vi_sub"], _Th1),
    _Th3 = al_cons(['ldr-h', 4, 0, 0], _Th2),
    _Th4 = al_cons([sbfm, 4, 4, 0, 15], _Th3),
    _Th5 = al_cons(['cmp-i', 3, 1], _Th4),
    _Th6 = al_cons([bcond, "gt", ".Lr5a_vi_full"], _Th5),
    _Th7 = al_cons(['add-i', 4, 4, 4], _Th6),
    _Th8 = al_cons([sbfm, 4, 4, 3, 63], _Th7),
    _Th9 = al_cons([cbz, 4, ".Lr5a_vi_zret"], _Th8),
    _Th10 = al_cons(['mov-rr', 5, 1], _Th9),
    _Th11 = al_cons(['ldr-w', 6, 5, 0], _Th10),
    _Th12 = al_cons(['add-r', 5, 5, 2], _Th11),
    _Th13 = al_cons(['ldr-w', 7, 5, 0], _Th12),
    _Th14 = al_cons(['orr-r-lsl', 6, 6, 7, 32], _Th13),
    _Th15 = al_cons(['add-r', 5, 5, 2], _Th14),
    _Th16 = al_cons(['ldr-w', 7, 5, 0], _Th15),
    _Th17 = al_cons(['add-r', 5, 5, 2], _Th16),
    _Th18 = al_cons(['ldr-w', 8, 5, 0], _Th17),
    _Th19 = al_cons(['orr-r-lsl', 7, 7, 8, 32], _Th18),
    _Th20 = al_cons(['raw-u32', 1308757121], _Th19),
    _Th21 = al_cons(['raw-u32', 2657550528], _Th20),
    _Th22 = al_cons(['raw-u32', 2657550562], _Th21),
    _Th23 = al_cons(['raw-u32', 789095424], _Th22),
    _Th24 = al_cons(['raw-u32', 789095490], _Th23),
    _Th25 = al_cons(['raw-u32', 1314982912], _Th24),
    _Th26 = al_cons(['raw-u32', 1314982978], _Th25),
    _Th27 = al_cons(['raw-u32', 773924864], _Th26),
    _Th28 = al_cons(['raw-u32', 1847666752], _Th27),
    _Th29 = al_cons(['raw-u32', 1309162502], _Th28),
    _Th30 = al_cons(['raw-u32', 1310211079], _Th29),
    _Th31 = al_cons(['str-w', 6, 1, 0], _Th30),
    _Th32 = al_cons([ubfm, 6, 6, 32, 63], _Th31),
    _Th33 = al_cons(['add-r', 1, 1, 2], _Th32),
    _Th34 = al_cons(['str-w', 6, 1, 0], _Th33),
    _Th35 = al_cons(['add-r', 1, 1, 2], _Th34),
    _Th36 = al_cons(['str-w', 7, 1, 0], _Th35),
    _Th37 = al_cons([ubfm, 7, 7, 32, 63], _Th36),
    _Th38 = al_cons(['add-r', 1, 1, 2], _Th37),
    _Th39 = al_cons(['str-w', 7, 1, 0], _Th38),
    _Th40 = al_cons([lbl, ".Lr5a_vi_zret"], _Th39),
    _Th41 = al_cons([ret], _Th40),
    _Th42 = al_cons([lbl, ".Lr5a_vi_full"], _Th41),
    _Th43 = al_cons(['ldr-q', 0, 0, 0], _Th42),
    _Th44 = al_cons(['ldr-q', 2, 0, 16], _Th43),
    _Th45 = al_cons(xa_r4a_r2(1326490624, 1, 0), _Th44),
    _Th46 = al_cons(xa_r4a_r2(252748800, 0, 0), _Th45),
    _Th47 = al_cons(xa_r4a_r2(1326490624, 3, 2), _Th46),
    _Th48 = al_cons(xa_r4a_r2(252748800, 2, 2), _Th47),
    _Th49 = al_cons(['v-add', s4, 4, 0, 2], _Th48),
    _Th50 = al_cons(['v-sub', s4, 5, 0, 2], _Th49),
    _Th51 = al_cons(['v-mul', s4, 6, 1, 25], _Th50),
    _Th52 = al_cons(['v-sshr', s4, 6, 6, 16], _Th51),
    _Th53 = al_cons(['v-mul', s4, 7, 3, 24], _Th52),
    _Th54 = al_cons(['v-sshr', s4, 7, 7, 16], _Th53),
    _Th55 = al_cons(['v-add', s4, 7, 7, 3], _Th54),
    _Th56 = al_cons(['v-sub', s4, 6, 6, 7], _Th55),
    _Th57 = al_cons(['v-mul', s4, 7, 1, 24], _Th56),
    _Th58 = al_cons(['v-sshr', s4, 7, 7, 16], _Th57),
    _Th59 = al_cons(['v-add', s4, 7, 7, 1], _Th58),
    _Th60 = al_cons(['v-mul', s4, 16, 3, 25], _Th59),
    _Th61 = al_cons(['v-sshr', s4, 16, 16, 16], _Th60),
    _Th62 = al_cons(['v-add', s4, 7, 7, 16], _Th61),
    _Th63 = al_cons(['v-add', s4, 0, 4, 7], _Th62),
    _Th64 = al_cons(['v-add', s4, 1, 5, 6], _Th63),
    _Th65 = al_cons(['v-sub', s4, 2, 5, 6], _Th64),
    _Th66 = al_cons(['v-sub', s4, 3, 4, 7], _Th65),
    _Th67 = xa_r5a_vp8_trn4(_Th66),
    _Th68 = al_cons(['v-add', s4, 0, 0, 26], _Th67),
    _Th69 = al_cons(['v-add', s4, 4, 0, 2], _Th68),
    _Th70 = al_cons(['v-sub', s4, 5, 0, 2], _Th69),
    _Th71 = xa_r5a_vp8_smul16(6, 1, 25, _Th70),
    _Th72 = xa_r5a_vp8_smul16(7, 3, 24, _Th71),
    _Th73 = al_cons(['v-add', s4, 7, 7, 3], _Th72),
    _Th74 = al_cons(['v-sub', s4, 6, 6, 7], _Th73),
    _Th75 = xa_r5a_vp8_smul16(7, 1, 24, _Th74),
    _Th76 = al_cons(['v-add', s4, 7, 7, 1], _Th75),
    _Th77 = xa_r5a_vp8_smul16(18, 3, 25, _Th76),
    _Th78 = al_cons(['v-add', s4, 7, 7, 18], _Th77),
    _Th79 = al_cons(['v-add', s4, 0, 4, 7], _Th78),
    _Th80 = al_cons(['v-sshr', s4, 0, 0, 3], _Th79),
    _Th81 = al_cons(['v-add', s4, 1, 5, 6], _Th80),
    _Th82 = al_cons(['v-sshr', s4, 1, 1, 3], _Th81),
    _Th83 = al_cons(['v-sub', s4, 2, 5, 6], _Th82),
    _Th84 = al_cons(['v-sshr', s4, 2, 2, 3], _Th83),
    _Th85 = al_cons(['v-sub', s4, 3, 4, 7], _Th84),
    _Th86 = al_cons(['v-sshr', s4, 3, 3, 3], _Th85),
    _Th87 = xa_r5a_vp8_trn4(_Th86),
    _Th88 = al_cons(xa_r4a_r2(241256448, 0, 0), _Th87),
    _Th89 = al_cons(xa_r4a_r2(1314998272, 0, 1), _Th88),
    _Th90 = al_cons(xa_r4a_r2(241256448, 2, 2), _Th89),
    _Th91 = al_cons(xa_r4a_r2(1314998272, 2, 3), _Th90),
    _Th92 = al_cons(['mov-rr', 5, 1], _Th91),
    _Th93 = al_cons(['ldr-w', 6, 5, 0], _Th92),
    _Th94 = al_cons(['add-r', 5, 5, 2], _Th93),
    _Th95 = al_cons(['ldr-w', 7, 5, 0], _Th94),
    _Th96 = al_cons(['orr-r-lsl', 6, 6, 7, 32], _Th95),
    _Th97 = al_cons(['add-r', 5, 5, 2], _Th96),
    _Th98 = al_cons(['ldr-w', 7, 5, 0], _Th97),
    _Th99 = al_cons(['add-r', 5, 5, 2], _Th98),
    _Th100 = al_cons(['ldr-w', 8, 5, 0], _Th99),
    _Th101 = al_cons(['orr-r-lsl', 7, 7, 8, 32], _Th100),
    _Th102 = al_cons(xa_r4a_r2(2657550336, 4, 6), _Th101),
    _Th103 = al_cons(xa_r4a_r2(1310202880, 4, 7), _Th102),
    _Th104 = al_cons(xa_r4a_r2(1862837248, 5, 4), _Th103),
    _Th105 = al_cons(xa_r4a_r2(789095424, 4, 4), _Th104),
    _Th106 = al_cons(xa_r4a_r3(1314917376, 4, 4, 0), _Th105),
    _Th107 = al_cons(xa_r4a_r3(1314917376, 5, 5, 2), _Th106),
    _Th108 = al_cons(xa_r4a_r2(773924864, 4, 4), _Th107),
    _Th109 = al_cons(xa_r4a_r2(1847666688, 4, 5), _Th108),
    _Th110 = al_cons(['v-umov-d', 6, 4, 0], _Th109),
    _Th111 = al_cons(['v-umov-d', 7, 4, 1], _Th110),
    _Th112 = al_cons(['str-w', 6, 1, 0], _Th111),
    _Th113 = al_cons([ubfm, 6, 6, 32, 63], _Th112),
    _Th114 = al_cons(['add-r', 1, 1, 2], _Th113),
    _Th115 = al_cons(['str-w', 6, 1, 0], _Th114),
    _Th116 = al_cons(['add-r', 1, 1, 2], _Th115),
    _Th117 = al_cons(['str-w', 7, 1, 0], _Th116),
    _Th118 = al_cons([ubfm, 7, 7, 32, 63], _Th117),
    _Th119 = al_cons(['add-r', 1, 1, 2], _Th118),
    _Th120 = al_cons(['str-w', 7, 1, 0], _Th119),
    al_cons([ret], _Th120).

%% Emit exact RFC 6386 16x16 & 8x8 VP8 intra predictor `.Lr5a_psq(x0=mode, x1=dst, x2=stride, x3=sz, x4=has_top, x5=has_left)`.
%% Vectorized ARMv8.0 NEON DC top sum (`uaddlv`), 16B/8B fill/V/H stores, and branchless NEON `TM_PRED`!
% local
xa_r5a_vp8_pred_sq(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_psq"], _Th1),
    _Th3 = al_cons([cbnz, 0, ".Lr5a_ps_nv"], _Th2),
    _Th4 = al_cons(['orr-r', 6, 4, 5], _Th3),
    _Th5 = al_cons([cbnz, 6, ".Lr5a_ps_dcs"], _Th4),
    _Th6 = al_cons([movz, 0, 128, 0], _Th5),
    _Th7 = al_cons([b, ".Lr5a_ps_fill"], _Th6),
    _Th8 = al_cons([lbl, ".Lr5a_ps_dcs"], _Th7),
    _Th9 = al_cons([movz, 0, 0, 0], _Th8),
    _Th10 = al_cons([cbz, 4, ".Lr5a_ps_dcl"], _Th9),
    _Th11 = al_cons(['sub-r', 6, 1, 2], _Th10),
    _Th12 = al_cons(['cmp-i', 3, 16], _Th11),
    _Th13 = al_cons([bcond, "ne", ".Lr5a_ps_dct8"], _Th12),
    _Th14 = al_cons(['ldr-q', 0, 6, 0], _Th13),
    _Th15 = al_cons(xa_r4a_r2(1848653824, 0, 0), _Th14),
    _Th16 = al_cons(['v-umov-h', 0, 0, 0], _Th15),
    _Th17 = al_cons([b, ".Lr5a_ps_dcl"], _Th16),
    _Th18 = al_cons([lbl, ".Lr5a_ps_dct8"], _Th17),
    _Th19 = al_cons(['ldr-d', 0, 6, 0], _Th18),
    _Th20 = al_cons(xa_r4a_r2(774912000, 0, 0), _Th19),
    _Th21 = al_cons(['v-umov-h', 0, 0, 0], _Th20),
    _Th22 = al_cons([lbl, ".Lr5a_ps_dcl"], _Th21),
    _Th23 = al_cons([cbz, 5, ".Lr5a_ps_dcd"], _Th22),
    _Th24 = al_cons(['sub-i', 6, 1, 1], _Th23),
    _Th25 = al_cons(['mov-rr', 7, 3], _Th24),
    _Th26 = al_cons([lbl, ".Lr5a_ps_dclp"], _Th25),
    _Th27 = al_cons(['ldr-b', 8, 6, 0], _Th26),
    _Th28 = al_cons(['add-r', 0, 0, 8], _Th27),
    _Th29 = al_cons(['add-r', 6, 6, 2], _Th28),
    _Th30 = al_cons(['sub-i', 7, 7, 1], _Th29),
    _Th31 = al_cons([cbnz, 7, ".Lr5a_ps_dclp"], _Th30),
    _Th32 = al_cons([lbl, ".Lr5a_ps_dcd"], _Th31),
    _Th33 = al_cons(['and-r', 6, 4, 5], _Th32),
    _Th34 = al_cons([cbz, 6, ".Lr5a_ps_dco"], _Th33),
    _Th35 = al_cons(['add-r', 0, 0, 3], _Th34),
    _Th36 = al_cons([movz, 6, 4, 0], _Th35),
    _Th37 = al_cons(['cmp-i', 3, 16], _Th36),
    _Th38 = al_cons([bcond, "ne", ".Lr5a_ps_sh"], _Th37),
    _Th39 = al_cons([movz, 6, 5, 0], _Th38),
    _Th40 = al_cons([b, ".Lr5a_ps_sh"], _Th39),
    _Th41 = al_cons([lbl, ".Lr5a_ps_dco"], _Th40),
    _Th42 = al_cons([ubfm, 7, 3, 1, 63], _Th41),
    _Th43 = al_cons(['add-r', 0, 0, 7], _Th42),
    _Th44 = al_cons([movz, 6, 3, 0], _Th43),
    _Th45 = al_cons(['cmp-i', 3, 16], _Th44),
    _Th46 = al_cons([bcond, "ne", ".Lr5a_ps_sh"], _Th45),
    _Th47 = al_cons([movz, 6, 4, 0], _Th46),
    _Th48 = al_cons([lbl, ".Lr5a_ps_sh"], _Th47),
    _Th49 = al_cons([lsrv, 0, 0, 6], _Th48),
    _Th50 = al_cons([lbl, ".Lr5a_ps_fill"], _Th49),
    _Th51 = al_cons(['v-dup-gpr', b16, 0, 0], _Th50),
    _Th52 = al_cons(['mov-rr', 6, 1], _Th51),
    _Th53 = al_cons(['mov-rr', 7, 3], _Th52),
    _Th54 = al_cons(['cmp-i', 3, 16], _Th53),
    _Th55 = al_cons([bcond, "ne", ".Lr5a_ps_f8"], _Th54),
    _Th56 = al_cons([lbl, ".Lr5a_ps_f16"], _Th55),
    _Th57 = al_cons(['str-q', 0, 6, 0], _Th56),
    _Th58 = al_cons(['add-r', 6, 6, 2], _Th57),
    _Th59 = al_cons(['sub-i', 7, 7, 1], _Th58),
    _Th60 = al_cons([cbnz, 7, ".Lr5a_ps_f16"], _Th59),
    _Th61 = al_cons([ret], _Th60),
    _Th62 = al_cons([lbl, ".Lr5a_ps_f8"], _Th61),
    _Th63 = al_cons(['str-d', 0, 6, 0], _Th62),
    _Th64 = al_cons(['add-r', 6, 6, 2], _Th63),
    _Th65 = al_cons(['sub-i', 7, 7, 1], _Th64),
    _Th66 = al_cons([cbnz, 7, ".Lr5a_ps_f8"], _Th65),
    _Th67 = al_cons([ret], _Th66),
    _Th68 = al_cons([lbl, ".Lr5a_ps_nv"], _Th67),
    _Th69 = al_cons(['cmp-i', 0, 2], _Th68),
    _Th70 = al_cons([bcond, "ne", ".Lr5a_ps_nh"], _Th69),
    _Th71 = al_cons([cbnz, 4, ".Lr5a_ps_vt"], _Th70),
    _Th72 = al_cons([movz, 0, 127, 0], _Th71),
    _Th73 = al_cons([b, ".Lr5a_ps_fill"], _Th72),
    _Th74 = al_cons([lbl, ".Lr5a_ps_vt"], _Th73),
    _Th75 = al_cons(['sub-r', 8, 1, 2], _Th74),
    _Th76 = al_cons(['mov-rr', 6, 1], _Th75),
    _Th77 = al_cons(['mov-rr', 7, 3], _Th76),
    _Th78 = al_cons(['cmp-i', 3, 16], _Th77),
    _Th79 = al_cons([bcond, "ne", ".Lr5a_ps_v8"], _Th78),
    _Th80 = al_cons(['ldr-q', 0, 8, 0], _Th79),
    _Th81 = al_cons([lbl, ".Lr5a_ps_v16"], _Th80),
    _Th82 = al_cons(['str-q', 0, 6, 0], _Th81),
    _Th83 = al_cons(['add-r', 6, 6, 2], _Th82),
    _Th84 = al_cons(['sub-i', 7, 7, 1], _Th83),
    _Th85 = al_cons([cbnz, 7, ".Lr5a_ps_v16"], _Th84),
    _Th86 = al_cons([ret], _Th85),
    _Th87 = al_cons([lbl, ".Lr5a_ps_v8"], _Th86),
    _Th88 = al_cons(['ldr-d', 0, 8, 0], _Th87),
    _Th89 = al_cons([lbl, ".Lr5a_ps_v8l"], _Th88),
    _Th90 = al_cons(['str-d', 0, 6, 0], _Th89),
    _Th91 = al_cons(['add-r', 6, 6, 2], _Th90),
    _Th92 = al_cons(['sub-i', 7, 7, 1], _Th91),
    _Th93 = al_cons([cbnz, 7, ".Lr5a_ps_v8l"], _Th92),
    _Th94 = al_cons([ret], _Th93),
    _Th95 = al_cons([lbl, ".Lr5a_ps_nh"], _Th94),
    _Th96 = al_cons(['cmp-i', 0, 3], _Th95),
    _Th97 = al_cons([bcond, "ne", ".Lr5a_ps_tm"], _Th96),
    _Th98 = al_cons([cbnz, 5, ".Lr5a_ps_hl"], _Th97),
    _Th99 = al_cons([movz, 0, 129, 0], _Th98),
    _Th100 = al_cons([b, ".Lr5a_ps_fill"], _Th99),
    _Th101 = al_cons([lbl, ".Lr5a_ps_hl"], _Th100),
    _Th102 = al_cons(['mov-rr', 6, 1], _Th101),
    _Th103 = al_cons(['mov-rr', 7, 3], _Th102),
    _Th104 = al_cons(['cmp-i', 3, 16], _Th103),
    _Th105 = al_cons([bcond, "ne", ".Lr5a_ps_h8"], _Th104),
    _Th106 = al_cons([lbl, ".Lr5a_ps_h16"], _Th105),
    _Th107 = al_cons(['sub-i', 8, 6, 1], _Th106),
    _Th108 = al_cons(['ldr-b', 0, 8, 0], _Th107),
    _Th109 = al_cons(['v-dup-gpr', b16, 0, 0], _Th108),
    _Th110 = al_cons(['str-q', 0, 6, 0], _Th109),
    _Th111 = al_cons(['add-r', 6, 6, 2], _Th110),
    _Th112 = al_cons(['sub-i', 7, 7, 1], _Th111),
    _Th113 = al_cons([cbnz, 7, ".Lr5a_ps_h16"], _Th112),
    _Th114 = al_cons([ret], _Th113),
    _Th115 = al_cons([lbl, ".Lr5a_ps_h8"], _Th114),
    _Th116 = al_cons(['sub-i', 8, 6, 1], _Th115),
    _Th117 = al_cons(['ldr-b', 0, 8, 0], _Th116),
    _Th118 = al_cons(['v-dup-gpr', b16, 0, 0], _Th117),
    _Th119 = al_cons(['str-d', 0, 6, 0], _Th118),
    _Th120 = al_cons(['add-r', 6, 6, 2], _Th119),
    _Th121 = al_cons(['sub-i', 7, 7, 1], _Th120),
    _Th122 = al_cons([cbnz, 7, ".Lr5a_ps_h8"], _Th121),
    _Th123 = al_cons([ret], _Th122),
    _Th124 = al_cons([lbl, ".Lr5a_ps_tm"], _Th123),
    _Th125 = al_cons([movz, 9, 127, 0], _Th124),
    _Th126 = al_cons([cbz, 4, ".Lr5a_ps_tmnt"], _Th125),
    _Th127 = al_cons(['sub-r', 10, 1, 2], _Th126),
    _Th128 = al_cons([movz, 9, 129, 0], _Th127),
    _Th129 = al_cons([cbz, 5, ".Lr5a_ps_tmtld"], _Th128),
    _Th130 = al_cons(['sub-i', 8, 10, 1], _Th129),
    _Th131 = al_cons(['ldr-b', 9, 8, 0], _Th130),
    _Th132 = al_cons([lbl, ".Lr5a_ps_tmtld"], _Th131),
    _Th133 = al_cons(['cmp-i', 3, 16], _Th132),
    _Th134 = al_cons([bcond, "ne", ".Lr5a_ps_tmt8"], _Th133),
    _Th135 = al_cons(['ldr-q', 0, 10, 0], _Th134),
    _Th136 = al_cons(xa_r4a_r2(1862837248, 1, 0), _Th135),
    _Th137 = al_cons(xa_r4a_r2(789095424, 0, 0), _Th136),
    _Th138 = al_cons([b, ".Lr5a_ps_tmgo"], _Th137),
    _Th139 = al_cons([lbl, ".Lr5a_ps_tmt8"], _Th138),
    _Th140 = al_cons(['ldr-d', 0, 10, 0], _Th139),
    _Th141 = al_cons(xa_r4a_r2(789095424, 0, 0), _Th140),
    _Th142 = al_cons([b, ".Lr5a_ps_tmgo"], _Th141),
    _Th143 = al_cons([lbl, ".Lr5a_ps_tmnt"], _Th142),
    _Th144 = al_cons(['v-dup-gpr', h8, 0, 9], _Th143),
    _Th145 = al_cons(['v-mov', 1, 0], _Th144),
    _Th146 = al_cons([lbl, ".Lr5a_ps_tmgo"], _Th145),
    _Th147 = al_cons(['v-dup-gpr', h8, 2, 9], _Th146),
    _Th148 = al_cons(['v-sub', h8, 0, 0, 2], _Th147),
    _Th149 = al_cons(['mov-rr', 6, 1], _Th148),
    _Th150 = al_cons(['mov-rr', 7, 3], _Th149),
    _Th151 = al_cons(['cmp-i', 3, 16], _Th150),
    _Th152 = al_cons([bcond, "ne", ".Lr5a_ps_tm8"], _Th151),
    _Th153 = al_cons(['v-sub', h8, 1, 1, 2], _Th152),
    _Th154 = al_cons([cbz, 5, ".Lr5a_ps_tm16nl"], _Th153),
    _Th155 = al_cons([lbl, ".Lr5a_ps_tm16"], _Th154),
    _Th156 = al_cons(['sub-i', 8, 6, 1], _Th155),
    _Th157 = al_cons(['ldr-b', 11, 8, 0], _Th156),
    _Th158 = al_cons(['v-dup-gpr', h8, 3, 11], _Th157),
    _Th159 = al_cons(['v-add', h8, 4, 0, 3], _Th158),
    _Th160 = al_cons(['v-add', h8, 5, 1, 3], _Th159),
    _Th161 = al_cons(xa_r4a_r2(773924864, 4, 4), _Th160),
    _Th162 = al_cons(xa_r4a_r2(1847666688, 4, 5), _Th161),
    _Th163 = al_cons(['str-q', 4, 6, 0], _Th162),
    _Th164 = al_cons(['add-r', 6, 6, 2], _Th163),
    _Th165 = al_cons(['sub-i', 7, 7, 1], _Th164),
    _Th166 = al_cons([cbnz, 7, ".Lr5a_ps_tm16"], _Th165),
    _Th167 = al_cons([ret], _Th166),
    _Th168 = al_cons([lbl, ".Lr5a_ps_tm16nl"], _Th167),
    _Th169 = al_cons([movz, 11, 129, 0], _Th168),
    _Th170 = al_cons(['v-dup-gpr', h8, 3, 11], _Th169),
    _Th171 = al_cons(['v-add', h8, 4, 0, 3], _Th170),
    _Th172 = al_cons(['v-add', h8, 5, 1, 3], _Th171),
    _Th173 = al_cons(xa_r4a_r2(773924864, 4, 4), _Th172),
    _Th174 = al_cons(xa_r4a_r2(1847666688, 4, 5), _Th173),
    _Th175 = al_cons([lbl, ".Lr5a_ps_tm16f"], _Th174),
    _Th176 = al_cons(['str-q', 4, 6, 0], _Th175),
    _Th177 = al_cons(['add-r', 6, 6, 2], _Th176),
    _Th178 = al_cons(['sub-i', 7, 7, 1], _Th177),
    _Th179 = al_cons([cbnz, 7, ".Lr5a_ps_tm16f"], _Th178),
    _Th180 = al_cons([ret], _Th179),
    _Th181 = al_cons([lbl, ".Lr5a_ps_tm8"], _Th180),
    _Th182 = al_cons([cbz, 5, ".Lr5a_ps_tm8nl"], _Th181),
    _Th183 = al_cons([lbl, ".Lr5a_ps_tm8l"], _Th182),
    _Th184 = al_cons(['sub-i', 8, 6, 1], _Th183),
    _Th185 = al_cons(['ldr-b', 11, 8, 0], _Th184),
    _Th186 = al_cons(['v-dup-gpr', h8, 3, 11], _Th185),
    _Th187 = al_cons(['v-add', h8, 4, 0, 3], _Th186),
    _Th188 = al_cons(xa_r4a_r2(773924864, 4, 4), _Th187),
    _Th189 = al_cons(['str-d', 4, 6, 0], _Th188),
    _Th190 = al_cons(['add-r', 6, 6, 2], _Th189),
    _Th191 = al_cons(['sub-i', 7, 7, 1], _Th190),
    _Th192 = al_cons([cbnz, 7, ".Lr5a_ps_tm8l"], _Th191),
    _Th193 = al_cons([ret], _Th192),
    _Th194 = al_cons([lbl, ".Lr5a_ps_tm8nl"], _Th193),
    _Th195 = al_cons([movz, 11, 129, 0], _Th194),
    _Th196 = al_cons(['v-dup-gpr', h8, 3, 11], _Th195),
    _Th197 = al_cons(['v-add', h8, 4, 0, 3], _Th196),
    _Th198 = al_cons(xa_r4a_r2(773924864, 4, 4), _Th197),
    _Th199 = al_cons([lbl, ".Lr5a_ps_tm8f"], _Th198),
    _Th200 = al_cons(['str-d', 4, 6, 0], _Th199),
    _Th201 = al_cons(['add-r', 6, 6, 2], _Th200),
    _Th202 = al_cons(['sub-i', 7, 7, 1], _Th201),
    _Th203 = al_cons([cbnz, 7, ".Lr5a_ps_tm8f"], _Th202),
    al_cons([ret], _Th203).

%% Helper: store 4x4 u32 rows to [x1] stride x2 (splat=t: 4x w4; splat=nil: lo/hi w6 then lo/hi w7).
% local
xa_r5a_st4x4(SplatP, Acc) ->
    case al_truthy(SplatP) of
        true ->
            _Th1 = Acc,
            _Th2 = al_cons(['str-w', 4, 1, 0], _Th1),
            _Th3 = al_cons(['add-r', 1, 1, 2], _Th2),
            _Th4 = al_cons(['str-w', 4, 1, 0], _Th3),
            _Th5 = al_cons(['add-r', 1, 1, 2], _Th4),
            _Th6 = al_cons(['str-w', 4, 1, 0], _Th5),
            _Th7 = al_cons(['add-r', 1, 1, 2], _Th6),
            al_cons(['str-w', 4, 1, 0], _Th7);
        false ->
            _Th1_1 = Acc,
            _Th2_1 = al_cons(['str-w', 6, 1, 0], _Th1_1),
            _Th3_1 = al_cons([ubfm, 6, 6, 32, 63], _Th2_1),
            _Th4_1 = al_cons(['add-r', 1, 1, 2], _Th3_1),
            _Th5_1 = al_cons(['str-w', 6, 1, 0], _Th4_1),
            _Th6_1 = al_cons(['add-r', 1, 1, 2], _Th5_1),
            _Th7_1 = al_cons(['str-w', 7, 1, 0], _Th6_1),
            _Th8 = al_cons([ubfm, 7, 7, 32, 63], _Th7_1),
            _Th9 = al_cons(['add-r', 1, 1, 2], _Th8),
            al_cons(['str-w', 7, 1, 0], _Th9)
    end.

%% Emit branchless NEON 4x4 TrueMotion core (`w4=[L0..L3]`, `w5=[T0..T3]`, `x6=A` -> store 4x4 to `[x1]`, stride `x2`).
% local
xa_r5a_vp8_tm4(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(['fmov-sx', 0, 5], _Th1),
    _Th3 = al_cons(xa_r4a_r2(789095424, 0, 0), _Th2),
    _Th4 = al_cons(['v-dup-gpr', h8, 2, 6], _Th3),
    _Th5 = al_cons(['v-sub', h8, 0, 0, 2], _Th4),
    _Th6 = al_cons(xa_r4a_r2(1309148160, 0, 0), _Th5),
    _Th7 = al_cons(['fmov-sx', 1, 4], _Th6),
    _Th8 = al_cons(xa_r4a_r2(789095424, 1, 1), _Th7),
    _Th9 = al_cons(xa_r4a_r3(1312831488, 1, 1, 1), _Th8),
    _Th10 = al_cons(xa_r4a_r3(1312831488, 2, 1, 1), _Th9),
    _Th11 = al_cons(xa_r4a_r3(1312847872, 3, 1, 1), _Th10),
    _Th12 = al_cons(['v-add', h8, 2, 2, 0], _Th11),
    _Th13 = al_cons(['v-add', h8, 3, 3, 0], _Th12),
    _Th14 = al_cons(xa_r4a_r2(773924864, 2, 2), _Th13),
    _Th15 = al_cons(xa_r4a_r2(1847666688, 2, 3), _Th14),
    _Th16 = al_cons(['v-umov-d', 6, 2, 0], _Th15),
    _Th17 = al_cons(['v-umov-d', 7, 2, 1], _Th16),
    xa_r5a_st4x4(nil, _Th17).

%% Emit exact RFC 6386 4x4 VP8 intra predictor `.Lr5a_p4(x0=mode, x1=dst, x2=stride, x3=flags)` part A: frameless B_DC/B_TM + border!
% local
xa_r5a_vp8_pred4x4_a(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_p4"], _Th1),
    _Th3 = al_cons(['cmp-i', 0, 1], _Th2),
    _Th4 = al_cons([bcond, "hi", ".Lr5a_p4_slow"], _Th3),
    _Th5 = al_cons([ubfm, 4, 3, 0, 1], _Th4),
    _Th6 = al_cons(['cmp-i', 4, 3], _Th5),
    _Th7 = al_cons([bcond, "ne", ".Lr5a_p4_slow"], _Th6),
    _Th8 = al_cons(['sub-r', 5, 1, 2], _Th7),
    _Th9 = al_cons(['sub-i', 7, 1, 1], _Th8),
    _Th10 = al_cons(['ldr-b', 4, 7, 0], _Th9),
    _Th11 = al_cons(['add-r', 7, 7, 2], _Th10),
    _Th12 = al_cons(['ldr-b', 8, 7, 0], _Th11),
    _Th13 = al_cons(['orr-r-lsl', 4, 4, 8, 8], _Th12),
    _Th14 = al_cons(['add-r', 7, 7, 2], _Th13),
    _Th15 = al_cons(['ldr-b', 8, 7, 0], _Th14),
    _Th16 = al_cons(['orr-r-lsl', 4, 4, 8, 16], _Th15),
    _Th17 = al_cons(['add-r', 7, 7, 2], _Th16),
    _Th18 = al_cons(['ldr-b', 8, 7, 0], _Th17),
    _Th19 = al_cons(['orr-r-lsl', 4, 4, 8, 24], _Th18),
    _Th20 = al_cons([cbnz, 0, ".Lr5a_p4_ftm"], _Th19),
    _Th21 = al_cons(['ldr-w', 5, 5, 0], _Th20),
    _Th22 = al_cons(['orr-r-lsl', 4, 4, 5, 32], _Th21),
    _Th23 = al_cons(xa_r4a_r2(2657550336, 0, 4), _Th22),
    _Th24 = al_cons(xa_r4a_r2(774912000, 0, 0), _Th23),
    _Th25 = al_cons(['v-umov-h', 4, 0, 0], _Th24),
    _Th26 = al_cons(['add-i', 4, 4, 4], _Th25),
    _Th27 = al_cons([ubfm, 4, 4, 3, 63], _Th26),
    _Th28 = al_cons(['orr-r-lsl', 4, 4, 4, 8], _Th27),
    _Th29 = al_cons(['orr-r-lsl', 4, 4, 4, 16], _Th28),
    _Th30 = xa_r5a_st4x4(true, _Th29),
    _Th31 = al_cons([ret], _Th30),
    _Th32 = al_cons([lbl, ".Lr5a_p4_ftm"], _Th31),
    _Th33 = al_cons(['sub-i', 6, 5, 1], _Th32),
    _Th34 = al_cons(['ldr-b', 6, 6, 0], _Th33),
    _Th35 = al_cons(['ldr-w', 5, 5, 0], _Th34),
    _Th36 = xa_r5a_vp8_tm4(_Th35),
    _Th37 = al_cons([ret], _Th36),
    _Th38 = al_cons([lbl, ".Lr5a_p4_slow"], _Th37),
    _Th39 = al_cons(['sub-i', 31, 31, 32], _Th38),
    _Th40 = al_cons([ubfm, 4, 3, 1, 1], _Th39),
    _Th41 = al_cons([cbnz, 4, ".Lr5a_p4_hl"], _Th40),
    _Th42 = al_cons([movz, 4, 33153, 0], _Th41),
    _Th43 = al_cons(['orr-r-lsl', 4, 4, 4, 16], _Th42),
    _Th44 = al_cons(['str-w', 4, 31, 0], _Th43),
    _Th45 = al_cons([b, ".Lr5a_p4_td"], _Th44),
    _Th46 = al_cons([lbl, ".Lr5a_p4_hl"], _Th45),
    _Th47 = al_cons(['sub-i', 5, 1, 1], _Th46),
    _Th48 = al_cons(['ldr-b', 6, 5, 0], _Th47),
    _Th49 = al_cons(['str-b', 6, 31, 3], _Th48),
    _Th50 = al_cons(['add-r', 5, 5, 2], _Th49),
    _Th51 = al_cons(['ldr-b', 6, 5, 0], _Th50),
    _Th52 = al_cons(['str-b', 6, 31, 2], _Th51),
    _Th53 = al_cons(['add-r', 5, 5, 2], _Th52),
    _Th54 = al_cons(['ldr-b', 6, 5, 0], _Th53),
    _Th55 = al_cons(['str-b', 6, 31, 1], _Th54),
    _Th56 = al_cons(['add-r', 5, 5, 2], _Th55),
    _Th57 = al_cons(['ldr-b', 6, 5, 0], _Th56),
    _Th58 = al_cons(['str-b', 6, 31, 0], _Th57),
    _Th59 = al_cons([lbl, ".Lr5a_p4_td"], _Th58),
    _Th60 = al_cons([ubfm, 4, 3, 0, 0], _Th59),
    _Th61 = al_cons([cbnz, 4, ".Lr5a_p4_ht"], _Th60),
    _Th62 = al_cons([movz, 4, 127, 0], _Th61),
    _Th63 = al_cons(['str-b', 4, 31, 4], _Th62),
    _Th64 = al_cons(['orr-r-lsl', 4, 4, 4, 8], _Th63),
    _Th65 = al_cons(['orr-r-lsl', 4, 4, 4, 16], _Th64),
    _Th66 = al_cons(['stur-w', 4, 31, 5], _Th65),
    _Th67 = al_cons(['stur-w', 4, 31, 9], _Th66),
    _Th68 = al_cons([b, ".Lr5a_p4_go"], _Th67),
    _Th69 = al_cons([lbl, ".Lr5a_p4_ht"], _Th68),
    _Th70 = al_cons(['sub-r', 5, 1, 2], _Th69),
    _Th71 = al_cons(['ldr-w', 6, 5, 0], _Th70),
    _Th72 = al_cons(['stur-w', 6, 31, 5], _Th71),
    _Th73 = al_cons([movz, 6, 129, 0], _Th72),
    _Th74 = al_cons([ubfm, 4, 3, 1, 1], _Th73),
    _Th75 = al_cons([cbz, 4, ".Lr5a_p4_ast"], _Th74),
    _Th76 = al_cons(['sub-i', 7, 5, 1], _Th75),
    _Th77 = al_cons(['ldr-b', 6, 7, 0], _Th76),
    _Th78 = al_cons([lbl, ".Lr5a_p4_ast"], _Th77),
    _Th79 = al_cons(['str-b', 6, 31, 4], _Th78),
    _Th80 = al_cons([ubfm, 4, 3, 2, 2], _Th79),
    _Th81 = al_cons([cbnz, 4, ".Lr5a_p4_tr0"], _Th80),
    _Th82 = al_cons([ubfm, 4, 3, 3, 3], _Th81),
    _Th83 = al_cons([cbnz, 4, ".Lr5a_p4_tr1"], _Th82),
    _Th84 = al_cons([movz, 6, 127, 0], _Th83),
    _Th85 = al_cons(['orr-r-lsl', 6, 6, 6, 8], _Th84),
    _Th86 = al_cons(['orr-r-lsl', 6, 6, 6, 16], _Th85),
    _Th87 = al_cons(['stur-w', 6, 31, 9], _Th86),
    _Th88 = al_cons([b, ".Lr5a_p4_go"], _Th87),
    _Th89 = al_cons([lbl, ".Lr5a_p4_tr1"], _Th88),
    _Th90 = al_cons([ubfm, 6, 3, 5, 6], _Th89),
    _Th91 = al_cons([ubfm, 6, 6, 62, 61], _Th90),
    _Th92 = al_cons([mul, 6, 6, 2], _Th91),
    _Th93 = al_cons(['sub-r', 5, 5, 6], _Th92),
    _Th94 = al_cons([ubfm, 4, 3, 4, 4], _Th93),
    _Th95 = al_cons([cbnz, 4, ".Lr5a_p4_tr0"], _Th94),
    _Th96 = al_cons(['ldr-b', 6, 5, 3], _Th95),
    _Th97 = al_cons(['orr-r-lsl', 6, 6, 6, 8], _Th96),
    _Th98 = al_cons(['orr-r-lsl', 6, 6, 6, 16], _Th97),
    _Th99 = al_cons(['stur-w', 6, 31, 9], _Th98),
    _Th100 = al_cons([b, ".Lr5a_p4_go"], _Th99),
    _Th101 = al_cons([lbl, ".Lr5a_p4_tr0"], _Th100),
    _Th102 = al_cons(['ldr-w', 6, 5, 4], _Th101),
    _Th103 = al_cons(['stur-w', 6, 31, 9], _Th102),
    _Th104 = al_cons([lbl, ".Lr5a_p4_go"], _Th103),
    _Th105 = al_cons([cbnz, 0, ".Lr5a_p4_m1"], _Th104),
    _Th106 = al_cons(['ldr-w', 4, 31, 0], _Th105),
    _Th107 = al_cons(['ldur-w', 5, 31, 5], _Th106),
    _Th108 = al_cons(['orr-r-lsl', 4, 4, 5, 32], _Th107),
    _Th109 = al_cons(xa_r4a_r2(2657550336, 0, 4), _Th108),
    _Th110 = al_cons(xa_r4a_r2(774912000, 0, 0), _Th109),
    _Th111 = al_cons(['v-umov-h', 4, 0, 0], _Th110),
    _Th112 = al_cons(['add-i', 4, 4, 4], _Th111),
    _Th113 = al_cons([ubfm, 4, 4, 3, 63], _Th112),
    _Th114 = al_cons(['orr-r-lsl', 4, 4, 4, 8], _Th113),
    _Th115 = al_cons(['orr-r-lsl', 4, 4, 4, 16], _Th114),
    _Th116 = xa_r5a_st4x4(true, _Th115),
    _Th117 = al_cons([b, ".Lr5a_p4_dn"], _Th116),
    _Th118 = al_cons([lbl, ".Lr5a_p4_m1"], _Th117),
    _Th119 = al_cons(['cmp-i', 0, 1], _Th118),
    _Th120 = al_cons([bcond, "ne", ".Lr5a_p4_m2"], _Th119),
    _Th121 = al_cons(['ldr-w', 4, 31, 0], _Th120),
    _Th122 = al_cons(xa_r4a_r2(1522534400, 4, 4), _Th121),
    _Th123 = al_cons(['ldur-w', 5, 31, 5], _Th122),
    _Th124 = al_cons(['ldr-b', 6, 31, 4], _Th123),
    _Th125 = xa_r5a_vp8_tm4(_Th124),
    al_cons([b, ".Lr5a_p4_dn"], _Th125).

%% Emit exact RFC 6386 4x4 VP8 intra predictor `.Lr5a_p4` part B: 100% BRANCHLESS ARMv8.0 NEON urhadd + tbl for ALL 8 modes 2..9!
%% Uses only caller-saved v0..v5; replaces 130 lines of scalar GPR loops with 11 NEON ops + 128B inline tbl mask table!
% local
xa_r5a_vp8_pred4x4_b(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_p4_m2"], _Th1),
    _Th3 = al_cons(['ldr-x', 6, 31, 0], _Th2),
    _Th4 = al_cons(['ldr-x', 7, 31, 8], _Th3),
    _Th5 = al_cons(['ldr-b', 8, 31, 12], _Th4),
    _Th6 = al_cons([ubfm, 10, 6, 0, 7], _Th5),
    _Th7 = al_cons(['orr-r-lsl', 10, 10, 6, 8], _Th6),
    _Th8 = al_cons([ubfm, 11, 6, 56, 63], _Th7),
    _Th9 = al_cons(['orr-r-lsl', 11, 11, 7, 8], _Th8),
    _Th10 = al_cons([ubfm, 11, 11, 0, 47], _Th9),
    _Th11 = al_cons(['orr-r-lsl', 11, 11, 8, 48], _Th10),
    _Th12 = al_cons(['raw-u32', 2657550656], _Th11),
    _Th13 = al_cons(['raw-u32', 1310203232], _Th12),
    _Th14 = al_cons(['raw-u32', 1845495809], _Th13),
    _Th15 = al_cons(['raw-u32', 1845497858], _Th14),
    _Th16 = al_cons(['raw-u32', 1847661572], _Th15),
    _Th17 = al_cons(['raw-u32', 1847729155], _Th16),
    _Th18 = al_cons(['raw-u32', 1325458469], _Th17),
    _Th19 = al_cons(['raw-u32', 1311054947], _Th18),
    _Th20 = al_cons(['raw-u32', 1847727106], _Th19),
    _Th21 = al_cons(['raw-u32', 1847821378], _Th20),
    _Th22 = al_cons(['raw-u32', 1847661637], _Th21),
    _Th23 = al_cons([movz, 4, 9, 0], _Th22),
    _Th24 = al_cons(['cmp-i', 0, 9], _Th23),
    _Th25 = al_cons([csel, 0, 4, 0, "hi"], _Th24),
    _Th26 = al_cons(['raw-u32', 268436038], _Th25),
    _Th27 = al_cons(['sub-i', 4, 0, 2], _Th26),
    _Th28 = al_cons(['add-r-lsl', 6, 6, 4, 4], _Th27),
    _Th29 = al_cons(['ldr-q', 3, 6, 0], _Th28),
    _Th30 = al_cons(['raw-u32', 1308827776], _Th29),
    _Th31 = al_cons(['raw-u32', 1309162502], _Th30),
    _Th32 = al_cons(['raw-u32', 1310211079], _Th31),
    _Th33 = xa_r5a_st4x4(nil, _Th32),
    _Th34 = al_cons([lbl, ".Lr5a_p4_dn"], _Th33),
    _Th35 = al_cons(['add-i', 31, 31, 32], _Th34),
    _Th36 = al_cons([ret], _Th35),
    _Th37 = al_cons(['raw-u32', 404166165], _Th36),
    _Th38 = al_cons(['raw-u32', 404166165], _Th37),
    _Th39 = al_cons(['raw-u32', 404166165], _Th38),
    _Th40 = al_cons(['raw-u32', 404166165], _Th39),
    _Th41 = al_cons(['raw-u32', 320017171], _Th40),
    _Th42 = al_cons(['raw-u32', 303174162], _Th41),
    _Th43 = al_cons(['raw-u32', 286331153], _Th42),
    _Th44 = al_cons(['raw-u32', 269488144], _Th43),
    _Th45 = al_cons(['raw-u32', 387323156], _Th44),
    _Th46 = al_cons(['raw-u32', 370480147], _Th45),
    _Th47 = al_cons(['raw-u32', 353637138], _Th46),
    _Th48 = al_cons(['raw-u32', 336794129], _Th47),
    _Th49 = al_cons(['raw-u32', 134678021], _Th48),
    _Th50 = al_cons(['raw-u32', 387323156], _Th49),
    _Th51 = al_cons(['raw-u32', 117835027], _Th50),
    _Th52 = al_cons(['raw-u32', 370480146], _Th51),
    _Th53 = al_cons(['raw-u32', 421009174], _Th52),
    _Th54 = al_cons(['raw-u32', 437852183], _Th53),
    _Th55 = al_cons(['raw-u32', 454695192], _Th54),
    _Th56 = al_cons(['raw-u32', 471538201], _Th55),
    _Th57 = al_cons(['raw-u32', 151521030], _Th56),
    _Th58 = al_cons(['raw-u32', 421009174], _Th57),
    _Th59 = al_cons(['raw-u32', 436799495], _Th58),
    _Th60 = al_cons(['raw-u32', 454629399], _Th59),
    _Th61 = al_cons(['raw-u32', 370480132], _Th60),
    _Th62 = al_cons(['raw-u32', 335811331], _Th61),
    _Th63 = al_cons(['raw-u32', 318968322], _Th62),
    _Th64 = al_cons(['raw-u32', 302125313], _Th63),
    _Th65 = al_cons(['raw-u32', 285348355], _Th64),
    _Th66 = al_cons(['raw-u32', 268505346], _Th65),
    _Th67 = al_cons(['raw-u32', 4097], _Th66),
    al_cons(['raw-u32', 0], _Th67).

%% Emit zero-stack, zero-loop exact 32-bit NEON 4x4 WHT on [sp+160..191] -> y2_dc [sp+160..191] + nz check!
% local
xa_r5a_vp8_wht(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(['ldr-q', 0, 31, 160], _Th1),
    _Th3 = al_cons(['ldr-q', 2, 31, 176], _Th2),
    _Th4 = al_cons(xa_r4a_r2(1326490624, 1, 0), _Th3),
    _Th5 = al_cons(xa_r4a_r2(252748800, 0, 0), _Th4),
    _Th6 = al_cons(xa_r4a_r2(1326490624, 3, 2), _Th5),
    _Th7 = al_cons(xa_r4a_r2(252748800, 2, 2), _Th6),
    _Th8 = al_cons(['v-add', s4, 4, 0, 3], _Th7),
    _Th9 = al_cons(['v-sub', s4, 5, 0, 3], _Th8),
    _Th10 = al_cons(['v-add', s4, 6, 1, 2], _Th9),
    _Th11 = al_cons(['v-sub', s4, 7, 1, 2], _Th10),
    _Th12 = al_cons(['v-add', s4, 0, 4, 6], _Th11),
    _Th13 = al_cons(['v-add', s4, 1, 5, 7], _Th12),
    _Th14 = al_cons(['v-sub', s4, 2, 4, 6], _Th13),
    _Th15 = al_cons(['v-sub', s4, 3, 5, 7], _Th14),
    _Th16 = xa_r5a_vp8_trn4(_Th15),
    _Th17 = al_cons([movz, 6, 3, 0], _Th16),
    _Th18 = al_cons(['v-dup-gpr', s4, 4, 6], _Th17),
    _Th19 = al_cons(['v-add', s4, 0, 0, 4], _Th18),
    _Th20 = al_cons(['v-add', s4, 4, 0, 3], _Th19),
    _Th21 = al_cons(['v-sub', s4, 5, 0, 3], _Th20),
    _Th22 = al_cons(['v-add', s4, 6, 1, 2], _Th21),
    _Th23 = al_cons(['v-sub', s4, 7, 1, 2], _Th22),
    _Th24 = al_cons(['v-add', s4, 0, 4, 6], _Th23),
    _Th25 = al_cons(['v-sshr', s4, 0, 0, 3], _Th24),
    _Th26 = al_cons(['v-add', s4, 1, 5, 7], _Th25),
    _Th27 = al_cons(['v-sshr', s4, 1, 1, 3], _Th26),
    _Th28 = al_cons(['v-sub', s4, 2, 4, 6], _Th27),
    _Th29 = al_cons(['v-sshr', s4, 2, 2, 3], _Th28),
    _Th30 = al_cons(['v-sub', s4, 3, 5, 7], _Th29),
    _Th31 = al_cons(['v-sshr', s4, 3, 3, 3], _Th30),
    _Th32 = xa_r5a_vp8_trn4(_Th31),
    _Th33 = al_cons(xa_r4a_r2(241248256, 0, 0), _Th32),
    _Th34 = al_cons(xa_r4a_r2(1314990080, 0, 1), _Th33),
    _Th35 = al_cons(xa_r4a_r2(241248256, 2, 2), _Th34),
    _Th36 = al_cons(xa_r4a_r2(1314990080, 2, 3), _Th35),
    _Th37 = al_cons(['str-q', 0, 31, 160], _Th36),
    _Th38 = al_cons(['str-q', 2, 31, 176], _Th37),
    _Th39 = al_cons(['v-orr', b16, 0, 0, 2], _Th38),
    _Th40 = al_cons(['v-umov-d', 0, 0, 0], _Th39),
    _Th41 = al_cons(['v-umov-d', 1, 0, 1], _Th40),
    _Th42 = al_cons(['orr-r', 0, 0, 1], _Th41),
    _Th43 = al_cons([cbz, 0, ".Lr5a_vf_ystart"], _Th42),
    _Th44 = al_cons([movz, 2, 2, 0], _Th43),
    al_cons(['orr-r', 17, 17, 2], _Th44).

%% Emit per-MB recon phase `.Lr5a_vf_recon` for Lr5a_vp8_res (Y I16x16 or I4x4 + U + V pred & 4x4 IDCT!).
%% Register-promoted across .Lr5a_psq/.Lr5a_p4/.Lr5a_vi_sub (all preserve x12..x17 & v24..v26!): x12=y_st, x13=y_ptr, x14=has_nz, x16=eobs, x17=coeffs!
% local
xa_r5a_vp8_recon(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_vf_recon"], _Th1),
    _Th3 = al_cons(['ldr-x', 12, 31, 48], _Th2),
    _Th4 = al_cons(['ldr-x', 13, 31, 64], _Th3),
    _Th5 = al_cons(['ldr-x', 14, 31, 104], _Th4),
    _Th6 = al_cons(['add-i', 16, 31, 192], _Th5),
    _Th7 = al_cons(['add-i', 17, 31, 256], _Th6),
    _Th8 = al_cons([movz, 4, 20091, 0], _Th7),
    _Th9 = al_cons(['v-dup-gpr', s4, 24, 4], _Th8),
    _Th10 = al_cons([movz, 5, 35468, 0], _Th9),
    _Th11 = al_cons(['v-dup-gpr', s4, 25, 5], _Th10),
    _Th12 = al_cons([movz, 6, 4, 0], _Th11),
    _Th13 = al_cons(['v-dup-gpr', s4, 26, 6], _Th12),
    _Th14 = al_cons(['ldr-x', 0, 31, 96], _Th13),
    _Th15 = al_cons([cbnz, 0, ".Lr5a_vf_rif"], _Th14),
    _Th16 = al_cons(['ldr-b', 0, 21, 4], _Th15),
    _Th17 = al_cons(['mov-rr', 1, 13], _Th16),
    _Th18 = al_cons(['mov-rr', 2, 12], _Th17),
    _Th19 = al_cons([movz, 3, 16, 0], _Th18),
    _Th20 = al_cons(['ldr-x', 4, 31, 32], _Th19),
    _Th21 = al_cons(['ldr-x', 5, 31, 56], _Th20),
    _Th22 = al_cons(['cmp-i', 5, 0], _Th21),
    _Th23 = al_cons([cset, 5, "ne"], _Th22),
    _Th24 = al_cons([bl, ".Lr5a_psq"], _Th23),
    _Th25 = al_cons([ubfm, 0, 14, 1, 1], _Th24),
    _Th26 = al_cons([cbz, 0, ".Lr5a_vf_ruv"], _Th25),
    _Th27 = al_cons(['add-i', 15, 31, 160], _Th26),
    _Th28 = al_cons([movz, 27, 0, 0], _Th27),
    _Th29 = al_cons([lbl, ".Lr5a_vf_ryl"], _Th28),
    _Th30 = al_cons(['ldr-rb', 3, 16, 27, 0], _Th29),
    _Th31 = al_cons(['add-r-lsl', 0, 17, 27, 5], _Th30),
    _Th32 = al_cons([ubfm, 6, 14, 0, 0], _Th31),
    _Th33 = al_cons([cbz, 6, ".Lr5a_vf_ryny"], _Th32),
    _Th34 = al_cons(['add-r-lsl', 7, 15, 27, 1], _Th33),
    _Th35 = al_cons(['ldr-h', 8, 7, 0], _Th34),
    _Th36 = al_cons(['str-h', 8, 0, 0], _Th35),
    _Th37 = al_cons(['cmp-i', 3, 1], _Th36),
    _Th38 = al_cons([bcond, "gt", ".Lr5a_vf_rygo"], _Th37),
    _Th39 = al_cons([cbz, 8, ".Lr5a_vf_ryn"], _Th38),
    _Th40 = al_cons([b, ".Lr5a_vf_rygo"], _Th39),
    _Th41 = al_cons([lbl, ".Lr5a_vf_ryny"], _Th40),
    _Th42 = al_cons(['cmp-i', 3, 1], _Th41),
    _Th43 = al_cons([bcond, "le", ".Lr5a_vf_ryn"], _Th42),
    _Th44 = al_cons(['str-h', 31, 0, 0], _Th43),
    _Th45 = al_cons([lbl, ".Lr5a_vf_rygo"], _Th44),
    _Th46 = al_cons(['mov-rr', 2, 12], _Th45),
    _Th47 = al_cons([ubfm, 6, 27, 2, 3], _Th46),
    _Th48 = al_cons([ubfm, 7, 27, 0, 1], _Th47),
    _Th49 = al_cons([mul, 6, 6, 12], _Th48),
    _Th50 = al_cons(['add-r-lsl', 1, 13, 6, 2], _Th49),
    _Th51 = al_cons(['add-r-lsl', 1, 1, 7, 2], _Th50),
    _Th52 = al_cons([bl, ".Lr5a_vi_sub"], _Th51),
    _Th53 = al_cons([lbl, ".Lr5a_vf_ryn"], _Th52),
    _Th54 = al_cons(['add-i', 27, 27, 1], _Th53),
    _Th55 = al_cons(['cmp-i', 27, 16], _Th54),
    _Th56 = al_cons([bcond, "lo", ".Lr5a_vf_ryl"], _Th55),
    _Th57 = al_cons([b, ".Lr5a_vf_ruv"], _Th56),
    _Th58 = al_cons([lbl, ".Lr5a_vf_rif"], _Th57),
    _Th59 = al_cons(['ldr-x', 15, 31, 32], _Th58),
    _Th60 = al_cons([ubfm, 8, 15, 61, 60], _Th59),
    _Th61 = al_cons(['orr-r', 15, 15, 8], _Th60),
    _Th62 = al_cons(['ldr-x', 8, 31, 56], _Th61),
    _Th63 = al_cons([cbz, 8, ".Lr5a_vf_rfl"], _Th62),
    _Th64 = al_cons([movz, 9, 2, 0], _Th63),
    _Th65 = al_cons(['orr-r', 15, 15, 9], _Th64),
    _Th66 = al_cons([lbl, ".Lr5a_vf_rfl"], _Th65),
    _Th67 = al_cons(['add-i', 8, 8, 1], _Th66),
    _Th68 = al_cons(['ldr-x', 9, 31, 40], _Th67),
    _Th69 = al_cons(['cmp-r', 8, 9], _Th68),
    _Th70 = al_cons([bcond, "hs", ".Lr5a_vf_rfr"], _Th69),
    _Th71 = al_cons([movz, 9, 16, 0], _Th70),
    _Th72 = al_cons(['orr-r', 15, 15, 9], _Th71),
    _Th73 = al_cons([lbl, ".Lr5a_vf_rfr"], _Th72),
    _Th74 = al_cons([movz, 27, 0, 0], _Th73),
    _Th75 = al_cons([lbl, ".Lr5a_vf_ril"], _Th74),
    _Th76 = al_cons([ubfm, 6, 27, 2, 3], _Th75),
    _Th77 = al_cons([ubfm, 7, 27, 0, 1], _Th76),
    _Th78 = al_cons(['orr-r-lsl', 3, 15, 6, 5], _Th77),
    _Th79 = al_cons([cbz, 6, ".Lr5a_vf_rsy"], _Th78),
    _Th80 = al_cons([movz, 9, 1, 0], _Th79),
    _Th81 = al_cons(['orr-r', 3, 3, 9], _Th80),
    _Th82 = al_cons([lbl, ".Lr5a_vf_rsy"], _Th81),
    _Th83 = al_cons([cbz, 7, ".Lr5a_vf_rsx"], _Th82),
    _Th84 = al_cons([movz, 9, 2, 0], _Th83),
    _Th85 = al_cons(['orr-r', 3, 3, 9], _Th84),
    _Th86 = al_cons([lbl, ".Lr5a_vf_rsx"], _Th85),
    _Th87 = al_cons(['cmp-i', 7, 3], _Th86),
    _Th88 = al_cons([bcond, "hs", ".Lr5a_vf_rst"], _Th87),
    _Th89 = al_cons([movz, 9, 4, 0], _Th88),
    _Th90 = al_cons(['orr-r', 3, 3, 9], _Th89),
    _Th91 = al_cons([lbl, ".Lr5a_vf_rst"], _Th90),
    _Th92 = al_cons(['add-i', 8, 21, 4], _Th91),
    _Th93 = al_cons(['ldr-rb', 0, 8, 27, 0], _Th92),
    _Th94 = al_cons(['mov-rr', 2, 12], _Th93),
    _Th95 = al_cons([mul, 8, 6, 12], _Th94),
    _Th96 = al_cons(['add-r-lsl', 1, 13, 8, 2], _Th95),
    _Th97 = al_cons(['add-r-lsl', 1, 1, 7, 2], _Th96),
    _Th98 = al_cons(['str-x', 1, 31, 120], _Th97),
    _Th99 = al_cons([bl, ".Lr5a_p4"], _Th98),
    _Th100 = al_cons([ubfm, 8, 14, 1, 1], _Th99),
    _Th101 = al_cons([cbz, 8, ".Lr5a_vf_rin"], _Th100),
    _Th102 = al_cons(['ldr-rb', 3, 16, 27, 0], _Th101),
    _Th103 = al_cons([cbz, 3, ".Lr5a_vf_rin"], _Th102),
    _Th104 = al_cons(['add-r-lsl', 0, 17, 27, 5], _Th103),
    _Th105 = al_cons(['mov-rr', 2, 12], _Th104),
    _Th106 = al_cons(['ldr-x', 1, 31, 120], _Th105),
    _Th107 = al_cons([bl, ".Lr5a_vi_sub"], _Th106),
    _Th108 = al_cons([lbl, ".Lr5a_vf_rin"], _Th107),
    _Th109 = al_cons(['add-i', 27, 27, 1], _Th108),
    _Th110 = al_cons(['cmp-i', 27, 16], _Th109),
    _Th111 = al_cons([bcond, "lo", ".Lr5a_vf_ril"], _Th110),
    _Th112 = al_cons([lbl, ".Lr5a_vf_ruv"], _Th111),
    _Th113 = al_cons([ubfm, 12, 12, 1, 63], _Th112),
    _Th114 = al_cons(['ldr-x', 13, 31, 72], _Th113),
    _Th115 = al_cons(['ldr-x', 15, 31, 80], _Th114),
    _Th116 = al_cons(['ldr-b', 0, 21, 3], _Th115),
    _Th117 = al_cons(['mov-rr', 1, 13], _Th116),
    _Th118 = al_cons(['mov-rr', 2, 12], _Th117),
    _Th119 = al_cons([movz, 3, 8, 0], _Th118),
    _Th120 = al_cons(['ldr-x', 4, 31, 32], _Th119),
    _Th121 = al_cons(['ldr-x', 5, 31, 56], _Th120),
    _Th122 = al_cons(['cmp-i', 5, 0], _Th121),
    _Th123 = al_cons([cset, 5, "ne"], _Th122),
    _Th124 = al_cons([bl, ".Lr5a_psq"], _Th123),
    _Th125 = al_cons(['ldr-b', 0, 21, 3], _Th124),
    _Th126 = al_cons(['mov-rr', 1, 15], _Th125),
    _Th127 = al_cons(['mov-rr', 2, 12], _Th126),
    _Th128 = al_cons([movz, 3, 8, 0], _Th127),
    _Th129 = al_cons(['ldr-x', 4, 31, 32], _Th128),
    _Th130 = al_cons(['ldr-x', 5, 31, 56], _Th129),
    _Th131 = al_cons(['cmp-i', 5, 0], _Th130),
    _Th132 = al_cons([cset, 5, "ne"], _Th131),
    _Th133 = al_cons([bl, ".Lr5a_psq"], _Th132),
    _Th134 = al_cons([ubfm, 0, 14, 1, 1], _Th133),
    _Th135 = al_cons([cbz, 0, ".Lr5a_vf_mbdn"], _Th134),
    _Th136 = al_cons([movz, 27, 16, 0], _Th135),
    _Th137 = al_cons([lbl, ".Lr5a_vf_ruvl"], _Th136),
    _Th138 = al_cons(['ldr-rb', 3, 16, 27, 0], _Th137),
    _Th139 = al_cons([cbz, 3, ".Lr5a_vf_ruvn"], _Th138),
    _Th140 = al_cons(['add-r-lsl', 0, 17, 27, 5], _Th139),
    _Th141 = al_cons(['mov-rr', 2, 12], _Th140),
    _Th142 = al_cons(['cmp-i', 27, 20], _Th141),
    _Th143 = al_cons([csel, 1, 13, 15, "lo"], _Th142),
    _Th144 = al_cons([ubfm, 6, 27, 1, 1], _Th143),
    _Th145 = al_cons([ubfm, 7, 27, 0, 0], _Th144),
    _Th146 = al_cons([mul, 6, 6, 12], _Th145),
    _Th147 = al_cons(['add-r-lsl', 1, 1, 6, 2], _Th146),
    _Th148 = al_cons(['add-r-lsl', 1, 1, 7, 2], _Th147),
    _Th149 = al_cons([bl, ".Lr5a_vi_sub"], _Th148),
    _Th150 = al_cons([lbl, ".Lr5a_vf_ruvn"], _Th149),
    _Th151 = al_cons(['add-i', 27, 27, 1], _Th150),
    _Th152 = al_cons(['cmp-i', 27, 24], _Th151),
    _Th153 = al_cons([bcond, "lo", ".Lr5a_vf_ruvl"], _Th152),
    al_cons([b, ".Lr5a_vf_mbdn"], _Th153).

%% Emit register-promoted Y2 + 24-block Y/U/V decode body for `.Lr5a_vp8_res` (x27=bidx, x3=cptr, x17=has_nz|(first_k<<2)).
% local
xa_r5a_vp8_mb_body(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_vf_emp"], _Th1),
    _Th3 = al_cons(['cmp-i', 27, 24], _Th2),
    _Th4 = al_cons([bcond, "eq", ".Lr5a_vf_y2e"], _Th3),
    _Th5 = al_cons(['add-i', 6, 31, 192], _Th4),
    _Th6 = al_cons(['str-rb', 8, 6, 27, 0], _Th5),
    _Th7 = al_cons(['add-i', 7, 31, 216], _Th6),
    _Th8 = al_cons(['str-rb', 31, 7, 12, 0], _Th7),
    _Th9 = al_cons(['add-i', 7, 31, 232], _Th8),
    _Th10 = al_cons(['str-rb', 31, 7, 13, 0], _Th9),
    _Th11 = al_cons(['add-i', 27, 27, 1], _Th10),
    _Th12 = al_cons(['add-i', 3, 3, 32], _Th11),
    _Th13 = al_cons([b, ".Lr5a_vf_blp"], _Th12),
    _Th14 = al_cons([lbl, ".Lr5a_vf_y2e"], _Th13),
    _Th15 = al_cons(['str-b', 31, 31, 224], _Th14),
    _Th16 = al_cons(['str-b', 31, 31, 240], _Th15),
    _Th17 = al_cons([b, ".Lr5a_vf_ystart"], _Th16),
    _Th18 = al_cons([lbl, ".Lr5a_vf_bret"], _Th17),
    _Th19 = al_cons(['cmp-i', 27, 24], _Th18),
    _Th20 = al_cons([bcond, "ne", ".Lr5a_vf_fyuv"], _Th19),
    _Th21 = al_cons([movz, 6, 11, 0], _Th20),
    _Th22 = al_cons(['str-b', 6, 31, 224], _Th21),
    _Th23 = al_cons(['str-b', 6, 31, 240], _Th22),
    _Th24 = al_cons([movz, 17, 1, 0], _Th23),
    _Th25 = xa_r5a_vp8_wht(_Th24),
    _Th26 = al_cons([lbl, ".Lr5a_vf_ystart"], _Th25),
    _Th27 = al_cons(['ldr-x', 6, 31, 88], _Th26),
    _Th28 = al_cons(['ldr-x', 7, 31, 96], _Th27),
    _Th29 = al_cons(['mov-rr', 10, 20], _Th28),
    _Th30 = al_cons([cbnz, 7, ".Lr5a_vf_ysi4"], _Th29),
    _Th31 = al_cons(['add-i', 17, 17, 4], _Th30),
    _Th32 = al_cons([b, ".Lr5a_vf_ysa"], _Th31),
    _Th33 = al_cons([lbl, ".Lr5a_vf_ysi4"], _Th32),
    _Th34 = al_cons(['add-i', 10, 20, 792], _Th33),
    _Th35 = al_cons([lbl, ".Lr5a_vf_ysa"], _Th34),
    _Th36 = al_cons(['ldr-h', 4, 6, 0], _Th35),
    _Th37 = al_cons(['ldr-h', 5, 6, 2], _Th36),
    _Th38 = al_cons([movz, 27, 0, 0], _Th37),
    _Th39 = al_cons(['add-i', 3, 31, 256], _Th38),
    _Th40 = al_cons([lbl, ".Lr5a_vf_blp"], _Th39),
    _Th41 = al_cons(['cmp-i', 27, 24], _Th40),
    _Th42 = al_cons([bcond, "hs", ".Lr5a_vf_rdone"], _Th41),
    _Th43 = al_cons(['cmp-i', 27, 16], _Th42),
    _Th44 = al_cons([bcond, "ne", ".Lr5a_vf_bctx"], _Th43),
    _Th45 = al_cons(['ldr-x', 6, 31, 88], _Th44),
    _Th46 = al_cons([ubfm, 17, 17, 0, 1], _Th45),
    _Th47 = al_cons(['add-i', 10, 20, 528], _Th46),
    _Th48 = al_cons(['ldr-h', 4, 6, 8], _Th47),
    _Th49 = al_cons(['ldr-h', 5, 6, 10], _Th48),
    _Th50 = al_cons([lbl, ".Lr5a_vf_bctx"], _Th49),
    _Th51 = al_cons(['add-i', 6, 15, 16], _Th50),
    _Th52 = al_cons(['ldr-rb', 6, 6, 27, 0], _Th51),
    _Th53 = al_cons([ubfm, 12, 6, 0, 3], _Th52),
    _Th54 = al_cons(['add-i', 7, 31, 216], _Th53),
    _Th55 = al_cons(['ldr-rb', 9, 7, 12, 0], _Th54),
    _Th56 = al_cons([ubfm, 13, 6, 4, 7], _Th55),
    _Th57 = al_cons(['add-i', 7, 31, 232], _Th56),
    _Th58 = al_cons(['ldr-rb', 7, 7, 13, 0], _Th57),
    _Th59 = al_cons(['add-r', 9, 9, 7], _Th58),
    _Th60 = al_cons([ubfm, 8, 17, 2, 2], _Th59),
    _Th61 = al_cons([b, ".Lr5a_vf_dec"], _Th60),
    _Th62 = al_cons([lbl, ".Lr5a_vf_rdone"], _Th61),
    _Th63 = al_cons([ubfm, 17, 17, 0, 1], _Th62),
    _Th64 = al_cons(['str-x', 17, 31, 104], _Th63),
    _Th65 = al_cons([b, ".Lr5a_vf_recon"], _Th64),
    _Th66 = al_cons([lbl, ".Lr5a_vf_fyuv"], _Th65),
    _Th67 = al_cons(['add-i', 6, 31, 192], _Th66),
    _Th68 = al_cons(['str-rb', 8, 6, 27, 0], _Th67),
    _Th69 = al_cons([ubfm, 7, 17, 2, 2], _Th68),
    _Th70 = al_cons([movz, 11, 0, 0], _Th69),
    _Th71 = al_cons(['cmp-r', 8, 7], _Th70),
    _Th72 = al_cons([bcond, "le", ".Lr5a_vf_fn0"], _Th71),
    _Th73 = al_cons([movz, 11, 11, 0], _Th72),
    _Th74 = al_cons(['cmp-i', 8, 1], _Th73),
    _Th75 = al_cons([bcond, "gt", ".Lr5a_vf_fshz"], _Th74),
    _Th76 = al_cons(['ldr-h', 6, 3, 0], _Th75),
    _Th77 = al_cons([cbz, 6, ".Lr5a_vf_fn0"], _Th76),
    _Th78 = al_cons([lbl, ".Lr5a_vf_fshz"], _Th77),
    _Th79 = al_cons([movz, 6, 2, 0], _Th78),
    _Th80 = al_cons(['orr-r', 17, 17, 6], _Th79),
    _Th81 = al_cons([lbl, ".Lr5a_vf_fn0"], _Th80),
    _Th82 = al_cons(['add-i', 6, 15, 16], _Th81),
    _Th83 = al_cons(['ldr-rb', 6, 6, 27, 0], _Th82),
    _Th84 = al_cons([ubfm, 1, 6, 0, 3], _Th83),
    _Th85 = al_cons(['add-i', 7, 31, 216], _Th84),
    _Th86 = al_cons(['str-rb', 11, 7, 1, 0], _Th85),
    _Th87 = al_cons([ubfm, 1, 6, 4, 7], _Th86),
    _Th88 = al_cons(['add-i', 7, 31, 232], _Th87),
    _Th89 = al_cons(['str-rb', 11, 7, 1, 0], _Th88),
    _Th90 = al_cons(['add-i', 27, 27, 1], _Th89),
    _Th91 = al_cons(['add-i', 3, 3, 32], _Th90),
    al_cons([b, ".Lr5a_vf_blp"], _Th91).

%% Emit AArch64 fused whole-row VP8 decoder `.Lr5a_vp8_res` (`rt_r5_vp8_lpf_hw` bits16..19 == 1, flt=20 mode=0).
%% Enables Alien's 3-slot L1/L2-hot streaming VP8 pipeline natively on Android ARM64 & Apple Silicon!
xa_r5a_vp8_res_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_vp8_res"], _Th1),
    _Th3 = al_cons(['sub-i', 31, 31, 1216], _Th2),
    _Th4 = xa_r5a_lpf16_sp_regs('str-x', 19, 27, 1136, _Th3),
    _Th5 = al_cons(['str-x', 30, 31, 1208], _Th4),
    _Th6 = al_cons(['mov-rr', 19, 1], _Th5),
    _Th7 = al_cons(['mov-rr', 20, 3], _Th6),
    _Th8 = al_cons(['str-x', 2, 31, 0], _Th7),
    _Th9 = al_cons(['str-x', 1, 31, 8], _Th8),
    _Th10 = al_cons([ubfm, 6, 0, 20, 20], _Th9),
    _Th11 = al_cons(['str-x', 6, 31, 32], _Th10),
    _Th12 = al_cons([ubfm, 7, 0, 21, 31], _Th11),
    _Th13 = al_cons(['str-x', 7, 31, 40], _Th12),
    _Th14 = al_cons([ubfm, 0, 0, 32, 63], _Th13),
    _Th15 = al_cons(['add-r', 22, 2, 0], _Th14),
    _Th16 = al_cons(['sub-i', 22, 22, 4], _Th15),
    _Th17 = al_cons([ubfm, 8, 7, 60, 59], _Th16),
    _Th18 = al_cons(['str-x', 8, 31, 48], _Th17),
    _Th19 = al_cons(['add-r-lsl', 9, 8, 8, 3], _Th18),
    _Th20 = al_cons([ubfm, 9, 9, 61, 60], _Th19),
    _Th21 = al_cons(['add-r', 9, 19, 9], _Th20),
    _Th22 = al_cons(['str-x', 9, 31, 16], _Th21),
    _Th23 = al_cons([ubfm, 10, 7, 63, 62], _Th22),
    _Th24 = al_cons(['add-i', 10, 10, 103], _Th23),
    _Th25 = al_cons([ubfm, 10, 10, 3, 63], _Th24),
    _Th26 = al_cons([ubfm, 10, 10, 61, 60], _Th25),
    _Th27 = al_cons(['add-r', 10, 9, 10], _Th26),
    _Th28 = al_cons(['str-x', 10, 31, 24], _Th27),
    _Th29 = al_cons(['ldr-x', 23, 9, 0], _Th28),
    _Th30 = al_cons(['add-r', 23, 23, 2], _Th29),
    _Th31 = al_cons(['ldr-x', 24, 9, 8], _Th30),
    _Th32 = al_cons(['ldr-x', 25, 9, 16], _Th31),
    _Th33 = al_cons(['sub-i', 25, 25, 1], _Th32),
    _Th34 = al_cons(['ldr-x', 26, 9, 24], _Th33),
    _Th35 = al_cons([movn, 1, 6, 0], _Th34),
    _Th36 = al_cons(['cmp-r', 26, 1], _Th35),
    _Th37 = al_cons([bcond, "ge", ".Lr5a_vf_shi"], _Th36),
    _Th38 = al_cons([movz, 24, 0, 0], _Th37),
    _Th39 = al_cons([b, ".Lr5a_vf_shd"], _Th38),
    _Th40 = al_cons([lbl, ".Lr5a_vf_shi"], _Th39),
    _Th41 = al_cons([movz, 1, 56, 0], _Th40),
    _Th42 = al_cons(['sub-r', 1, 1, 26], _Th41),
    _Th43 = al_cons([lslv, 24, 24, 1], _Th42),
    _Th44 = al_cons([lbl, ".Lr5a_vf_shd"], _Th43),
    _Th45 = al_cons(['str-x', 31, 31, 56], _Th44),
    _Th46 = al_cons(['str-x', 31, 31, 232], _Th45),
    _Th47 = al_cons(['str-x', 31, 31, 240], _Th46),
    _Th48 = al_cons([lbl, ".Lr5a_vf_mlp"], _Th47),
    _Th49 = al_cons(['ldr-x', 0, 31, 56], _Th48),
    _Th50 = al_cons(['ldr-x', 1, 31, 40], _Th49),
    _Th51 = al_cons(['cmp-r', 0, 1], _Th50),
    _Th52 = al_cons([bcond, "hs", ".Lr5a_vf_ok"], _Th51),
    _Th53 = al_cons(['str-x', 23, 31, 1088], _Th52),
    _Th54 = al_cons(['str-x', 24, 31, 1096], _Th53),
    _Th55 = al_cons(['str-x', 25, 31, 1104], _Th54),
    _Th56 = al_cons(['str-x', 26, 31, 1112], _Th55),
    _Th57 = al_cons(['ldr-x', 6, 31, 232], _Th56),
    _Th58 = al_cons(['str-x', 6, 31, 1120], _Th57),
    _Th59 = al_cons(['ldr-b', 6, 31, 240], _Th58),
    _Th60 = al_cons(['str-x', 6, 31, 1128], _Th59),
    _Th61 = al_cons(['add-r-lsl', 21, 0, 0, 2], _Th60),
    _Th62 = al_cons(['add-r-lsl', 21, 20, 21, 2], _Th61),
    _Th63 = al_cons(['add-i', 21, 21, 1456], _Th62),
    _Th64 = al_cons(['ldr-x', 7, 31, 48], _Th63),
    _Th65 = al_cons([ubfm, 8, 7, 59, 58], _Th64),
    _Th66 = al_cons(['add-r-lsl', 8, 8, 0, 4], _Th65),
    _Th67 = al_cons(['add-r', 8, 8, 19], _Th66),
    _Th68 = al_cons(['str-x', 8, 31, 64], _Th67),
    _Th69 = al_cons([ubfm, 8, 7, 58, 57], _Th68),
    _Th70 = al_cons([ubfm, 9, 7, 61, 60], _Th69),
    _Th71 = al_cons(['sub-r', 8, 8, 9], _Th70),
    _Th72 = al_cons(['add-r-lsl', 8, 8, 0, 3], _Th71),
    _Th73 = al_cons(['add-r', 8, 8, 19], _Th72),
    _Th74 = al_cons(['str-x', 8, 31, 72], _Th73),
    _Th75 = al_cons([ubfm, 8, 7, 58, 57], _Th74),
    _Th76 = al_cons([ubfm, 9, 7, 62, 61], _Th75),
    _Th77 = al_cons(['add-r', 8, 8, 9], _Th76),
    _Th78 = al_cons(['add-r-lsl', 8, 8, 0, 3], _Th77),
    _Th79 = al_cons(['add-r', 8, 8, 19], _Th78),
    _Th80 = al_cons(['str-x', 8, 31, 80], _Th79),
    _Th81 = al_cons(['ldr-x', 11, 31, 16], _Th80),
    _Th82 = al_cons(['add-i', 11, 11, 96], _Th81),
    _Th83 = al_cons(['add-r-lsl', 11, 11, 0, 1], _Th82),
    _Th84 = al_cons(['ldr-h', 7, 11, 0], _Th83),
    _Th85 = al_cons([cbnz, 7, ".Lr5a_vf_ntu"], _Th84),
    _Th86 = al_cons(['str-x', 31, 31, 216], _Th85),
    _Th87 = al_cons(['str-b', 31, 31, 224], _Th86),
    _Th88 = al_cons([b, ".Lr5a_vf_ntdn"], _Th87),
    _Th89 = al_cons([lbl, ".Lr5a_vf_ntu"], _Th88),
    _Th90 = al_cons(['v-dup-gpr', b8, 0, 7], _Th89),
    _Th91 = al_cons([movz, 8, 513, 0], _Th90),
    _Th92 = al_cons([movk, 8, 2052, 1], _Th91),
    _Th93 = al_cons([movk, 8, 8208, 2], _Th92),
    _Th94 = al_cons([movk, 8, 32832, 3], _Th93),
    _Th95 = al_cons(xa_r4a_r2(2657550336, 1, 8), _Th94),
    _Th96 = al_cons(['v-and', b8, 0, 0, 1], _Th95),
    _Th97 = al_cons(['v-cmeq', b8, 0, 0, 1], _Th96),
    _Th98 = al_cons([movz, 6, 11, 0], _Th97),
    _Th99 = al_cons(['v-dup-gpr', b8, 2, 6], _Th98),
    _Th100 = al_cons(['v-and', b8, 0, 0, 2], _Th99),
    _Th101 = al_cons(['str-d', 0, 31, 216], _Th100),
    _Th102 = al_cons([ubfm, 8, 7, 8, 8], _Th101),
    _Th103 = al_cons([mul, 8, 8, 6], _Th102),
    _Th104 = al_cons(['str-b', 8, 31, 224], _Th103),
    _Th105 = al_cons([lbl, ".Lr5a_vf_ntdn"], _Th104),
    _Th106 = al_cons(['ldr-b', 0, 21, 2], _Th105),
    _Th107 = al_cons(['str-x', 0, 31, 96], _Th106),
    _Th108 = al_cons(['str-x', 31, 31, 104], _Th107),
    _Th109 = al_cons(['ldr-b', 1, 21, 1], _Th108),
    _Th110 = al_cons([cbz, 1, ".Lr5a_vf_nosk"], _Th109),
    _Th111 = al_cons(['str-x', 31, 31, 216], _Th110),
    _Th112 = al_cons(['str-x', 31, 31, 232], _Th111),
    _Th113 = al_cons([cbnz, 0, ".Lr5a_vf_recon"], _Th112),
    _Th114 = al_cons(['str-b', 31, 31, 224], _Th113),
    _Th115 = al_cons(['str-b', 31, 31, 240], _Th114),
    _Th116 = al_cons([b, ".Lr5a_vf_recon"], _Th115),
    _Th117 = al_cons([lbl, ".Lr5a_vf_nosk"], _Th116),
    _Th118 = al_cons(['add-i', 15, 20, 1328], _Th117),
    _Th119 = al_cons(['add-i', 16, 20, 1312], _Th118),
    _Th120 = al_cons([movz, 17, 0, 0], _Th119),
    _Th121 = al_cons(['ldr-b', 0, 21, 0], _Th120),
    _Th122 = al_cons([ubfm, 0, 0, 0, 1], _Th121),
    _Th123 = al_cons(['add-r-lsl', 1, 0, 0, 1], _Th122),
    _Th124 = al_cons([ubfm, 1, 1, 62, 61], _Th123),
    _Th125 = al_cons(['add-r', 1, 20, 1], _Th124),
    _Th126 = al_cons(['add-i', 1, 1, 1408], _Th125),
    _Th127 = al_cons(['str-x', 1, 31, 88], _Th126),
    _Th128 = al_cons(['ldr-x', 0, 31, 96], _Th127),
    _Th129 = al_cons([cbnz, 0, ".Lr5a_vf_ystart"], _Th128),
    _Th130 = al_cons([movz, 27, 24, 0], _Th129),
    _Th131 = al_cons([movz, 8, 0, 0], _Th130),
    _Th132 = al_cons(['add-i', 10, 20, 264], _Th131),
    _Th133 = al_cons(['add-i', 3, 31, 160], _Th132),
    _Th134 = al_cons(['ldr-h', 4, 1, 4], _Th133),
    _Th135 = al_cons(['ldr-h', 5, 1, 6], _Th134),
    _Th136 = al_cons(['ldr-b', 9, 31, 224], _Th135),
    _Th137 = al_cons(['ldr-b', 2, 31, 240], _Th136),
    _Th138 = al_cons(['add-r', 9, 9, 2], _Th137),
    _Th139 = al_cons([b, ".Lr5a_vf_dec"], _Th138),
    _Th140 = xa_r5a_vp8_mb_body(_Th139),
    _Th141 = al_cons([lbl, ".Lr5a_vf_mbdn"], _Th140),
    _Th142 = al_cons(['ldr-d', 0, 31, 216], _Th141),
    _Th143 = al_cons(['v-movi0', 2], _Th142),
    _Th144 = al_cons(['v-cmeq', b8, 0, 0, 2], _Th143),
    _Th145 = al_cons([movz, 8, 513, 0], _Th144),
    _Th146 = al_cons([movk, 8, 2052, 1], _Th145),
    _Th147 = al_cons([movk, 8, 8208, 2], _Th146),
    _Th148 = al_cons([movk, 8, 32832, 3], _Th147),
    _Th149 = al_cons(xa_r4a_r2(2657550336, 1, 8), _Th148),
    _Th150 = al_cons(['v-and', b8, 0, 0, 1], _Th149),
    _Th151 = al_cons(['v-eor', b8, 0, 0, 1], _Th150),
    _Th152 = al_cons(['addv-8b', 0, 0], _Th151),
    _Th153 = al_cons(['v-umov-b', 7, 0, 0], _Th152),
    _Th154 = al_cons(['ldr-b', 8, 31, 224], _Th153),
    _Th155 = al_cons(['cmp-i', 8, 0], _Th154),
    _Th156 = al_cons([cset, 8, "ne"], _Th155),
    _Th157 = al_cons(['orr-r-lsl', 7, 7, 8, 8], _Th156),
    _Th158 = al_cons(['ldr-x', 0, 31, 56], _Th157),
    _Th159 = al_cons(['ldr-x', 11, 31, 16], _Th158),
    _Th160 = al_cons(['add-i', 11, 11, 96], _Th159),
    _Th161 = al_cons(['add-r-lsl', 11, 11, 0, 1], _Th160),
    _Th162 = al_cons(['str-h', 7, 11, 0], _Th161),
    _Th163 = al_cons(['ldr-b', 2, 21, 0], _Th162),
    _Th164 = al_cons([ubfm, 2, 2, 0, 1], _Th163),
    _Th165 = al_cons(['ldr-x', 6, 31, 96], _Th164),
    _Th166 = al_cons(['add-r-lsl', 2, 6, 2, 1], _Th165),
    _Th167 = al_cons(['ldr-x', 11, 31, 16], _Th166),
    _Th168 = al_cons(['add-i', 11, 11, 64], _Th167),
    _Th169 = al_cons(['ldr-rw', 2, 11, 2, 1], _Th168),
    _Th170 = al_cons([cbnz, 6, ".Lr5a_vf_lfst"], _Th169),
    _Th171 = al_cons(['ldr-b', 7, 21, 1], _Th170),
    _Th172 = al_cons([cbnz, 7, ".Lr5a_vf_lfsk"], _Th171),
    _Th173 = al_cons(['ldr-x', 7, 31, 104], _Th172),
    _Th174 = al_cons([ubfm, 7, 7, 1, 1], _Th173),
    _Th175 = al_cons([cbnz, 7, ".Lr5a_vf_lfst"], _Th174),
    _Th176 = al_cons([lbl, ".Lr5a_vf_lfsk"], _Th175),
    _Th177 = al_cons([movz, 7, 256, 1], _Th176),
    _Th178 = al_cons(['orr-r', 2, 2, 7], _Th177),
    _Th179 = al_cons([lbl, ".Lr5a_vf_lfst"], _Th178),
    _Th180 = al_cons(['ldr-x', 11, 31, 24], _Th179),
    _Th181 = al_cons(['str-rw', 2, 11, 0, 1], _Th180),
    _Th182 = al_cons(['add-i', 0, 0, 1], _Th181),
    _Th183 = al_cons(['str-x', 0, 31, 56], _Th182),
    _Th184 = al_cons([b, ".Lr5a_vf_mlp"], _Th183),
    _Th185 = al_cons([lbl, ".Lr5a_vf_eof"], _Th184),
    _Th186 = al_cons(['ldr-x', 23, 31, 1088], _Th185),
    _Th187 = al_cons(['ldr-x', 24, 31, 1096], _Th186),
    _Th188 = al_cons(['ldr-x', 25, 31, 1104], _Th187),
    _Th189 = al_cons(['ldr-x', 26, 31, 1112], _Th188),
    _Th190 = al_cons(['ldr-x', 6, 31, 1120], _Th189),
    _Th191 = al_cons(['str-x', 6, 31, 232], _Th190),
    _Th192 = al_cons(['ldr-x', 6, 31, 1128], _Th191),
    _Th193 = al_cons(['str-b', 6, 31, 240], _Th192),
    _Th194 = al_cons([movz, 7, 2, 0], _Th193),
    _Th195 = al_cons([b, ".Lr5a_vf_fin"], _Th194),
    _Th196 = al_cons([lbl, ".Lr5a_vf_ok"], _Th195),
    _Th197 = al_cons([movz, 7, 1, 0], _Th196),
    _Th198 = al_cons([lbl, ".Lr5a_vf_fin"], _Th197),
    _Th199 = al_cons(['cmp-i', 26, 52], _Th198),
    _Th200 = al_cons([bcond, "le", ".Lr5a_vf_fok"], _Th199),
    _Th201 = al_cons(['ldr-x', 2, 31, 0], _Th200),
    _Th202 = al_cons(['cmp-r', 23, 2], _Th201),
    _Th203 = al_cons([bcond, "ls", ".Lr5a_vf_fok"], _Th202),
    _Th204 = al_cons(['sub-i', 26, 26, 8], _Th203),
    _Th205 = al_cons(['sub-i', 23, 23, 1], _Th204),
    _Th206 = al_cons([lbl, ".Lr5a_vf_fok"], _Th205),
    _Th207 = al_cons([movn, 1, 6, 0], _Th206),
    _Th208 = al_cons(['cmp-r', 26, 1], _Th207),
    _Th209 = al_cons([bcond, "ge", ".Lr5a_vf_sho"], _Th208),
    _Th210 = al_cons([movz, 24, 0, 0], _Th209),
    _Th211 = al_cons([b, ".Lr5a_vf_shod"], _Th210),
    _Th212 = al_cons([lbl, ".Lr5a_vf_sho"], _Th211),
    _Th213 = al_cons([movz, 1, 56, 0], _Th212),
    _Th214 = al_cons(['sub-r', 1, 1, 26], _Th213),
    _Th215 = al_cons([lsrv, 24, 24, 1], _Th214),
    _Th216 = al_cons([lbl, ".Lr5a_vf_shod"], _Th215),
    _Th217 = al_cons([movz, 6, 0, 0], _Th216),
    _Th218 = al_cons([movz, 1, 0, 0], _Th217),
    _Th219 = al_cons(['add-i', 8, 31, 232], _Th218),
    _Th220 = al_cons([lbl, ".Lr5a_vf_pkl"], _Th219),
    _Th221 = al_cons(['ldr-rb', 9, 8, 1, 0], _Th220),
    _Th222 = al_cons([cbz, 9, ".Lr5a_vf_pkl0"], _Th221),
    _Th223 = al_cons([movz, 10, 1, 0], _Th222),
    _Th224 = al_cons([lslv, 10, 10, 1], _Th223),
    _Th225 = al_cons(['orr-r', 6, 6, 10], _Th224),
    _Th226 = al_cons([lbl, ".Lr5a_vf_pkl0"], _Th225),
    _Th227 = al_cons(['add-i', 1, 1, 1], _Th226),
    _Th228 = al_cons(['cmp-i', 1, 9], _Th227),
    _Th229 = al_cons([bcond, "lo", ".Lr5a_vf_pkl"], _Th228),
    _Th230 = al_cons(['ldr-x', 11, 31, 16], _Th229),
    _Th231 = al_cons(['ldr-x', 2, 31, 0], _Th230),
    _Th232 = al_cons(['sub-r', 23, 23, 2], _Th231),
    _Th233 = al_cons(['add-i', 25, 25, 1], _Th232),
    _Th234 = al_cons(['str-x', 23, 11, 0], _Th233),
    _Th235 = al_cons(['str-x', 24, 11, 8], _Th234),
    _Th236 = al_cons(['str-x', 25, 11, 16], _Th235),
    _Th237 = al_cons(['str-x', 26, 11, 24], _Th236),
    _Th238 = al_cons(['ldr-x', 0, 31, 56], _Th237),
    _Th239 = al_cons(['str-x', 0, 11, 40], _Th238),
    _Th240 = al_cons(['str-x', 6, 11, 48], _Th239),
    _Th241 = al_cons(['str-x', 7, 11, 56], _Th240),
    _Th242 = xa_r5a_lpf16_sp_regs('ldr-x', 19, 27, 1136, _Th241),
    _Th243 = al_cons(['ldr-x', 30, 31, 1208], _Th242),
    _Th244 = al_cons(['add-i', 31, 31, 1216], _Th243),
    _Th245 = al_cons([movz, 0, 1, 0], _Th244),
    _Th246 = al_cons([b, ".Lr5l_exit"], _Th245),
    _Th247 = xa_r5a_vp8_dec_blk(_Th246),
    _Th248 = xa_r5a_vp8_recon(_Th247),
    _Th249 = xa_r5a_vp8_idct_one(_Th248),
    _Th250 = xa_r5a_vp8_pred_sq(_Th249),
    _Th251 = xa_r5a_vp8_pred4x4_a(_Th250),
    xa_r5a_vp8_pred4x4_b(_Th251).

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

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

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


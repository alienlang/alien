% [Alien pure view (erlang) | 50 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_a64_r4_media_leaf_ir/2, xa_be_a64_swap_rel_cc/1, xa_be_a64_pp_fold_shift_cmp_l/9, xa_be_a64_pp_fold_mul_one/8, xa_be_a64_pp_fold_mov_memrx/9, xa_be_a64_pp_ext_rule_w2/8, xa_be_a64_pp_ext_multi/8, xa_be_a64_pp_clean_rev_mov/1, xa_be_a64_pp_gap1_load/3, xa_be_a64_pp_fold_dead_fp_st/2, xa_be_a64_cd_jsrc/4, xa_be_a64_cold_diam_info/7, xa_be_a64_cd_check_jumps/13, xa_be_a64_lh_check_entries/12, xa_be_a64_pp_hoist_seg_base/6, xa_be_a64_wave2_selftest/0]).

%% Encode a 3-register ARMv8 instruction word `(base | rm<<16 | rn<<5 | rd)` as `(raw-u32 w)`.
% local
xa_r4a_r3(Base, Rd, Rn, Rm) ->
    ['raw-u32', (Base bor (al_wrap((Rm bsl 16)) bor (al_wrap((Rn bsl 5)) bor Rd)))].

%% Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`.
% local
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

%% Emit `rt_r4_macc_u8_hw(x0=dst, x1=ptrs, x2=spec, x3=cnt16, x4=mode) -> x0=0`.
%% Unified 32-bit NEON `mla.4s` handling all |c_k| <= 65535 and all st_k in {0,1,2,3,4,-2,-4} at 16 B/iter.
% local
xa_r4a_macc_u8_ir(Lbl) ->
    A0 = xa_be_a64_emit_imm64_onto(
        6,
        1012760212052510728,
        xa_be_a64_emit_imm64_onto(5, 434038829347897344, [['sub-i', 31, 31, 48] | [[lbl, Lbl]]])
    ),
    A1 = begin
        _Th1 = A0,
        _Th2 = al_cons(['add-i', 17, 31, 0], _Th1),
        _Th3 = al_cons(['str-x', 5, 31, 32], _Th2),
        _Th4 = al_cons(['str-x', 6, 31, 40], _Th3),
        _Th5 = al_cons(['ldr-q', 7, 31, 32], _Th4),
        _Th6 = al_cons(['ldr-x', 5, 1, 0], _Th5),
        _Th7 = al_cons(['str-x', 5, 31, 0], _Th6),
        _Th8 = al_cons(['ldr-x', 5, 1, 8], _Th7),
        _Th9 = al_cons(['str-x', 5, 31, 8], _Th8),
        _Th10 = al_cons(['ldr-x', 5, 1, 16], _Th9),
        _Th11 = al_cons(['str-x', 5, 31, 16], _Th10),
        _Th12 = al_cons(['ldr-x', 5, 1, 24], _Th11),
        _Th13 = al_cons(['str-x', 5, 31, 24], _Th12),
        _Th14 = al_cons(['ldr-x', 5, 2, 80], _Th13),
        _Th15 = al_cons(xa_r4a_r2(1308888064, 5, 5), _Th14),
        _Th16 = al_cons(['ldr-x', 6, 2, 88], _Th15),
        _Th17 = al_cons(['sub-r', 6, 31, 6], _Th16),
        _Th18 = al_cons(xa_r4a_r2(1308888064, 6, 6), _Th17),
        _Th19 = al_cons(['ldr-x', 12, 2, 0], _Th18),
        _Th20 = al_cons([lbl, ".Lr4m_out"], _Th19),
        _Th21 = al_cons(['v-mov', 0, 5], _Th20),
        _Th22 = al_cons(['v-mov', 1, 5], _Th21),
        _Th23 = al_cons(['v-mov', 2, 5], _Th22),
        _Th24 = al_cons(['v-mov', 3, 5], _Th23),
        _Th25 = al_cons([movz, 8, 0, 0], _Th24),
        _Th26 = al_cons([lbl, ".Lr4m_in"], _Th25),
        _Th27 = al_cons([ubfm, 13, 8, 61, 60], _Th26),
        _Th28 = al_cons(['add-r', 14, 17, 13], _Th27),
        _Th29 = al_cons(['ldr-x', 9, 14, 0], _Th28),
        _Th30 = al_cons(['add-r', 15, 2, 13], _Th29),
        al_cons(['ldr-x', 10, 15, 48], _Th30)
    end,
    A2 = xa_r4a_macc_load(A1),
    lists:reverse(begin
    _Th1_1 = A2,
    _Th2_1 = al_cons(['str-x', 9, 14, 0], _Th1_1),
    _Th3_1 = al_cons(['ldr-x', 11, 15, 16], _Th2_1),
    _Th4_1 = al_cons(xa_r4a_r2(1308888064, 4, 11), _Th3_1),
    _Th5_1 = al_cons(xa_r4a_r2(789095424, 21, 16), _Th4_1),
    _Th6_1 = al_cons(xa_r4a_r2(1862837248, 22, 16), _Th5_1),
    _Th7_1 = al_cons(xa_r4a_r2(789619712, 17, 21), _Th6_1),
    _Th8_1 = al_cons(['v-mla', s4, 0, 17, 4], _Th7_1),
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
    _Th25_1 = al_cons(xa_r4a_r2(1314998272, 2, 3), _Th24_1),
    _Th26_1 = al_cons(xa_r4a_r2(773924864, 0, 0), _Th25_1),
    _Th27_1 = al_cons(xa_r4a_r2(1847666688, 0, 2), _Th26_1),
    _Th28_1 = al_cons(xa_r4a_r2(1015088128, 0, 0), _Th27_1),
    _Th29_1 = al_cons(['sub-i', 3, 3, 16], _Th28_1),
    _Th30_1 = al_cons([cbnz, 3, ".Lr4m_out"], _Th29_1),
    _Th31 = al_cons(['add-i', 31, 31, 48], _Th30_1),
    _Th32 = al_cons([movz, 0, 0, 0], _Th31),
    _Th33 = al_cons(['str-x', 31, 28, 224], _Th32),
    al_cons([ret], _Th33)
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
                                al_truthy(xa_be_a64_ab_trap_p(al_car(al_cdr(al_at(V, al_wrap((J + 1))))))) andalso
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
                                                                                                                xa_be_a64_lh_vec_tail(V, P2, E2, nil),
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

%% Last element of a non-empty list `xs`.
% local
xa_be_a64_sb_last(Xs) ->
    case al_null(al_cdr(Xs)) of
        true -> al_car(Xs);
        false -> xa_be_a64_sb_last(al_cdr(Xs))
    end.

%% Mark all subsequent run indices `ps` into `drop-m` pointing to hoisted reg `xt`.
% local
xa_be_a64_sb_mark_drops(Ps, Xt, DropM) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> DropM;
        false -> xa_be_a64_sb_mark_drops(al_cdr(Ps), Xt, al_put(DropM, al_car(Ps), Xt))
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
            Pl = xa_be_a64_sb_last(Ps),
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
                        true -> xa_be_a64_lh_vec_tail(V, P2, E2, nil);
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
                                xa_be_a64_sb_mark_drops(al_cdr(Ps), Xt, DropM)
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

%% Selftest helper: run full `xa-be-a64-post-peep-ex` on synthetic IR with `safe-min = -128` and `fp-only = nil`.
% local
xa_be_a64_w2_pp(Ir) ->
    xa_be_a64_post_peep_ex(Ir, nil, true, nil, -128, nil).

%% Wave-2 Track B unit selftest part 1: left-shift cmp, gap-1 mul/mov/cset-add, tbz, zero-store, gap-1 ldp, rev-mov, prologue fold.
% local
xa_be_a64_wave2_selftest_a() ->
    ScOk = xa_be_a64_w2_pp(
        [
            [ubfm, 3, 1, 60, 59],
            ['cmp-r', 3, 2],
            [bcond, "lt", 10],
            [movz, 0, 1, 0],
            [ret],
            [lbl, 10],
            [movz, 0, 2, 0],
            [ret]
        ]
    ),
    ScMi = xa_be_a64_w2_pp(
        [
            [ubfm, 3, 1, 60, 59],
            ['cmp-r', 3, 2],
            [bcond, "mi", 10],
            [movz, 0, 1, 0],
            [ret],
            [lbl, 10],
            [movz, 0, 2, 0],
            [ret]
        ]
    ),
    ScLv = xa_be_a64_w2_pp(
        [
            [ubfm, 3, 1, 60, 59],
            ['cmp-r', 3, 2],
            [bcond, "lt", 10],
            [movz, 0, 1, 0],
            [ret],
            [lbl, 10],
            ['mov-rr', 0, 3],
            [ret]
        ]
    ),
    ScCs = xa_be_a64_w2_pp([[ubfm, 3, 1, 60, 59], ['cmp-r', 3, 2], [csel, 0, 3, 2, "lt"], [ret]]),
    MgOk = xa_be_a64_w2_pp([[mul, 3, 1, 2], ['ldr-x', 6, 7, 8], ['sub-r', 0, 6, 3], [ret]]),
    MgHz = xa_be_a64_w2_pp([[mul, 3, 1, 2], ['ldr-x', 1, 7, 8], ['sub-r', 0, 6, 3], [ret]]),
    MvOk = xa_be_a64_w2_pp([['mov-rr', 3, 4], [movz, 9, 5, 0], ['str-rx', 9, 3, 5, 0], [movz, 0, 0, 0], [ret]]),
    CaOk = xa_be_a64_w2_pp(
        [
            ['adds-r', 0, 0, 9],
            [cset, 9, "cs"],
            ['add-r', 8, 8, 10],
            ['add-r', 8, 8, 9],
            ['add-r', 0, 0, 8],
            [ret]
        ]
    ),
    TbOk = xa_be_a64_w2_pp([['and-bm', 3, 1, 63, 0], [cbz, 3, 10], [movz, 0, 1, 0], [ret], [lbl, 10], [movz, 0, 2, 0], [ret]]),
    TbLv = xa_be_a64_w2_pp([['and-bm', 3, 1, 63, 0], [cbz, 3, 10], [movz, 0, 1, 0], [ret], [lbl, 10], ['mov-rr', 0, 3], [ret]]),
    ZsOk = xa_be_a64_w2_pp([[movz, 3, 0, 0], ['str-w', 3, 1, 4], [movz, 0, 0, 0], [ret]]),
    ZsHz = xa_be_a64_w2_pp([[movz, 3, 0, 0], ['str-x', 3, 3, 8], [movz, 0, 0, 0], [ret]]),
    GlOk = xa_be_a64_pp_re_pair([['ldr-x', 1, 3, 0], [movz, 5, 7, 0], ['ldr-x', 2, 3, 8], [ret]], nil, -128),
    GlMk = xa_be_a64_pp_re_pair([['ldr-x', 1, 3, 0], [movk, 3, 1, 16], ['ldr-x', 2, 3, 8], [ret]], nil, -128),
    GlEq = xa_be_a64_pp_re_pair([['ldr-x', 1, 3, 0], [movz, 5, 7, 0], ['ldr-x', 1, 3, 8], [ret]], nil, -128),
    GlLr = xa_be_a64_pp_re_pair(
        [['ldr-x', 1, 30, 0], ['add-i', 30, 30, 8], ['ldr-x', 2, 30, 8], [ret]],
        nil,
        -128
    ),
    GsSp = xa_be_a64_pp_re_pair(
        [['str-x', 1, 31, 0], ['ldur-x', 2, 29, -32], ['str-x', 2, 31, 8], [ret]],
        nil,
        -128
    ),
    RmOk = xa_be_a64_pp_clean_rev_mov([['mov-rr', 1, 2], ['mov-rr', 2, 1], ['mov-rr', 3, 3], [ret]]),
    DfOk = xa_be_a64_pp_fold_dead_fp_st(
        [
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['stp-off', 16, 19, 29, -6],
            ['stur-x', 0, 29, -48],
            [ret]
        ],
        -128
    ),
    DfAc = xa_be_a64_pp_fold_dead_fp_st(
        [
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            [bl, "rt_b_vec_ref"],
            ['stp-off', 16, 2, 29, -4],
            ['stur-x', 3, 29, -32],
            [ret]
        ],
        -128
    ),
    DfUa = xa_be_a64_pp_fold_dead_fp_st(
        [
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['stp-off', 16, 19, 29, -6],
            ['stur-x', 5, 29, -44],
            ['stur-x', 0, 29, -48],
            [ret]
        ],
        -128
    ),
    FpSp = xa_be_a64_pp_fwd_fp_reloads(
        [[lbl, "f"], ['stur-x', 1, 29, -32], ['str-x', 2, 31, 0], ['ldur-x', 3, 29, -32], [ret]],
        -128
    ),
    FpSp2 = xa_be_a64_pp_fwd_fp_reloads(
        [[lbl, "f"], ['stur-x', 1, 29, -32], ['stp-off', 2, 4, 31, 0], ['ldur-x', 3, 29, -32], [ret]],
        -128
    ),
    FpUa = xa_be_a64_pp_fwd_fp_reloads(
        [[lbl, "f"], ['stur-x', 1, 29, -32], ['stur-x', 2, 29, -28], ['ldur-x', 3, 29, -32], [ret]],
        -128
    ),
    case al_truthy(xa_be_a64_ir_has_op_p(ScOk, 'cmp-r-lsl')) of
        true ->
            case (not al_truthy(xa_be_a64_ir_has_op_p(ScMi, 'cmp-r-lsl'))) of
                true ->
                    case (not al_truthy(xa_be_a64_ir_has_op_p(ScLv, 'cmp-r-lsl'))) of
                        true ->
                            case (not al_truthy(xa_be_a64_ir_has_op_p(ScCs, 'cmp-r-lsl'))) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_op_p(MgOk, msub)) of
                                        true ->
                                            case (not al_truthy(xa_be_a64_ir_has_op_p(MgHz, msub))) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(MvOk, ['str-rx', 9, 4, 5, 0])) of
                                                        true ->
                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(CaOk, [csinc, 8, 8, 8, "cc"])) of
                                                                true ->
                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(TbOk, [tbz, 1, 1, 10])) of
                                                                        true ->
                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(TbLv, tbz))) of
                                                                                true ->
                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(ZsOk, ['str-w', 31, 1, 4])) of
                                                                                        true ->
                                                                                            case (not al_truthy(xa_be_a64_ir_has_exact_op_p(ZsHz, ['str-x', 31, 3, 8]))) of
                                                                                                true ->
                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(GlOk, ['ldp-off', 1, 2, 3, 0])) of
                                                                                                        true ->
                                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(GlMk, 'ldp-off'))) of
                                                                                                                true ->
                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(GlEq, 'ldp-off'))) of
                                                                                                                        true ->
                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(GlLr, 'ldp-off'))) of
                                                                                                                                true ->
                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(GsSp, 'stp-off'))) of
                                                                                                                                        true ->
                                                                                                                                            case (RmOk =:= [['mov-rr', 1, 2], [ret]]) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(DfOk, ['stp-off', 0, 19, 29, -6])) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(DfAc, ['stp-off', 16, 2, 29, -4])) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(DfUa, ['stp-off', 16, 19, 29, -6])) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(FpSp, ['ldur-x', 3, 29, -32])) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(FpSp2, ['ldur-x', 3, 29, -32])) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            xa_be_a64_ir_has_exact_op_p(FpUa, ['ldur-x', 3, 29, -32]);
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
    end.

%% Wave-2 Track B unit selftest part 2: cold-diamond segment and loop base hoisting (positive + hostile-negative).
% local
xa_be_a64_wave2_selftest_b() ->
    SbOk = xa_be_a64_w2_pp(
        [
            ['add-i', 16, 0, 11],
            ['ldr-rx', 2, 16, 3, 0],
            [cbz, 2, 20],
            [lbl, 10],
            ['add-i', 16, 0, 11],
            ['ldr-rx', 4, 16, 5, 0],
            ['add-r', 0, 2, 4],
            [ret],
            [lbl, 20],
            ['add-r', 2, 2, 6],
            [cbnz, 2, 10],
            [b, 30],
            [lbl, 30],
            [movz, 0, 0, 0],
            [ret]
        ]
    ),
    SbSk = xa_be_a64_w2_pp(
        [
            [cbz, 1, 10],
            ['add-i', 16, 0, 11],
            ['ldr-rx', 2, 16, 3, 0],
            [lbl, 10],
            ['add-i', 16, 0, 11],
            ['ldr-rx', 4, 16, 5, 0],
            ['add-r', 0, 2, 4],
            [ret]
        ]
    ),
    SbWb = xa_be_a64_w2_pp(
        [
            ['add-i', 16, 0, 11],
            ['ldr-rx', 2, 16, 3, 0],
            [cbz, 2, 20],
            [lbl, 10],
            ['add-i', 16, 0, 11],
            ['ldr-rx', 4, 16, 5, 0],
            ['add-r', 0, 2, 4],
            [ret],
            [lbl, 20],
            ['add-i', 0, 0, 8],
            [b, 10]
        ]
    ),
    SbFp = xa_be_a64_w2_pp(
        [
            ['add-i', 16, 0, 11],
            ['ldr-rd', 16, 16, 3, 0],
            ['add-i', 16, 0, 11],
            ['ldr-rd', 17, 16, 5, 0],
            ['mov-rr', 0, 16],
            [ret]
        ]
    ),
    LhCd = xa_be_a64_w2_pp(
        [
            [movz, 9, 0, 0],
            [lbl, 1],
            ['cmp-r', 9, 3],
            [bcond, "cs", 20],
            [lbl, 11],
            ['add-i', 16, 0, 11],
            ['ldr-rx', 2, 16, 9, 0],
            ['add-r', 4, 4, 2],
            ['add-i', 9, 9, 1],
            ['cmp-i', 9, 100],
            [bcond, "lt", 1],
            ['mov-rr', 0, 4],
            [ret],
            [lbl, 20],
            ['add-r', 9, 9, 3],
            ['cmp-r', 9, 3],
            [bcond, "lo", 11],
            [bl, "rt_prim_oob"],
            [brk, 0]
        ]
    ),
    case (not al_truthy(xa_be_a64_ir_has_exact_op_p(SbOk, ['add-i', 16, 0, 11]))) of
        true ->
            case al_truthy(xa_be_a64_ir_has_exact_op_p(SbSk, ['add-i', 16, 0, 11])) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(SbWb, ['add-i', 16, 0, 11])) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(SbFp, ['add-i', 16, 0, 11])) of
                                true ->
                                    (not al_truthy(xa_be_a64_ir_has_exact_op_p(LhCd, ['add-i', 16, 0, 11])));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Run both parts of the Wave-2 Track B AArch64 unit selftest.
xa_be_a64_wave2_selftest() ->
    case al_truthy(xa_be_a64_wave2_selftest_a()) of
        true ->
            xa_be_a64_wave2_selftest_b();
        false -> nil
    end.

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


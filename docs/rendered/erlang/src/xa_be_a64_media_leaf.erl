% [Alien pure view (erlang) | 12 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_a64_r4_media_leaf_ir/2]).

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

%% Alien semantics helpers

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].


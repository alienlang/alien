% [Alien pure view (erlang) | 37 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_a64_r5_media_leaf_ir/2, xa_r5a_vp8l_port_body/0]).

%% Shared NEON BT.601 RGB->YCbCr 4-pixel helper (R=v3, G=v4, B=v5 8h -> Y=v28, Cb=v29, Cr=v30 8h).
%% Hoisted constants: v20=19595, v21=38470, v22=7471, v23=-27439, v24=32768, v25=8421375, v26=-11059, v27=-21709, v31=-5329.
% local
xa_r5a_ycc4_half(IsHi, A) ->
    Uop = case al_truthy(IsHi) of
        true -> 1863361536;
        false -> 789619712
    end,
    Nop = case al_truthy(IsHi) of
        true -> 1314998272;
        false -> 241256448
    end,
    _Th1 = A,
    _Th2 = al_cons(xa_r4a_r2(Uop, 16, 3), _Th1),
    _Th3 = al_cons(xa_r4a_r2(Uop, 17, 4), _Th2),
    _Th4 = al_cons(xa_r4a_r2(Uop, 18, 5), _Th3),
    _Th5 = al_cons(['v-mov', 19, 24], _Th4),
    _Th6 = al_cons(xa_r4a_r3(1319146496, 19, 16, 20), _Th5),
    _Th7 = al_cons(xa_r4a_r3(1319146496, 19, 17, 21), _Th6),
    _Th8 = al_cons(xa_r4a_r3(1319146496, 19, 18, 22), _Th7),
    _Th9 = al_cons(xa_r4a_r2(1328546816, 19, 19), _Th8),
    _Th10 = al_cons(xa_r4a_r2(Nop, 28, 19), _Th9),
    _Th11 = al_cons(['v-mov', 19, 25], _Th10),
    _Th12 = al_cons(xa_r4a_r3(1319146496, 19, 16, 26), _Th11),
    _Th13 = al_cons(xa_r4a_r3(1319146496, 19, 17, 27), _Th12),
    _Th14 = al_cons(xa_r4a_r3(1319146496, 19, 18, 24), _Th13),
    _Th15 = al_cons(xa_r4a_r2(1328546816, 19, 19), _Th14),
    _Th16 = al_cons(xa_r4a_r2(Nop, 29, 19), _Th15),
    _Th17 = al_cons(['v-mov', 19, 25], _Th16),
    _Th18 = al_cons(xa_r4a_r3(1319146496, 19, 16, 24), _Th17),
    _Th19 = al_cons(xa_r4a_r3(1319146496, 19, 17, 23), _Th18),
    _Th20 = al_cons(xa_r4a_r3(1319146496, 19, 18, 31), _Th19),
    _Th21 = al_cons(xa_r4a_r2(1328546816, 19, 19), _Th20),
    al_cons(xa_r4a_r2(Nop, 30, 19), _Th21).

%% Shared NEON RGB->YCbCr 8-pixel half-step from (v0=R, v1=G, v2=B 16b) -> v6=Y(16b), v7=Cb(16b), [sp+cr-off]=Cr(8b).
% local
xa_r5a_ycc_row8(IsHi, CrOff, A) ->
    Uop = case al_truthy(IsHi) of
        true -> 1862837248;
        false -> 789095424
    end,
    Qop = case al_truthy(IsHi) of
        true -> 1847666688;
        false -> 773924864
    end,
    _Th1_1 = xa_r5a_ycc4_half(
        true,
        xa_r5a_ycc4_half(
            nil,
            begin
                _Th1 = A,
                _Th2 = al_cons(xa_r4a_r2(Uop, 3, 0), _Th1),
                _Th3 = al_cons(xa_r4a_r2(Uop, 4, 1), _Th2),
                al_cons(xa_r4a_r2(Uop, 5, 2), _Th3)
            end
        )
    ),
    _Th2_1 = al_cons(xa_r4a_r2(Qop, 6, 28), _Th1_1),
    _Th3_1 = al_cons(xa_r4a_r2(Qop, 7, 29), _Th2_1),
    _Th4 = al_cons(xa_r4a_r2(773924864, 3, 30), _Th3_1),
    al_cons([
    'str-d',
    3,
    31,
    case al_truthy(IsHi) of
        true -> (CrOff + 8);
        false -> CrOff
    end
], _Th4).

%% Hoist BT.601 RGB->YCbCr constants into v20..v27, v31.
% local
xa_r5a_hoist_rgb_ycc(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_r5a_dup_s4_full(20, 19595, _Th1),
    _Th3 = xa_r5a_dup_s4_full(21, 38470, _Th2),
    _Th4 = xa_r5a_dup_s4_full(22, 7471, _Th3),
    _Th5 = xa_r5a_dup_s4_full(23, -27439, _Th4),
    _Th6 = xa_r5a_dup_s4_full(24, 32768, _Th5),
    _Th7 = xa_r5a_dup_s4_full(25, 8421375, _Th6),
    _Th8 = xa_r5a_dup_s4_full(26, -11059, _Th7),
    _Th9 = xa_r5a_dup_s4_full(27, -21709, _Th8),
    xa_r5a_dup_s4_full(31, -5329, _Th9).

%% Emit AArch64 NEON single-row color kernels: flt 9 bpp=3/4 (1:1 YCbCr->RGB24/RGBA32),
%% flt 10 bpp=3/4 (4:2:0 fancy row YCbCr->RGB24/RGBA32), and flt 11 bpp=11 (RGB24->4:2:0 strip pair).
%% Entry: x0=flt, x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
% local
xa_r5a_color_row_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(['cmp-i', 0, 9], _Th1),
    _Th3 = al_cons([bcond, "eq", ".Lr5a_c9"], _Th2),
    _Th4 = al_cons(['cmp-i', 0, 11], _Th3),
    _Th5 = al_cons([bcond, "eq", ".Lr5a_c11"], _Th4),
    _Th6 = al_cons(['cmp-i', 0, 10], _Th5),
    _Th7 = al_cons([bcond, "ne", ".Lr5a_col_z"], _Th6),
    _Th8 = al_cons(['cmp-i', 5, 13], _Th7),
    _Th9 = al_cons([bcond, "eq", ".Lr5a_nv12"], _Th8),
    _Th10 = al_cons(['cmp-i', 5, 3], _Th9),
    _Th11 = al_cons([bcond, "eq", ".Lr5a_c10r"], _Th10),
    _Th12 = al_cons(['cmp-i', 5, 4], _Th11),
    _Th13 = al_cons([bcond, "ne", ".Lr5a_color"], _Th12),
    _Th14 = al_cons([lbl, ".Lr5a_c10r"], _Th13),
    _Th15 = al_cons(['add-i', 8, 4, 1], _Th14),
    _Th16 = al_cons([ubfm, 8, 8, 1, 63], _Th15),
    _Th17 = al_cons(['cmp-i', 8, 10], _Th16),
    _Th18 = al_cons([bcond, "lo", ".Lr5a_col_z"], _Th17),
    _Th19 = al_cons(['cmp-i', 4, 20], _Th18),
    _Th20 = al_cons([bcond, "lo", ".Lr5a_col_z"], _Th19),
    _Th21 = al_cons(['sub-i', 6, 8, 2], _Th20),
    _Th22 = al_cons([ubfm, 6, 6, 3, 63], _Th21),
    _Th23 = al_cons([ubfm, 6, 6, 60, 59], _Th22),
    _Th24 = al_cons(['sub-i', 7, 4, 4], _Th23),
    _Th25 = al_cons([ubfm, 7, 7, 4, 63], _Th24),
    _Th26 = al_cons([ubfm, 7, 7, 60, 59], _Th25),
    _Th27 = al_cons(['cmp-r', 7, 6], _Th26),
    _Th28 = al_cons([bcond, "hs", ".Lr5a_c10m"], _Th27),
    _Th29 = al_cons(['mov-rr', 6, 7], _Th28),
    _Th30 = al_cons([lbl, ".Lr5a_c10m"], _Th29),
    _Th31 = al_cons([cbz, 6, ".Lr5a_col_z"], _Th30),
    _Th32 = al_cons(['add-r', 9, 3, 8], _Th31),
    _Th33 = al_cons(['add-r', 10, 9, 8], _Th32),
    _Th34 = al_cons(['add-r', 11, 10, 8], _Th33),
    _Th35 = al_cons(['add-i', 2, 2, 2], _Th34),
    _Th36 = al_cons(['mov-rr', 12, 6], _Th35),
    _Th37 = al_cons(['cmp-i', 5, 3], _Th36),
    _Th38 = al_cons([bcond, "eq", ".Lr5a_c10a3"], _Th37),
    _Th39 = al_cons(['add-i', 1, 1, 8], _Th38),
    _Th40 = al_cons([b, ".Lr5a_c10h"], _Th39),
    _Th41 = al_cons([lbl, ".Lr5a_c10a3"], _Th40),
    _Th42 = al_cons(['add-i', 1, 1, 6], _Th41),
    _Th43 = al_cons([lbl, ".Lr5a_c10h"], _Th42),
    _Th44 = xa_r5a_dup_s4_full(20, 91881, _Th43),
    _Th45 = xa_r5a_dup_s4_full(21, -22554, _Th44),
    _Th46 = xa_r5a_dup_s4_full(22, -46802, _Th45),
    _Th47 = xa_r5a_dup_s4_full(23, 116130, _Th46),
    _Th48 = xa_r5a_dup_s4_full(24, 32768, _Th47),
    _Th49 = al_cons([movz, 14, 128, 0], _Th48),
    _Th50 = al_cons(xa_r4a_r2(1308756992, 26, 14), _Th49),
    _Th51 = al_cons([movz, 14, 8, 0], _Th50),
    _Th52 = al_cons(xa_r4a_r2(1308756992, 27, 14), _Th51),
    _Th53 = al_cons([movn, 13, 0, 0], _Th52),
    _Th54 = al_cons([movz, 14, 255, 0], _Th53),
    _Th55 = al_cons(xa_r4a_r2(1308691456, 19, 14), _Th54),
    _Th56 = al_cons([lbl, ".Lr5a_c10lp"], _Th55),
    _Th57 = xa_r5a_fancy_ch(3, 9, 4, 5, true, _Th56),
    _Th58 = xa_r5a_fancy_ch(10, 11, 6, 7, true, _Th57),
    _Th59 = al_cons(xa_r4a_r2(1019282432, 0, 2), _Th58),
    _Th60 = al_cons(xa_r4a_r2(1862837248, 1, 0), _Th59),
    _Th61 = al_cons(xa_r4a_r2(789095424, 0, 0), _Th60),
    _Th62 = xa_r5a_jpeg_ycc8(0, 4, 6, _Th61),
    _Th63 = al_cons(xa_r4a_r2(773924864, 16, 28), _Th62),
    _Th64 = al_cons(xa_r4a_r2(773924864, 17, 29), _Th63),
    _Th65 = al_cons(xa_r4a_r2(773924864, 18, 30), _Th64),
    _Th66 = xa_r5a_jpeg_ycc8(1, 5, 7, _Th65),
    _Th67 = al_cons(xa_r4a_r2(1847666688, 16, 28), _Th66),
    _Th68 = al_cons(xa_r4a_r2(1847666688, 17, 29), _Th67),
    _Th69 = al_cons(xa_r4a_r2(1847666688, 18, 30), _Th68),
    _Th70 = al_cons(['cmp-i', 5, 4], _Th69),
    _Th71 = al_cons([bcond, "eq", ".Lr5a_c10s4"], _Th70),
    _Th72 = al_cons(['raw-u32', 1285505072], _Th71),
    _Th73 = al_cons([b, ".Lr5a_c10nx"], _Th72),
    _Th74 = al_cons([lbl, ".Lr5a_c10s4"], _Th73),
    _Th75 = al_cons(['raw-u32', 1285488688], _Th74),
    _Th76 = al_cons([lbl, ".Lr5a_c10nx"], _Th75),
    _Th77 = al_cons(['add-i', 3, 3, 8], _Th76),
    _Th78 = al_cons(['add-i', 9, 9, 8], _Th77),
    _Th79 = al_cons(['add-i', 10, 10, 8], _Th78),
    _Th80 = al_cons(['add-i', 11, 11, 8], _Th79),
    _Th81 = al_cons(['sub-i', 12, 12, 16], _Th80),
    _Th82 = al_cons([cbnz, 12, ".Lr5a_c10lp"], _Th81),
    _Th83 = al_cons(['mov-rr', 0, 6], _Th82),
    _Th84 = al_cons([b, ".Lr5a_col_r"], _Th83),
    _Th85 = al_cons([lbl, ".Lr5a_c9"], _Th84),
    _Th86 = al_cons(['cmp-i', 5, 3], _Th85),
    _Th87 = al_cons([bcond, "eq", ".Lr5a_c9ok"], _Th86),
    _Th88 = al_cons(['cmp-i', 5, 4], _Th87),
    _Th89 = al_cons([bcond, "ne", ".Lr5a_col_z"], _Th88),
    _Th90 = al_cons([lbl, ".Lr5a_c9ok"], _Th89),
    _Th91 = al_cons([ubfm, 6, 4, 4, 63], _Th90),
    _Th92 = al_cons([ubfm, 6, 6, 60, 59], _Th91),
    _Th93 = al_cons([cbz, 6, ".Lr5a_col_z"], _Th92),
    _Th94 = al_cons(['add-r', 9, 3, 4], _Th93),
    _Th95 = al_cons(['mov-rr', 12, 6], _Th94),
    _Th96 = xa_r5a_dup_s4_full(20, 91881, _Th95),
    _Th97 = xa_r5a_dup_s4_full(21, -22554, _Th96),
    _Th98 = xa_r5a_dup_s4_full(22, -46802, _Th97),
    _Th99 = xa_r5a_dup_s4_full(23, 116130, _Th98),
    _Th100 = xa_r5a_dup_s4_full(24, 32768, _Th99),
    _Th101 = al_cons([movz, 14, 128, 0], _Th100),
    _Th102 = al_cons(xa_r4a_r2(1308756992, 26, 14), _Th101),
    _Th103 = al_cons([movz, 14, 255, 0], _Th102),
    _Th104 = al_cons(xa_r4a_r2(1308691456, 19, 14), _Th103),
    _Th105 = al_cons([lbl, ".Lr5a_c9lp"], _Th104),
    _Th106 = al_cons(xa_r4a_r2(1019282432, 0, 2), _Th105),
    _Th107 = al_cons(xa_r4a_r2(1862837248, 1, 0), _Th106),
    _Th108 = al_cons(xa_r4a_r2(789095424, 0, 0), _Th107),
    _Th109 = al_cons(xa_r4a_r2(1019282432, 4, 3), _Th108),
    _Th110 = al_cons(xa_r4a_r2(1862837248, 5, 4), _Th109),
    _Th111 = al_cons(xa_r4a_r2(789095424, 4, 4), _Th110),
    _Th112 = al_cons(['v-sub', h8, 4, 4, 26], _Th111),
    _Th113 = al_cons(['v-sub', h8, 5, 5, 26], _Th112),
    _Th114 = al_cons(xa_r4a_r2(1019282432, 6, 9), _Th113),
    _Th115 = al_cons(xa_r4a_r2(1862837248, 7, 6), _Th114),
    _Th116 = al_cons(xa_r4a_r2(789095424, 6, 6), _Th115),
    _Th117 = al_cons(['v-sub', h8, 6, 6, 26], _Th116),
    _Th118 = al_cons(['v-sub', h8, 7, 7, 26], _Th117),
    _Th119 = xa_r5a_jpeg_ycc8(0, 4, 6, _Th118),
    _Th120 = al_cons(xa_r4a_r2(773924864, 16, 28), _Th119),
    _Th121 = al_cons(xa_r4a_r2(773924864, 17, 29), _Th120),
    _Th122 = al_cons(xa_r4a_r2(773924864, 18, 30), _Th121),
    _Th123 = xa_r5a_jpeg_ycc8(1, 5, 7, _Th122),
    _Th124 = al_cons(xa_r4a_r2(1847666688, 16, 28), _Th123),
    _Th125 = al_cons(xa_r4a_r2(1847666688, 17, 29), _Th124),
    _Th126 = al_cons(xa_r4a_r2(1847666688, 18, 30), _Th125),
    _Th127 = al_cons(['cmp-i', 5, 4], _Th126),
    _Th128 = al_cons([bcond, "eq", ".Lr5a_c9s4"], _Th127),
    _Th129 = al_cons(['raw-u32', 1285505072], _Th128),
    _Th130 = al_cons([b, ".Lr5a_c9nx"], _Th129),
    _Th131 = al_cons([lbl, ".Lr5a_c9s4"], _Th130),
    _Th132 = al_cons(['raw-u32', 1285488688], _Th131),
    _Th133 = al_cons([lbl, ".Lr5a_c9nx"], _Th132),
    _Th134 = al_cons(['sub-i', 12, 12, 16], _Th133),
    _Th135 = al_cons([cbnz, 12, ".Lr5a_c9lp"], _Th134),
    _Th136 = al_cons(['mov-rr', 0, 6], _Th135),
    al_cons([b, ".Lr5a_col_r"], _Th136).

%% Emit AArch64 NEON `flt 11 bpp=11` RGB24 -> 4:2:0 YCbCr strip pair (16px/iter, exact +1/+2 chroma bias).
%% Entry: x1=y0p, x2=s0p, x3=s1p, x4=rb, x5=bpp, x15=fbm>>12 (bits 0..3=cr, bits 4..27=pw_s).
% local
xa_r5a_color_rgb420_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_c11"], _Th1),
    _Th3 = al_cons(['cmp-i', 5, 11], _Th2),
    _Th4 = al_cons([bcond, "ne", ".Lr5a_col_z"], _Th3),
    _Th5 = al_cons([ubfm, 17, 4, 4, 63], _Th4),
    _Th6 = al_cons([ubfm, 17, 17, 60, 59], _Th5),
    _Th7 = al_cons([cbz, 17, ".Lr5a_col_z"], _Th6),
    _Th8 = al_cons(['sub-i', 31, 31, 64], _Th7),
    _Th9 = al_cons([ubfm, 7, 15, 0, 3], _Th8),
    _Th10 = al_cons([ubfm, 8, 15, 4, 27], _Th9),
    _Th11 = al_cons(['add-r', 9, 1, 8], _Th10),
    _Th12 = al_cons([mul, 10, 7, 8], _Th11),
    _Th13 = al_cons(['sub-r', 10, 1, 10], _Th12),
    _Th14 = al_cons([mul, 11, 7, 8], _Th13),
    _Th15 = al_cons(['sub-r', 10, 10, 11], _Th14),
    _Th16 = al_cons(['add-r-lsl', 10, 10, 8, 4], _Th15),
    _Th17 = al_cons([ubfm, 11, 8, 1, 63], _Th16),
    _Th18 = al_cons([mul, 11, 7, 11], _Th17),
    _Th19 = al_cons(['add-r', 10, 10, 11], _Th18),
    _Th20 = al_cons(['add-r-lsl', 11, 10, 8, 2], _Th19),
    _Th21 = xa_r5a_hoist_rgb_ycc(_Th20),
    _Th22 = al_cons(['mov-rr', 12, 17], _Th21),
    _Th23 = al_cons([lbl, ".Lr5a_c11lp"], _Th22),
    _Th24 = al_cons(['mov-rr', 6, 2], _Th23),
    _Th25 = al_cons(['raw-u32', 1279279296], _Th24),
    _Th26 = xa_r5a_ycc_row8(nil, 16, _Th25),
    _Th27 = xa_r5a_ycc_row8(true, 16, _Th26),
    _Th28 = al_cons(['str-q', 6, 1, 0], _Th27),
    _Th29 = al_cons(['str-q', 7, 31, 0], _Th28),
    _Th30 = al_cons(['mov-rr', 6, 3], _Th29),
    _Th31 = al_cons(['raw-u32', 1279279296], _Th30),
    _Th32 = xa_r5a_ycc_row8(nil, 48, _Th31),
    _Th33 = xa_r5a_ycc_row8(true, 48, _Th32),
    _Th34 = al_cons(['str-q', 6, 9, 0], _Th33),
    _Th35 = al_cons(['str-q', 7, 31, 32], _Th34),
    _Th36 = al_cons([movz, 13, 0, 0], _Th35),
    _Th37 = al_cons([lbl, ".Lr5a_c11c"], _Th36),
    _Th38 = al_cons(['add-i', 14, 31, 0], _Th37),
    _Th39 = al_cons(['add-r-lsl', 14, 14, 13, 1], _Th38),
    _Th40 = al_cons(['ldr-b', 0, 14, 0], _Th39),
    _Th41 = al_cons(['ldr-b', 15, 14, 1], _Th40),
    _Th42 = al_cons(['add-r', 0, 0, 15], _Th41),
    _Th43 = al_cons(['ldr-b', 15, 14, 32], _Th42),
    _Th44 = al_cons(['add-r', 0, 0, 15], _Th43),
    _Th45 = al_cons(['ldr-b', 15, 14, 33], _Th44),
    _Th46 = al_cons(['add-r', 0, 0, 15], _Th45),
    _Th47 = al_cons([ubfm, 15, 13, 0, 0], _Th46),
    _Th48 = al_cons(['add-i', 15, 15, 1], _Th47),
    _Th49 = al_cons(['add-r', 0, 0, 15], _Th48),
    _Th50 = al_cons([ubfm, 0, 0, 2, 63], _Th49),
    _Th51 = al_cons(['str-rb', 0, 10, 13, 0], _Th50),
    _Th52 = al_cons(['ldr-b', 0, 14, 16], _Th51),
    _Th53 = al_cons(['ldr-b', 15, 14, 17], _Th52),
    _Th54 = al_cons(['add-r', 0, 0, 15], _Th53),
    _Th55 = al_cons(['ldr-b', 15, 14, 48], _Th54),
    _Th56 = al_cons(['add-r', 0, 0, 15], _Th55),
    _Th57 = al_cons(['ldr-b', 15, 14, 49], _Th56),
    _Th58 = al_cons(['add-r', 0, 0, 15], _Th57),
    _Th59 = al_cons([ubfm, 15, 13, 0, 0], _Th58),
    _Th60 = al_cons(['add-i', 15, 15, 1], _Th59),
    _Th61 = al_cons(['add-r', 0, 0, 15], _Th60),
    _Th62 = al_cons([ubfm, 0, 0, 2, 63], _Th61),
    _Th63 = al_cons(['str-rb', 0, 11, 13, 0], _Th62),
    _Th64 = al_cons(['add-i', 13, 13, 1], _Th63),
    _Th65 = al_cons(['cmp-i', 13, 8], _Th64),
    _Th66 = al_cons([bcond, "lo", ".Lr5a_c11c"], _Th65),
    _Th67 = al_cons(['add-i', 1, 1, 16], _Th66),
    _Th68 = al_cons(['add-i', 9, 9, 16], _Th67),
    _Th69 = al_cons(['add-i', 2, 2, 48], _Th68),
    _Th70 = al_cons(['add-i', 3, 3, 48], _Th69),
    _Th71 = al_cons(['add-i', 10, 10, 8], _Th70),
    _Th72 = al_cons(['add-i', 11, 11, 8], _Th71),
    _Th73 = al_cons(['sub-i', 12, 12, 16], _Th72),
    _Th74 = al_cons([cbnz, 12, ".Lr5a_c11lp"], _Th73),
    _Th75 = al_cons(['add-i', 31, 31, 64], _Th74),
    _Th76 = al_cons(['mov-rr', 0, 17], _Th75),
    al_cons([b, ".Lr5a_col_r"], _Th76).

%% Helper: emit AArch64 block address & table setup for flt=16 modes 0..3 (4:2:0 1/1..1/8), 4 (4:4:4), 5 (4:2:2), 6 (Gray).
% local
xa_r5a_jdec_blk_addr(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_jdb_lp"], _Th1),
    _Th3 = al_cons(['ldr-x', 1, 31, 512], _Th2),
    _Th4 = al_cons(['ldr-x', 7, 31, 616], _Th3),
    _Th5 = al_cons(['ldr-x', 9, 31, 744], _Th4),
    _Th6 = al_cons(['cmp-i', 9, 4], _Th5),
    _Th7 = al_cons([bcond, "hs", ".Lr5a_jdb_ext"], _Th6),
    _Th8 = al_cons(['cmp-i', 7, 4], _Th7),
    _Th9 = al_cons([bcond, "hs", ".Lr5a_jdb_c"], _Th8),
    _Th10 = al_cons([movz, 10, 4, 0], _Th9),
    _Th11 = al_cons(['sub-r', 10, 10, 9], _Th10),
    _Th12 = al_cons([lslv, 0, 26, 10], _Th11),
    _Th13 = al_cons(['add-r', 6, 19, 0], _Th12),
    _Th14 = al_cons(['sub-i', 10, 10, 1], _Th13),
    _Th15 = al_cons([movz, 2, 1, 0], _Th14),
    _Th16 = al_cons([lslv, 2, 2, 10], _Th15),
    _Th17 = al_cons(['str-x', 2, 31, 752], _Th16),
    _Th18 = al_cons([ubfm, 2, 7, 0, 0], _Th17),
    _Th19 = al_cons([lslv, 2, 2, 10], _Th18),
    _Th20 = al_cons(['add-r', 6, 6, 2], _Th19),
    _Th21 = al_cons(['cmp-i', 7, 2], _Th20),
    _Th22 = al_cons([bcond, "lo", ".Lr5a_jdb_y0"], _Th21),
    _Th23 = al_cons([lslv, 2, 1, 10], _Th22),
    _Th24 = al_cons(['add-r', 6, 6, 2], _Th23),
    _Th25 = al_cons([lbl, ".Lr5a_jdb_y0"], _Th24),
    _Th26 = al_cons(['str-x', 6, 31, 632], _Th25),
    _Th27 = al_cons(['str-x', 1, 31, 640], _Th26),
    _Th28 = al_cons([movz, 2, 0, 0], _Th27),
    _Th29 = al_cons(['str-x', 2, 31, 624], _Th28),
    _Th30 = al_cons(['add-i12', 2, 21, 4], _Th29),
    _Th31 = al_cons(['str-x', 2, 31, 648], _Th30),
    _Th32 = al_cons(['str-x', 21, 31, 656], _Th31),
    _Th33 = al_cons(['add-i12', 2, 21, 4], _Th32),
    _Th34 = al_cons(['add-i', 2, 2, 512], _Th33),
    _Th35 = al_cons(['str-x', 2, 31, 664], _Th34),
    _Th36 = al_cons([b, ".Lr5a_jdb_go"], _Th35),
    _Th37 = al_cons([lbl, ".Lr5a_jdb_ext"], _Th36),
    _Th38 = al_cons([movz, 2, 8, 0], _Th37),
    _Th39 = al_cons(['str-x', 2, 31, 752], _Th38),
    _Th40 = al_cons(['cmp-i', 9, 5], _Th39),
    _Th41 = al_cons([bcond, "eq", ".Lr5a_jdb_m5"], _Th40),
    _Th42 = al_cons(['add-r-lsl', 6, 19, 26, 3], _Th41),
    _Th43 = al_cons([cbz, 7, ".Lr5a_jdb_y0"], _Th42),
    _Th44 = al_cons(['add-r-lsl', 6, 6, 1, 3], _Th43),
    _Th45 = al_cons(['cmp-i', 7, 1], _Th44),
    _Th46 = al_cons([bcond, "eq", ".Lr5a_jdb_m41"], _Th45),
    _Th47 = al_cons(['add-r', 6, 6, 1], _Th46),
    _Th48 = al_cons([lbl, ".Lr5a_jdb_m41"], _Th47),
    _Th49 = al_cons(['add-r', 1, 1, 1], _Th48),
    _Th50 = al_cons(['add-i', 7, 7, 3], _Th49),
    _Th51 = al_cons([b, ".Lr5a_jdb_c2"], _Th50),
    _Th52 = al_cons([lbl, ".Lr5a_jdb_m5"], _Th51),
    _Th53 = al_cons(['cmp-i', 7, 2], _Th52),
    _Th54 = al_cons([bcond, "hs", ".Lr5a_jdb_m5c"], _Th53),
    _Th55 = al_cons(['add-r-lsl', 6, 19, 26, 4], _Th54),
    _Th56 = al_cons(['add-r-lsl', 6, 6, 7, 3], _Th55),
    _Th57 = al_cons([b, ".Lr5a_jdb_y0"], _Th56),
    _Th58 = al_cons([lbl, ".Lr5a_jdb_m5c"], _Th57),
    _Th59 = al_cons(['add-r-lsl', 6, 19, 26, 3], _Th58),
    _Th60 = al_cons(['add-r-lsl', 6, 6, 1, 3], _Th59),
    _Th61 = al_cons(['cmp-i', 7, 2], _Th60),
    _Th62 = al_cons([bcond, "eq", ".Lr5a_jdb_m51"], _Th61),
    _Th63 = al_cons(['add-r-lsl', 6, 6, 1, 2], _Th62),
    _Th64 = al_cons([lbl, ".Lr5a_jdb_m51"], _Th63),
    _Th65 = al_cons([ubfm, 1, 1, 1, 63], _Th64),
    _Th66 = al_cons(['add-i', 7, 7, 2], _Th65),
    _Th67 = al_cons([b, ".Lr5a_jdb_c2"], _Th66),
    _Th68 = al_cons([lbl, ".Lr5a_jdb_c"], _Th67),
    _Th69 = al_cons([cbnz, 9, ".Lr5a_jdb_cs"], _Th68),
    _Th70 = al_cons(['add-r-lsl', 6, 19, 26, 3], _Th69),
    _Th71 = al_cons(['add-r-lsl', 6, 6, 1, 4], _Th70),
    _Th72 = al_cons(['cmp-i', 7, 4], _Th71),
    _Th73 = al_cons([bcond, "eq", ".Lr5a_jdb_cb"], _Th72),
    _Th74 = al_cons(['add-r-lsl', 6, 6, 1, 2], _Th73),
    _Th75 = al_cons([lbl, ".Lr5a_jdb_cb"], _Th74),
    _Th76 = al_cons([ubfm, 1, 1, 1, 63], _Th75),
    _Th77 = al_cons([movz, 2, 8, 0], _Th76),
    _Th78 = al_cons(['str-x', 2, 31, 752], _Th77),
    _Th79 = al_cons([b, ".Lr5a_jdb_c2"], _Th78),
    _Th80 = al_cons([lbl, ".Lr5a_jdb_cs"], _Th79),
    _Th81 = al_cons([movz, 10, 4, 0], _Th80),
    _Th82 = al_cons(['sub-r', 10, 10, 9], _Th81),
    _Th83 = al_cons([lslv, 0, 26, 10], _Th82),
    _Th84 = al_cons(['add-r', 6, 19, 0], _Th83),
    _Th85 = al_cons([lslv, 2, 1, 10], _Th84),
    _Th86 = al_cons(['add-r', 6, 6, 2], _Th85),
    _Th87 = al_cons(['cmp-i', 7, 4], _Th86),
    _Th88 = al_cons([bcond, "eq", ".Lr5a_jdb_cs1"], _Th87),
    _Th89 = al_cons(['add-r', 6, 6, 1], _Th88),
    _Th90 = al_cons([lbl, ".Lr5a_jdb_cs1"], _Th89),
    _Th91 = al_cons([movz, 2, 1, 0], _Th90),
    _Th92 = al_cons([lslv, 2, 2, 10], _Th91),
    _Th93 = al_cons(['str-x', 2, 31, 752], _Th92),
    _Th94 = al_cons(['add-r', 1, 1, 1], _Th93),
    _Th95 = al_cons([lbl, ".Lr5a_jdb_c2"], _Th94),
    _Th96 = al_cons(['str-x', 6, 31, 632], _Th95),
    _Th97 = al_cons(['str-x', 1, 31, 640], _Th96),
    _Th98 = al_cons(['sub-i', 7, 7, 3], _Th97),
    _Th99 = al_cons(['str-x', 7, 31, 624], _Th98),
    _Th100 = al_cons(['add-i12', 2, 21, 4], _Th99),
    _Th101 = al_cons(['add-i', 2, 2, 256], _Th100),
    _Th102 = al_cons(['str-x', 2, 31, 648], _Th101),
    _Th103 = al_cons(['add-i12', 2, 21, 2], _Th102),
    _Th104 = al_cons(['str-x', 2, 31, 656], _Th103),
    _Th105 = al_cons(['add-i12', 2, 21, 4], _Th104),
    _Th106 = al_cons(['add-i', 2, 2, 1536], _Th105),
    _Th107 = al_cons(['str-x', 2, 31, 664], _Th106),
    al_cons([lbl, ".Lr5a_jdb_go"], _Th107).

%% In-register 4x4 s32 NEON transpose: (va,vb,vc,vd) -> transposed in place using scratch (t0,t1,t2,t3).
% local
xa_r5a_trn4x4(Acc, A, B, C, D, T0, T1, T2, T3) ->
    _Th1 = Acc,
    _Th2 = al_cons(xa_r4a_r3(1317021696, T0, A, B), _Th1),
    _Th3 = al_cons(xa_r4a_r3(1317038080, T1, A, B), _Th2),
    _Th4 = al_cons(xa_r4a_r3(1317021696, T2, C, D), _Th3),
    _Th5 = al_cons(xa_r4a_r3(1317038080, T3, C, D), _Th4),
    _Th6 = al_cons(xa_r4a_r3(1321216000, A, T0, T2), _Th5),
    _Th7 = al_cons(xa_r4a_r3(1321216000, B, T1, T3), _Th6),
    _Th8 = al_cons(xa_r4a_r3(1321232384, C, T0, T2), _Th7),
    al_cons(xa_r4a_r3(1321232384, D, T1, T3), _Th8).

%% Load 4x4 s32 quadrant from [sp+src+0,32,64,96], transpose via NEON trn1/trn2, store to [sp+dst+0,32,64,96].
% local
xa_r5a_trn_quad(Acc, Src, Dst) ->
    _Th1_1 = xa_r5a_trn4x4(
        begin
            _Th1 = Acc,
            _Th2 = al_cons(['ldr-q', 0, 31, Src], _Th1),
            _Th3 = al_cons(['ldr-q', 1, 31, (Src + 32)], _Th2),
            _Th4 = al_cons(['ldr-q', 2, 31, (Src + 64)], _Th3),
            al_cons(['ldr-q', 3, 31, (Src + 96)], _Th4)
        end,
        0,
        1,
        2,
        3,
        4,
        5,
        6,
        7
    ),
    _Th2_1 = al_cons(['str-q', 0, 31, Dst], _Th1_1),
    _Th3_1 = al_cons(['str-q', 1, 31, (Dst + 32)], _Th2_1),
    _Th4_1 = al_cons(['str-q', 2, 31, (Dst + 64)], _Th3_1),
    al_cons(['str-q', 3, 31, (Dst + 96)], _Th4_1).

%% Emit NEON 4-row clamp-and-store for 8x8 IDCT (rows from [sp+off] cols 0..3 & [sp+off+128] cols 4..7 -> [x0], stride x1).
% local
xa_r5a_idct_st8_half(Acc, Off) ->
    A0 = xa_r5a_trn4x4(
        begin
            _Th1 = Acc,
            _Th2 = al_cons(['ldr-q', 0, 31, Off], _Th1),
            _Th3 = al_cons(['ldr-q', 1, 31, (Off + 32)], _Th2),
            _Th4 = al_cons(['ldr-q', 2, 31, (Off + 64)], _Th3),
            al_cons(['ldr-q', 3, 31, (Off + 96)], _Th4)
        end,
        0,
        1,
        2,
        3,
        4,
        5,
        6,
        7
    ),
    A1 = xa_r5a_trn4x4(
        begin
            _Th1_1 = A0,
            _Th2_1 = al_cons(['ldr-q', 16, 31, (Off + 128)], _Th1_1),
            _Th3_1 = al_cons(['ldr-q', 17, 31, (Off + 160)], _Th2_1),
            _Th4_1 = al_cons(['ldr-q', 18, 31, (Off + 192)], _Th3_1),
            al_cons(['ldr-q', 19, 31, (Off + 224)], _Th4_1)
        end,
        16,
        17,
        18,
        19,
        4,
        5,
        6,
        7
    ),
    Row = fun(A, Lo, Hi) -> _Th1_2 = A,
        _Th2_2 = al_cons(['v-add', s4, Lo, Lo, 27], _Th1_2),
        _Th3_2 = al_cons(['v-add', s4, Hi, Hi, 27], _Th2_2),
        _Th4_2 = al_cons(xa_r4a_r2(241256448, 20, Lo), _Th3_2),
        _Th5 = al_cons(xa_r4a_r2(1314998272, 20, Hi), _Th4_2),
        _Th6 = al_cons(xa_r4a_r2(773924864, 20, 20), _Th5),
        _Th7 = al_cons(['str-d', 20, 0, 0], _Th6),
        al_cons(['add-r', 0, 0, 1], _Th7) end,
    Row(Row(Row(Row(A1, 0, 16), 1, 17), 2, 18), 3, 19).

%% Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s).
% local
xa_r5a_idct_st4(Acc) ->
    B0 = xa_r5a_trn4x4(
        begin
            _Th1 = Acc,
            _Th2 = al_cons(['ldr-q', 0, 31, 0], _Th1),
            _Th3 = al_cons(['ldr-q', 1, 31, 32], _Th2),
            _Th4 = al_cons(['ldr-q', 2, 31, 64], _Th3),
            al_cons(['ldr-q', 3, 31, 96], _Th4)
        end,
        0,
        1,
        2,
        3,
        4,
        5,
        6,
        7
    ),
    R4 = fun(A, Vr) -> _Th1_1 = A,
        _Th2_1 = al_cons(['v-add', s4, Vr, Vr, 27], _Th1_1),
        _Th3_1 = al_cons(xa_r4a_r2(241256448, 20, Vr), _Th2_1),
        _Th4_1 = al_cons(xa_r4a_r2(773924864, 20, 20), _Th3_1),
        _Th5 = al_cons(['raw-u32', 3170893844], _Th4_1),
        al_cons(['add-r', 0, 0, 1], _Th5) end,
    R4(R4(R4(R4(B0, 0), 1), 2), 3).

%% Emit NEON 8x8 u8 block load - 128 + transpose into [sp+256..511] (replaces 64-iter scalar load loop in flt 15!).
% local
xa_r5a_jenc_ld8x8_neon(Acc) ->
    Half = fun(A, Dst0, Dst4) -> A0 = begin
            _Th1 = A,
            _Th2 = al_cons(['ldr-d', 0, 6, 0], _Th1),
            _Th3 = al_cons(['add-r', 6, 6, 8], _Th2),
            _Th4 = al_cons(['ldr-d', 1, 6, 0], _Th3),
            _Th5 = al_cons(['add-r', 6, 6, 8], _Th4),
            _Th6 = al_cons(['ldr-d', 2, 6, 0], _Th5),
            _Th7 = al_cons(['add-r', 6, 6, 8], _Th6),
            _Th8 = al_cons(['ldr-d', 3, 6, 0], _Th7),
            _Th9 = al_cons(['add-r', 6, 6, 8], _Th8),
            _Th10 = al_cons(xa_r4a_r2(789095424, 0, 0), _Th9),
            _Th11 = al_cons(xa_r4a_r2(789095424, 1, 1), _Th10),
            _Th12 = al_cons(xa_r4a_r2(789095424, 2, 2), _Th11),
            _Th13 = al_cons(xa_r4a_r2(789095424, 3, 3), _Th12),
            _Th14 = al_cons(['v-sub', h8, 0, 0, 26], _Th13),
            _Th15 = al_cons(['v-sub', h8, 1, 1, 26], _Th14),
            _Th16 = al_cons(['v-sub', h8, 2, 2, 26], _Th15),
            _Th17 = al_cons(['v-sub', h8, 3, 3, 26], _Th16),
            _Th18 = al_cons(xa_r4a_r2(1326490624, 16, 0), _Th17),
            _Th19 = al_cons(xa_r4a_r2(1326490624, 17, 1), _Th18),
            _Th20 = al_cons(xa_r4a_r2(1326490624, 18, 2), _Th19),
            _Th21 = al_cons(xa_r4a_r2(1326490624, 19, 3), _Th20),
            _Th22 = al_cons(xa_r4a_r2(252748800, 0, 0), _Th21),
            _Th23 = al_cons(xa_r4a_r2(252748800, 1, 1), _Th22),
            _Th24 = al_cons(xa_r4a_r2(252748800, 2, 2), _Th23),
            al_cons(xa_r4a_r2(252748800, 3, 3), _Th24)
        end,
        A1 = xa_r5a_trn4x4(A0, 0, 1, 2, 3, 4, 5, 6, 7),
        A2 = xa_r5a_trn4x4(A1, 16, 17, 18, 19, 4, 5, 6, 7),
        _Th1_1 = A2,
        _Th2_1 = al_cons(['str-q', 0, 31, Dst0], _Th1_1),
        _Th3_1 = al_cons(['str-q', 1, 31, (Dst0 + 32)], _Th2_1),
        _Th4_1 = al_cons(['str-q', 2, 31, (Dst0 + 64)], _Th3_1),
        _Th5_1 = al_cons(['str-q', 3, 31, (Dst0 + 96)], _Th4_1),
        _Th6_1 = al_cons(['str-q', 16, 31, Dst4], _Th5_1),
        _Th7_1 = al_cons(['str-q', 17, 31, (Dst4 + 32)], _Th6_1),
        _Th8_1 = al_cons(['str-q', 18, 31, (Dst4 + 64)], _Th7_1),
        al_cons(['str-q', 19, 31, (Dst4 + 96)], _Th8_1) end,
    Half(Half(begin
    _Th1_2 = Acc,
    _Th2_2 = al_cons([movz, 10, 128, 0], _Th1_2),
    al_cons(xa_r4a_r2(1308756992, 26, 10), _Th2_2)
end, 256, 384), 272, 400).

%% Emit AArch64 NEON `flt 16` Baseline JPEG MCU-row decoder (modes 0..3=4:2:0 1/1..1/8, 4=4:4:4, 5=4:2:2, 6=Gray).
% local
xa_r5a_jdec_row_onto(Acc) ->
    A0 = xa_r5a_jdec_blk_addr(
        begin
            _Th1 = Acc,
            _Th2 = al_cons([lbl, ".Lr5a_jdec_row"], _Th1),
            _Th3 = al_cons(['sub-i', 31, 31, 768], _Th2),
            _Th4 = al_cons(['str-x', 19, 31, 680], _Th3),
            _Th5 = al_cons(['str-x', 20, 31, 688], _Th4),
            _Th6 = al_cons(['str-x', 21, 31, 696], _Th5),
            _Th7 = al_cons(['str-x', 22, 31, 704], _Th6),
            _Th8 = al_cons(['str-x', 23, 31, 712], _Th7),
            _Th9 = al_cons(['str-x', 24, 31, 720], _Th8),
            _Th10 = al_cons(['str-x', 25, 31, 728], _Th9),
            _Th11 = al_cons(['str-x', 26, 31, 736], _Th10),
            _Th12 = al_cons(['mov-rr', 19, 1], _Th11),
            _Th13 = al_cons(['mov-rr', 20, 2], _Th12),
            _Th14 = al_cons(['mov-rr', 21, 3], _Th13),
            _Th15 = al_cons([ubfm, 0, 15, 0, 3], _Th14),
            _Th16 = al_cons(['str-x', 0, 31, 744], _Th15),
            _Th17 = al_cons([ubfm, 0, 15, 4, 27], _Th16),
            _Th18 = al_cons(['str-x', 0, 31, 512], _Th17),
            _Th19 = al_cons([ubfm, 0, 15, 28, 51], _Th18),
            _Th20 = al_cons(['str-x', 0, 31, 520], _Th19),
            _Th21 = al_cons(['add-r', 8, 19, 4], _Th20),
            _Th22 = al_cons(['str-x', 8, 31, 528], _Th21),
            _Th23 = al_cons(['ldr-x', 22, 8, 0], _Th22),
            _Th24 = al_cons(['add-r', 22, 20, 22], _Th23),
            _Th25 = al_cons(['ldr-x', 24, 8, 8], _Th24),
            _Th26 = al_cons(['ldr-x', 25, 8, 16], _Th25),
            _Th27 = al_cons([cbnz, 25, ".Lr5a_jdi_sh"], _Th26),
            _Th28 = al_cons([movz, 24, 0, 0], _Th27),
            _Th29 = al_cons([b, ".Lr5a_jdi_dn"], _Th28),
            _Th30 = al_cons([lbl, ".Lr5a_jdi_sh"], _Th29),
            _Th31 = al_cons([movz, 1, 64, 0], _Th30),
            _Th32 = al_cons(['sub-r', 1, 1, 25], _Th31),
            _Th33 = al_cons([lslv, 24, 24, 1], _Th32),
            _Th34 = al_cons([lbl, ".Lr5a_jdi_dn"], _Th33),
            _Th35 = al_cons(['ldr-x', 0, 8, 24], _Th34),
            _Th36 = al_cons(['str-x', 0, 31, 592], _Th35),
            _Th37 = al_cons(['ldr-x', 0, 8, 32], _Th36),
            _Th38 = al_cons(['str-x', 0, 31, 600], _Th37),
            _Th39 = al_cons(['ldr-x', 0, 8, 40], _Th38),
            _Th40 = al_cons(['str-x', 0, 31, 608], _Th39),
            _Th41 = al_cons(['ldr-x', 0, 8, 56], _Th40),
            _Th42 = al_cons(['add-r', 0, 20, 0], _Th41),
            _Th43 = al_cons(['str-x', 0, 31, 536], _Th42),
            _Th44 = al_cons(['sub-i', 23, 0, 4], _Th43),
            _Th45 = al_cons([movz, 26, 0, 0], _Th44),
            _Th46 = al_cons([lbl, ".Lr5a_jdm_lp"], _Th45),
            _Th47 = al_cons(['ldr-x', 1, 31, 520], _Th46),
            _Th48 = al_cons(['cmp-r', 26, 1], _Th47),
            _Th49 = al_cons([bcond, "hs", ".Lr5a_jd_ok"], _Th48),
            _Th50 = al_cons(['str-x', 22, 31, 544], _Th49),
            _Th51 = al_cons(['str-x', 24, 31, 552], _Th50),
            _Th52 = al_cons(['str-x', 25, 31, 560], _Th51),
            _Th53 = al_cons(['ldr-x', 0, 31, 592], _Th52),
            _Th54 = al_cons(['str-x', 0, 31, 568], _Th53),
            _Th55 = al_cons(['ldr-x', 0, 31, 600], _Th54),
            _Th56 = al_cons(['str-x', 0, 31, 576], _Th55),
            _Th57 = al_cons(['ldr-x', 0, 31, 608], _Th56),
            _Th58 = al_cons(['str-x', 0, 31, 584], _Th57),
            _Th59 = al_cons([movz, 0, 0, 0], _Th58),
            al_cons(['str-x', 0, 31, 616], _Th59)
        end
    ),
    A1 = xa_r5a_jdec_huff(A0),
    A2 = begin
        _Th1_1 = A1,
        _Th2_1 = al_cons([cbnz, 17, ".Lr5a_jdi_fl"], _Th1_1),
        _Th3_1 = al_cons(['ldr-x', 0, 31, 672], _Th2_1),
        _Th4_1 = al_cons(['add-i', 0, 0, 4], _Th3_1),
        _Th5_1 = al_cons([sbfm, 0, 0, 3, 63], _Th4_1),
        _Th6_1 = al_cons(['add-i', 0, 0, 128], _Th5_1),
        _Th7_1 = al_cons(['cmp-i', 0, 0], _Th6_1),
        _Th8_1 = al_cons([bcond, "ge", ".Lr5a_jdc_lo"], _Th7_1),
        _Th9_1 = al_cons([movz, 0, 0, 0], _Th8_1),
        _Th10_1 = al_cons([lbl, ".Lr5a_jdc_lo"], _Th9_1),
        _Th11_1 = al_cons(['cmp-i', 0, 255], _Th10_1),
        _Th12_1 = al_cons([bcond, "le", ".Lr5a_jdc_hi"], _Th11_1),
        _Th13_1 = al_cons([movz, 0, 255, 0], _Th12_1),
        _Th14_1 = al_cons([lbl, ".Lr5a_jdc_hi"], _Th13_1),
        _Th15_1 = al_cons(xa_r4a_r2(1308691456, 0, 0), _Th14_1),
        _Th16_1 = al_cons(['ldr-x', 6, 31, 632], _Th15_1),
        _Th17_1 = al_cons(['ldr-x', 1, 31, 640], _Th16_1),
        _Th18_1 = al_cons(['ldr-x', 7, 31, 752], _Th17_1),
        _Th19_1 = al_cons(['cmp-i', 7, 1], _Th18_1),
        _Th20_1 = al_cons([bcond, "ne", ".Lr5a_jdc_s2"], _Th19_1),
        _Th21_1 = al_cons(['str-b', 0, 6, 0], _Th20_1),
        _Th22_1 = al_cons([b, ".Lr5a_jdb_nx"], _Th21_1),
        _Th23_1 = al_cons([lbl, ".Lr5a_jdc_s2"], _Th22_1),
        _Th24_1 = al_cons(['cmp-i', 7, 8], _Th23_1),
        _Th25_1 = al_cons([bcond, "eq", ".Lr5a_jdc_st"], _Th24_1),
        _Th26_1 = al_cons(['orr-r-lsl', 0, 0, 0, 8], _Th25_1),
        _Th27_1 = al_cons(['cmp-i', 7, 2], _Th26_1),
        _Th28_1 = al_cons([bcond, "ne", ".Lr5a_jdc_s4"], _Th27_1),
        _Th29_1 = al_cons(['str-h', 0, 6, 0], _Th28_1),
        _Th30_1 = al_cons(['add-r', 6, 6, 1], _Th29_1),
        _Th31_1 = al_cons(['str-h', 0, 6, 0], _Th30_1),
        _Th32_1 = al_cons([b, ".Lr5a_jdb_nx"], _Th31_1),
        _Th33_1 = al_cons([lbl, ".Lr5a_jdc_s4"], _Th32_1),
        _Th34_1 = al_cons(['orr-r-lsl', 0, 0, 0, 16], _Th33_1),
        _Th35_1 = al_cons(['str-w', 0, 6, 0], _Th34_1),
        _Th36_1 = al_cons(['add-r', 6, 6, 1], _Th35_1),
        _Th37_1 = al_cons(['str-w', 0, 6, 0], _Th36_1),
        _Th38_1 = al_cons(['add-r', 6, 6, 1], _Th37_1),
        _Th39_1 = al_cons(['str-w', 0, 6, 0], _Th38_1),
        _Th40_1 = al_cons(['add-r', 6, 6, 1], _Th39_1),
        _Th41_1 = al_cons(['str-w', 0, 6, 0], _Th40_1),
        _Th42_1 = al_cons([b, ".Lr5a_jdb_nx"], _Th41_1),
        _Th43_1 = al_cons([lbl, ".Lr5a_jdc_st"], _Th42_1),
        _Th44_1 = al_cons(['str-d', 0, 6, 0], _Th43_1),
        _Th45_1 = al_cons(['add-r', 6, 6, 1], _Th44_1),
        _Th46_1 = al_cons(['sub-i', 7, 7, 1], _Th45_1),
        _Th47_1 = al_cons([cbnz, 7, ".Lr5a_jdc_st"], _Th46_1),
        _Th48_1 = al_cons([b, ".Lr5a_jdb_nx"], _Th47_1),
        _Th49_1 = al_cons([lbl, ".Lr5a_jdi_fl"], _Th48_1),
        _Th50_1 = al_cons(['ldr-x', 0, 31, 672], _Th49_1),
        _Th51_1 = al_cons(['add-i', 11, 0, 1024], _Th50_1),
        _Th52_1 = al_cons(['cmp-i', 11, 2047], _Th51_1),
        _Th53_1 = al_cons([bcond, "hi", ".Lr5a_jd_rb"], _Th52_1),
        _Th54_1 = al_cons(['ldr-x', 7, 31, 752], _Th53_1),
        _Th55_1 = al_cons(['cmp-i', 7, 4], _Th54_1),
        _Th56_1 = al_cons([bcond, "eq", ".Lr5a_jdi_4"], _Th55_1),
        _Th57_1 = al_cons(['cmp-i', 7, 2], _Th56_1),
        al_cons([bcond, "eq", ".Lr5a_jdi_2"], _Th57_1)
    end,
    A3 = xa_r5a_idct2_pass_onto(
        begin
            _Th1_3 = xa_r5a_idct4_pass_onto(
                begin
                    _Th1_2 = xa_r5a_idct_pass_onto(A2, ".Lr5a_jip1", 256, 0, 1024, 11),
                    _Th2_2 = al_cons([b, ".Lr5a_jitr0"], _Th1_2),
                    al_cons([lbl, ".Lr5a_jdi_4"], _Th2_2)
                end,
                ".Lr5a_j4p1",
                32,
                2048,
                12
            ),
            _Th2_3 = al_cons([b, ".Lr5a_jitr0"], _Th1_3),
            al_cons([lbl, ".Lr5a_jdi_2"], _Th2_3)
        end,
        ".Lr5a_j2p1",
        32,
        4096,
        13
    ),
    A4 = xa_r5a_trn_quad(
        xa_r5a_trn_quad(
            begin
                _Th1_5 = xa_r5a_trn_quad(
                    xa_r5a_trn_quad(
                        begin
                            _Th1_4 = A3,
                            _Th2_4 = al_cons([lbl, ".Lr5a_jitr0"], _Th1_4),
                            al_cons(['ldr-x', 14, 31, 752], _Th2_4)
                        end,
                        0,
                        256
                    ),
                    16,
                    384
                ),
                _Th2_5 = al_cons(['cmp-i', 14, 4], _Th1_5),
                _Th3_2 = al_cons([bcond, "eq", ".Lr5a_jdi_4b"], _Th2_5),
                _Th4_2 = al_cons(['cmp-i', 14, 2], _Th3_2),
                al_cons([bcond, "eq", ".Lr5a_jdi_2b"], _Th4_2)
            end,
            128,
            272
        ),
        144,
        400
    ),
    A5 = xa_r5a_idct2_pass_onto(
        begin
            _Th1_7 = xa_r5a_idct4_pass_onto(
                begin
                    _Th1_6 = xa_r5a_idct_pass_onto(A4, ".Lr5a_jip2", 256, 0, 131072, 18),
                    _Th2_6 = al_cons([b, ".Lr5a_jist0"], _Th1_6),
                    al_cons([lbl, ".Lr5a_jdi_4b"], _Th2_6)
                end,
                ".Lr5a_j4p2",
                16,
                262144,
                19
            ),
            _Th2_7 = al_cons([b, ".Lr5a_jist0"], _Th1_7),
            al_cons([lbl, ".Lr5a_jdi_2b"], _Th2_7)
        end,
        ".Lr5a_j2p2",
        16,
        524288,
        20
    ),
    _Th1_10 = begin
        _Th1_9 = xa_r5a_idct_st8_half(
            xa_r5a_idct_st8_half(
                begin
                    _Th1_8 = A5,
                    _Th2_8 = al_cons([lbl, ".Lr5a_jist0"], _Th1_8),
                    _Th3_3 = xa_r5a_dup_s4(27, 128, _Th2_8),
                    _Th4_3 = al_cons(['ldr-x', 0, 31, 632], _Th3_3),
                    _Th5_2 = al_cons(['ldr-x', 1, 31, 640], _Th4_3),
                    _Th6_2 = al_cons(['ldr-x', 14, 31, 752], _Th5_2),
                    _Th7_2 = al_cons(['cmp-i', 14, 4], _Th6_2),
                    _Th8_2 = al_cons([bcond, "eq", ".Lr5a_jist4"], _Th7_2),
                    _Th9_2 = al_cons(['cmp-i', 14, 2], _Th8_2),
                    al_cons([bcond, "eq", ".Lr5a_jist2"], _Th9_2)
                end,
                0
            ),
            16
        ),
        _Th2_9 = al_cons([b, ".Lr5a_jdb_nx"], _Th1_9),
        al_cons([lbl, ".Lr5a_jist4"], _Th2_9)
    end,
    _Th2_10 = xa_r5a_idct_st4(_Th1_10),
    _Th3_4 = al_cons([b, ".Lr5a_jdb_nx"], _Th2_10),
    _Th4_4 = al_cons([lbl, ".Lr5a_jist2"], _Th3_4),
    _Th5_3 = al_cons(['ldr-q', 0, 31, 0], _Th4_4),
    _Th6_3 = al_cons(['ldr-q', 1, 31, 32], _Th5_3),
    _Th7_3 = al_cons(xa_r4a_r3(1317021696, 2, 0, 1), _Th6_3),
    _Th8_3 = al_cons(xa_r4a_r3(1317038080, 3, 0, 1), _Th7_3),
    _Th9_3 = al_cons(['v-add', s4, 2, 2, 27], _Th8_3),
    _Th10_2 = al_cons(['v-add', s4, 3, 3, 27], _Th9_3),
    _Th11_2 = al_cons(xa_r4a_r2(241256448, 20, 2), _Th10_2),
    _Th12_2 = al_cons(xa_r4a_r2(1314998272, 20, 3), _Th11_2),
    _Th13_2 = al_cons(xa_r4a_r2(773924864, 20, 20), _Th12_2),
    _Th14_2 = al_cons(['str-d', 20, 31, 0], _Th13_2),
    _Th15_2 = al_cons(['ldr-h', 10, 31, 0], _Th14_2),
    _Th16_2 = al_cons(['str-h', 10, 0, 0], _Th15_2),
    _Th17_2 = al_cons(['add-r', 0, 0, 1], _Th16_2),
    _Th18_2 = al_cons(['ldr-h', 10, 31, 4], _Th17_2),
    _Th19_2 = al_cons(['str-h', 10, 0, 0], _Th18_2),
    _Th20_2 = al_cons([lbl, ".Lr5a_jdb_nx"], _Th19_2),
    _Th21_2 = al_cons(['ldr-x', 9, 31, 744], _Th20_2),
    _Th22_2 = al_cons([movz, 0, 6, 0], _Th21_2),
    _Th23_2 = al_cons(['cmp-i', 9, 4], _Th22_2),
    _Th24_2 = al_cons([bcond, "lo", ".Lr5a_jdb_n2"], _Th23_2),
    _Th25_2 = al_cons([movz, 0, 3, 0], _Th24_2),
    _Th26_2 = al_cons(['cmp-i', 9, 5], _Th25_2),
    _Th27_2 = al_cons([bcond, "ne", ".Lr5a_jdb_n1"], _Th26_2),
    _Th28_2 = al_cons([movz, 0, 4, 0], _Th27_2),
    _Th29_2 = al_cons([b, ".Lr5a_jdb_n2"], _Th28_2),
    _Th30_2 = al_cons([lbl, ".Lr5a_jdb_n1"], _Th29_2),
    _Th31_2 = al_cons(['cmp-i', 9, 6], _Th30_2),
    _Th32_2 = al_cons([bcond, "ne", ".Lr5a_jdb_n2"], _Th31_2),
    _Th33_2 = al_cons([movz, 0, 1, 0], _Th32_2),
    _Th34_2 = al_cons([lbl, ".Lr5a_jdb_n2"], _Th33_2),
    _Th35_2 = al_cons(['ldr-x', 7, 31, 616], _Th34_2),
    _Th36_2 = al_cons(['add-i', 7, 7, 1], _Th35_2),
    _Th37_2 = al_cons(['str-x', 7, 31, 616], _Th36_2),
    _Th38_2 = al_cons(['cmp-r', 7, 0], _Th37_2),
    _Th39_2 = al_cons([bcond, "lo", ".Lr5a_jdb_lp"], _Th38_2),
    _Th40_2 = al_cons(['add-i', 26, 26, 1], _Th39_2),
    _Th41_2 = al_cons([b, ".Lr5a_jdm_lp"], _Th40_2),
    _Th42_2 = al_cons([lbl, ".Lr5a_jd_rb"], _Th41_2),
    _Th43_2 = al_cons(['ldr-x', 22, 31, 544], _Th42_2),
    _Th44_2 = al_cons(['ldr-x', 24, 31, 552], _Th43_2),
    _Th45_2 = al_cons(['ldr-x', 25, 31, 560], _Th44_2),
    _Th46_2 = al_cons(['ldr-x', 0, 31, 568], _Th45_2),
    _Th47_2 = al_cons(['str-x', 0, 31, 592], _Th46_2),
    _Th48_2 = al_cons(['ldr-x', 0, 31, 576], _Th47_2),
    _Th49_2 = al_cons(['str-x', 0, 31, 600], _Th48_2),
    _Th50_2 = al_cons(['ldr-x', 0, 31, 584], _Th49_2),
    _Th51_2 = al_cons(['str-x', 0, 31, 608], _Th50_2),
    _Th52_2 = al_cons([movz, 7, 1, 0], _Th51_2),
    _Th53_2 = al_cons([b, ".Lr5a_jd_fn"], _Th52_2),
    _Th54_2 = al_cons([lbl, ".Lr5a_jd_ok"], _Th53_2),
    _Th55_2 = al_cons([movz, 7, 0, 0], _Th54_2),
    _Th56_2 = al_cons([lbl, ".Lr5a_jd_fn"], _Th55_2),
    _Th57_2 = al_cons([cbnz, 25, ".Lr5a_jdo_sh"], _Th56_2),
    _Th58_1 = al_cons([movz, 24, 0, 0], _Th57_2),
    _Th59_1 = al_cons([b, ".Lr5a_jdo_dn"], _Th58_1),
    _Th60 = al_cons([lbl, ".Lr5a_jdo_sh"], _Th59_1),
    _Th61 = al_cons([movz, 1, 64, 0], _Th60),
    _Th62 = al_cons(['sub-r', 1, 1, 25], _Th61),
    _Th63 = al_cons([lsrv, 24, 24, 1], _Th62),
    _Th64 = al_cons([lbl, ".Lr5a_jdo_dn"], _Th63),
    _Th65 = al_cons(['ldr-x', 8, 31, 528], _Th64),
    _Th66 = al_cons(['sub-r', 22, 22, 20], _Th65),
    _Th67 = al_cons(['str-x', 22, 8, 0], _Th66),
    _Th68 = al_cons(['str-x', 24, 8, 8], _Th67),
    _Th69 = al_cons(['str-x', 25, 8, 16], _Th68),
    _Th70 = al_cons(['ldr-x', 0, 31, 592], _Th69),
    _Th71 = al_cons(['str-x', 0, 8, 24], _Th70),
    _Th72 = al_cons(['ldr-x', 0, 31, 600], _Th71),
    _Th73 = al_cons(['str-x', 0, 8, 32], _Th72),
    _Th74 = al_cons(['ldr-x', 0, 31, 608], _Th73),
    _Th75 = al_cons(['str-x', 0, 8, 40], _Th74),
    _Th76 = al_cons(['str-x', 26, 8, 48], _Th75),
    _Th77 = al_cons(['str-x', 7, 8, 56], _Th76),
    _Th78 = al_cons(['ldr-x', 19, 31, 680], _Th77),
    _Th79 = al_cons(['ldr-x', 20, 31, 688], _Th78),
    _Th80 = al_cons(['ldr-x', 21, 31, 696], _Th79),
    _Th81 = al_cons(['ldr-x', 22, 31, 704], _Th80),
    _Th82 = al_cons(['ldr-x', 23, 31, 712], _Th81),
    _Th83 = al_cons(['ldr-x', 24, 31, 720], _Th82),
    _Th84 = al_cons(['ldr-x', 25, 31, 728], _Th83),
    _Th85 = al_cons(['ldr-x', 26, 31, 736], _Th84),
    _Th86 = al_cons(['add-i', 31, 31, 768], _Th85),
    _Th87 = al_cons([movz, 0, 1, 0], _Th86),
    al_cons([b, ".Lr5a_jd_r"], _Th87).

%% Emit inline NEON 16x16 RGB24 -> 384B L1 stack [sp+640..1023] (Y[256]|Cb[64]|Cr[64]) for flt 15 mode=11.
% local
xa_r5a_jenc_rgb16(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_r5a_hoist_rgb_ycc(_Th1),
    _Th3 = al_cons(['add-r-lsl', 6, 26, 26, 1], _Th2),
    _Th4 = al_cons(['add-r-lsl', 6, 20, 6, 4], _Th3),
    _Th5 = al_cons(['ldr-x', 8, 31, 1032], _Th4),
    _Th6 = al_cons(['add-i', 9, 31, 640], _Th5),
    _Th7 = al_cons(['add-i', 10, 31, 896], _Th6),
    _Th8 = al_cons(['add-i', 11, 31, 960], _Th7),
    _Th9 = al_cons([movz, 12, 8, 0], _Th8),
    _Th10 = al_cons([lbl, ".Lr5a_r16lp"], _Th9),
    _Th11 = al_cons(['raw-u32', 1279279296], _Th10),
    _Th12 = xa_r5a_ycc_row8(nil, 16, _Th11),
    _Th13 = xa_r5a_ycc_row8(true, 16, _Th12),
    _Th14 = al_cons(['str-q', 6, 9, 0], _Th13),
    _Th15 = al_cons(['str-q', 7, 31, 0], _Th14),
    _Th16 = al_cons(['add-r', 6, 6, 8], _Th15),
    _Th17 = al_cons(['raw-u32', 1279279296], _Th16),
    _Th18 = xa_r5a_ycc_row8(nil, 48, _Th17),
    _Th19 = xa_r5a_ycc_row8(true, 48, _Th18),
    _Th20 = al_cons(['str-q', 6, 9, 16], _Th19),
    _Th21 = al_cons(['str-q', 7, 31, 32], _Th20),
    _Th22 = al_cons(['add-r', 6, 6, 8], _Th21),
    _Th23 = al_cons(['add-i', 9, 9, 32], _Th22),
    _Th24 = al_cons([movz, 13, 0, 0], _Th23),
    _Th25 = al_cons([lbl, ".Lr5a_r16c"], _Th24),
    _Th26 = al_cons(['add-i', 14, 31, 0], _Th25),
    _Th27 = al_cons(['add-r-lsl', 14, 14, 13, 1], _Th26),
    _Th28 = al_cons(['ldr-b', 0, 14, 0], _Th27),
    _Th29 = al_cons(['ldr-b', 1, 14, 1], _Th28),
    _Th30 = al_cons(['add-r', 0, 0, 1], _Th29),
    _Th31 = al_cons(['ldr-b', 1, 14, 32], _Th30),
    _Th32 = al_cons(['add-r', 0, 0, 1], _Th31),
    _Th33 = al_cons(['ldr-b', 1, 14, 33], _Th32),
    _Th34 = al_cons(['add-r', 0, 0, 1], _Th33),
    _Th35 = al_cons([ubfm, 1, 13, 0, 0], _Th34),
    _Th36 = al_cons(['add-i', 1, 1, 1], _Th35),
    _Th37 = al_cons(['add-r', 0, 0, 1], _Th36),
    _Th38 = al_cons([ubfm, 0, 0, 2, 63], _Th37),
    _Th39 = al_cons(['str-rb', 0, 10, 13, 0], _Th38),
    _Th40 = al_cons(['ldr-b', 0, 14, 16], _Th39),
    _Th41 = al_cons(['ldr-b', 1, 14, 17], _Th40),
    _Th42 = al_cons(['add-r', 0, 0, 1], _Th41),
    _Th43 = al_cons(['ldr-b', 1, 14, 48], _Th42),
    _Th44 = al_cons(['add-r', 0, 0, 1], _Th43),
    _Th45 = al_cons(['ldr-b', 1, 14, 49], _Th44),
    _Th46 = al_cons(['add-r', 0, 0, 1], _Th45),
    _Th47 = al_cons([ubfm, 1, 13, 0, 0], _Th46),
    _Th48 = al_cons(['add-i', 1, 1, 1], _Th47),
    _Th49 = al_cons(['add-r', 0, 0, 1], _Th48),
    _Th50 = al_cons([ubfm, 0, 0, 2, 63], _Th49),
    _Th51 = al_cons(['str-rb', 0, 11, 13, 0], _Th50),
    _Th52 = al_cons(['add-i', 13, 13, 1], _Th51),
    _Th53 = al_cons(['cmp-i', 13, 8], _Th52),
    _Th54 = al_cons([bcond, "lo", ".Lr5a_r16c"], _Th53),
    _Th55 = al_cons(['add-i', 10, 10, 8], _Th54),
    _Th56 = al_cons(['add-i', 11, 11, 8], _Th55),
    _Th57 = al_cons(['sub-i', 12, 12, 1], _Th56),
    _Th58 = al_cons([cbnz, 12, ".Lr5a_r16lp"], _Th57),
    al_cons([b, ".Lr5a_je_nrgb"], _Th58).

%% Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!).
% local
xa_r5a_jenc_rgb8(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_je_rgb8"], _Th1),
    _Th3 = xa_r5a_hoist_rgb_ycc(_Th2),
    _Th4 = al_cons(['add-r-lsl', 6, 26, 26, 1], _Th3),
    _Th5 = al_cons(['add-r-lsl', 6, 20, 6, 3], _Th4),
    _Th6 = al_cons(['ldr-x', 8, 31, 1032], _Th5),
    _Th7 = al_cons(['add-i', 9, 31, 640], _Th6),
    _Th8 = al_cons(['add-i', 10, 31, 704], _Th7),
    _Th9 = al_cons(['add-i', 11, 31, 768], _Th8),
    _Th10 = al_cons([movz, 12, 8, 0], _Th9),
    _Th11 = al_cons([lbl, ".Lr5a_r8lp"], _Th10),
    _Th12 = al_cons(['raw-u32', 205537472], _Th11),
    _Th13 = al_cons(xa_r4a_r2(789095424, 3, 0), _Th12),
    _Th14 = al_cons(xa_r4a_r2(789095424, 4, 1), _Th13),
    _Th15 = al_cons(xa_r4a_r2(789095424, 5, 2), _Th14),
    _Th16 = xa_r5a_ycc4_half(nil, _Th15),
    _Th17 = xa_r5a_ycc4_half(true, _Th16),
    _Th18 = al_cons(xa_r4a_r2(773924864, 6, 28), _Th17),
    _Th19 = al_cons(['str-d', 6, 9, 0], _Th18),
    _Th20 = al_cons(xa_r4a_r2(773924864, 7, 29), _Th19),
    _Th21 = al_cons(['str-d', 7, 10, 0], _Th20),
    _Th22 = al_cons(xa_r4a_r2(773924864, 3, 30), _Th21),
    _Th23 = al_cons(['str-d', 3, 11, 0], _Th22),
    _Th24 = al_cons(['add-r', 6, 6, 8], _Th23),
    _Th25 = al_cons(['add-i', 9, 9, 8], _Th24),
    _Th26 = al_cons(['add-i', 10, 10, 8], _Th25),
    _Th27 = al_cons(['add-i', 11, 11, 8], _Th26),
    _Th28 = al_cons(['sub-i', 12, 12, 1], _Th27),
    _Th29 = al_cons([cbnz, 12, ".Lr5a_r8lp"], _Th28),
    al_cons([b, ".Lr5a_je_nrgb"], _Th29).

%% Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27.
% local
xa_r5a_jenc_quant_neon(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(['ldr-x', 0, 31, 1064], _Th1),
    _Th3 = al_cons(['mov-rr', 10, 21], _Th2),
    _Th4 = al_cons([cbz, 0, ".Lr5a_jeq_y"], _Th3),
    _Th5 = al_cons(['add-i', 10, 10, 384], _Th4),
    _Th6 = al_cons([lbl, ".Lr5a_jeq_y"], _Th5),
    _Th7 = al_cons(['add-i', 8, 21, 1600], _Th6),
    _Th8 = al_cons(['add-i', 9, 31, 512], _Th7),
    _Th9 = al_cons(['add-i', 7, 31, 0], _Th8),
    _Th10 = al_cons([movz, 15, 1, 0], _Th9),
    _Th11 = al_cons([movz, 27, 0, 0], _Th10),
    _Th12 = al_cons([movz, 6, 0, 0], _Th11),
    _Th13 = al_cons([lbl, ".Lr5a_jeq_lp"], _Th12),
    _Th14 = al_cons(['ldr-q', 0, 7, 0], _Th13),
    _Th15 = al_cons(['add-r-lsl', 11, 10, 6, 1], _Th14),
    _Th16 = al_cons(['ldr-d', 2, 11, 0], _Th15),
    _Th17 = al_cons(['ldr-d', 3, 11, 128], _Th16),
    _Th18 = al_cons(['ldr-d', 4, 11, 256], _Th17),
    _Th19 = al_cons(xa_r4a_r2(789619712, 2, 2), _Th18),
    _Th20 = al_cons(xa_r4a_r2(789619712, 3, 3), _Th19),
    _Th21 = al_cons(xa_r4a_r2(789619712, 4, 4), _Th20),
    _Th22 = al_cons(['v-sshr', s4, 5, 0, 31], _Th21),
    _Th23 = al_cons(['v-eor', b16, 1, 0, 5], _Th22),
    _Th24 = al_cons(['v-sub', s4, 1, 1, 5], _Th23),
    _Th25 = al_cons(['v-add', s4, 1, 1, 2], _Th24),
    _Th26 = al_cons(['v-ushr', s4, 1, 1, 1], _Th25),
    _Th27 = al_cons(['v-mul', s4, 1, 1, 3], _Th26),
    _Th28 = al_cons(['v-ushr', s4, 1, 1, 16], _Th27),
    _Th29 = al_cons(['v-mul', s4, 1, 1, 4], _Th28),
    _Th30 = al_cons(['v-ushr', s4, 1, 1, 16], _Th29),
    _Th31 = al_cons(['v-eor', b16, 1, 1, 5], _Th30),
    _Th32 = al_cons(['v-sub', s4, 1, 1, 5], _Th31),
    _Th33 = al_cons(xa_r4a_r2(241248256, 1, 1), _Th32),
    _Th34 = al_cons(['fmov-xd', 0, 1], _Th33),
    _Th35 = al_cons([cbz, 0, ".Lr5a_jeq_nx"], _Th34),
    _Th36 = al_cons(['mov-rr', 11, 6], _Th35),
    _Th37 = al_cons([lbl, ".Lr5a_jeq_sc"], _Th36),
    _Th38 = al_cons([ubfm, 1, 0, 0, 15], _Th37),
    _Th39 = al_cons([cbz, 1, ".Lr5a_jeq_sn"], _Th38),
    _Th40 = al_cons(['ldr-rb', 12, 8, 11, 0], _Th39),
    _Th41 = al_cons(['str-rh', 1, 9, 12, 1], _Th40),
    _Th42 = al_cons([lslv, 14, 15, 12], _Th41),
    _Th43 = al_cons(['orr-r', 27, 27, 14], _Th42),
    _Th44 = al_cons([lbl, ".Lr5a_jeq_sn"], _Th43),
    _Th45 = al_cons([ubfm, 0, 0, 16, 63], _Th44),
    _Th46 = al_cons(['add-i', 11, 11, 1], _Th45),
    _Th47 = al_cons([cbnz, 0, ".Lr5a_jeq_sc"], _Th46),
    _Th48 = al_cons([lbl, ".Lr5a_jeq_nx"], _Th47),
    _Th49 = al_cons(['add-i', 7, 7, 16], _Th48),
    _Th50 = al_cons(['add-i', 6, 6, 4], _Th49),
    _Th51 = al_cons(['cmp-i', 6, 64], _Th50),
    al_cons([bcond, "lo", ".Lr5a_jeq_lp"], _Th51).

%% Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude.
% local
xa_r5a_jenc_tok(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_je_tok"], _Th1),
    _Th3 = al_cons(['add-i', 12, 19, 64], _Th2),
    _Th4 = al_cons([movz, 0, 0, 0], _Th3),
    _Th5 = al_cons([ubfm, 11, 27, 0, 0], _Th4),
    _Th6 = al_cons([cbz, 11, ".Lr5a_jt_dcz"], _Th5),
    _Th7 = al_cons(['ldr-h', 0, 31, 512], _Th6),
    _Th8 = al_cons([sbfm, 0, 0, 0, 15], _Th7),
    _Th9 = al_cons([lbl, ".Lr5a_jt_dcz"], _Th8),
    _Th10 = al_cons(['ldr-x', 7, 31, 1064], _Th9),
    _Th11 = al_cons(['add-i', 11, 31, 1072], _Th10),
    _Th12 = al_cons(['add-r-lsl', 11, 11, 7, 3], _Th11),
    _Th13 = al_cons(['ldr-x', 2, 11, 0], _Th12),
    _Th14 = al_cons(['str-x', 0, 11, 0], _Th13),
    _Th15 = al_cons(['sub-r', 0, 0, 2], _Th14),
    _Th16 = al_cons(['add-i', 6, 0, 2047], _Th15),
    _Th17 = al_cons(['cmp-i', 6, 4094], _Th16),
    _Th18 = al_cons([bcond, "hi", ".Lr5a_je_err"], _Th17),
    _Th19 = al_cons([movz, 1, 0, 0], _Th18),
    _Th20 = al_cons([movz, 2, 0, 0], _Th19),
    _Th21 = al_cons([cbz, 0, ".Lr5a_jt_dem"], _Th20),
    _Th22 = al_cons([sbfm, 6, 0, 63, 63], _Th21),
    _Th23 = al_cons(['eor-r', 2, 0, 6], _Th22),
    _Th24 = al_cons(['sub-r', 2, 2, 6], _Th23),
    _Th25 = al_cons([clz, 3, 2], _Th24),
    _Th26 = al_cons([movz, 11, 64, 0], _Th25),
    _Th27 = al_cons(['sub-r', 1, 11, 3], _Th26),
    _Th28 = al_cons(['add-r', 2, 0, 6], _Th27),
    _Th29 = al_cons([lslv, 2, 2, 3], _Th28),
    _Th30 = al_cons([lsrv, 2, 2, 3], _Th29),
    _Th31 = al_cons([lbl, ".Lr5a_jt_dem"], _Th30),
    _Th32 = al_cons([movz, 11, 0, 0], _Th31),
    _Th33 = al_cons([cbz, 7, ".Lr5a_jt_db0"], _Th32),
    _Th34 = al_cons([movz, 11, 256, 0], _Th33),
    _Th35 = al_cons([lbl, ".Lr5a_jt_db0"], _Th34),
    _Th36 = al_cons(['add-r', 11, 11, 1], _Th35),
    _Th37 = al_cons(['ldr-rw', 0, 12, 11, 1], _Th36),
    _Th38 = al_cons(['add-i', 0, 0, 1], _Th37),
    _Th39 = al_cons(['str-rw', 0, 12, 11, 1], _Th38),
    _Th40 = al_cons(['orr-r-lsl', 2, 2, 1, 12], _Th39),
    _Th41 = al_cons(['orr-r-lsl', 2, 2, 11, 16], _Th40),
    _Th42 = al_cons(['str-w', 2, 22, 0], _Th41),
    _Th43 = al_cons(['add-i', 22, 22, 4], _Th42),
    _Th44 = al_cons([movz, 10, 512, 0], _Th43),
    _Th45 = al_cons([cbz, 7, ".Lr5a_jt_ab0"], _Th44),
    _Th46 = al_cons([movz, 10, 768, 0], _Th45),
    _Th47 = al_cons([lbl, ".Lr5a_jt_ab0"], _Th46),
    _Th48 = al_cons([ubfm, 27, 27, 1, 63], _Th47),
    _Th49 = al_cons([movz, 13, 0, 0], _Th48),
    _Th50 = al_cons([cbz, 27, ".Lr5a_jt_aend"], _Th49),
    _Th51 = al_cons([lbl, ".Lr5a_jt_alp"], _Th50),
    _Th52 = al_cons([rbit, 8, 27], _Th51),
    _Th53 = al_cons([clz, 8, 8], _Th52),
    _Th54 = al_cons(['sub-i', 11, 27, 1], _Th53),
    _Th55 = al_cons(['and-r', 27, 27, 11], _Th54),
    _Th56 = al_cons(['sub-r', 9, 8, 13], _Th55),
    _Th57 = al_cons(['add-i', 13, 8, 1], _Th56),
    _Th58 = al_cons(['add-i', 11, 31, 514], _Th57),
    _Th59 = al_cons(['add-r-lsl', 11, 11, 8, 1], _Th58),
    _Th60 = al_cons(['ldr-h', 14, 11, 0], _Th59),
    _Th61 = al_cons([sbfm, 14, 14, 0, 15], _Th60),
    _Th62 = al_cons(['add-i', 6, 14, 1023], _Th61),
    _Th63 = al_cons(['cmp-i', 6, 2046], _Th62),
    _Th64 = al_cons([bcond, "hi", ".Lr5a_je_err"], _Th63),
    _Th65 = al_cons([lbl, ".Lr5a_jt_zrl"], _Th64),
    _Th66 = al_cons(['cmp-i', 9, 16], _Th65),
    _Th67 = al_cons([bcond, "lo", ".Lr5a_jt_asym"], _Th66),
    _Th68 = al_cons(['sub-i', 9, 9, 16], _Th67),
    _Th69 = al_cons(['add-i', 11, 10, 240], _Th68),
    _Th70 = al_cons(['ldr-rw', 0, 12, 11, 1], _Th69),
    _Th71 = al_cons(['add-i', 0, 0, 1], _Th70),
    _Th72 = al_cons(['str-rw', 0, 12, 11, 1], _Th71),
    _Th73 = al_cons(['orr-r-lsl', 2, 31, 11, 16], _Th72),
    _Th74 = al_cons(['str-w', 2, 22, 0], _Th73),
    _Th75 = al_cons(['add-i', 22, 22, 4], _Th74),
    _Th76 = al_cons([b, ".Lr5a_jt_zrl"], _Th75),
    _Th77 = al_cons([lbl, ".Lr5a_jt_asym"], _Th76),
    _Th78 = al_cons([sbfm, 6, 14, 63, 63], _Th77),
    _Th79 = al_cons(['eor-r', 2, 14, 6], _Th78),
    _Th80 = al_cons(['sub-r', 2, 2, 6], _Th79),
    _Th81 = al_cons([clz, 3, 2], _Th80),
    _Th82 = al_cons([movz, 11, 64, 0], _Th81),
    _Th83 = al_cons(['sub-r', 1, 11, 3], _Th82),
    _Th84 = al_cons(['add-r', 2, 14, 6], _Th83),
    _Th85 = al_cons([lslv, 2, 2, 3], _Th84),
    _Th86 = al_cons([lsrv, 2, 2, 3], _Th85),
    _Th87 = al_cons(['orr-r-lsl', 11, 1, 9, 4], _Th86),
    _Th88 = al_cons(['add-r', 11, 11, 10], _Th87),
    _Th89 = al_cons(['ldr-rw', 0, 12, 11, 1], _Th88),
    _Th90 = al_cons(['add-i', 0, 0, 1], _Th89),
    _Th91 = al_cons(['str-rw', 0, 12, 11, 1], _Th90),
    _Th92 = al_cons(['orr-r-lsl', 2, 2, 1, 12], _Th91),
    _Th93 = al_cons(['orr-r-lsl', 2, 2, 11, 16], _Th92),
    _Th94 = al_cons(['str-w', 2, 22, 0], _Th93),
    _Th95 = al_cons(['add-i', 22, 22, 4], _Th94),
    _Th96 = al_cons([cbnz, 27, ".Lr5a_jt_alp"], _Th95),
    _Th97 = al_cons([lbl, ".Lr5a_jt_aend"], _Th96),
    _Th98 = al_cons(['cmp-i', 13, 63], _Th97),
    _Th99 = al_cons([bcond, "ge", ".Lr5a_je_bdn"], _Th98),
    _Th100 = al_cons(['ldr-rw', 0, 12, 10, 1], _Th99),
    _Th101 = al_cons(['add-i', 0, 0, 1], _Th100),
    _Th102 = al_cons(['str-rw', 0, 12, 10, 1], _Th101),
    _Th103 = al_cons(['orr-r-lsl', 2, 31, 10, 16], _Th102),
    _Th104 = al_cons(['str-w', 2, 22, 0], _Th103),
    al_cons(['add-i', 22, 22, 4], _Th104).

%% Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/15` fused JPEG fast & opt encoder (Gray8, Y420, RGB24->Y420, Y444).
% local
xa_r5a_jenc_row_onto(Acc) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons([lbl, ".Lr5a_jenc_row"], _Th1),
        _Th3 = al_cons(['sub-i', 31, 31, 1216], _Th2),
        _Th4 = al_cons(['str-x', 19, 31, 1120], _Th3),
        _Th5 = al_cons(['str-x', 20, 31, 1128], _Th4),
        _Th6 = al_cons(['str-x', 21, 31, 1136], _Th5),
        _Th7 = al_cons(['str-x', 22, 31, 1144], _Th6),
        _Th8 = al_cons(['str-x', 23, 31, 1152], _Th7),
        _Th9 = al_cons(['str-x', 24, 31, 1160], _Th8),
        _Th10 = al_cons(['str-x', 25, 31, 1168], _Th9),
        _Th11 = al_cons(['str-x', 26, 31, 1176], _Th10),
        _Th12 = al_cons(['str-x', 27, 31, 1184], _Th11),
        _Th13 = al_cons(['mov-rr', 19, 1], _Th12),
        _Th14 = al_cons(['mov-rr', 20, 2], _Th13),
        _Th15 = al_cons(['mov-rr', 21, 3], _Th14),
        _Th16 = al_cons(['str-x', 5, 31, 1024], _Th15),
        _Th17 = al_cons([ubfm, 0, 15, 4, 27], _Th16),
        _Th18 = al_cons(['str-x', 0, 31, 1032], _Th17),
        _Th19 = al_cons(['str-x', 4, 31, 1040], _Th18),
        _Th20 = al_cons(['ldr-w', 22, 19, 0], _Th19),
        _Th21 = al_cons(['add-r', 22, 19, 22], _Th20),
        _Th22 = al_cons(['ldr-w', 23, 19, 4], _Th21),
        _Th23 = al_cons(['add-r', 23, 19, 23], _Th22),
        _Th24 = al_cons([movz, 0, 0, 0], _Th23),
        _Th25 = al_cons(['cmp-i', 5, 4], _Th24),
        _Th26 = al_cons([bcond, "eq", ".Lr5a_je_io"], _Th25),
        _Th27 = al_cons(['cmp-i', 5, 5], _Th26),
        _Th28 = al_cons([bcond, "eq", ".Lr5a_je_io"], _Th27),
        _Th29 = al_cons(['cmp-i', 5, 15], _Th28),
        _Th30 = al_cons([bcond, "ne", ".Lr5a_je_nf"], _Th29),
        _Th31 = al_cons([lbl, ".Lr5a_je_io"], _Th30),
        _Th32 = al_cons([movz, 0, 1, 0], _Th31),
        _Th33 = al_cons(['sub-i', 23, 23, 1600], _Th32),
        _Th34 = al_cons([b, ".Lr5a_je_rs"], _Th33),
        _Th35 = al_cons([lbl, ".Lr5a_je_nf"], _Th34),
        _Th36 = al_cons(['sub-i', 23, 23, 3072], _Th35),
        _Th37 = al_cons([lbl, ".Lr5a_je_rs"], _Th36),
        _Th38 = al_cons(['str-x', 0, 31, 1048], _Th37),
        _Th39 = al_cons(['ldur-x', 24, 19, 12], _Th38),
        _Th40 = al_cons(['ldr-w', 25, 19, 20], _Th39),
        _Th41 = al_cons(['ldr-w', 0, 19, 28], _Th40),
        _Th42 = al_cons(['sub-i', 0, 0, 2048], _Th41),
        _Th43 = al_cons(['str-x', 0, 31, 1072], _Th42),
        _Th44 = al_cons(['ldr-w', 0, 19, 32], _Th43),
        _Th45 = al_cons(['sub-i', 0, 0, 2048], _Th44),
        _Th46 = al_cons(['str-x', 0, 31, 1080], _Th45),
        _Th47 = al_cons(['ldr-w', 0, 19, 36], _Th46),
        _Th48 = al_cons(['sub-i', 0, 0, 2048], _Th47),
        _Th49 = al_cons(['str-x', 0, 31, 1088], _Th48),
        _Th50 = al_cons([movz, 26, 0, 0], _Th49),
        _Th51 = al_cons([lbl, ".Lr5a_jem_lp"], _Th50),
        _Th52 = al_cons(['ldr-x', 0, 31, 1040], _Th51),
        _Th53 = al_cons(['cmp-r', 26, 0], _Th52),
        _Th54 = al_cons([bcond, "hs", ".Lr5a_je_dn"], _Th53),
        _Th55 = al_cons(['cmp-r', 22, 23], _Th54),
        _Th56 = al_cons([bcond, "hi", ".Lr5a_je_dn"], _Th55),
        _Th57 = al_cons(['ldr-x', 0, 31, 1024], _Th56),
        _Th58 = al_cons(['cmp-i', 0, 13], _Th57),
        _Th59 = al_cons([bcond, "eq", ".Lr5a_je_rgb8"], _Th58),
        _Th60 = al_cons(['cmp-i', 0, 11], _Th59),
        _Th61 = al_cons([bcond, "eq", ".Lr5a_je_r16g"], _Th60),
        _Th62 = al_cons(['cmp-i', 0, 15], _Th61),
        _Th63 = al_cons([bcond, "ne", ".Lr5a_je_nrgb"], _Th62),
        al_cons([lbl, ".Lr5a_je_r16g"], _Th63)
    end,
    A1 = begin
        _Th1_1 = xa_r5a_jenc_rgb8(xa_r5a_jenc_rgb16(A0)),
        _Th2_1 = al_cons([lbl, ".Lr5a_je_nrgb"], _Th1_1),
        _Th3_1 = al_cons([movz, 0, 0, 0], _Th2_1),
        _Th4_1 = al_cons(['str-x', 0, 31, 1056], _Th3_1),
        _Th5_1 = al_cons([lbl, ".Lr5a_jeb_lp"], _Th4_1),
        _Th6_1 = al_cons(['ldr-x', 5, 31, 1024], _Th5_1),
        _Th7_1 = al_cons(['ldr-x', 7, 31, 1056], _Th6_1),
        _Th8_1 = al_cons([cbz, 5, ".Lr5a_jeb_g"], _Th7_1),
        _Th9_1 = al_cons(['cmp-i', 5, 4], _Th8_1),
        _Th10_1 = al_cons([bcond, "ne", ".Lr5a_jeb_y4"], _Th9_1),
        _Th11_1 = al_cons([lbl, ".Lr5a_jeb_g"], _Th10_1),
        _Th12_1 = al_cons(['add-r-lsl', 6, 20, 26, 3], _Th11_1),
        _Th13_1 = al_cons(['ldr-x', 8, 31, 1032], _Th12_1),
        _Th14_1 = al_cons([movz, 0, 0, 0], _Th13_1),
        _Th15_1 = al_cons(['str-x', 0, 31, 1064], _Th14_1),
        _Th16_1 = al_cons([b, ".Lr5a_jeb_ld"], _Th15_1),
        _Th17_1 = al_cons([lbl, ".Lr5a_jeb_y4"], _Th16_1),
        _Th18_1 = al_cons(['cmp-i', 5, 12], _Th17_1),
        _Th19_1 = al_cons([bcond, "eq", ".Lr5a_jeb_s2"], _Th18_1),
        _Th20_1 = al_cons(['cmp-i', 5, 13], _Th19_1),
        _Th21_1 = al_cons([bcond, "eq", ".Lr5a_jeb_r8"], _Th20_1),
        _Th22_1 = al_cons(['cmp-i', 5, 11], _Th21_1),
        _Th23_1 = al_cons([bcond, "eq", ".Lr5a_jeb_r16"], _Th22_1),
        _Th24_1 = al_cons(['cmp-i', 5, 15], _Th23_1),
        _Th25_1 = al_cons([bcond, "eq", ".Lr5a_jeb_r16"], _Th24_1),
        _Th26_1 = al_cons(['ldr-x', 8, 31, 1032], _Th25_1),
        _Th27_1 = al_cons(['cmp-i', 7, 4], _Th26_1),
        _Th28_1 = al_cons([bcond, "hs", ".Lr5a_jeb_s1c"], _Th27_1),
        _Th29_1 = al_cons(['add-r-lsl', 6, 20, 26, 4], _Th28_1),
        _Th30_1 = al_cons([ubfm, 0, 7, 0, 0], _Th29_1),
        _Th31_1 = al_cons(['add-r-lsl', 6, 6, 0, 3], _Th30_1),
        _Th32_1 = al_cons(['cmp-i', 7, 2], _Th31_1),
        _Th33_1 = al_cons([bcond, "lo", ".Lr5a_jeb_s1y"], _Th32_1),
        _Th34_1 = al_cons(['add-r-lsl', 6, 6, 8, 3], _Th33_1),
        _Th35_1 = al_cons([lbl, ".Lr5a_jeb_s1y"], _Th34_1),
        _Th36_1 = al_cons([movz, 0, 0, 0], _Th35_1),
        _Th37_1 = al_cons(['str-x', 0, 31, 1064], _Th36_1),
        _Th38_1 = al_cons([b, ".Lr5a_jeb_ld"], _Th37_1),
        _Th39_1 = al_cons([lbl, ".Lr5a_jeb_s1c"], _Th38_1),
        _Th40_1 = al_cons(['add-r-lsl', 6, 20, 26, 3], _Th39_1),
        _Th41_1 = al_cons(['add-r-lsl', 6, 6, 8, 4], _Th40_1),
        _Th42_1 = al_cons(['cmp-i', 7, 4], _Th41_1),
        _Th43_1 = al_cons([bcond, "eq", ".Lr5a_jeb_s1cb"], _Th42_1),
        _Th44_1 = al_cons(['add-r-lsl', 6, 6, 8, 2], _Th43_1),
        _Th45_1 = al_cons([lbl, ".Lr5a_jeb_s1cb"], _Th44_1),
        _Th46_1 = al_cons([ubfm, 8, 8, 1, 63], _Th45_1),
        _Th47_1 = al_cons(['sub-i', 0, 7, 3], _Th46_1),
        _Th48_1 = al_cons(['str-x', 0, 31, 1064], _Th47_1),
        _Th49_1 = al_cons([b, ".Lr5a_jeb_ld"], _Th48_1),
        _Th50_1 = al_cons([lbl, ".Lr5a_jeb_s2"], _Th49_1),
        _Th51_1 = al_cons(['ldr-x', 8, 31, 1032], _Th50_1),
        _Th52_1 = al_cons(['add-r-lsl', 6, 20, 26, 3], _Th51_1),
        _Th53_1 = al_cons([cbz, 7, ".Lr5a_jeb_s2g"], _Th52_1),
        _Th54_1 = al_cons(['add-r-lsl', 6, 6, 8, 3], _Th53_1),
        _Th55_1 = al_cons(['cmp-i', 7, 1], _Th54_1),
        _Th56_1 = al_cons([bcond, "eq", ".Lr5a_jeb_s2g"], _Th55_1),
        _Th57_1 = al_cons(['add-r-lsl', 6, 6, 8, 3], _Th56_1),
        _Th58_1 = al_cons([lbl, ".Lr5a_jeb_s2g"], _Th57_1),
        _Th59_1 = al_cons(['str-x', 7, 31, 1064], _Th58_1),
        _Th60_1 = al_cons([b, ".Lr5a_jeb_ld"], _Th59_1),
        _Th61_1 = al_cons([lbl, ".Lr5a_jeb_r8"], _Th60_1),
        _Th62_1 = al_cons(['add-i', 6, 31, 640], _Th61_1),
        _Th63_1 = al_cons(['add-r-lsl', 6, 6, 7, 6], _Th62_1),
        _Th64 = al_cons([movz, 8, 8, 0], _Th63_1),
        _Th65 = al_cons(['str-x', 7, 31, 1064], _Th64),
        _Th66 = al_cons([b, ".Lr5a_jeb_ld"], _Th65),
        _Th67 = al_cons([lbl, ".Lr5a_jeb_r16"], _Th66),
        _Th68 = al_cons(['cmp-i', 7, 4], _Th67),
        _Th69 = al_cons([bcond, "hs", ".Lr5a_jeb_r16c"], _Th68),
        _Th70 = al_cons(['add-i', 6, 31, 640], _Th69),
        _Th71 = al_cons([ubfm, 0, 7, 0, 0], _Th70),
        _Th72 = al_cons(['add-r-lsl', 6, 6, 0, 3], _Th71),
        _Th73 = al_cons(['cmp-i', 7, 2], _Th72),
        _Th74 = al_cons([bcond, "lo", ".Lr5a_jeb_r16y"], _Th73),
        _Th75 = al_cons(['add-i', 6, 6, 128], _Th74),
        _Th76 = al_cons([lbl, ".Lr5a_jeb_r16y"], _Th75),
        _Th77 = al_cons([movz, 8, 16, 0], _Th76),
        _Th78 = al_cons([movz, 0, 0, 0], _Th77),
        _Th79 = al_cons(['str-x', 0, 31, 1064], _Th78),
        _Th80 = al_cons([b, ".Lr5a_jeb_ld"], _Th79),
        _Th81 = al_cons([lbl, ".Lr5a_jeb_r16c"], _Th80),
        _Th82 = al_cons(['add-i', 6, 31, 896], _Th81),
        _Th83 = al_cons(['cmp-i', 7, 4], _Th82),
        _Th84 = al_cons([bcond, "eq", ".Lr5a_jeb_r16cb"], _Th83),
        _Th85 = al_cons(['add-i', 6, 6, 64], _Th84),
        _Th86 = al_cons([lbl, ".Lr5a_jeb_r16cb"], _Th85),
        _Th87 = al_cons([movz, 8, 8, 0], _Th86),
        _Th88 = al_cons(['sub-i', 0, 7, 3], _Th87),
        _Th89 = al_cons(['str-x', 0, 31, 1064], _Th88),
        _Th90 = al_cons([lbl, ".Lr5a_jeb_ld"], _Th89),
        xa_r5a_jenc_ld8x8_neon(_Th90)
    end,
    A2 = xa_r5a_fdct_pass_onto(A1, ".Lr5a_jfp1", 256, 0, nil),
    A3 = xa_r5a_trn_quad(
        xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(A2, 0, 256), 16, 384), 128, 272),
        144,
        400
    ),
    A4 = xa_r5a_fdct_pass_onto(A3, ".Lr5a_jfp2", 256, 0, true),
    _Th1_3 = begin
        _Th1_2 = xa_r5a_jenc_quant_neon(A4),
        _Th2_2 = al_cons(['ldr-x', 0, 31, 1048], _Th1_2),
        al_cons([cbnz, 0, ".Lr5a_je_tok"], _Th2_2)
    end,
    _Th2_3 = xa_r5a_jenc_huff(_Th1_3),
    _Th3_2 = al_cons([b, ".Lr5a_je_bdn"], _Th2_3),
    _Th4_2 = xa_r5a_jenc_tok(_Th3_2),
    xa_r5a_jenc_row_epilogue(_Th4_2).

%% Emit AArch64 NEON 16-pixel NV12/NV21 chroma load (`ld2 {v4.8b,v5.8b}, [x3], #16`) + 2x replicate -> v4..v7 (u16), Y -> v0..v1.
% local
xa_r5a_nv12_ld(Pfx, Acc) ->
    Lsw = (Pfx ++ "_sw"),
    Ldn = (Pfx ++ "_dn"),
    _Th1 = Acc,
    _Th2 = al_cons(['raw-u32', 215973988], _Th1),
    _Th3 = al_cons([tbnz, 7, 1, Lsw], _Th2),
    _Th4 = al_cons(['raw-u32', 1308899460], _Th3),
    _Th5 = al_cons(['raw-u32', 1308965030], _Th4),
    _Th6 = al_cons([b, Ldn], _Th5),
    _Th7 = al_cons([lbl, Lsw], _Th6),
    _Th8 = al_cons(['raw-u32', 1308899462], _Th7),
    _Th9 = al_cons(['raw-u32', 1308965028], _Th8),
    _Th10 = al_cons([lbl, Ldn], _Th9),
    _Th11 = al_cons(xa_r4a_r2(1862837248, 5, 4), _Th10),
    _Th12 = al_cons(xa_r4a_r2(789095424, 4, 4), _Th11),
    _Th13 = al_cons(xa_r4a_r2(1862837248, 7, 6), _Th12),
    _Th14 = al_cons(xa_r4a_r2(789095424, 6, 6), _Th13),
    _Th15 = al_cons(xa_r4a_r2(1019282432, 0, 2), _Th14),
    _Th16 = al_cons(xa_r4a_r2(1862837248, 1, 0), _Th15),
    al_cons(xa_r4a_r2(789095424, 0, 0), _Th16).

%% Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
%% Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
% local
xa_r5a_nv12_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_nv12"], _Th1),
    _Th3 = al_cons([ubfm, 6, 4, 4, 63], _Th2),
    _Th4 = al_cons([ubfm, 6, 6, 60, 59], _Th3),
    _Th5 = al_cons([cbz, 6, ".Lr5a_col_z"], _Th4),
    _Th6 = al_cons([ubfm, 7, 15, 0, 3], _Th5),
    _Th7 = al_cons(['mov-rr', 12, 6], _Th6),
    _Th8 = al_cons(['raw-u32', 1325918195], _Th7),
    _Th9 = al_cons([tbnz, 7, 0, ".Lr5a_nvf"], _Th8),
    _Th10 = xa_r5a_dup_s4_full(20, 19077, _Th9),
    _Th11 = xa_r5a_dup_s4_full(21, 26149, _Th10),
    _Th12 = xa_r5a_dup_s4_full(22, 6419, _Th11),
    _Th13 = xa_r5a_dup_s4_full(23, 13320, _Th12),
    _Th14 = xa_r5a_dup_s4_full(24, 33050, _Th13),
    _Th15 = xa_r5a_dup_s4_full(25, -14234, _Th14),
    _Th16 = xa_r5a_dup_s4_full(26, 8708, _Th15),
    _Th17 = al_cons([lbl, ".Lr5a_nvs_lp"], _Th16),
    _Th18 = xa_r5a_nv12_ld(".Lr5a_nvs", _Th17),
    _Th19 = xa_r5a_dup_s4_full(18, -17685, _Th18),
    _Th20 = xa_r5a_vp8_yuv8(0, 4, 6, _Th19),
    _Th21 = al_cons(['v-mov', 0, 28], _Th20),
    _Th22 = al_cons(['v-mov', 4, 29], _Th21),
    _Th23 = al_cons(['v-mov', 6, 30], _Th22),
    _Th24 = xa_r5a_vp8_yuv8(1, 5, 7, _Th23),
    _Th25 = al_cons(xa_r4a_r2(773924864, 16, 0), _Th24),
    _Th26 = al_cons(xa_r4a_r2(773924864, 17, 4), _Th25),
    _Th27 = al_cons(xa_r4a_r2(773924864, 18, 6), _Th26),
    _Th28 = al_cons(xa_r4a_r2(1847666688, 16, 28), _Th27),
    _Th29 = al_cons(xa_r4a_r2(1847666688, 17, 29), _Th28),
    _Th30 = al_cons(xa_r4a_r2(1847666688, 18, 30), _Th29),
    _Th31 = al_cons(['raw-u32', 1285488688], _Th30),
    _Th32 = al_cons(['sub-i', 12, 12, 16], _Th31),
    _Th33 = al_cons([cbnz, 12, ".Lr5a_nvs_lp"], _Th32),
    _Th34 = al_cons(['mov-rr', 0, 6], _Th33),
    _Th35 = al_cons([b, ".Lr5a_col_r"], _Th34),
    _Th36 = al_cons([lbl, ".Lr5a_nvf"], _Th35),
    _Th37 = xa_r5a_dup_s4_full(20, 91881, _Th36),
    _Th38 = xa_r5a_dup_s4_full(21, -22554, _Th37),
    _Th39 = xa_r5a_dup_s4_full(22, -46802, _Th38),
    _Th40 = xa_r5a_dup_s4_full(23, 116130, _Th39),
    _Th41 = xa_r5a_dup_s4_full(24, 32768, _Th40),
    _Th42 = al_cons([movz, 14, 128, 0], _Th41),
    _Th43 = al_cons(xa_r4a_r2(1308756992, 26, 14), _Th42),
    _Th44 = al_cons([lbl, ".Lr5a_nvf_lp"], _Th43),
    _Th45 = xa_r5a_nv12_ld(".Lr5a_nvf", _Th44),
    _Th46 = al_cons(['v-sub', h8, 4, 4, 26], _Th45),
    _Th47 = al_cons(['v-sub', h8, 5, 5, 26], _Th46),
    _Th48 = al_cons(['v-sub', h8, 6, 6, 26], _Th47),
    _Th49 = al_cons(['v-sub', h8, 7, 7, 26], _Th48),
    _Th50 = xa_r5a_jpeg_ycc8(0, 4, 6, _Th49),
    _Th51 = al_cons(xa_r4a_r2(773924864, 16, 28), _Th50),
    _Th52 = al_cons(xa_r4a_r2(773924864, 17, 29), _Th51),
    _Th53 = al_cons(xa_r4a_r2(773924864, 18, 30), _Th52),
    _Th54 = xa_r5a_jpeg_ycc8(1, 5, 7, _Th53),
    _Th55 = al_cons(xa_r4a_r2(1847666688, 16, 28), _Th54),
    _Th56 = al_cons(xa_r4a_r2(1847666688, 17, 29), _Th55),
    _Th57 = al_cons(xa_r4a_r2(1847666688, 18, 30), _Th56),
    _Th58 = al_cons(['raw-u32', 1285488688], _Th57),
    _Th59 = al_cons(['sub-i', 12, 12, 16], _Th58),
    _Th60 = al_cons([cbnz, 12, ".Lr5a_nvf_lp"], _Th59),
    _Th61 = al_cons(['mov-rr', 0, 6], _Th60),
    al_cons([b, ".Lr5a_col_r"], _Th61).

%% Top-level AArch64 NEON color leaf (`rt_r5_color_hw`: flt 9/10/11 row & strip color kernels).
% local
xa_r5a_color_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = al_cons([ubfm, 15, 0, 12, 63], _Th1),
    _Th3 = al_cons([ubfm, 5, 0, 4, 7], _Th2),
    _Th4 = al_cons([ubfm, 0, 0, 0, 3], _Th3),
    _Th5 = xa_r5a_color_row_onto(_Th4),
    _Th6 = xa_r5a_color_rgb420_onto(_Th5),
    _Th7 = xa_r5a_color_onto(_Th6),
    _Th8 = xa_r5a_nv12_onto(_Th7),
    _Th9 = al_cons([lbl, ".Lr5a_col_z"], _Th8),
    _Th10 = al_cons([movz, 0, 0, 0], _Th9),
    _Th11 = al_cons([lbl, ".Lr5a_col_r"], _Th10),
    _Th12 = al_cons(['str-x', 31, 28, 224], _Th11),
    al_cons([ret], _Th12)
end).

%% Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT reusing Wave M1A NEON IDCT!
% local
xa_r5a_jprog_idct_onto(Acc) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons([lbl, ".Lr5a_jprog_idct"], _Th1),
        _Th3 = al_cons(['sub-i', 31, 31, 640], _Th2),
        _Th4 = al_cons(['str-x', 19, 31, 512], _Th3),
        _Th5 = al_cons(['str-x', 20, 31, 520], _Th4),
        _Th6 = al_cons(['str-x', 21, 31, 528], _Th5),
        _Th7 = al_cons(['str-x', 22, 31, 536], _Th6),
        _Th8 = al_cons(['str-x', 23, 31, 544], _Th7),
        _Th9 = al_cons(['str-x', 24, 31, 552], _Th8),
        _Th10 = al_cons(['str-x', 25, 31, 560], _Th9),
        _Th11 = al_cons(['str-x', 26, 31, 568], _Th10),
        _Th12 = al_cons(['str-x', 27, 31, 576], _Th11),
        _Th13 = al_cons(['mov-rr', 19, 1], _Th12),
        _Th14 = al_cons(['mov-rr', 20, 2], _Th13),
        _Th15 = al_cons(['mov-rr', 21, 3], _Th14),
        _Th16 = al_cons(['mov-rr', 22, 15], _Th15),
        _Th17 = al_cons(['mov-rr', 23, 4], _Th16),
        _Th18 = al_cons([ubfm, 24, 15, 61, 60], _Th17),
        _Th19 = al_cons([movz, 25, 0, 0], _Th18),
        _Th20 = al_cons([lbl, ".Lr5a_jpi_by"], _Th19),
        _Th21 = al_cons(['cmp-r', 25, 23], _Th20),
        _Th22 = al_cons([bcond, "hs", ".Lr5a_jpi_dn"], _Th21),
        _Th23 = al_cons([movz, 26, 0, 0], _Th22),
        _Th24 = al_cons([lbl, ".Lr5a_jpi_bx"], _Th23),
        _Th25 = al_cons(['cmp-r', 26, 22], _Th24),
        _Th26 = al_cons([bcond, "hs", ".Lr5a_jpi_byn"], _Th25),
        _Th27 = al_cons([mul, 6, 25, 22], _Th26),
        _Th28 = al_cons(['add-r', 6, 6, 26], _Th27),
        _Th29 = al_cons(['add-r-lsl', 6, 20, 6, 7], _Th28),
        _Th30 = al_cons([ubfm, 0, 25, 61, 60], _Th29),
        _Th31 = al_cons([mul, 27, 0, 24], _Th30),
        _Th32 = al_cons(['add-r-lsl', 27, 27, 26, 3], _Th31),
        _Th33 = al_cons(['add-r', 27, 27, 19], _Th32),
        _Th34 = al_cons(['ldr-x', 0, 6, 0], _Th33),
        _Th35 = al_cons([ubfm, 0, 0, 16, 63], _Th34),
        _Th36 = al_cons([movz, 7, 8, 0], _Th35),
        _Th37 = al_cons([lbl, ".Lr5a_jpi_dck"], _Th36),
        _Th38 = al_cons(['add-r', 1, 6, 7], _Th37),
        _Th39 = al_cons(['ldr-x', 1, 1, 0], _Th38),
        _Th40 = al_cons(['orr-r', 0, 0, 1], _Th39),
        _Th41 = al_cons(['add-i', 7, 7, 8], _Th40),
        _Th42 = al_cons(['cmp-i', 7, 128], _Th41),
        _Th43 = al_cons([bcond, "lo", ".Lr5a_jpi_dck"], _Th42),
        _Th44 = al_cons([cbnz, 0, ".Lr5a_jpi_fl"], _Th43),
        _Th45 = al_cons(['ldr-h', 0, 6, 0], _Th44),
        _Th46 = al_cons([sbfm, 0, 0, 0, 15], _Th45),
        _Th47 = al_cons(['ldr-h', 1, 21, 0], _Th46),
        _Th48 = al_cons([sbfm, 1, 1, 0, 15], _Th47),
        _Th49 = al_cons([mul, 0, 0, 1], _Th48),
        _Th50 = al_cons(['add-i', 0, 0, 4], _Th49),
        _Th51 = al_cons([sbfm, 0, 0, 3, 63], _Th50),
        _Th52 = al_cons(['add-i', 0, 0, 128], _Th51),
        _Th53 = al_cons(['cmp-i', 0, 0], _Th52),
        _Th54 = al_cons([bcond, "ge", ".Lr5a_jpi_dc1"], _Th53),
        _Th55 = al_cons([movz, 0, 0, 0], _Th54),
        _Th56 = al_cons([lbl, ".Lr5a_jpi_dc1"], _Th55),
        _Th57 = al_cons(['cmp-i', 0, 255], _Th56),
        _Th58 = al_cons([bcond, "le", ".Lr5a_jpi_dc2"], _Th57),
        _Th59 = al_cons([movz, 0, 255, 0], _Th58),
        _Th60 = al_cons([lbl, ".Lr5a_jpi_dc2"], _Th59),
        _Th61 = al_cons(xa_r4a_r2(1308691456, 0, 0), _Th60),
        _Th62 = al_cons(['mov-rr', 1, 27], _Th61),
        _Th63 = al_cons([movz, 2, 8, 0], _Th62),
        _Th64 = al_cons([lbl, ".Lr5a_jpi_dcl"], _Th63),
        _Th65 = al_cons(['str-d', 0, 1, 0], _Th64),
        _Th66 = al_cons(['add-r', 1, 1, 24], _Th65),
        _Th67 = al_cons(['sub-i', 2, 2, 1], _Th66),
        _Th68 = al_cons([cbnz, 2, ".Lr5a_jpi_dcl"], _Th67),
        _Th69 = al_cons([b, ".Lr5a_jpi_bxn"], _Th68),
        _Th70 = al_cons([lbl, ".Lr5a_jpi_fl"], _Th69),
        _Th71 = al_cons([movz, 7, 0, 0], _Th70),
        _Th72 = al_cons(['add-i', 8, 21, 128], _Th71),
        _Th73 = al_cons([lbl, ".Lr5a_jpi_sc"], _Th72),
        _Th74 = al_cons(['add-r-lsl', 9, 6, 7, 1], _Th73),
        _Th75 = al_cons(['ldr-h', 0, 9, 0], _Th74),
        _Th76 = al_cons([sbfm, 0, 0, 0, 15], _Th75),
        _Th77 = al_cons(['add-r-lsl', 10, 21, 7, 1], _Th76),
        _Th78 = al_cons(['ldr-h', 1, 10, 0], _Th77),
        _Th79 = al_cons([sbfm, 1, 1, 0, 15], _Th78),
        _Th80 = al_cons([mul, 0, 0, 1], _Th79),
        _Th81 = al_cons(['add-r', 11, 8, 7], _Th80),
        _Th82 = al_cons(['ldr-b', 2, 11, 0], _Th81),
        _Th83 = al_cons(['add-i', 12, 31, 0], _Th82),
        _Th84 = al_cons(['add-r-lsl', 12, 12, 2, 2], _Th83),
        _Th85 = al_cons(['str-w', 0, 12, 0], _Th84),
        _Th86 = al_cons(['add-i', 7, 7, 1], _Th85),
        _Th87 = al_cons(['cmp-i', 7, 64], _Th86),
        al_cons([bcond, "lo", ".Lr5a_jpi_sc"], _Th87)
    end,
    A1 = xa_r5a_idct_pass_onto(A0, ".Lr5a_jpip1", 0, 0, 1024, 11),
    A2 = xa_r5a_trn_quad(
        xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(A1, 0, 256), 16, 384), 128, 272),
        144,
        400
    ),
    A3 = xa_r5a_idct_pass_onto(A2, ".Lr5a_jpip2", 256, 0, 131072, 18),
    _Th1_2 = xa_r5a_idct_st8_half(
        xa_r5a_idct_st8_half(
            begin
                _Th1_1 = A3,
                _Th2_1 = xa_r5a_dup_s4(27, 128, _Th1_1),
                _Th3_1 = al_cons(['mov-rr', 0, 27], _Th2_1),
                al_cons(['mov-rr', 1, 24], _Th3_1)
            end,
            0
        ),
        16
    ),
    _Th2_2 = al_cons([lbl, ".Lr5a_jpi_bxn"], _Th1_2),
    _Th3_2 = al_cons(['add-i', 26, 26, 1], _Th2_2),
    _Th4_1 = al_cons([b, ".Lr5a_jpi_bx"], _Th3_2),
    _Th5_1 = al_cons([lbl, ".Lr5a_jpi_byn"], _Th4_1),
    _Th6_1 = al_cons(['add-i', 25, 25, 1], _Th5_1),
    _Th7_1 = al_cons([b, ".Lr5a_jpi_by"], _Th6_1),
    _Th8_1 = al_cons([lbl, ".Lr5a_jpi_dn"], _Th7_1),
    _Th9_1 = al_cons(['ldr-x', 19, 31, 512], _Th8_1),
    _Th10_1 = al_cons(['ldr-x', 20, 31, 520], _Th9_1),
    _Th11_1 = al_cons(['ldr-x', 21, 31, 528], _Th10_1),
    _Th12_1 = al_cons(['ldr-x', 22, 31, 536], _Th11_1),
    _Th13_1 = al_cons(['ldr-x', 23, 31, 544], _Th12_1),
    _Th14_1 = al_cons(['ldr-x', 24, 31, 552], _Th13_1),
    _Th15_1 = al_cons(['ldr-x', 25, 31, 560], _Th14_1),
    _Th16_1 = al_cons(['ldr-x', 26, 31, 568], _Th15_1),
    _Th17_1 = al_cons(['ldr-x', 27, 31, 576], _Th16_1),
    _Th18_1 = al_cons(['add-i', 31, 31, 640], _Th17_1),
    _Th19_1 = al_cons([movz, 0, 1, 0], _Th18_1),
    al_cons([b, ".Lr5a_jd_r"], _Th19_1).

%% Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..6 & flt 19 bpp=8 8x8 prog IDCT).
% local
xa_r5a_jdec_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = al_cons([ubfm, 15, 0, 12, 63], _Th1),
    _Th3 = al_cons([ubfm, 5, 0, 4, 7], _Th2),
    _Th4 = al_cons([ubfm, 0, 0, 0, 3], _Th3),
    _Th5 = al_cons(['cmp-i', 5, 8], _Th4),
    _Th6 = al_cons([bcond, "eq", ".Lr5a_jprog_idct"], _Th5),
    _Th7 = al_cons(['cmp-i', 5, 2], _Th6),
    _Th8 = al_cons([bcond, "ne", ".Lr5a_jd_z"], _Th7),
    _Th9 = xa_r5a_jdec_row_onto(_Th8),
    _Th10 = xa_r5a_jprog_idct_onto(_Th9),
    _Th11 = al_cons([lbl, ".Lr5a_jd_z"], _Th10),
    _Th12 = al_cons([movz, 0, 0, 0], _Th11),
    _Th13 = al_cons([lbl, ".Lr5a_jd_r"], _Th12),
    _Th14 = al_cons(['str-x', 31, 28, 224], _Th13),
    al_cons([ret], _Th14)
end).

%% Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt).
% local
xa_r5a_jenc_emit_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([lbl, ".Lr5a_jtok_emit"], _Th1),
    _Th3 = al_cons([cbnz, 5, ".Lr5a_je_z"], _Th2),
    _Th4 = al_cons(['ldr-w', 5, 1, 0], _Th3),
    _Th5 = al_cons(['add-r', 5, 1, 5], _Th4),
    _Th6 = al_cons(['ldr-w', 8, 1, 4], _Th5),
    _Th7 = al_cons(['sub-i', 8, 8, 16], _Th6),
    _Th8 = al_cons(['add-r', 8, 1, 8], _Th7),
    _Th9 = al_cons(['ldur-x', 12, 1, 12], _Th8),
    _Th10 = al_cons(['ldr-w', 13, 1, 20], _Th9),
    _Th11 = al_cons([movz, 9, 0, 0], _Th10),
    _Th12 = al_cons([movz, 14, 257, 0], _Th11),
    _Th13 = al_cons([movk, 14, 257, 1], _Th12),
    _Th14 = al_cons([movz, 15, 32896, 0], _Th13),
    _Th15 = al_cons([movk, 15, 32896, 1], _Th14),
    _Th16 = al_cons([lbl, ".Lr5a_je14_lp"], _Th15),
    _Th17 = al_cons(['cmp-r', 9, 4], _Th16),
    _Th18 = al_cons([bcond, "hs", ".Lr5a_je14_dr"], _Th17),
    _Th19 = al_cons(['cmp-r', 5, 8], _Th18),
    _Th20 = al_cons([bcond, "hi", ".Lr5a_je14_dr"], _Th19),
    _Th21 = al_cons(['ldr-rw', 7, 2, 9, 1], _Th20),
    _Th22 = al_cons([ubfm, 6, 7, 26, 31], _Th21),
    _Th23 = al_cons([cbnz, 6, ".Lr5a_je14_dr"], _Th22),
    _Th24 = al_cons([ubfm, 11, 7, 16, 25], _Th23),
    _Th25 = al_cons(['ldr-rw', 0, 3, 11, 1], _Th24),
    _Th26 = al_cons([ubfm, 6, 0, 16, 31], _Th25),
    _Th27 = al_cons([ubfm, 0, 0, 0, 15], _Th26),
    _Th28 = al_cons([ubfm, 11, 7, 12, 15], _Th27),
    _Th29 = al_cons(['add-r', 10, 6, 11], _Th28),
    _Th30 = al_cons(['cmp-i', 10, 32], _Th29),
    _Th31 = al_cons([bcond, "hi", ".Lr5a_je14_dr"], _Th30),
    _Th32 = al_cons([lslv, 0, 0, 11], _Th31),
    _Th33 = al_cons([ubfm, 7, 7, 0, 11], _Th32),
    _Th34 = al_cons(['orr-r', 0, 0, 7], _Th33),
    _Th35 = al_cons([lslv, 12, 12, 10], _Th34),
    _Th36 = al_cons(['orr-r', 12, 12, 0], _Th35),
    _Th37 = al_cons(['add-r', 13, 13, 10], _Th36),
    _Th38 = al_cons(['cmp-i', 13, 32], _Th37),
    _Th39 = al_cons([bcond, "lo", ".Lr5a_je14_nx"], _Th38),
    _Th40 = al_cons(['sub-i', 13, 13, 32], _Th39),
    _Th41 = al_cons([lsrv, 0, 12, 13], _Th40),
    _Th42 = al_cons([ubfm, 0, 0, 0, 31], _Th41),
    _Th43 = al_cons(['mvn-r', 6, 0], _Th42),
    _Th44 = al_cons(['sub-r', 6, 6, 14], _Th43),
    _Th45 = al_cons(['and-r', 6, 6, 0], _Th44),
    _Th46 = al_cons(['and-r', 6, 6, 15], _Th45),
    _Th47 = al_cons([cbnz, 6, ".Lr5a_je14_ff"], _Th46),
    _Th48 = al_cons([rev32, 0, 0], _Th47),
    _Th49 = al_cons(['str-w', 0, 5, 0], _Th48),
    _Th50 = al_cons(['add-i', 5, 5, 4], _Th49),
    _Th51 = al_cons([b, ".Lr5a_je14_nx"], _Th50),
    _Th52 = al_cons([lbl, ".Lr5a_je14_ff"], _Th51),
    _Th53 = al_cons([rev32, 0, 0], _Th52),
    _Th54 = al_cons([movz, 6, 4, 0], _Th53),
    _Th55 = al_cons([lbl, ".Lr5a_je14_fl"], _Th54),
    _Th56 = al_cons([ubfm, 7, 0, 0, 7], _Th55),
    _Th57 = al_cons(['str-b', 7, 5, 0], _Th56),
    _Th58 = al_cons(['add-i', 5, 5, 1], _Th57),
    _Th59 = al_cons(['cmp-i', 7, 255], _Th58),
    _Th60 = al_cons([bcond, "ne", ".Lr5a_je14_fn"], _Th59),
    _Th61 = al_cons(['str-b', 31, 5, 0], _Th60),
    _Th62 = al_cons(['add-i', 5, 5, 1], _Th61),
    _Th63 = al_cons([lbl, ".Lr5a_je14_fn"], _Th62),
    _Th64 = al_cons([ubfm, 0, 0, 8, 63], _Th63),
    _Th65 = al_cons(['sub-i', 6, 6, 1], _Th64),
    _Th66 = al_cons([cbnz, 6, ".Lr5a_je14_fl"], _Th65),
    _Th67 = al_cons([lbl, ".Lr5a_je14_nx"], _Th66),
    _Th68 = al_cons(['add-i', 9, 9, 1], _Th67),
    _Th69 = al_cons([b, ".Lr5a_je14_lp"], _Th68),
    _Th70 = al_cons([lbl, ".Lr5a_je14_dr"], _Th69),
    _Th71 = al_cons(['cmp-i', 13, 8], _Th70),
    _Th72 = al_cons([bcond, "lo", ".Lr5a_je14_ms"], _Th71),
    _Th73 = al_cons(['sub-i', 13, 13, 8], _Th72),
    _Th74 = al_cons([lsrv, 6, 12, 13], _Th73),
    _Th75 = al_cons([ubfm, 6, 6, 0, 7], _Th74),
    _Th76 = al_cons(['str-b', 6, 5, 0], _Th75),
    _Th77 = al_cons(['add-i', 5, 5, 1], _Th76),
    _Th78 = al_cons(['cmp-i', 6, 255], _Th77),
    _Th79 = al_cons([bcond, "ne", ".Lr5a_je14_dr"], _Th78),
    _Th80 = al_cons(['str-b', 31, 5, 0], _Th79),
    _Th81 = al_cons(['add-i', 5, 5, 1], _Th80),
    _Th82 = al_cons([b, ".Lr5a_je14_dr"], _Th81),
    _Th83 = al_cons([lbl, ".Lr5a_je14_ms"], _Th82),
    _Th84 = al_cons([movz, 6, 1, 0], _Th83),
    _Th85 = al_cons([lslv, 6, 6, 13], _Th84),
    _Th86 = al_cons(['sub-i', 6, 6, 1], _Th85),
    _Th87 = al_cons(['and-r', 12, 12, 6], _Th86),
    _Th88 = al_cons(['sub-r', 5, 5, 1], _Th87),
    _Th89 = al_cons(['str-w', 5, 1, 0], _Th88),
    _Th90 = al_cons(['stur-x', 12, 1, 12], _Th89),
    _Th91 = al_cons(['str-w', 13, 1, 20], _Th90),
    _Th92 = al_cons(['str-w', 9, 1, 56], _Th91),
    _Th93 = al_cons([movz, 0, 1, 0], _Th92),
    al_cons([b, ".Lr5a_je_r"], _Th93).

%% Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15).
% local
xa_r5a_jenc_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = al_cons([ubfm, 15, 0, 12, 63], _Th1),
    _Th3 = al_cons([ubfm, 5, 0, 4, 7], _Th2),
    _Th4 = al_cons([ubfm, 0, 0, 0, 3], _Th3),
    _Th5 = al_cons(['cmp-i', 0, 14], _Th4),
    _Th6 = al_cons([bcond, "eq", ".Lr5a_jtok_emit"], _Th5),
    _Th7 = al_cons(['cmp-i', 0, 15], _Th6),
    _Th8 = al_cons([bcond, "ne", ".Lr5a_je_z"], _Th7),
    _Th9 = al_cons(['cmp-i', 5, 0], _Th8),
    _Th10 = al_cons([bcond, "eq", ".Lr5a_jenc_row"], _Th9),
    _Th11 = al_cons(['cmp-i', 5, 1], _Th10),
    _Th12 = al_cons([bcond, "eq", ".Lr5a_jenc_row"], _Th11),
    _Th13 = al_cons(['cmp-i', 5, 4], _Th12),
    _Th14 = al_cons([bcond, "eq", ".Lr5a_jenc_row"], _Th13),
    _Th15 = al_cons(['cmp-i', 5, 5], _Th14),
    _Th16 = al_cons([bcond, "eq", ".Lr5a_jenc_row"], _Th15),
    _Th17 = al_cons(['cmp-i', 5, 11], _Th16),
    _Th18 = al_cons([bcond, "eq", ".Lr5a_jenc_row"], _Th17),
    _Th19 = al_cons(['cmp-i', 5, 12], _Th18),
    _Th20 = al_cons([bcond, "eq", ".Lr5a_jenc_row"], _Th19),
    _Th21 = al_cons(['cmp-i', 5, 13], _Th20),
    _Th22 = al_cons([bcond, "eq", ".Lr5a_jenc_row"], _Th21),
    _Th23 = al_cons(['cmp-i', 5, 15], _Th22),
    _Th24 = al_cons([bcond, "ne", ".Lr5a_je_z"], _Th23),
    _Th25 = xa_r5a_jenc_row_onto(_Th24),
    _Th26 = xa_r5a_jenc_emit_onto(_Th25),
    _Th27 = al_cons([lbl, ".Lr5a_je_z"], _Th26),
    _Th28 = al_cons([movz, 0, 0, 0], _Th27),
    _Th29 = al_cons([lbl, ".Lr5a_je_r"], _Th28),
    _Th30 = al_cons(['str-x', 31, 28, 224], _Th29),
    al_cons([ret], _Th30)
end).

%% Dispatch R5 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R5 leaf).
xa_a64_r5_media_leaf_ir(Fname, Lbl) ->
    case (Fname =:= "rt_r5_png_unfilter_hw") of
        true -> xa_r5a_png_unfilter_ir(Lbl);
        false -> case (Fname =:= "rt_r5_media_ext_hw") of
            true -> xa_r5a_media_ext_ir(Lbl);
            false -> case (Fname =:= "rt_r5_inflate_hw") of
                true -> xa_r5a_inflate_ir(Lbl);
                false -> case (Fname =:= "rt_r5_color_hw") of
                    true -> xa_r5a_color_ir(Lbl);
                    false -> case (Fname =:= "rt_r5_jdec_hw") of
                        true -> xa_r5a_jdec_ir(Lbl);
                        false -> case (Fname =:= "rt_r5_jenc_hw") of
                            true -> xa_r5a_jenc_ir(Lbl);
                            false -> case (Fname =:= "rt_r5_vp8l_xform_hw") of
                                true -> xa_r5a_vp8l_xform_ir(Lbl);
                                false -> case (Fname =:= "rt_r5_idct8x8_hw") of
                                    true -> xa_r5a_idct8x8_ir(Lbl);
                                    false -> case (Fname =:= "rt_r5_fdct8x8_hw") of
                                        true -> xa_r5a_fdct8x8_ir(Lbl);
                                        false -> case (Fname =:= "rt_r5_vp8_lpf_hw") of
                                            true -> xa_r5a_vp8_lpf_ir(Lbl);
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

%% AArch64 VP8L pixel-stream decoder (`xa-r5a-vp8l-port-body`, inlined into `rt_w1r5_vp8l_dec_ext`).
%% Reloads >= 57 valid LSB-first bits of the VP8L stream at bit position q into bw.
% local
xa_r5a_vp8l_reload() ->
    ['set!', bw, [shr, [load, i64, ['i64->ptr', rp], [shr, q, 3]], ['and', q, 7]]].

%% Looks up the 10-bit primary entry at table offset off into e, resolving a len==15 secondary link; e=0 on miss.
% local
xa_r5a_vp8l_look(Off, IsB) ->
    [progn, ['set!', e, [zext, i64, [load, i32, ['i64->ptr', vt], ['+', Off, [shl, ['and', bw, 1023], 2]]]]], ['if', ['==', ['and', case al_truthy(IsB) of
    true -> [shr, e, 8];
    false -> e
end, 15], 15], ['let*', [[sb, i64, case al_truthy(IsB) of
    true -> ['and', e, 7];
    false -> ['and', [shr, e, 4], 7]
end], [ix, i64, ['+', ['and', [shr, e, case al_truthy(IsB) of
    true -> 12;
    false -> 8
end], 65535], ['and', [shr, bw, 10], ['-', [shl, 1, sb], 1]]]]], ['if', ['or', ['<', sb, 1], ['>', sb, 5], ['u>=', ix, sec_len]], ['set!', e, 0], ['set!', e, [zext, i64, [load, i32, ['i64->ptr', secp], [shl, ix, 2]]]]]]]].

%% Consumes the low `ln` bits of bw (advancing q by ln).
% local
xa_r5a_vp8l_eat(Ln) ->
    ['let', [[k, i64, Ln]], ['set!', q, ['+', q, k]], ['set!', bw, [shr, bw, k]]].

%% Reads RFC 9649 prefix symbol `code` (0..39) extra bits into v (unsigned < 4 guard; reloads bw at q first when rl).
% local
xa_r5a_vp8l_prefix(Code, V, Rl) ->
    ['if', ['u<', Code, 4], ['set!', V, ['+', Code, 1]], ['let', [[eb, i64, [shr, ['-', Code, 2], 1]]], case al_truthy(Rl) of
    true -> xa_r5a_vp8l_reload();
    false -> [progn]
end, ['set!', V, ['+', ['+', [shl, ['+', 2, ['and', Code, 1]], eb], ['and', bw, ['-', [shl, 1, eb], 1]]], 1]], xa_r5a_vp8l_eat(eb)]].

%% Stores literal ARGB px at pixel i, updates the color cache, and commits p=q, i+=1.
% local
xa_r5a_vp8l_emit() ->
    [
        progn,
        [store, i32, ['i64->ptr', dp], [shl, i, 2], [trunc, i32, px]],
        [
            'if',
            ['>', cb, 0],
            [
                store,
                i32,
                ['i64->ptr', ccp],
                [shl, [shr, ['and', ['*', px, 506832829], 4294967295], ccsh], 2],
                [trunc, i32, px]
            ]
        ],
        ['set!', i, ['+', i, 1]],
        ['set!', p, q]
    ].

%% Copies ml pixels from distance dist (with color-cache inserts), or sets status -10 on invalid back-reference.
% local
xa_r5a_vp8l_lz77() ->
    [
        'if',
        ['or', ['u>', dist, i], ['u>', ml, ['-', n, i]]],
        ['set!', st, -10],
        [
            'let',
            [[k, i64, 0]],
            [
                while,
                ['<', k, ml],
                ['set!', px, [zext, i64, [load, i32, ['i64->ptr', dp], [shl, ['-', ['+', i, k], dist], 2]]]],
                [store, i32, ['i64->ptr', dp], [shl, ['+', i, k], 2], [trunc, i32, px]],
                [
                    'if',
                    ['>', cb, 0],
                    [
                        store,
                        i32,
                        ['i64->ptr', ccp],
                        [shl, [shr, ['and', ['*', px, 506832829], 4294967295], ccsh], 2],
                        [trunc, i32, px]
                    ]
                ],
                ['set!', k, ['+', k, 1]]
            ],
            ['set!', i, ['+', i, ml]],
            ['set!', p, q]
        ]
    ].

%% Handles G symbol sym >= 256 (bw past G code): color-cache hit (sym >= 280) or LZ77 back-reference.
% local
xa_r5a_vp8l_copy() ->
    ['if', ['u>=', sym, 280], ['if', ['u>=', ['-', sym, 280], cc_sz], ['set!', st, 2], [progn, ['set!', px, [zext, i64, [load, i32, ['i64->ptr', ccp], [shl, ['-', sym, 280], 2]]]], xa_r5a_vp8l_emit()]], ['let', [[lc, i64, ['-', sym, 256]], [ml, i64, 0], [dc, i64, 0], [dv, i64, 0], [dist, i64, 0]], xa_r5a_vp8l_prefix(lc, ml, nil), xa_r5a_vp8l_look(16384, nil), ['if', ['==', e, 0], ['set!', st, 2], [progn, ['set!', dc, ['and', [shr, e, 4], 63]], xa_r5a_vp8l_eat(['and', e, 15]), ['if', ['u>=', dc, 40], ['set!', st, 2], [progn, xa_r5a_vp8l_prefix(dc, dv, true), ['if', ['>', dv, 120], ['set!', dist, ['-', dv, 120]], ['let', [[b, i64, [zext, i64, [load, i8, ['i64->ptr', pp], ['-', dv, 1]]]]], ['set!', dist, ['+', ['*', [shr, b, 4], w], ['-', 8, ['and', b, 15]]]], ['if', ['<', dist, 1], ['set!', dist, 1]]]], xa_r5a_vp8l_lz77()]]]]]].

%% Decodes R (+4096), B (+8192) and A (+12288, after one reload) following literal green g and emits the pixel.
% local
xa_r5a_vp8l_rba() ->
    [progn, xa_r5a_vp8l_look(4096, nil), ['if', ['==', e, 0], ['set!', st, 2], ['let', [[r, i64, ['and', [shr, e, 16], 255]]], xa_r5a_vp8l_eat(['and', e, 15]), xa_r5a_vp8l_look(8192, true), ['if', ['==', e, 0], ['set!', st, 2], ['let', [[b, i64, ['and', e, 255]]], ['set!', q, ['+', q, ['and', [shr, e, 8], 15]]], xa_r5a_vp8l_reload(), xa_r5a_vp8l_look(12288, nil), ['if', ['==', e, 0], ['set!', st, 2], [progn, ['set!', q, ['+', q, ['and', e, 15]]], ['set!', px, ['or', ['and', e, 4278190080], ['or', [shl, r, 16], ['or', [shl, g, 8], b]]]], xa_r5a_vp8l_emit()]]]]]]].

%% Mode 1 (G-only + const RBA) and mode 2 (four 10-bit channel tables) pixel body.
% local
xa_r5a_vp8l_m12() ->
    [progn, xa_r5a_vp8l_look(0, nil), ['if', ['==', e, 0], ['set!', st, 2], [progn, ['set!', sym, ['and', [shr, e, 4], 4095]], xa_r5a_vp8l_eat(['and', e, 15]), ['if', ['u>=', sym, 256], xa_r5a_vp8l_copy(), ['let', [[g, i64, sym]], ['if', ['==', mode, 1], [progn, ['set!', px, ['or', cpx, [shl, g, 8]]], xa_r5a_vp8l_emit()], xa_r5a_vp8l_rba()]]]]]].

%% Mode 0 (fused G+R at +0, R at +4096, B + const alpha at +8192) pixel body (guards sym >= 256 & primary-only R fusion).
% local
xa_r5a_vp8l_m0() ->
    [progn, ['set!', e, [zext, i64, [load, i32, ['i64->ptr', vt], [shl, ['and', bw, 1023], 2]]]], ['let', [[g, i64, -1], [r, i64, -1], [sec, i64, 0]], ['if', ['and', ['u<', e, 16777216], ['==', ['and', e, 15], 15]], ['let*', [[sb, i64, ['and', [shr, e, 4], 7]], [ix, i64, ['+', ['and', [shr, e, 8], 65535], ['and', [shr, bw, 10], ['-', [shl, 1, sb], 1]]]]], ['set!', sec, 1], ['if', ['or', ['<', sb, 1], ['>', sb, 5], ['u>=', ix, sec_len]], ['set!', e, 0], ['set!', e, [zext, i64, [load, i32, ['i64->ptr', secp], [shl, ix, 2]]]]]]], ['if', ['==', e, 0], ['set!', st, 2], ['if', ['!=', ['and', e, 2147483648], 0], [progn, ['set!', sym, ['and', [shr, e, 4], 4095]], ['if', ['u<', sym, 256], ['set!', st, 2], [progn, xa_r5a_vp8l_eat(['and', e, 15]), xa_r5a_vp8l_copy()]]], [progn, ['set!', g, ['and', [shr, e, 8], 255]], ['if', ['and', ['==', sec, 0], ['u>=', e, 16777216]], ['set!', r, ['and', [shr, e, 16], 255]]], xa_r5a_vp8l_eat(['and', e, 15]), ['if', ['<', r, 0], [progn, xa_r5a_vp8l_look(4096, nil), ['if', ['==', e, 0], ['set!', st, 2], [progn, ['set!', r, ['and', [shr, e, 16], 255]], xa_r5a_vp8l_eat(['and', e, 15])]]]], ['if', ['>=', r, 0], [progn, xa_r5a_vp8l_look(8192, true), ['if', ['==', e, 0], ['set!', st, 2], [progn, ['set!', q, ['+', q, ['and', [shr, e, 8], 15]]], ['set!', px, ['or', ['and', e, 4278190335], ['or', [shl, r, 16], [shl, g, 8]]]], xa_r5a_vp8l_emit()]]]]]]]]].

%% Selects the prefix group and run end for pixel i, or sets st=1 at image end / st=2 on bad gid.
% local
xa_r5a_vp8l_tile() ->
    [
        'if',
        ['u>=', i, n],
        ['set!', st, 1],
        [
            'let*',
            [[y, i64, [udiv, i, w]], [x, i64, ['-', i, ['*', y, w]]], [gid, i64, 0]],
            [
                'if',
                ['==', sh, 0],
                ['set!', tend, n],
                [
                    'let',
                    [[xe, i64, [shl, ['+', [shr, x, sh], 1], sh]]],
                    [
                        'set!',
                        gid,
                        [
                            zext,
                            i64,
                            [
                                load,
                                i32,
                                ['i64->ptr', pp],
                                ['+', moff, [shl, ['+', ['*', [shr, y, sh], stride], [shr, x, sh]], 2]]
                            ]
                        ]
                    ],
                    ['set!', tend, ['+', ['-', i, x], ['if', ['u<', xe, w], xe, w]]]
                ]
            ],
            [
                'if',
                ['u>=', gid, cnt],
                ['set!', st, 2],
                [
                    progn,
                    ['set!', mode, [zext, i64, [load, i32, ['i64->ptr', pp], ['+', 128, [shl, gid, 3]]]]],
                    ['set!', cpx, [zext, i64, [load, i32, ['i64->ptr', pp], ['+', 132, [shl, gid, 3]]]]],
                    ['set!', vt, ['+', pp, ['+', vtabs_off, ['*', gid, 20480]]]]
                ]
            ]
        ]
    ].

%% Inlined AArch64 VP8L pixel-stream decoder body for `rt_w1r5_vp8l_dec_ext` (zero dead x86-64 template stub).
xa_r5a_vp8l_port_body() ->
    ['let*', [[stp, i64, ['+', dp, st_off]], [p, i64, p0], [i, i64, i0], [n, i64, n0], [cb, i64, cb0], [w, i64, w0], [sh, i64, sh0], [stride, i64, str0], [sec_len, i64, [shr, ['-', plen, ['+', vtabs_off, ['*', cnt, 20480]]], 2]], [secp, i64, ['+', pp, ['+', vtabs_off, ['*', cnt, 20480]]]], [ccp, i64, ['+', dp, [shl, n, 2]]], [ccsh, i64, ['-', 32, cb]], [safe, i64, [shl, ['-', send, 16], 3]], [st, i64, 0], [tend, i64, 0], [mode, i64, 0], [cpx, i64, 0], [vt, i64, 0], [q, i64, 0], [bw, i64, 0], [e, i64, 0], [sym, i64, 0], [px, i64, 0]], [while, ['==', st, 0], ['if', ['u>=', i, tend], xa_r5a_vp8l_tile(), ['if', ['u>', p, safe], ['set!', st, 1], [progn, ['set!', q, p], xa_r5a_vp8l_reload(), ['if', ['==', mode, 0], xa_r5a_vp8l_m0(), xa_r5a_vp8l_m12()]]]]], ['let', [[y, i64, [udiv, i, w]]], [store, i64, ['i64->ptr', stp], 0, p], [store, i64, ['i64->ptr', stp], 8, i], [store, i64, ['i64->ptr', stp], 16, ['-', i, ['*', y, w]]], [store, i64, ['i64->ptr', stp], 24, y], [store, i64, ['i64->ptr', stp], 72, st]]].

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].


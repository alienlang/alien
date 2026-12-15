% [Alien pure view (erlang) | 52 fns, 0 structs | 0 effectful]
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
    _Th5 = xa_sba_s(
        "v-mov 19 24;r3 1319146496 19 16 20;r3 1319146496 19 17 21;r3 1319146496 19 18 22;r2 1328546816 19 19",
        _Th4
    ),
    _Th6 = al_cons(xa_r4a_r2(Nop, 28, 19), _Th5),
    _Th7 = xa_sba_s(
        "v-mov 19 25;r3 1319146496 19 16 26;r3 1319146496 19 17 27;r3 1319146496 19 18 24;r2 1328546816 19 19",
        _Th6
    ),
    _Th8 = al_cons(xa_r4a_r2(Nop, 29, 19), _Th7),
    _Th9 = xa_sba_s(
        "v-mov 19 25;r3 1319146496 19 16 24;r3 1319146496 19 17 23;r3 1319146496 19 18 31;r2 1328546816 19 19",
        _Th8
    ),
    al_cons(xa_r4a_r2(Nop, 30, 19), _Th9).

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
    _Th4 = xa_sba_s("r2 773924864 3 30", _Th3_1),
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
    _Th2 = xa_sba_s(
        "ci 0 9;bc eq .Lr5a_c9;ci 0 11;bc eq .Lr5a_c11;ci 0 10;bc ne .Lr5a_col_z;ci 5 13;bc eq .Lr5a_nv12;ci 5 3;bc eq .Lr5a_c10r;ci 5 4;bc ne .Lr5a_color;l .Lr5a_c10r;ai 8 4 1;ub 8 8 1 63;ci 8 10;bc lo .Lr5a_col_z;ci 4 20;bc lo .Lr5a_col_z;si 6 8 2;ub 6 6 3 63;ub 6 6 60 59;si 7 4 4;ub 7 7 4 63;ub 7 7 60 59;cr 7 6;bc hs .Lr5a_c10m;mr 6 7;l .Lr5a_c10m;cbz 6 .Lr5a_col_z;ar 9 3 8;ar 10 9 8;ar 11 10 8;ai 2 2 2;mr 12 6;ci 5 3;bc eq .Lr5a_c10a3;ai 1 1 8;b .Lr5a_c10h;l .Lr5a_c10a3;ai 1 1 6;l .Lr5a_c10h",
        _Th1
    ),
    _Th3 = xa_r5a_dup_s4_full(20, 91881, _Th2),
    _Th4 = xa_r5a_dup_s4_full(21, -22554, _Th3),
    _Th5 = xa_r5a_dup_s4_full(22, -46802, _Th4),
    _Th6 = xa_r5a_dup_s4_full(23, 116130, _Th5),
    _Th7 = xa_r5a_dup_s4_full(24, 32768, _Th6),
    _Th8 = xa_sba_s(
        "mz 14 128 0;r2 1308756992 26 14;mz 14 8 0;r2 1308756992 27 14;movn 13 0 0;mz 14 255 0;r2 1308691456 19 14;l .Lr5a_c10lp",
        _Th7
    ),
    _Th9 = xa_r5a_fancy_ch(3, 9, 4, 5, true, _Th8),
    _Th10 = xa_r5a_fancy_ch(10, 11, 6, 7, true, _Th9),
    _Th11 = xa_sba_s("r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0", _Th10),
    _Th12 = xa_r5a_jpeg_ycc8(0, 4, 6, _Th11),
    _Th13 = xa_sba_s("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", _Th12),
    _Th14 = xa_r5a_jpeg_ycc8(1, 5, 7, _Th13),
    _Th15 = xa_sba_s(
        "r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ci 5 4;bc eq .Lr5a_c10s4;ru 1285505072;b .Lr5a_c10nx;l .Lr5a_c10s4;ru 1285488688;l .Lr5a_c10nx;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_c10lp;mr 0 6;b .Lr5a_col_r;l .Lr5a_c9;ci 5 3;bc eq .Lr5a_c9ok;ci 5 4;bc ne .Lr5a_col_z;l .Lr5a_c9ok;ub 6 4 4 63;ub 6 6 60 59;cbz 6 .Lr5a_col_z;ar 9 3 4;mr 12 6",
        _Th14
    ),
    _Th16 = xa_r5a_dup_s4_full(20, 91881, _Th15),
    _Th17 = xa_r5a_dup_s4_full(21, -22554, _Th16),
    _Th18 = xa_r5a_dup_s4_full(22, -46802, _Th17),
    _Th19 = xa_r5a_dup_s4_full(23, 116130, _Th18),
    _Th20 = xa_r5a_dup_s4_full(24, 32768, _Th19),
    _Th21 = xa_sba_s(
        "mz 14 128 0;r2 1308756992 26 14;mz 14 255 0;r2 1308691456 19 14;l .Lr5a_c9lp;r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0;r2 1019282432 4 3;r2 1862837248 5 4;r2 789095424 4 4;v-sub h8 4 4 26;v-sub h8 5 5 26;r2 1019282432 6 9;r2 1862837248 7 6;r2 789095424 6 6;v-sub h8 6 6 26;v-sub h8 7 7 26",
        _Th20
    ),
    _Th22 = xa_r5a_jpeg_ycc8(0, 4, 6, _Th21),
    _Th23 = xa_sba_s("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", _Th22),
    _Th24 = xa_r5a_jpeg_ycc8(1, 5, 7, _Th23),
    xa_sba_s(
        "r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ci 5 4;bc eq .Lr5a_c9s4;ru 1285505072;b .Lr5a_c9nx;l .Lr5a_c9s4;ru 1285488688;l .Lr5a_c9nx;si 12 12 16;cbnz 12 .Lr5a_c9lp;mr 0 6;b .Lr5a_col_r",
        _Th24
    ).

%% Emit AArch64 NEON `flt 11 bpp=11` RGB24 -> 4:2:0 YCbCr strip pair (16px/iter, exact +1/+2 chroma bias).
%% Entry: x1=y0p, x2=s0p, x3=s1p, x4=rb, x5=bpp, x15=fbm>>12 (bits 0..3=cr, bits 4..27=pw_s).
% local
xa_r5a_color_rgb420_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lr5a_c11;ci 5 11;bc ne .Lr5a_col_z;ub 17 4 4 63;ub 17 17 60 59;cbz 17 .Lr5a_col_z;si 31 31 64;ub 7 15 0 3;ub 8 15 4 27;ar 9 1 8;mul 10 7 8;sr 10 1 10;mul 11 7 8;sr 10 10 11;al 10 10 8 4;ub 11 8 1 63;mul 11 7 11;ar 10 10 11;al 11 10 8 2",
        _Th1
    ),
    _Th3 = xa_r5a_hoist_rgb_ycc(_Th2),
    _Th4 = xa_sba_s("mr 12 17;l .Lr5a_c11lp;mr 6 2;ru 1279279296", _Th3),
    _Th5 = xa_r5a_ycc_row8(nil, 16, _Th4),
    _Th6 = xa_r5a_ycc_row8(true, 16, _Th5),
    _Th7 = xa_sba_s("str-q 6 1 0;str-q 7 31 0;mr 6 3;ru 1279279296", _Th6),
    _Th8 = xa_r5a_ycc_row8(nil, 48, _Th7),
    _Th9 = xa_r5a_ycc_row8(true, 48, _Th8),
    xa_sba_s(
        "str-q 6 9 0;str-q 7 31 32;mz 13 0 0;l .Lr5a_c11c;ai 14 31 0;al 14 14 13 1;lb 0 14 0;lb 15 14 1;ar 0 0 15;lb 15 14 32;ar 0 0 15;lb 15 14 33;ar 0 0 15;ub 15 13 0 0;ai 15 15 1;ar 0 0 15;ub 0 0 2 63;str-rb 0 10 13 0;lb 0 14 16;lb 15 14 17;ar 0 0 15;lb 15 14 48;ar 0 0 15;lb 15 14 49;ar 0 0 15;ub 15 13 0 0;ai 15 15 1;ar 0 0 15;ub 0 0 2 63;str-rb 0 11 13 0;ai 13 13 1;ci 13 8;bc lo .Lr5a_c11c;ai 1 1 16;ai 9 9 16;ai 2 2 48;ai 3 3 48;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_c11lp;ai 31 31 64;mr 0 17;b .Lr5a_col_r",
        _Th9
    ).

%% Helper: emit AArch64 block address & table setup for flt=16 modes 0..3 (4:2:0), 4 (4:4:4), 5 (4:2:2), 6 (Gray), 7..9 (4:4:4 1/2..1/8).
% local
xa_r5a_jdec_blk_addr(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lr5a_jdb_lp;lx 1 31 512;lx 7 31 616;lx 9 31 744;ci 9 4;bc hs .Lr5a_jdb_ext;ci 7 4;bc hs .Lr5a_jdb_c;mz 10 4 0;sr 10 10 9;lslv 0 26 10;ar 6 19 0;si 10 10 1;mz 2 1 0;lslv 2 2 10;sx 2 31 752;ub 2 7 0 0;lslv 2 2 10;ar 6 6 2;ci 7 2;bc lo .Lr5a_jdb_y0;lslv 2 1 10;ar 6 6 2;l .Lr5a_jdb_y0;sx 6 31 632;sx 1 31 640;mz 2 0 0;sx 2 31 624;add-i12 2 21 4;sx 2 31 648;sx 21 31 656;add-i12 2 21 4;ai 2 2 512;sx 2 31 664;b .Lr5a_jdb_go;l .Lr5a_jdb_ext;ci 9 5;bc eq .Lr5a_jdb_m5;mz 10 3 0;ci 9 7;bc lo .Lr5a_jdb_m4;mz 10 9 0;sr 10 10 9;l .Lr5a_jdb_m4;mz 2 1 0;lslv 2 2 10;sx 2 31 752;lslv 0 26 10;ar 6 19 0;cbz 7 .Lr5a_jdb_y0;lslv 2 1 10;ar 6 6 2;ci 7 1;bc eq .Lr5a_jdb_m41;ar 6 6 1;l .Lr5a_jdb_m41;ar 1 1 1;ai 7 7 3;b .Lr5a_jdb_c2;l .Lr5a_jdb_m5;mz 2 8 0;sx 2 31 752;ci 7 2;bc hs .Lr5a_jdb_m5c;al 6 19 26 4;al 6 6 7 3;b .Lr5a_jdb_y0;l .Lr5a_jdb_m5c;al 6 19 26 3;al 6 6 1 3;ci 7 2;bc eq .Lr5a_jdb_m51;al 6 6 1 2",
        _Th1
    ),
    xa_sba_s(
        "l .Lr5a_jdb_m51;ub 1 1 1 63;ai 7 7 2;b .Lr5a_jdb_c2;l .Lr5a_jdb_c;cbnz 9 .Lr5a_jdb_cs;al 6 19 26 3;al 6 6 1 4;ci 7 4;bc eq .Lr5a_jdb_cb;al 6 6 1 2;l .Lr5a_jdb_cb;ub 1 1 1 63;mz 2 8 0;sx 2 31 752;b .Lr5a_jdb_c2;l .Lr5a_jdb_cs;mz 10 4 0;sr 10 10 9;lslv 0 26 10;ar 6 19 0;lslv 2 1 10;ar 6 6 2;ci 7 4;bc eq .Lr5a_jdb_cs1;ar 6 6 1;l .Lr5a_jdb_cs1;mz 2 1 0;lslv 2 2 10;sx 2 31 752;ar 1 1 1;l .Lr5a_jdb_c2;sx 6 31 632;sx 1 31 640;si 7 7 3;sx 7 31 624;add-i12 2 21 4;ai 2 2 256;sx 2 31 648;add-i12 2 21 2;sx 2 31 656;add-i12 2 21 4;ai 2 2 1536;sx 2 31 664;l .Lr5a_jdb_go",
        _Th2
    ).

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
        xa_sba_s("r2 773924864 20 20;str-d 20 0 0;ar 0 0 1", _Th5) end,
    Row(Row(Row(Row(A1, 0, 16), 1, 17), 2, 18), 3, 19).

%% Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s).
% local
xa_r5a_idct_st4(Acc) ->
    B0 = xa_r5a_trn4x4(
        begin
            _Th1 = Acc,
            xa_sba_s("ldr-q 0 31 0;ldr-q 1 31 32;ldr-q 2 31 64;ldr-q 3 31 96", _Th1)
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
        _Th2 = al_cons(['v-add', s4, Vr, Vr, 27], _Th1_1),
        _Th3 = al_cons(xa_r4a_r2(241256448, 20, Vr), _Th2),
        xa_sba_s("r2 773924864 20 20;ru 3170893844;ar 0 0 1", _Th3) end,
    R4(R4(R4(R4(B0, 0), 1), 2), 3).

%% Emit NEON 8x8 u8 block load - 128 + transpose into [sp+256..511] (replaces 64-iter scalar load loop in flt 15!).
% local
xa_r5a_jenc_ld8x8_neon(Acc) ->
    Half = fun(A, Dst0, Dst4) -> A0 = begin
            _Th1 = A,
            xa_sba_s(
                "ldr-d 0 6 0;ar 6 6 8;ldr-d 1 6 0;ar 6 6 8;ldr-d 2 6 0;ar 6 6 8;ldr-d 3 6 0;ar 6 6 8;r2 789095424 0 0;r2 789095424 1 1;r2 789095424 2 2;r2 789095424 3 3;v-sub h8 0 0 26;v-sub h8 1 1 26;v-sub h8 2 2 26;v-sub h8 3 3 26;r2 1326490624 16 0;r2 1326490624 17 1;r2 1326490624 18 2;r2 1326490624 19 3;r2 252748800 0 0;r2 252748800 1 1;r2 252748800 2 2;r2 252748800 3 3",
                _Th1
            )
        end,
        A1 = xa_r5a_trn4x4(A0, 0, 1, 2, 3, 4, 5, 6, 7),
        A2 = xa_r5a_trn4x4(A1, 16, 17, 18, 19, 4, 5, 6, 7),
        _Th1_1 = A2,
        _Th2 = al_cons(['str-q', 0, 31, Dst0], _Th1_1),
        _Th3 = al_cons(['str-q', 1, 31, (Dst0 + 32)], _Th2),
        _Th4 = al_cons(['str-q', 2, 31, (Dst0 + 64)], _Th3),
        _Th5 = al_cons(['str-q', 3, 31, (Dst0 + 96)], _Th4),
        _Th6 = al_cons(['str-q', 16, 31, Dst4], _Th5),
        _Th7 = al_cons(['str-q', 17, 31, (Dst4 + 32)], _Th6),
        _Th8 = al_cons(['str-q', 18, 31, (Dst4 + 64)], _Th7),
        al_cons(['str-q', 19, 31, (Dst4 + 96)], _Th8) end,
    Half(Half(begin
    _Th1_2 = Acc,
    xa_sba_s("mz 10 128 0;r2 1308756992 26 10", _Th1_2)
end, 256, 384), 272, 400).

%% Emit AArch64 NEON `flt 16` Baseline JPEG MCU-row decoder (modes 0..3=4:2:0, 4=4:4:4, 5=4:2:2, 6=Gray, 7..9=4:4:4 scaled).
% local
xa_r5a_jdec_row_onto(Acc) ->
    A0 = xa_r5a_jdec_blk_addr(
        begin
            _Th1 = Acc,
            xa_sba_s(
                "l .Lr5a_jdec_row;si 31 31 768;sx 19 31 680;sx 20 31 688;sx 21 31 696;sx 22 31 704;sx 23 31 712;sx 24 31 720;sx 25 31 728;sx 26 31 736;mr 19 1;mr 20 2;mr 21 3;ub 0 15 0 3;sx 0 31 744;ub 0 15 4 27;sx 0 31 512;ub 0 15 28 51;sx 0 31 520;ar 8 19 4;sx 8 31 528;lx 22 8 0;ar 22 20 22;lx 24 8 8;lx 25 8 16;cbnz 25 .Lr5a_jdi_sh;mz 24 0 0;b .Lr5a_jdi_dn;l .Lr5a_jdi_sh;mz 1 64 0;sr 1 1 25;lslv 24 24 1;l .Lr5a_jdi_dn;lx 0 8 24;sx 0 31 592;lx 0 8 32;sx 0 31 600;lx 0 8 40;sx 0 31 608;lx 0 8 56;ar 0 20 0;sx 0 31 536;si 23 0 4;mz 26 0 0;l .Lr5a_jdm_lp;lx 1 31 520;cr 26 1;bc hs .Lr5a_jd_ok;sx 22 31 544;sx 24 31 552;sx 25 31 560;lx 0 31 592;sx 0 31 568;lx 0 31 600;sx 0 31 576;lx 0 31 608;sx 0 31 584;mz 0 0 0;sx 0 31 616",
                _Th1
            )
        end
    ),
    A1 = xa_r5a_jdec_huff(A0),
    A2 = begin
        _Th1_1 = A1,
        xa_sba_s(
            "cbnz 17 .Lr5a_jdi_fl;lx 0 31 672;ai 0 0 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lr5a_jdc_lo;mz 0 0 0;l .Lr5a_jdc_lo;ci 0 255;bc le .Lr5a_jdc_hi;mz 0 255 0;l .Lr5a_jdc_hi;r2 1308691456 0 0;lx 6 31 632;lx 1 31 640;lx 7 31 752;ci 7 1;bc ne .Lr5a_jdc_s2;str-b 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_s2;ci 7 8;bc eq .Lr5a_jdc_st;orr-r-lsl 0 0 0 8;ci 7 2;bc ne .Lr5a_jdc_s4;str-h 0 6 0;ar 6 6 1;str-h 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_s4;orr-r-lsl 0 0 0 16;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_st;str-d 0 6 0;ar 6 6 1;si 7 7 1;cbnz 7 .Lr5a_jdc_st;b .Lr5a_jdb_nx;l .Lr5a_jdi_fl;lx 0 31 672;ai 11 0 1024;ci 11 2047;bc hi .Lr5a_jd_rb;lx 7 31 752;ci 7 4;bc eq .Lr5a_jdi_4;ci 7 2;bc eq .Lr5a_jdi_2",
            _Th1_1
        )
    end,
    A3 = xa_r5a_idct2_pass_onto(
        begin
            _Th1_3 = xa_r5a_idct4_pass_onto(
                begin
                    _Th1_2 = xa_r5a_idct_pass_onto(A2, ".Lr5a_jip1", 256, 0, 1024, 11),
                    _Th2 = al_cons([b, ".Lr5a_jitr0"], _Th1_2),
                    al_cons([lbl, ".Lr5a_jdi_4"], _Th2)
                end,
                ".Lr5a_j4p1",
                32,
                2048,
                12
            ),
            xa_sba_s("b .Lr5a_jitr0;l .Lr5a_jdi_2", _Th1_3)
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
                            _Th2_1 = al_cons([lbl, ".Lr5a_jitr0"], _Th1_4),
                            al_cons(['ldr-x', 14, 31, 752], _Th2_1)
                        end,
                        0,
                        256
                    ),
                    16,
                    384
                ),
                _Th2_2 = al_cons(['cmp-i', 14, 4], _Th1_5),
                _Th3 = al_cons([bcond, "eq", ".Lr5a_jdi_4b"], _Th2_2),
                _Th4 = al_cons(['cmp-i', 14, 2], _Th3),
                al_cons([bcond, "eq", ".Lr5a_jdi_2b"], _Th4)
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
                    _Th2_3 = al_cons([b, ".Lr5a_jist0"], _Th1_6),
                    al_cons([lbl, ".Lr5a_jdi_4b"], _Th2_3)
                end,
                ".Lr5a_j4p2",
                16,
                262144,
                19
            ),
            xa_sba_s("b .Lr5a_jist0;l .Lr5a_jdi_2b", _Th1_7)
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
                    _Th2_4 = al_cons([lbl, ".Lr5a_jist0"], _Th1_8),
                    _Th3_1 = xa_r5a_dup_s4(27, 128, _Th2_4),
                    _Th4_1 = al_cons(['ldr-x', 0, 31, 632], _Th3_1),
                    _Th5 = al_cons(['ldr-x', 1, 31, 640], _Th4_1),
                    _Th6 = al_cons(['ldr-x', 14, 31, 752], _Th5),
                    _Th7 = al_cons(['cmp-i', 14, 4], _Th6),
                    _Th8 = al_cons([bcond, "eq", ".Lr5a_jist4"], _Th7),
                    _Th9 = al_cons(['cmp-i', 14, 2], _Th8),
                    al_cons([bcond, "eq", ".Lr5a_jist2"], _Th9)
                end,
                0
            ),
            16
        ),
        xa_sba_s("b .Lr5a_jdb_nx;l .Lr5a_jist4", _Th1_9)
    end,
    _Th2_5 = xa_r5a_idct_st4(_Th1_10),
    _Th3_2 = al_cons([b, ".Lr5a_jdb_nx"], _Th2_5),
    _Th4_2 = al_cons([lbl, ".Lr5a_jist2"], _Th3_2),
    _Th5_1 = al_cons(['ldr-q', 0, 31, 0], _Th4_2),
    _Th6_1 = al_cons(['ldr-q', 1, 31, 32], _Th5_1),
    _Th7_1 = al_cons(xa_r4a_r3(1317021696, 2, 0, 1), _Th6_1),
    _Th8_1 = al_cons(xa_r4a_r3(1317038080, 3, 0, 1), _Th7_1),
    _Th9_1 = al_cons(['v-add', s4, 2, 2, 27], _Th8_1),
    _Th10 = al_cons(['v-add', s4, 3, 3, 27], _Th9_1),
    _Th11 = al_cons(xa_r4a_r2(241256448, 20, 2), _Th10),
    _Th12 = al_cons(xa_r4a_r2(1314998272, 20, 3), _Th11),
    _Th13 = al_cons(xa_r4a_r2(773924864, 20, 20), _Th12),
    _Th14 = al_cons(['str-d', 20, 31, 0], _Th13),
    _Th15 = al_cons(['ldr-h', 10, 31, 0], _Th14),
    _Th16 = al_cons(['str-h', 10, 0, 0], _Th15),
    _Th17 = al_cons(['add-r', 0, 0, 1], _Th16),
    _Th18 = al_cons(['ldr-h', 10, 31, 4], _Th17),
    _Th19 = al_cons(['str-h', 10, 0, 0], _Th18),
    _Th20 = al_cons([lbl, ".Lr5a_jdb_nx"], _Th19),
    _Th21 = al_cons(['ldr-x', 9, 31, 744], _Th20),
    _Th22 = al_cons([movz, 0, 6, 0], _Th21),
    _Th23 = al_cons(['cmp-i', 9, 4], _Th22),
    _Th24 = al_cons([bcond, "lo", ".Lr5a_jdb_n2"], _Th23),
    _Th25 = al_cons([movz, 0, 3, 0], _Th24),
    _Th26 = al_cons(['cmp-i', 9, 5], _Th25),
    _Th27 = al_cons([bcond, "ne", ".Lr5a_jdb_n1"], _Th26),
    _Th28 = al_cons([movz, 0, 4, 0], _Th27),
    _Th29 = al_cons([b, ".Lr5a_jdb_n2"], _Th28),
    _Th30 = al_cons([lbl, ".Lr5a_jdb_n1"], _Th29),
    _Th31 = al_cons(['cmp-i', 9, 6], _Th30),
    _Th32 = al_cons([bcond, "ne", ".Lr5a_jdb_n2"], _Th31),
    _Th33 = al_cons([movz, 0, 1, 0], _Th32),
    _Th34 = al_cons([lbl, ".Lr5a_jdb_n2"], _Th33),
    _Th35 = al_cons(['ldr-x', 7, 31, 616], _Th34),
    _Th36 = al_cons(['add-i', 7, 7, 1], _Th35),
    _Th37 = al_cons(['str-x', 7, 31, 616], _Th36),
    _Th38 = al_cons(['cmp-r', 7, 0], _Th37),
    _Th39 = al_cons([bcond, "lo", ".Lr5a_jdb_lp"], _Th38),
    _Th40 = al_cons(['add-i', 26, 26, 1], _Th39),
    _Th41 = al_cons([b, ".Lr5a_jdm_lp"], _Th40),
    _Th42 = al_cons([lbl, ".Lr5a_jd_rb"], _Th41),
    _Th43 = al_cons(['ldr-x', 22, 31, 544], _Th42),
    _Th44 = al_cons(['ldr-x', 24, 31, 552], _Th43),
    _Th45 = al_cons(['ldr-x', 25, 31, 560], _Th44),
    _Th46 = al_cons(['ldr-x', 0, 31, 568], _Th45),
    _Th47 = al_cons(['str-x', 0, 31, 592], _Th46),
    _Th48 = al_cons(['ldr-x', 0, 31, 576], _Th47),
    _Th49 = al_cons(['str-x', 0, 31, 600], _Th48),
    _Th50 = al_cons(['ldr-x', 0, 31, 584], _Th49),
    _Th51 = al_cons(['str-x', 0, 31, 608], _Th50),
    _Th52 = al_cons([movz, 7, 1, 0], _Th51),
    _Th53 = al_cons([b, ".Lr5a_jd_fn"], _Th52),
    _Th54 = al_cons([lbl, ".Lr5a_jd_ok"], _Th53),
    _Th55 = al_cons([movz, 7, 0, 0], _Th54),
    _Th56 = al_cons([lbl, ".Lr5a_jd_fn"], _Th55),
    _Th57 = al_cons([cbnz, 25, ".Lr5a_jdo_sh"], _Th56),
    _Th58 = al_cons([movz, 24, 0, 0], _Th57),
    _Th59 = al_cons([b, ".Lr5a_jdo_dn"], _Th58),
    _Th60 = al_cons([lbl, ".Lr5a_jdo_sh"], _Th59),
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
    _Th3 = xa_sba_s(
        "al 6 26 26 1;al 6 20 6 4;lx 8 31 1032;ai 9 31 640;ai 10 31 896;ai 11 31 960;mz 12 8 0;l .Lr5a_r16lp;ru 1279279296",
        _Th2
    ),
    _Th4 = xa_r5a_ycc_row8(nil, 16, _Th3),
    _Th5 = xa_r5a_ycc_row8(true, 16, _Th4),
    _Th6 = xa_sba_s("str-q 6 9 0;str-q 7 31 0;ar 6 6 8;ru 1279279296", _Th5),
    _Th7 = xa_r5a_ycc_row8(nil, 48, _Th6),
    _Th8 = xa_r5a_ycc_row8(true, 48, _Th7),
    xa_sba_s(
        "str-q 6 9 16;str-q 7 31 32;ar 6 6 8;ai 9 9 32;mz 13 0 0;l .Lr5a_r16c;ai 14 31 0;al 14 14 13 1;lb 0 14 0;lb 1 14 1;ar 0 0 1;lb 1 14 32;ar 0 0 1;lb 1 14 33;ar 0 0 1;ub 1 13 0 0;ai 1 1 1;ar 0 0 1;ub 0 0 2 63;str-rb 0 10 13 0;lb 0 14 16;lb 1 14 17;ar 0 0 1;lb 1 14 48;ar 0 0 1;lb 1 14 49;ar 0 0 1;ub 1 13 0 0;ai 1 1 1;ar 0 0 1;ub 0 0 2 63;str-rb 0 11 13 0;ai 13 13 1;ci 13 8;bc lo .Lr5a_r16c;ai 10 10 8;ai 11 11 8;si 12 12 1;cbnz 12 .Lr5a_r16lp;b .Lr5a_je_nrgb",
        _Th8
    ).

%% Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!).
% local
xa_r5a_jenc_rgb8(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s("l .Lr5a_je_rgb8", _Th1),
    _Th3 = xa_r5a_hoist_rgb_ycc(_Th2),
    _Th4 = xa_sba_s(
        "al 6 26 26 1;al 6 20 6 3;lx 8 31 1032;ai 9 31 640;ai 10 31 704;ai 11 31 768;mz 12 8 0;l .Lr5a_r8lp;ru 205537472;r2 789095424 3 0;r2 789095424 4 1;r2 789095424 5 2",
        _Th3
    ),
    _Th5 = xa_r5a_ycc4_half(nil, _Th4),
    _Th6 = xa_r5a_ycc4_half(true, _Th5),
    xa_sba_s(
        "r2 773924864 6 28;str-d 6 9 0;r2 773924864 7 29;str-d 7 10 0;r2 773924864 3 30;str-d 3 11 0;ar 6 6 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 1;cbnz 12 .Lr5a_r8lp;b .Lr5a_je_nrgb",
        _Th6
    ).

%% Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27.
% local
xa_r5a_jenc_quant_neon(Acc) ->
    _Th1 = Acc,
    xa_sba_s(
        "lx 0 31 1064;mr 10 21;cbz 0 .Lr5a_jeq_y;ai 10 10 384;l .Lr5a_jeq_y;ai 8 21 1600;ai 9 31 512;ai 7 31 0;mz 15 1 0;mz 27 0 0;mz 6 0 0;l .Lr5a_jeq_lp;ldr-q 0 7 0;al 11 10 6 1;ldr-d 2 11 0;ldr-d 3 11 128;ldr-d 4 11 256;r2 789619712 2 2;r2 789619712 3 3;r2 789619712 4 4;v-sshr s4 5 0 31;e 1 0 5;s 1 1 5;a 1 1 2;u 1 1 1;m 1 1 3;u 1 1 16;m 1 1 4;u 1 1 16;e 1 1 5;s 1 1 5;r2 241248256 1 1;fmov-xd 0 1;cbz 0 .Lr5a_jeq_nx;mr 11 6;l .Lr5a_jeq_sc;ub 1 0 0 15;cbz 1 .Lr5a_jeq_sn;ldr-rb 12 8 11 0;str-rh 1 9 12 1;lslv 14 15 12;orr-r 27 27 14;l .Lr5a_jeq_sn;ub 0 0 16 63;ai 11 11 1;cbnz 0 .Lr5a_jeq_sc;l .Lr5a_jeq_nx;ai 7 7 16;ai 6 6 4;ci 6 64;bc lo .Lr5a_jeq_lp",
        _Th1
    ).

%% Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude.
% local
xa_r5a_jenc_tok(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lr5a_je_tok;ai 12 19 64;mz 0 0 0;ub 11 27 0 0;cbz 11 .Lr5a_jt_dcz;ldr-h 0 31 512;sb 0 0 0 15;l .Lr5a_jt_dcz;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 2047;ci 6 4094;bc hi .Lr5a_je_err;mz 1 0 0;mz 2 0 0;cbz 0 .Lr5a_jt_dem;sb 6 0 63 63;eor-r 2 0 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 0 6;lslv 2 2 3;lsrv 2 2 3;l .Lr5a_jt_dem;mz 11 0 0;cbz 7 .Lr5a_jt_db0;mz 11 256 0;l .Lr5a_jt_db0;ar 11 11 1;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;mz 10 512 0;cbz 7 .Lr5a_jt_ab0;mz 10 768 0;l .Lr5a_jt_ab0;ub 27 27 1 63;mz 13 0 0;cbz 27 .Lr5a_jt_aend;l .Lr5a_jt_alp;rbit 8 27;clz 8 8;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;ai 6 14 1023;ci 6 2046;bc hi .Lr5a_je_err;l .Lr5a_jt_zrl;ci 9 16;bc lo .Lr5a_jt_asym;si 9 9 16;ai 11 10 240;ldr-rw 0 12 11 1",
        _Th1
    ),
    xa_sba_s(
        "ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 31 11 16;sw 2 22 0;ai 22 22 4;b .Lr5a_jt_zrl;l .Lr5a_jt_asym;sb 6 14 63 63;eor-r 2 14 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 14 6;lslv 2 2 3;lsrv 2 2 3;orr-r-lsl 11 1 9 4;ar 11 11 10;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;cbnz 27 .Lr5a_jt_alp;l .Lr5a_jt_aend;ci 13 63;bc ge .Lr5a_je_bdn;ldr-rw 0 12 10 1;ai 0 0 1;str-rw 0 12 10 1;orr-r-lsl 2 31 10 16;sw 2 22 0;ai 22 22 4",
        _Th2
    ).

%% Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/15` fused JPEG fast & opt encoder (Gray8, Y420, RGB24->Y420, Y444).
% local
xa_r5a_jenc_row_onto(Acc) ->
    A0 = begin
        _Th1 = Acc,
        xa_sba_s(
            "l .Lr5a_jenc_row;si 31 31 1216;sx 19 31 1120;sx 20 31 1128;sx 21 31 1136;sx 22 31 1144;sx 23 31 1152;sx 24 31 1160;sx 25 31 1168;sx 26 31 1176;sx 27 31 1184;mr 19 1;mr 20 2;mr 21 3;sx 5 31 1024;ub 0 15 4 27;sx 0 31 1032;sx 4 31 1040;lw 22 19 0;ar 22 19 22;lw 23 19 4;ar 23 19 23;mz 0 0 0;ci 5 4;bc eq .Lr5a_je_io;ci 5 5;bc eq .Lr5a_je_io;ci 5 15;bc ne .Lr5a_je_nf;l .Lr5a_je_io;mz 0 1 0;si 23 23 1600;b .Lr5a_je_rs;l .Lr5a_je_nf;si 23 23 3072;l .Lr5a_je_rs;sx 0 31 1048;ldur-x 24 19 12;lw 25 19 20;lw 0 19 28;si 0 0 2048;sx 0 31 1072;lw 0 19 32;si 0 0 2048;sx 0 31 1080;lw 0 19 36;si 0 0 2048;sx 0 31 1088;mz 26 0 0;l .Lr5a_jem_lp;lx 0 31 1040;cr 26 0;bc hs .Lr5a_je_dn;cr 22 23;bc hi .Lr5a_je_dn;lx 0 31 1024;ci 0 13;bc eq .Lr5a_je_rgb8;ci 0 11;bc eq .Lr5a_je_r16g;ci 0 15;bc ne .Lr5a_je_nrgb;l .Lr5a_je_r16g",
            _Th1
        )
    end,
    A1 = begin
        _Th1_1 = xa_r5a_jenc_rgb8(xa_r5a_jenc_rgb16(A0)),
        _Th2 = xa_sba_s(
            "l .Lr5a_je_nrgb;mz 0 0 0;sx 0 31 1056;l .Lr5a_jeb_lp;lx 5 31 1024;lx 7 31 1056;cbz 5 .Lr5a_jeb_g;ci 5 4;bc ne .Lr5a_jeb_y4;l .Lr5a_jeb_g;al 6 20 26 3;lx 8 31 1032;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_y4;ci 5 12;bc eq .Lr5a_jeb_s2;ci 5 13;bc eq .Lr5a_jeb_r8;ci 5 11;bc eq .Lr5a_jeb_r16;ci 5 15;bc eq .Lr5a_jeb_r16;lx 8 31 1032;ci 7 4;bc hs .Lr5a_jeb_s1c;al 6 20 26 4;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lr5a_jeb_s1y;al 6 6 8 3;l .Lr5a_jeb_s1y;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_s1c;al 6 20 26 3;al 6 6 8 4;ci 7 4;bc eq .Lr5a_jeb_s1cb;al 6 6 8 2;l .Lr5a_jeb_s1cb;ub 8 8 1 63;si 0 7 3;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_s2;lx 8 31 1032;al 6 20 26 3;cbz 7 .Lr5a_jeb_s2g;al 6 6 8 3;ci 7 1;bc eq .Lr5a_jeb_s2g;al 6 6 8 3;l .Lr5a_jeb_s2g;sx 7 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r8;ai 6 31 640;al 6 6 7 6;mz 8 8 0;sx 7 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r16;ci 7 4",
            _Th1_1
        ),
        _Th3 = xa_sba_s(
            "bc hs .Lr5a_jeb_r16c;ai 6 31 640;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lr5a_jeb_r16y;ai 6 6 128;l .Lr5a_jeb_r16y;mz 8 16 0;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r16c;ai 6 31 896;ci 7 4;bc eq .Lr5a_jeb_r16cb;ai 6 6 64;l .Lr5a_jeb_r16cb;mz 8 8 0;si 0 7 3;sx 0 31 1064;l .Lr5a_jeb_ld",
            _Th2
        ),
        xa_r5a_jenc_ld8x8_neon(_Th3)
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
        xa_sba_s("lx 0 31 1048;cbnz 0 .Lr5a_je_tok", _Th1_2)
    end,
    _Th2_1 = xa_r5a_jenc_huff(_Th1_3),
    _Th3_1 = al_cons([b, ".Lr5a_je_bdn"], _Th2_1),
    _Th4 = xa_r5a_jenc_tok(_Th3_1),
    xa_r5a_jenc_row_epilogue(_Th4).

%% Emit AArch64 NEON 16-pixel NV12/NV21 chroma load (`ld2 {v4.8b,v5.8b}, [x3], #16`) + 2x replicate -> v4..v7 (u16), Y -> v0..v1.
% local
xa_r5a_nv12_ld(Pfx, Acc) ->
    Lsw = (Pfx ++ "_sw"),
    Ldn = (Pfx ++ "_dn"),
    _Th1 = Acc,
    _Th2 = xa_sba_s("ru 215973988", _Th1),
    _Th3 = al_cons([tbnz, 7, 1, Lsw], _Th2),
    _Th4 = xa_sba_s("ru 1308899460;ru 1308965030", _Th3),
    _Th5 = al_cons([b, Ldn], _Th4),
    _Th6 = al_cons([lbl, Lsw], _Th5),
    _Th7 = xa_sba_s("ru 1308899462;ru 1308965028", _Th6),
    _Th8 = al_cons([lbl, Ldn], _Th7),
    xa_sba_s(
        "r2 1862837248 5 4;r2 789095424 4 4;r2 1862837248 7 6;r2 789095424 6 6;r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0",
        _Th8
    ).

%% Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
%% Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
% local
xa_r5a_nv12_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lr5a_nv12;ub 6 4 4 63;ub 6 6 60 59;cbz 6 .Lr5a_col_z;ub 7 15 0 3;mr 12 6;ru 1325918195;tbnz 7 0 .Lr5a_nvf",
        _Th1
    ),
    _Th3 = xa_r5a_dup_s4_full(20, 19077, _Th2),
    _Th4 = xa_r5a_dup_s4_full(21, 26149, _Th3),
    _Th5 = xa_r5a_dup_s4_full(22, 6419, _Th4),
    _Th6 = xa_r5a_dup_s4_full(23, 13320, _Th5),
    _Th7 = xa_r5a_dup_s4_full(24, 33050, _Th6),
    _Th8 = xa_r5a_dup_s4_full(25, -14234, _Th7),
    _Th9 = xa_r5a_dup_s4_full(26, 8708, _Th8),
    _Th10 = xa_sba_s("l .Lr5a_nvs_lp", _Th9),
    _Th11 = xa_r5a_nv12_ld(".Lr5a_nvs", _Th10),
    _Th12 = xa_r5a_dup_s4_full(18, -17685, _Th11),
    _Th13 = xa_r5a_vp8_yuv8(0, 4, 6, _Th12),
    _Th14 = xa_sba_s("v-mov 0 28;v-mov 4 29;v-mov 6 30", _Th13),
    _Th15 = xa_r5a_vp8_yuv8(1, 5, 7, _Th14),
    _Th16 = xa_sba_s(
        "r2 773924864 16 0;r2 773924864 17 4;r2 773924864 18 6;r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ru 1285488688;si 12 12 16;cbnz 12 .Lr5a_nvs_lp;mr 0 6;b .Lr5a_col_r;l .Lr5a_nvf",
        _Th15
    ),
    _Th17 = xa_r5a_dup_s4_full(20, 91881, _Th16),
    _Th18 = xa_r5a_dup_s4_full(21, -22554, _Th17),
    _Th19 = xa_r5a_dup_s4_full(22, -46802, _Th18),
    _Th20 = xa_r5a_dup_s4_full(23, 116130, _Th19),
    _Th21 = xa_r5a_dup_s4_full(24, 32768, _Th20),
    _Th22 = xa_sba_s("mz 14 128 0;r2 1308756992 26 14;l .Lr5a_nvf_lp", _Th21),
    _Th23 = xa_r5a_nv12_ld(".Lr5a_nvf", _Th22),
    _Th24 = xa_sba_s("v-sub h8 4 4 26;v-sub h8 5 5 26;v-sub h8 6 6 26;v-sub h8 7 7 26", _Th23),
    _Th25 = xa_r5a_jpeg_ycc8(0, 4, 6, _Th24),
    _Th26 = xa_sba_s("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", _Th25),
    _Th27 = xa_r5a_jpeg_ycc8(1, 5, 7, _Th26),
    xa_sba_s(
        "r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ru 1285488688;si 12 12 16;cbnz 12 .Lr5a_nvf_lp;mr 0 6;b .Lr5a_col_r",
        _Th27
    ).

%% Top-level AArch64 NEON color leaf (`rt_r5_color_hw`: flt 9/10/11 row & strip color kernels).
% local
xa_r5a_color_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", _Th1),
    _Th3 = xa_r5a_color_row_onto(_Th2),
    _Th4 = xa_r5a_color_rgb420_onto(_Th3),
    _Th5 = xa_r5a_color_onto(_Th4),
    _Th6 = xa_r5a_nv12_onto(_Th5),
    xa_sba_s("l .Lr5a_col_z;mz 0 0 0;l .Lr5a_col_r;sx 31 28 224;ret", _Th6)
end).

%% Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT reusing Wave M1A NEON IDCT!
% local
xa_r5a_jprog_idct_onto(Acc) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = xa_sba_s(
            "l .Lr5a_jprog_idct;si 31 31 640;sx 19 31 512;sx 20 31 520;sx 21 31 528;sx 22 31 536;sx 23 31 544;sx 24 31 552;sx 25 31 560;sx 26 31 568;sx 27 31 576;mr 19 1;mr 20 2;mr 21 3;mr 22 15;mr 23 4;ub 24 15 61 60;mz 25 0 0;l .Lr5a_jpi_by;cr 25 23;bc hs .Lr5a_jpi_dn;mz 26 0 0;l .Lr5a_jpi_bx;cr 26 22;bc hs .Lr5a_jpi_byn;mul 6 25 22;ar 6 6 26;al 6 20 6 7;ub 0 25 61 60;mul 27 0 24;al 27 27 26 3;ar 27 27 19;lx 0 6 0;ub 0 0 16 63;mz 7 8 0;l .Lr5a_jpi_dck;ar 1 6 7;lx 1 1 0;orr-r 0 0 1;ai 7 7 8;ci 7 128;bc lo .Lr5a_jpi_dck;cbnz 0 .Lr5a_jpi_fl;ldr-h 0 6 0;sb 0 0 0 15;ldr-h 1 21 0;sb 1 1 0 15;mul 0 0 1;ai 0 0 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lr5a_jpi_dc1;mz 0 0 0;l .Lr5a_jpi_dc1;ci 0 255;bc le .Lr5a_jpi_dc2;mz 0 255 0;l .Lr5a_jpi_dc2;r2 1308691456 0 0;mr 1 27;mz 2 8 0;l .Lr5a_jpi_dcl;str-d 0 1 0;ar 1 1 24;si 2 2 1;cbnz 2 .Lr5a_jpi_dcl;b .Lr5a_jpi_bxn;l .Lr5a_jpi_fl;mz 7 0 0;ai 8 21 128",
            _Th1
        ),
        xa_sba_s(
            "l .Lr5a_jpi_sc;al 9 6 7 1;ldr-h 0 9 0;sb 0 0 0 15;al 10 21 7 1;ldr-h 1 10 0;sb 1 1 0 15;mul 0 0 1;ar 11 8 7;lb 2 11 0;ai 12 31 0;al 12 12 2 2;sw 0 12 0;ai 7 7 1;ci 7 64;bc lo .Lr5a_jpi_sc",
            _Th2
        )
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
                _Th3 = al_cons(['mov-rr', 0, 27], _Th2_1),
                al_cons(['mov-rr', 1, 24], _Th3)
            end,
            0
        ),
        16
    ),
    xa_sba_s(
        "l .Lr5a_jpi_bxn;ai 26 26 1;b .Lr5a_jpi_bx;l .Lr5a_jpi_byn;ai 25 25 1;b .Lr5a_jpi_by;l .Lr5a_jpi_dn;lx 19 31 512;lx 20 31 520;lx 21 31 528;lx 22 31 536;lx 23 31 544;lx 24 31 552;lx 25 31 560;lx 26 31 568;lx 27 31 576;ai 31 31 640;mz 0 1 0;b .Lr5a_jd_r",
        _Th1_2
    ).

%% Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..9 & flt 19 bpp=8 8x8 prog IDCT).
% local
xa_r5a_jdec_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s(
        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 5 8;bc eq .Lr5a_jprog_idct;ci 5 2;bc ne .Lr5a_jd_z",
        _Th1
    ),
    _Th3 = xa_r5a_jdec_row_onto(_Th2),
    _Th4 = xa_r5a_jprog_idct_onto(_Th3),
    xa_sba_s("l .Lr5a_jd_z;mz 0 0 0;l .Lr5a_jd_r;sx 31 28 224;ret", _Th4)
end).

%% Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt).
% local
xa_r5a_jenc_emit_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lr5a_jtok_emit;cbnz 5 .Lr5a_je_z;lw 5 1 0;ar 5 1 5;lw 8 1 4;si 8 8 16;ar 8 1 8;ldur-x 12 1 12;lw 13 1 20;mz 9 0 0;mz 14 257 0;movk 14 257 1;mz 15 32896 0;movk 15 32896 1;l .Lr5a_je14_lp;cr 9 4;bc hs .Lr5a_je14_dr;cr 5 8;bc hi .Lr5a_je14_dr;ldr-rw 7 2 9 1;ub 6 7 26 31;cbnz 6 .Lr5a_je14_dr;ub 11 7 16 25;ldr-rw 0 3 11 1;ub 6 0 16 31;ub 0 0 0 15;ub 11 7 12 15;ar 10 6 11;ci 10 32;bc hi .Lr5a_je14_dr;lslv 0 0 11;ub 7 7 0 11;orr-r 0 0 7;lslv 12 12 10;orr-r 12 12 0;ar 13 13 10;ci 13 32;bc lo .Lr5a_je14_nx;si 13 13 32;lsrv 0 12 13;ub 0 0 0 31;mvn-r 6 0;sr 6 6 14;and-r 6 6 0;and-r 6 6 15;cbnz 6 .Lr5a_je14_ff;rev32 0 0;sw 0 5 0;ai 5 5 4;b .Lr5a_je14_nx;l .Lr5a_je14_ff;rev32 0 0;mz 6 4 0;l .Lr5a_je14_fl;ub 7 0 0 7;str-b 7 5 0;ai 5 5 1;ci 7 255;bc ne .Lr5a_je14_fn;str-b 31 5 0;ai 5 5 1;l .Lr5a_je14_fn;ub 0 0 8 63;si 6 6 1;cbnz 6 .Lr5a_je14_fl;l .Lr5a_je14_nx;ai 9 9 1;b .Lr5a_je14_lp",
        _Th1
    ),
    xa_sba_s(
        "l .Lr5a_je14_dr;ci 13 8;bc lo .Lr5a_je14_ms;si 13 13 8;lsrv 6 12 13;ub 6 6 0 7;str-b 6 5 0;ai 5 5 1;ci 6 255;bc ne .Lr5a_je14_dr;str-b 31 5 0;ai 5 5 1;b .Lr5a_je14_dr;l .Lr5a_je14_ms;mz 6 1 0;lslv 6 6 13;si 6 6 1;and-r 12 12 6;sr 5 5 1;sw 5 1 0;stur-x 12 1 12;sw 13 1 20;sw 9 1 56;mz 0 1 0;b .Lr5a_je_r",
        _Th2
    ).

%% Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15).
% local
xa_r5a_jenc_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s(
        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 14;bc eq .Lr5a_jtok_emit;ci 0 15;bc ne .Lr5a_je_z;ci 5 0;bc eq .Lr5a_jenc_row;ci 5 1;bc eq .Lr5a_jenc_row;ci 5 4;bc eq .Lr5a_jenc_row;ci 5 5;bc eq .Lr5a_jenc_row;ci 5 11;bc eq .Lr5a_jenc_row;ci 5 12;bc eq .Lr5a_jenc_row;ci 5 13;bc eq .Lr5a_jenc_row;ci 5 15;bc ne .Lr5a_je_z",
        _Th1
    ),
    _Th3 = xa_r5a_jenc_row_onto(_Th2),
    _Th4 = xa_r5a_jenc_emit_onto(_Th3),
    xa_sba_s("l .Lr5a_je_z;mz 0 0 0;l .Lr5a_je_r;sx 31 28 224;ret", _Th4)
end).

%% --- Hand-assembled AArch64 ARMv8.0 NEON SIMD Batch Leaf (`rt_simd_batch_hw`) ---
%% Materialize 32-bit unsigned constant `v` into AArch64 GPR `r`.
% local
xa_sba_li32(R, V, Acc) ->
    Lo = (V band 65535),
    Hi = ((V bsr 16) band 65535),
    case (Hi == 0) of
        true -> al_cons([movz, R, Lo, 0], Acc);
        false -> [[movk, R, Hi, 1] | al_cons([movz, R, Lo, 0], Acc)]
    end.

%% Broadcast 32-bit constant `v` into NEON `s4` vector register `vd` via `x14`.
% local
xa_sba_dup(Vd, V, Acc) ->
    al_cons(['v-dup-gpr', s4, Vd, 14], xa_sba_li32(14, V, Acc)).

%% Broadcast space-separated `vd val` pairs from string `s[i..n)`.
% local
xa_sba_dups_lp(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            S1 = string_find(S, " ", I),
            S2 = string_find(S, " ", al_wrap((S1 + 1))),
            E = case (S2 < 0) of
                true -> N;
                false -> S2
            end,
            xa_sba_dups_lp(
                S,
                al_wrap((E + 1)),
                N,
                xa_sba_dup(xa_sba_du(S, I, S1, 0), xa_sba_du(S, al_wrap((S1 + 1)), E, 0), Acc)
            )
    end.

%% Broadcast space-separated `vd val` pairs from string `s` onto `acc`.
% local
xa_sba_dups(S, Acc) ->
    case (S =:= "") of
        true -> Acc;
        false -> xa_sba_dups_lp(S, 0, al_len(S), Acc)
    end.

%% Emit NEON `shl.4s vd, vn, #s`.
% local
xa_sba_shl(Vd, Vn, S, Acc) ->
    al_cons(xa_r4a_r2((1327518720 bor al_wrap((S bsl 16))), Vd, Vn), Acc).

%% Emit NEON `sshr.4s vd, vn, #s`.
% local
xa_sba_sshr(Vd, Vn, S, Acc) ->
    al_cons(xa_r4a_r2((1327498240 bor al_wrap((al_wrap((32 - S)) bsl 16))), Vd, Vn), Acc).

%% Emit NEON unsigned 32x32->64 high-multiply `(vn * vm) >> sh` into `vd` using scratch `t0, t1`.
% local
xa_sba_mulhi(Vd, Vn, Vm, Sh, T0, T1, Acc) ->
    A0 = [xa_r4a_r3(1856028672, T1, Vn, Vm) | al_cons(xa_r4a_r3(782286848, T0, Vn, Vm), Acc)],
    case (Sh == 32) of
        true -> al_cons(xa_r4a_r3(1317033984, Vd, T0, T1), A0);
        false ->
            Shw = (1866466304 bor al_wrap((al_wrap((64 - Sh)) bsl 16))),
            [xa_r4a_r3(1317017600, Vd, T0, T1) | [xa_r4a_r2(Shw, T1, T1) | al_cons(xa_r4a_r2(Shw, T0, T0), A0)]]
    end.

%% Emit branchless lane-wise `vx == 0 ? 1 : 0` into `vd` (`vz = 0`, `v1 = 1`).
% local
xa_sba_isz(Vd, Vx, Vz, V1, Vt, Acc) ->
    [['v-eor', b16, Vd, Vd, V1] | [['v-ushr', s4, Vd, Vd, 31] | [['v-orr', b16, Vd, Vx, Vt] | al_cons(['v-sub', s4, Vt, Vz, Vx], Acc)]]].

%% Emit 4-key scalar `fmix64` spilling lo32 / (hi32 | 1) to `[sp + 0..31]`.
% local
xa_sba_fmix4(K, Acc) ->
    case (K >= 4) of
        true -> Acc;
        false ->
            xa_sba_fmix4(
                (K + 1),
                al_cons(['str-w', 6, 31, (16 + (K * 4))], xa_sba_s(
                    "ubfm 6 6 32 63;movz 7 1 0;orr-r 6 6 7",
                    al_cons(['str-w', 6, 31, (K * 4)], xa_sba_s(
                        "eor-r 6 6 14;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 12;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 13;ubfm 7 6 33 63;eor-r 6 6 7",
                        al_cons(['ldr-x', 6, 2, (K * 8)], Acc)
                    ))
                ))
            )
    end.

%% Emit 4-lane NEON Murmur3 finalizer + Lemire fast-range column index into `vd`.
% local
xa_sba_col4(Vd, Vn, Acc) ->
    xa_sba_mulhi(
        Vd,
        Vd,
        22,
        32,
        4,
        5,
        begin
            _Th1 = Acc,
            _Th2 = al_cons(['v-ushr', s4, 4, Vn, 16], _Th1),
            _Th3 = al_cons(['v-eor', b16, Vd, Vn, 4], _Th2),
            _Th4 = al_cons(['v-mul', s4, Vd, Vd, 20], _Th3),
            _Th5 = al_cons(['v-ushr', s4, 4, Vd, 13], _Th4),
            _Th6 = al_cons(['v-eor', b16, Vd, Vd, 4], _Th5),
            _Th7 = al_cons(['v-mul', s4, Vd, Vd, 21], _Th6),
            _Th8 = al_cons(['v-ushr', s4, 4, Vd, 16], _Th7),
            al_cons(['v-eor', b16, Vd, Vd, 4], _Th8)
        end
    ).

%% Emit one CMS3 row saturating-add (`add-p`) or running-min lookup for lane offset `o`.
% local
xa_sba_cms_row(R, O, Base, AddP, Acc) ->
    xa_sba_s(
        case al_truthy(AddP) of
            true -> "ldr-w 7 6 0;sbfm 7 7 0 31;add-r 7 7 15;cmp-r 7 16;csel 7 16 7 \"gt\";str-w 7 6 0";
            false -> case (R == 0) of
                true -> "ldr-w 7 6 0;sbfm 7 7 0 31";
                false -> "ldr-w 8 6 0;sbfm 8 8 0 31;cmp-r 8 7;csel 7 8 7 \"lt\""
            end
        end,
        [['add-r', 6, Base, 6] | [[ubfm, 6, 6, 62, 61] | al_cons(['ldr-w', 6, 31, ((R * 16) + O)], Acc)]]
    ).

%% Apply 4-key CMS3 row updates or unbiased min-sum accumulation across all 3 rows.
% local
xa_sba_cms_apply4(J, AddP, Acc) ->
    case (J >= 4) of
        true -> Acc;
        false ->
            O = (J * 4),
            A1 = begin
                _Th1 = Acc,
                _Th2 = xa_sba_cms_row(0, O, 1, AddP, _Th1),
                _Th3 = xa_sba_cms_row(1, O, 10, AddP, _Th2),
                xa_sba_cms_row(2, O, 11, AddP, _Th3)
            end,
            xa_sba_cms_apply4(
                (J + 1),
                AddP,
                case al_truthy(AddP) of
                    true -> A1;
                    false -> xa_sba_s("add-r 7 7 16;add-r 15 15 7", A1)
                end
            )
    end.

%% Emit 4-key NEON CMS3 add (`add-p = t`) or query-sum (`add-p = nil`) loop body.
% local
xa_sba_cms_loop(LblL, AddP, Acc) ->
    _Th1 = al_cons([lbl, LblL], Acc),
    _Th2 = xa_sba_fmix4(0, _Th1),
    _Th3 = xa_sba_s("add-i 2 2 32;ldr-q 0 31 0;ldr-q 1 31 16;v-add s4 2 0 1;v-add s4 3 2 1", _Th2),
    _Th4 = xa_sba_col4(0, 0, _Th3),
    _Th5 = xa_sba_col4(2, 2, _Th4),
    _Th6 = xa_sba_col4(3, 3, _Th5),
    _Th7 = xa_sba_s("str-q 0 31 0;str-q 2 31 16;str-q 3 31 32", _Th6),
    _Th8 = xa_sba_cms_apply4(0, AddP, _Th7),
    _Th9 = al_cons(['sub-i', 17, 17, 4], _Th8),
    _Th10 = al_cons([cbnz, 17, LblL], _Th9),
    xa_sba_s(
        case al_truthy(AddP) of
            true -> "add-i 31 31 64;mov-rr 0 4;b .Lsba_ret";
            false -> "add-i 31 31 64;mov-rr 0 15;b .Lsba_ret"
        end,
        _Th10
    ).

%% Emit one unary or binary 4-lane NEON vector loop arm (`op` in `2..6`).
% local
xa_sba_op_loop(Le, Ll, TwoP, Pre, Body, Acc) ->
    _Th1 = al_cons([lbl, Le], Acc),
    _Th2 = xa_sba_s(
        case al_truthy(TwoP) of
            true -> "mov-rr 6 2;mov-rr 7 3;mov-rr 8 1;mov-rr 9 4";
            false -> "mov-rr 6 2;mov-rr 7 1;mov-rr 8 4"
        end,
        _Th1
    ),
    _Th3 = xa_sba_dups(Pre, _Th2),
    _Th4 = al_cons([lbl, Ll], _Th3),
    _Th5 = xa_sba_s(
        case al_truthy(TwoP) of
            true -> "ldr-q 0 6 0;ldr-q 1 7 0";
            false -> "ldr-q 0 6 0"
        end,
        _Th4
    ),
    _Th6 = xa_sba_s(Body, _Th5),
    _Th7 = xa_sba_s(
        case al_truthy(TwoP) of
            true -> "str-q 0 8 0;add-i 6 6 16;add-i 7 7 16;add-i 8 8 16;sub-i 9 9 4";
            false -> "str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4"
        end,
        _Th6
    ),
    _Th8 = al_cons([
    cbnz,
    case al_truthy(TwoP) of
        true -> 9;
        false -> 8
    end,
    Ll
], _Th7),
    xa_sba_s("mov-rr 0 4;b .Lsba_ret", _Th8).

%% Emit AArch64 NEON `rt_simd_batch_hw(x0=opm, x1=p0, x2=p1, x3=p2, x4=p3, x5=p4) -> x0`.
% local
xa_a64_simd_batch_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s(
        "ubfm 0 0 0 7;cmp-i 0 0;bcond \"eq\" .Lsba_0;cmp-i 0 1;bcond \"eq\" .Lsba_1;cmp-i 0 2;bcond \"eq\" .Lsba_2;cmp-i 0 3;bcond \"eq\" .Lsba_3;cmp-i 0 4;bcond \"eq\" .Lsba_4;cmp-i 0 5;bcond \"eq\" .Lsba_5;cmp-i 0 6;bcond \"eq\" .Lsba_6;cmp-i 0 7;bcond \"eq\" .Lsba_7;cmp-i 0 8;bcond \"eq\" .Lsba_8;movz 0 0 0;b .Lsba_ret;lbl .Lsba_0;mov-rr 6 2;mov-rr 7 4",
        _Th1
    ),
    _Th3 = xa_sba_dups("16 1887938 17 0", _Th2),
    _Th4 = xa_sba_s(
        "lbl .Lsba_0c;ldr-q 0 6 0;a 0 0 16;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;cbnz 7 .Lsba_0c;r2 1857071104 0 17;r2 505806848 8 0",
        _Th3
    ),
    _Th5 = xa_sba_li32(9, 74217275, _Th4),
    _Th6 = xa_sba_s("cmp-r 8 9;bcond \"hi\" .Lsba_err;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4", _Th5),
    _Th7 = xa_sba_dups(
        "16 1888244 17 30103606 18 146097 19 2939745 20 1461 21 2141 22 197913 23 31345 24 3 25 100 26 3200 27 12 28 1",
        _Th6
    ),
    _Th8 = xa_sba_s("lbl .Lsba_0l;ldr-q 0 6 0;a 0 0 16", _Th7),
    _Th9 = xa_sba_shl(0, 0, 2, _Th8),
    _Th10 = xa_sba_s("a 0 0 24", _Th9),
    _Th11 = xa_sba_mulhi(1, 0, 17, 42, 2, 3, _Th10),
    _Th12 = xa_sba_s("m 2 1 18;s 0 0 2;u 0 0 2", _Th11),
    _Th13 = xa_sba_shl(0, 0, 2, _Th12),
    _Th14 = xa_sba_s("a 0 0 24", _Th13),
    _Th15 = xa_sba_mulhi(2, 0, 19, 32, 3, 4, _Th14),
    _Th16 = xa_sba_s("m 3 2 20;s 0 0 3;u 0 0 2;m 0 0 21;a 0 0 22;u 3 0 16", _Th15),
    _Th17 = xa_sba_shl(0, 0, 16, _Th16),
    _Th18 = xa_sba_s(
        "u 0 0 16;m 0 0 23;u 0 0 26;a 0 0 28;a 4 3 24;u 4 4 4;m 5 1 25;a 5 5 2;a 5 5 4;s 5 5 26;m 1 4 27;s 3 3 1",
        _Th17
    ),
    _Th19 = xa_sba_shl(5, 5, 9, _Th18),
    _Th20 = xa_sba_shl(3, 3, 5, _Th19),
    _Th21 = xa_sba_s(
        "o 5 5 3;o 0 5 0;str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;cbnz 8 .Lsba_0l;mov-rr 0 4;b .Lsba_ret;lbl .Lsba_1;mov-rr 6 2;mov-rr 7 4",
        _Th20
    ),
    _Th22 = xa_sba_dups("16 0 17 0 18 3199 19 83887 20 100 21 3 22 1 23 0 24 2 25 14", _Th21),
    _Th23 = xa_sba_s("lbl .Lsba_1c;ldr-q 0 6 0", _Th22),
    _Th24 = xa_sba_sshr(1, 0, 9, _Th23),
    _Th25 = xa_sba_shl(2, 0, 23, _Th24),
    _Th26 = xa_sba_s("u 2 2 28", _Th25),
    _Th27 = xa_sba_shl(0, 0, 27, _Th26),
    _Th28 = xa_sba_s("u 0 0 27;a 3 1 18;r3 1856005120 16 16 3;s 4 2 22", _Th27),
    _Th29 = xa_sba_shl(4, 4, 2, _Th28),
    _Th30 = xa_sba_s(
        "r3 1856005120 17 17 4;s 4 0 22;r3 1856005120 17 17 4;a 3 3 22;u 4 3 2;m 5 4 19;u 5 5 21;n 1 3 21",
        _Th29
    ),
    _Th31 = xa_sba_isz(1, 1, 23, 22, 4, _Th30),
    _Th32 = xa_sba_s("m 4 5 20;s 3 3 4;s 4 23 3;o 3 3 4;u 3 3 31;n 5 5 21", _Th31),
    _Th33 = xa_sba_isz(5, 5, 23, 22, 4, _Th32),
    _Th34 = xa_sba_s("o 3 3 5;n 1 1 3;s 3 2 24", _Th33),
    _Th35 = xa_sba_isz(3, 3, 23, 22, 4, _Th34),
    _Th36 = xa_sba_s("u 4 2 3;a 4 2 4;n 4 4 22;a 0 0 25;s 0 0 4", _Th35),
    _Th37 = xa_sba_shl(5, 3, 1, _Th36),
    _Th38 = xa_sba_s(
        "n 3 3 1;s 5 5 3;a 0 0 5;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;cbnz 7 .Lsba_1c;r2 1857071104 0 16;r2 505806848 8 0",
        _Th37
    ),
    _Th39 = xa_sba_li32(9, 203199, _Th38),
    _Th40 = xa_sba_s(
        "cmp-r 8 9;bcond \"hi\" .Lsba_err;r2 1857071104 0 17;r2 505806848 8 0;cmp-i 8 44;bcond \"hi\" .Lsba_err;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4",
        _Th39
    ),
    _Th41 = xa_sba_dups("16 3200 20 153 22 13108 23 365 25 1888245 26 12", _Th40),
    _Th42 = xa_sba_s("lbl .Lsba_1l;ldr-q 0 6 0", _Th41),
    _Th43 = xa_sba_sshr(1, 0, 9, _Th42),
    _Th44 = xa_sba_shl(2, 0, 23, _Th43),
    _Th45 = xa_sba_s("u 2 2 28", _Th44),
    _Th46 = xa_sba_shl(0, 0, 27, _Th45),
    _Th47 = xa_sba_s(
        "u 0 0 27;s 3 2 21;u 3 3 31;s 1 1 3;a 1 1 16;u 4 1 2;m 5 4 19;u 5 5 21;s 4 4 5;u 5 5 2;a 4 4 5;s 2 2 21;m 5 3 26;a 2 2 5;m 2 2 20;a 2 2 24;m 2 2 22;u 2 2 16;m 1 1 23;a 1 1 4;a 2 2 0;a 0 1 2;s 0 0 25;str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;cbnz 8 .Lsba_1l;mov-rr 0 4;b .Lsba_ret",
        _Th46
    ),
    _Th48 = xa_sba_op_loop(
        ".Lsba_2",
        ".Lsba_2l",
        true,
        "16 2147483648",
        "e 0 0 16;e 1 1 16;r3 1855982592 0 0 1;e 0 0 16",
        _Th47
    ),
    _Th49 = xa_sba_op_loop(".Lsba_3", ".Lsba_3l", true, "", "v-smin s4 0 0 1", _Th48),
    _Th50 = xa_sba_op_loop(".Lsba_4", ".Lsba_4l", nil, "", "r2 1329005568 0 0", _Th49),
    _Th51 = xa_sba_op_loop(".Lsba_5", ".Lsba_5l", nil, "", "r2 1329026048 0 0;u 0 0 28", _Th50),
    _Th52 = xa_sba_op_loop(".Lsba_6", ".Lsba_6l", nil, "", "r2 1329288192 0 0;u 0 0 27", _Th51),
    _Th53 = xa_sba_s(
        "lbl .Lsba_7;b .Lsba_cms;lbl .Lsba_8;lbl .Lsba_cms;sub-i 31 31 64;ubfm 10 3 62 61;add-r 10 1 10;ubfm 11 3 61 60;add-r 11 1 11;movz 12 36045 0;movk 12 60757 1;movk 12 45015 2;movk 12 65361 3;movz 13 60499 0;movk 13 6789 1;movk 13 47614 2;movk 13 50382 3;mov-rr 17 4",
        _Th52
    ),
    _Th54 = xa_sba_dups("20 2246822507 21 3266489909", _Th53),
    _Th55 = xa_sba_s("v-dup-gpr s4 22 3;cmp-i 0 8;bcond \"eq\" .Lsba_8p;ldr-x 14 5 0;ldr-x 15 5 8", _Th54),
    _Th56 = xa_sba_li32(16, 2147483647, _Th55),
    _Th57 = xa_sba_cms_loop(".Lsba_7l", true, _Th56),
    _Th58 = xa_sba_s("lbl .Lsba_8p;mov-rr 14 5;movz 15 0 0", _Th57),
    _Th59 = xa_sba_li32(16, 2147483648, _Th58),
    _Th60 = xa_sba_cms_loop(".Lsba_8l", nil, _Th59),
    xa_sba_s("lbl .Lsba_err;movn 0 0 0;lbl .Lsba_ret;str-x 31 28 224;ret", _Th60)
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
                                            false -> case (Fname =:= "rt_simd_batch_hw") of
                                                true -> xa_a64_simd_batch_ir(Lbl);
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

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].


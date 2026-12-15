% [Alien pure view (erlang) | 100 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_sba_du/4, xa_sba_s/2, xa_be_a64_pair_gap1_store/2, xa_be_a64_pp_re_pair/3, xa_be_a64_pp_fold_shift_pub/8, xa_be_a64_pp_ext_rule/8, xa_be_a64_pp_try_cset_gap/8, xa_be_a64_pp_val_cse/1, xa_be_a64_pp_fwd_fp_reloads/2, xa_be_a64_lh_regoff_op_p/1, xa_be_a64_lh_regoff_st_p/1, xa_be_a64_lh_jmp_tgt/1, xa_be_a64_lh_live_at/3, xa_be_a64_lh_index_pub/5, xa_be_a64_pp_hoist_base_off/6, xa_be_a64_pp_hoist_arg_base/6, xa_be_a64_peep_fold_csel_fuse3/3]).

%% Parse unsigned decimal integer in `s[i..e)`.
xa_sba_du(S, I, E, Acc) ->
    case (I >= E) of
        true -> Acc;
        false -> xa_sba_du(S, al_wrap((I + 1)), E, al_wrap((al_wrap((Acc * 10)) + al_wrap((al_at(S, I) - 48)))))
    end.

%% Parse one AArch64 IR token (signed/unsigned int, `.label`, `:str`, quoted string, or symbol) from `s[i..nx)`.
% local
xa_sba_tok(S, I, Nx) ->
    B0 = al_at(S, I),
    case ((B0 >= 48) andalso (B0 =< 57)) of
        true -> xa_sba_du(S, I, Nx, 0);
        false -> case ((B0 =:= 45) andalso
            (al_wrap((I + 1)) < Nx) andalso
            (al_at(S, al_wrap((I + 1))) >= 48) andalso
            (al_at(S, al_wrap((I + 1))) =< 57)) of
            true -> al_wrap((0 - xa_sba_du(S, al_wrap((I + 1)), Nx, 0)));
            false -> case (B0 =:= 46) of
                true -> al_sub(S, I, Nx);
                false -> case (B0 =:= 58) of
                    true -> al_sub(S, al_wrap((I + 1)), Nx);
                    false -> case (B0 =:= 34) of
                        true -> al_sub(S, al_wrap((I + 1)), al_wrap((Nx - 1)));
                        false -> al_sym(al_sub(S, I, Nx))
                    end
                end
            end
        end
    end.

%% Split one space-delimited AArch64 instruction in `s[i..e)` into an IR list.
% local
xa_sba_ins(S, I, E, Acc) ->
    case (I >= E) of
        true -> lists:reverse(Acc);
        false ->
            Sp = string_find(S, " ", I),
            Nx = case ((Sp < 0) orelse (Sp > E)) of
                true -> E;
                false -> Sp
            end,
            xa_sba_ins(S, al_wrap((Nx + 1)), E, al_cons(xa_sba_tok(S, I, Nx), Acc))
    end.

%% Decode semicolon-delimited AArch64 IR and compact NEON shorthands (`a/s/m/u/o/e/n/r2/r3`) onto `acc`.
% local
xa_sba_slp(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Sc = string_find(S, ";", I),
            E = case (Sc < 0) of
                true -> N;
                false -> Sc
            end,
            Ins = xa_sba_ins(S, I, E, nil),
            Op = al_car(Ins),
            R = al_cdr(Ins),
            xa_sba_slp(
                S,
                al_wrap((E + 1)),
                N,
                al_cons(case Op of
                    r2 -> xa_r4a_r2(al_car(R), al_car(al_cdr(R)), al_nth(2, R));
                    r3 -> xa_r4a_r3(al_car(R), al_car(al_cdr(R)), al_nth(2, R), al_nth(3, R));
                    a -> ['v-add' | al_cons(s4, R)];
                    s -> ['v-sub' | al_cons(s4, R)];
                    m -> ['v-mul' | al_cons(s4, R)];
                    u -> ['v-ushr' | al_cons(s4, R)];
                    o -> ['v-orr' | al_cons(b16, R)];
                    e -> ['v-eor' | al_cons(b16, R)];
                    n -> ['v-and' | al_cons(b16, R)];
                    l -> al_cons(lbl, R);
                    bc -> [bcond, al_str(al_car(R)), al_car(al_cdr(R))];
                    sx -> al_cons('str-x', R);
                    lx -> al_cons('ldr-x', R);
                    sw -> al_cons('str-w', R);
                    lw -> al_cons('ldr-w', R);
                    lb -> al_cons('ldr-b', R);
                    ai -> al_cons('add-i', R);
                    si -> al_cons('sub-i', R);
                    ar -> al_cons('add-r', R);
                    sr -> al_cons('sub-r', R);
                    al -> al_cons('add-r-lsl', R);
                    ci -> al_cons('cmp-i', R);
                    cr -> al_cons('cmp-r', R);
                    mz -> al_cons(movz, R);
                    mr -> al_cons('mov-rr', R);
                    ub -> al_cons(ubfm, R);
                    sb -> al_cons(sbfm, R);
                    ru -> al_cons('raw-u32', R);
                    _ -> Ins
                end, Acc)
            )
    end.

%% Emit semicolon-delimited AArch64 instruction string `s` onto `acc`.
xa_sba_s(S, Acc) ->
    case (S =:= "") of
        true -> Acc;
        false -> xa_sba_slp(S, 0, al_len(S), Acc)
    end.

%% Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of w12 to [x1], advance by x5 (bpp).
% local
xa_r5a_png_st_px(L23, Lnext, Lloop, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s("ci 5 4", _Th1),
    _Th3 = al_cons([bcond, "ne", L23], _Th2),
    _Th4 = xa_sba_s("sw 12 1 0", _Th3),
    _Th5 = al_cons([b, Lnext], _Th4),
    _Th6 = al_cons([lbl, L23], _Th5),
    _Th7 = xa_sba_s("str-h 12 1 0;ci 5 2", _Th6),
    _Th8 = al_cons([bcond, "eq", Lnext], _Th7),
    _Th9 = xa_sba_s("ub 13 12 16 23;str-b 13 1 2", _Th8),
    _Th10 = al_cons([lbl, Lnext], _Th9),
    _Th11 = xa_sba_s("ar 1 1 5;ar 2 2 5;ar 3 3 5;ar 6 6 5;ai 7 6 4;cr 7 4", _Th10),
    al_cons([bcond, "ls", Lloop], _Th11).

%% Emit PNG bpp=1 tight register loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, never loads pp), Paeth (4).
% local
xa_r5a_png_bpp1_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lr5p_b1;cbz 4 .Lr5p_zero;ci 0 1;bc eq .Lr5p_b1sub;ci 0 6;bc eq .Lr5p_b1sub;ci 0 3;bc eq .Lr5p_b1avg;ci 0 5;bc eq .Lr5p_b1favg;ci 0 4;bc ne .Lr5p_zero;mz 6 0 0;mz 7 0 0;mr 8 4;l .Lr5p_b1plp;lb 9 3 0;sr 10 9 7;sr 11 6 7;ar 12 10 11;ci 10 0;bc ge .Lr5p_b1pa;sr 10 31 10;l .Lr5p_b1pa;ci 11 0;bc ge .Lr5p_b1pb;sr 11 31 11;l .Lr5p_b1pb;ci 12 0;bc ge .Lr5p_b1pc;sr 12 31 12;l .Lr5p_b1pc;mr 13 6;cr 11 10;bc ge .Lr5p_b1nb;mr 10 11;mr 13 9;l .Lr5p_b1nb;cr 12 10;bc ge .Lr5p_b1nc;mr 13 7;l .Lr5p_b1nc;lb 14 2 0;ar 13 13 14;ub 6 13 0 7;str-b 6 1 0;mr 7 9;ai 1 1 1;ai 2 2 1;ai 3 3 1;si 8 8 1;cbnz 8 .Lr5p_b1plp;mr 0 4;b .Lr5p_ret;l .Lr5p_b1sub;mz 6 0 0;mr 7 4;l .Lr5p_b1slp;lb 8 2 0;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;cbnz 7 .Lr5p_b1slp;mr 0 4;b .Lr5p_ret;l .Lr5p_b1avg;mz 6 0 0;mr 7 4;l .Lr5p_b1alp;lb 8 2 0;lb 9 3 0;ar 6 6 9;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1",
        _Th1
    ),
    xa_sba_s(
        "ai 2 2 1;ai 3 3 1;si 7 7 1;cbnz 7 .Lr5p_b1alp;mr 0 4;b .Lr5p_ret;l .Lr5p_b1favg;mz 6 0 0;mr 7 4;l .Lr5p_b1flp;lb 8 2 0;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;cbnz 7 .Lr5p_b1flp;mr 0 4;b .Lr5p_ret",
        _Th2
    ).

%% Emit AArch64 `flt 7` (pal8 RGB24 single/multi-row, nrows=x15), `flt 8` (pal8 RGBA32), `flt 12` (i32->u8 + bpp=3 2-lit pack).
%% Entry: x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=nrows (for flt 7). Uses only caller-saved x0..x17 + v0..v1!
% local
xa_r5a_png_ext_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lr5a_pal8_rgb;mz 10 0 0;l .Lr5a_p8_row;cbz 15 .Lr5a_p8_go;lb 6 2 0;cbnz 6 .Lr5a_p8_oob;ai 2 2 1;l .Lr5a_p8_go;mr 9 4;l .Lr5a_p8_q;ci 9 5;bc lo .Lr5a_p8_t;lb 11 2 0;ldr-rw 12 3 11 1;orr-r 10 10 12;sw 12 1 0;lb 11 2 1;ldr-rw 12 3 11 1;orr-r 10 10 12;ai 6 1 3;sw 12 6 0;lb 11 2 2;ldr-rw 12 3 11 1;orr-r 10 10 12;ai 6 1 6;sw 12 6 0;lb 11 2 3;ldr-rw 12 3 11 1;orr-r 10 10 12;ai 6 1 9;sw 12 6 0;ai 2 2 4;ai 1 1 12;si 9 9 4;b .Lr5a_p8_q;l .Lr5a_p8_t;cbz 9 .Lr5a_p8_rdn;lb 11 2 0;ldr-rw 12 3 11 1;orr-r 10 10 12;str-h 12 1 0;ub 13 12 16 23;str-b 13 1 2;ai 2 2 1;ai 1 1 3;si 9 9 1;b .Lr5a_p8_t;l .Lr5a_p8_rdn;ci 15 1;bc le .Lr5a_p8_end;si 15 15 1;b .Lr5a_p8_row;l .Lr5a_p8_end;sb 10 10 0 31;ci 10 0;bc lt .Lr5a_p8_oob;mr 0 4;b .Lr5a_ext_r;l .Lr5a_p8_oob;mz 0 1 0;sr 0 31 0;b .Lr5a_ext_r;l .Lr5a_pal8_rgba;mr 9 4;l .Lr5a_p8a_q;ci 9 4;bc lo .Lr5a_p8a_t;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;lb 11 2 1",
        _Th1
    ),
    _Th3 = xa_sba_s(
        "ldr-rw 12 3 11 1;sw 12 1 4;lb 11 2 2;ldr-rw 12 3 11 1;sw 12 1 8;lb 11 2 3;ldr-rw 12 3 11 1;sw 12 1 12;ai 2 2 4;ai 1 1 16;si 9 9 4;b .Lr5a_p8a_q;l .Lr5a_p8a_t;cbz 9 .Lr5a_p8a_end;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;ai 2 2 1;ai 1 1 4;si 9 9 1;b .Lr5a_p8a_t;l .Lr5a_p8a_end;mr 0 4;b .Lr5a_ext_r;l .Lr5a_i32u8;ci 5 0;bc eq .Lr5a_i32c;ci 5 3;bc ne .Lr5a_i32sw;l .Lr5a_i32c;mr 7 1;mr 9 4;l .Lr5a_i32q;ci 9 4;bc lo .Lr5a_i32s;r2 1019282432 0 2;r2 1015088128 0 1;si 9 9 4;b .Lr5a_i32q;l .Lr5a_i32s;cbz 9 .Lr5a_i32p2;lw 11 2 0;sw 11 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .Lr5a_i32s;l .Lr5a_i32p2;ci 5 3;bc ne .Lr5a_i32dn;mz 9 2047 0;mz 14 256 1;mz 15 512 1;l .Lr5a_p2lp;ldr-rw 11 7 9 1;sr 12 11 14;cr 12 14;bc hs .Lr5a_p2nx;ub 12 11 0 3;ci 12 10;bc hi .Lr5a_p2nx;lsrv 13 9 12;ldr-rw 13 7 13 1;sr 16 13 14;cr 16 14;bc hs .Lr5a_p2nx;ub 16 13 0 3;ar 12 12 16;ci 12 11;bc hi .Lr5a_p2nx;ub 11 11 8 15",
        _Th2
    ),
    xa_sba_s(
        "orr-r-lsl 12 12 11 8;ub 13 13 8 15;orr-r-lsl 12 12 13 16;orr-r 12 12 15;str-rw 12 7 9 1;l .Lr5a_p2nx;si 9 9 1;ci 9 0;bc ge .Lr5a_p2lp;l .Lr5a_i32dn;mr 0 4;b .Lr5a_ext_r;l .Lr5a_i32sw;mr 9 4;l .Lr5a_swlp;cbz 9 .Lr5a_i32dn;lw 11 2 0;ub 12 11 0 7;ub 13 11 8 15;ub 14 11 16 23;ub 15 11 24 31;ci 5 2;bc ne .Lr5a_swnog;ar 12 12 13;ub 12 12 0 7;ar 14 14 13;ub 14 14 0 7;l .Lr5a_swnog;orr-r-lsl 14 14 13 8;orr-r-lsl 14 14 12 16;orr-r-lsl 14 14 15 24;sw 14 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .Lr5a_swlp",
        _Th3
    ).

%% Emit one unrolled branchless 1-lit/2-lit 11-bit lookup step for AArch64 flt 13 (x9=bb, x10=bc, x3=lt, x7=out).
%% Uses x11=entry, x12/x13 scratch, x17=0x01000000, x16=0x02000000 (hoisted once per call!).
% local
xa_r5a_inf_lit_step(Mlbl, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s("ub 11 9 0 10;ldr-rw 11 3 11 1;sr 12 11 17;cr 12 16", _Th1),
    _Th3 = al_cons([bcond, "hs", Mlbl], _Th2),
    xa_sba_s(
        "ub 12 11 0 3;lsrv 9 9 12;sr 10 10 12;ub 12 11 8 23;str-h 12 7 0;ub 12 11 24 31;ar 7 7 12",
        _Th3
    ).

%% Emit AArch64 `flt 13` (R5 DEFLATE fast inflate): zero stack frame (uses x0..x17 + v0), branchless 64b refill,
%% 3x unrolled 1/2-lit 11-bit lt, 2-level sec, 10-bit dt, 16B NEON match copy + dup.16b/8h/4s dist=1/2/3/4 RLE!
%% Entry: x1=dp, x2=rp(s_base), x3=pp(lt 16384B), x4=ocap. State at [x1+x4]: bp, olen, lb, ol.
% local
xa_r5a_inflate_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lr5a_inf;ar 4 1 4;lx 11 4 0;lx 7 4 8;lx 6 4 16;lx 8 4 24;ar 7 1 7;ar 8 1 8;ub 6 6 3 63;ar 6 2 6;ub 5 11 3 63;ar 5 2 5;mz 9 0 0;mz 10 0 0;ub 12 11 0 2;cbz 12 .Lr5a_inf_go;lb 9 5 0;lsrv 9 9 12;mz 10 8 0;sr 10 10 12;ai 5 5 1;l .Lr5a_inf_go;mz 17 256 1;mz 16 512 1;l .Lr5a_inf_lp;cr 5 6;bc hi .Lr5a_inf_dn;cr 7 8;bc hi .Lr5a_inf_dn;lx 12 5 0;lslv 12 12 10;orr-r 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;orr-r 10 10 12",
        _Th1
    ),
    _Th3 = xa_r5a_inf_lit_step(".Lr5a_inf_m0", _Th2),
    _Th4 = xa_r5a_inf_lit_step(".Lr5a_inf_m", _Th3),
    _Th5 = xa_r5a_inf_lit_step(".Lr5a_inf_m", _Th4),
    _Th6 = xa_sba_s(
        "b .Lr5a_inf_lp;l .Lr5a_inf_m;mz 12 2048 1;cr 11 12;bc lo .Lr5a_inf_dn;ci 10 44;bc hs .Lr5a_inf_mr;cr 5 6;bc hi .Lr5a_inf_dn;lx 12 5 0;lslv 12 12 10;orr-r 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;orr-r 10 10 12;b .Lr5a_inf_mr;l .Lr5a_inf_m0;mz 12 2048 1;cr 11 12;bc lo .Lr5a_inf_dn;l .Lr5a_inf_mr;mz 12 8192 1;cr 11 12;bc lo .Lr5a_inf_mgo;ub 12 11 0 3;ci 12 1;bc lo .Lr5a_inf_dn;ci 12 4;bc hi .Lr5a_inf_dn;ub 13 11 4 15;mz 14 1 0;lslv 14 14 12;si 14 14 1;ub 15 9 11 63;and-r 15 15 14;ar 13 13 15;ci 13 3072;bc hs .Lr5a_inf_dn;ldr-rw 11 3 13 1;mz 12 2048 1;cr 11 12;bc hs .Lr5a_inf_mgo;sr 12 11 17;cr 12 17;bc hs .Lr5a_inf_dn;ub 12 11 0 3;ci 12 12;bc lo .Lr5a_inf_dn;ub 13 11 8 15;str-b 13 7 0;ai 7 7 1;lsrv 9 9 12;sr 10 10 12;b .Lr5a_inf_lp;l .Lr5a_inf_mgo;mz 12 4096 1;cr 11 12;bc hs .Lr5a_inf_dn;ub 12 11 0 3;cbz 12 .Lr5a_inf_dn;ub 13 11 22 24;lsrv 14 9 12;ar 15 12 13",
        _Th5
    ),
    _Th7 = xa_sba_s(
        "mz 0 1 0;lslv 0 0 13;si 0 0 1;and-r 14 14 0;ub 11 11 13 21;ar 11 11 14;si 12 11 1;ci 12 257;bc hi .Lr5a_inf_dn;lsrv 14 9 15;ub 12 14 0 9;add-i12 13 3 3;ldr-rw 12 13 12 1;si 13 12 1;mz 0 4096 1;si 0 0 1;cr 13 0;bc hs .Lr5a_inf_dn;ub 13 12 0 3;cbz 13 .Lr5a_inf_dn;lsrv 14 14 13;ub 0 12 24 27;ar 15 15 13;ar 15 15 0;cr 15 10;bc hi .Lr5a_inf_dn;mz 13 1 0;lslv 13 13 0;si 13 13 1;and-r 14 14 13;ub 12 12 9 23;ar 12 12 14;cbz 12 .Lr5a_inf_dn;sr 13 7 1;cr 12 13;bc hi .Lr5a_inf_dn;lsrv 9 9 15;sr 10 10 15;mr 14 7;ar 7 7 11;sr 13 14 12;ci 12 16;bc lo .Lr5a_inf_csm;r2 1019282432 0 13;r2 1015088128 0 14;ci 11 16;bc le .Lr5a_inf_lp;l .Lr5a_inf_c16;si 11 11 16;r2 1019282432 0 13;r2 1015088128 0 14;ci 11 16;bc gt .Lr5a_inf_c16;b .Lr5a_inf_lp;l .Lr5a_inf_csm;ci 12 1;bc ne .Lr5a_inf_d2;lb 15 13 0;r2 1308691456 0 15;b .Lr5a_inf_rle;l .Lr5a_inf_d2;ci 12 2;bc ne .Lr5a_inf_d4;ldr-h 15 13 0;r2 1308756992 0 15",
        _Th6
    ),
    xa_sba_s(
        "b .Lr5a_inf_rle;l .Lr5a_inf_d4;ci 12 4;bc ne .Lr5a_inf_d3;lw 15 13 0;r2 1308888064 0 15;l .Lr5a_inf_rle;r2 1015088128 0 14;ci 11 16;bc le .Lr5a_inf_lp;l .Lr5a_inf_rlp;si 11 11 16;r2 1015088128 0 14;ci 11 16;bc gt .Lr5a_inf_rlp;b .Lr5a_inf_lp;l .Lr5a_inf_d3;ci 12 3;bc ne .Lr5a_inf_d8;lw 15 13 0;ub 15 15 0 23;orr-r-lsl 15 15 15 24;l .Lr5a_inf_r3;sx 15 14 0;ai 14 14 6;si 11 11 6;ci 11 0;bc gt .Lr5a_inf_r3;b .Lr5a_inf_lp;l .Lr5a_inf_d8;ci 12 8;bc lo .Lr5a_inf_d1;l .Lr5a_inf_c8;lx 15 13 0;sx 15 14 0;ai 13 13 8;ai 14 14 8;si 11 11 8;ci 11 0;bc gt .Lr5a_inf_c8;b .Lr5a_inf_lp;l .Lr5a_inf_d1;lb 15 13 0;str-b 15 14 0;ai 13 13 1;ai 14 14 1;si 11 11 1;ci 11 0;bc gt .Lr5a_inf_d1;b .Lr5a_inf_lp;l .Lr5a_inf_dn;sr 5 5 2;ub 5 5 61 60;sr 5 5 10;sx 5 4 0;sr 7 7 1;sx 7 4 8;mz 0 1 0;b .Lr5a_inf_r",
        _Th7
    ).

%% Broadcast 32-bit signed constant `c` into NEON `vd.4s` using x14 (`movz`/`movk` + `dup.4s`).
% local
xa_r5a_dup_s4_full(Vd, C, Acc) ->
    U = (C band 4294967295),
    Lo = (U band 65535),
    Hi = (U bsr 16),
    A0 = case (Hi == 0) of
        true -> al_cons([movz, 14, Lo, 0], Acc);
        false -> [[movk, 14, Hi, 1] | al_cons([movz, 14, Lo, 0], Acc)]
    end,
    al_cons(xa_r4a_r2(1308888064, Vd, 14), A0).

%% Fancy 4:2:0 chroma upsample (8+2 bytes at [r0] & [r1] -> 16 u16 pixels in v_lo.8h & v_hi.8h; optional -128 if sub128).
%% Clobbers v0, v1, v28, v29, v30, v31; uses hoisted v27 = 8 (8h), v26 = 128 (8h). Preserves v2!
% local
xa_r5a_fancy_ch(R0, R1, VLo, VHi, Sub128, Acc) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons(['ldr-d', 0, R0, 0], _Th1),
        _Th3 = al_cons(['ldr-d', 1, R1, 0], _Th2),
        _Th4 = xa_sba_s(
            "r2 789095424 0 0;r2 789095424 1 1;v-add h8 28 0 0;v-add h8 28 28 0;v-add h8 28 28 1",
            _Th3
        ),
        _Th5 = al_cons(['add-i', 14, R0, 2], _Th4),
        _Th6 = al_cons(['add-i', 15, R1, 2], _Th5),
        xa_sba_s(
            "ldr-d 0 14 0;ldr-d 1 15 0;r2 789095424 0 0;r2 789095424 1 1;v-add h8 30 0 0;v-add h8 30 30 0;v-add h8 30 30 1;v-ext 29 28 30 2;ru 1847486429;v-add h8 31 29 29;v-add h8 31 31 29;v-add h8 31 31 27;v-add h8 28 31 28;r2 1864107008 28 28;v-add h8 30 31 30",
            _Th6
        )
    end,
    A1 = case al_truthy(Sub128) of
        true ->
            _Th1_1 = A0,
            xa_sba_s("r2 1308756992 31 13;v-add h8 30 30 31;r2 1864107008 30 30", _Th1_1);
        false -> al_cons(xa_r4a_r2(1864107008, 30, 30), A0)
    end,
    A2 = begin
        _Th1_2 = A1,
        _Th2_1 = al_cons(xa_r4a_r3(1312831488, VLo, 28, 30), _Th1_2),
        al_cons(xa_r4a_r3(1312847872, VHi, 28, 30), _Th2_1)
    end,
    case al_truthy(Sub128) of
        true ->
            _Th1_3 = A2,
            _Th2_2 = al_cons(['v-sub', h8, VLo, VLo, 26], _Th1_3),
            al_cons(['v-sub', h8, VHi, VHi, 26], _Th2_2);
        false -> A2
    end.

%% Convert 8 pixels (vy.8h, vcb.8h signed, vcr.8h signed) -> R/G/B in v28/v29/v30 (8h) using exact 32b JPEG BT.601!
%% Hoisted constants: v20=91881, v21=-22554, v22=-46802, v23=116130, v24=32768.
% local
xa_r5a_jpeg_ycc8(Vy, Vcb, Vcr, Acc) ->
    Half = fun(A, IsHi) -> Wop = case al_truthy(IsHi) of
            true -> 1326490624;
            false -> 252748800
        end,
        Uop = case al_truthy(IsHi) of
            true -> 1863361536;
            false -> 789619712
        end,
        Nop = case al_truthy(IsHi) of
            true -> 1314998272;
            false -> 241256448
        end,
        _Th1 = A,
        _Th2 = al_cons(xa_r4a_r2(Uop, 2, Vy), _Th1),
        _Th3 = al_cons(xa_r4a_r2(Wop, 3, Vcb), _Th2),
        _Th4 = al_cons(xa_r4a_r2(Wop, 31, Vcr), _Th3),
        _Th5 = xa_sba_s("v-mov 25 24;r3 1319146496 25 31 20;r2 1328546816 25 25;a 25 25 2", _Th4),
        _Th6 = al_cons(xa_r4a_r2(Nop, 28, 25), _Th5),
        _Th7 = xa_sba_s(
            "v-mov 25 24;r3 1319146496 25 3 21;r3 1319146496 25 31 22;r2 1328546816 25 25;a 25 25 2",
            _Th6
        ),
        _Th8 = al_cons(xa_r4a_r2(Nop, 29, 25), _Th7),
        _Th9 = xa_sba_s("v-mov 25 24;r3 1319146496 25 3 23;r2 1328546816 25 25;a 25 25 2", _Th8),
        al_cons(xa_r4a_r2(Nop, 30, 25), _Th9) end,
    Half(Half(Acc, nil), true).

%% Convert 8 pixels (vy.8h, vu.8h, vv.8h unsigned) -> R/G/B in v28/v29/v30 (8h) using exact 32b VP8 ITU-R BT.601!
%% Hoisted constants: v20=19077, v21=26149, v22=6419, v23=13320, v24=33050, v25=-14234, v26=8708, v19=255(16b).
% local
xa_r5a_vp8_yuv8(Vy, Vu, Vv, Acc) ->
    Half = fun(A, IsHi) -> Uop = case al_truthy(IsHi) of
            true -> 1863361536;
            false -> 789619712
        end,
        Nop = case al_truthy(IsHi) of
            true -> 1314998272;
            false -> 241256448
        end,
        _Th1 = A,
        _Th2 = al_cons(xa_r4a_r2(Uop, 2, Vy), _Th1),
        _Th3 = xa_sba_s("r3 1319148544 2 2 20;r2 1329071104 2 2", _Th2),
        _Th4 = al_cons(xa_r4a_r2(Uop, 3, Vu), _Th3),
        _Th5 = al_cons(xa_r4a_r2(Uop, 31, Vv), _Th4),
        _Th6 = xa_sba_s(
            "r3 1319148544 16 31 21;r2 1329071104 16 16;a 16 16 2;a 16 16 25;r2 1329202176 16 16",
            _Th5
        ),
        _Th7 = al_cons(xa_r4a_r2(Nop, 28, 16), _Th6),
        _Th8 = xa_sba_s(
            "r3 1319148544 16 3 22;r2 1329071104 16 16;r3 1319148544 17 31 23;r2 1329071104 17 17;s 16 2 16;s 16 16 17;a 16 16 26;r2 1329202176 16 16",
            _Th7
        ),
        _Th9 = al_cons(xa_r4a_r2(Nop, 29, 16), _Th8),
        _Th10 = xa_sba_s("r3 1319148544 16 3 24;r2 1329071104 16 16;a 16 16 2;a 16 16 18;r2 1329202176 16 16", _Th9),
        al_cons(xa_r4a_r2(Nop, 30, 16), _Th10) end,
    Half(Half(Acc, nil), true).

%% Convert 8 pixels (vy/vu/vv in 8h) -> R/G/B u8 directly into v16/v17/v18 (lo8 if !is-hi, hi8 if is-hi) via 8-wide 16-bit sqdmulh.8h!
%% Bit-exact across all 256^3 (Y,U,V) triples. Hoisted 8h: v20=19077, v21=26149, v22=6419, v23=13320, v24=282, v25=-14234, v26=8708, v2=-17685.
% local
xa_r5a_vp8_yuv8_h8(Vy, Vu, Vv, IsHi, Acc) ->
    Qop = case al_truthy(IsHi) of
        true -> 1847666688;
        false -> 773924864
    end,
    _Th1 = Acc,
    _Th2 = al_cons(xa_r4a_r2(1326928896, 28, Vy), _Th1),
    _Th3 = al_cons(xa_r4a_r2(1326928896, 29, Vu), _Th2),
    _Th4 = al_cons(xa_r4a_r2(1326928896, 30, Vv), _Th3),
    _Th5 = xa_sba_s(
        "r3 1314960384 28 28 20;r3 1314960384 31 30 21;v-add h8 3 28 25;v-add h8 31 3 31;r2 1327105024 31 31",
        _Th4
    ),
    _Th6 = al_cons(xa_r4a_r2(Qop, 16, 31), _Th5),
    _Th7 = xa_sba_s(
        "r3 1314960384 31 29 22;r3 1314960384 3 30 23;v-sub h8 31 28 31;v-sub h8 31 31 3;v-add h8 31 31 26;r2 1327105024 31 31",
        _Th6
    ),
    _Th8 = al_cons(xa_r4a_r2(Qop, 17, 31), _Th7),
    _Th9 = xa_sba_s(
        "r3 1314960384 31 29 24;v-add h8 3 28 2;v-add h8 31 3 31;r3 1314917376 31 31 29;r2 1327105024 31 31",
        _Th8
    ),
    al_cons(xa_r4a_r2(Qop, 18, 31), _Th9).

%% Emit AArch64 NEON `flt 10` color kernels: bpp=11/12 (JPEG 4:2:0 RGB24 st3.16b) & bpp=14/15 (VP8 fancy RGBA32 st4.16b)!
%% bpp=12/14 accept a 32B pointer descriptor pp={u0p, u1p, v0p, v1p} for direct zero-copy planar I420 conversion!
%% Entry: x1=dp, x2=yp, x3=c0p/pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
% local
xa_r5a_color_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lr5a_color;ci 4 20;bc lo .Lr5a_col_z;si 6 4 4;ub 6 6 4 63;ub 6 6 60 59;cbz 6 .Lr5a_col_z;ub 7 15 0 3;ub 8 15 4 27;ci 5 11;bc eq .Lr5a_c420;ci 5 12;bc eq .Lr5a_c4pl;ci 5 15;bc eq .Lr5a_vp8f;ci 5 14;bc eq .Lr5a_vfpl;b .Lr5a_col_z;l .Lr5a_c4pl;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lr5a_c4pgo;l .Lr5a_c420;mr 9 3;ci 7 1;bc ne .Lr5a_c4m2;ar 9 3 8;b .Lr5a_c4go;l .Lr5a_c4m2;ci 7 2;bc ne .Lr5a_c4go;sr 9 3 8;l .Lr5a_c4go;al 10 3 8 3;al 11 9 8 3;l .Lr5a_c4pgo;ai 1 1 6;ai 2 2 2;mr 12 6",
        _Th1
    ),
    _Th3 = xa_r5a_dup_s4_full(20, 91881, _Th2),
    _Th4 = xa_r5a_dup_s4_full(21, -22554, _Th3),
    _Th5 = xa_r5a_dup_s4_full(22, -46802, _Th4),
    _Th6 = xa_r5a_dup_s4_full(23, 116130, _Th5),
    _Th7 = xa_r5a_dup_s4_full(24, 32768, _Th6),
    _Th8 = xa_sba_s(
        "mz 14 128 0;r2 1308756992 26 14;mz 14 8 0;movn 13 0 0;ci 7 3;bc ne .Lr5a_c4bi;mz 14 7 0;mz 13 1 0;l .Lr5a_c4bi;r2 1308756992 27 14;l .Lr5a_c4lp",
        _Th7
    ),
    _Th9 = xa_r5a_fancy_ch(3, 9, 4, 5, true, _Th8),
    _Th10 = xa_r5a_fancy_ch(10, 11, 6, 7, true, _Th9),
    _Th11 = xa_sba_s("r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0", _Th10),
    _Th12 = xa_r5a_jpeg_ycc8(0, 4, 6, _Th11),
    _Th13 = xa_sba_s("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", _Th12),
    _Th14 = xa_r5a_jpeg_ycc8(1, 5, 7, _Th13),
    _Th15 = xa_sba_s(
        "r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ru 1285505072;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_c4lp;mr 0 6;b .Lr5a_col_r;l .Lr5a_vfpl;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lr5a_vfpgo;l .Lr5a_vp8f;mr 9 3;ci 7 1;bc ne .Lr5a_vfm2;ar 9 3 8;b .Lr5a_vfgo;l .Lr5a_vfm2;ci 7 2;bc ne .Lr5a_vfgo;sr 9 3 8;l .Lr5a_vfgo;al 14 8 8 2;ar 14 14 14;ar 10 3 14;ar 11 9 14;l .Lr5a_vfpgo;ai 1 1 8;ai 2 2 2;mr 12 6;mz 14 19077 0;v-dup-gpr h8 20 14;mz 14 26149 0;v-dup-gpr h8 21 14;mz 14 6419 0;v-dup-gpr h8 22 14;mz 14 13320 0;v-dup-gpr h8 23 14;mz 14 282 0;v-dup-gpr h8 24 14;mz 14 51302 0;v-dup-gpr h8 25 14;mz 14 8708 0;v-dup-gpr h8 26 14;mz 14 47851 0;v-dup-gpr h8 2 14;mz 14 8 0;v-dup-gpr h8 27 14;ru 1325918195;l .Lr5a_vflp;ci 7 3;bc eq .Lr5a_vfnr",
        _Th14
    ),
    _Th16 = xa_r5a_fancy_ch(3, 9, 4, 5, nil, _Th15),
    _Th17 = xa_r5a_fancy_ch(10, 11, 6, 7, nil, _Th16),
    _Th18 = xa_sba_s(
        "b .Lr5a_vfcv;l .Lr5a_vfnr;ai 14 3 1;ldr-d 4 14 0;ai 15 10 1;ldr-d 6 15 0;ru 1308899460;ru 1309030598;r2 1862837248 5 4;r2 789095424 4 4;r2 1862837248 7 6;r2 789095424 6 6;l .Lr5a_vfcv;r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0",
        _Th17
    ),
    _Th19 = xa_r5a_vp8_yuv8_h8(0, 4, 6, nil, _Th18),
    _Th20 = xa_r5a_vp8_yuv8_h8(1, 5, 7, true, _Th19),
    xa_sba_s(
        "ru 1285488688;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_vflp;mr 0 6;b .Lr5a_col_r",
        _Th20
    ).

%% Emit inline AArch64 MSB-aligned SWAR big-endian 32-bit JPEG refill into (x24=bb_msb, x25=bc) from x22=src (x23=safe_end).
%% Uses x0, x1, x2, x6 scratch; reads send_ptr from [sp+536].
% local
xa_r5a_jdec_refill(Pfx, Acc) ->
    Lok = (Pfx ++ "_ok"),
    Lsl = (Pfx ++ "_sl"),
    Llp = (Pfx ++ "_lp"),
    Lff = (Pfx ++ "_ff"),
    Ldb = (Pfx ++ "_db"),
    Ldn = (Pfx ++ "_dn"),
    _Th1 = Acc,
    _Th2 = xa_sba_s("ci 25 29", _Th1),
    _Th3 = al_cons([bcond, "hs", Lok], _Th2),
    _Th4 = xa_sba_s("cr 22 23", _Th3),
    _Th5 = al_cons([bcond, "hi", Lsl], _Th4),
    _Th6 = xa_sba_s(
        "lw 0 22 0;ru 1522534400;mz 6 65535 0;movk 6 65535 1;eor-r 6 0 6;mz 1 257 0;movk 1 257 1;sr 6 6 1;and-r 6 6 0;mz 1 32896 0;movk 1 32896 1;and-r 6 6 1",
        _Th5
    ),
    _Th7 = al_cons([cbnz, 6, Lsl], _Th6),
    _Th8 = xa_sba_s("mz 1 32 0;sr 1 1 25;lslv 0 0 1;orr-r 24 24 0;ai 25 25 32;ai 22 22 4", _Th7),
    _Th9 = al_cons([b, Lok], _Th8),
    _Th10 = al_cons([lbl, Lsl], _Th9),
    _Th11 = xa_sba_s("lx 2 31 536", _Th10),
    _Th12 = al_cons([lbl, Llp], _Th11),
    _Th13 = xa_sba_s("ci 25 52", _Th12),
    _Th14 = al_cons([bcond, "hi", Ldn], _Th13),
    _Th15 = xa_sba_s("cr 22 2", _Th14),
    _Th16 = al_cons([bcond, "hs", Ldn], _Th15),
    _Th17 = xa_sba_s("lb 0 22 0;ai 22 22 1;ci 0 255", _Th16),
    _Th18 = al_cons([bcond, "ne", Lff], _Th17),
    _Th19 = xa_sba_s("cr 22 2", _Th18),
    _Th20 = al_cons([bcond, "hs", Ldb], _Th19),
    _Th21 = xa_sba_s("lb 6 22 0", _Th20),
    _Th22 = al_cons([cbnz, 6, Ldb], _Th21),
    _Th23 = xa_sba_s("ai 22 22 1", _Th22),
    _Th24 = al_cons([lbl, Lff], _Th23),
    _Th25 = xa_sba_s("mz 1 56 0;sr 1 1 25;lslv 0 0 1;orr-r 24 24 0;ai 25 25 8", _Th24),
    _Th26 = al_cons([b, Llp], _Th25),
    _Th27 = al_cons([lbl, Ldb], _Th26),
    _Th28 = xa_sba_s("si 22 22 1", _Th27),
    _Th29 = al_cons([lbl, Ldn], _Th28),
    al_cons([lbl, Lok], _Th29).

%% Emit inline 1..16-bit canonical JPEG Huffman slow decode from MSB-aligned x24 (tbl-off=0 for DC, 512 for AC).
% local
xa_r5a_jdec_slow(TblOff, Pfx, Lgot, Acc) ->
    Llp = (Pfx ++ "_lp"),
    Lnx = (Pfx ++ "_nx"),
    _Th1 = xa_r5a_jdec_refill((Pfx ++ "_r"), Acc),
    _Th2 = xa_sba_s("lx 11 31 664", _Th1),
    _Th3 = al_cons(['add-i', 11, 11, TblOff], _Th2),
    _Th4 = xa_sba_s("mz 6 1 0", _Th3),
    _Th5 = al_cons([lbl, Llp], _Th4),
    _Th6 = xa_sba_s(
        "ci 6 16;bc hi .Lr5a_jd_rb;cr 6 25;bc hi .Lr5a_jd_rb;si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;mz 1 64 0;sr 1 1 6;lsrv 0 24 1;cr 0 9",
        _Th5
    ),
    _Th7 = al_cons([bcond, "ge", Lnx], _Th6),
    _Th8 = xa_sba_s(
        "lslv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0;bc lt .Lr5a_jd_rb;ci 0 255;bc hi .Lr5a_jd_rb;ar 0 11 0;lb 0 0 128",
        _Th7
    ),
    _Th9 = al_cons([b, Lgot], _Th8),
    _Th10 = al_cons([lbl, Lnx], _Th9),
    _Th11 = xa_sba_s("ai 6 6 1", _Th10),
    al_cons([b, Llp], _Th11).

%% Emit AArch64 Baseline JPEG DC + AC Huffman decode into s32[64] at [sp+256..511] (sets x17=has_ac, [sp+672]=dc0).
% local
xa_r5a_jdec_huff(Acc) ->
    Z0 = begin
        _Th1 = Acc,
        xa_sba_s(
            "mz 17 0 0;lx 6 31 752;ci 6 1;bc eq .Lr5a_jd_zsk;v-movi0 0;ai 6 31 256;ru 2894135488;ru 2894135488;ru 2894135488;ru 2894135488;ru 2894135488;ru 2894135488;ru 2894135488;ru 2894135488;l .Lr5a_jd_zsk",
            _Th1
        )
    end,
    A1 = xa_r5a_jdec_refill(".Lr5a_jdr", Z0),
    A2 = begin
        _Th1_1 = A1,
        xa_sba_s(
            "ci 25 10;bc lo .Lr5a_jdc_sl;ub 0 24 54 63;lx 11 31 656;ldr-rw 0 11 0 1;cbz 0 .Lr5a_jdc_sl;ub 1 0 0 4;cr 1 25;bc hi .Lr5a_jd_rb;lslv 24 24 1;sr 25 25 1;ub 6 0 5 5;cbz 6 .Lr5a_jdc_unf;ub 0 0 10 31;si 0 0 2048;b .Lr5a_jdc_hv;l .Lr5a_jdc_sl",
            _Th1_1
        )
    end,
    A2s = xa_r5a_jdec_slow(0, ".Lr5a_jdcs", ".Lr5a_jdc_sym", A2),
    A2u = begin
        _Th1_2 = A2s,
        xa_sba_s(
            "l .Lr5a_jdc_unf;ub 0 0 6 31;l .Lr5a_jdc_sym;ci 0 11;bc hi .Lr5a_jd_rb;cbz 0 .Lr5a_jdc_hv;mr 9 0",
            _Th1_2
        )
    end,
    A3 = xa_r5a_jdec_refill(".Lr5a_jd2", A2u),
    A4 = begin
        _Th1_3 = A3,
        xa_sba_s(
            "cr 9 25;bc hi .Lr5a_jd_rb;mz 1 64 0;sr 1 1 9;lsrv 0 24 1;ci 24 0;bc lt .Lr5a_jdc_p;r3 2854223872 2 31 24;lsrv 2 2 1;sr 0 31 2;l .Lr5a_jdc_p;lslv 24 24 9;sr 25 25 9;l .Lr5a_jdc_hv;lx 7 31 624;ai 11 31 592;al 11 11 7 3;lx 2 11 0;ar 0 0 2;sx 0 11 0;lx 15 31 648;ldr-h 2 15 2;sb 2 2 0 15;mul 0 0 2;sx 0 31 672;sw 0 31 256;mz 16 1 0;lx 10 31 656;add-i12 10 10 1;l .Lr5a_jda_lp;ci 16 64;bc hs .Lr5a_jda_end",
            _Th1_3
        )
    end,
    A5 = xa_r5a_jdec_refill(".Lr5a_ja1", A4),
    A6 = begin
        _Th1_4 = A5,
        xa_sba_s(
            "ci 25 10;bc lo .Lr5a_jda_sl;ub 0 24 54 63;ldr-rw 0 10 0 1;cbz 0 .Lr5a_jda_sl;ub 1 0 0 4;cr 1 25;bc hi .Lr5a_jd_rb;lslv 24 24 1;sr 25 25 1;ub 6 0 5 5;cbz 6 .Lr5a_jda_unf;ub 6 0 6 9;ar 16 16 6;ci 16 64;bc hs .Lr5a_jd_rb;ub 0 0 10 31;si 0 0 2048;b .Lr5a_jda_st;l .Lr5a_jda_sl",
            _Th1_4
        )
    end,
    A6s = xa_r5a_jdec_slow(512, ".Lr5a_jacs", ".Lr5a_jda_sym", A6),
    _Th1_6 = begin
        _Th1_5 = A6s,
        xa_sba_s(
            "l .Lr5a_jda_unf;ub 0 0 6 31;l .Lr5a_jda_sym;cbz 0 .Lr5a_jda_end;ci 0 240;bc ne .Lr5a_jda_rs;ai 16 16 16;ci 16 64;bc hi .Lr5a_jd_rb;bc eq .Lr5a_jda_end;b .Lr5a_jda_lp;l .Lr5a_jda_rs;ub 9 0 0 3;cbz 9 .Lr5a_jd_rb;ci 9 11;bc hi .Lr5a_jd_rb;ub 6 0 4 7;ar 16 16 6;ci 16 64;bc hs .Lr5a_jd_rb",
            _Th1_5
        )
    end,
    _Th2 = xa_r5a_jdec_refill(".Lr5a_ja2", _Th1_6),
    _Th3 = al_cons(['cmp-r', 9, 25], _Th2),
    _Th4 = al_cons([bcond, "hi", ".Lr5a_jd_rb"], _Th3),
    _Th5 = al_cons([movz, 1, 64, 0], _Th4),
    _Th6 = al_cons(['sub-r', 1, 1, 9], _Th5),
    _Th7 = al_cons([lsrv, 0, 24, 1], _Th6),
    _Th8 = al_cons(['cmp-i', 24, 0], _Th7),
    _Th9 = al_cons([bcond, "lt", ".Lr5a_jda_p"], _Th8),
    _Th10 = al_cons(xa_r4a_r3(2854223872, 2, 31, 24), _Th9),
    _Th11 = al_cons([lsrv, 2, 2, 1], _Th10),
    _Th12 = al_cons(['sub-r', 0, 31, 2], _Th11),
    _Th13 = al_cons([lbl, ".Lr5a_jda_p"], _Th12),
    _Th14 = al_cons([lslv, 24, 24, 9], _Th13),
    _Th15 = al_cons(['sub-r', 25, 25, 9], _Th14),
    _Th16 = al_cons([lbl, ".Lr5a_jda_st"], _Th15),
    _Th17 = al_cons(['ldr-x', 6, 31, 752], _Th16),
    _Th18 = al_cons(['cmp-i', 6, 1], _Th17),
    _Th19 = al_cons([bcond, "eq", ".Lr5a_jda_sk1"], _Th18),
    _Th20 = al_cons(['ldr-rw', 2, 15, 16, 1], _Th19),
    _Th21 = al_cons([ubfm, 6, 2, 0, 15], _Th20),
    _Th22 = al_cons([sbfm, 2, 2, 16, 31], _Th21),
    _Th23 = al_cons([mul, 0, 0, 2], _Th22),
    _Th24 = al_cons(['add-i', 11, 0, 1024], _Th23),
    _Th25 = al_cons(['cmp-i', 11, 2047], _Th24),
    _Th26 = al_cons([bcond, "hi", ".Lr5a_jd_rb"], _Th25),
    _Th27 = al_cons(['add-i', 11, 31, 256], _Th26),
    _Th28 = al_cons(['add-r-lsl', 11, 11, 6, 1], _Th27),
    _Th29 = al_cons(['str-w', 0, 11, 0], _Th28),
    _Th30 = al_cons([movz, 17, 1, 0], _Th29),
    _Th31 = al_cons([lbl, ".Lr5a_jda_sk1"], _Th30),
    _Th32 = al_cons(['add-i', 16, 16, 1], _Th31),
    _Th33 = al_cons([b, ".Lr5a_jda_lp"], _Th32),
    al_cons([lbl, ".Lr5a_jda_end"], _Th33).

%% Emit one NEON exact s4 4x4 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2).
% local
xa_r5a_idct4_pass_onto(Acc, Pfx, NcolB, Bias, Shift) ->
    SshrBase = (1327498240 bor al_wrap((al_wrap((32 - Shift)) bsl 16))),
    Lhead = (Pfx ++ "_h"),
    A0 = begin
        _Th1 = Acc,
        _Th2 = xa_sba_s("mz 6 0 0", _Th1),
        _Th3 = al_cons([lbl, Lhead], _Th2),
        _Th4 = xa_sba_s(
            "ai 7 31 256;ar 7 7 6;ldr-q 0 7 0;ldr-q 1 7 32;ldr-q 2 7 64;ldr-q 3 7 96;ldr-q 5 7 160;ldr-q 6 7 192;ldr-q 7 7 224",
            _Th3
        ),
        _Th5 = xa_r5a_dup_s4(28, 16384, _Th4),
        _Th6 = xa_sba_s("m 16 0 28", _Th5),
        _Th7 = xa_r5a_dup_s4(28, 15137, _Th6),
        _Th8 = xa_sba_s("m 18 2 28", _Th7),
        _Th9 = xa_r5a_dup_s4(28, -6270, _Th8),
        xa_sba_s("v-mla s4 18 6 28;a 20 16 18;s 22 16 18", _Th9)
    end,
    A1 = xa_r5a_s4_dot4(A0, 24, 7, -1730, 5, 11893, 3, -17799, 1, 8697),
    A2 = xa_r5a_s4_dot4(A1, 25, 7, -4176, 5, -4926, 3, 7373, 1, 20995),
    A3 = begin
        B0 = case (Bias =< 65535) of
            true -> al_cons([movz, 14, Bias, 0], A2);
            false -> al_cons([movz, 14, (Bias bsr 16), 1], A2)
        end,
        _Th1_1 = B0,
        xa_sba_s("r2 1308888064 28 14;a 20 20 28;a 22 22 28", _Th1_1)
    end,
    _Th1_2 = A3,
    _Th2_1 = xa_sba_s("ai 7 31 0;ar 7 7 6;a 0 20 25", _Th1_2),
    _Th3_1 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th2_1),
    _Th4_1 = xa_sba_s("str-q 0 7 0;a 0 22 24", _Th3_1),
    _Th5_1 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th4_1),
    _Th6_1 = xa_sba_s("str-q 0 7 32;s 0 22 24", _Th5_1),
    _Th7_1 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th6_1),
    _Th8_1 = xa_sba_s("str-q 0 7 64;s 0 20 25", _Th7_1),
    _Th9_1 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th8_1),
    _Th10 = xa_sba_s("str-q 0 7 96;ai 6 6 16", _Th9_1),
    _Th11 = al_cons(['cmp-i', 6, NcolB], _Th10),
    al_cons([bcond, "lo", Lhead], _Th11).

%% Emit one NEON exact s4 2x2 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2).
% local
xa_r5a_idct2_pass_onto(Acc, Pfx, NcolB, Bias, Shift) ->
    SshrBase = (1327498240 bor al_wrap((al_wrap((32 - Shift)) bsl 16))),
    Lhead = (Pfx ++ "_h"),
    A0 = begin
        _Th1 = Acc,
        _Th2 = xa_sba_s("mz 6 0 0", _Th1),
        _Th3 = al_cons([lbl, Lhead], _Th2),
        _Th4 = xa_sba_s(
            "ai 7 31 256;ar 7 7 6;ldr-q 0 7 0;ldr-q 1 7 32;ldr-q 3 7 96;ldr-q 5 7 160;ldr-q 7 7 224",
            _Th3
        ),
        _Th5 = xa_r5a_dup_s4(28, 32768, _Th4),
        xa_sba_s("m 20 0 28", _Th5)
    end,
    A1 = xa_r5a_s4_dot4(A0, 24, 7, -5906, 5, 6967, 3, -10426, 1, 29692),
    A2 = begin
        B0 = case (Bias =< 65535) of
            true -> al_cons([movz, 14, Bias, 0], A1);
            false -> al_cons([movz, 14, (Bias bsr 16), 1], A1)
        end,
        _Th1_1 = B0,
        xa_sba_s("r2 1308888064 28 14;a 20 20 28", _Th1_1)
    end,
    _Th1_2 = A2,
    _Th2_1 = xa_sba_s("ai 7 31 0;ar 7 7 6;a 0 20 24", _Th1_2),
    _Th3_1 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th2_1),
    _Th4_1 = xa_sba_s("str-q 0 7 0;s 0 20 24", _Th3_1),
    _Th5_1 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th4_1),
    _Th6 = xa_sba_s("str-q 0 7 32;ai 6 6 16", _Th5_1),
    _Th7 = al_cons(['cmp-i', 6, NcolB], _Th6),
    al_cons([bcond, "lo", Lhead], _Th7).

%% Emit AArch64 64-bit JPEG Huffman bit-packer `put64` (x0=bits, x1=nbits 1..27 -> x24=bb, x25=bc, x22=out_ptr).
%% Uses SWAR 8-byte zero-0xFF fast path (`rev x0, x24` + 1x `str-x`), falling back to byte-stuffing on any 0xFF!
% local
xa_r5a_jenc_put64(Pfx, Acc) ->
    Lfl = (Pfx ++ "_fl"),
    Lnf = (Pfx ++ "_nf"),
    Lsl = (Pfx ++ "_sl"),
    Llp = (Pfx ++ "_lp"),
    Lff = (Pfx ++ "_ff"),
    _Th1 = Acc,
    _Th2 = xa_sba_s("ar 2 25 1;ci 2 64", _Th1),
    _Th3 = al_cons([bcond, "hs", Lfl], _Th2),
    _Th4 = xa_sba_s("lslv 24 24 1;orr-r 24 24 0;mr 25 2", _Th3),
    _Th5 = al_cons([b, Lnf], _Th4),
    _Th6 = al_cons([lbl, Lfl], _Th5),
    _Th7 = xa_sba_s(
        "si 2 2 64;mz 6 64 0;sr 6 6 25;lslv 24 24 6;lsrv 6 0 2;orr-r 24 24 6;ru 3670019840;mz 6 65535 0;movk 6 65535 1;movk 6 65535 2;movk 6 65535 3;eor-r 6 0 6;mz 7 257 0;movk 7 257 1;movk 7 257 2;movk 7 257 3;sr 6 6 7;and-r 6 6 0;mz 7 32896 0;movk 7 32896 1;movk 7 32896 2;movk 7 32896 3;and-r 6 6 7",
        _Th6
    ),
    _Th8 = al_cons([cbnz, 6, Lsl], _Th7),
    _Th9 = xa_sba_s("sx 0 22 0;ai 22 22 8", _Th8),
    _Th10 = al_cons([b, Lff], _Th9),
    _Th11 = al_cons([lbl, Lsl], _Th10),
    _Th12 = xa_sba_s("mz 6 8 0", _Th11),
    _Th13 = al_cons([lbl, Llp], _Th12),
    _Th14 = xa_sba_s("ub 7 0 0 7;str-b 7 22 0;ai 22 22 1;ci 7 255", _Th13),
    _Th15 = al_cons([bcond, "ne", (Pfx ++ "_n0")], _Th14),
    _Th16 = xa_sba_s("str-b 31 22 0;ai 22 22 1", _Th15),
    _Th17 = al_cons([lbl, (Pfx ++ "_n0")], _Th16),
    _Th18 = xa_sba_s("ub 0 0 8 63;si 6 6 1", _Th17),
    _Th19 = al_cons([cbnz, 6, Llp], _Th18),
    _Th20 = al_cons([lbl, Lff], _Th19),
    _Th21 = xa_sba_s("mr 25 2", _Th20),
    _Th22 = al_cons([cbz, 2, (Pfx ++ "_zr")], _Th21),
    _Th23 = xa_sba_s("mz 6 64 0;sr 6 6 2;lslv 24 15 6;lsrv 24 24 6", _Th22),
    _Th24 = al_cons([b, Lnf], _Th23),
    _Th25 = al_cons([lbl, (Pfx ++ "_zr")], _Th24),
    _Th26 = xa_sba_s("mz 24 0 0", _Th25),
    al_cons([lbl, Lnf], _Th26).

%% Emit AArch64 NEON 16x16 RGB24 -> Y420 into [sp+640..1023] (Y 256B + Cb 64B + Cr 64B) using ld3.16b!
%% Emit direct DC+AC Huffman encoding from zigzag s16[64] at [sp+512..639] + 64-bit nz_mask in x27.
% local
xa_r5a_jenc_huff(Acc) ->
    A0 = begin
        _Th1 = Acc,
        xa_sba_s(
            "mz 0 0 0;ub 11 27 0 0;cbz 11 .Lr5a_je_dcz;ldr-h 0 31 512;sb 0 0 0 15;l .Lr5a_je_dcz;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 1023;ci 6 2046;bc hi .Lr5a_je_dbig;add-i12 11 21 1;ai 11 11 2052;ldr-rw 2 11 6 1;ub 1 2 16 31;ub 2 2 0 15;b .Lr5a_je_dem;l .Lr5a_je_dbig;ai 6 0 2047;ci 6 4094;bc hi .Lr5a_je_err;mz 1 11 0;sb 6 0 63 63;ar 2 0 6;ub 2 2 0 10;l .Lr5a_je_dem;mz 11 0 0;cbz 7 .Lr5a_je_db0;mz 11 16 0;l .Lr5a_je_db0;ar 11 11 1;ai 6 21 1792;al 6 6 11 3;lw 0 6 0;lw 1 6 4;orr-r 0 0 2;mr 15 0",
            _Th1
        )
    end,
    A1 = xa_r5a_jenc_put64(".Lr5a_jedc", A0),
    A2 = begin
        _Th1_1 = A1,
        xa_sba_s(
            "lx 7 31 1064;add-i12 10 21 3;ai 10 10 2048;cbz 7 .Lr5a_je_ab0;ai 10 10 2048;l .Lr5a_je_ab0;add-i12 12 21 2;ai 12 12 2048;ub 27 27 1 63;mz 13 0 0;cbz 27 .Lr5a_je_aend;l .Lr5a_je_alp;ru 3670016872;ru 3670020360;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;l .Lr5a_je_zrl;ci 9 16;bc lo .Lr5a_je_asym;si 9 9 16;lw 0 10 1920;lw 1 10 1924;mr 15 0",
            _Th1_1
        )
    end,
    A3 = xa_r5a_jenc_put64(".Lr5a_jezr", A2),
    A4 = begin
        _Th1_2 = A3,
        xa_sba_s(
            "b .Lr5a_je_zrl;l .Lr5a_je_asym;ai 6 14 1023;ci 6 2046;bc hi .Lr5a_je_err;al 11 12 14 2;lw 2 11 0;ub 1 2 16 31;ub 2 2 0 15;orr-r-lsl 11 1 9 4;al 11 10 11 3;lw 0 11 0;lw 1 11 4;orr-r 0 0 2;mr 15 0",
            _Th1_2
        )
    end,
    A5 = xa_r5a_jenc_put64(".Lr5a_jeac", A4),
    A6 = begin
        _Th1_3 = A5,
        xa_sba_s(
            "cbnz 27 .Lr5a_je_alp;l .Lr5a_je_aend;ci 13 63;bc ge .Lr5a_je_bdn;lw 0 10 0;lw 1 10 4;mr 15 0",
            _Th1_3
        )
    end,
    xa_r5a_jenc_put64(".Lr5a_jeeb", A6).

%% Emit the AArch64 JPEG encoder epilogue: MCU loop advance, fast-mode bit-buffer drain, state storeback, and restore.
% local
xa_r5a_jenc_row_epilogue(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lr5a_je_bdn;lx 5 31 1024;cbz 5 .Lr5a_jem_nx;ci 5 4;bc eq .Lr5a_jem_nx;mz 0 3 0;ci 5 12;bc eq .Lr5a_jeb_c;ci 5 13;bc eq .Lr5a_jeb_c;mz 0 6 0;l .Lr5a_jeb_c;lx 7 31 1056;ai 7 7 1;sx 7 31 1056;cr 7 0;bc lo .Lr5a_jeb_lp;l .Lr5a_jem_nx;ai 26 26 1;b .Lr5a_jem_lp;l .Lr5a_je_err;mz 0 2 0;sw 0 19 24;l .Lr5a_je_dn;lx 0 31 1048;cbnz 0 .Lr5a_je_st2;l .Lr5a_je_dr;ci 25 8;bc lo .Lr5a_je_st;si 25 25 8;lsrv 0 24 25;ub 0 0 0 7;str-b 0 22 0;ai 22 22 1;ci 0 255;bc ne .Lr5a_je_dr;str-b 31 22 0;ai 22 22 1;b .Lr5a_je_dr;l .Lr5a_je_st;mz 0 1 0;lslv 0 0 25;si 0 0 1;and-r 24 24 0;l .Lr5a_je_st2;sr 22 22 19;sw 22 19 0;stur-x 24 19 12;sw 25 19 20;lx 0 31 1072;ai 0 0 2048;sw 0 19 28;lx 0 31 1080;ai 0 0 2048;sw 0 19 32;lx 0 31 1088;ai 0 0 2048;sw 0 19 36;sw 26 19 56;lx 19 31 1120;lx 20 31 1128;lx 21 31 1136;lx 22 31 1144;lx 23 31 1152;lx 24 31 1160;lx 25 31 1168;lx 26 31 1176;lx 27 31 1184;ai 31 31 1216;mz 0 1 0",
        _Th1
    ),
    xa_sba_s("b .Lr5a_je_r", _Th2).

%% NEON Up (16B/iter), bpp=1 tight loops, bpp in {2,3,4} Sub/Avg/FirstAvg/Paeth, plus flt 7/8/10/12/13/15 ARM64 kernels!
% local
xa_r5a_png_unfilter_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s(
        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 2;bc eq .Lr5p_up;ci 5 1;bc eq .Lr5p_b1;ci 4 4;bc lo .Lr5p_zero;ci 5 2;bc eq .Lr5p_ok;ci 5 3;bc eq .Lr5p_ok;ci 5 4;bc ne .Lr5p_zero;l .Lr5p_ok;ci 0 4;bc eq .Lr5p_paeth;ci 0 1;bc eq .Lr5p_sub;ci 0 6;bc eq .Lr5p_sub;ci 0 3;bc eq .Lr5p_avg;ci 0 5;bc eq .Lr5p_favg;b .Lr5p_zero;l .Lr5p_up;ci 4 16;bc lo .Lr5p_zero;ub 6 4 4 63;ub 6 6 60 59;mr 0 6;l .Lr5p_uplp;r2 1019282432 0 2;r2 1019282432 1 3;v-add b16 0 0 1;r2 1015088128 0 1;si 6 6 16;cbnz 6 .Lr5p_uplp;b .Lr5p_ret;l .Lr5p_sub;v-movi0 0;mz 6 0 0;l .Lr5p_sublp;r2 3175088128 1 2;v-add b16 0 0 1;v-umov-s 12 0 0",
        _Th1
    ),
    _Th3 = xa_r5a_png_st_px(".Lr5p_sub4", ".Lr5p_subn", ".Lr5p_sublp", _Th2),
    _Th4 = xa_sba_s(
        "mr 0 6;b .Lr5p_ret;l .Lr5p_avg;v-movi0 0;mz 6 0 0;l .Lr5p_avglp;r2 3175088128 1 2;r2 3175088128 2 3;r3 1847591936 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0",
        _Th3
    ),
    _Th5 = xa_r5a_png_st_px(".Lr5p_avg4", ".Lr5p_avgn", ".Lr5p_avglp", _Th4),
    _Th6 = xa_sba_s(
        "mr 0 6;b .Lr5p_ret;l .Lr5p_favg;v-movi0 0;v-movi0 2;mz 6 0 0;l .Lr5p_favglp;r2 3175088128 1 2;r3 1847591936 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0",
        _Th5
    ),
    _Th7 = xa_r5a_png_st_px(".Lr5p_favg4", ".Lr5p_favgn", ".Lr5p_favglp", _Th6),
    _Th8 = xa_sba_s(
        "mr 0 6;b .Lr5p_ret;l .Lr5p_paeth;v-movi0 0;v-movi0 1;mz 6 0 0;l .Lr5p_plp;r2 3175088128 2 2;r2 3175088128 3 3;r2 789095424 16 2;r2 789095424 17 3;v-sub h8 4 17 1;v-sub h8 5 0 1;v-add h8 6 4 5;r2 1314961408 4 4;r2 1314961408 5 5;r2 1314961408 6 6;v-smin h8 7 4 5;v-smin h8 7 7 6;v-cmeq h8 18 4 7;v-cmeq h8 19 5 7;v-bsl b16 19 17 1;v-bsl b16 18 0 19;v-add h8 18 16 18;r2 237053952 20 18;r2 789095424 0 20;v-mov 1 17;v-umov-s 12 20 0",
        _Th7
    ),
    _Th9 = xa_r5a_png_st_px(".Lr5p_p4", ".Lr5p_pn", ".Lr5p_plp", _Th8),
    _Th10 = xa_sba_s("mr 0 6;b .Lr5p_ret", _Th9),
    _Th11 = xa_r5a_png_bpp1_onto(_Th10),
    xa_sba_s("l .Lr5p_zero;mz 0 0 0;l .Lr5p_ret;sx 31 28 224;ret", _Th11)
end).

%% Split per-codec AArch64 NEON R5 leaves so single-codec mobile `.so`/`.dylib` builds only link their own NEON kernels.
% local
xa_r5a_media_ext_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s(
        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 12;bc eq .Lr5a_i32u8;ci 0 7;bc eq .Lr5a_pal8_rgb;ci 0 8;bc eq .Lr5a_pal8_rgba;b .Lr5a_ext_z",
        _Th1
    ),
    _Th3 = xa_r5a_png_ext_onto(_Th2),
    xa_sba_s("l .Lr5a_ext_z;mz 0 0 0;l .Lr5a_ext_r;sx 31 28 224;ret", _Th3)
end).

% local
xa_r5a_inflate_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", _Th1),
    _Th3 = xa_r5a_inflate_onto(_Th2),
    xa_sba_s("l .Lr5a_inf_r;sx 31 28 224;ret", _Th3)
end).

%% Emit NEON VP8L remaining serial modes 5, 6, 10 (uhadd) and 12, 13 (uxtl + sqxtun exact clamp).
% local
xa_r5a_vp8l_ext_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lr5v_m5;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m5lp;ai 8 2 8;r2 3175088128 1 8;ai 8 2 4;r2 3175088128 2 8;r2 3175088128 3 1;r3 1847591936 0 0 1;r3 1847591936 0 0 2;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m5lp;b .Lr5v_ret;l .Lr5v_m6;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m6lp;r2 3175088128 1 2;r2 3175088128 3 1;r3 1847591936 0 0 1;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m6lp;b .Lr5v_ret;l .Lr5v_m10;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m10lp;r2 3175088128 1 2;ai 8 2 4;r2 3175088128 2 8;ai 8 2 8;r2 3175088128 4 8;r2 3175088128 3 1;r3 1847591936 0 0 1;r3 1847591936 2 2 4;r3 1847591936 0 0 2;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m10lp;b .Lr5v_ret;l .Lr5v_m12;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m12lp;r2 3175088128 1 2;ai 8 2 4;r2 3175088128 2 8;r2 3175088128 3 1",
        _Th1
    ),
    xa_sba_s(
        "r2 789095424 0 0;r2 789095424 1 1;r2 789095424 2 2;v-add h8 0 0 2;v-sub h8 0 0 1;r2 773924864 0 0;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m12lp;b .Lr5v_ret;l .Lr5v_m13;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m13lp;r2 3175088128 1 2;ai 8 2 4;r2 3175088128 2 8;r2 3175088128 3 1;r3 1847591936 0 0 2;r2 789095424 0 0;r2 789095424 1 1;v-sub h8 4 0 1;v-ushr h8 5 4 15;v-add h8 4 4 5;v-sshr h8 4 4 1;v-add h8 0 0 4;r2 773924864 0 0;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m13lp;b .Lr5v_ret",
        _Th2
    ).

%% Emit `rt_r5_vp8l_xform_hw(x0=opm, x1=dp, x2=pp, x3=px) -> x0=done`.
%% NEON op 0 (SubtractGreen), parallel ops 2/3/4/8/9 (4px/iter), and ALL serial ops 1,5,6,7,10,11,12,13.
% local
xa_r5a_vp8l_xform_ir(Lbl) ->
    A0 = begin
        _Th1 = [[lbl, Lbl]],
        xa_sba_s("si 31 31 16", _Th1)
    end,
    lists:reverse(begin
    _Th1_1 = A0,
    _Th2 = xa_sba_s(
        "ub 0 0 0 7;ci 0 0;bc eq .Lr5v_g;ci 0 14;bc eq .Lr5v_cc;ci 0 11;bc eq .Lr5v_m11;ci 0 1;bc eq .Lr5v_m1;ci 0 7;bc eq .Lr5v_m7;ci 0 5;bc eq .Lr5v_m5;ci 0 6;bc eq .Lr5v_m6;ci 0 10;bc eq .Lr5v_m10;ci 0 12;bc eq .Lr5v_m12;ci 0 13;bc eq .Lr5v_m13;ci 0 2;bc eq .Lr5v_m2;ci 0 3;bc eq .Lr5v_m3;ci 0 4;bc eq .Lr5v_vec;ci 0 8;bc eq .Lr5v_avg;ci 0 9;bc eq .Lr5v_m9;b .Lr5v_zero;l .Lr5v_m2;ai 2 2 4;b .Lr5v_vec;l .Lr5v_m3;ai 2 2 8;b .Lr5v_vec;l .Lr5v_m9;ai 2 2 4;b .Lr5v_avg;l .Lr5v_g;ci 3 4;bc lo .Lr5v_zero;mz 5 65281 0;movk 5 65281 1;movk 5 65285 2;movk 5 65285 3;mz 6 65289 0;movk 6 65289 1;movk 6 65293 2;movk 6 65293 3;sx 5 31 0;sx 6 31 8;ldr-q 2 31 0;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lr5v_glp;ldr-q 0 1 0;r3 1308622848 1 0 2;v-add b16 0 0 1;r2 1015088128 0 1;si 7 7 4;cbnz 7 .Lr5v_glp;b .Lr5v_ret;l .Lr5v_cc;ci 3 4;bc lo .Lr5v_zero;lb 5 2 0;sb 5 5 0 7;ub 5 5 0 15;r2 1308888064 3 5;lb 5 2 1;sb 5 5 0 7",
        _Th1_1
    ),
    _Th3 = xa_sba_s(
        "ub 5 5 0 15;r2 1308888064 4 5;lb 5 2 2;sb 5 5 0 7;ub 5 5 0 15;r2 1308888064 5 5;mz 5 255 1;r2 1308888064 6 5;mz 5 255 0;r2 1308888064 7 5;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lr5v_cclp;ldr-q 0 1 0;r2 1326973952 1 0;r3 1314954240 2 1 3;r2 1327170560 2 2;r2 1328567296 2 2;r3 1310727168 2 2 6;v-add b16 0 0 2;r3 1314954240 1 1 4;r2 1327170560 1 1;r2 1326994432 2 0;r2 1326973952 2 2;r2 1865417728 2 2;r3 1314954240 2 2 5;r2 1327170560 2 2;r3 1314948096 1 1 2;r3 1310727168 1 1 7;v-add b16 0 0 1;r2 1015088128 0 1;si 7 7 4;cbnz 7 .Lr5v_cclp;b .Lr5v_ret;l .Lr5v_vec;ci 3 4;bc lo .Lr5v_zero;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lr5v_veclp;ldr-q 0 1 0;r2 1019282432 1 2;v-add b16 0 0 1;r2 1015088128 0 1;si 7 7 4;cbnz 7 .Lr5v_veclp;b .Lr5v_ret;l .Lr5v_avg;ci 3 4;bc lo .Lr5v_zero;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lr5v_avglp;ldr-q 0 1 0;ldr-q 1 2 0;ldur-q 2 2 4;r3 1847591936 1 1 2;v-add b16 0 0 1",
        _Th2
    ),
    _Th4 = xa_sba_s(
        "r2 1015088128 0 1;ai 2 2 16;si 7 7 4;cbnz 7 .Lr5v_avglp;b .Lr5v_ret;l .Lr5v_m11;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m11lp;r2 3175088128 1 2;ai 8 2 4;r2 3175088128 2 8;r2 3175088128 3 1;r3 1847620608 4 2 1;r2 774912000 4 4;v-umov-s 9 4 0;r3 1847620608 5 0 1;r2 774912000 5 5;v-umov-s 10 5 0;cr 9 10;bc lo .Lr5v_m11l;v-mov 0 2;l .Lr5v_m11l;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m11lp;b .Lr5v_ret;l .Lr5v_m1;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m1lp;r2 3175088128 1 1;v-add b16 0 0 1;r2 3170893824 0 1;ai 1 1 4;si 3 3 1;cbnz 3 .Lr5v_m1lp;b .Lr5v_ret;l .Lr5v_m7;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m7lp;ai 8 2 4;r2 3175088128 1 8;r2 3175088128 2 1;r3 1847591936 0 0 1;v-add b16 0 0 2;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m7lp;b .Lr5v_ret",
        _Th3
    ),
    _Th5 = xa_r5a_vp8l_ext_onto(_Th4),
    xa_sba_s("l .Lr5v_zero;mz 0 0 0;l .Lr5v_ret;ai 31 31 16;sx 31 28 224;ret", _Th5)
end).

%% Emit `rt_r5_idct8x8_hw(x0=dp, x1=stride4, x2=cp, x3=mode) -> x0=1` (or `x0=0` if any |c| > 1023).
%% Uses 4-col NEON v-mul/v-mla in s4 (zero 16-bit pre-adds!) with exact Loeffler dot-product matrix.
% local
xa_r5a_idct8x8_ir(Lbl) ->
    A0 = begin
        _Th1 = [[lbl, Lbl]],
        xa_sba_s(
            "si 31 31 512;ai 4 31 256;mr 5 2;mz 6 64 0;mz 8 0 0;l .Lr5i_ld;lx 7 5 0;ai 9 7 1024;orr-r 8 8 9;sw 7 4 0;ai 5 5 8;ai 4 4 4;si 6 6 1;cbnz 6 .Lr5i_ld;ub 8 8 11 63;cbnz 8 .Lr5i_fail",
            _Th1
        )
    end,
    A1 = xa_r5a_idct_pass_onto(A0, ".Lr5i_p1", 256, 0, 1024, 11),
    A2 = begin
        _Th1_1 = A1,
        xa_sba_s(
            "mz 6 0 0;l .Lr5i_tr;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lr5i_tr",
            _Th1_1
        )
    end,
    A3 = xa_r5a_idct_pass_onto(A2, ".Lr5i_p2", 256, 0, 131072, 18),
    lists:reverse(begin
    _Th1_2 = A3,
    xa_sba_s(
        "ub 1 1 62 61;mz 6 0 0;l .Lr5i_st;mz 7 0 0;l .Lr5i_stc;ub 8 7 61 60;ar 8 8 6;ub 8 8 62 61;ai 9 31 0;ar 9 9 8;lw 10 9 0;sb 10 10 0 31;ai 10 10 128;ci 10 0;bc ge .Lr5i_hi;mz 10 0 0;l .Lr5i_hi;ci 10 255;bc le .Lr5i_ok;mz 10 255 0;l .Lr5i_ok;ar 11 0 7;str-b 10 11 0;ai 7 7 1;ci 7 8;bc lo .Lr5i_stc;ar 0 0 1;ai 6 6 1;ci 6 8;bc lo .Lr5i_st;mz 0 1 0;b .Lr5i_ret;l .Lr5i_fail;mz 0 0 0;l .Lr5i_ret;ai 31 31 512;sx 31 28 224;ret",
        _Th1_2
    )
end).

%% Helper: load signed 16-bit immediate c into GPR x14 and broadcast to NEON v28.4s.
% local
xa_r5a_dup_s4(Vreg, C, Acc) ->
    A0 = case (C >= 0) of
        true -> al_cons([movz, 14, C, 0], Acc);
        false -> al_cons([movn, 14, ((0 - C) - 1), 0], Acc)
    end,
    al_cons(xa_r4a_r2(1308888064, Vreg, 14), A0).

%% Helper: compute 4-term s4 dot product dst = c0*r0 + c1*r1 + c2*r2 + c3*r3 (uses v28, x14).
% local
xa_r5a_s4_dot4(Acc, Dst, R0, C0, R1, C1, R2, C2, R3, C3) ->
    _Th1 = Acc,
    _Th2 = xa_r5a_dup_s4(28, C0, _Th1),
    _Th3 = al_cons(['v-mul', s4, Dst, R0, 28], _Th2),
    _Th4 = xa_r5a_dup_s4(28, C1, _Th3),
    _Th5 = al_cons(['v-mla', s4, Dst, R1, 28], _Th4),
    _Th6 = xa_r5a_dup_s4(28, C2, _Th5),
    _Th7 = al_cons(['v-mla', s4, Dst, R2, 28], _Th6),
    _Th8 = xa_r5a_dup_s4(28, C3, _Th7),
    al_cons(['v-mla', s4, Dst, R3, 28], _Th8).

%% Emit one NEON 8-col (2 x 4-col) exact s4 IDCT pass from [sp+in-off] to [sp+out-off] with (bias, shift).
%% Uses ARMv8 sshr.4s (0x4F200400 | (32-shift)<<16) for exact arithmetic right shift!
% local
xa_r5a_idct_pass_onto(Acc, Pfx, InOff, OutOff, Bias, Shift) ->
    SshrBase = (1327498240 bor al_wrap((al_wrap((32 - Shift)) bsl 16))),
    Lhead = (Pfx ++ "_h"),
    A0 = begin
        _Th1 = Acc,
        _Th2 = xa_sba_s("mz 6 0 0", _Th1),
        _Th3 = al_cons([lbl, Lhead], _Th2),
        _Th4 = al_cons(['add-i', 7, 31, InOff], _Th3),
        _Th5 = xa_sba_s(
            "ar 7 7 6;ldr-q 0 7 0;ldr-q 1 7 32;ldr-q 2 7 64;ldr-q 3 7 96;ldr-q 4 7 128;ldr-q 5 7 160;ldr-q 6 7 192;ldr-q 7 7 224;a 16 0 4;s 17 0 4",
            _Th4
        ),
        _Th6 = xa_r5a_dup_s4(28, 8192, _Th5),
        _Th7 = xa_sba_s("m 16 16 28;m 17 17 28", _Th6),
        _Th8 = xa_r5a_dup_s4(28, 4433, _Th7),
        _Th9 = xa_sba_s("m 18 2 28;m 19 6 28", _Th8),
        _Th10 = xa_r5a_dup_s4(28, -10704, _Th9),
        _Th11 = xa_sba_s("v-mla s4 18 6 28", _Th10),
        _Th12 = xa_r5a_dup_s4(28, 10703, _Th11),
        xa_sba_s("v-mla s4 19 2 28;a 20 16 19;s 21 16 19;a 22 17 18;s 23 17 18", _Th12)
    end,
    A1 = xa_r5a_s4_dot4(A0, 24, 7, -11363, 5, 9633, 3, -6436, 1, 2260),
    A2 = xa_r5a_s4_dot4(A1, 25, 7, 9633, 5, 2261, 3, -11362, 1, 6437),
    A3 = xa_r5a_s4_dot4(A2, 26, 7, -6436, 5, -11362, 3, -2259, 1, 9633),
    A4 = xa_r5a_s4_dot4(A3, 27, 7, 2260, 5, 6437, 3, 9633, 1, 11363),
    A5 = begin
        B0 = case (Bias =< 65535) of
            true -> al_cons([movz, 14, Bias, 0], A4);
            false -> al_cons([movz, 14, (Bias bsr 16), 1], A4)
        end,
        _Th1_1 = B0,
        xa_sba_s("r2 1308888064 28 14;a 20 20 28;a 21 21 28;a 22 22 28;a 23 23 28", _Th1_1)
    end,
    _Th1_2 = A5,
    _Th2_1 = al_cons(['add-i', 7, 31, OutOff], _Th1_2),
    _Th3_1 = xa_sba_s("ar 7 7 6;a 0 20 27", _Th2_1),
    _Th4_1 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th3_1),
    _Th5_1 = xa_sba_s("str-q 0 7 0;s 0 20 27", _Th4_1),
    _Th6_1 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th5_1),
    _Th7_1 = xa_sba_s("str-q 0 7 224;a 0 22 26", _Th6_1),
    _Th8_1 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th7_1),
    _Th9_1 = xa_sba_s("str-q 0 7 32;s 0 22 26", _Th8_1),
    _Th10_1 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th9_1),
    _Th11_1 = xa_sba_s("str-q 0 7 192;a 0 23 25", _Th10_1),
    _Th12_1 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th11_1),
    _Th13 = xa_sba_s("str-q 0 7 64;s 0 23 25", _Th12_1),
    _Th14 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th13),
    _Th15 = xa_sba_s("str-q 0 7 160;a 0 21 24", _Th14),
    _Th16 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th15),
    _Th17 = xa_sba_s("str-q 0 7 96;s 0 21 24", _Th16),
    _Th18 = al_cons(xa_r4a_r2(SshrBase, 0, 0), _Th17),
    _Th19 = xa_sba_s("str-q 0 7 128;ai 6 6 16;ci 6 32", _Th18),
    al_cons([bcond, "lo", Lhead], _Th19).

%% Emit one NEON 8-col (2 x 4-col) exact s4 FDCT pass from [sp+in-off] to [sp+out-off] (Pass 1 when p2=nil, Pass 2 when p2=t).
% local
xa_r5a_fdct_pass_onto(Acc, Pfx, InOff, OutOff, P2) ->
    Bias = case al_truthy(P2) of
        true -> 16384;
        false -> 1024
    end,
    Sh = case al_truthy(P2) of
        true -> 15;
        false -> 11
    end,
    SshrAc = (1327498240 bor al_wrap((al_wrap((32 - Sh)) bsl 16))),
    Sshr2 = (1327498240 bor al_wrap((30 bsl 16))),
    Shl2 = (1327518720 bor al_wrap((2 bsl 16))),
    Lhead = (Pfx ++ "_h"),
    A0 = begin
        _Th1 = Acc,
        _Th2 = xa_sba_s("mz 6 0 0", _Th1),
        _Th3 = al_cons([lbl, Lhead], _Th2),
        _Th4 = al_cons(['add-i', 7, 31, InOff], _Th3),
        _Th5 = xa_sba_s(
            "ar 7 7 6;ldr-q 0 7 0;ldr-q 1 7 32;ldr-q 2 7 64;ldr-q 3 7 96;ldr-q 4 7 128;ldr-q 5 7 160;ldr-q 6 7 192;ldr-q 7 7 224;a 16 0 7;s 20 0 7;a 17 1 6;s 21 1 6;a 18 2 5;s 22 2 5;a 19 3 4;s 23 3 4;a 0 16 19;s 1 16 19;a 2 17 18;s 3 17 18",
            _Th4
        ),
        _Th6 = al_cons(['add-i', 7, 31, OutOff], _Th5),
        xa_sba_s("ar 7 7 6;a 4 0 2;s 5 0 2", _Th6)
    end,
    A1 = case al_truthy(P2) of
        true ->
            _Th1_1 = A0,
            _Th2_1 = xa_r5a_dup_s4(28, 2, _Th1_1),
            _Th3_1 = xa_sba_s("a 4 4 28;a 5 5 28", _Th2_1),
            _Th4_1 = al_cons(xa_r4a_r2(Sshr2, 4, 4), _Th3_1),
            al_cons(xa_r4a_r2(Sshr2, 5, 5), _Th4_1);
        false ->
            _Th1_2 = A0,
            _Th2_2 = al_cons(xa_r4a_r2(Shl2, 4, 4), _Th1_2),
            al_cons(xa_r4a_r2(Shl2, 5, 5), _Th2_2)
    end,
    A2 = begin
        _Th1_3 = A1,
        _Th2_3 = xa_sba_s("str-q 4 7 0;str-q 5 7 128", _Th1_3),
        _Th3_2 = xa_r5a_dup_s4(28, 4433, _Th2_3),
        _Th4_2 = xa_sba_s("m 4 3 28;m 5 1 28", _Th3_2),
        _Th5_1 = xa_r5a_dup_s4(28, 10703, _Th4_2),
        _Th6_1 = xa_sba_s("v-mla s4 4 1 28", _Th5_1),
        _Th7 = xa_r5a_dup_s4(28, -10704, _Th6_1),
        _Th8 = xa_sba_s("v-mla s4 5 3 28", _Th7),
        _Th9 = xa_r5a_dup_s4(28, Bias, _Th8),
        _Th10 = xa_sba_s("a 4 4 28;a 5 5 28", _Th9),
        _Th11 = al_cons(xa_r4a_r2(SshrAc, 4, 4), _Th10),
        _Th12 = al_cons(xa_r4a_r2(SshrAc, 5, 5), _Th11),
        xa_sba_s("str-q 4 7 64;str-q 5 7 192", _Th12)
    end,
    A3 = xa_r5a_s4_dot4(A2, 24, 23, -11363, 22, 9633, 21, -6436, 20, 2260),
    A4 = xa_r5a_s4_dot4(A3, 25, 23, 9633, 22, 2261, 21, -11362, 20, 6437),
    A5 = xa_r5a_s4_dot4(A4, 26, 23, -6436, 22, -11362, 21, -2259, 20, 9633),
    A6 = xa_r5a_s4_dot4(A5, 27, 23, 2260, 22, 6437, 21, 9633, 20, 11363),
    _Th1_4 = A6,
    _Th2_4 = xa_r5a_dup_s4(28, Bias, _Th1_4),
    _Th3_3 = xa_sba_s("a 24 24 28", _Th2_4),
    _Th4_3 = al_cons(xa_r4a_r2(SshrAc, 24, 24), _Th3_3),
    _Th5_2 = xa_sba_s("str-q 24 7 224;a 25 25 28", _Th4_3),
    _Th6_2 = al_cons(xa_r4a_r2(SshrAc, 25, 25), _Th5_2),
    _Th7_1 = xa_sba_s("str-q 25 7 160;a 26 26 28", _Th6_2),
    _Th8_1 = al_cons(xa_r4a_r2(SshrAc, 26, 26), _Th7_1),
    _Th9_1 = xa_sba_s("str-q 26 7 96;a 27 27 28", _Th8_1),
    _Th10_1 = al_cons(xa_r4a_r2(SshrAc, 27, 27), _Th9_1),
    _Th11_1 = xa_sba_s("str-q 27 7 32;ai 6 6 16;ci 6 32", _Th10_1),
    al_cons([bcond, "lo", Lhead], _Th11_1).

%% Emit `rt_r5_fdct8x8_hw(x0=wsp, x1=coff, x2=sp, x3=stride, x4=qp, x5=rtab) -> x0=1` (zero divides, zero x16).
% local
xa_r5a_fdct8x8_ir(Lbl) ->
    A0 = begin
        _Th1 = [[lbl, Lbl]],
        xa_sba_s(
            "si 31 31 512;mz 6 0 0;l .Lr5f_ldr;mz 7 0 0;l .Lr5f_ldc;ar 8 2 7;lb 9 8 0;si 9 9 128;ub 10 7 61 60;ar 10 10 6;ub 10 10 62 61;ai 11 31 256;ar 11 11 10;sw 9 11 0;ai 7 7 1;ci 7 8;bc lo .Lr5f_ldc;ar 2 2 3;ai 6 6 1;ci 6 8;bc lo .Lr5f_ldr",
            _Th1
        )
    end,
    A1 = xa_r5a_fdct_pass_onto(A0, ".Lr5f_p1", 256, 0, nil),
    A2 = begin
        _Th1_1 = A1,
        xa_sba_s(
            "mz 6 0 0;l .Lr5f_tr;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lr5f_tr",
            _Th1_1
        )
    end,
    A3 = xa_r5a_fdct_pass_onto(A2, ".Lr5f_p2", 256, 0, true),
    lists:reverse(begin
    _Th1_2 = A3,
    xa_sba_s(
        "ub 1 1 61 60;ar 1 0 1;mz 6 0 0;mz 15 0 0;l .Lr5f_q;ub 7 6 62 61;ai 8 31 0;ar 8 8 7;lw 9 8 0;sb 9 9 0 31;ub 7 6 61 60;ar 8 4 7;lx 10 8 0;mz 11 0 0;ci 9 0;bc ge .Lr5f_pos;sr 9 31 9;mz 11 1 0;l .Lr5f_pos;ub 12 10 62 61;ar 9 9 12;ub 9 9 3 63;ar 12 5 12;lw 12 12 0;mul 9 9 12;ub 9 9 24 63;cbz 11 .Lr5f_sgn;sr 9 31 9;l .Lr5f_sgn;ub 12 6 3 5;ub 13 6 0 2;ar 14 12 13;ci 14 7;bc gt .Lr5f_hi;ai 7 14 1;mul 7 14 7;ub 7 7 1 63;ub 10 14 0 0;cbnz 10 .Lr5f_lo1;ar 7 7 13;b .Lr5f_zok;l .Lr5f_lo1;ar 7 7 12;b .Lr5f_zok;l .Lr5f_hi;mz 7 14 0;sr 7 7 14;ai 8 7 1;ai 10 7 2;mul 8 8 10;ub 8 8 1 63;mz 7 64 0;sr 7 7 8;si 10 14 7;ub 8 14 0 0;cbnz 8 .Lr5f_hi1;sr 13 13 10;ar 7 7 13;b .Lr5f_zok;l .Lr5f_hi1;sr 12 12 10;ar 7 7 12;l .Lr5f_zok;ub 8 7 61 60;ar 8 1 8;sx 9 8 0;cbz 9 .Lr5f_nq;cr 7 15;bc le .Lr5f_nq;mr 15 7;l .Lr5f_nq;ai 6 6 1;ci 6 64;bc lo .Lr5f_q;sx 15 0 0;ai 31 31 512;mz 0 1 0;sx 31 28 224;ret",
        _Th1_2
    )
end).

%% Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with v29): add when add-p, else sub.
% local
xa_r5a_lpf_apply(R, D, AddP, Acc) ->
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
xa_r5a_lpf_mb_delta(Fac, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([movz, 14, Fac, 0], _Th1),
    xa_sba_s(
        "r2 1308756992 28 14;r3 1314954240 20 18 28;r3 1314954240 28 19 28;v-add h8 20 20 21;v-add h8 28 28 21;r2 1327039488 20 20;r2 1327039488 28 28;r2 237062144 20 20;r2 1310803968 20 28",
        _Th2
    ).

%% Helper: transpose 8x8 u8 in v0..v7 in-place (uses v16..v23; leaves rows 0..7 in v0..v7 low 64 bits).
% local
xa_r5a_lpf_tr8x8(Acc) ->
    _Th1 = Acc,
    xa_sba_s(
        "r3 1308633088 16 0 1;r3 1308649472 17 0 1;r3 1308633088 18 2 3;r3 1308649472 19 2 3;r3 1308633088 20 4 5;r3 1308649472 21 4 5;r3 1308633088 22 6 7;r3 1308649472 23 6 7;r3 1312827392 0 16 18;r3 1312843776 2 16 18;r3 1312827392 1 17 19;r3 1312843776 3 17 19;r3 1312827392 4 20 22;r3 1312843776 6 20 22;r3 1312827392 5 21 23;r3 1312843776 7 21 23;r3 1317021696 16 0 4;r3 1317038080 20 0 4;r3 1317021696 17 1 5;r3 1317038080 21 1 5;r3 1317021696 18 2 6;r3 1317038080 22 2 6;r3 1317021696 19 3 7;r3 1317038080 23 3 7;v-mov 0 16;v-mov 1 17;v-mov 2 18;v-mov 3 19;v-mov 4 20;v-mov 5 21;v-mov 6 22;v-mov 7 23",
        _Th1
    ).

%% Helper: zero upper 8 bytes of v25 (fmask) unconditionally when eight-only, else when x4 != 16.
% local
xa_r5a_lpf_mask8(EightOnly, L8, Acc) ->
    case al_truthy(EightOnly) of
        true -> al_cons(xa_r4a_r3(1321216000, 25, 25, 30), Acc);
        false ->
            _Th1 = Acc,
            _Th2 = xa_sba_s("ci 4 16", _Th1),
            _Th3 = al_cons([bcond, "eq", L8], _Th2),
            _Th4 = xa_sba_s("r3 1321216000 25 25 30", _Th3),
            al_cons([lbl, L8], _Th4)
    end.

%% Core NEON RFC 6386 VP8 normal filter on 16 (or 8) parallel lanes in v0..v7 (p3..q3).
%% Inputs: x5=lim, x6=thresh2, x8=hev, x10=is_mb, x4=cnt. Sets x12=nonhev_any; jumps to lskip if fmask==0.
% local
xa_r5a_lpf_core(Pfx, Lskip, EightOnly, Acc) ->
    L8 = (Pfx ++ "_8"),
    Lin = (Pfx ++ "_in"),
    Ldone = (Pfx ++ "_dn"),
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "v-movi0 30;mz 14 128 0;r2 1308691456 29 14;r3 1847620608 16 2 3;r3 1847620608 17 4 5;r3 1847616512 18 16 17;r2 1308691456 28 8;r3 1847602176 24 18 28;v-cmeq b16 24 24 30;v-cmeq b16 28 30 30;e 24 24 28;r3 1847620608 16 1 2;r3 1847616512 18 18 16;r3 1847620608 16 5 6;r3 1847616512 18 18 16;r3 1847620608 16 0 1;r3 1847616512 18 18 16;r3 1847620608 16 6 7;r3 1847616512 18 18 16;r2 1308691456 28 5;r3 1847602176 25 18 28;v-cmeq b16 25 25 30;r3 1847620608 16 3 4;r3 1847620608 17 2 5;ai 14 6 1;r2 1308756992 28 14;r2 789095424 18 16;r2 789095424 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 20 28 18;r2 1862837248 18 16;r2 1862837248 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 21 28 18;r2 237062144 26 20;r2 1310803968 26 21;n 25 25 26",
        _Th1
    ),
    _Th3 = xa_r5a_lpf_mask8(EightOnly, L8, _Th2),
    _Th4 = xa_sba_s("r2 1848682496 28 25;v-umov-s 14 28 0", _Th3),
    _Th5 = al_cons([cbz, 14, Lskip], _Th4),
    _Th6 = xa_sba_s(
        "r3 1314921472 26 25 24;r2 1848682496 28 26;v-umov-s 12 28 0;e 18 2 29;e 19 5 29;r3 1310731264 20 18 19;r2 252224512 18 20;r2 1325966336 19 20;mz 14 3 0;r2 1308756992 28 14;r2 789095424 16 4;r2 789095424 20 3;v-sub h8 16 16 20;r3 1314954240 16 16 28;r2 1862837248 17 4;r2 1862837248 20 3;v-sub h8 17 17 20;r3 1314954240 17 17 28;v-add h8 18 18 16;v-add h8 19 19 17;r2 237062144 27 18;r2 1310803968 27 19;n 27 27 25;mz 14 4 0;r2 1308691456 28 14;r3 1310723072 22 27 28;r2 1326253056 22 22;mz 14 3 0;r2 1308691456 28 14;r3 1310723072 23 27 28;r2 1326253056 23 23",
        _Th5
    ),
    _Th7 = al_cons([cbz, 10, Lin], _Th6),
    _Th8 = xa_sba_s(
        "r3 1314921472 26 27 24;r2 252224512 18 26;r2 1325966336 19 26;mz 14 63 0;r2 1308756992 21 14",
        _Th7
    ),
    _Th9 = xa_r5a_lpf_mb_delta(27, _Th8),
    _Th10 = xa_sba_s("v-mov 28 24;v-bsl b16 28 23 20", _Th9),
    _Th11 = xa_r5a_lpf_apply(3, 28, true, _Th10),
    _Th12 = xa_sba_s("v-mov 28 24;v-bsl b16 28 22 20", _Th11),
    _Th13 = xa_r5a_lpf_apply(4, 28, nil, _Th12),
    _Th14 = al_cons([cbz, 12, Ldone], _Th13),
    _Th15 = xa_r5a_lpf_mb_delta(18, _Th14),
    _Th16 = xa_r5a_lpf_apply(2, 20, true, _Th15),
    _Th17 = xa_r5a_lpf_apply(5, 20, nil, _Th16),
    _Th18 = xa_r5a_lpf_mb_delta(9, _Th17),
    _Th19 = xa_r5a_lpf_apply(1, 20, true, _Th18),
    _Th20 = xa_r5a_lpf_apply(6, 20, nil, _Th19),
    _Th21 = al_cons([b, Ldone], _Th20),
    _Th22 = al_cons([lbl, Lin], _Th21),
    _Th23 = xa_sba_s(
        "r2 237062144 27 16;r2 1310803968 27 17;n 27 27 26;mz 14 4 0;r2 1308691456 28 14;r3 1310723072 20 27 28;r2 1326253056 20 20;mz 14 3 0;r2 1308691456 28 14;r3 1310723072 21 27 28;r2 1326253056 21 21;v-mov 28 24;v-bsl b16 28 23 21",
        _Th22
    ),
    _Th24 = xa_r5a_lpf_apply(3, 28, true, _Th23),
    _Th25 = xa_sba_s("v-mov 28 24;v-bsl b16 28 22 20", _Th24),
    _Th26 = xa_r5a_lpf_apply(4, 28, nil, _Th25),
    _Th27 = al_cons([cbz, 12, Ldone], _Th26),
    _Th28 = xa_sba_s(
        "mz 14 1 0;r2 1308756992 28 14;r2 252224512 18 20;r2 1325966336 19 20;v-add h8 18 18 28;v-add h8 19 19 28;r2 1327432704 18 18;r2 1327432704 19 19;r2 237062144 20 18;r2 1310803968 20 19",
        _Th27
    ),
    _Th29 = xa_r5a_lpf_apply(2, 20, true, _Th28),
    _Th30 = xa_r5a_lpf_apply(5, 20, nil, _Th29),
    al_cons([lbl, Ldone], _Th30).

%% Store 8 transposed V-chunk rows from v0..v7 into [x7 + r*x2]: kind 0=all-HEV (2B), 1=Inner (4B), 2=MB (6B).
% local
xa_r5a_lpf_vst_loop(R, Kind, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            A0 = al_cons(xa_r4a_r2(1309162496, 14, R), Acc),
            xa_r5a_lpf_vst_loop(
                (R + 1),
                Kind,
                case (Kind == 0) of
                    true -> _Th1 = A0,
                    xa_sba_s("ub 14 14 24 63;si 13 7 1;str-h 14 13 0;ar 7 7 2", _Th1);
                    false -> case (Kind == 1) of
                        true -> _Th1_1 = A0,
                        xa_sba_s("ub 14 14 16 63;si 13 7 2;sw 14 13 0;ar 7 7 2", _Th1_1);
                        false -> _Th1_2 = A0,
                        xa_sba_s(
                            "ub 14 14 8 63;si 13 7 3;sw 14 13 0;ub 14 14 32 63;ai 13 7 1;str-h 14 13 0;ar 7 7 2",
                            _Th1_2
                        )
                    end
                end
            )
    end.

%% Emit `rt_r5_vp8_lpf_hw(x0=mcm, x1=dp, x2=stride, x3=blh) -> x0=cnt` (VP8-only leaf: single-MB LPF + LPF-plane + P0!).
% local
xa_r5a_vp8_lpf_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s(
        "ub 15 0 16 19;cbnz 15 .Lr5l_ext;l .Lr5l_sub;ub 4 0 4 11;ub 5 3 8 15;ub 6 3 16 23;ub 6 6 63 62;ai 6 6 1;ub 8 3 0 7;ub 0 0 0 3;mz 10 0 0;ci 0 2;bc hs .Lr5l_m0;mz 10 1 0;l .Lr5l_m0;ub 9 0 0 0;cbnz 9 .Lr5l_v;sr 7 1 2;sr 7 7 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lr5l_h8ld;ldr-q 0 7 0;ar 7 7 2;ldr-q 1 7 0;ar 7 7 2;ldr-q 2 7 0;ar 7 7 2;ldr-q 3 7 0;ar 7 7 2;ldr-q 4 7 0;ar 7 7 2;ldr-q 5 7 0;ar 7 7 2;ldr-q 6 7 0;ar 7 7 2;ldr-q 7 7 0;b .Lr5l_hcore;l .Lr5l_h8ld;r2 4248829952 0 7;ar 7 7 2;r2 4248829952 1 7;ar 7 7 2;r2 4248829952 2 7;ar 7 7 2;r2 4248829952 3 7;ar 7 7 2;r2 4248829952 4 7;ar 7 7 2;r2 4248829952 5 7;ar 7 7 2;r2 4248829952 6 7;ar 7 7 2;r2 4248829952 7 7;l .Lr5l_hcore",
        _Th1
    ),
    _Th3 = xa_r5a_lpf_core(".Lr5l_h", ".Lr5l_ret", nil, _Th2),
    _Th4 = xa_sba_s(
        "sr 7 1 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lr5l_h8st;cbz 12 .Lr5l_h16hev;cbz 10 .Lr5l_h16in;str-q 1 7 0;l .Lr5l_h16in;ar 7 7 2;str-q 2 7 0;ar 7 7 2;str-q 3 7 0;ar 7 7 2;str-q 4 7 0;ar 7 7 2;str-q 5 7 0;cbz 10 .Lr5l_ret;ar 7 7 2;str-q 6 7 0;b .Lr5l_ret;l .Lr5l_h16hev;ar 7 7 2;ar 7 7 2;str-q 3 7 0;ar 7 7 2;str-q 4 7 0;b .Lr5l_ret;l .Lr5l_h8st;cbz 12 .Lr5l_h8hev;cbz 10 .Lr5l_h8in;r2 4244635648 1 7;l .Lr5l_h8in;ar 7 7 2;r2 4244635648 2 7;ar 7 7 2;r2 4244635648 3 7;ar 7 7 2;r2 4244635648 4 7;ar 7 7 2;r2 4244635648 5 7;cbz 10 .Lr5l_ret;ar 7 7 2;r2 4244635648 6 7;b .Lr5l_ret;l .Lr5l_h8hev;ar 7 7 2;ar 7 7 2;r2 4244635648 3 7;ar 7 7 2;r2 4244635648 4 7;b .Lr5l_ret;l .Lr5l_v;ub 11 4 3 63;l .Lr5l_vlp;si 7 1 4;r2 4248829952 0 7;ar 7 7 2;r2 4248829952 1 7;ar 7 7 2;r2 4248829952 2 7;ar 7 7 2;r2 4248829952 3 7;ar 7 7 2;r2 4248829952 4 7;ar 7 7 2;r2 4248829952 5 7;ar 7 7 2;r2 4248829952 6 7;ar 7 7 2",
        _Th3
    ),
    _Th5 = xa_sba_s("r2 4248829952 7 7", _Th4),
    _Th6 = xa_r5a_lpf_tr8x8(_Th5),
    _Th7 = xa_r5a_lpf_core(".Lr5l_v", ".Lr5l_vnxt", true, _Th6),
    _Th8 = xa_r5a_lpf_tr8x8(_Th7),
    _Th9 = xa_sba_s("mr 7 1;cbz 12 .Lr5l_vhev;cbz 10 .Lr5l_vin", _Th8),
    _Th10 = xa_r5a_lpf_vst_loop(0, 2, _Th9),
    _Th11 = xa_sba_s("b .Lr5l_vnxt;l .Lr5l_vin", _Th10),
    _Th12 = xa_r5a_lpf_vst_loop(0, 1, _Th11),
    _Th13 = xa_sba_s("b .Lr5l_vnxt;l .Lr5l_vhev", _Th12),
    _Th14 = xa_r5a_lpf_vst_loop(0, 0, _Th13),
    _Th15 = xa_sba_s(
        "l .Lr5l_vnxt;si 11 11 1;cbz 11 .Lr5l_ret;ub 14 2 61 60;ar 1 1 14;b .Lr5l_vlp;l .Lr5l_ret;mr 0 4;sx 31 28 224;ret;l .Lr5l_ext;ci 15 1;bc eq .Lr5a_vp8_res;ci 15 9;bc eq .Lr5a_vp8_p0;ci 15 11;bc eq .Lr5a_vp8_lpfp;mz 0 0 0;b .Lr5l_exit",
        _Th14
    ),
    _Th16 = xa_r5a_vp8_res_onto(_Th15),
    _Th17 = xa_r5a_vp8_p0_row_onto(_Th16),
    _Th18 = xa_r5a_vp8_lpf_plane_onto(_Th17),
    xa_sba_s("l .Lr5l_exit;sx 31 28 224;ret", _Th18)
end).

%% Load access width in bytes for simple GPR loads usable as gap-1 `x16 -> x17` middle ops, or 0.
% local
xa_be_a64_g1_load_sz(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldur-x' -> 8;
        AlCase_2 when AlCase_2 =:= 'ldr-w'; AlCase_2 =:= 'ldur-w'; AlCase_2 =:= 'ldrsw-x'; AlCase_2 =:= 'ldursw-x' -> 4;
        AlCase_3 when AlCase_3 =:= 'ldr-h'; AlCase_3 =:= 'ldur-h'; AlCase_3 =:= 'ldrsh-x'; AlCase_3 =:= 'ldursh-x' -> 2;
        AlCase_4 when AlCase_4 =:= 'ldr-b'; AlCase_4 =:= 'ldur-b'; AlCase_4 =:= 'ldrsb-x'; AlCase_4 =:= 'ldursb-x' -> 1;
        _ -> 0
    end.

%% True when `ins` is a safe middle op writing `x16` that can be retargeted to `x17` and hoisted across `(str/stur 16 B o0)`.
% local
xa_be_a64_g1_x16_mid_ok_p(Ins, B, O0) ->
    Op = al_car(Ins),
    case (not (al_nth(1, Ins) =:= 16)) of
        true -> nil;
        false ->
            Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
            Use = (Ud band 536870911),
            case (not ((Use band 131072) =:= 0)) of
                true -> nil;
                false ->
                    Lsz = xa_be_a64_g1_load_sz(Op),
                    case (Lsz > 0) of
                        true -> Lb = al_nth(2, Ins),
                        Lo = al_nth(3, Ins),
                        (((Lb =:= 29) andalso (B =:= 28)) orelse
                            ((Lb =:= 28) andalso (B =:= 29)) orelse
                            ((Lb =:= B) andalso ((al_wrap((Lo + Lsz)) =< O0) orelse (al_wrap((O0 + 8)) =< Lo))));
                        false -> case al_truthy(case Op of
                            AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= movn; AlCase_1 =:= 'mov-rr'; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'add-r'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= 'and-r'; AlCase_1 =:= 'bic-r'; AlCase_1 =:= 'orr-r'; AlCase_1 =:= 'eor-r'; AlCase_1 =:= 'orn-r'; AlCase_1 =:= 'and-bm'; AlCase_1 =:= 'and-bm0'; AlCase_1 =:= 'orr-bm'; AlCase_1 =:= 'orr-bm0'; AlCase_1 =:= 'eor-bm'; AlCase_1 =:= 'eor-bm0'; AlCase_1 =:= ubfm; AlCase_1 =:= sbfm; AlCase_1 =:= 'neg-r'; AlCase_1 =:= 'mvn-r'; AlCase_1 =:= mul; AlCase_1 =:= madd; AlCase_1 =:= msub; AlCase_1 =:= lslv; AlCase_1 =:= lsrv; AlCase_1 =:= asrv; AlCase_1 =:= 'ror-i32'; AlCase_1 =:= 'ror-i64'; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add'; AlCase_1 =:= 'adr-ldr-x' -> true;
                            _ -> nil
                        end) of
                            true -> true;
                            false -> nil
                        end
                    end
            end
    end.

%% Pair `(str/stur r0 B o0); mid; (str/stur r2 B o2)` via either gap-1 `x16 -> x17` rename or pure-op hoist, or nil.
xa_be_a64_pair_gap1_store(Xs, X17Ok) ->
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
                (not al_truthy(al_nth(1, M0))) andalso
                (not al_truthy(al_nth(1, M2))) andalso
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
                    OkAlign = case (al_truthy(Fwd) orelse al_truthy(Rev)) of true -> ((Lo band 7) =:= 0); false -> nil end,
                    Q = case al_truthy(OkAlign) of
                        true -> al_div(Lo, 8);
                        false -> 999
                    end,
                    OkBase = case al_truthy(OkAlign) of
                        true ->
                            ((Q >= -64) andalso
                                (Q =< 63) andalso
                                (not (B =:= 16)) andalso
                                (not (B =:= 17)) andalso
                                ((not (B =:= 28)) orelse (Lo >= 232)) andalso
                                (not ((B =:= 29) andalso (Lo >= -16) andalso (Lo =< 8))));
                        false -> nil
                    end,
                    case (not al_truthy(OkBase)) of
                        true -> nil;
                        false -> case ((R0 =:= 16) andalso
                            (R2 =:= 16) andalso
                            al_truthy(xa_be_a64_g1_x16_mid_ok_p(I1, B, O0)) andalso
                            ((al_truthy(X17Ok) andalso al_truthy(xa_be_a64_peep_gpr_dead_in_p(Tail, 17, 24))) orelse
                                ((is_list(Tail) andalso Tail =/= []) andalso
                                    al_truthy(xa_be_a64_peep_gpr_dead_in_p(Tail, 17, 24)))) andalso
                            al_truthy(xa_be_a64_peep_gpr_dead_in_p(Tail, 16, 24))) of
                            true -> I1n = [al_car(I1) | al_cons(17, al_cdr(al_cdr(I1)))],
                            Rlo = case al_truthy(Fwd) of
                                true -> 16;
                                false -> 17
                            end,
                            Rhi = case al_truthy(Fwd) of
                                true -> 17;
                                false -> 16
                            end,
                            [Tail | [I1n, ['stp-off', Rlo, Rhi, B, Q]]];
                            false -> case ((not (R0 =:= R2)) andalso
                                (R2 < 29) andalso
                                (not (R2 =:= B)) andalso
                                (al_nth(1, I1) =:= R2) andalso
                                (al_truthy(xa_be_a64_peep_pure_reg_mid_p(I1)) orelse
                                    al_truthy(begin
                                        Lsz = xa_be_a64_g1_load_sz(al_car(I1)),
                                        case (Lsz > 0) of
                                            true ->
                                                begin
                                                    Lb = al_nth(2, I1),
                                                    Lo1 = al_nth(3, I1),
                                                    (((Lb =:= 29) andalso (B =:= 28)) orelse
                                                        ((Lb =:= 28) andalso (B =:= 29)) orelse
                                                        ((Lb =:= B) andalso ((al_wrap((Lo1 + Lsz)) =< O0) orelse (al_wrap((O0 + 8)) =< Lo1))))
                                                end;
                                            false -> nil
                                        end
                                    end))) of
                                true -> Rlo_1 = case al_truthy(Fwd) of
                                    true -> R0;
                                    false -> R2
                                end,
                                Rhi_1 = case al_truthy(Fwd) of
                                    true -> R2;
                                    false -> R0
                                end,
                                [Tail | [I1, ['stp-off', Rlo_1, Rhi_1, B, Q]]];
                                false -> case ((B =:= 29) andalso
                                    (al_car(I1) =:= 'ldp-off') andalso
                                    (al_nth(3, I1) =:= 29) andalso
                                    al_truthy(begin
                                        Ra = al_nth(1, I1),
                                        Rb = al_nth(2, I1),
                                        Lo1_1 = al_wrap((al_nth(4, I1) * 8)),
                                        ((not (Ra =:= 29)) andalso
                                            (not (Rb =:= 29)) andalso
                                            (not (Ra =:= R2)) andalso
                                            (not (Rb =:= R2)) andalso
                                            ((al_wrap((Lo1_1 + 16)) =< Lo) orelse (al_wrap((Lo + 16)) =< Lo1_1)))
                                    end)) of
                                    true -> Rlo_2 = case al_truthy(Fwd) of
                                        true -> R0;
                                        false -> R2
                                    end,
                                    Rhi_2 = case al_truthy(Fwd) of
                                        true -> R2;
                                        false -> R0
                                    end,
                                    [Tail | [['stp-off', Rlo_2, Rhi_2, 29, Q], I1]];
                                    false -> nil
                                end
                            end
                        end
                    end
            end
    end.

%% Adjacent + safe-slot gap-1 `ldp`/`stp` pairing pass run after `post-peep` to fuse newly exposed `xzr`, spill-reload, and CSE-cleared pairs.
% local
xa_be_a64_pp_re_pair_loop(Xs, FpOnly, SafeMin, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Xs)) of
            true -> lists:reverse(al_cons(al_car(Xs), Acc));
            false -> I0 = al_car(Xs),
            I1 = al_car(al_cdr(Xs)),
            M0 = case al_truthy(FpOnly) of
                true -> xa_be_a64_peep_mem_info(I0);
                false -> nil
            end,
            P = case (al_truthy(FpOnly) andalso ((M0 =:= nil orelse M0 =:= []) orelse (not (al_nth(3, M0) =:= 29)))) of
                true -> nil;
                false -> xa_be_a64_peep_try_pair_ldst(I0, I1)
            end,
            case (not (P =:= nil orelse P =:= [])) of
                true -> xa_be_a64_pp_re_pair_loop(al_cdr(al_cdr(Xs)), FpOnly, SafeMin, al_cons(P, Acc));
                false ->
                    G1 = case al_null(al_cdr(al_cdr(Xs))) of
                        true -> nil;
                        false ->
                            case case al_truthy(FpOnly) of
                                true -> nil;
                                false -> xa_be_a64_pp_gap1_safe(Xs, SafeMin)
                            end of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xa_be_a64_pp_gap1_load(Xs, FpOnly, SafeMin)
                            end
                    end,
                    case (not (G1 =:= nil orelse G1 =:= [])) of
                        true -> xa_be_a64_pp_re_pair_loop(al_car(G1), FpOnly, SafeMin, xa_rev_prepend(al_cdr(G1), Acc));
                        false -> xa_be_a64_pp_re_pair_loop(al_cdr(Xs), FpOnly, SafeMin, al_cons(I0, Acc))
                    end
            end
        end
    end.

%% Safe gap-1 store pairing after `post-peep`: either middle op loads a private `[x29, safe-min..-16]` slot while
%% storing to heap `b != 29`, OR stores target private `[x29, safe-min..-16]` slots while middle op loads heap `lb < 29`.
% local
xa_be_a64_pp_gap1_safe(Xs, SafeMin) ->
    I0 = al_nth(0, Xs),
    I1 = al_nth(1, Xs),
    I2 = al_nth(2, Xs),
    Tail = al_cdr(al_cdr(al_cdr(Xs))),
    M0 = xa_be_a64_peep_mem_info(I0),
    M2 = xa_be_a64_peep_mem_info(I2),
    Lsz = xa_be_a64_g1_load_sz(al_car(I1)),
    case (not ((not (M0 =:= nil orelse M0 =:= [])) andalso
        (not (M2 =:= nil orelse M2 =:= [])) andalso
        (Lsz > 0) andalso
        (al_nth(0, M0) =:= x) andalso
        (al_nth(0, M2) =:= x) andalso
        (not al_truthy(al_nth(1, M0))) andalso
        (not al_truthy(al_nth(1, M2))) andalso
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
            OkAlign = case (al_truthy(Fwd) orelse al_truthy(Rev)) of true -> ((Lo band 7) =:= 0); false -> nil end,
            Q = case al_truthy(OkAlign) of
                true -> al_div(Lo, 8);
                false -> 999
            end,
            Lb = al_nth(2, I1),
            Lo1 = al_nth(3, I1),
            DisjA = ((B < 29) andalso
                (Lb =:= 29) andalso
                (Lo1 >= SafeMin) andalso
                (Lo1 < -8) andalso
                ((not (B =:= 28)) orelse (Lo >= 232))),
            DisjB = ((B =:= 29) andalso
                (Lo >= SafeMin) andalso
                (Lo < -16) andalso
                (Lb < 29) andalso
                (not (Lb =:= 16)) andalso
                (not (Lb =:= 17))),
            OkBase = case al_truthy(OkAlign) of
                true ->
                    case (Q >= -64) of
                        true ->
                            case (Q =< 63) of
                                true ->
                                    case (not (B =:= 16)) of
                                        true ->
                                            case (not (B =:= 17)) of
                                                true ->
                                                    case DisjA of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> DisjB end;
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
            case (not al_truthy(OkBase)) of
                true -> nil;
                false -> case ((R0 =:= 16) andalso
                    (R2 =:= 16) andalso
                    (al_nth(1, I1) =:= 16) andalso
                    (not (Lb =:= 17)) andalso
                    (is_list(Tail) andalso Tail =/= []) andalso
                    al_truthy(xa_be_a64_peep_gpr_dead_in_p(Tail, 17, 24)) andalso
                    al_truthy(xa_be_a64_peep_gpr_dead_in_p(Tail, 16, 24))) of
                    true -> I1n = [al_car(I1) | al_cons(17, al_cdr(al_cdr(I1)))],
                    Rlo = case al_truthy(Fwd) of
                        true -> 16;
                        false -> 17
                    end,
                    Rhi = case al_truthy(Fwd) of
                        true -> 17;
                        false -> 16
                    end,
                    [Tail | [I1n, ['stp-off', Rlo, Rhi, B, Q]]];
                    false -> case ((not (R0 =:= R2)) andalso (R2 < 29) andalso (not (R2 =:= B)) andalso (al_nth(1, I1) =:= R2)) of
                        true -> Rlo_1 = case al_truthy(Fwd) of
                            true -> R0;
                            false -> R2
                        end,
                        Rhi_1 = case al_truthy(Fwd) of
                            true -> R2;
                            false -> R0
                        end,
                        [Tail | [I1, ['stp-off', Rlo_1, Rhi_1, B, Q]]];
                        false -> nil
                    end
                end
            end
    end.

%% Run lightweight adjacent + safe-slot gap-1 `ldp`/`stp` pairing after `post-peep` rules.
xa_be_a64_pp_re_pair(Xs, FpOnly, SafeMin) ->
    xa_be_a64_pp_re_pair_loop(Xs, FpOnly, SafeMin, nil).

%% True when opcode `op` is a pure single-GPR-def whose operand 1 can be retargeted to an immediately following `mov-rr`.
% local
xa_be_a64_pp_retgt_ok_op_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= movn; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'add-r'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= 'add-r-lsl'; AlCase_1 =:= 'add-r-lsr'; AlCase_1 =:= 'add-r-asr'; AlCase_1 =:= 'sub-r-lsl'; AlCase_1 =:= 'sub-r-lsr'; AlCase_1 =:= 'sub-r-asr'; AlCase_1 =:= 'and-r'; AlCase_1 =:= 'bic-r'; AlCase_1 =:= 'orr-r'; AlCase_1 =:= 'eor-r'; AlCase_1 =:= 'orn-r'; AlCase_1 =:= 'and-r-lsl'; AlCase_1 =:= 'and-r-lsr'; AlCase_1 =:= 'and-r-asr'; AlCase_1 =:= 'orr-r-lsl'; AlCase_1 =:= 'orr-r-lsr'; AlCase_1 =:= 'orr-r-asr'; AlCase_1 =:= 'eor-r-lsl'; AlCase_1 =:= 'eor-r-lsr'; AlCase_1 =:= 'eor-r-asr'; AlCase_1 =:= mul; AlCase_1 =:= smulh; AlCase_1 =:= umulh; AlCase_1 =:= sdiv; AlCase_1 =:= udiv; AlCase_1 =:= udiv32; AlCase_1 =:= madd; AlCase_1 =:= msub; AlCase_1 =:= 'and-bm'; AlCase_1 =:= 'and-bm0'; AlCase_1 =:= 'orr-bm'; AlCase_1 =:= 'orr-bm0'; AlCase_1 =:= 'eor-bm'; AlCase_1 =:= 'eor-bm0'; AlCase_1 =:= lslv; AlCase_1 =:= lsrv; AlCase_1 =:= asrv; AlCase_1 =:= rorv; AlCase_1 =:= rorv32; AlCase_1 =:= 'ror-i32'; AlCase_1 =:= 'ror-i64'; AlCase_1 =:= ubfm; AlCase_1 =:= sbfm; AlCase_1 =:= rbit; AlCase_1 =:= clz; AlCase_1 =:= rev; AlCase_1 =:= rev32; AlCase_1 =:= 'neg-r'; AlCase_1 =:= 'mvn-r'; AlCase_1 =:= cset; AlCase_1 =:= csel; AlCase_1 =:= csinc; AlCase_1 =:= csinv; AlCase_1 =:= csneg; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add'; AlCase_1 =:= 'fmov-xd'; AlCase_1 =:= 'fmov-xs'; AlCase_1 =:= 'fcvtzs-xd'; AlCase_1 =:= 'v-umov-b'; AlCase_1 =:= 'v-umov-h'; AlCase_1 =:= 'v-umov-s'; AlCase_1 =:= 'v-umov-d'; AlCase_1 =:= 'v-smov-b'; AlCase_1 =:= 'v-smov-h'; AlCase_1 =:= 'v-smov-s'; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'ldr-rw'; AlCase_1 =:= 'ldrsw-rx'; AlCase_1 =:= 'ldr-rh'; AlCase_1 =:= 'ldrsh-rx'; AlCase_1 =:= 'ldr-rb'; AlCase_1 =:= 'ldrsb-rx' -> true;
        _ -> nil
    end.

%% Fold `(orr-bm/orr-bm0 r 31 immr imms)` + `(and-r/orr-r/eor-r/tst-r ...)` using `r` into 1-insn `*-bm`/`*-bm0`.
% local
xa_be_a64_pp_fold_bm(Ins, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    Op = al_car(Ins),
    R = al_nth(1, Ins),
    Immr = al_nth(3, Ins),
    Imms = al_nth(4, Ins),
    Bm0 = (Op =:= 'orr-bm0'),
    Op1 = al_car(I1),
    case (((Op1 =:= 'and-r') orelse (Op1 =:= 'orr-r') orelse (Op1 =:= 'eor-r')) andalso
        (al_nth(1, I1) < 31) andalso
        (al_nth(2, I1) < 31) andalso
        (al_nth(3, I1) < 31)) of
        true -> D = al_nth(1, I1),
        A = al_nth(2, I1),
        B = al_nth(3, I1),
        Other = case ((B =:= R) andalso (not (A =:= R))) of
            true -> A;
            false -> case ((A =:= R) andalso (not (B =:= R))) of
                true -> B;
                false -> -1
            end
        end,
        case ((Other >= 0) andalso
            ((D =:= R) orelse
                al_truthy(xa_be_a64_pp_dead_after_p(R, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32)))) of
            true ->
                Nop = case Op1 of
                    'and-r' -> case al_truthy(Bm0) of
                        true -> 'and-bm0';
                        false -> 'and-bm'
                    end;
                    'orr-r' -> case al_truthy(Bm0) of
                        true -> 'orr-bm0';
                        false -> 'orr-bm'
                    end;
                    _ -> case al_truthy(Bm0) of
                        true -> 'eor-bm0';
                        false -> 'eor-bm'
                    end
                end,
                al_cons([Nop, D, Other, Immr, Imms], Tail);
            false -> nil
        end;
        false -> case ((Op1 =:= 'tst-r') andalso (al_nth(1, I1) < 31) andalso (al_nth(2, I1) < 31)) of
            true -> A_1 = al_nth(1, I1),
            B_1 = al_nth(2, I1),
            Other_1 = case ((B_1 =:= R) andalso (not (A_1 =:= R))) of
                true -> A_1;
                false -> case ((A_1 =:= R) andalso (not (B_1 =:= R))) of
                    true -> B_1;
                    false -> -1
                end
            end,
            case ((Other_1 >= 0) andalso
                al_truthy(xa_be_a64_pp_dead_after_p(R, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32))) of
                true ->
                    al_cons([
    case al_truthy(Bm0) of
        true -> 'tst-bm0';
        false -> 'tst-bm'
    end,
    Other_1,
    Immr,
    Imms
], Tail);
                false -> nil
            end;
            false -> nil
        end
    end.

%% Fold CFG-dead `ubfm`/`sbfm` shift + ALU/cmp/tst/`and-bm`/`sbfm` or 3-insn `lsr+lsl+orr` -> `ror-i64`.
% local
xa_be_a64_pp_fold_shift(Ins, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    D = al_nth(1, Ins),
    Rn = al_nth(2, Ins),
    Op1 = al_car(I1),
    Sk = xa_be_a64_peep_shift_kind(Ins),
    case ((Sk =:= nil orelse Sk =:= []) orelse (not (Rn < 31)) orelse (not (D < 31))) of
        true -> nil;
        false -> case ((al_car(Ins) =:= ubfm) andalso
            (Op1 =:= ubfm) andalso
            (is_list(Tail) andalso Tail =/= []) andalso
            (al_car(al_car(Tail)) =:= 'orr-r') andalso
            (al_nth(2, I1) =:= Rn) andalso
            (not (D =:= Rn)) andalso
            (not (al_nth(1, I1) =:= Rn)) andalso
            (not (D =:= al_nth(1, I1)))) of
            true -> T2 = al_nth(1, I1),
            I2 = al_car(Tail),
            Tail2 = al_cdr(Tail),
            Dst = al_nth(1, I2),
            A = al_nth(2, I2),
            B = al_nth(3, I2),
            S = case ((al_nth(4, Ins) =:= 63) andalso
                (al_nth(3, Ins) > 0) andalso
                (al_nth(3, I1) =:= al_nth(3, Ins)) andalso
                (al_nth(4, I1) =:= al_wrap((al_nth(3, Ins) - 1)))) of
                true -> al_nth(3, Ins);
                false -> case ((al_nth(4, I1) =:= 63) andalso
                    (al_nth(3, I1) > 0) andalso
                    (al_nth(3, Ins) =:= al_nth(3, I1)) andalso
                    (al_nth(4, Ins) =:= al_wrap((al_nth(3, I1) - 1)))) of
                    true -> al_nth(3, I1);
                    false -> 0
                end
            end,
            case ((S > 0) andalso
                (Dst < 31) andalso
                (((A =:= D) andalso (B =:= T2)) orelse ((A =:= T2) andalso (B =:= D))) andalso
                ((Dst =:= D) orelse
                    al_truthy(xa_be_a64_pp_dead_after_p(D, Tail2, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32))) andalso
                ((Dst =:= T2) orelse
                    al_truthy(xa_be_a64_pp_dead_after_p(T2, Tail2, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32)))) of
                true -> al_cons(['ror-i64', Dst, Rn, S], Tail2);
                false -> nil
            end;
            false -> case (((al_car(Sk) =:= lsr) orelse (al_car(Sk) =:= asr)) andalso
                (Op1 =:= 'and-bm') andalso
                (al_nth(2, I1) =:= D) andalso
                (al_nth(3, I1) =:= 0) andalso
                (al_wrap((al_cdr(Sk) + al_nth(4, I1))) =< 63) andalso
                (al_nth(1, I1) < 31) andalso
                ((al_nth(1, I1) =:= D) orelse
                    al_truthy(xa_be_a64_pp_dead_after_p(D, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32)))) of
                true -> al_cons([ubfm, al_nth(1, I1), Rn, al_cdr(Sk), al_wrap((al_cdr(Sk) + al_nth(4, I1)))], Tail);
                false -> case ((al_car(Sk) =:= asr) andalso
                    (Op1 =:= sbfm) andalso
                    (al_nth(2, I1) =:= D) andalso
                    (al_nth(3, I1) =:= 0) andalso
                    (al_wrap((al_cdr(Sk) + al_nth(4, I1))) =< 63) andalso
                    (al_nth(1, I1) < 31) andalso
                    ((al_nth(1, I1) =:= D) orelse
                        al_truthy(xa_be_a64_pp_dead_after_p(D, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32)))) of
                    true -> al_cons([sbfm, al_nth(1, I1), Rn, al_cdr(Sk), al_wrap((al_cdr(Sk) + al_nth(4, I1)))], Tail);
                    false -> case ((Op1 =:= 'cmp-r') andalso
                        (al_nth(2, I1) =:= D) andalso
                        (not (al_nth(1, I1) =:= D)) andalso
                        (al_nth(1, I1) < 31) andalso
                        al_truthy(xa_be_a64_pp_dead_after_p(D, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32))) of
                        true -> al_cons([
    case al_car(Sk) of
        lsl -> 'cmp-r-lsl';
        lsr -> 'cmp-r-lsr';
        _ -> 'cmp-r-asr'
    end,
    al_nth(1, I1),
    Rn,
    al_cdr(Sk)
], Tail);
                        false -> case ((Op1 =:= 'tst-r') andalso
                            al_truthy(xa_be_a64_pp_dead_after_p(D, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32))) of
                            true -> A_1 = al_nth(1, I1),
                            B_1 = al_nth(2, I1),
                            Top = case al_car(Sk) of
                                lsl -> 'tst-r-lsl';
                                lsr -> 'tst-r-lsr';
                                _ -> 'tst-r-asr'
                            end,
                            case ((B_1 =:= D) andalso (not (A_1 =:= D)) andalso (A_1 < 31)) of
                                true -> al_cons([Top, A_1, Rn, al_cdr(Sk)], Tail);
                                false -> case ((A_1 =:= D) andalso (not (B_1 =:= D)) andalso (B_1 < 31)) of
                                    true -> al_cons([Top, B_1, Rn, al_cdr(Sk)], Tail);
                                    false -> nil
                                end
                            end;
                            false -> Mop = xa_be_a64_peep_sh_op(Op1, al_car(Sk)),
                            case ((Mop =:= nil orelse Mop =:= []) orelse
                                (not (al_nth(1, I1) < 31)) orelse
                                (not ((al_nth(1, I1) =:= D) orelse
                                    al_truthy(xa_be_a64_pp_dead_after_p(D, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32))))) of
                                true -> nil;
                                false ->
                                    Dst_1 = al_nth(1, I1),
                                    A_2 = al_nth(2, I1),
                                    B_2 = al_nth(3, I1),
                                    case ((B_2 =:= D) andalso (not (A_2 =:= D)) andalso (A_2 < 31)) of
                                        true -> al_cons([Mop, Dst_1, A_2, Rn, al_cdr(Sk)], Tail);
                                        false -> case ((not (Op1 =:= 'sub-r')) andalso (A_2 =:= D) andalso (not (B_2 =:= D)) andalso (B_2 < 31)) of
                                            true -> al_cons([Mop, Dst_1, B_2, Rn, al_cdr(Sk)], Tail);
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

%% True when `ins` is a pure non-flag-touching op safe to cross for `cset r cc; <1..3 ops>; cmp-i r 0; csel`.
% local
xa_be_a64_pp_noflag_mid_p(Ins, R) ->
    Op = al_car(Ins),
    case al_truthy(case Op of
        AlCase_1 when AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'ldr-s'; AlCase_1 =:= 'ldur-s'; AlCase_1 =:= 'ldr-q'; AlCase_1 =:= 'ldur-q'; AlCase_1 =:= movz; AlCase_1 =:= movn; AlCase_1 =:= movk; AlCase_1 =:= 'mov-rr'; AlCase_1 =:= 'orr-bm'; AlCase_1 =:= 'orr-bm0'; AlCase_1 =:= 'and-bm'; AlCase_1 =:= 'and-bm0'; AlCase_1 =:= 'eor-bm'; AlCase_1 =:= 'eor-bm0'; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'add-r'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= ubfm; AlCase_1 =:= sbfm; AlCase_1 =:= 'neg-r'; AlCase_1 =:= 'mvn-r' -> true;
        _ -> nil
    end) of
        true ->
            begin
                Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
                Rb = al_wrap((1 bsl (R band 63))),
                (((Ud band Rb) =:= 0) andalso
                    (((Ud bsr 29) band Rb) =:= 0) andalso
                    (not ((Op =:= movk) andalso (al_nth(1, Ins) =:= R))))
            end;
        false -> nil
    end.

%% Scan across 1..3 flag-preserving ops after `(cset r cc)` for `(cmp-i r 0); (csel dst a b ne/eq)`, returning `(out-xs . tail)` or nil.
% local
% -spec xa_be_a64_pp_fold_cset_gap(any(), any(), any(), any(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_be_a64_pp_fold_cset_gap(R, Cc, Xs, Mids, Rem, LblM, LinM, FlagM, CallUseM, SingleRetP, RawMvP) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> nil;
        false ->
            I0 = al_car(Xs),
            I1 = al_car(al_cdr(Xs)),
            Tail = al_cdr(al_cdr(Xs)),
            case ((is_list(Mids) andalso Mids =/= []) andalso
                (al_car(I0) =:= 'cmp-i') andalso
                (al_nth(1, I0) =:= R) andalso
                (al_nth(2, I0) =:= 0) andalso
                (al_car(I1) =:= csel) andalso
                (not (al_nth(2, I1) =:= R)) andalso
                (not (al_nth(3, I1) =:= R)) andalso
                ((al_nth(4, I1) =:= "ne") orelse (al_nth(4, I1) =:= "eq") orelse (al_nth(4, I1) =:= "e")) andalso
                ((al_nth(1, I1) =:= R) orelse
                    al_truthy(xa_be_a64_pp_dead_after_p(R, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32))) andalso
                (not (FlagM =:= nil orelse FlagM =:= [])) andalso
                al_truthy(xa_be_a64_peep_flags_dead_next_p(Tail, FlagM, 16))) of
                true -> Eff = case (al_nth(4, I1) =:= "ne") of
                    true -> Cc;
                    false -> xa_be_a64_invert_cc(Cc)
                end,
                al_cons(xa_append_fast(lists:reverse(Mids), [[csel, al_nth(1, I1), al_nth(2, I1), al_nth(3, I1), Eff]]), Tail);
                false -> case ((Rem > 0) andalso al_truthy(xa_be_a64_pp_noflag_mid_p(I0, R))) of
                    true -> xa_be_a64_pp_fold_cset_gap(
                        R,
                        Cc,
                        al_cdr(Xs),
                        al_cons(I0, Mids),
                        al_wrap((Rem - 1)),
                        LblM,
                        LinM,
                        FlagM,
                        CallUseM,
                        SingleRetP,
                        RawMvP
                    );
                    false -> nil
                end
            end
    end.

%% Public entry to `xa-be-a64-pp-fold-shift` for gap-1 shift fusion in `xa_be_a64_media_leaf.aln`.
xa_be_a64_pp_fold_shift_pub(Ins, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    xa_be_a64_pp_fold_shift(Ins, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP).

%% Fold `(mov-rr r s)` into immediately following register-offset load/store `(ldr/str-r* rt rn rm sbit)`.
% local
xa_be_a64_pp_fold_mov_ldrx(R, S, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    xa_be_a64_pp_fold_mov_memrx(R, S, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP).

%% CFG-liveness post-peephole extension: bitmask fold, shift-ALU/ubfx/sbfx/ror, mul->madd/msub, tst->tbz/tbnz, mov retarget/ldrx.
xa_be_a64_pp_ext_rule(Ins, R1, LblM, LinM, FlagM, CallUseM, SingleRetP, RawMvP) ->
    case (R1 =:= nil orelse R1 =:= []) of
        true -> nil;
        false ->
            Op = al_car(Ins),
            I1 = al_car(R1),
            Tail = al_cdr(R1),
            case (((Op =:= 'orr-bm') orelse (Op =:= 'orr-bm0')) andalso
                (al_nth(2, Ins) =:= 31) andalso
                (al_nth(1, Ins) < 31) andalso
                (not al_null(xa_be_a64_pp_fold_bm(Ins, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP)))) of
                true -> xa_be_a64_pp_fold_bm(Ins, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP);
                false -> case (((Op =:= ubfm) orelse (Op =:= sbfm)) andalso
                    (not al_null(xa_be_a64_pp_fold_shift(Ins, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP)))) of
                    true -> xa_be_a64_pp_fold_shift(Ins, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP);
                    false -> case ((Op =:= mul) andalso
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
                            )))) of
                        true -> D = al_nth(1, Ins),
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
                        end;
                        false -> case ((Op =:= 'tst-bm') andalso
                            (al_nth(3, Ins) =:= 0) andalso
                            (al_nth(1, Ins) < 31) andalso
                            (al_car(I1) =:= bcond) andalso
                            ((al_nth(1, I1) =:= "eq") orelse (al_nth(1, I1) =:= "e") orelse (al_nth(1, I1) =:= "ne")) andalso
                            (not (FlagM =:= nil orelse FlagM =:= [])) andalso
                            al_truthy(xa_be_a64_peep_flags_dead_both_p(Tail, al_nth(2, I1), FlagM))) of
                            true -> Bit = (al_wrap((64 - al_nth(2, Ins))) band 63),
                            al_cons([
    case (al_nth(1, I1) =:= "ne") of
        true -> tbnz;
        false -> tbz
    end,
    al_nth(1, Ins),
    Bit,
    al_nth(2, I1)
], Tail);
                            false -> case ((al_car(I1) =:= 'mov-rr') andalso
                                al_truthy(xa_be_a64_pp_retgt_ok_op_p(Op)) andalso
                                (al_nth(1, Ins) < 29) andalso
                                (al_nth(1, I1) < 29) andalso
                                (al_nth(2, I1) =:= al_nth(1, Ins)) andalso
                                (not (al_nth(1, I1) =:= al_nth(1, Ins))) andalso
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
                                true -> al_cons([Op | al_cons(al_nth(1, I1), al_cdr(al_cdr(Ins)))], Tail);
                                false -> case ((Op =:= 'mov-rr') andalso
                                    (al_nth(1, Ins) < 29) andalso
                                    (al_nth(2, Ins) < 29) andalso
                                    (not (al_nth(1, Ins) =:= al_nth(2, Ins))) andalso
                                    (not al_null(xa_be_a64_pp_fold_mov_ldrx(
                                        al_nth(1, Ins),
                                        al_nth(2, Ins),
                                        I1,
                                        Tail,
                                        LblM,
                                        LinM,
                                        CallUseM,
                                        SingleRetP,
                                        RawMvP
                                    )))) of
                                    true -> xa_be_a64_pp_fold_mov_ldrx(
                                        al_nth(1, Ins),
                                        al_nth(2, Ins),
                                        I1,
                                        Tail,
                                        LblM,
                                        LinM,
                                        CallUseM,
                                        SingleRetP,
                                        RawMvP
                                    );
                                    false -> xa_be_a64_pp_ext_rule_w2(Ins, I1, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Try non-adjacent `cset r cc; <1..3 non-flag ops>; cmp-i r 0; csel` fold, returning `(out-xs . tail)` or nil.
xa_be_a64_pp_try_cset_gap(Ins, R1, LblM, LinM, FlagM, CallUseM, SingleRetP, RawMvP) ->
    case ((al_car(Ins) =:= cset) andalso
        (al_nth(1, Ins) < 29) andalso
        (xa_be_a64_cc_code(al_nth(2, Ins)) < 14)) of
        true ->
            xa_be_a64_pp_fold_cset_gap(
                al_nth(1, Ins),
                al_nth(2, Ins),
                R1,
                nil,
                3,
                LblM,
                LinM,
                FlagM,
                CallUseM,
                SingleRetP,
                RawMvP
            );
        false -> nil
    end.

%% Remove every entry `(k -> expr)` in `vm` where `k` or `expr`'s source reg is overwritten by bitmask `dm`.
% local
xa_be_a64_vcse_kill(Ks, Dm, Vm) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Vm;
        false ->
            K = al_car(Ks),
            E = maps:get(K, Vm, nil),
            Hit = case (not ((Dm band al_wrap((1 bsl (K band 63)))) =:= 0)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (is_list(E) andalso E =/= []) of
                        true ->
                            begin
                                T0 = al_car(E),
                                (((T0 =:= 'add-i') orelse (T0 =:= 'sub-i') orelse (T0 =:= sbfm) orelse (T0 =:= ubfm)) andalso
                                    (not ((Dm band al_wrap((1 bsl (al_nth(1, E) band 63)))) =:= 0)))
                            end;
                        false -> nil
                    end
            end,
            xa_be_a64_vcse_kill(
                al_cdr(Ks),
                Dm,
                case al_truthy(Hit) of
                    true -> maps:remove(K, Vm);
                    false -> Vm
                end
            )
    end.

%% Extract trackable pure value-number expression `(tag ...)` for GPR def `ins`, or nil.
% local
xa_be_a64_vcse_expr(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i' -> case ((al_nth(1, Ins) < 29) andalso
            (al_nth(2, Ins) < 29) andalso
            (not (al_nth(1, Ins) =:= al_nth(2, Ins)))) of
            true -> [Op, al_nth(2, Ins), al_nth(3, Ins)];
            false -> nil
        end;
        AlCase_2 when AlCase_2 =:= movz; AlCase_2 =:= movn -> case (al_nth(1, Ins) < 29) of
            true -> [Op, al_nth(2, Ins), al_nth(3, Ins)];
            false -> nil
        end;
        AlCase_3 when AlCase_3 =:= 'orr-bm'; AlCase_3 =:= 'orr-bm0' -> case ((al_nth(1, Ins) < 29) andalso (al_nth(2, Ins) =:= 31)) of
            true -> [Op, al_nth(3, Ins), al_nth(4, Ins)];
            false -> nil
        end;
        AlCase_4 when AlCase_4 =:= sbfm; AlCase_4 =:= ubfm -> case ((al_nth(1, Ins) < 29) andalso
            (al_nth(2, Ins) < 29) andalso
            (not (al_nth(1, Ins) =:= al_nth(2, Ins)))) of
            true -> [Op, al_nth(2, Ins), al_nth(3, Ins), al_nth(4, Ins)];
            false -> nil
        end;
        _ -> nil
    end.

%% Fold `and-r`/`orr-r`/`eor-r`/`tst-r` when one operand is tracked in `vm` as an `orr-bm`/`orr-bm0` bitmask constant.
% local
xa_be_a64_vcse_bm_fold(Ins, Vm) ->
    Op = al_car(Ins),
    case (((Op =:= 'and-r') orelse (Op =:= 'orr-r') orelse (Op =:= 'eor-r')) andalso
        (al_nth(1, Ins) < 31) andalso
        (al_nth(2, Ins) < 31) andalso
        (al_nth(3, Ins) < 31)) of
        true -> D = al_nth(1, Ins),
        A = al_nth(2, Ins),
        B = al_nth(3, Ins),
        Eb = case maps:is_key(B, Vm) of
            true -> maps:get(B, Vm, nil);
            false -> nil
        end,
        Ea = case (((Eb =:= nil orelse Eb =:= []) orelse
                (not ((al_car(Eb) =:= 'orr-bm') orelse (al_car(Eb) =:= 'orr-bm0')))) andalso
            maps:is_key(A, Vm)) of
            true -> maps:get(A, Vm, nil);
            false -> nil
        end,
        UseB = ((is_list(Eb) andalso Eb =/= []) andalso
            ((al_car(Eb) =:= 'orr-bm') orelse (al_car(Eb) =:= 'orr-bm0')) andalso
            (not (A =:= B))),
        UseA = ((not al_truthy(UseB)) andalso
            (is_list(Ea) andalso Ea =/= []) andalso
            ((al_car(Ea) =:= 'orr-bm') orelse (al_car(Ea) =:= 'orr-bm0')) andalso
            (not (A =:= B))),
        case al_truthy(UseB) of
            true -> Bm0 = (al_car(Eb) =:= 'orr-bm0'),
            [
                case Op of
                    'and-r' -> case al_truthy(Bm0) of
                        true -> 'and-bm0';
                        false -> 'and-bm'
                    end;
                    'orr-r' -> case al_truthy(Bm0) of
                        true -> 'orr-bm0';
                        false -> 'orr-bm'
                    end;
                    _ -> case al_truthy(Bm0) of
                        true -> 'eor-bm0';
                        false -> 'eor-bm'
                    end
                end,
                D,
                A,
                al_nth(1, Eb),
                al_nth(2, Eb)
            ];
            false -> case al_truthy(UseA) of
                true -> Bm0_1 = (al_car(Ea) =:= 'orr-bm0'),
                [
                    case Op of
                        'and-r' -> case al_truthy(Bm0_1) of
                            true -> 'and-bm0';
                            false -> 'and-bm'
                        end;
                        'orr-r' -> case al_truthy(Bm0_1) of
                            true -> 'orr-bm0';
                            false -> 'orr-bm'
                        end;
                        _ -> case al_truthy(Bm0_1) of
                            true -> 'eor-bm0';
                            false -> 'eor-bm'
                        end
                    end,
                    D,
                    B,
                    al_nth(1, Ea),
                    al_nth(2, Ea)
                ];
                false -> nil
            end
        end;
        false -> case ((Op =:= 'tst-r') andalso (al_nth(1, Ins) < 31) andalso (al_nth(2, Ins) < 31)) of
            true -> A_1 = al_nth(1, Ins),
            B_1 = al_nth(2, Ins),
            Eb_1 = case maps:is_key(B_1, Vm) of
                true -> maps:get(B_1, Vm, nil);
                false -> nil
            end,
            Ea_1 = case (((Eb_1 =:= nil orelse Eb_1 =:= []) orelse
                    (not ((al_car(Eb_1) =:= 'orr-bm') orelse (al_car(Eb_1) =:= 'orr-bm0')))) andalso
                maps:is_key(A_1, Vm)) of
                true -> maps:get(A_1, Vm, nil);
                false -> nil
            end,
            case ((is_list(Eb_1) andalso Eb_1 =/= []) andalso
                ((al_car(Eb_1) =:= 'orr-bm') orelse (al_car(Eb_1) =:= 'orr-bm0')) andalso
                (not (A_1 =:= B_1))) of
                true -> [
                    case (al_car(Eb_1) =:= 'orr-bm0') of
                        true -> 'tst-bm0';
                        false -> 'tst-bm'
                    end,
                    A_1,
                    al_nth(1, Eb_1),
                    al_nth(2, Eb_1)
                ];
                false -> case ((is_list(Ea_1) andalso Ea_1 =/= []) andalso
                    ((al_car(Ea_1) =:= 'orr-bm') orelse (al_car(Ea_1) =:= 'orr-bm0')) andalso
                    (not (A_1 =:= B_1))) of
                    true -> [
                        case (al_car(Ea_1) =:= 'orr-bm0') of
                            true -> 'tst-bm0';
                            false -> 'tst-bm'
                        end,
                        B_1,
                        al_nth(1, Ea_1),
                        al_nth(2, Ea_1)
                    ];
                    false -> nil
                end
            end;
            false -> nil
        end
    end.

%% Intersect two available-expression maps (`'top` is the lattice identity element).
% local
xa_be_a64_acse_meet_keys(Ks, M1, M2, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            V = maps:get(K, M1, nil),
            xa_be_a64_acse_meet_keys(
                al_cdr(Ks),
                M1,
                M2,
                case (maps:is_key(K, M2) andalso (maps:get(K, M2, nil) =:= V)) of
                    true -> al_put(Acc, K, V);
                    false -> Acc
                end
            )
    end.

%% Lattice meet `m1 ^ m2` for forward available-expression dataflow.
% local
xa_be_a64_acse_meet(M1, M2) ->
    case (M1 =:= top) of
        true -> M2;
        false -> case (M2 =:= top) of
            true -> M1;
            false -> case ((al_len(M1) =:= 0) orelse (al_len(M2) =:= 0)) of
                true -> #{};
                false -> xa_be_a64_acse_meet_keys(maps:keys(M1), M1, M2, #{})
            end
        end
    end.

%% True when two available-expression maps have identical key/value bindings.
% local
xa_be_a64_acse_eq_keys(Ks, M1, M2) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false -> case (maps:is_key(al_car(Ks), M2) andalso
            (maps:get(al_car(Ks), M1, nil) =:= maps:get(al_car(Ks), M2, nil))) of
            true -> xa_be_a64_acse_eq_keys(al_cdr(Ks), M1, M2);
            false -> nil
        end
    end.

%% Compare two available-expression states (`'top` or map) for fixpoint convergence.
% local
xa_be_a64_acse_state_eq_p(A, B) ->
    case (A =:= B) of
        true -> true;
        false -> case ((A =:= top) orelse (B =:= top)) of
            true -> nil;
            false -> case (not (al_len(A) =:= al_len(B))) of
                true -> nil;
                false -> xa_be_a64_acse_eq_keys(maps:keys(A), A, B)
            end
        end
    end.

%% Split AArch64 IR list `xs` into basic blocks `(vec-of (list insns-list succ-lbls ft-p))` + `lbl -> bid` map, or nil if `br`.
% local
% -spec xa_be_a64_acse_split(any(), integer(), any(), any(), any()) -> any().
xa_be_a64_acse_split(Xs, Bid, CurRev, LblM, BlksRev) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            All = case (is_list(CurRev) andalso CurRev =/= []) of
                true -> al_cons([lists:reverse(CurRev), nil, nil], BlksRev);
                false -> BlksRev
            end,
            al_cons(xa_air_list_to_vec(lists:reverse(All)), LblM);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case (Op =:= br) of
                true -> nil;
                false -> case (Op =:= lbl) of
                    true -> case (CurRev =:= nil orelse CurRev =:= []) of
                        true -> xa_be_a64_acse_split(R1, Bid, [Ins], al_put(LblM, al_car(al_cdr(Ins)), Bid), BlksRev);
                        false ->
                            Nb = al_wrap((Bid + 1)),
                            xa_be_a64_acse_split(
                                R1,
                                Nb,
                                [Ins],
                                al_put(LblM, al_car(al_cdr(Ins)), Nb),
                                al_cons([lists:reverse(CurRev), nil, true], BlksRev)
                            )
                    end;
                    false -> case ((Op =:= b) orelse (Op =:= 'b-far')) of
                        true -> xa_be_a64_acse_split(
                            R1,
                            al_wrap((Bid + 1)),
                            nil,
                            LblM,
                            al_cons([lists:reverse(al_cons(Ins, CurRev)), [al_car(al_cdr(Ins))], nil], BlksRev)
                        );
                        false -> case ((Op =:= ret) orelse (Op =:= brk)) of
                            true -> xa_be_a64_acse_split(
                                R1,
                                al_wrap((Bid + 1)),
                                nil,
                                LblM,
                                al_cons([lists:reverse(al_cons(Ins, CurRev)), nil, nil], BlksRev)
                            );
                            false -> case al_truthy(begin
                                Tgt = xa_be_a64_lh_jmp_tgt(Ins),
                                (not (Tgt =:= nil orelse Tgt =:= []))
                            end) of
                                true -> xa_be_a64_acse_split(
                                    R1,
                                    al_wrap((Bid + 1)),
                                    nil,
                                    LblM,
                                    al_cons([lists:reverse(al_cons(Ins, CurRev)), [xa_be_a64_lh_jmp_tgt(Ins)], true], BlksRev)
                                );
                                false -> xa_be_a64_acse_split(R1, Bid, al_cons(Ins, CurRev), LblM, BlksRev)
                            end
                        end
                    end
                end
            end
    end.

%% Transfer one basic block's instruction list `insns` through available-expression map `vm`, returning `out-vm`.
% local
xa_be_a64_acse_xfer(Insns, Vm) ->
    case (Insns =:= nil orelse Insns =:= []) of
        true -> Vm;
        false ->
            Ins = al_car(Insns),
            Op = al_car(Ins),
            R1 = al_cdr(Insns),
            case ((Op =:= bl) orelse (Op =:= blr) orelse (Op =:= svc)) of
                true -> xa_be_a64_acse_xfer(R1, #{});
                false -> case al_truthy(begin
                    E = xa_be_a64_vcse_expr(Ins),
                    (not (E =:= nil orelse E =:= []))
                end) of
                    true -> E_1 = xa_be_a64_vcse_expr(Ins),
                    D = al_nth(1, Ins),
                    case (maps:is_key(D, Vm) andalso (maps:get(D, Vm, nil) =:= E_1)) of
                        true -> xa_be_a64_acse_xfer(R1, Vm);
                        false ->
                            xa_be_a64_acse_xfer(
                                R1,
                                al_put(xa_be_a64_vcse_kill(maps:keys(Vm), al_wrap((1 bsl (D band 63))), Vm), D, E_1)
                            )
                    end;
                    false -> Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
                    Dm0 = (Ud bsr 29),
                    Dm = case ((Op =:= movk) andalso (al_nth(1, Ins) < 29)) of
                        true -> (Dm0 bor al_wrap((1 bsl (al_nth(1, Ins) band 63))));
                        false -> Dm0
                    end,
                    Vm1 = case (Ud =:= 536870911) of
                        true -> #{};
                        false -> case (Dm =:= 0) of
                            true -> Vm;
                            false -> xa_be_a64_vcse_kill(maps:keys(Vm), Dm, Vm)
                        end
                    end,
                    xa_be_a64_acse_xfer(R1, Vm1)
                end
            end
    end.

%% Propagate `out-vm` across a basic-block boundary into `tbid`, stripping `x16`/`x17` (AArch64 veneer/A-CSP discipline).
% local
% -spec xa_be_a64_acse_prop_edge(integer(), integer(), any(), any(), any()) -> any().
xa_be_a64_acse_prop_edge(Tbid, Nb, OutVm, InM, Chg) ->
    case ((Tbid < 0) orelse (Tbid >= Nb)) of
        true -> al_cons(Chg, InM);
        false ->
            SafeVm = case (al_len(OutVm) =:= 0) of
                true -> OutVm;
                false -> xa_be_a64_vcse_kill(maps:keys(OutVm), 196608, OutVm)
            end,
            Old = case maps:is_key(Tbid, InM) of
                true -> maps:get(Tbid, InM, nil);
                false -> top
            end,
            Nw = xa_be_a64_acse_meet(Old, SafeVm),
            case al_truthy(xa_be_a64_acse_state_eq_p(Old, Nw)) of
                true -> al_cons(Chg, InM);
                false -> al_cons(true, al_put(InM, Tbid, Nw))
            end
    end.

%% One forward sweep of Kildall available-expression dataflow over `bvec[0..nb)`.
% local
% -spec xa_be_a64_acse_sweep(any(), integer(), integer(), any(), any(), any()) -> any().
xa_be_a64_acse_sweep(Bvec, I, Nb, LblM, InM, Chg) ->
    case (I >= Nb) of
        true -> al_cons(Chg, InM);
        false ->
            St = case maps:is_key(I, InM) of
                true -> maps:get(I, InM, nil);
                false -> top
            end,
            case (St =:= top) of
                true -> xa_be_a64_acse_sweep(Bvec, al_wrap((I + 1)), Nb, LblM, InM, Chg);
                false ->
                    Blk = al_at(Bvec, I),
                    OutVm = xa_be_a64_acse_xfer(al_nth(0, Blk), St),
                    Succs = al_nth(1, Blk),
                    FtP = al_nth(2, Blk),
                    R1 = case ((is_list(Succs) andalso Succs =/= []) andalso maps:is_key(al_car(Succs), LblM)) of
                        true -> xa_be_a64_acse_prop_edge(maps:get(al_car(Succs), LblM, nil), Nb, OutVm, InM, Chg);
                        false -> al_cons(Chg, InM)
                    end,
                    R2 = case al_truthy(FtP) of
                        true -> xa_be_a64_acse_prop_edge(al_wrap((I + 1)), Nb, OutVm, al_cdr(R1), al_car(R1));
                        false -> R1
                    end,
                    xa_be_a64_acse_sweep(Bvec, al_wrap((I + 1)), Nb, LblM, al_cdr(R2), al_car(R2))
            end
    end.

%% Iterate available-expression dataflow to exact fixpoint (`<= rem` sweeps), returning `in-m` or nil if unconverged.
% local
% -spec xa_be_a64_acse_solve(any(), integer(), any(), any(), integer()) -> any().
xa_be_a64_acse_solve(Bvec, Nb, LblM, InM, Rem) ->
    case (Rem =< 0) of
        true -> nil;
        false ->
            R = xa_be_a64_acse_sweep(Bvec, 0, Nb, LblM, InM, nil),
            case (not al_truthy(al_car(R))) of
                true -> al_cdr(R);
                false -> xa_be_a64_acse_solve(Bvec, Nb, LblM, al_cdr(R), al_wrap((Rem - 1)))
            end
    end.

%% Rewrite one basic block using converged entry available-expression map `vm`, appending reversed output onto `acc`.
% local
xa_be_a64_acse_rw_blk(Insns, Vm, Acc) ->
    case (Insns =:= nil orelse Insns =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insns),
            Op = al_car(Ins),
            R1 = al_cdr(Insns),
            case ((Op =:= bl) orelse (Op =:= blr) orelse (Op =:= svc)) of
                true -> xa_be_a64_acse_rw_blk(R1, #{}, al_cons(Ins, Acc));
                false -> case al_truthy(begin
                    E = xa_be_a64_vcse_expr(Ins),
                    (not (E =:= nil orelse E =:= []))
                end) of
                    true -> E_1 = xa_be_a64_vcse_expr(Ins),
                    D = al_nth(1, Ins),
                    case (maps:is_key(D, Vm) andalso (maps:get(D, Vm, nil) =:= E_1)) of
                        true -> xa_be_a64_acse_rw_blk(R1, Vm, Acc);
                        false ->
                            xa_be_a64_acse_rw_blk(
                                R1,
                                al_put(xa_be_a64_vcse_kill(maps:keys(Vm), al_wrap((1 bsl (D band 63))), Vm), D, E_1),
                                al_cons(Ins, Acc)
                            )
                    end;
                    false -> case al_truthy(begin
                        Bf = xa_be_a64_vcse_bm_fold(Ins, Vm),
                        (not (Bf =:= nil orelse Bf =:= []))
                    end) of
                        true -> Bf_1 = xa_be_a64_vcse_bm_fold(Ins, Vm),
                        Dm = (xa_be_a64_peep_live_ud(Bf_1, 0, 0, nil) bsr 29),
                        Vm1 = case (Dm =:= 0) of
                            true -> Vm;
                            false -> xa_be_a64_vcse_kill(maps:keys(Vm), Dm, Vm)
                        end,
                        xa_be_a64_acse_rw_blk(R1, Vm1, al_cons(Bf_1, Acc));
                        false -> Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
                        Dm0 = (Ud bsr 29),
                        Dm_1 = case ((Op =:= movk) andalso (al_nth(1, Ins) < 29)) of
                            true -> (Dm0 bor al_wrap((1 bsl (al_nth(1, Ins) band 63))));
                            false -> Dm0
                        end,
                        Vm1_1 = case (Ud =:= 536870911) of
                            true -> #{};
                            false -> case (Dm_1 =:= 0) of
                                true -> Vm;
                                false -> xa_be_a64_vcse_kill(maps:keys(Vm), Dm_1, Vm)
                            end
                        end,
                        xa_be_a64_acse_rw_blk(R1, Vm1_1, al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% Emit rewritten IR across all blocks `bvec[0..nb)` using converged `in-m`.
% local
% -spec xa_be_a64_acse_rw_all(any(), integer(), integer(), any(), any()) -> any().
xa_be_a64_acse_rw_all(Bvec, I, Nb, InM, Acc) ->
    case (I >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_at(Bvec, I),
            St = case maps:is_key(I, InM) of
                true -> maps:get(I, InM, nil);
                false -> top
            end,
            Vm = case (St =:= top) of
                true -> #{};
                false -> St
            end,
            xa_be_a64_acse_rw_all(
                Bvec,
                al_wrap((I + 1)),
                Nb,
                InM,
                xa_be_a64_acse_rw_blk(al_nth(0, Blk), Vm, Acc)
            )
    end.

%% Seed `in-m` with empty `(map)` for every local label whose address is taken via `adr-lbl`/`adr-lbl-add` (e.g. catch handlers).
% local
xa_be_a64_acse_seed_adr(Xs, LblM, InM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> InM;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            In1 = case (((Op =:= 'adr-lbl') orelse (Op =:= 'adr-lbl-add')) andalso maps:is_key(al_nth(2, Ins), LblM)) of
                true -> al_put(InM, maps:get(al_nth(2, Ins), LblM, nil), #{});
                false -> InM
            end,
            xa_be_a64_acse_seed_adr(al_cdr(Xs), LblM, In1)
    end.

%% CFG-wide Kildall available-expression CSE (`add-i`/`sub-i`/`movz`/`orr-bm`/`sbfm`/`ubfm`) + bitmask immediate folding.
%% Eliminates redundant `add x16, base, #disp` across negative-index cold diamonds and loops, failing closed if unconverged.
xa_be_a64_pp_val_cse(Xs) ->
    Sp = xa_be_a64_acse_split(Xs, 0, nil, #{}, nil),
    case (Sp =:= nil orelse Sp =:= []) of
        true -> Xs;
        false ->
            Bvec = al_car(Sp),
            LblM = al_cdr(Sp),
            Nb = al_len(Bvec),
            case ((Nb =:= 0) orelse (Nb > 800)) of
                true -> Xs;
                false ->
                    In0 = xa_be_a64_acse_seed_adr(Xs, LblM, al_put(#{}, 0, #{})),
                    InM = xa_be_a64_acse_solve(Bvec, Nb, LblM, In0, 8),
                    case (InM =:= nil orelse InM =:= []) of
                        true -> Xs;
                        false -> xa_be_a64_acse_rw_all(Bvec, 0, Nb, InM, nil)
                    end
            end
    end.

%% Collect referenced branch/address-target labels into a map, or return `nil` if indirect `br` exists.
% local
xa_be_a64_pp_ref_lbls(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= br) of
                true -> nil;
                false ->
                    Tgt = case Op of
                        AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far' -> al_car(al_cdr(Ins));
                        AlCase_2 when AlCase_2 =:= 'adr-lbl'; AlCase_2 =:= 'adr-lbl-add'; AlCase_2 =:= 'adr-ldr-x' -> al_nth(2, Ins);
                        'adr-str-x' -> al_nth(3, Ins);
                        _ -> xa_be_a64_lh_jmp_tgt(Ins)
                    end,
                    xa_be_a64_pp_ref_lbls(
                        al_cdr(Xs),
                        case (Tgt =:= nil orelse Tgt =:= []) of
                            true -> M;
                            false -> al_put(M, Tgt, true)
                        end
                    )
            end
    end.

%% Remove all `[x29, off] -> reg` entries whose mapped reg is in bitmask `def-m`.
% local
xa_be_a64_fp_kill_mask(Ks, DefM, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false -> case al_truthy(begin
            R = maps:get(al_car(Ks), M, nil),
            (is_number(R) andalso (not ((DefM band al_wrap((1 bsl (R band 63)))) =:= 0)))
        end) of
            true -> xa_be_a64_fp_kill_mask(al_cdr(Ks), DefM, maps:remove(al_car(Ks), M));
            false -> xa_be_a64_fp_kill_mask(al_cdr(Ks), DefM, M)
        end
    end.

%% Intra-block `[x29, off]` spill/root slot reload forwarding across conditional branches and unreferenced labels (`safe-min <= off < -8`).
% local
xa_be_a64_pp_fwd_fp_loop(Xs, Refl, SafeMin, Fm, Acc, Chg) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case al_truthy(Chg) of
                true -> lists:reverse(Acc);
                false -> nil
            end;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= lbl) andalso
                (not (Refl =:= nil orelse Refl =:= [])) andalso
                (not maps:is_key(al_car(al_cdr(Ins)), Refl))) of
                true -> xa_be_a64_pp_fwd_fp_loop(R1, Refl, SafeMin, Fm, al_cons(Ins, Acc), Chg);
                false -> case ((Op =:= lbl) orelse
                    (Op =:= bl) orelse
                    (Op =:= blr) orelse
                    (Op =:= svc) orelse
                    (Op =:= b) orelse
                    (Op =:= 'b-far') orelse
                    (Op =:= ret) orelse
                    (Op =:= br) orelse
                    (Op =:= brk)) of
                    true -> xa_be_a64_pp_fwd_fp_loop(R1, Refl, SafeMin, #{}, al_cons(Ins, Acc), Chg);
                    false -> case (((Op =:= 'ldur-x') orelse (Op =:= 'ldr-x')) andalso
                        (al_nth(2, Ins) =:= 29) andalso
                        (al_nth(3, Ins) >= SafeMin) andalso
                        (al_nth(3, Ins) < -8) andalso
                        (al_nth(1, Ins) < 29)) of
                        true -> Rd = al_nth(1, Ins),
                        Off = al_nth(3, Ins),
                        Hit = case maps:is_key(Off, Fm) of
                            true -> maps:get(Off, Fm, nil);
                            false -> -1
                        end,
                        case (Hit =:= Rd) of
                            true -> xa_be_a64_pp_fwd_fp_loop(R1, Refl, SafeMin, Fm, Acc, true);
                            false -> case (Hit >= 0) of
                                true -> Fm1 = xa_be_a64_fp_kill_mask(maps:keys(Fm), al_wrap((1 bsl (Rd band 63))), Fm),
                                xa_be_a64_pp_fwd_fp_loop(
                                    R1,
                                    Refl,
                                    SafeMin,
                                    al_put(Fm1, Off, Hit),
                                    al_cons(['mov-rr', Rd, Hit], Acc),
                                    true
                                );
                                false -> Fm1_1 = xa_be_a64_fp_kill_mask(maps:keys(Fm), al_wrap((1 bsl (Rd band 63))), Fm),
                                xa_be_a64_pp_fwd_fp_loop(
                                    R1,
                                    Refl,
                                    SafeMin,
                                    case ((Rd =:= 16) orelse (Rd =:= 17)) of
                                        true -> Fm1_1;
                                        false -> al_put(Fm1_1, Off, Rd)
                                    end,
                                    al_cons(Ins, Acc),
                                    Chg
                                )
                            end
                        end;
                        false -> case (((Op =:= 'stur-x') orelse (Op =:= 'str-x')) andalso (al_nth(2, Ins) =:= 29)) of
                            true -> Rv = al_nth(1, Ins),
                            Off_1 = al_nth(3, Ins),
                            Fm1_2 = case (not ((Off_1 band 7) =:= 0)) of
                                true -> #{};
                                false -> maps:remove(Off_1, Fm)
                            end,
                            Fm2 = case (((Off_1 band 7) =:= 0) andalso
                                (Off_1 >= SafeMin) andalso
                                (Off_1 < -8) andalso
                                (Rv < 29) andalso
                                (not (Rv =:= 16)) andalso
                                (not (Rv =:= 17))) of
                                true -> al_put(Fm1_2, Off_1, Rv);
                                false -> Fm1_2
                            end,
                            xa_be_a64_pp_fwd_fp_loop(R1, Refl, SafeMin, Fm2, al_cons(Ins, Acc), Chg);
                            false -> case ((Op =:= 'stp-off') andalso (al_nth(3, Ins) =:= 29)) of
                                true -> Rt1 = al_nth(1, Ins),
                                Rt2 = al_nth(2, Ins),
                                O1 = al_wrap((al_nth(4, Ins) * 8)),
                                O2 = al_wrap((O1 + 8)),
                                Fm1_3 = maps:remove(O2, maps:remove(O1, Fm)),
                                Fm2_1 = case ((O1 >= SafeMin) andalso
                                    (O1 < -8) andalso
                                    (Rt1 < 29) andalso
                                    (not (Rt1 =:= 16)) andalso
                                    (not (Rt1 =:= 17))) of
                                    true -> al_put(Fm1_3, O1, Rt1);
                                    false -> Fm1_3
                                end,
                                Fm3 = case ((O2 >= SafeMin) andalso
                                    (O2 < -8) andalso
                                    (Rt2 < 29) andalso
                                    (not (Rt2 =:= 16)) andalso
                                    (not (Rt2 =:= 17))) of
                                    true -> al_put(Fm2_1, O2, Rt2);
                                    false -> Fm2_1
                                end,
                                xa_be_a64_pp_fwd_fp_loop(R1, Refl, SafeMin, Fm3, al_cons(Ins, Acc), Chg);
                                false -> case ((Op =:= 'ldp-off') andalso (al_nth(3, Ins) =:= 29)) of
                                    true -> Rt1_1 = al_nth(1, Ins),
                                    Rt2_1 = al_nth(2, Ins),
                                    O1_1 = al_wrap((al_nth(4, Ins) * 8)),
                                    O2_1 = al_wrap((O1_1 + 8)),
                                    Dm = (case (Rt1_1 < 29) of
    true -> al_wrap((1 bsl (Rt1_1 band 63)));
    false -> 0
end bor case (Rt2_1 < 29) of
    true -> al_wrap((1 bsl (Rt2_1 band 63)));
    false -> 0
end),
                                    Fm1_4 = case ((Rt1_1 =:= 29) orelse (Rt2_1 =:= 29)) of
                                        true -> #{};
                                        false -> xa_be_a64_fp_kill_mask(maps:keys(Fm), Dm, Fm)
                                    end,
                                    Fm2_2 = case ((O1_1 >= SafeMin) andalso
                                        (O1_1 < -8) andalso
                                        (Rt1_1 < 29) andalso
                                        (not (Rt1_1 =:= 16)) andalso
                                        (not (Rt1_1 =:= 17))) of
                                        true -> al_put(Fm1_4, O1_1, Rt1_1);
                                        false -> Fm1_4
                                    end,
                                    Fm3_1 = case ((O2_1 >= SafeMin) andalso
                                        (O2_1 < -8) andalso
                                        (Rt2_1 < 29) andalso
                                        (not (Rt2_1 =:= 16)) andalso
                                        (not (Rt2_1 =:= 17))) of
                                        true -> al_put(Fm2_2, O2_1, Rt2_1);
                                        false -> Fm2_2
                                    end,
                                    xa_be_a64_pp_fwd_fp_loop(R1, Refl, SafeMin, Fm3_1, al_cons(Ins, Acc), Chg);
                                    false -> case ((al_truthy(case Op of
                                                AlCase_1 when AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'stur-w'; AlCase_1 =:= 'str-w'; AlCase_1 =:= 'stur-h'; AlCase_1 =:= 'str-h'; AlCase_1 =:= 'stur-b'; AlCase_1 =:= 'str-b'; AlCase_1 =:= 'stur-d'; AlCase_1 =:= 'str-d'; AlCase_1 =:= 'stur-s'; AlCase_1 =:= 'str-s'; AlCase_1 =:= 'stur-q'; AlCase_1 =:= 'str-q'; AlCase_1 =:= 'str-rx'; AlCase_1 =:= 'str-rw'; AlCase_1 =:= 'str-rh'; AlCase_1 =:= 'str-rb'; AlCase_1 =:= 'str-rd'; AlCase_1 =:= 'str-rs'; AlCase_1 =:= 'str-rq'; AlCase_1 =:= 'stlr-x'; AlCase_1 =:= 'stlr-w'; AlCase_1 =:= 'stlr-h'; AlCase_1 =:= 'stlr-b' -> true;
                                                _ -> nil
                                            end) andalso
                                            ((al_nth(2, Ins) =:= 29) orelse (al_nth(2, Ins) =:= 31))) orelse
                                        (al_truthy(case Op of
                                                AlCase_2 when AlCase_2 =:= 'stp-off'; AlCase_2 =:= 'stp-d-off'; AlCase_2 =:= 'stp-q-off'; AlCase_2 =:= 'stp-pre'; AlCase_2 =:= 'ldp-post' -> true;
                                                _ -> nil
                                            end) andalso
                                            ((al_nth(3, Ins) =:= 29) orelse (al_nth(3, Ins) =:= 31))) orelse
                                        al_truthy(case Op of
                                            AlCase_3 when AlCase_3 =:= 'stlxr-x'; AlCase_3 =:= 'stlxr-w'; AlCase_3 =:= 'stlxr-h'; AlCase_3 =:= 'stlxr-b'; AlCase_3 =:= 'casal-x'; AlCase_3 =:= 'casal-w'; AlCase_3 =:= 'casal-h'; AlCase_3 =:= 'casal-b'; AlCase_3 =:= 'ldaddal-x'; AlCase_3 =:= 'ldaddal-w'; AlCase_3 =:= 'ldaddal-h'; AlCase_3 =:= 'ldaddal-b'; AlCase_3 =:= 'swpal-x'; AlCase_3 =:= 'swpal-w'; AlCase_3 =:= 'swpal-h'; AlCase_3 =:= 'swpal-b'; AlCase_3 =:= 'ldsetal-x'; AlCase_3 =:= 'ldsetal-w'; AlCase_3 =:= 'ldclral-x'; AlCase_3 =:= 'ldclral-w'; AlCase_3 =:= 'adr-str-x' -> true;
                                            _ -> nil
                                        end)) of
                                        true -> xa_be_a64_pp_fwd_fp_loop(R1, Refl, SafeMin, #{}, al_cons(Ins, Acc), Chg);
                                        false -> Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
                                        Dm0 = (Ud bsr 29),
                                        Dm_1 = case ((Op =:= movk) andalso (al_nth(1, Ins) < 29)) of
                                            true -> (Dm0 bor al_wrap((1 bsl (al_nth(1, Ins) band 63))));
                                            false -> Dm0
                                        end,
                                        Fm1_5 = case (Ud =:= 536870911) of
                                            true -> #{};
                                            false -> case (((Op =:= movk) orelse al_truthy(xa_be_a64_peep_single_gpr_def_p(Op))) andalso
                                                (al_nth(1, Ins) =:= 29)) of
                                                true -> #{};
                                                false -> case (Dm_1 =:= 0) of
                                                    true -> Fm;
                                                    false -> xa_be_a64_fp_kill_mask(maps:keys(Fm), Dm_1, Fm)
                                                end
                                            end
                                        end,
                                        xa_be_a64_pp_fwd_fp_loop(R1, Refl, SafeMin, Fm1_5, al_cons(Ins, Acc), Chg)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Run intra-block `[x29, off]` frame reload forwarding when `safe-min < -8` (returns `xs` eq-identical if unchanged).
xa_be_a64_pp_fwd_fp_reloads(Xs, SafeMin) ->
    case (SafeMin >= -8) of
        true -> Xs;
        false ->
            R = xa_be_a64_pp_fwd_fp_loop(Xs, xa_be_a64_pp_ref_lbls(Xs, #{}), SafeMin, #{}, nil, nil),
            case (R =:= nil orelse R =:= []) of
                true -> Xs;
                false -> R
            end
    end.

%% True when `op` is an AArch64 register-offset load or store `(op rt rn rm sbit)`.
xa_be_a64_lh_regoff_op_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'ldr-rw'; AlCase_1 =:= 'ldrsw-rx'; AlCase_1 =:= 'ldr-rh'; AlCase_1 =:= 'ldrsh-rx'; AlCase_1 =:= 'ldr-rb'; AlCase_1 =:= 'ldrsb-rx'; AlCase_1 =:= 'ldr-rd'; AlCase_1 =:= 'ldr-rs'; AlCase_1 =:= 'ldr-rq'; AlCase_1 =:= 'str-rx'; AlCase_1 =:= 'str-rw'; AlCase_1 =:= 'str-rh'; AlCase_1 =:= 'str-rb'; AlCase_1 =:= 'str-rd'; AlCase_1 =:= 'str-rs'; AlCase_1 =:= 'str-rq' -> true;
        _ -> nil
    end.

%% True when `op` is a register-offset store (reads `rt` as well as `rn` and `rm`).
xa_be_a64_lh_regoff_st_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'str-rx'; AlCase_1 =:= 'str-rw'; AlCase_1 =:= 'str-rh'; AlCase_1 =:= 'str-rb'; AlCase_1 =:= 'str-rd'; AlCase_1 =:= 'str-rs'; AlCase_1 =:= 'str-rq' -> true;
        _ -> nil
    end.

%% Local jump target of any direct branch (`b`/`b-far` and every conditional or `-far` form), or nil.
%% Unlike `xa-be-a64-peep-br-tgt`, unconditional jumps count, so a cold path re-entering a loop is seen.
xa_be_a64_lh_jmp_tgt(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far' -> al_car(al_cdr(Ins));
        AlCase_2 when AlCase_2 =:= bcond; AlCase_2 =:= 'bcond-far'; AlCase_2 =:= cbz; AlCase_2 =:= cbnz; AlCase_2 =:= 'cbz-far'; AlCase_2 =:= 'cbnz-far' -> al_nth(2, Ins);
        AlCase_3 when AlCase_3 =:= tbz; AlCase_3 =:= tbnz; AlCase_3 =:= 'tbz-far'; AlCase_3 =:= 'tbnz-far' -> al_nth(3, Ins);
        _ -> nil
    end.

%% Index labels (`lbl -> idx`) and jump target counts (`lbl -> count`) across IR vector `v`.
% local
% -spec xa_be_a64_lh_index(any(), integer(), integer(), any(), any()) -> any().
xa_be_a64_lh_index(V, I, N, Lpos, Jcnt) ->
    case (I >= N) of
        true -> al_cons(Lpos, Jcnt);
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case (Op =:= lbl) of
                true -> xa_be_a64_lh_index(V, al_wrap((I + 1)), N, al_put(Lpos, al_car(al_cdr(Ins)), I), Jcnt);
                false -> Tgt = xa_be_a64_lh_jmp_tgt(Ins),
                case (not (Tgt =:= nil orelse Tgt =:= [])) of
                    true ->
                        xa_be_a64_lh_index(
                            V,
                            al_wrap((I + 1)),
                            N,
                            Lpos,
                            al_put(Jcnt, Tgt, al_wrap((case maps:is_key(Tgt, Jcnt) of
                                true -> maps:get(Tgt, Jcnt, nil);
                                false -> 0
                            end + 1)))
                        );
                    false -> xa_be_a64_lh_index(V, al_wrap((I + 1)), N, Lpos, Jcnt)
                end
            end
    end.

%% Find the last backedge index `j > h` targeting `lbl`, or -1.
% local
% -spec xa_be_a64_lh_last_be(any(), integer(), integer(), any(), integer()) -> any().
xa_be_a64_lh_last_be(V, I, N, Lbl, Best) ->
    case (I >= N) of
        true -> Best;
        false ->
            Tgt = xa_be_a64_lh_jmp_tgt(al_at(V, I)),
            xa_be_a64_lh_last_be(
                V,
                al_wrap((I + 1)),
                N,
                Lbl,
                case (Tgt =:= Lbl) of
                    true -> I;
                    false -> Best
                end
            )
    end.

%% Return live-in GPR bitmask at label `lbl` using `lbl-m` and `lin-m` (dense `i64-vec` or map), failing closed to all-live.
xa_be_a64_lh_live_at(Lbl, LblM, LinM) ->
    case (not maps:is_key(Lbl, LblM)) of
        true -> 536870911;
        false ->
            Bid = maps:get(Lbl, LblM, nil),
            case (not is_map(LinM)) of
                true -> case ((Bid >= 0) andalso (Bid < al_len(LinM))) of
                    true -> al_at(LinM, Bid);
                    false -> 536870911
                end;
                false -> case maps:is_key(Bid, LinM) of
                    true -> maps:get(Bid, LinM, nil);
                    false -> 536870911
                end
            end
    end.

%% Public entry to `xa-be-a64-lh-index` for cold-diamond segment base hoisting.
xa_be_a64_lh_index_pub(V, I, N, Lpos, Jcnt) ->
    xa_be_a64_lh_index(V, I, N, Lpos, Jcnt).

%% Scan natural loop slice `v[h..be]`: verify call-free, single-entry (or pure cold diamonds), collect `(def-m touch-m exit-live cands)`.
% local
% -spec xa_be_a64_lh_scan_loop(any(), integer(), integer(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), integer(), integer(), integer(), any(), any(), any()) -> any().
xa_be_a64_lh_scan_loop(V, I, H, Be, N, Lpos, Jcnt, Jsrc, LblM, LinM, CallUseM, SingleRetP, RawMvP, DefM, TchM, ExM, InJcnt, Llist, Cands) ->
    case (I > Be) of
        true ->
            case (not (is_list(Cands) andalso Cands =/= [])) of
                true -> nil;
                false -> case al_truthy(xa_be_a64_lh_single_entry_p(Llist, Jcnt, InJcnt)) of
                    true -> [DefM, TchM, ExM, Cands];
                    false -> Cd = xa_be_a64_lh_check_entries(V, Llist, N, H, Be, Jcnt, Jsrc, LblM, LinM, 0, 0, 0),
                    case (Cd =:= nil orelse Cd =:= []) of
                        true -> nil;
                        false ->
                            [
                                (DefM bor al_nth(1, Cd)),
                                (TchM bor (al_nth(0, Cd) bor al_nth(1, Cd))),
                                (ExM bor al_nth(2, Cd)),
                                Cands
                            ]
                    end
                end
            end;
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case al_truthy(case Op of
                AlCase_1 when AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= svc; AlCase_1 =:= brk; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add'; AlCase_1 =:= 'adr-ldr-x'; AlCase_1 =:= 'adr-str-x'; AlCase_1 =:= 'b-far' -> true;
                _ -> nil
            end) of
                true -> nil;
                false ->
                    Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
                    U = (Ud band 536870911),
                    D0 = (Ud bsr 29),
                    D = case ((Op =:= movk) andalso (al_nth(1, Ins) < 29)) of
                        true -> (D0 bor al_wrap((1 bsl (al_nth(1, Ins) band 63))));
                        false -> D0
                    end,
                    case (Ud =:= 536870911) of
                        true -> nil;
                        false ->
                            Dm1 = (DefM bor D),
                            Tm1 = (TchM bor (U bor D)),
                            Ll1 = case (Op =:= lbl) of
                                true -> al_cons(al_car(al_cdr(Ins)), Llist);
                                false -> Llist
                            end,
                            Tgt = xa_be_a64_lh_jmp_tgt(Ins),
                            Tpos = case ((not (Tgt =:= nil orelse Tgt =:= [])) andalso maps:is_key(Tgt, Lpos)) of
                                true -> maps:get(Tgt, Lpos, nil);
                                false -> -1
                            end,
                            InTgt = ((Tpos >= H) andalso (Tpos =< Be)),
                            Ij1 = case al_truthy(InTgt) of
                                true ->
                                    al_put(InJcnt, Tgt, al_wrap((case maps:is_key(Tgt, InJcnt) of
    true -> maps:get(Tgt, InJcnt, nil);
    false -> 0
end + 1)));
                                false -> InJcnt
                            end,
                            Ex1 = case ((not (Tgt =:= nil orelse Tgt =:= [])) andalso (not al_truthy(InTgt))) of
                                true -> (ExM bor xa_be_a64_lh_live_at(Tgt, LblM, LinM));
                                false -> ExM
                            end,
                            C1 = case (((Op =:= 'add-i') orelse (Op =:= 'sub-i')) andalso
                                (al_nth(1, Ins) =:= 16) andalso
                                (al_nth(2, Ins) < 29) andalso
                                (not (al_nth(2, Ins) =:= 16)) andalso
                                (not (al_nth(2, Ins) =:= 17)) andalso
                                (I < Be) andalso
                                al_truthy(begin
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
                                                                        AlCase_2 when AlCase_2 =:= 'ldr-rx'; AlCase_2 =:= 'ldr-rw'; AlCase_2 =:= 'ldrsw-rx'; AlCase_2 =:= 'ldr-rh'; AlCase_2 =:= 'ldrsh-rx'; AlCase_2 =:= 'ldr-rb'; AlCase_2 =:= 'ldrsb-rx' -> true;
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
                                                                                T16 = xa_air_opt_lv_vec_to_list(V, P2, E2, nil),
                                                                                xa_be_a64_pp_dead_after_p(16, T16, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 128)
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
                                end)) of
                                true -> al_cons([I, Op, al_nth(2, Ins), al_nth(3, Ins)], Cands);
                                false -> Cands
                            end,
                            xa_be_a64_lh_scan_loop(
                                V,
                                al_wrap((I + 1)),
                                H,
                                Be,
                                N,
                                Lpos,
                                Jcnt,
                                Jsrc,
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                RawMvP,
                                Dm1,
                                Tm1,
                                Ex1,
                                Ij1,
                                Ll1,
                                C1
                            )
                    end
            end
    end.

%% True when every label inside `[h..be]` receives 100% of its incoming jumps from inside `[h..be]` (single-entry loop).
% local
xa_be_a64_lh_single_entry_p(Llist, Jcnt, InJcnt) ->
    case (Llist =:= nil orelse Llist =:= []) of
        true -> true;
        false -> case al_truthy(begin
            L = al_car(Llist),
            (case maps:is_key(L, Jcnt) of
            true -> maps:get(L, Jcnt, nil);
            false -> 0
        end =:= case maps:is_key(L, InJcnt) of
            true -> maps:get(L, InJcnt, nil);
            false -> 0
        end)
        end) of
            true -> xa_be_a64_lh_single_entry_p(al_cdr(Llist), Jcnt, InJcnt);
            false -> nil
        end
    end.

%% Build `(key -> reg)` and preheader insns for loop-invariant `(op base disp)` pairs using dead caller-saved GPRs.
% local
% -spec xa_be_a64_lh_assign(any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), integer(), integer(), any(), any()) -> any().
xa_be_a64_lh_assign(Cands, DefM, HLin, BusyM, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP, R, Lim, Km, Pins) ->
    case ((Cands =:= nil orelse Cands =:= []) orelse (Lim =< 0) orelse (R >= 16)) of
        true -> al_cons(Km, lists:reverse(Pins));
        false -> C = al_car(Cands),
        Op = al_nth(1, C),
        Base = al_nth(2, C),
        Disp = al_nth(3, C),
        K = (case (Op =:= 'add-i') of
    true -> "+";
    false -> "-"
end ++ (al_str(Base) ++ (":" ++ al_str(Disp)))),
        case ((not ((DefM band al_wrap((1 bsl (Base band 63)))) =:= 0)) orelse
            ((HLin band al_wrap((1 bsl (Base band 63)))) =:= 0) orelse
            maps:is_key(K, Km)) of
            true -> xa_be_a64_lh_assign(
                al_cdr(Cands),
                DefM,
                HLin,
                BusyM,
                Tail,
                LblM,
                LinM,
                CallUseM,
                SingleRetP,
                RawMvP,
                R,
                Lim,
                Km,
                Pins
            );
            false -> Fr = xa_be_a64_lh_find_free(R, BusyM, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP),
            case (Fr < 0) of
                true -> al_cons(Km, lists:reverse(Pins));
                false ->
                    xa_be_a64_lh_assign(
                        al_cdr(Cands),
                        DefM,
                        HLin,
                        (BusyM bor al_wrap((1 bsl (Fr band 63)))),
                        Tail,
                        LblM,
                        LinM,
                        CallUseM,
                        SingleRetP,
                        RawMvP,
                        al_wrap((Fr + 1)),
                        al_wrap((Lim - 1)),
                        al_put(Km, K, Fr),
                        al_cons([Op, Fr, Base, Disp], Pins)
                    )
            end
        end
    end.

%% Find next free caller-saved GPR `r in [r0..15]` not in `busy-m` and proven dead at loop fallthrough `tail`.
% local
% -spec xa_be_a64_lh_find_free(integer(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_be_a64_lh_find_free(R, BusyM, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    case (R >= 16) of
        true -> -1;
        false -> case (((BusyM band al_wrap((1 bsl (R band 63)))) =:= 0) andalso
            ((Tail =:= nil orelse Tail =:= []) orelse
                al_truthy(xa_be_a64_pp_dead_after_p(R, Tail, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 32)))) of
            true -> R;
            false -> xa_be_a64_lh_find_free(al_wrap((R + 1)), BusyM, Tail, LblM, LinM, CallUseM, SingleRetP, RawMvP)
        end
    end.

%% Rewrite loop slice `v[i..be]` replacing hoisted `(add-i/sub-i 16 base disp); (ldr/str-r* rt 16 rm sbit)` in `pos-m` with `xT`.
% local
% -spec xa_be_a64_lh_rw_slice(any(), integer(), integer(), any(), any(), any()) -> any().
xa_be_a64_lh_rw_slice(V, I, Be, Km, PosM, Acc) ->
    case (I > Be) of
        true -> Acc;
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case (maps:is_key(I, PosM) andalso (I < Be)) of
                true ->
                    K = (case (Op =:= 'add-i') of
    true -> "+";
    false -> "-"
end ++ (al_str(al_nth(2, Ins)) ++ (":" ++ al_str(al_nth(3, Ins))))),
                    Nx = al_at(V, al_wrap((I + 1))),
                    case maps:is_key(K, Km) of
                        true ->
                            xa_be_a64_lh_rw_slice(
                                V,
                                al_wrap((I + 2)),
                                Be,
                                Km,
                                PosM,
                                al_cons([al_car(Nx), al_nth(1, Nx), maps:get(K, Km, nil), al_nth(3, Nx), al_nth(4, Nx)], Acc)
                            );
                        false -> xa_be_a64_lh_rw_slice(V, al_wrap((I + 1)), Be, Km, PosM, al_cons(Ins, Acc))
                    end;
                false -> xa_be_a64_lh_rw_slice(V, al_wrap((I + 1)), Be, Km, PosM, al_cons(Ins, Acc))
            end
    end.

%% Walk AArch64 IR vector `v`, hoisting loop-invariant `add/sub x16, base, #disp` out of call-free single-entry loops.
% local
% -spec xa_be_a64_lh_walk(any(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_be_a64_lh_walk(V, I, N, Lpos, Jcnt, Jsrc, LblM, LinM, CallUseM, SingleRetP, RawMvP, Acc, Chg) ->
    case (I >= N) of
        true ->
            case al_truthy(Chg) of
                true -> lists:reverse(Acc);
                false -> nil
            end;
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case ((Op =:= lbl) andalso
                (I > 0) andalso
                maps:is_key(al_car(al_cdr(Ins)), Jcnt) andalso
                (not al_truthy(case al_car(al_at(V, al_wrap((I - 1)))) of
                    AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
                    _ -> nil
                end))) of
                true ->
                    Lbl = al_car(al_cdr(Ins)),
                    Be = xa_be_a64_lh_last_be(V, al_wrap((I + 1)), N, Lbl, -1),
                    Sc = case (Be > I) of
                        true ->
                            xa_be_a64_lh_scan_loop(
                                V,
                                I,
                                I,
                                Be,
                                N,
                                Lpos,
                                Jcnt,
                                Jsrc,
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                RawMvP,
                                0,
                                0,
                                0,
                                #{},
                                nil,
                                nil
                            );
                        false -> nil
                    end,
                    case (Sc =:= nil orelse Sc =:= []) of
                        true ->
                            xa_be_a64_lh_walk(
                                V,
                                al_wrap((I + 1)),
                                N,
                                Lpos,
                                Jcnt,
                                Jsrc,
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                RawMvP,
                                al_cons(Ins, Acc),
                                Chg
                            );
                        false ->
                            DefM = al_nth(0, Sc),
                            TchM = al_nth(1, Sc),
                            ExM = al_nth(2, Sc),
                            Cands = al_nth(3, Sc),
                            HLin = xa_be_a64_lh_live_at(Lbl, LblM, LinM),
                            BusyM = (HLin bor (TchM bor ExM)),
                            FtP = (not (al_car(al_at(V, Be)) =:= b)),
                            Tail = case (al_truthy(FtP) andalso (al_wrap((Be + 1)) < N)) of
                                true ->
                                    xa_air_opt_lv_vec_to_list(
                                        V,
                                        al_wrap((Be + 1)),
                                        case (al_wrap((Be + 36)) < N) of
                                            true -> al_wrap((Be + 36));
                                            false -> N
                                        end,
                                        nil
                                    );
                                false -> nil
                            end,
                            As = xa_be_a64_lh_assign(
                                lists:reverse(Cands),
                                DefM,
                                HLin,
                                BusyM,
                                Tail,
                                LblM,
                                LinM,
                                CallUseM,
                                SingleRetP,
                                RawMvP,
                                0,
                                4,
                                #{},
                                nil
                            ),
                            Km = al_car(As),
                            Pins = al_cdr(As),
                            case (Pins =:= nil orelse Pins =:= []) of
                                true ->
                                    xa_be_a64_lh_walk(
                                        V,
                                        al_wrap((I + 1)),
                                        N,
                                        Lpos,
                                        Jcnt,
                                        Jsrc,
                                        LblM,
                                        LinM,
                                        CallUseM,
                                        SingleRetP,
                                        RawMvP,
                                        al_cons(Ins, Acc),
                                        Chg
                                    );
                                false ->
                                    Acc1 = xa_rev_prepend(Pins, Acc),
                                    Acc2 = xa_be_a64_lh_rw_slice(V, I, Be, Km, xa_air_sroa_defs_dsts(Cands, #{}), Acc1),
                                    xa_be_a64_lh_walk(
                                        V,
                                        al_wrap((Be + 1)),
                                        N,
                                        Lpos,
                                        Jcnt,
                                        Jsrc,
                                        LblM,
                                        LinM,
                                        CallUseM,
                                        SingleRetP,
                                        RawMvP,
                                        Acc2,
                                        true
                                    )
                            end
                    end;
                false ->
                    xa_be_a64_lh_walk(
                        V,
                        al_wrap((I + 1)),
                        N,
                        Lpos,
                        Jcnt,
                        Jsrc,
                        LblM,
                        LinM,
                        CallUseM,
                        SingleRetP,
                        RawMvP,
                        al_cons(Ins, Acc),
                        Chg
                    )
            end
    end.

%% Hoist loop-invariant `(add-i/sub-i 16 base disp)` out of call-free single-entry AArch64 loops into dead caller-saved GPRs.
xa_be_a64_pp_hoist_base_off(Ir, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    V = xa_air_list_to_vec(Ir),
    N = al_len(V),
    case (N < 6) of
        true -> Ir;
        false ->
            Ix = xa_be_a64_lh_index(V, 0, N, #{}, #{}),
            Jsrc = xa_be_a64_cd_jsrc(V, 0, N, #{}),
            Rw = xa_be_a64_lh_walk(
                V,
                0,
                N,
                al_car(Ix),
                al_cdr(Ix),
                Jsrc,
                LblM,
                LinM,
                CallUseM,
                SingleRetP,
                RawMvP,
                nil,
                nil
            ),
            case (Rw =:= nil orelse Rw =:= []) of
                true -> Ir;
                false -> Rw
            end
    end.

%% Scan call-free function `v[0..n)` for `(add-i/sub-i 16 base disp); (ldr/str-r* ... 16 ...)` on incoming arg `base < 8`.
%% Returns `(list tch-m first-def-m last-use-m cnt-m pos-m cands)` or nil if any non-trap call/indirect-branch exists.
% local
% -spec xa_be_a64_ab_scan(any(), integer(), integer(), any(), any(), any(), any(), any(), integer(), any(), any(), any(), any(), any()) -> any().
xa_be_a64_ab_scan(V, I, N, LblM, LinM, CallUseM, SingleRetP, RawMvP, TchM, Fdef, Luse, CntM, PosM, Cands) ->
    case (I >= N) of
        true ->
            case (is_list(Cands) andalso Cands =/= []) of
                true -> [TchM, Fdef, Luse, CntM, PosM, Cands];
                false -> nil
            end;
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case ((Op =:= blr) orelse
                (Op =:= svc) orelse
                (Op =:= br) orelse
                ((Op =:= bl) andalso (not al_truthy(xa_be_a64_compact_exit_trap_p(al_car(al_cdr(Ins))))))) of
                true -> nil;
                false -> Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
                U = (Ud band 536870911),
                D0 = (Ud bsr 29),
                D = case ((Op =:= movk) andalso (al_nth(1, Ins) < 29)) of
                    true -> (D0 bor al_wrap((1 bsl (al_nth(1, Ins) band 63))));
                    false -> D0
                end,
                case (Ud =:= 536870911) of
                    true -> nil;
                    false ->
                        Tm1 = (TchM bor (U bor D)),
                        Fd1 = xa_be_a64_ab_rec_fdef(0, D, I, Fdef),
                        Hit = case ((Op =:= 'add-i') orelse (Op =:= 'sub-i')) of
                            true ->
                                case (al_nth(1, Ins) =:= 16) of
                                    true ->
                                        case (al_nth(2, Ins) >= 0) of
                                            true ->
                                                case (al_nth(2, Ins) < 8) of
                                                    true ->
                                                        case (al_wrap((I + 1)) < N) of
                                                            true ->
                                                                case al_truthy(begin
                                                                    Nx = al_at(V, al_wrap((I + 1))),
                                                                    case al_truthy(xa_be_a64_lh_regoff_op_p(al_car(Nx))) of
                                                                        true ->
                                                                            ((al_nth(2, Nx) =:= 16) andalso
                                                                                (not (al_nth(3, Nx) =:= 16)) andalso
                                                                                ((not al_truthy(xa_be_a64_lh_regoff_st_p(al_car(Nx)))) orelse (not (al_nth(1, Nx) =:= 16))));
                                                                        false -> nil
                                                                    end
                                                                end) of
                                                                    true ->
                                                                        begin
                                                                            P2 = al_wrap((I + 2)),
                                                                            E2 = case (al_wrap((P2 + 130)) < N) of
                                                                                true -> al_wrap((P2 + 130));
                                                                                false -> N
                                                                            end,
                                                                            T16 = xa_air_opt_lv_vec_to_list(V, P2, E2, nil),
                                                                            xa_be_a64_pp_dead_after_p(16, T16, LblM, LinM, CallUseM, SingleRetP, SingleRetP, RawMvP, 128)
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
                        K = case al_truthy(Hit) of
                            true ->
                                (case (Op =:= 'add-i') of
    true -> "+";
    false -> "-"
end ++ (al_str(al_nth(2, Ins)) ++ (":" ++ al_str(al_nth(3, Ins)))));
                            false -> nil
                        end,
                        Lu1 = case al_truthy(Hit) of
                            true -> al_put(Luse, al_nth(2, Ins), I);
                            false -> Luse
                        end,
                        Cm1 = case al_truthy(Hit) of
                            true ->
                                al_put(CntM, K, al_wrap((case maps:is_key(K, CntM) of
    true -> maps:get(K, CntM, nil);
    false -> 0
end + 1)));
                            false -> CntM
                        end,
                        Pm1 = case al_truthy(Hit) of
                            true -> al_put(PosM, I, K);
                            false -> PosM
                        end,
                        C1 = case (al_truthy(Hit) andalso (maps:get(K, Cm1, nil) =:= 2)) of
                            true -> al_cons([K, Op, al_nth(2, Ins), al_nth(3, Ins)], Cands);
                            false -> Cands
                        end,
                        xa_be_a64_ab_scan(
                            V,
                            al_wrap((I + 1)),
                            N,
                            LblM,
                            LinM,
                            CallUseM,
                            SingleRetP,
                            RawMvP,
                            Tm1,
                            Fd1,
                            Lu1,
                            Cm1,
                            Pm1,
                            C1
                        )
                end
            end
    end.

%% Record first write index `i` for every arg register `0..7` present in def-mask `d`.
% local
% -spec xa_be_a64_ab_rec_fdef(integer(), integer(), integer(), any()) -> any().
xa_be_a64_ab_rec_fdef(R, D, I, Fdef) ->
    case (R >= 8) of
        true -> Fdef;
        false -> case ((not ((D band al_wrap((1 bsl (R band 63)))) =:= 0)) andalso (not maps:is_key(R, Fdef))) of
            true -> xa_be_a64_ab_rec_fdef(al_wrap((R + 1)), D, I, al_put(Fdef, R, I));
            false -> xa_be_a64_ab_rec_fdef(al_wrap((R + 1)), D, I, Fdef)
        end
    end.

%% True when no branch at index `>= cut` in `v[cut..n)` targets any label at index `< cut`.
% local
% -spec xa_be_a64_ab_no_backedge_p(any(), integer(), integer(), integer(), any()) -> any().
xa_be_a64_ab_no_backedge_p(V, I, N, Cut, Lpos) ->
    case (I >= N) of
        true -> true;
        false ->
            Tgt = xa_be_a64_lh_jmp_tgt(al_at(V, I)),
            case ((not (Tgt =:= nil orelse Tgt =:= [])) andalso
                maps:is_key(Tgt, Lpos) andalso
                (maps:get(Tgt, Lpos, nil) < Cut)) of
                true -> nil;
                false -> xa_be_a64_ab_no_backedge_p(V, al_wrap((I + 1)), N, Cut, Lpos)
            end
    end.

%% Insertion index right after entry label (and optional 3-insn stack-check prologue), only for frameless entries.
% local
% -spec xa_be_a64_ab_ins_pos(any(), integer()) -> any().
xa_be_a64_ab_ins_pos(V, N) ->
    P = case ((N >= 5) andalso
        (al_car(al_at(V, 0)) =:= lbl) andalso
        (al_car(al_at(V, 1)) =:= 'ldr-x') andalso
        (al_nth(1, al_at(V, 1)) =:= 16) andalso
        (al_nth(2, al_at(V, 1)) =:= 28) andalso
        (al_car(al_at(V, 2)) =:= 'cmp-sp') andalso
        (al_car(al_at(V, 3)) =:= bcond)) of
        true -> 4;
        false -> case ((N >= 2) andalso (al_car(al_at(V, 0)) =:= lbl)) of
            true -> 1;
            false -> -1
        end
    end,
    case ((P >= 0) andalso
        (not (al_car(al_at(V, P)) =:= 'stp-pre')) andalso
        (not (al_car(al_at(V, P)) =:= 'sub-i'))) of
        true -> P;
        false -> -1
    end.

%% Assign free AAPCS64 temporary GPRs `x9..x15` to repeated unmodified arg-base pairs `(op base disp)`.
% local
% -spec xa_be_a64_ab_assign(any(), integer(), any(), any(), any(), integer(), any(), integer(), any(), any()) -> any().
xa_be_a64_ab_assign(Cands, TchM, Fdef, Luse, V, N, Lpos, R, Km, Pins) ->
    case ((Cands =:= nil orelse Cands =:= []) orelse (R >= 16)) of
        true -> al_cons(Km, lists:reverse(Pins));
        false -> case (not ((TchM band al_wrap((1 bsl (R band 63)))) =:= 0)) of
            true -> xa_be_a64_ab_assign(Cands, TchM, Fdef, Luse, V, N, Lpos, al_wrap((R + 1)), Km, Pins);
            false -> C = al_car(Cands),
            K = al_nth(0, C),
            Op = al_nth(1, C),
            Base = al_nth(2, C),
            Disp = al_nth(3, C),
            Fd = case maps:is_key(Base, Fdef) of
                true -> maps:get(Base, Fdef, nil);
                false -> N
            end,
            Lu = case maps:is_key(Base, Luse) of
                true -> maps:get(Base, Luse, nil);
                false -> -1
            end,
            Ok = case (Fd > Lu) of
                true ->
                    case (Fd >= N) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_be_a64_ab_no_backedge_p(V, Fd, N, Fd, Lpos)
                    end;
                false -> nil
            end,
            case (not al_truthy(Ok)) of
                true -> xa_be_a64_ab_assign(al_cdr(Cands), TchM, Fdef, Luse, V, N, Lpos, R, Km, Pins);
                false ->
                    xa_be_a64_ab_assign(
                        al_cdr(Cands),
                        (TchM bor al_wrap((1 bsl (R band 63)))),
                        Fdef,
                        Luse,
                        V,
                        N,
                        Lpos,
                        al_wrap((R + 1)),
                        al_put(Km, K, R),
                        al_cons([Op, R, Base, Disp], Pins)
                    )
            end
        end
    end.

%% Emit rewritten call-free function `v[0..n)` inserting hoisted `pins` at `ins-pos` and replacing `pos-m` uses.
% local
% -spec xa_be_a64_ab_emit(any(), integer(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_be_a64_ab_emit(V, I, N, InsPos, Pins, Km, PosM, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            A0 = case (I =:= InsPos) of
                true -> xa_rev_prepend(Pins, Acc);
                false -> Acc
            end,
            case (maps:is_key(I, PosM) andalso
                maps:is_key(maps:get(I, PosM, nil), Km) andalso
                (al_wrap((I + 1)) < N)) of
                true ->
                    Nx = al_at(V, al_wrap((I + 1))),
                    Rt = maps:get(maps:get(I, PosM, nil), Km, nil),
                    xa_be_a64_ab_emit(
                        V,
                        al_wrap((I + 2)),
                        N,
                        InsPos,
                        Pins,
                        Km,
                        PosM,
                        al_cons([al_car(Nx), al_nth(1, Nx), Rt, al_nth(3, Nx), al_nth(4, Nx)], A0)
                    );
                false -> xa_be_a64_ab_emit(V, al_wrap((I + 1)), N, InsPos, Pins, Km, PosM, al_cons(al_at(V, I), A0))
            end
    end.

%% Hoist repeated `add/sub x16, arg, #disp` in frameless call-free functions into unused caller-saved `x9..x15` (100% veneer-safe).
xa_be_a64_pp_hoist_arg_base(Ir, LblM, LinM, CallUseM, SingleRetP, RawMvP) ->
    V = xa_air_list_to_vec(Ir),
    N = al_len(V),
    Ipos = xa_be_a64_ab_ins_pos(V, N),
    case ((N < 8) orelse (Ipos < 0)) of
        true -> Ir;
        false ->
            Sc = xa_be_a64_ab_scan(V, 0, N, LblM, LinM, CallUseM, SingleRetP, RawMvP, 0, #{}, #{}, #{}, #{}, nil),
            case (Sc =:= nil orelse Sc =:= []) of
                true -> Ir;
                false ->
                    Ix = xa_be_a64_lh_index(V, 0, N, #{}, #{}),
                    As = xa_be_a64_ab_assign(
                        lists:reverse(al_nth(5, Sc)),
                        al_nth(0, Sc),
                        al_nth(1, Sc),
                        al_nth(2, Sc),
                        V,
                        N,
                        al_car(Ix),
                        9,
                        #{},
                        nil
                    ),
                    Km = al_car(As),
                    Pins = al_cdr(As),
                    case (Pins =:= nil orelse Pins =:= []) of
                        true -> Ir;
                        false -> xa_be_a64_ab_emit(V, 0, N, Ipos, Pins, Km, al_nth(4, Sc), nil)
                    end
            end
    end.

%% Fold paired `movz`/`movn` constants (`a`, `b` differing by `-a`, `~a`, or `a+1`) + `csel` into `csneg`/`csinv`/`csinc`, or nil.
% local
xa_be_a64_peep_fold_csel_imm_op(Ins, O0, Csel) ->
    Op0 = al_car(Ins),
    Op1 = al_car(O0),
    A = al_nth(1, Ins),
    V = al_nth(2, Ins),
    Sh0 = al_nth(3, Ins),
    B = al_nth(1, O0),
    V2 = al_nth(2, O0),
    Sh1 = al_nth(3, O0),
    Dst = al_nth(1, Csel),
    R1 = al_nth(2, Csel),
    R2 = al_nth(3, Csel),
    Cc = al_nth(4, Csel),
    case (not ((A >= 0) andalso
        (A =< 25) andalso
        (B >= 0) andalso
        (B =< 25) andalso
        (not (A =:= B)) andalso
        (Sh0 =:= 0) andalso
        (Sh1 =:= 0) andalso
        (xa_be_a64_cc_code(Cc) < 14))) of
        true -> nil;
        false ->
            Cop = case ((Op0 =:= movz) andalso (Op1 =:= movn) andalso (V > 0) andalso (V2 =:= al_wrap((V - 1)))) of
                true -> csneg;
                false -> case ((Op0 =:= movz) andalso (Op1 =:= movn) andalso (V2 =:= V)) of
                    true -> csinv;
                    false -> case ((Op0 =:= movz) andalso (Op1 =:= movz) andalso (V2 =:= al_wrap((V + 1)))) of
                        true -> csinc;
                        false -> case ((Op0 =:= movn) andalso (Op1 =:= movz) andalso (V2 =:= al_wrap((V + 1)))) of
                            true -> csneg;
                            false -> case ((Op0 =:= movn) andalso (Op1 =:= movz) andalso (V2 =:= V)) of
                                true -> csinv;
                                false -> case ((Op0 =:= movn) andalso (Op1 =:= movn) andalso (V > 0) andalso (V2 =:= al_wrap((V - 1)))) of
                                    true -> csinc;
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end,
            case (Cop =:= nil orelse Cop =:= []) of
                true -> nil;
                false -> case ((R1 =:= A) andalso (R2 =:= B)) of
                    true -> [Cop, Dst, A, A, Cc];
                    false -> case ((R1 =:= B) andalso (R2 =:= A)) of
                        true -> [Cop, Dst, A, A, xa_be_a64_invert_cc(Cc)];
                        false -> nil
                    end
                end
            end
    end.

%% Fold 3/4-insn `neg-r`/`mvn-r`/`add-i 1` + pure `cmp` + `csel` and paired `movz`/`movn` + `[pure cmp]` + `csel` into `csneg`/`csinv`/`csinc`.
xa_be_a64_peep_fold_csel_fuse3(Ins, Out, Lout) ->
    Op = al_car(Ins),
    O0 = al_car(Out),
    O1 = al_car(al_cdr(Out)),
    TailOut = al_cdr(al_cdr(Out)),
    TailLout = al_cdr(al_cdr(Lout)),
    Laft = al_car(al_cdr(Lout)),
    case ((Op =:= 'neg-r') orelse (Op =:= 'mvn-r') orelse (Op =:= 'add-i')) of
        true -> D = al_nth(1, Ins),
        case ((D >= 0) andalso
            (D =< 25) andalso
            al_truthy(xa_be_a64_peep_pure_cmp_p(al_car(O0))) andalso
            (al_car(O1) =:= csel) andalso
            ((xa_be_a64_peep_live_ud(O0, 0, 0, nil) band xa_be_a64_peep_gbit(D)) =:= 0) andalso
            ((al_nth(1, O1) =:= D) orelse ((Laft band xa_be_a64_peep_gbit(D)) =:= 0))) of
            true ->
                Fused = xa_be_a64_peep_fold_csel_op(Ins, O1),
                case (Fused =:= nil orelse Fused =:= []) of
                    true -> nil;
                    false -> [cselcmp, O0, Fused, TailOut, TailLout, Laft]
                end;
            false -> nil
        end;
        false -> case (((Op =:= movz) orelse (Op =:= movn)) andalso
            ((al_car(O0) =:= movz) orelse (al_car(O0) =:= movn))) of
            true -> B = al_nth(1, O0),
            case ((B >= 0) andalso
                (B =< 25) andalso
                (al_car(O1) =:= csel) andalso
                ((al_nth(1, O1) =:= B) orelse ((Laft band xa_be_a64_peep_gbit(B)) =:= 0))) of
                true -> Fused_1 = xa_be_a64_peep_fold_csel_imm_op(Ins, O0, O1),
                case (Fused_1 =:= nil orelse Fused_1 =:= []) of
                    true -> nil;
                    false -> [cselimm, Ins, Fused_1, TailOut, TailLout, Laft]
                end;
                false -> case ((B >= 0) andalso
                    (B =< 25) andalso
                    al_truthy(xa_be_a64_peep_pure_cmp_p(al_car(O1))) andalso
                    (is_list(TailOut) andalso TailOut =/= []) andalso
                    (al_car(al_car(TailOut)) =:= csel) andalso
                    ((xa_be_a64_peep_live_ud(O1, 0, 0, nil) band xa_be_a64_peep_gbit(B)) =:= 0) andalso
                    al_truthy(begin
                        O2 = al_car(TailOut),
                        LAft2 = al_car(TailLout),
                        ((al_nth(1, O2) =:= B) orelse ((LAft2 band xa_be_a64_peep_gbit(B)) =:= 0))
                    end)) of
                    true -> O2_1 = al_car(TailOut),
                    Fused_2 = xa_be_a64_peep_fold_csel_imm_op(Ins, O0, O2_1),
                    case (Fused_2 =:= nil orelse Fused_2 =:= []) of
                        true -> nil;
                        false ->
                            LAft2_1 = al_car(TailLout),
                            Ud2 = xa_be_a64_peep_live_ud(Fused_2, 0, 0, nil),
                            LBef2 = ((LAft2_1 band (536870911 bxor (Ud2 bsr 29))) bor (Ud2 band 536870911)),
                            [cselimm4, Ins, O1, al_cons(Fused_2, al_cdr(TailOut)), TailLout, LBef2]
                    end;
                    false -> nil
                end
            end;
            false -> nil
        end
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

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


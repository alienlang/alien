% [Alien pure view (erlang) | 93 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_x64_lv_arity_use_mask/1, xa_be_x64_lv_call_use_mask/2, xa_be_x64_lv_get/2, xa_be_x64_lv_step/6, xa_be_x64_lv_body_ud/4, xa_be_x64_lv_split/10, xa_be_x64_lv_prep_blks/5, xa_be_x64_lv_solve/2, xa_be_x64_lv_dead_def_p/2, xa_be_x64_lv_retarget_prod/4, xa_be_x64_lv_retarget_rmw/3, xa_be_x64_lv_prod_use_mask/1, xa_be_x64_lv_fold_lea_mem/4, xa_be_x64_lv_lea_dies_p/3, xa_be_x64_lv_transp_touches_p/2, xa_be_x64_lv_cmov_transp_p/1, xa_be_x64_lv_find_cmov_post/4, xa_be_x64_lv_find_cmov_pre/5, xa_be_x64_lv_prepend_rewritten/8, xa_be_x64_lv_sc_rw_mask/2, xa_be_x64_lv_pick_free_sc/3, xa_be_x64_lv_sc_find/6, xa_be_x64_lv_try_mov_next/11, xa_be_x64_lv_try_mov_next2/12, xa_be_x64_lv_straight_rw_mask/1, xa_be_x64_lv_tgt_in/3, xa_be_x64_lv_rewrite_blk/11, xa_be_x64_lv_rw_setcc/9, xa_be_x64_lv_rw_mov/11, xa_be_x64_lv_rw_mov_subst/5, xa_be_x64_liveness_opt_r3/6, xa_be_x64_liveness_opt_r2/5, xa_be_x64_liveness_opt_ex/4, xa_be_x64_liveness_opt/1, xa_be_x64_stub_scan/5, xa_be_x64_post_peep_raw_opts/3, xa_be_x64_post_peep_raw/1, xa_be_x64_compact_raw_frame/5, xa_be_x64_xs_class/1, xa_be_x64_xs_scalar_ir_p/2, xa_be_x64_xs_ud/1, xa_be_x64_xs_live_before/2, xa_be_x64_xs_dst/1, xa_be_x64_xs_pure_def_p/1, xa_be_x64_xs_retarget/2, xa_be_x64_xs_pair_rw/3, xa_be_x64_xs_bwd_pair/5, xa_be_x64_xs_bwd/4, xa_be_x64_xs_kill_reg/3, xa_be_x64_xs_kill_eq/3, xa_be_x64_xs_kill_slot/4, xa_be_x64_xs_slot_get/2, xa_be_x64_xs_eq_p/3, xa_be_x64_lv_fold_const_swap/10, xa_be_x64_lv_rw_lea/11, xa_be_x64_xs_frame_write/1, xa_be_x64_xs_fwd_step/4, xa_be_x64_xs_fwd/5, xa_be_x64_xs_peep/4]).

%% Map a known fixed call arity `k` (0..5) to the SysV GPR argument mask plus `r10`, `rsp`, `rbp`, `r12`, `r13`.
xa_be_x64_lv_arity_use_mask(K) ->
    case K of
        0 -> 13360;
        1 -> 13488;
        2 -> 13552;
        3 -> 13556;
        4 -> 13558;
        5 -> 13814;
        _ -> 14326
    end.

%% Return the exact conservative GPR use mask read by a direct call to `tgt` (using `call-arity-m` and known RT ABIs).
xa_be_x64_lv_call_use_mask(Tgt, CallArityM) ->
    Arity = case (CallArityM =:= nil orelse CallArityM =:= []) of
        true -> nil;
        false -> maps:get(Tgt, CallArityM, nil)
    end,
    case ((Tgt =:= "rt_tail_guard_chk") orelse (Tgt =:= "rt_tail_guard")) of
        true -> 65535;
        false -> case (not (Arity =:= nil orelse Arity =:= [])) of
            true -> xa_be_x64_lv_arity_use_mask(Arity);
            false -> case (is_list(Tgt) andalso (al_len(Tgt) >= 4) andalso al_truthy(string_eq_at(Tgt, 0, "rt_"))) of
                true -> case ((Tgt =:= "rt_prim_oob") orelse
                    (Tgt =:= "rt_prim_oob_val") orelse
                    (Tgt =:= "rt_gc_oom") orelse
                    (Tgt =:= "rt_sandbox_fuel_err") orelse
                    (Tgt =:= "rt_sb_stack_err") orelse
                    (Tgt =:= "rt_err_catch_depth")) of
                    true -> 13360;
                    false -> case (Tgt =:= "rt_fatal_str") of
                        true -> 13488;
                        false -> case al_truthy(xa_be_x64_rt_variadic_p(Tgt)) of
                            true -> 13552;
                            false -> case ((Tgt =:= "rt_err_type") orelse
                                (Tgt =:= "rt_err_pair") orelse
                                (Tgt =:= "rt_err_not_num") orelse
                                (Tgt =:= "rt_err_i64_val") orelse
                                (Tgt =:= "rt_err_arity") orelse
                                (Tgt =:= "rt_err_i64raw_ovf") orelse
                                (Tgt =:= "rt_err_not_str") orelse
                                (Tgt =:= "rt_err_not_vec") orelse
                                (Tgt =:= "rt_err_not_map") orelse
                                (Tgt =:= "rt_err_not_slice") orelse
                                (Tgt =:= "rt_err_notfn") orelse
                                (Tgt =:= "rt_err_expects")) of
                                true -> 13552;
                                false -> Rk = xa_be_x64_rt_fixed_arity_1(Tgt),
                                case (Rk >= 0) of
                                    true -> xa_be_x64_lv_arity_use_mask(Rk);
                                    false -> 14326
                                end
                            end
                        end
                    end
                end;
                false -> case (is_list(Tgt) andalso (al_len(Tgt) >= 4) andalso al_truthy(string_eq_at(Tgt, 0, "xfn_"))) of
                    true -> 14326;
                    false -> 14327
                end
            end
        end
    end.

%% A lane of -1 was never written. Some cold-call root checks distinguish an absent lane from an explicit zero.
xa_be_x64_lv_get(LiveIn, Bid) ->
    V = al_at(LiveIn, Bid),
    case (V < 0) of
        true -> nil;
        false -> V
    end.

%% Compute the 17-bit liveness mask (bits 0..15 = GPRs, bit 16 = RFLAGS) immediately BEFORE `ins` given `live` after.
%% Conservatively over-approximates reads and under-approximates defs for every x86-64 IR opcode 0..176. A call also
%% reads the GC root registers rbx/r14/r15 (49160): a callee saves them into GC-scanned slots, so the nil scrub of a
%% dead arena pointer before `rt_arena_exit` (xa-be-x64-emit-arena-exit) must never be deleted as a dead def.
xa_be_x64_lv_step(Ins, Live, LblToBid, LiveInM, CallArityM, RetMask) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 51; AlCase_1 =:= 191; AlCase_1 =:= 75; AlCase_1 =:= 186 -> Live;
        AlCase_2 when AlCase_2 =:= 5; AlCase_2 =:= 6 -> Tgt = al_nth(2, Ins),
        Tbid = maps:get(Tgt, LblToBid, nil),
        TRaw = case (Tbid =:= nil orelse Tbid =:= []) of
            true -> nil;
            false -> xa_be_x64_lv_get(LiveInM, Tbid)
        end,
        TIn = case (not (Tbid =:= nil orelse Tbid =:= [])) of
            true -> case (TRaw =:= nil orelse TRaw =:= []) of
                true -> 0;
                false -> TRaw
            end;
            false -> case (Tgt =:= "rt_sb_stack_err") of
                true -> 13360;
                false -> 65535
            end
        end,
        (Live bor (65536 bor TIn));
        AlCase_3 when AlCase_3 =:= 7; AlCase_3 =:= 8 -> Tgt_1 = al_car(al_cdr(Ins)),
        Tbid_1 = maps:get(Tgt_1, LblToBid, nil),
        case (not (Tbid_1 =:= nil orelse Tbid_1 =:= [])) of
            true ->
                Tr = xa_be_x64_lv_get(LiveInM, Tbid_1),
                case (Tr =:= nil orelse Tr =:= []) of
                    true -> 0;
                    false -> Tr
                end;
            false -> ((RetMask band 49160) bor xa_be_x64_lv_call_use_mask(Tgt_1, CallArityM))
        end;
        21 -> RetMask;
        60 -> 65535;
        9 -> Tgt_2 = al_car(al_cdr(Ins)),
        case (Tgt_2 =:= "rt_tail_guard_chk") of
            true -> 65535;
            false -> ((Live band 61496) bor (49160 bor xa_be_x64_lv_call_use_mask(Tgt_2, CallArityM)))
        end;
        59 -> ((Live band 61496) bor (63486 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))));
        1 -> ((Live band (131071 bxor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        AlCase_4 when AlCase_4 =:= 2; AlCase_4 =:= 14; AlCase_4 =:= 38; AlCase_4 =:= 135; AlCase_4 =:= 143; AlCase_4 =:= 245 -> ((Live band (131071 bxor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        AlCase_5 when AlCase_5 =:= 3; AlCase_5 =:= 39; AlCase_5 =:= 136; AlCase_5 =:= 144 -> (Live bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))));
        AlCase_6 when AlCase_6 =:= 4; AlCase_6 =:= 15; AlCase_6 =:= 16; AlCase_6 =:= 70; AlCase_6 =:= 80; AlCase_6 =:= 84; AlCase_6 =:= 93; AlCase_6 =:= 132 -> (Live band (131071 bxor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))));
        AlCase_7 when AlCase_7 =:= 10; AlCase_7 =:= 13 -> ((Live band 65535) bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))));
        AlCase_8 when AlCase_8 =:= 11; AlCase_8 =:= 12; AlCase_8 =:= 31; AlCase_8 =:= 32; AlCase_8 =:= 33 -> Db = al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))),
        case al_truthy(xa_peep_nop_p(Ins)) of
            true -> (Live bor Db);
            false -> ((Live band 65535) bor Db)
        end;
        AlCase_9 when AlCase_9 =:= 17; AlCase_9 =:= 71; AlCase_9 =:= 79; AlCase_9 =:= 92 -> (Live bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        18 -> (Live bor (16 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))));
        19 -> ((Live band (131071 bxor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))))) bor 16);
        20 -> (Live bor 16);
        AlCase_10 when AlCase_10 =:= 22; AlCase_10 =:= 28 -> ((Live band 65535) bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))));
        AlCase_11 when AlCase_11 =:= 23; AlCase_11 =:= 24; AlCase_11 =:= 25; AlCase_11 =:= 26 -> ((Live band 65535) bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))));
        AlCase_12 when AlCase_12 =:= 27; AlCase_12 =:= 163 -> D = al_car(al_cdr(Ins)),
        S = al_nth(2, Ins),
        case (D =:= S) of
            true -> (Live band (131071 bxor (65536 bor al_wrap((1 bsl (D band 63))))));
            false -> ((Live band 65535) bor (al_wrap((1 bsl (D band 63))) bor al_wrap((1 bsl (S band 63)))))
        end;
        AlCase_13 when AlCase_13 =:= 29; AlCase_13 =:= 30 -> (Live bor (65536 bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))))));
        AlCase_14 when AlCase_14 =:= 34; AlCase_14 =:= 35; AlCase_14 =:= 36; AlCase_14 =:= 61; AlCase_14 =:= 62; AlCase_14 =:= 137; AlCase_14 =:= 183; AlCase_14 =:= 138; AlCase_14 =:= 207; AlCase_14 =:= 141 -> (Live bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))));
        37 -> (Live bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))));
        AlCase_15 when AlCase_15 =:= 40; AlCase_15 =:= 42; AlCase_15 =:= 44; AlCase_15 =:= 187; AlCase_15 =:= 120; AlCase_15 =:= 148; AlCase_15 =:= 246; AlCase_15 =:= 247 -> ((Live band (131071 bxor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))))) bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))));
        AlCase_16 when AlCase_16 =:= 41; AlCase_16 =:= 43; AlCase_16 =:= 45; AlCase_16 =:= 188; AlCase_16 =:= 190; AlCase_16 =:= 248 -> (Live bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))))));
        AlCase_17 when AlCase_17 =:= 196; AlCase_17 =:= 197; AlCase_17 =:= 210 -> (Live bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))));
        211 -> (Live bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))));
        52 -> ((Live band (131071 bxor 4)) bor 1);
        AlCase_18 when AlCase_18 =:= 54; AlCase_18 =:= 55 -> (Live bor 194);
        AlCase_19 when AlCase_19 =:= 243; AlCase_19 =:= 244 -> (Live bor 131);
        AlCase_20 when AlCase_20 =:= 56; AlCase_20 =:= 77; AlCase_20 =:= 78; AlCase_20 =:= 189; AlCase_20 =:= 139 -> ((Live band (131071 bxor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        AlCase_21 when AlCase_21 =:= 57; AlCase_21 =:= 58; AlCase_21 =:= 67 -> (Live bor (2 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))));
        AlCase_22 when AlCase_22 =:= 63; AlCase_22 =:= 64 -> ((Live band (131071 bxor 5)) bor (1 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))));
        AlCase_23 when AlCase_23 =:= 65; AlCase_23 =:= 66; AlCase_23 =:= 238 -> (Live bor (5 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))));
        68 -> (Live band (131071 bxor 5));
        69 -> ((Live band (131071 bxor (65536 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        AlCase_24 when AlCase_24 =:= 72; AlCase_24 =:= 73 -> (Live bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))));
        74 -> ((Live band 65535) bor (1 bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))))));
        76 -> (Live bor (65536 bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))))));
        140 -> (Live bor (65536 bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))));
        142 -> (Live bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))));
        145 -> ((Live band (131071 bxor al_wrap((1 bsl (al_nth(2, Ins) band 63))))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))));
        150 -> Live;
        91 -> (Live band 65535);
        AlCase_25 when AlCase_25 =:= 81; AlCase_25 =:= 95; AlCase_25 =:= 97; AlCase_25 =:= 106; AlCase_25 =:= 111; AlCase_25 =:= 114; AlCase_25 =:= 121; AlCase_25 =:= 126; AlCase_25 =:= 127; AlCase_25 =:= 134; AlCase_25 =:= 171 -> (Live bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        AlCase_26 when AlCase_26 =:= 96; AlCase_26 =:= 98; AlCase_26 =:= 107; AlCase_26 =:= 115; AlCase_26 =:= 122; AlCase_26 =:= 128; AlCase_26 =:= 151 -> (Live bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))));
        AlCase_27 when AlCase_27 =:= 82; AlCase_27 =:= 83; AlCase_27 =:= 85; AlCase_27 =:= 86; AlCase_27 =:= 87; AlCase_27 =:= 88; AlCase_27 =:= 89; AlCase_27 =:= 90; AlCase_27 =:= 94; AlCase_27 =:= 99; AlCase_27 =:= 100; AlCase_27 =:= 101; AlCase_27 =:= 102; AlCase_27 =:= 105; AlCase_27 =:= 108; AlCase_27 =:= 109; AlCase_27 =:= 110; AlCase_27 =:= 112; AlCase_27 =:= 113; AlCase_27 =:= 116; AlCase_27 =:= 117; AlCase_27 =:= 118; AlCase_27 =:= 119; AlCase_27 =:= 123; AlCase_27 =:= 124; AlCase_27 =:= 125; AlCase_27 =:= 129; AlCase_27 =:= 130; AlCase_27 =:= 131; AlCase_27 =:= 133; AlCase_27 =:= 152; AlCase_27 =:= 153; AlCase_27 =:= 154; AlCase_27 =:= 155; AlCase_27 =:= 156; AlCase_27 =:= 157; AlCase_27 =:= 158; AlCase_27 =:= 159; AlCase_27 =:= 160; AlCase_27 =:= 161; AlCase_27 =:= 162; AlCase_27 =:= 164; AlCase_27 =:= 165; AlCase_27 =:= 166; AlCase_27 =:= 167; AlCase_27 =:= 168; AlCase_27 =:= 169; AlCase_27 =:= 170; AlCase_27 =:= 172; AlCase_27 =:= 173; AlCase_27 =:= 174; AlCase_27 =:= 175; AlCase_27 =:= 176; AlCase_27 =:= 179; AlCase_27 =:= 180; AlCase_27 =:= 181; AlCase_27 =:= 184; AlCase_27 =:= 185; AlCase_27 =:= 192; AlCase_27 =:= 193; AlCase_27 =:= 194; AlCase_27 =:= 195; AlCase_27 =:= 198; AlCase_27 =:= 199; AlCase_27 =:= 200; AlCase_27 =:= 201; AlCase_27 =:= 202; AlCase_27 =:= 203; AlCase_27 =:= 204; AlCase_27 =:= 205; AlCase_27 =:= 206; AlCase_27 =:= 208; AlCase_27 =:= 209; AlCase_27 =:= 212; AlCase_27 =:= 213; AlCase_27 =:= 214; AlCase_27 =:= 215; AlCase_27 =:= 216; AlCase_27 =:= 217; AlCase_27 =:= 218; AlCase_27 =:= 219; AlCase_27 =:= 220; AlCase_27 =:= 221; AlCase_27 =:= 222; AlCase_27 =:= 223; AlCase_27 =:= 224; AlCase_27 =:= 225; AlCase_27 =:= 226 -> Live;
        _ -> 131071
    end.

%% Summarize reversed straight-line IR (calls read the GC roots just as in `lv-step`).
%% Return packed `(use | kill << 17)`, or pair it with the unconsumed tail at the first conditional branch.
xa_be_x64_lv_body_ud(RevBody, U, K, CallArityM) ->
    case (RevBody =:= nil orelse RevBody =:= []) of
        true -> (U bor al_wrap((K bsl 17)));
        false ->
            Ins = al_car(RevBody),
            Op = al_car(Ins),
            Rem = al_cdr(RevBody),
            case Op of
                AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6 -> al_cons((U bor al_wrap((K bsl 17))), RevBody);
                AlCase_2 when AlCase_2 =:= 0; AlCase_2 =:= 51; AlCase_2 =:= 191; AlCase_2 =:= 75; AlCase_2 =:= 186; AlCase_2 =:= 150; AlCase_2 =:= 82; AlCase_2 =:= 83; AlCase_2 =:= 85; AlCase_2 =:= 86; AlCase_2 =:= 87; AlCase_2 =:= 88; AlCase_2 =:= 89; AlCase_2 =:= 90; AlCase_2 =:= 94; AlCase_2 =:= 99; AlCase_2 =:= 100; AlCase_2 =:= 101; AlCase_2 =:= 102; AlCase_2 =:= 105; AlCase_2 =:= 108; AlCase_2 =:= 109; AlCase_2 =:= 110; AlCase_2 =:= 112; AlCase_2 =:= 113; AlCase_2 =:= 116; AlCase_2 =:= 117; AlCase_2 =:= 118; AlCase_2 =:= 119; AlCase_2 =:= 123; AlCase_2 =:= 124; AlCase_2 =:= 125; AlCase_2 =:= 129; AlCase_2 =:= 130; AlCase_2 =:= 131; AlCase_2 =:= 133; AlCase_2 =:= 152; AlCase_2 =:= 153; AlCase_2 =:= 154; AlCase_2 =:= 155; AlCase_2 =:= 156; AlCase_2 =:= 157; AlCase_2 =:= 158; AlCase_2 =:= 159; AlCase_2 =:= 160; AlCase_2 =:= 161; AlCase_2 =:= 162; AlCase_2 =:= 164; AlCase_2 =:= 165; AlCase_2 =:= 166; AlCase_2 =:= 167; AlCase_2 =:= 168; AlCase_2 =:= 169; AlCase_2 =:= 170; AlCase_2 =:= 172; AlCase_2 =:= 173; AlCase_2 =:= 174; AlCase_2 =:= 175; AlCase_2 =:= 176; AlCase_2 =:= 179; AlCase_2 =:= 180; AlCase_2 =:= 181; AlCase_2 =:= 184; AlCase_2 =:= 185; AlCase_2 =:= 192; AlCase_2 =:= 193; AlCase_2 =:= 194; AlCase_2 =:= 195; AlCase_2 =:= 198; AlCase_2 =:= 199; AlCase_2 =:= 200; AlCase_2 =:= 201; AlCase_2 =:= 202; AlCase_2 =:= 203; AlCase_2 =:= 204; AlCase_2 =:= 205; AlCase_2 =:= 206; AlCase_2 =:= 208; AlCase_2 =:= 209; AlCase_2 =:= 212; AlCase_2 =:= 213; AlCase_2 =:= 214; AlCase_2 =:= 215; AlCase_2 =:= 216; AlCase_2 =:= 217; AlCase_2 =:= 218; AlCase_2 =:= 219; AlCase_2 =:= 220; AlCase_2 =:= 221; AlCase_2 =:= 222; AlCase_2 =:= 223; AlCase_2 =:= 224; AlCase_2 =:= 225; AlCase_2 =:= 226 -> xa_be_x64_lv_body_ud(Rem, U, K, CallArityM);
                9 -> Tgt = al_car(al_cdr(Ins)),
                case (Tgt =:= "rt_tail_guard_chk") of
                    true -> xa_be_x64_lv_body_ud(Rem, 65535, (K bor 65536), CallArityM);
                    false ->
                        xa_be_x64_lv_body_ud(
                            Rem,
                            ((U band 61496) bor (49160 bor xa_be_x64_lv_call_use_mask(Tgt, CallArityM))),
                            (K bor 69575),
                            CallArityM
                        )
                end;
                59 -> xa_be_x64_lv_body_ud(
                    Rem,
                    ((U band 61496) bor (63486 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))))),
                    (K bor 69575),
                    CallArityM
                );
                AlCase_3 when AlCase_3 =:= 1; AlCase_3 =:= 2; AlCase_3 =:= 14; AlCase_3 =:= 38; AlCase_3 =:= 56; AlCase_3 =:= 77; AlCase_3 =:= 78; AlCase_3 =:= 189; AlCase_3 =:= 135; AlCase_3 =:= 139; AlCase_3 =:= 143; AlCase_3 =:= 245 -> Db = al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))),
                xa_be_x64_lv_body_ud(
                    Rem,
                    ((U band (131071 bxor Db)) bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))),
                    (K bor Db),
                    CallArityM
                );
                AlCase_4 when AlCase_4 =:= 3; AlCase_4 =:= 39; AlCase_4 =:= 136; AlCase_4 =:= 144; AlCase_4 =:= 72; AlCase_4 =:= 73 -> xa_be_x64_lv_body_ud(
                    Rem,
                    (U bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))))),
                    K,
                    CallArityM
                );
                AlCase_5 when AlCase_5 =:= 4; AlCase_5 =:= 15; AlCase_5 =:= 16; AlCase_5 =:= 70; AlCase_5 =:= 80; AlCase_5 =:= 84; AlCase_5 =:= 93; AlCase_5 =:= 132 -> Db_1 = al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))),
                xa_be_x64_lv_body_ud(Rem, (U band (131071 bxor Db_1)), (K bor Db_1), CallArityM);
                AlCase_6 when AlCase_6 =:= 10; AlCase_6 =:= 13 -> xa_be_x64_lv_body_ud(
                    Rem,
                    ((U band 65535) bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))),
                    (K bor 65536),
                    CallArityM
                );
                AlCase_7 when AlCase_7 =:= 11; AlCase_7 =:= 12; AlCase_7 =:= 31; AlCase_7 =:= 32; AlCase_7 =:= 33 -> Db_2 = al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))),
                case al_truthy(xa_peep_nop_p(Ins)) of
                    true -> xa_be_x64_lv_body_ud(Rem, (U bor Db_2), K, CallArityM);
                    false -> xa_be_x64_lv_body_ud(Rem, ((U band 65535) bor Db_2), (K bor 65536), CallArityM)
                end;
                AlCase_8 when AlCase_8 =:= 17; AlCase_8 =:= 71; AlCase_8 =:= 79; AlCase_8 =:= 92 -> xa_be_x64_lv_body_ud(Rem, (U bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))), K, CallArityM);
                18 -> xa_be_x64_lv_body_ud(
                    Rem,
                    (U bor (16 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))))),
                    K,
                    CallArityM
                );
                19 -> Db_3 = al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))),
                xa_be_x64_lv_body_ud(Rem, ((U band (131071 bxor Db_3)) bor 16), (K bor Db_3), CallArityM);
                20 -> xa_be_x64_lv_body_ud(Rem, (U bor 16), K, CallArityM);
                AlCase_9 when AlCase_9 =:= 22; AlCase_9 =:= 23; AlCase_9 =:= 24; AlCase_9 =:= 25; AlCase_9 =:= 26; AlCase_9 =:= 28 -> xa_be_x64_lv_body_ud(
                    Rem,
                    ((U band 65535) bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))))),
                    (K bor 65536),
                    CallArityM
                );
                AlCase_10 when AlCase_10 =:= 27; AlCase_10 =:= 163 -> D = al_car(al_cdr(Ins)),
                S = al_nth(2, Ins),
                case (D =:= S) of
                    true ->
                        Db_4 = (65536 bor al_wrap((1 bsl (D band 63)))),
                        xa_be_x64_lv_body_ud(Rem, (U band (131071 bxor Db_4)), (K bor Db_4), CallArityM);
                    false ->
                        xa_be_x64_lv_body_ud(
                            Rem,
                            ((U band 65535) bor (al_wrap((1 bsl (D band 63))) bor al_wrap((1 bsl (S band 63))))),
                            (K bor 65536),
                            CallArityM
                        )
                end;
                AlCase_11 when AlCase_11 =:= 29; AlCase_11 =:= 30 -> xa_be_x64_lv_body_ud(
                    Rem,
                    (U bor (65536 bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))))),
                    K,
                    CallArityM
                );
                AlCase_12 when AlCase_12 =:= 34; AlCase_12 =:= 35; AlCase_12 =:= 36; AlCase_12 =:= 61; AlCase_12 =:= 62; AlCase_12 =:= 137; AlCase_12 =:= 183; AlCase_12 =:= 138; AlCase_12 =:= 207 -> xa_be_x64_lv_body_ud(Rem, (U bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))), K, CallArityM);
                141 -> D_1 = al_car(al_cdr(Ins)),
                case ((is_list(Rem) andalso Rem =/= []) andalso
                    (al_car(al_car(Rem)) =:= 140) andalso
                    (al_nth(2, al_car(Rem)) =:= D_1)) of
                    true ->
                        Db_5 = al_wrap((1 bsl (D_1 band 63))),
                        xa_be_x64_lv_body_ud(al_cdr(Rem), ((U band (131071 bxor Db_5)) bor 65536), (K bor Db_5), CallArityM);
                    false -> xa_be_x64_lv_body_ud(Rem, (U bor al_wrap((1 bsl (D_1 band 63)))), K, CallArityM)
                end;
                AlCase_13 when AlCase_13 =:= 142; AlCase_13 =:= 96; AlCase_13 =:= 98; AlCase_13 =:= 107; AlCase_13 =:= 115; AlCase_13 =:= 122; AlCase_13 =:= 128; AlCase_13 =:= 151 -> xa_be_x64_lv_body_ud(Rem, (U bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))), K, CallArityM);
                37 -> xa_be_x64_lv_body_ud(
                    Rem,
                    (U bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))))),
                    K,
                    CallArityM
                );
                AlCase_14 when AlCase_14 =:= 40; AlCase_14 =:= 42; AlCase_14 =:= 44; AlCase_14 =:= 187; AlCase_14 =:= 120; AlCase_14 =:= 148; AlCase_14 =:= 246; AlCase_14 =:= 247 -> Db_6 = al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))),
                xa_be_x64_lv_body_ud(
                    Rem,
                    ((U band (131071 bxor Db_6)) bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))))),
                    (K bor Db_6),
                    CallArityM
                );
                AlCase_15 when AlCase_15 =:= 41; AlCase_15 =:= 43; AlCase_15 =:= 45; AlCase_15 =:= 188; AlCase_15 =:= 190; AlCase_15 =:= 248 -> xa_be_x64_lv_body_ud(
                    Rem,
                    (U bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))))),
                    K,
                    CallArityM
                );
                52 -> xa_be_x64_lv_body_ud(Rem, ((U band (131071 bxor 4)) bor 1), (K bor 4), CallArityM);
                AlCase_16 when AlCase_16 =:= 54; AlCase_16 =:= 55 -> xa_be_x64_lv_body_ud(Rem, (U bor 194), K, CallArityM);
                AlCase_17 when AlCase_17 =:= 243; AlCase_17 =:= 244 -> xa_be_x64_lv_body_ud(Rem, (U bor 131), K, CallArityM);
                AlCase_18 when AlCase_18 =:= 57; AlCase_18 =:= 58; AlCase_18 =:= 67 -> xa_be_x64_lv_body_ud(
                    Rem,
                    (U bor (2 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))))),
                    K,
                    CallArityM
                );
                AlCase_19 when AlCase_19 =:= 63; AlCase_19 =:= 64 -> xa_be_x64_lv_body_ud(
                    Rem,
                    ((U band (131071 bxor 5)) bor (1 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))))),
                    (K bor 5),
                    CallArityM
                );
                AlCase_20 when AlCase_20 =:= 65; AlCase_20 =:= 66; AlCase_20 =:= 238 -> xa_be_x64_lv_body_ud(
                    Rem,
                    (U bor (5 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))))),
                    K,
                    CallArityM
                );
                68 -> xa_be_x64_lv_body_ud(Rem, (U band (131071 bxor 5)), (K bor 5), CallArityM);
                69 -> Db_7 = (65536 bor al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))),
                xa_be_x64_lv_body_ud(
                    Rem,
                    ((U band (131071 bxor Db_7)) bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))),
                    (K bor Db_7),
                    CallArityM
                );
                74 -> xa_be_x64_lv_body_ud(
                    Rem,
                    ((U band 65535) bor (1 bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))))),
                    (K bor 65536),
                    CallArityM
                );
                76 -> xa_be_x64_lv_body_ud(
                    Rem,
                    (U bor (65536 bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))))),
                    K,
                    CallArityM
                );
                140 -> xa_be_x64_lv_body_ud(
                    Rem,
                    (U bor (65536 bor al_wrap((1 bsl (al_nth(2, Ins) band 63))))),
                    K,
                    CallArityM
                );
                145 -> Db_8 = al_wrap((1 bsl (al_nth(2, Ins) band 63))),
                xa_be_x64_lv_body_ud(
                    Rem,
                    ((U band (131071 bxor Db_8)) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))),
                    (K bor Db_8),
                    CallArityM
                );
                91 -> xa_be_x64_lv_body_ud(Rem, (U band 65535), (K bor 65536), CallArityM);
                AlCase_21 when AlCase_21 =:= 81; AlCase_21 =:= 95; AlCase_21 =:= 97; AlCase_21 =:= 106; AlCase_21 =:= 111; AlCase_21 =:= 114; AlCase_21 =:= 121; AlCase_21 =:= 126; AlCase_21 =:= 127; AlCase_21 =:= 134; AlCase_21 =:= 171 -> xa_be_x64_lv_body_ud(Rem, (U bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))), K, CallArityM);
                AlCase_22 when AlCase_22 =:= 196; AlCase_22 =:= 197; AlCase_22 =:= 210 -> xa_be_x64_lv_body_ud(
                    Rem,
                    (U bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))))),
                    K,
                    CallArityM
                );
                211 -> xa_be_x64_lv_body_ud(
                    Rem,
                    (U bor (al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))))),
                    K,
                    CallArityM
                );
                _ -> xa_be_x64_lv_body_ud(Rem, 131071, K, CallArityM)
            end
    end.

%% Split a flat x86-64 IR list into basic blocks at labels and unconditional terminators (keeping mid-block jccs
%% inside their block to keep block counts small), dropping unreferenced local labels inline (preserving `cold-first`),
%% tracking per-block `has-jcc-p` and whole-function `mv-ret-p` in a single pass.
% !unique: LblMap: !map
% -spec xa_be_x64_lv_split(any(), any(), any(), any(), any(), any(), any(), any(), any(), map()) -> any().
xa_be_x64_lv_split(Xs, RefM, ColdFirst, Bid, CurLbls, CurRev, CurJcc, MvP, BlksAcc, LblMap) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            BFinal = case ((CurLbls =:= nil orelse CurLbls =:= []) andalso (CurRev =:= nil orelse CurRev =:= [])) of
                true -> BlksAcc;
                false -> al_cons(al_vec([Bid, lists:reverse(CurLbls), CurRev, nil, CurJcc]), BlksAcc)
            end,
            [lists:reverse(BFinal), LblMap, MvP];
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> Lbl = al_nth(1, Ins),
                case ((not (RefM =:= nil orelse RefM =:= [])) andalso
                    al_truthy(xa_be_x64_peep_local_lbl_p(Lbl)) andalso
                    (not maps:is_key(Lbl, RefM)) andalso
                    (not (Ins =:= ColdFirst))) of
                    true -> xa_be_x64_lv_split(al_cdr(Xs), RefM, ColdFirst, Bid, CurLbls, CurRev, CurJcc, MvP, BlksAcc, LblMap);
                    false -> case (CurRev =:= nil orelse CurRev =:= []) of
                        true -> xa_be_x64_lv_split(
                            al_cdr(Xs),
                            RefM,
                            ColdFirst,
                            Bid,
                            al_cons(Ins, CurLbls),
                            nil,
                            nil,
                            MvP,
                            BlksAcc,
                            al_put(LblMap, Lbl, Bid)
                        );
                        false -> Nbid = al_wrap((Bid + 1)),
                        xa_be_x64_lv_split(
                            al_cdr(Xs),
                            RefM,
                            ColdFirst,
                            Nbid,
                            [Ins],
                            nil,
                            nil,
                            MvP,
                            al_cons(al_vec([Bid, lists:reverse(CurLbls), CurRev, true, CurJcc]), BlksAcc),
                            al_put(LblMap, Lbl, Nbid)
                        )
                    end
                end;
                false -> case ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 21) orelse (Op =:= 60)) of
                    true -> Nbid_1 = al_wrap((Bid + 1)),
                    xa_be_x64_lv_split(
                        al_cdr(Xs),
                        RefM,
                        ColdFirst,
                        Nbid_1,
                        nil,
                        nil,
                        nil,
                        MvP,
                        al_cons(al_vec([Bid, lists:reverse(CurLbls), al_cons(Ins, CurRev), nil, CurJcc]), BlksAcc),
                        LblMap
                    );
                    false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                        true -> xa_be_x64_lv_split(
                            al_cdr(Xs),
                            RefM,
                            ColdFirst,
                            Bid,
                            CurLbls,
                            al_cons(Ins, CurRev),
                            true,
                            MvP,
                            BlksAcc,
                            LblMap
                        );
                        false -> Mv1 = case MvP of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                (((Op =:= 71) andalso ((al_nth(1, Ins) =:= 216) orelse (al_nth(1, Ins) =:= 224))) orelse
                                    ((Op =:= 70) andalso (al_nth(2, Ins) =:= 224)))
                        end,
                        xa_be_x64_lv_split(
                            al_cdr(Xs),
                            RefM,
                            ColdFirst,
                            Bid,
                            CurLbls,
                            al_cons(Ins, CurRev),
                            CurJcc,
                            Mv1,
                            BlksAcc,
                            LblMap
                        )
                    end
                end
            end
    end.

%% Pre-resolve each mid-block conditional branch and summarize the straight-line segment after it.
%% The segments are consumed backwards, in the same order as the original instruction transfers.
% local
xa_be_x64_lv_jcc_segments(RevBody, LblToBid, CallArityM, Acc) ->
    Uk = xa_be_x64_lv_body_ud(RevBody, 0, 0, CallArityM),
    case (not (is_list(Uk) andalso Uk =/= [])) of
        true -> al_cons(Uk, lists:reverse(Acc));
        false ->
            Rest = al_cdr(Uk),
            Tgt = al_nth(2, al_car(Rest)),
            Bid = maps:get(Tgt, LblToBid, nil),
            Edge = case (Bid =:= nil orelse Bid =:= []) of
                true ->
                    case (Tgt =:= "rt_sb_stack_err") of
                        true -> -13361;
                        false -> -65536
                    end;
                false -> Bid
            end,
            xa_be_x64_lv_jcc_segments(
                al_cdr(Rest),
                LblToBid,
                CallArityM,
                al_cons(al_cons(al_car(Uk), Edge), Acc)
            )
    end.

%% Prepare the terminal transfer and the ordered straight-line summaries of a block with internal branches.
% local
xa_be_x64_lv_prep_jcc(RevInsts, LblToBid, CallArityM, RetMask) ->
    Ins = al_car(RevInsts),
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 7; AlCase_1 =:= 8 -> Tgt = al_car(al_cdr(Ins)),
        Bid = maps:get(Tgt, LblToBid, nil),
        Segs = xa_be_x64_lv_jcc_segments(al_cdr(RevInsts), LblToBid, CallArityM, nil),
        case (Bid =:= nil orelse Bid =:= []) of
            true ->
                [
                    al_car(Segs),
                    3,
                    ((RetMask band 49160) bor xa_be_x64_lv_call_use_mask(Tgt, CallArityM)),
                    al_cdr(Segs)
                ];
            false -> [al_car(Segs), 2, Bid, al_cdr(Segs)]
        end;
        AlCase_2 when AlCase_2 =:= 21; AlCase_2 =:= 60 -> Segs_1 = xa_be_x64_lv_jcc_segments(al_cdr(RevInsts), LblToBid, CallArityM, nil),
        [
            al_car(Segs_1),
            3,
            case (Op =:= 21) of
                true -> RetMask;
                false -> 65535
            end,
            al_cdr(Segs_1)
        ];
        _ -> Segs_2 = xa_be_x64_lv_jcc_segments(RevInsts, LblToBid, CallArityM, nil),
        [al_car(Segs_2), 0, 0, al_cdr(Segs_2)]
    end.

%% Precompute body and terminal transfers once so the sweeps visit only blocks and conditional edges.
xa_be_x64_lv_prep_blks(BlksList, LblToBid, CallArityM, RetMask, Acc) ->
    case (BlksList =:= nil orelse BlksList =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            B = al_car(BlksList),
            RevInsts = al_at(B, 2),
            FtP = al_at(B, 3),
            HasJcc = al_at(B, 4),
            case al_truthy(HasJcc) of
                true ->
                    Summary = xa_be_x64_lv_prep_jcc(RevInsts, LblToBid, CallArityM, RetMask),
                    Uk = al_car(Summary),
                    xa_be_x64_lv_prep_blks(
                        al_cdr(BlksList),
                        LblToBid,
                        CallArityM,
                        RetMask,
                        al_cons(al_vec([al_at(B, 0), al_at(B, 1), RevInsts, FtP, (Uk band 131071), (Uk bsr 17), 4, al_cdr(Summary)]), Acc)
                    );
                false ->
                    LastIns = case (is_list(RevInsts) andalso RevInsts =/= []) of
                        true -> al_car(RevInsts);
                        false -> nil
                    end,
                    Lop = case (LastIns =:= nil orelse LastIns =:= []) of
                        true -> -1;
                        false -> al_car(LastIns)
                    end,
                    case ((Lop =:= 7) orelse (Lop =:= 8)) of
                        true -> Tgt = al_nth(1, LastIns),
                        Tbid = maps:get(Tgt, LblToBid, nil),
                        Uk_1 = xa_be_x64_lv_body_ud(al_cdr(RevInsts), 0, 0, CallArityM),
                        case (not (Tbid =:= nil orelse Tbid =:= [])) of
                            true ->
                                xa_be_x64_lv_prep_blks(
                                    al_cdr(BlksList),
                                    LblToBid,
                                    CallArityM,
                                    RetMask,
                                    al_cons(al_vec([al_at(B, 0), al_at(B, 1), RevInsts, nil, (Uk_1 band 131071), (Uk_1 bsr 17), 2, Tbid]), Acc)
                                );
                            false ->
                                xa_be_x64_lv_prep_blks(
                                    al_cdr(BlksList),
                                    LblToBid,
                                    CallArityM,
                                    RetMask,
                                    al_cons(al_vec([
                                        al_at(B, 0),
                                        al_at(B, 1),
                                        RevInsts,
                                        nil,
                                        (Uk_1 band 131071),
                                        (Uk_1 bsr 17),
                                        3,
                                        ((RetMask band 49160) bor xa_be_x64_lv_call_use_mask(Tgt, CallArityM))
                                    ]), Acc)
                                )
                        end;
                        false -> case (Lop =:= 21) of
                            true -> Uk_2 = xa_be_x64_lv_body_ud(al_cdr(RevInsts), 0, 0, CallArityM),
                            xa_be_x64_lv_prep_blks(
                                al_cdr(BlksList),
                                LblToBid,
                                CallArityM,
                                RetMask,
                                al_cons(al_vec([al_at(B, 0), al_at(B, 1), RevInsts, nil, (Uk_2 band 131071), (Uk_2 bsr 17), 3, RetMask]), Acc)
                            );
                            false -> case (Lop =:= 60) of
                                true -> Uk_3 = xa_be_x64_lv_body_ud(al_cdr(RevInsts), 0, 0, CallArityM),
                                xa_be_x64_lv_prep_blks(
                                    al_cdr(BlksList),
                                    LblToBid,
                                    CallArityM,
                                    RetMask,
                                    al_cons(al_vec([al_at(B, 0), al_at(B, 1), RevInsts, nil, (Uk_3 band 131071), (Uk_3 bsr 17), 3, 65535]), Acc)
                                );
                                false -> Uk_4 = xa_be_x64_lv_body_ud(RevInsts, 0, 0, CallArityM),
                                xa_be_x64_lv_prep_blks(
                                    al_cdr(BlksList),
                                    LblToBid,
                                    CallArityM,
                                    RetMask,
                                    al_cons(al_vec([al_at(B, 0), al_at(B, 1), RevInsts, FtP, (Uk_4 band 131071), (Uk_4 bsr 17), 0, 0]), Acc)
                                )
                            end
                        end
                    end
            end
    end.

%% Apply the precomputed straight-line transfer after the terminator or the last internal edge.
% local
xa_be_x64_lv_block_in(Blk, TailIn) ->
    (al_at(Blk, 4) bor (TailIn band (131071 bxor al_at(Blk, 5)))).

%% Apply each cached conditional edge, threading ownership back to the descending block sweep.
% local
% !unique: LiveIn: !i64-vec
% -spec xa_be_x64_lv_sweep_jcc(any(), any(), any(), list(integer()), any(), any(), any(), any()) -> any().
xa_be_x64_lv_sweep_jcc(Blks, I, Nb, LiveIn, Iter, Chg, Segs, Live) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true ->
            Old = al_at(LiveIn, I),
            NewIn = xa_be_x64_lv_block_in(al_at(Blks, I), Live),
            case (NewIn =:= case (Old < 0) of
                true -> 0;
                false -> Old
            end) of
                true -> xa_be_x64_lv_sweep(Blks, al_wrap((I - 1)), Nb, LiveIn, Iter, Chg);
                false -> xa_be_x64_lv_sweep(Blks, al_wrap((I - 1)), Nb, i64_vec_set(LiveIn, I, NewIn), Iter, true)
            end;
        false ->
            Seg = al_car(Segs),
            Uk = al_car(Seg),
            Edge = al_cdr(Seg),
            EdgeIn = case (Edge < 0) of
                true -> al_wrap((-1 - Edge));
                false -> al_at(LiveIn, Edge)
            end,
            V = ((Uk band 131071) bor (Live band (131071 bxor (Uk bsr 17)))),
            xa_be_x64_lv_sweep_jcc(
                Blks,
                I,
                Nb,
                LiveIn,
                Iter,
                Chg,
                al_cdr(Segs),
                (65536 bor (V bor case (EdgeIn < 0) of
                    true -> 0;
                    false -> EdgeIn
                end))
            )
    end.

%% Sweep backwards using dense live-in masks. Keep the original update order and 24-sweep fail-closed bound.
% local
% !unique: LiveIn: !i64-vec
% -spec xa_be_x64_lv_sweep(any(), any(), any(), list(integer()), any(), any()) -> any().
xa_be_x64_lv_sweep(Blks, I, Nb, LiveIn, Iter, Chg) ->
    case (I < 0) of
        true -> case (not al_truthy(Chg)) of
            true -> LiveIn;
            false -> case (Iter >= 23) of
                true -> nil;
                false -> xa_be_x64_lv_sweep(Blks, al_wrap((Nb - 1)), Nb, LiveIn, al_wrap((Iter + 1)), nil)
            end
        end;
        false -> Blk = al_at(Blks, I),
        Tk0 = al_at(Blk, 6),
        Ta0 = al_at(Blk, 7),
        MixedP = (Tk0 =:= 4),
        Tk = case al_truthy(MixedP) of
            true -> al_car(Ta0);
            false -> Tk0
        end,
        Ta = case al_truthy(MixedP) of
            true -> al_nth(1, Ta0);
            false -> Ta0
        end,
        Next = al_wrap((I + 1)),
        Raw = case Tk of
            0 -> case (al_truthy(al_at(Blk, 3)) andalso (Next < Nb)) of
                true -> al_at(LiveIn, Next);
                false -> 0
            end;
            2 -> al_at(LiveIn, Ta);
            _ -> Ta
        end,
        TailIn = case (Raw < 0) of
            true -> 0;
            false -> Raw
        end,
        case al_truthy(MixedP) of
            true -> xa_be_x64_lv_sweep_jcc(Blks, I, Nb, LiveIn, Iter, Chg, al_nth(2, Ta0), TailIn);
            false ->
                Old = al_at(LiveIn, I),
                NewIn = xa_be_x64_lv_block_in(Blk, TailIn),
                case (NewIn =:= case (Old < 0) of
                    true -> 0;
                    false -> Old
                end) of
                    true -> xa_be_x64_lv_sweep(Blks, al_wrap((I - 1)), Nb, LiveIn, Iter, Chg);
                    false -> xa_be_x64_lv_sweep(Blks, al_wrap((I - 1)), Nb, i64_vec_set(LiveIn, I, NewIn), Iter, true)
                end
        end
    end.

%% Solve from an untouched live-in table; retain unwritten lanes for the cold-call root analysis.
xa_be_x64_lv_solve(Blks, Nb) ->
    xa_be_x64_lv_sweep(Blks, al_wrap((Nb - 1)), Nb, al_vec(lists:duplicate(Nb, -1)), 0, nil).

%% Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination is dead
%% (respecting stack-only loads for non-faulting safety and requiring flags dead for flag-setting ops).
xa_be_x64_lv_dead_def_p(Ins, Live) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 4; AlCase_1 =:= 14; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 56; AlCase_1 =:= 70; AlCase_1 =:= 141; AlCase_1 =:= 148 -> D = al_nth(1, Ins),
        ((not (D =:= 4)) andalso
            (not (D =:= 5)) andalso
            ((Live band al_wrap((1 bsl (D band 63)))) =:= 0));
        AlCase_2 when AlCase_2 =:= 76; AlCase_2 =:= 140; AlCase_2 =:= 145 -> D_1 = al_nth(2, Ins),
        ((not (D_1 =:= 4)) andalso
            (not (D_1 =:= 5)) andalso
            ((Live band al_wrap((1 bsl (D_1 band 63)))) =:= 0));
        AlCase_3 when AlCase_3 =:= 2; AlCase_3 =:= 38; AlCase_3 =:= 135; AlCase_3 =:= 143; AlCase_3 =:= 245 -> D_2 = al_nth(1, Ins),
        ((al_nth(2, Ins) =:= 5) andalso
            (not (D_2 =:= 4)) andalso
            (not (D_2 =:= 5)) andalso
            ((Live band al_wrap((1 bsl (D_2 band 63)))) =:= 0));
        AlCase_4 when AlCase_4 =:= 11; AlCase_4 =:= 12; AlCase_4 =:= 23; AlCase_4 =:= 24; AlCase_4 =:= 25; AlCase_4 =:= 26; AlCase_4 =:= 27; AlCase_4 =:= 31; AlCase_4 =:= 32; AlCase_4 =:= 33; AlCase_4 =:= 34; AlCase_4 =:= 35; AlCase_4 =:= 36; AlCase_4 =:= 37; AlCase_4 =:= 61; AlCase_4 =:= 62; AlCase_4 =:= 69; AlCase_4 =:= 77; AlCase_4 =:= 137; AlCase_4 =:= 183; AlCase_4 =:= 138; AlCase_4 =:= 207; AlCase_4 =:= 163 -> D_3 = al_nth(1, Ins),
        ((not (D_3 =:= 4)) andalso
            (not (D_3 =:= 5)) andalso
            ((Live band al_wrap((1 bsl (D_3 band 63)))) =:= 0) andalso
            ((Live band 65536) =:= 0));
        _ -> nil
    end.

%% Retarget a single-def producer instruction's destination GPR from `r` to `dst`, returning the rewritten
%% instruction (or `'drop` if `(1 dst dst)`), or nil when `ins` is not a retargetable producer of `r`.
xa_be_x64_lv_retarget_prod(Ins, R, Dst, FlagFreeOnlyP) ->
    Op = al_car(Ins),
    case Op of
        1 -> case (al_nth(1, Ins) =:= R) of
            true ->
                case (Dst =:= al_nth(2, Ins)) of
                    true -> drop;
                    false -> [1, Dst, al_nth(2, Ins)]
                end;
            false -> nil
        end;
        AlCase_1 when AlCase_1 =:= 4; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 56; AlCase_1 =:= 70; AlCase_1 =:= 80; AlCase_1 =:= 84; AlCase_1 =:= 93; AlCase_1 =:= 132 -> case (al_nth(1, Ins) =:= R) of
            true -> [Op, Dst, al_nth(2, Ins)];
            false -> nil
        end;
        AlCase_2 when AlCase_2 =:= 2; AlCase_2 =:= 14; AlCase_2 =:= 38; AlCase_2 =:= 135; AlCase_2 =:= 143; AlCase_2 =:= 245 -> case (al_nth(1, Ins) =:= R) of
            true -> [Op, Dst, al_nth(2, Ins), al_nth(3, Ins)];
            false -> nil
        end;
        145 -> case (al_nth(2, Ins) =:= R) of
            true -> [145, al_nth(1, Ins), Dst, al_nth(3, Ins)];
            false -> nil
        end;
        148 -> case (al_nth(1, Ins) =:= R) of
            true -> [148, Dst, al_nth(2, Ins), al_nth(3, Ins), al_nth(4, Ins), al_nth(5, Ins)];
            false -> nil
        end;
        AlCase_3 when AlCase_3 =:= 40; AlCase_3 =:= 42; AlCase_3 =:= 44; AlCase_3 =:= 187; AlCase_3 =:= 120; AlCase_3 =:= 246; AlCase_3 =:= 247 -> case (al_nth(1, Ins) =:= R) of
            true ->
                T4 = al_cdr(al_cdr(al_cdr(al_cdr(Ins)))),
                case (is_list(T4) andalso T4 =/= []) of
                    true -> [Op, Dst, al_nth(2, Ins), al_nth(3, Ins), al_car(T4)];
                    false -> [Op, Dst, al_nth(2, Ins), al_nth(3, Ins)]
                end;
            false -> nil
        end;
        163 -> case ((not al_truthy(FlagFreeOnlyP)) andalso (al_nth(1, Ins) =:= R) andalso (al_nth(2, Ins) =:= R)) of
            true -> [163, Dst, Dst];
            false -> nil
        end;
        AlCase_4 when AlCase_4 =:= 69; AlCase_4 =:= 78; AlCase_4 =:= 189; AlCase_4 =:= 139 -> case ((not al_truthy(FlagFreeOnlyP)) andalso (al_nth(1, Ins) =:= R)) of
            true -> [Op, Dst, al_nth(2, Ins)];
            false -> nil
        end;
        77 -> case ((not al_truthy(FlagFreeOnlyP)) andalso (al_nth(1, Ins) =:= R)) of
            true -> [77, Dst, al_nth(2, Ins), al_nth(3, Ins)];
            false -> nil
        end;
        _ -> nil
    end.

%% Retarget a 2-op read-modify-write ALU instruction on `r` to operate on `dst` (when `dst` is not its rhs).
xa_be_x64_lv_retarget_rmw(Ins, R, Dst) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 11; AlCase_1 =:= 12; AlCase_1 =:= 31; AlCase_1 =:= 32; AlCase_1 =:= 33; AlCase_1 =:= 34; AlCase_1 =:= 35; AlCase_1 =:= 36 -> case (al_nth(1, Ins) =:= R) of
            true -> [Op, Dst, al_nth(2, Ins)];
            false -> nil
        end;
        AlCase_2 when AlCase_2 =:= 61; AlCase_2 =:= 62 -> case (al_nth(1, Ins) =:= R) of
            true -> [Op, Dst];
            false -> nil
        end;
        AlCase_3 when AlCase_3 =:= 23; AlCase_3 =:= 24; AlCase_3 =:= 25; AlCase_3 =:= 26; AlCase_3 =:= 27; AlCase_3 =:= 37 -> case ((al_nth(1, Ins) =:= R) andalso (not (al_nth(2, Ins) =:= Dst))) of
            true ->
                [
                    Op,
                    Dst,
                    case (al_nth(2, Ins) =:= R) of
                        true -> Dst;
                        false -> al_nth(2, Ins)
                    end
                ];
            false -> nil
        end;
        _ -> nil
    end.

%% Extract the read GPR bitmask of a flag-free producer instruction (for 1-instruction commute hazard check).
xa_be_x64_lv_prod_use_mask(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 14; AlCase_1 =:= 38; AlCase_1 =:= 56; AlCase_1 =:= 135; AlCase_1 =:= 143; AlCase_1 =:= 245 -> al_wrap((1 bsl (al_nth(2, Ins) band 63)));
        145 -> al_wrap((1 bsl (al_nth(3, Ins) band 63)));
        AlCase_2 when AlCase_2 =:= 40; AlCase_2 =:= 42; AlCase_2 =:= 44; AlCase_2 =:= 187; AlCase_2 =:= 120; AlCase_2 =:= 148; AlCase_2 =:= 246; AlCase_2 =:= 247 -> (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))));
        _ -> 0
    end.

%% Fold `(14 r base disp)` into a directly following memory op `ins1` whose base is `r` (when `r` is dead after `ins1`,
%% even when `dst != r`), returning the folded memory op or nil.
xa_be_x64_lv_fold_lea_mem(R, Base, Disp, Ins1) ->
    Op1 = al_car(Ins1),
    case (((Op1 =:= 2) orelse (Op1 =:= 38) orelse (Op1 =:= 135) orelse (Op1 =:= 143) orelse (Op1 =:= 245)) andalso
        (al_nth(2, Ins1) =:= R)) of
        true -> Sum = (Disp + al_nth(3, Ins1)),
        case (al_truthy(xa_be_x64_i32_fits(Sum)) andalso (not ((Base =:= 5) andalso (Sum < 0)))) of
            true -> [Op1, al_nth(1, Ins1), Base, Sum];
            false -> nil
        end;
        false -> case (((Op1 =:= 3) orelse (Op1 =:= 39) orelse (Op1 =:= 136) orelse (Op1 =:= 144)) andalso
            (al_nth(1, Ins1) =:= R) andalso
            (not (al_nth(3, Ins1) =:= R))) of
            true -> Sum_1 = (Disp + al_nth(2, Ins1)),
            case (al_truthy(xa_be_x64_i32_fits(Sum_1)) andalso (not ((Base =:= 5) andalso (Sum_1 < 0)))) of
                true -> [Op1, Base, Sum_1, al_nth(3, Ins1)];
                false -> nil
            end;
            false -> case (((Op1 =:= 40) orelse
                    (Op1 =:= 42) orelse
                    (Op1 =:= 44) orelse
                    (Op1 =:= 187) orelse
                    (Op1 =:= 120) orelse
                    (Op1 =:= 246) orelse
                    (Op1 =:= 247)) andalso
                (al_nth(2, Ins1) =:= R) andalso
                (not (al_nth(3, Ins1) =:= R)) andalso
                al_truthy(xa_be_x64_sib_regs_ok_p(Base, al_nth(3, Ins1)))) of
                true -> T4 = al_cdr(al_cdr(al_cdr(al_cdr(Ins1)))),
                Disp2 = case (is_list(T4) andalso T4 =/= []) of
                    true -> al_car(T4);
                    false -> 0
                end,
                Sum_2 = (Disp + Disp2),
                case (al_truthy(xa_be_x64_i32_fits(Sum_2)) andalso (not ((Base =:= 5) andalso (Sum_2 < 0)))) of
                    true ->
                        case (Sum_2 =:= 0) of
                            true -> [Op1, al_nth(1, Ins1), Base, al_nth(3, Ins1)];
                            false -> [Op1, al_nth(1, Ins1), Base, al_nth(3, Ins1), Sum_2]
                        end;
                    false -> nil
                end;
                false -> case (((Op1 =:= 41) orelse (Op1 =:= 43) orelse (Op1 =:= 45) orelse (Op1 =:= 188) orelse (Op1 =:= 248)) andalso
                    (al_nth(1, Ins1) =:= R) andalso
                    (not (al_nth(2, Ins1) =:= R)) andalso
                    (not (al_nth(3, Ins1) =:= R)) andalso
                    al_truthy(xa_be_x64_sib_regs_ok_p(Base, al_nth(2, Ins1)))) of
                    true -> T4_1 = al_cdr(al_cdr(al_cdr(al_cdr(Ins1)))),
                    Disp2_1 = case (is_list(T4_1) andalso T4_1 =/= []) of
                        true -> al_car(T4_1);
                        false -> 0
                    end,
                    Sum_3 = (Disp + Disp2_1),
                    case (al_truthy(xa_be_x64_i32_fits(Sum_3)) andalso (not ((Base =:= 5) andalso (Sum_3 < 0)))) of
                        true ->
                            case (Sum_3 =:= 0) of
                                true -> [Op1, Base, al_nth(2, Ins1), al_nth(3, Ins1)];
                                false -> [Op1, Base, al_nth(2, Ins1), al_nth(3, Ins1), Sum_3]
                            end;
                        false -> nil
                    end;
                    false -> case ((Op1 =:= 148) andalso
                        (al_nth(2, Ins1) =:= R) andalso
                        (not (al_nth(3, Ins1) =:= R)) andalso
                        al_truthy(xa_be_x64_sib_regs_ok_p(Base, al_nth(3, Ins1)))) of
                        true -> Sum_4 = (Disp + al_nth(5, Ins1)),
                        case (al_truthy(xa_be_x64_i32_fits(Sum_4)) andalso (not ((Base =:= 5) andalso (Sum_4 < 0)))) of
                            true -> [148, al_nth(1, Ins1), Base, al_nth(3, Ins1), al_nth(4, Ins1), Sum_4];
                            false -> nil
                        end;
                        false -> xa_be_x64_lv_fold_lea_idx(R, Base, Disp, Ins1)
                    end
                end
            end
        end
    end.

%% True when the value a `lea r, ...` leaves in `r` is dead after memory op `o0` (`l0` = live after `o0`): `r` is not
%% live there, or `o0` is a load or `lea-sib` overwriting `r` after forming its address from it.
xa_be_x64_lv_lea_dies_p(R, O0, L0) ->
    case ((L0 band al_wrap((1 bsl (R band 63)))) =:= 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(O0) andalso O0 =/= []) of
                true ->
                    case al_car(O0) of
                        AlCase_1 when AlCase_1 =:= 2; AlCase_1 =:= 38; AlCase_1 =:= 135; AlCase_1 =:= 143; AlCase_1 =:= 245; AlCase_1 =:= 40; AlCase_1 =:= 42; AlCase_1 =:= 44; AlCase_1 =:= 187; AlCase_1 =:= 120; AlCase_1 =:= 148; AlCase_1 =:= 246; AlCase_1 =:= 247 -> (al_nth(1, O0) =:= R);
                        _ -> nil
                    end;
                false -> nil
            end
    end.

%% Index scale (1, 4 or 8) of indexed load or store opcode `op`, or 0 for any other opcode.
% local
xa_be_x64_lv_idx_scale(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 40; AlCase_1 =:= 41; AlCase_1 =:= 187; AlCase_1 =:= 188; AlCase_1 =:= 246; AlCase_1 =:= 247; AlCase_1 =:= 248 -> 1;
        AlCase_2 when AlCase_2 =:= 42; AlCase_2 =:= 43; AlCase_2 =:= 120 -> 4;
        AlCase_3 when AlCase_3 =:= 44; AlCase_3 =:= 45 -> 8;
        _ -> 0
    end.

%% Fold `(14 r base disp)` into a directly following indexed load, store or `lea-sib` `ins1` that uses `r` only as its
%% index (the caller proves `r` dead after `ins1`): `[b + (base + disp) * sc + d2]` is `[b + base * sc + (d2 + disp * sc)]`
%% in wrapping 64-bit address arithmetic. The new index is never rsp, rbp or r11 and the memory base is never rbp, so no
%% frame-slot access shape changes. Returns the folded instruction or nil.
% local
xa_be_x64_lv_fold_lea_idx(R, Base, Disp, Ins1) ->
    Op1 = al_car(Ins1),
    Sc = case (Op1 =:= 148) of
        true -> al_wrap((1 bsl (al_nth(4, Ins1) band 63)));
        false -> xa_be_x64_lv_idx_scale(Op1)
    end,
    case ((Sc =:= 0) orelse
        (Base =:= 4) orelse
        (Base =:= 5) orelse
        (Base =:= 11) orelse
        (not is_number(Disp))) of
        true -> nil;
        false -> case (((Op1 =:= 40) orelse
                (Op1 =:= 42) orelse
                (Op1 =:= 44) orelse
                (Op1 =:= 187) orelse
                (Op1 =:= 120) orelse
                (Op1 =:= 246) orelse
                (Op1 =:= 247)) andalso
            (al_nth(3, Ins1) =:= R) andalso
            (not (al_nth(2, Ins1) =:= R)) andalso
            (not (al_nth(2, Ins1) =:= 5)) andalso
            al_truthy(xa_be_x64_sib_regs_ok_p(al_nth(2, Ins1), Base))) of
            true -> Sum = (xa_idx_disp(Ins1) + (Disp * Sc)),
            case (not al_truthy(xa_be_x64_i32_fits(Sum))) of
                true -> nil;
                false -> case (Sum =:= 0) of
                    true -> [Op1, al_nth(1, Ins1), al_nth(2, Ins1), Base];
                    false -> [Op1, al_nth(1, Ins1), al_nth(2, Ins1), Base, Sum]
                end
            end;
            false -> case (((Op1 =:= 41) orelse (Op1 =:= 43) orelse (Op1 =:= 45) orelse (Op1 =:= 188) orelse (Op1 =:= 248)) andalso
                (al_nth(2, Ins1) =:= R) andalso
                (not (al_nth(1, Ins1) =:= R)) andalso
                (not (al_nth(3, Ins1) =:= R)) andalso
                (not (al_nth(1, Ins1) =:= 5)) andalso
                al_truthy(xa_be_x64_sib_regs_ok_p(al_nth(1, Ins1), Base))) of
                true -> Sum_1 = (xa_idx_disp(Ins1) + (Disp * Sc)),
                case (not al_truthy(xa_be_x64_i32_fits(Sum_1))) of
                    true -> nil;
                    false -> case (Sum_1 =:= 0) of
                        true -> [Op1, al_nth(1, Ins1), Base, al_nth(3, Ins1)];
                        false -> [Op1, al_nth(1, Ins1), Base, al_nth(3, Ins1), Sum_1]
                    end
                end;
                false -> case ((Op1 =:= 148) andalso
                    (al_nth(3, Ins1) =:= R) andalso
                    (not (al_nth(2, Ins1) =:= R)) andalso
                    (not (al_nth(2, Ins1) =:= 5)) andalso
                    al_truthy(xa_be_x64_sib_regs_ok_p(al_nth(2, Ins1), Base))) of
                    true -> Sum_2 = (al_nth(5, Ins1) + (Disp * Sc)),
                    case al_truthy(xa_be_x64_i32_fits(Sum_2)) of
                        true -> [148, al_nth(1, Ins1), al_nth(2, Ins1), Base, al_nth(4, Ins1), Sum_2];
                        false -> nil
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Check whether a flag-free instruction `ins` touches (reads or writes) register `r` (for `setcc+cmovcc` collapse).
xa_be_x64_lv_transp_touches_p(Ins, R) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 4; AlCase_1 =:= 15; AlCase_1 =:= 16 -> (al_nth(1, Ins) =:= R);
        AlCase_2 when AlCase_2 =:= 1; AlCase_2 =:= 2; AlCase_2 =:= 14; AlCase_2 =:= 38; AlCase_2 =:= 135; AlCase_2 =:= 143; AlCase_2 =:= 245 -> ((al_nth(1, Ins) =:= R) orelse (al_nth(2, Ins) =:= R));
        148 -> ((al_nth(1, Ins) =:= R) orelse (al_nth(2, Ins) =:= R) orelse (al_nth(3, Ins) =:= R));
        _ -> true
    end.

%% Check whether `ins` is a pure flag-free GPR/load op safe to keep across `setcc+movzx+test+cmovcc` collapse.
xa_be_x64_lv_cmov_transp_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 4; AlCase_1 =:= 14; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 38; AlCase_1 =:= 135; AlCase_1 =:= 143; AlCase_1 =:= 245; AlCase_1 =:= 148 -> true;
        _ -> nil
    end.

%% Scan up to `rem` flag-transparent instructions after `test r, r` to find a `(76 "e"|"ne" dst src)` with flags dead.
xa_be_x64_lv_find_cmov_post(Xs, Ls, Rem, PostAcc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            X = al_car(Xs),
            Lx = al_car(Ls),
            Op = al_car(X),
            case ((Op =:= 76) andalso
                ((al_nth(1, X) =:= "e") orelse (al_nth(1, X) =:= "ne")) andalso
                ((Lx band 65536) =:= 0)) of
                true -> [lists:reverse(PostAcc), X, Lx, al_cdr(Xs), al_cdr(Ls)];
                false -> case ((Rem > 0) andalso al_truthy(xa_be_x64_lv_cmov_transp_p(X))) of
                    true -> xa_be_x64_lv_find_cmov_post(al_cdr(Xs), al_cdr(Ls), al_wrap((Rem - 1)), al_cons(X, PostAcc));
                    false -> nil
                end
            end
    end.

%% Scan up to `rem` flag-transparent instructions (not touching `r`) after `movzx-rb r` to find `(28 r r)` + `cmovcc`.
xa_be_x64_lv_find_cmov_pre(R, Xs, Ls, Rem, PreAcc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            X = al_car(Xs),
            Lx = al_car(Ls),
            Op = al_car(X),
            case ((Op =:= 28) andalso
                (al_nth(1, X) =:= R) andalso
                (al_nth(2, X) =:= R) andalso
                ((Lx band al_wrap((1 bsl (R band 63)))) =:= 0)) of
                true -> Post = xa_be_x64_lv_find_cmov_post(al_cdr(Xs), al_cdr(Ls), 2, nil),
                case (Post =:= nil orelse Post =:= []) of
                    true -> nil;
                    false -> al_cons(lists:reverse(PreAcc), Post)
                end;
                false -> case ((Rem > 0) andalso
                    al_truthy(xa_be_x64_lv_cmov_transp_p(X)) andalso
                    (not al_truthy(xa_be_x64_lv_transp_touches_p(X, R)))) of
                    true -> xa_be_x64_lv_find_cmov_pre(R, al_cdr(Xs), al_cdr(Ls), al_wrap((Rem - 1)), al_cons(X, PreAcc));
                    false -> nil
                end
            end
    end.

%% Prepend a reversed list of rewritten instructions onto `(out . out-lives)` recomputing exact live-after masks.
xa_be_x64_lv_prepend_rewritten(RevXs, Live, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask) ->
    case (RevXs =:= nil orelse RevXs =:= []) of
        true -> [Live, Out, OutLives];
        false ->
            X = al_car(RevXs),
            Nl = xa_be_x64_lv_step(X, Live, LblToBid, LiveInM, CallArityM, RetMask),
            xa_be_x64_lv_prepend_rewritten(
                al_cdr(RevXs),
                Nl,
                al_cons(X, Out),
                al_cons(Live, OutLives),
                LblToBid,
                LiveInM,
                CallArityM,
                RetMask
            )
    end.

%% Return the bitmask of GPRs read or written by a straight-line instruction allowed inside spill-cache promotion, or -1 if disallowed.
xa_be_x64_lv_sc_rw_mask(Ins, Off) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 22; AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 28; AlCase_1 =:= 37; AlCase_1 =:= 56; AlCase_1 =:= 77; AlCase_1 =:= 163 -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        AlCase_2 when AlCase_2 =:= 4; AlCase_2 =:= 10; AlCase_2 =:= 11; AlCase_2 =:= 12; AlCase_2 =:= 13; AlCase_2 =:= 15; AlCase_2 =:= 16; AlCase_2 =:= 31; AlCase_2 =:= 32; AlCase_2 =:= 33; AlCase_2 =:= 34; AlCase_2 =:= 35; AlCase_2 =:= 36; AlCase_2 =:= 61; AlCase_2 =:= 62; AlCase_2 =:= 70; AlCase_2 =:= 141 -> al_wrap((1 bsl (al_nth(1, Ins) band 63)));
        71 -> al_wrap((1 bsl (al_nth(2, Ins) band 63)));
        150 -> 0;
        AlCase_3 when AlCase_3 =:= 2; AlCase_3 =:= 38; AlCase_3 =:= 135; AlCase_3 =:= 143; AlCase_3 =:= 245 -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        14 -> case ((al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) < 0)) of
            true -> -1;
            false -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))))
        end;
        AlCase_4 when AlCase_4 =:= 3; AlCase_4 =:= 39; AlCase_4 =:= 136; AlCase_4 =:= 144 -> case ((al_nth(1, Ins) =:= 5) andalso
            (al_nth(2, Ins) =< al_wrap((Off + 7))) andalso
            (al_nth(2, Ins) >= al_wrap((Off - 7)))) of
            true -> -1;
            false -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))))
        end;
        142 -> case ((al_nth(1, Ins) =:= 5) andalso
            (al_nth(2, Ins) =< al_wrap((Off + 7))) andalso
            (al_nth(2, Ins) >= al_wrap((Off - 7)))) of
            true -> -1;
            false -> al_wrap((1 bsl (al_nth(1, Ins) band 63)))
        end;
        AlCase_5 when AlCase_5 =:= 40; AlCase_5 =:= 42; AlCase_5 =:= 44; AlCase_5 =:= 187; AlCase_5 =:= 120; AlCase_5 =:= 246; AlCase_5 =:= 247 -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))));
        AlCase_6 when AlCase_6 =:= 196; AlCase_6 =:= 197; AlCase_6 =:= 210 -> (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))));
        211 -> case ((al_nth(1, Ins) =:= 5) orelse (al_nth(2, Ins) =:= 5)) of
            true -> -1;
            false -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))))
        end;
        148 -> case ((al_nth(2, Ins) =:= 5) andalso (al_nth(5, Ins) < 0)) of
            true -> -1;
            false -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))))
        end;
        AlCase_7 when AlCase_7 =:= 41; AlCase_7 =:= 43; AlCase_7 =:= 45; AlCase_7 =:= 188; AlCase_7 =:= 190; AlCase_7 =:= 248 -> case (al_nth(1, Ins) =:= 5) of
            true -> -1;
            false -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))))
        end;
        76 -> (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))));
        140 -> al_wrap((1 bsl (al_nth(2, Ins) band 63)));
        145 -> (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))));
        _ -> -1
    end.

%% Pick a free caller-saved GPR from `(10 0 1 2 6 7 8 9)` not set in `busy-m`, preferring `pref` when eligible.
xa_be_x64_lv_pick_free_sc(Pref, BusyM, Cands) ->
    case ((Pref >= 0) andalso
        ((Pref =:= 0) orelse
            (Pref =:= 1) orelse
            (Pref =:= 2) orelse
            (Pref =:= 6) orelse
            (Pref =:= 7) orelse
            (Pref =:= 8) orelse
            (Pref =:= 9) orelse
            (Pref =:= 10)) andalso
        ((BusyM band al_wrap((1 bsl (Pref band 63)))) =:= 0)) of
        true -> Pref;
        false -> case (Cands =:= nil orelse Cands =:= []) of
            true -> -1;
            false -> case ((BusyM band al_wrap((1 bsl (al_car(Cands) band 63)))) =:= 0) of
                true -> al_car(Cands);
                false -> xa_be_x64_lv_pick_free_sc(-1, BusyM, al_cdr(Cands))
            end
        end
    end.

%% Scan up to `steps` straight-line instructions after `(3 5 off 11)` for a reload `(2 r_use 5 off)` where a free
%% caller-saved GPR can cache `[rbp+off]` in place of `r11`, avoiding the store-to-load reload stall.
xa_be_x64_lv_sc_find(Xs, Ls, Off, Steps, BusyM, MidRev) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Steps =< 0)) of
        true -> nil;
        false ->
            X = al_car(Xs),
            Lx = al_car(Ls),
            Xop = al_car(X),
            case ((Xop =:= 2) andalso
                (al_nth(2, X) =:= 5) andalso
                (al_nth(3, X) =:= Off) andalso
                (not (al_nth(1, X) =:= 4)) andalso
                (not (al_nth(1, X) =:= 5))) of
                true ->
                    RUse = al_nth(1, X),
                    Rf = xa_be_x64_lv_pick_free_sc(RUse, BusyM, [10, 0, 1, 2, 6, 7, 8, 9]),
                    case (Rf < 0) of
                        true -> nil;
                        false -> [Rf, RUse, MidRev, Lx, al_cdr(Xs), al_cdr(Ls)]
                    end;
                false ->
                    Rw = xa_be_x64_lv_sc_rw_mask(X, Off),
                    case (Rw < 0) of
                        true -> nil;
                        false ->
                            xa_be_x64_lv_sc_find(
                                al_cdr(Xs),
                                al_cdr(Ls),
                                Off,
                                al_wrap((Steps - 1)),
                                (BusyM bor (Lx bor Rw)),
                                al_cons(X, MidRev)
                            )
                    end
            end
    end.

%% Try Rule 5/5b/5c/6 when the next emitted instruction `o0` is a register move `(1 dst r)` with `r` dead in `l0`,
%% returning `(list next-rem nlive new-out new-lives)` or nil.
xa_be_x64_lv_try_mov_next(Ins, Op, Rem, O0, L0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask) ->
    Dst = al_nth(1, O0),
    R = al_nth(2, O0),
    case ((Dst =:= R) orelse
        (Dst =:= 4) orelse
        (Dst =:= 5) orelse
        (R =:= 4) orelse
        (R =:= 5) orelse
        (not ((L0 band al_wrap((1 bsl (R band 63)))) =:= 0))) of
        true -> nil;
        false ->
            Rw1 = xa_be_x64_lv_retarget_prod(Ins, R, Dst, nil),
            case (not (Rw1 =:= nil orelse Rw1 =:= [])) of
                true -> case (Rw1 =:= drop) of
                    true -> [Rem, L0, al_cdr(Out), al_cdr(OutLives)];
                    false ->
                        Nlive = xa_be_x64_lv_step(Rw1, L0, LblToBid, LiveInM, CallArityM, RetMask),
                        [Rem, Nlive, al_cons(Rw1, al_cdr(Out)), al_cons(L0, al_cdr(OutLives))]
                end;
                false -> case (((Op =:= 23) orelse (Op =:= 25) orelse (Op =:= 26) orelse (Op =:= 27) orelse (Op =:= 37)) andalso
                    (al_nth(1, Ins) =:= R) andalso
                    (al_nth(2, Ins) =:= Dst)) of
                    true -> Nins = [Op, Dst, R],
                    Nlive_1 = xa_be_x64_lv_step(Nins, L0, LblToBid, LiveInM, CallArityM, RetMask),
                    [Rem, Nlive_1, al_cons(Nins, al_cdr(Out)), al_cons(L0, al_cdr(OutLives))];
                    false -> case (((Op =:= 11) orelse (Op =:= 12)) andalso
                        (al_nth(1, Ins) =:= R) andalso
                        ((L0 band 65536) =:= 0) andalso
                        (not ((is_list(Rem) andalso Rem =/= []) andalso
                            (al_car(al_car(Rem)) =:= 15) andalso
                            (al_nth(1, al_car(Rem)) =:= R))) andalso
                        al_truthy(begin
                            Disp = case (Op =:= 11) of
                                true -> al_nth(2, Ins);
                                false -> al_wrap((0 - al_nth(2, Ins)))
                            end,
                            xa_be_x64_i32_fits(Disp)
                        end)) of
                        true -> Disp_1 = case (Op =:= 11) of
                            true -> al_nth(2, Ins);
                            false -> al_wrap((0 - al_nth(2, Ins)))
                        end,
                        Nins_1 = case (Disp_1 =:= 0) of
                            true -> [1, Dst, R];
                            false -> [14, Dst, R, Disp_1]
                        end,
                        Nlive_2 = xa_be_x64_lv_step(Nins_1, L0, LblToBid, LiveInM, CallArityM, RetMask),
                        [Rem, Nlive_2, al_cons(Nins_1, al_cdr(Out)), al_cons(L0, al_cdr(OutLives))];
                        false -> case ((Op =:= 23) andalso
                            (al_nth(1, Ins) =:= R) andalso
                            ((L0 band 65536) =:= 0) andalso
                            al_truthy(begin
                                S = al_nth(2, Ins),
                                ((not (S =:= 4)) andalso
                                    (not (S =:= 5)) andalso
                                    ((not ((R band 7) =:= 4)) orelse (not ((S band 7) =:= 4))))
                            end)) of
                            true -> S_1 = al_nth(2, Ins),
                            Swp = ((S_1 band 7) =:= 4),
                            Nins_2 = [
                                148,
                                Dst,
                                case al_truthy(Swp) of
                                    true -> S_1;
                                    false -> R
                                end,
                                case al_truthy(Swp) of
                                    true -> R;
                                    false -> S_1
                                end,
                                0,
                                0
                            ],
                            Nlive_3 = xa_be_x64_lv_step(Nins_2, L0, LblToBid, LiveInM, CallArityM, RetMask),
                            [Rem, Nlive_3, al_cons(Nins_2, al_cdr(Out)), al_cons(L0, al_cdr(OutLives))];
                            false -> case ((Op =:= 4) orelse (Op =:= 15) orelse (Op =:= 16)) of
                                true -> xa_be_x64_lv_fold_const_swap(
                                    Ins,
                                    Op,
                                    Rem,
                                    O0,
                                    Out,
                                    OutLives,
                                    LblToBid,
                                    LiveInM,
                                    CallArityM,
                                    RetMask
                                );
                                false -> case (is_list(Rem) andalso Rem =/= []) of
                                    true -> AluRw = xa_be_x64_lv_retarget_rmw(Ins, R, Dst),
                                    case (AluRw =:= nil orelse AluRw =:= []) of
                                        true -> nil;
                                        false ->
                                            ProdRw = xa_be_x64_lv_retarget_prod(al_car(Rem), R, Dst, nil),
                                            case (ProdRw =:= nil orelse ProdRw =:= []) of
                                                true -> nil;
                                                false ->
                                                    LMid = xa_be_x64_lv_step(AluRw, L0, LblToBid, LiveInM, CallArityM, RetMask),
                                                    case (ProdRw =:= drop) of
                                                        true -> [al_cdr(Rem), LMid, al_cons(AluRw, al_cdr(Out)), al_cons(L0, al_cdr(OutLives))];
                                                        false ->
                                                            LPre = xa_be_x64_lv_step(ProdRw, LMid, LblToBid, LiveInM, CallArityM, RetMask),
                                                            [al_cdr(Rem), LPre, [ProdRw | al_cons(AluRw, al_cdr(Out))], [LMid | al_cons(L0, al_cdr(OutLives))]]
                                                    end
                                            end
                                    end;
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Destination GPR written by a retargetable single-def producer instruction, or -1 otherwise.
% local
xa_be_x64_lv_prod_dst(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 4; AlCase_1 =:= 14; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 38; AlCase_1 =:= 40; AlCase_1 =:= 42; AlCase_1 =:= 44; AlCase_1 =:= 56; AlCase_1 =:= 69; AlCase_1 =:= 70; AlCase_1 =:= 77; AlCase_1 =:= 78; AlCase_1 =:= 80; AlCase_1 =:= 84; AlCase_1 =:= 93; AlCase_1 =:= 120; AlCase_1 =:= 132; AlCase_1 =:= 135; AlCase_1 =:= 139; AlCase_1 =:= 143; AlCase_1 =:= 148; AlCase_1 =:= 187; AlCase_1 =:= 189; AlCase_1 =:= 245; AlCase_1 =:= 246; AlCase_1 =:= 247 -> al_nth(1, Ins);
        163 -> case (al_nth(1, Ins) =:= al_nth(2, Ins)) of
            true -> al_nth(1, Ins);
            false -> -1
        end;
        145 -> al_nth(2, Ins);
        _ -> -1
    end.

%% Scan up to 3 independent straight-line ops past `ins` (producing `r`) for a terminal `(1 dst r)` with `r` dead,
%% retargeting `ins` in place without reordering loads/stores. Returns `(list nlive new-out new-lives)` or nil.
% local
xa_be_x64_lv_retarget_scan(Ins, R, Xs, Ls, Touched, Steps, MidRev, LblToBid, LiveInM, CallArityM, RetMask) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            X = al_car(Xs),
            Lx = al_car(Ls),
            case ((is_list(MidRev) andalso MidRev =/= []) andalso
                (al_car(X) =:= 1) andalso
                (al_nth(2, X) =:= R) andalso
                al_truthy(begin
                    Dst = al_nth(1, X),
                    ((not (Dst =:= R)) andalso
                        (not (Dst =:= 4)) andalso
                        (not (Dst =:= 5)) andalso
                        ((Lx band al_wrap((1 bsl (R band 63)))) =:= 0) andalso
                        ((Touched band (al_wrap((1 bsl (R band 63))) bor al_wrap((1 bsl (Dst band 63))))) =:= 0))
                end)) of
                true -> Rw = xa_be_x64_lv_retarget_prod(Ins, R, al_nth(1, X), nil),
                case (Rw =:= nil orelse Rw =:= []) of
                    true -> nil;
                    false ->
                        AllRev = case (Rw =:= drop) of
                            true -> MidRev;
                            false -> xa_append_fast(MidRev, [Rw])
                        end,
                        xa_be_x64_lv_prepend_rewritten(
                            AllRev,
                            Lx,
                            al_cdr(Xs),
                            al_cdr(Ls),
                            LblToBid,
                            LiveInM,
                            CallArityM,
                            RetMask
                        )
                end;
                false -> case (Steps =< 0) of
                    true -> nil;
                    false -> Mw = xa_be_x64_lv_straight_rw_mask(X),
                    case ((Mw < 0) orelse (not ((Mw band al_wrap((1 bsl (R band 63)))) =:= 0))) of
                        true -> nil;
                        false ->
                            xa_be_x64_lv_retarget_scan(
                                Ins,
                                R,
                                al_cdr(Xs),
                                al_cdr(Ls),
                                (Touched bor Mw),
                                al_wrap((Steps - 1)),
                                al_cons(X, MidRev),
                                LblToBid,
                                LiveInM,
                                CallArityM,
                                RetMask
                            )
                    end
                end
            end
    end.

%% Try Rule 5d/7 (1-op add/sub->lea commute past `o0`, or in-place producer retarget across 1..3 independent ops),
%% returning `(list nlive new-out new-lives)` or nil.
xa_be_x64_lv_try_mov_next2(Ins, Op, Rem, O0, O1, L1, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask) ->
    Op0 = al_car(O0),
    Dst = case (is_list(O1) andalso O1 =/= []) of
        true -> al_nth(1, O1);
        false -> -1
    end,
    R = case (is_list(O1) andalso O1 =/= []) of
        true -> al_nth(2, O1);
        false -> -1
    end,
    case ((is_list(O1) andalso O1 =/= []) andalso
        (al_car(O1) =:= 1) andalso
        (not (Dst =:= R)) andalso
        (not (Dst =:= 4)) andalso
        (not (Dst =:= 5)) andalso
        (not (R =:= 4)) andalso
        (not (R =:= 5)) andalso
        ((L1 band al_wrap((1 bsl (R band 63)))) =:= 0) andalso
        ((Op =:= 11) orelse (Op =:= 12)) andalso
        (al_nth(1, Ins) =:= R) andalso
        (not ((is_list(Rem) andalso Rem =/= []) andalso
            (al_car(al_car(Rem)) =:= 15) andalso
            (al_nth(1, al_car(Rem)) =:= R))) andalso
        ((L1 band 65536) =:= 0) andalso
        ((Op0 =:= 1) orelse (Op0 =:= 2) orelse (Op0 =:= 4) orelse (Op0 =:= 14)) andalso
        (not (al_nth(1, O0) =:= R)) andalso
        (not (al_nth(1, O0) =:= Dst)) andalso
        ((Op0 =:= 4) orelse (not (al_nth(2, O0) =:= R))) andalso
        al_truthy(xa_be_x64_i32_fits(
            case (Op =:= 11) of
                true -> al_nth(2, Ins);
                false -> al_wrap((0 - al_nth(2, Ins)))
            end
        ))) of
        true -> Disp = case (Op =:= 11) of
            true -> al_nth(2, Ins);
            false -> al_wrap((0 - al_nth(2, Ins)))
        end,
        Nins = case (Disp =:= 0) of
            true -> [1, Dst, R];
            false -> [14, Dst, R, Disp]
        end,
        LMid = xa_be_x64_lv_step(Nins, L1, LblToBid, LiveInM, CallArityM, RetMask),
        Nlive = xa_be_x64_lv_step(O0, LMid, LblToBid, LiveInM, CallArityM, RetMask),
        [Nlive, [O0 | al_cons(Nins, al_cdr(al_cdr(Out)))], [LMid | al_cons(L1, al_cdr(al_cdr(OutLives)))]];
        false -> Pr = xa_be_x64_lv_prod_dst(Ins),
        case ((Pr < 0) orelse (Pr =:= 4) orelse (Pr =:= 5)) of
            true -> nil;
            false ->
                xa_be_x64_lv_retarget_scan(
                    Ins,
                    Pr,
                    Out,
                    OutLives,
                    0,
                    3,
                    nil,
                    LblToBid,
                    LiveInM,
                    CallArityM,
                    RetMask
                )
        end
    end.

%% Return the 16-bit GPR read/write mask for a straight-line instruction with no implicit GPRs, or -1 otherwise.
xa_be_x64_lv_straight_rw_mask(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 14; AlCase_1 =:= 22; AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 28; AlCase_1 =:= 37; AlCase_1 =:= 38; AlCase_1 =:= 56; AlCase_1 =:= 69; AlCase_1 =:= 77; AlCase_1 =:= 78; AlCase_1 =:= 189; AlCase_1 =:= 135; AlCase_1 =:= 139; AlCase_1 =:= 143; AlCase_1 =:= 245; AlCase_1 =:= 163 -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        AlCase_2 when AlCase_2 =:= 4; AlCase_2 =:= 10; AlCase_2 =:= 11; AlCase_2 =:= 12; AlCase_2 =:= 13; AlCase_2 =:= 15; AlCase_2 =:= 16; AlCase_2 =:= 31; AlCase_2 =:= 32; AlCase_2 =:= 33; AlCase_2 =:= 34; AlCase_2 =:= 35; AlCase_2 =:= 36; AlCase_2 =:= 61; AlCase_2 =:= 62; AlCase_2 =:= 70; AlCase_2 =:= 80; AlCase_2 =:= 84; AlCase_2 =:= 93; AlCase_2 =:= 96; AlCase_2 =:= 98; AlCase_2 =:= 107; AlCase_2 =:= 115; AlCase_2 =:= 122; AlCase_2 =:= 128; AlCase_2 =:= 132; AlCase_2 =:= 137; AlCase_2 =:= 183; AlCase_2 =:= 138; AlCase_2 =:= 207; AlCase_2 =:= 141; AlCase_2 =:= 142; AlCase_2 =:= 151 -> al_wrap((1 bsl (al_nth(1, Ins) band 63)));
        AlCase_3 when AlCase_3 =:= 71; AlCase_3 =:= 79; AlCase_3 =:= 81; AlCase_3 =:= 92; AlCase_3 =:= 95; AlCase_3 =:= 97; AlCase_3 =:= 106; AlCase_3 =:= 111; AlCase_3 =:= 114; AlCase_3 =:= 121; AlCase_3 =:= 126; AlCase_3 =:= 127; AlCase_3 =:= 134; AlCase_3 =:= 140; AlCase_3 =:= 171 -> al_wrap((1 bsl (al_nth(2, Ins) band 63)));
        AlCase_4 when AlCase_4 =:= 3; AlCase_4 =:= 39; AlCase_4 =:= 136; AlCase_4 =:= 144 -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))));
        AlCase_5 when AlCase_5 =:= 40; AlCase_5 =:= 41; AlCase_5 =:= 42; AlCase_5 =:= 43; AlCase_5 =:= 44; AlCase_5 =:= 187; AlCase_5 =:= 45; AlCase_5 =:= 188; AlCase_5 =:= 190; AlCase_5 =:= 120; AlCase_5 =:= 148; AlCase_5 =:= 246; AlCase_5 =:= 247; AlCase_5 =:= 248 -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))));
        AlCase_6 when AlCase_6 =:= 196; AlCase_6 =:= 197; AlCase_6 =:= 210 -> (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))));
        211 -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        AlCase_7 when AlCase_7 =:= 76; AlCase_7 =:= 145 -> (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))));
        150 -> 0;
        _ -> -1
    end.

%% True when `(145 w r r)` is followed within `steps` straight-line instructions not touching `r` by an equal-or-narrower
%% store of `r` (not using `r` as base or index) after which `r` is dead in `ls`.
% local
xa_be_x64_lv_dead_sext_p(W, R, Xs, Ls, Steps) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            X = al_car(Xs),
            Lx = al_car(Ls),
            Xop = al_car(X),
            Rbit = al_wrap((1 bsl (R band 63))),
            case (((Xop =:= 39) orelse ((Xop =:= 144) andalso (W >= 16)) orelse ((Xop =:= 136) andalso (W >= 32))) andalso
                (al_nth(3, X) =:= R) andalso
                (not (al_nth(1, X) =:= R))) of
                true -> ((Lx band Rbit) =:= 0);
                false -> case (((Xop =:= 41) orelse (((Xop =:= 43) orelse (Xop =:= 248)) andalso (W >= 32))) andalso
                    (al_nth(3, X) =:= R) andalso
                    (not (al_nth(1, X) =:= R)) andalso
                    (not (al_nth(2, X) =:= R))) of
                    true -> ((Lx band Rbit) =:= 0);
                    false -> case (Steps =< 0) of
                        true -> nil;
                        false -> Rw = xa_be_x64_lv_straight_rw_mask(X),
                        case ((Rw >= 0) andalso ((Rw band Rbit) =:= 0)) of
                            true -> xa_be_x64_lv_dead_sext_p(W, R, al_cdr(Xs), al_cdr(Ls), al_wrap((Steps - 1)));
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Return the GPR tested against zero by `(28 r r)` or `(10 r 0)`, or -1 otherwise.
% local
xa_be_x64_lv_nz_test_reg(Ins) ->
    Op = al_car(Ins),
    case ((Op =:= 28) andalso (al_nth(1, Ins) =:= al_nth(2, Ins))) of
        true -> al_nth(1, Ins);
        false -> case ((Op =:= 10) andalso is_number(al_nth(2, Ins)) andalso (al_nth(2, Ins) =:= 0)) of
            true -> al_nth(1, Ins);
            false -> -1
        end
    end.

%% True when `(xs, ls)` begins with `mov $imm, r11; bsf/bsr dst, src; cmove dst, r11` with `src/dst != r11` and `r11` dead after `cmove`.
% local
xa_be_x64_lv_ctz_guard_match_p(Src, Xs, Ls) ->
    case ((Src >= 0) andalso
        (not (Src =:= 11)) andalso
        (is_list(Xs) andalso Xs =/= []) andalso
        al_pairp(al_cdr(Xs)) andalso
        al_pairp(al_cdr(al_cdr(Xs)))) of
        true ->
            X0 = al_nth(0, Xs),
            X1 = al_nth(1, Xs),
            X2 = al_nth(2, Xs),
            L2 = al_nth(2, Ls),
            case (al_car(X0) =:= 4) of
                true ->
                    case (al_nth(1, X0) =:= 11) of
                        true ->
                            case ((al_car(X1) =:= 78) orelse (al_car(X1) =:= 139)) of
                                true ->
                                    case (al_nth(2, X1) =:= Src) of
                                        true ->
                                            begin
                                                Dst = al_nth(1, X1),
                                                ((not (Dst =:= 11)) andalso
                                                    (al_car(X2) =:= 76) andalso
                                                    (al_nth(1, X2) =:= "e") andalso
                                                    (al_nth(2, X2) =:= Dst) andalso
                                                    (al_nth(3, X2) =:= 11) andalso
                                                    ((L2 band 2048) =:= 0))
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

%% Drop redundant `mov $imm, r11; ...; cmove dst, r11` around `bsf`/`bsr` immediately after `test/cmp src, 0; je lbl`.
% local
xa_be_x64_lv_rw_nz_ctz(Ins, Rem, O0, O0Op, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask) ->
    Src = xa_be_x64_lv_nz_test_reg(Ins),
    case ((Src >= 0) andalso
        ((O0Op =:= 5) orelse (O0Op =:= 6)) andalso
        (al_nth(1, O0) =:= "e") andalso
        al_truthy(xa_be_x64_lv_ctz_guard_match_p(Src, al_cdr(Out), al_cdr(OutLives)))) of
        true ->
            O2 = al_nth(2, Out),
            L3 = al_nth(3, OutLives),
            TailO = al_cdr(al_cdr(al_cdr(al_cdr(Out)))),
            TailL = al_cdr(al_cdr(al_cdr(al_cdr(OutLives)))),
            L0New = xa_be_x64_lv_step(O2, L3, LblToBid, LiveInM, CallArityM, RetMask),
            LIns = xa_be_x64_lv_step(O0, L0New, LblToBid, LiveInM, CallArityM, RetMask),
            Nlive = xa_be_x64_lv_step(Ins, LIns, LblToBid, LiveInM, CallArityM, RetMask),
            [Rem, Nlive, [Ins | [O0 | al_cons(O2, TailO)]], [LIns | [L0New | al_cons(L3, TailL)]]];
        false -> nil
    end.

%% Finalize a rewritten block, stripping a leading `mov $imm, r11; ...; cmove dst, r11` when `nz-r` is proven non-zero on entry.
% local
xa_be_x64_lv_finish_blk(NzR, Out, OutLives) ->
    case al_truthy(xa_be_x64_lv_ctz_guard_match_p(NzR, Out, OutLives)) of
        true -> al_cons(al_nth(1, Out), al_cdr(al_cdr(al_cdr(Out))));
        false -> Out
    end.

%% Live-in mask of local jump target `lbl`, or -1 when it is not a block of this function or liveness is unsolved.
xa_be_x64_lv_tgt_in(Lbl, LblToBid, LiveInM) ->
    Tbid = case ((LiveInM =:= nil orelse LiveInM =:= []) orelse (LblToBid =:= nil orelse LblToBid =:= [])) of
        true -> nil;
        false -> maps:get(Lbl, LblToBid, nil)
    end,
    case (Tbid =:= nil orelse Tbid =:= []) of
        true -> -1;
        false ->
            V = xa_be_x64_lv_get(LiveInM, Tbid),
            case (V =:= nil orelse V =:= []) of
                true -> 0;
                false -> V
            end
    end.

%% True when RFLAGS (bit 65536) is dead at jump target `lbl` (local block or external non-local ABI/trap label).
% local
xa_be_x64_lv_tgt_fl_dead_p(Lbl, LblToBid, LiveInM) ->
    Tin = xa_be_x64_lv_tgt_in(Lbl, LblToBid, LiveInM),
    case (Tin >= 0) of
        true -> ((Tin band 65536) =:= 0);
        false -> (not al_truthy(xa_be_x64_peep_local_lbl_p(Lbl)))
    end.

%% True when flags consumer `o0` (jcc, setcc or cmovcc) reads only ZF or SF (`e`, `ne`, `s`, `ns`) and RFLAGS is dead
%% after it on every path (`l0` = live after `o0`; a jcc needs a local or external target whose live-in lacks RFLAGS).
% local
xa_be_x64_lv_zs_use_p(O0, L0, LblToBid, LiveInM) ->
    case ((L0 band 65536) =:= 0) of
        true ->
            case al_truthy(begin
                Cc = al_nth(1, O0),
                ((Cc =:= "e") orelse (Cc =:= "ne") orelse (Cc =:= "s") orelse (Cc =:= "ns"))
            end) of
                true ->
                    case al_car(O0) of
                        AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6 -> xa_be_x64_lv_tgt_fl_dead_p(al_nth(2, O0), LblToBid, LiveInM);
                        AlCase_2 when AlCase_2 =:= 76; AlCase_2 =:= 140 -> true;
                        _ -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when `p` leaves ZF and SF exactly as `test r, r` on its 64-bit result in `r` would: add, sub, and, or, xor, neg,
%% or a shift by a count that is nonzero mod 64 (a zero count leaves RFLAGS untouched). Immediate forms with a zero
%% operand are excluded because the assembler peepholes may delete them; `imul` leaves ZF and SF undefined.
% local
xa_be_x64_lv_zs_src_p(P, R) ->
    case (is_list(P) andalso P =/= []) of
        true ->
            case al_car(P) of
                AlCase_1 when AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 61 -> (al_nth(1, P) =:= R);
                AlCase_2 when AlCase_2 =:= 11; AlCase_2 =:= 12; AlCase_2 =:= 31; AlCase_2 =:= 32; AlCase_2 =:= 33 -> ((al_nth(1, P) =:= R) andalso is_number(al_nth(2, P)) andalso (not (al_nth(2, P) =:= 0)));
                AlCase_3 when AlCase_3 =:= 34; AlCase_3 =:= 35; AlCase_3 =:= 36 -> ((al_nth(1, P) =:= R) andalso
                    is_number(al_nth(2, P)) andalso
                    (not ((al_nth(2, P) band 63) =:= 0)));
                _ -> nil
            end;
        false -> nil
    end.

%% `shr t, 63` (after an optional `mov t, r`) right before `test t, t` whose jcc `o0` reads ZF only: when `t` is dead
%% after the jcc on both paths, returns `(cons src rest)` (the register whose sign bit the jcc can test directly and the
%% instructions before the idiom), else nil.
% local
xa_be_x64_lv_sign_src(Tr, Rem, O0, L0, LblToBid, LiveInM) ->
    P = al_car(Rem),
    case (((al_car(O0) =:= 5) orelse (al_car(O0) =:= 6)) andalso
        ((al_nth(1, O0) =:= "e") orelse (al_nth(1, O0) =:= "ne")) andalso
        (al_car(P) =:= 35) andalso
        (al_nth(1, P) =:= Tr) andalso
        (al_nth(2, P) =:= 63) andalso
        ((L0 band al_wrap((1 bsl (Tr band 63)))) =:= 0) andalso
        ((xa_be_x64_lv_tgt_in(al_nth(2, O0), LblToBid, LiveInM) band al_wrap((1 bsl (Tr band 63)))) =:= 0)) of
        true ->
            Q = case al_pairp(al_cdr(Rem)) of
                true -> al_nth(1, Rem);
                false -> nil
            end,
            case ((is_list(Q) andalso Q =/= []) andalso
                (al_car(Q) =:= 1) andalso
                (al_nth(1, Q) =:= Tr) andalso
                (not (al_nth(2, Q) =:= Tr)) andalso
                (not (al_nth(2, Q) =:= 4)) andalso
                (not (al_nth(2, Q) =:= 5))) of
                true -> al_cons(al_nth(2, Q), al_cdr(al_cdr(Rem)));
                false -> al_cons(Tr, al_cdr(Rem))
            end;
        false -> nil
    end.

%% Zero-test elision at `ins` = `test r, r` / `cmp r, 0` feeding only the ZF/SF consumer `o0`: the test vanishes when
%% the instruction before it already set ZF and SF from `r`, and `mov t, r; shr t, 63; test t, t; jne/je L` with `t`
%% dead becomes `test r, r; js/jns L`. Returns the rewrite continuation `(rem live out out-lives)` or nil.
% local
xa_be_x64_lv_rw_test_elide(Ins, Rem, Live, O0, L0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask) ->
    R = xa_be_x64_lv_nz_test_reg(Ins),
    case ((R < 0) orelse
        (R =:= 4) orelse
        (R =:= 5) orelse
        (not (is_list(Rem) andalso Rem =/= [])) orelse
        (not al_truthy(xa_be_x64_lv_zs_use_p(O0, L0, LblToBid, LiveInM)))) of
        true -> nil;
        false ->
            Sg = xa_be_x64_lv_sign_src(R, Rem, O0, L0, LblToBid, LiveInM),
            case (not (Sg =:= nil orelse Sg =:= [])) of
                true -> Nt = [28, al_car(Sg), al_car(Sg)],
                Nj = [
                    al_car(O0),
                    case (al_nth(1, O0) =:= "ne") of
                        true -> "s";
                        false -> "ns"
                    end,
                    al_nth(2, O0)
                ],
                Lj = xa_be_x64_lv_step(Nj, L0, LblToBid, LiveInM, CallArityM, RetMask),
                [
                    al_cdr(Sg),
                    xa_be_x64_lv_step(Nt, Lj, LblToBid, LiveInM, CallArityM, RetMask),
                    [Nt | al_cons(Nj, al_cdr(Out))],
                    [Lj | al_cons(L0, al_cdr(OutLives))]
                ];
                false -> case al_truthy(xa_be_x64_lv_zs_src_p(al_car(Rem), R)) of
                    true -> [Rem, Live, Out, OutLives];
                    false -> nil
                end
            end
    end.

%% Zero-test rewrites at `ins` = `test r, r` / `cmp r, 0`: the guarded `bsf`/`bsr` cleanup, else zero-test elision.
% local
xa_be_x64_lv_rw_test(Ins, Rem, Live, O0, L0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask) ->
    H = xa_be_x64_lv_rw_nz_ctz(
        Ins,
        Rem,
        O0,
        al_car(O0),
        Out,
        OutLives,
        LblToBid,
        LiveInM,
        CallArityM,
        RetMask
    ),
    case (H =:= nil orelse H =:= []) of
        true ->
            xa_be_x64_lv_rw_test_elide(
                Ins,
                Rem,
                Live,
                O0,
                L0,
                Out,
                OutLives,
                LblToBid,
                LiveInM,
                CallArityM,
                RetMask
            );
        false -> H
    end.

%% Merge label `lbl`'s incoming non-zero register provenance (`r >= 0` or `-1` for mixed/poisoned) into `m`.
% local
xa_be_x64_lv_nz_lbl_merge(M, Lbl, R) ->
    Cur = maps:get(Lbl, M, nil),
    case (Cur =:= nil orelse Cur =:= []) of
        true -> al_put(M, Lbl, R);
        false -> case (Cur =:= R) of
            true -> M;
            false -> al_put(M, Lbl, -1)
        end
    end.

%% Scan one block's reversed instructions for `test/cmp r, 0; jne lbl` provenance, poisoning all other label uses;
%% returns `nil` if an indirect `jmp-r` (op 60) is present.
% local
xa_be_x64_lv_nz_scan_rev(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            Rest = al_cdr(Xs),
            case Op of
                60 -> nil;
                AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6 -> R = case ((al_nth(1, Ins) =:= "ne") andalso (is_list(Rest) andalso Rest =/= [])) of
                    true -> xa_be_x64_lv_nz_test_reg(al_car(Rest));
                    false -> -1
                end,
                xa_be_x64_lv_nz_scan_rev(Rest, xa_be_x64_lv_nz_lbl_merge(M, al_nth(2, Ins), R));
                AlCase_2 when AlCase_2 =:= 7; AlCase_2 =:= 8; AlCase_2 =:= 9; AlCase_2 =:= 17; AlCase_2 =:= 47 -> xa_be_x64_lv_nz_scan_rev(Rest, al_put(M, al_nth(1, Ins), -1));
                AlCase_3 when AlCase_3 =:= 15; AlCase_3 =:= 16; AlCase_3 =:= 180 -> xa_be_x64_lv_nz_scan_rev(Rest, al_put(M, al_nth(2, Ins), -1));
                _ -> xa_be_x64_lv_nz_scan_rev(Rest, M)
            end
    end.

%% Build a map from local labels to a GPR guaranteed non-zero on every incoming edge, or `nil` if indirect jumps exist.
% local
xa_be_x64_lv_nz_lbls(Blks, I, Nb, M) ->
    case (I >= Nb) of
        true -> M;
        false ->
            M1 = xa_be_x64_lv_nz_scan_rev(al_at(al_at(Blks, I), 2), M),
            case (M1 =:= nil orelse M1 =:= []) of
                true -> nil;
                false -> xa_be_x64_lv_nz_lbls(Blks, al_wrap((I + 1)), Nb, M1)
            end
    end.

%% Per-opcode backward liveness folds for `xa-be-x64-lv-rewrite-blk`, falling through to `xa-be-x64-lv-rw-extra`.
% local
xa_be_x64_lv_rw_op(Ins, Op, Rem, Live, O0, O0Op, L0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask, LocalSlotM) ->
    Hit = case Op of
        AlCase_1 when AlCase_1 =:= 10; AlCase_1 =:= 28 -> xa_be_x64_lv_rw_test(Ins, Rem, Live, O0, L0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask);
        140 -> xa_be_x64_lv_rw_setcc(Ins, Rem, O0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask);
        AlCase_2 when AlCase_2 =:= 38; AlCase_2 =:= 40; AlCase_2 =:= 135; AlCase_2 =:= 42 -> R = al_nth(1, Ins),
        case ((Op =:= 42) andalso
            (O0Op =:= 145) andalso
            (al_nth(1, O0) =:= 32) andalso
            (al_nth(3, O0) =:= R) andalso
            ((al_nth(2, O0) =:= R) orelse ((L0 band al_wrap((1 bsl (R band 63)))) =:= 0))) of
            true -> Nd = al_nth(2, O0),
            Nins = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(Ins))))) of
                true -> [120, Nd, al_nth(2, Ins), al_nth(3, Ins), al_nth(4, Ins)];
                false -> [120, Nd, al_nth(2, Ins), al_nth(3, Ins)]
            end,
            [
                Rem,
                xa_be_x64_lv_step(Nins, L0, LblToBid, LiveInM, CallArityM, RetMask),
                al_cons(Nins, al_cdr(Out)),
                al_cons(L0, al_cdr(OutLives))
            ];
            false -> case ((O0Op =:= 34) andalso
                (al_nth(1, O0) =:= R) andalso
                (not (R =:= 4)) andalso
                (not (R =:= 5)) andalso
                is_number(al_nth(2, O0)) andalso
                (al_nth(2, O0) >= 1) andalso
                (al_nth(2, O0) =< 3)) of
                true -> K = al_nth(2, O0),
                Ch = xa_be_x64_lv_shl_cmp_chain(
                    R,
                    K,
                    al_wrap((al_wrap((1 bsl (K band 63))) - 1)),
                    al_cdr(Out),
                    al_cdr(OutLives),
                    LblToBid,
                    LiveInM,
                    8,
                    nil
                ),
                case (Ch =:= nil orelse Ch =:= []) of
                    true -> nil;
                    false ->
                        Res = xa_be_x64_lv_prepend_rewritten(
                            xa_append_fast(al_nth(0, Ch), [Ins]),
                            al_nth(1, Ch),
                            al_nth(2, Ch),
                            al_nth(3, Ch),
                            LblToBid,
                            LiveInM,
                            CallArityM,
                            RetMask
                        ),
                        [Rem, al_nth(0, Res), al_nth(1, Res), al_nth(2, Res)]
                end;
                false -> nil
            end
        end;
        15 -> R_1 = al_nth(1, Ins),
        case (((L0 band al_wrap((1 bsl (R_1 band 63)))) =:= 0) andalso
            (((O0Op =:= 2) andalso (al_nth(2, O0) =:= R_1) andalso (al_nth(3, O0) =:= 0)) orelse
                ((O0Op =:= 3) andalso
                    (al_nth(1, O0) =:= R_1) andalso
                    (al_nth(2, O0) =:= 0) andalso
                    (not (al_nth(3, O0) =:= R_1)) andalso
                    (not (al_nth(3, O0) =:= 11)) andalso
                    ((L0 band 2048) =:= 0)))) of
            true ->
                Lbl = al_nth(2, Ins),
                Nins_1 = case (O0Op =:= 2) of
                    true -> [16, al_nth(1, O0), Lbl];
                    false -> [17, Lbl, al_nth(3, O0)]
                end,
                Nlive = xa_be_x64_lv_step(Nins_1, L0, LblToBid, LiveInM, CallArityM, RetMask),
                [Rem, Nlive, al_cons(Nins_1, al_cdr(Out)), al_cons(L0, al_cdr(OutLives))];
            false -> nil
        end;
        AlCase_3 when AlCase_3 =:= 11; AlCase_3 =:= 12 -> D = al_nth(1, Ins),
        Dp = case (Op =:= 11) of
            true -> al_nth(2, Ins);
            false -> al_wrap((0 - al_nth(2, Ins)))
        end,
        case ((O0Op =:= 23) andalso
            (al_nth(1, O0) =:= D) andalso
            (not (D =:= 4)) andalso
            (not (D =:= 5)) andalso
            al_truthy(begin
                S = al_nth(2, O0),
                ((not (S =:= D)) andalso (not (S =:= 4)) andalso (not (S =:= 5)))
            end) andalso
            ((L0 band 65536) =:= 0) andalso
            al_truthy(xa_be_x64_i32_fits(Dp))) of
            true ->
                F = [148, D, D, al_nth(2, O0), 0, Dp],
                [
                    Rem,
                    xa_be_x64_lv_step(F, L0, LblToBid, LiveInM, CallArityM, RetMask),
                    al_cons(F, al_cdr(Out)),
                    al_cons(L0, al_cdr(OutLives))
                ];
            false -> nil
        end;
        14 -> xa_be_x64_lv_rw_lea(Ins, Rem, O0, O0Op, L0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask);
        23 -> F_1 = xa_be_x64_lv_fold_add_sib(al_nth(1, Ins), al_nth(2, Ins), O0, L0),
        case (F_1 =:= nil orelse F_1 =:= []) of
            true -> nil;
            false ->
                [
                    Rem,
                    xa_be_x64_lv_step(F_1, L0, LblToBid, LiveInM, CallArityM, RetMask),
                    al_cons(F_1, al_cdr(Out)),
                    al_cons(L0, al_cdr(OutLives))
                ]
        end;
        34 -> F_2 = xa_be_x64_lv_fold_shl_add(al_nth(1, Ins), al_nth(2, Ins), O0, L0),
        case (F_2 =:= nil orelse F_2 =:= []) of
            true -> nil;
            false ->
                [
                    Rem,
                    xa_be_x64_lv_step(F_2, L0, LblToBid, LiveInM, CallArityM, RetMask),
                    al_cons(F_2, al_cdr(Out)),
                    al_cons(L0, al_cdr(OutLives))
                ]
        end;
        148 -> F_3 = xa_be_x64_lv_fold_leasib(Ins, O0, L0),
        case (F_3 =:= nil orelse F_3 =:= []) of
            true -> nil;
            false ->
                [
                    Rem,
                    xa_be_x64_lv_step(F_3, L0, LblToBid, LiveInM, CallArityM, RetMask),
                    al_cons(F_3, al_cdr(Out)),
                    al_cons(L0, al_cdr(OutLives))
                ]
        end;
        1 -> xa_be_x64_lv_rw_mov(Ins, Rem, O0, O0Op, L0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask);
        _ -> nil
    end,
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> Hit;
        false ->
            xa_be_x64_lv_rw_extra(
                Ins,
                Op,
                Rem,
                O0,
                O0Op,
                L0,
                Out,
                OutLives,
                LblToBid,
                LiveInM,
                CallArityM,
                RetMask,
                LocalSlotM
            )
    end.

%% Rewrite one basic block backwards using exact 17-bit liveness (`out-lives` parallels `out`, holding the exact
%% live-after mask of each instruction in `out`): dead-def deletion, zero-idiom `xor32`, dead-dst `and->test`,
%% `setcc+movzx+test+jcc/cmovcc` collapse, zero-test elision, `lea`/`add`/`shl`/`lea-sib` SIB folding, multi-cmp
%% `movzx/movl+shl+cmp` elision, spill-cache promotion, emergency-scratch elimination, and producer-to-copy retargeting.
xa_be_x64_lv_rewrite_blk(RevInsts, Live, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask, SafeSlotMin, NzR, LocalSlotM) ->
    case (RevInsts =:= nil orelse RevInsts =:= []) of
        true -> xa_be_x64_lv_finish_blk(NzR, Out, OutLives);
        false ->
            Ins0 = al_car(RevInsts),
            Rem = al_cdr(RevInsts),
            Op0In = al_car(Ins0),
            Ins = case ((Op0In =:= 4) andalso (al_nth(2, Ins0) =:= 0) andalso ((Live band 65536) =:= 0)) of
                true -> [163, al_nth(1, Ins0), al_nth(1, Ins0)];
                false -> case ((Op0In =:= 31) andalso
                    al_truthy(begin
                        R = al_nth(1, Ins0),
                        Imm = al_nth(2, Ins0),
                        case (not (R =:= 4)) of
                            true ->
                                case (not (R =:= 5)) of
                                    true ->
                                        case (((Imm >= 0) andalso (Imm =< 127)) orelse
                                            ((not (R =:= 0)) andalso al_truthy(xa_be_x64_i32_fits(Imm)))) of
                                            true ->
                                                (((Live band al_wrap((1 bsl (R band 63)))) =:= 0) andalso (not ((Live band 65536) =:= 0)));
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end)) of
                    true -> [13, al_nth(1, Ins0), al_nth(2, Ins0)];
                    false -> case ((Op0In =:= 26) andalso
                        (not (al_nth(1, Ins0) =:= 4)) andalso
                        (not (al_nth(1, Ins0) =:= 5)) andalso
                        ((Live band al_wrap((1 bsl (al_nth(1, Ins0) band 63)))) =:= 0) andalso
                        (not ((Live band 65536) =:= 0))) of
                        true -> [28, al_nth(1, Ins0), al_nth(2, Ins0)];
                        false -> case ((Op0In =:= 77) andalso
                            ((Live band 65536) =:= 0) andalso
                            al_truthy(begin
                                D = al_nth(1, Ins0),
                                S = al_nth(2, Ins0),
                                ((not (D =:= 4)) andalso
                                    (not (D =:= 5)) andalso
                                    (not (S =:= 4)) andalso
                                    (not (S =:= 5)) andalso
                                    (not ((S band 7) =:= 4)) andalso
                                    (xa_be_x64_mul_lea_sc(al_nth(3, Ins0)) > 0))
                            end)) of
                            true -> [148, al_nth(1, Ins0), al_nth(2, Ins0), al_nth(2, Ins0), xa_be_x64_mul_lea_sc(al_nth(3, Ins0)), 0];
                            false -> Ins0
                        end
                    end
                end
            end,
            Op = al_car(Ins),
            case (al_truthy(xa_be_x64_lv_dead_def_p(Ins, Live)) orelse
                ((Op =:= 3) andalso
                    (not (LocalSlotM =:= nil orelse LocalSlotM =:= [])) andalso
                    (al_nth(1, Ins) =:= 5) andalso
                    maps:is_key(al_nth(2, Ins), LocalSlotM) andalso
                    al_truthy(xa_be_x64_lv_local_slot_dead_p(Out, al_nth(2, Ins)))) orelse
                ((Op =:= 145) andalso
                    (al_nth(2, Ins) =:= al_nth(3, Ins)) andalso
                    al_truthy(begin
                        W = al_nth(1, Ins),
                        case ((W =:= 8) orelse (W =:= 16) orelse (W =:= 32)) of
                            true ->
                                xa_be_x64_lv_dead_sext_p(W, al_nth(2, Ins), Out, OutLives, 8);
                            false -> nil
                        end
                    end))) of
                true -> xa_be_x64_lv_rewrite_blk(
                    Rem,
                    Live,
                    Out,
                    OutLives,
                    LblToBid,
                    LiveInM,
                    CallArityM,
                    RetMask,
                    SafeSlotMin,
                    NzR,
                    LocalSlotM
                );
                false -> case (Out =:= nil orelse Out =:= []) of
                    true -> Nlive = xa_be_x64_lv_step(Ins, Live, LblToBid, LiveInM, CallArityM, RetMask),
                    xa_be_x64_lv_rewrite_blk(
                        Rem,
                        Nlive,
                        al_cons(Ins, Out),
                        al_cons(Live, OutLives),
                        LblToBid,
                        LiveInM,
                        CallArityM,
                        RetMask,
                        SafeSlotMin,
                        NzR,
                        LocalSlotM
                    );
                    false -> O0 = al_car(Out),
                    O0Op = al_car(O0),
                    L0 = al_car(OutLives),
                    ResSp = case ((O0Op =:= 3) andalso
                        (not (SafeSlotMin =:= nil orelse SafeSlotMin =:= [])) andalso
                        (al_nth(1, O0) =:= 5) andalso
                        (al_nth(3, O0) =:= 11) andalso
                        (al_nth(2, O0) < 0) andalso
                        (al_nth(2, O0) >= SafeSlotMin) andalso
                        ((L0 band 2048) =:= 0) andalso
                        (not al_null(xa_be_x64_lv_retarget_prod(Ins, 11, 10, true)))) of
                        true -> xa_be_x64_lv_sc_find(al_cdr(Out), al_cdr(OutLives), al_nth(2, O0), 6, L0, nil);
                        false -> nil
                    end,
                    case (not (ResSp =:= nil orelse ResSp =:= [])) of
                        true ->
                            Off = al_nth(2, O0),
                            Rf = al_nth(0, ResSp),
                            RUse = al_nth(1, ResSp),
                            MidRev = al_nth(2, ResSp),
                            LLd = al_nth(3, ResSp),
                            TailO = al_nth(4, ResSp),
                            TailL = al_nth(5, ResSp),
                            InsRw = xa_be_x64_lv_retarget_prod(Ins, 11, Rf, true),
                            O0Rw = [3, 5, Off, Rf],
                            PreRev = case (Rf =:= RUse) of
                                true -> MidRev;
                                false -> al_cons([1, RUse, Rf], MidRev)
                            end,
                            AllRev = begin
                                W0 = xa_append_fast(PreRev, [O0Rw]),
                                case (InsRw =:= drop) of
                                    true -> W0;
                                    false -> xa_append_fast(W0, [InsRw])
                                end
                            end,
                            Res = xa_be_x64_lv_prepend_rewritten(AllRev, LLd, TailO, TailL, LblToBid, LiveInM, CallArityM, RetMask),
                            xa_be_x64_lv_rewrite_blk(
                                Rem,
                                al_nth(0, Res),
                                al_nth(1, Res),
                                al_nth(2, Res),
                                LblToBid,
                                LiveInM,
                                CallArityM,
                                RetMask,
                                SafeSlotMin,
                                NzR,
                                LocalSlotM
                            );
                        false ->
                            OpHit = xa_be_x64_lv_rw_op(
                                Ins,
                                Op,
                                Rem,
                                Live,
                                O0,
                                O0Op,
                                L0,
                                Out,
                                OutLives,
                                LblToBid,
                                LiveInM,
                                CallArityM,
                                RetMask,
                                LocalSlotM
                            ),
                            case (not (OpHit =:= nil orelse OpHit =:= [])) of
                                true ->
                                    xa_be_x64_lv_rewrite_blk(
                                        al_nth(0, OpHit),
                                        al_nth(1, OpHit),
                                        al_nth(2, OpHit),
                                        al_nth(3, OpHit),
                                        LblToBid,
                                        LiveInM,
                                        CallArityM,
                                        RetMask,
                                        SafeSlotMin,
                                        NzR,
                                        LocalSlotM
                                    );
                                false ->
                                    Mv1 = case (O0Op =:= 1) of
                                        true ->
                                            xa_be_x64_lv_try_mov_next(
                                                Ins,
                                                Op,
                                                Rem,
                                                O0,
                                                L0,
                                                Out,
                                                OutLives,
                                                LblToBid,
                                                LiveInM,
                                                CallArityM,
                                                RetMask
                                            );
                                        false -> nil
                                    end,
                                    case (not (Mv1 =:= nil orelse Mv1 =:= [])) of
                                        true ->
                                            xa_be_x64_lv_rewrite_blk(
                                                al_nth(0, Mv1),
                                                al_nth(1, Mv1),
                                                al_nth(2, Mv1),
                                                al_nth(3, Mv1),
                                                LblToBid,
                                                LiveInM,
                                                CallArityM,
                                                RetMask,
                                                SafeSlotMin,
                                                NzR,
                                                LocalSlotM
                                            );
                                        false ->
                                            Mv2 = case al_pairp(al_cdr(Out)) of
                                                true ->
                                                    xa_be_x64_lv_try_mov_next2(
                                                        Ins,
                                                        Op,
                                                        Rem,
                                                        O0,
                                                        al_nth(1, Out),
                                                        al_nth(1, OutLives),
                                                        Out,
                                                        OutLives,
                                                        LblToBid,
                                                        LiveInM,
                                                        CallArityM,
                                                        RetMask
                                                    );
                                                false -> nil
                                            end,
                                            case (not (Mv2 =:= nil orelse Mv2 =:= [])) of
                                                true ->
                                                    xa_be_x64_lv_rewrite_blk(
                                                        Rem,
                                                        al_nth(0, Mv2),
                                                        al_nth(1, Mv2),
                                                        al_nth(2, Mv2),
                                                        LblToBid,
                                                        LiveInM,
                                                        CallArityM,
                                                        RetMask,
                                                        SafeSlotMin,
                                                        NzR,
                                                        LocalSlotM
                                                    );
                                                false ->
                                                    Nlive_1 = case ((Op =:= 140) andalso (O0Op =:= 141) andalso (al_nth(1, O0) =:= al_nth(2, Ins))) of
                                                        true -> ((L0 band (131071 bxor al_wrap((1 bsl (al_nth(2, Ins) band 63))))) bor 65536);
                                                        false -> xa_be_x64_lv_step(Ins, Live, LblToBid, LiveInM, CallArityM, RetMask)
                                                    end,
                                                    xa_be_x64_lv_rewrite_blk(
                                                        Rem,
                                                        Nlive_1,
                                                        al_cons(Ins, Out),
                                                        al_cons(Live, OutLives),
                                                        LblToBid,
                                                        LiveInM,
                                                        CallArityM,
                                                        RetMask,
                                                        SafeSlotMin,
                                                        NzR,
                                                        LocalSlotM
                                                    )
                                            end
                                    end
                            end
                    end
                end
            end
    end.

%% Setcc-after-movzx-rb peephole: when the current `setcc r` is followed by a `movzx r, r` and a test/jcc on r,
%% collapse into a direct `jcc` (materializing fallthrough constant 0/1 after `jcc` when `r` is dead at target for
%% macro-fusion, or propagating through a subsequent `cmov`).
xa_be_x64_lv_rw_setcc(Ins, Rem, O0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask) ->
    case ((al_car(O0) =:= 141) andalso (al_nth(1, O0) =:= al_nth(2, Ins))) of
        true ->
            R = al_nth(2, Ins),
            case (al_pairp(al_cdr(Out)) andalso
                al_pairp(al_cdr(al_cdr(Out))) andalso
                al_truthy(begin
                    O1 = al_nth(1, Out),
                    O2 = al_nth(2, Out),
                    L2 = al_nth(2, OutLives),
                    case (((al_car(O1) =:= 28) andalso (al_nth(1, O1) =:= R) andalso (al_nth(2, O1) =:= R)) orelse
                        ((al_car(O1) =:= 10) andalso (al_nth(1, O1) =:= R) andalso (al_nth(2, O1) =:= 0))) of
                        true ->
                            case ((al_car(O2) =:= 5) orelse (al_car(O2) =:= 6)) of
                                true ->
                                    case ((al_nth(1, O2) =:= "e") orelse (al_nth(1, O2) =:= "ne")) of
                                        true ->
                                            case ((al_nth(1, O2) =:= "ne") orelse al_truthy(xa_be_x64_invertible_cc_p(al_nth(1, Ins)))) of
                                                true ->
                                                    case ((L2 band 65536) =:= 0) of
                                                        true ->
                                                            xa_be_x64_lv_tgt_fl_dead_p(al_nth(2, O2), LblToBid, LiveInM);
                                                        false -> nil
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
                true -> O2_1 = al_nth(2, Out),
                L1 = al_nth(1, OutLives),
                L2_1 = al_nth(2, OutLives),
                Cc = al_nth(1, Ins),
                EffCc = case (al_nth(1, O2_1) =:= "e") of
                    true -> xa_be_x64_invert_cc(Cc);
                    false -> Cc
                end,
                Njcc = [al_car(O2_1), EffCc, al_nth(2, O2_1)],
                TailO = al_cdr(al_cdr(al_cdr(Out))),
                TailL = al_cdr(al_cdr(al_cdr(OutLives))),
                Tin = xa_be_x64_lv_tgt_in(al_nth(2, O2_1), LblToBid, LiveInM),
                case ((L1 band al_wrap((1 bsl (R band 63)))) =:= 0) of
                    true -> Nlive = xa_be_x64_lv_step(Njcc, L2_1, LblToBid, LiveInM, CallArityM, RetMask),
                    [Rem, Nlive, al_cons(Njcc, TailO), al_cons(L2_1, TailL)];
                    false -> case ((Tin >= 0) andalso
                        ((Tin band al_wrap((1 bsl (R band 63)))) =:= 0) andalso
                        (not (R =:= 4)) andalso
                        (not (R =:= 5))) of
                        true -> Fv = case (al_nth(1, O2_1) =:= "e") of
                            true -> 1;
                            false -> 0
                        end,
                        Mi = case ((Fv =:= 0) andalso ((L2_1 band 65536) =:= 0)) of
                            true -> [163, R, R];
                            false -> [4, R, Fv]
                        end,
                        Lm = xa_be_x64_lv_step(Mi, L2_1, LblToBid, LiveInM, CallArityM, RetMask),
                        Nlive_1 = xa_be_x64_lv_step(Njcc, Lm, LblToBid, LiveInM, CallArityM, RetMask),
                        [Rem, Nlive_1, [Njcc | al_cons(Mi, TailO)], [Lm | al_cons(L2_1, TailL)]];
                        false -> Lj = xa_be_x64_lv_step(Njcc, L2_1, LblToBid, LiveInM, CallArityM, RetMask),
                        Lzx = xa_be_x64_lv_step(O0, Lj, LblToBid, LiveInM, CallArityM, RetMask),
                        Nlive_2 = ((Lj band (131071 bxor al_wrap((1 bsl (R band 63))))) bor 65536),
                        [Rem, Nlive_2, [Ins | [O0 | al_cons(Njcc, TailO)]], [Lzx | [Lj | al_cons(L2_1, TailL)]]]
                    end
                end;
                false -> Ex = xa_be_x64_lv_rw_setcc_extra(Ins, Rem, O0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask),
                case (not (Ex =:= nil orelse Ex =:= [])) of
                    true -> Ex;
                    false ->
                        M = xa_be_x64_lv_find_cmov_pre(R, al_cdr(Out), al_cdr(OutLives), 2, nil),
                        case (M =:= nil orelse M =:= []) of
                            true -> nil;
                            false ->
                                PreTs = al_nth(0, M),
                                PostTs = al_nth(1, M),
                                Cmov = al_nth(2, M),
                                LCmov = al_nth(3, M),
                                TailO_1 = al_nth(4, M),
                                TailL_1 = al_nth(5, M),
                                EffCc_1 = case (al_nth(1, Cmov) =:= "e") of
                                    true -> xa_be_x64_invert_cc(al_nth(1, Ins));
                                    false -> al_nth(1, Ins)
                                end,
                                CmovRw = [76, EffCc_1, al_nth(2, Cmov), al_nth(3, Cmov)],
                                RevSeq = al_cons(CmovRw, xa_append_fast(lists:reverse(PostTs), lists:reverse(PreTs))),
                                Res = xa_be_x64_lv_prepend_rewritten(
                                    RevSeq,
                                    LCmov,
                                    TailO_1,
                                    TailL_1,
                                    LblToBid,
                                    LiveInM,
                                    CallArityM,
                                    RetMask
                                ),
                                [Rem, al_nth(0, Res), al_nth(1, Res), al_nth(2, Res)]
                        end
                end
            end;
        false -> nil
    end.

%% True when `o0` unconditionally overwrites `r` after reading it (so `mov r, s` can substitute `s` even if `r` is live).
% local
xa_be_x64_lv_mov_ovw_p(O0, O0Op, R) ->
    case O0Op of
        AlCase_1 when AlCase_1 =:= 2; AlCase_1 =:= 14; AlCase_1 =:= 38; AlCase_1 =:= 135; AlCase_1 =:= 143; AlCase_1 =:= 245; AlCase_1 =:= 40; AlCase_1 =:= 42; AlCase_1 =:= 44; AlCase_1 =:= 120; AlCase_1 =:= 148; AlCase_1 =:= 187; AlCase_1 =:= 246; AlCase_1 =:= 247; AlCase_1 =:= 56; AlCase_1 =:= 69; AlCase_1 =:= 77; AlCase_1 =:= 189 -> (al_nth(1, O0) =:= R);
        145 -> (al_nth(2, O0) =:= R);
        _ -> nil
    end.

%% `mov r, s` peephole: fold `and r,m; cmp r,k; jcc` into `test s,m; jcc` (for k=0 or single-bit k=m) or
%% `lea r,[s-k]; test r,m; jcc`, and substitute source `s` into `o0` when `r` dies or `o0` overwrites `r`.
xa_be_x64_lv_rw_mov(Ins, Rem, O0, O0Op, L0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask) ->
    R = al_nth(1, Ins),
    S = al_nth(2, Ins),
    case ((not (R =:= S)) andalso
        (not (R =:= 4)) andalso
        (not (R =:= 5)) andalso
        (not (S =:= 4)) andalso
        (not (S =:= 5)) andalso
        (O0Op =:= 31) andalso
        (al_nth(1, O0) =:= R) andalso
        is_number(al_nth(2, O0)) andalso
        al_pairp(al_cdr(Out)) andalso
        al_pairp(al_cdr(al_cdr(Out))) andalso
        al_truthy(begin
            O1 = al_nth(1, Out),
            O2 = al_nth(2, Out),
            L1 = al_nth(1, OutLives),
            L2 = al_nth(2, OutLives),
            case (al_car(O1) =:= 10) of
                true ->
                    case (al_nth(1, O1) =:= R) of
                        true ->
                            case is_number(al_nth(2, O1)) of
                                true ->
                                    case ((L1 band al_wrap((1 bsl (R band 63)))) =:= 0) of
                                        true ->
                                            case ((al_car(O2) =:= 5) orelse (al_car(O2) =:= 6)) of
                                                true ->
                                                    case ((al_nth(1, O2) =:= "e") orelse (al_nth(1, O2) =:= "ne")) of
                                                        true ->
                                                            case ((L2 band 65536) =:= 0) of
                                                                true ->
                                                                    xa_be_x64_lv_tgt_fl_dead_p(al_nth(2, O2), LblToBid, LiveInM);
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
            end
        end)) of
        true -> M = al_nth(2, O0),
        K = al_nth(2, al_nth(1, Out)),
        O2_1 = al_nth(2, Out),
        L2_1 = al_nth(2, OutLives),
        TailO = al_cdr(al_cdr(al_cdr(Out))),
        TailL = al_cdr(al_cdr(al_cdr(OutLives))),
        Tok = case ((M >= 0) andalso (M =< 127)) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case (not (S =:= 0)) of true -> xa_be_x64_i32_fits(M); false -> nil end
        end,
        case (al_truthy(Tok) andalso (K =:= 0)) of
            true -> Nt = [13, S, M],
            Lo2 = xa_be_x64_lv_step(O2_1, L2_1, LblToBid, LiveInM, CallArityM, RetMask),
            Nlive = xa_be_x64_lv_step(Nt, Lo2, LblToBid, LiveInM, CallArityM, RetMask),
            [Rem, Nlive, [Nt | al_cons(O2_1, TailO)], [Lo2 | al_cons(L2_1, TailL)]];
            false -> case (al_truthy(Tok) andalso (M > 0) andalso (K =:= M) andalso ((M band al_wrap((M - 1))) =:= 0)) of
                true -> Nt_1 = [13, S, M],
                Nj = [al_car(O2_1), xa_be_x64_invert_cc(al_nth(1, O2_1)), al_nth(2, O2_1)],
                Lo2_1 = xa_be_x64_lv_step(Nj, L2_1, LblToBid, LiveInM, CallArityM, RetMask),
                Nlive_1 = xa_be_x64_lv_step(Nt_1, Lo2_1, LblToBid, LiveInM, CallArityM, RetMask),
                [Rem, Nlive_1, [Nt_1 | al_cons(Nj, TailO)], [Lo2_1 | al_cons(L2_1, TailL)]];
                false -> case ((M > 0) andalso
                    (M =< 127) andalso
                    ((M band al_wrap((M + 1))) =:= 0) andalso
                    (K > 0) andalso
                    (K =< M)) of
                    true -> Nlea = [14, R, S, al_wrap((0 - K))],
                    Ntst = [13, R, M],
                    Lo2_2 = xa_be_x64_lv_step(O2_1, L2_1, LblToBid, LiveInM, CallArityM, RetMask),
                    Ltst = xa_be_x64_lv_step(Ntst, Lo2_2, LblToBid, LiveInM, CallArityM, RetMask),
                    Nlive_2 = xa_be_x64_lv_step(Nlea, Ltst, LblToBid, LiveInM, CallArityM, RetMask),
                    [Rem, Nlive_2, [Nlea | [Ntst | al_cons(O2_1, TailO)]], [Ltst | [Lo2_2 | al_cons(L2_1, TailL)]]];
                    false -> nil
                end
            end
        end;
        false -> case ((not (R =:= S)) andalso
            (not (R =:= 4)) andalso
            (not (R =:= 5)) andalso
            (not (S =:= 4)) andalso
            (not (S =:= 5)) andalso
            (((L0 band al_wrap((1 bsl (R band 63)))) =:= 0) orelse
                al_truthy(xa_be_x64_lv_mov_ovw_p(O0, O0Op, R)))) of
            true -> Nins = xa_be_x64_lv_rw_mov_subst(O0, O0Op, R, S, ((L0 band al_wrap((1 bsl (R band 63)))) =:= 0)),
            case (Nins =:= nil orelse Nins =:= []) of
                true -> xa_be_x64_lv_fold_mov_rmw_st(R, S, Rem, O0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask);
                false ->
                    Nlive_3 = xa_be_x64_lv_step(Nins, L0, LblToBid, LiveInM, CallArityM, RetMask),
                    [Rem, Nlive_3, al_cons(Nins, al_cdr(Out)), al_cons(L0, al_cdr(OutLives))]
            end;
            false -> xa_be_x64_lv_fold_mov_rmw_st(R, S, Rem, O0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask)
        end
    end.

%% Attempt to rewrite `o0` by substituting source `s` for `r` (when `r` is dead in `l0`, or `o0` overwrites `r`).
xa_be_x64_lv_rw_mov_subst(O0, O0Op, R, S, RDeadP) ->
    case O0Op of
        AlCase_1 when AlCase_1 =:= 10; AlCase_1 =:= 13 -> case (al_truthy(RDeadP) andalso (al_nth(1, O0) =:= R)) of
            true -> [O0Op, S, al_nth(2, O0)];
            false -> nil
        end;
        31 -> case (al_truthy(RDeadP) andalso
            (al_nth(1, O0) =:= R) andalso
            (((al_nth(2, O0) >= 0) andalso (al_nth(2, O0) =< 127)) orelse
                ((not (S =:= 0)) andalso al_truthy(xa_be_x64_i32_fits(al_nth(2, O0)))))) of
            true -> [13, S, al_nth(2, O0)];
            false -> nil
        end;
        AlCase_2 when AlCase_2 =:= 22; AlCase_2 =:= 28 -> case (al_truthy(RDeadP) andalso ((al_nth(1, O0) =:= R) orelse (al_nth(2, O0) =:= R))) of
            true ->
                [
                    O0Op,
                    case (al_nth(1, O0) =:= R) of
                        true -> S;
                        false -> al_nth(1, O0)
                    end,
                    case (al_nth(2, O0) =:= R) of
                        true -> S;
                        false -> al_nth(2, O0)
                    end
                ];
            false -> nil
        end;
        AlCase_3 when AlCase_3 =:= 2; AlCase_3 =:= 14; AlCase_3 =:= 38; AlCase_3 =:= 135; AlCase_3 =:= 143; AlCase_3 =:= 245 -> case ((al_nth(2, O0) =:= R) andalso (al_truthy(RDeadP) orelse (al_nth(1, O0) =:= R))) of
            true -> [O0Op, al_nth(1, O0), S, al_nth(3, O0)];
            false -> nil
        end;
        AlCase_4 when AlCase_4 =:= 40; AlCase_4 =:= 42; AlCase_4 =:= 44; AlCase_4 =:= 120; AlCase_4 =:= 187; AlCase_4 =:= 246; AlCase_4 =:= 247 -> B = al_nth(2, O0),
        Ix = al_nth(3, O0),
        case (((B =:= R) orelse (Ix =:= R)) andalso (al_truthy(RDeadP) orelse (al_nth(1, O0) =:= R))) of
            true ->
                Nb = case (B =:= R) of
                    true -> S;
                    false -> B
                end,
                Nix = case (Ix =:= R) of
                    true -> S;
                    false -> Ix
                end,
                T4 = al_cdr(al_cdr(al_cdr(al_cdr(O0)))),
                case (is_list(T4) andalso T4 =/= []) of
                    true -> [O0Op, al_nth(1, O0), Nb, Nix, al_car(T4)];
                    false -> [O0Op, al_nth(1, O0), Nb, Nix]
                end;
            false -> nil
        end;
        148 -> B_1 = al_nth(2, O0),
        Ix_1 = al_nth(3, O0),
        case (((B_1 =:= R) orelse (Ix_1 =:= R)) andalso (al_truthy(RDeadP) orelse (al_nth(1, O0) =:= R))) of
            true ->
                [
                    148,
                    al_nth(1, O0),
                    case (B_1 =:= R) of
                        true -> S;
                        false -> B_1
                    end,
                    case (Ix_1 =:= R) of
                        true -> S;
                        false -> Ix_1
                    end,
                    al_nth(4, O0),
                    al_nth(5, O0)
                ];
            false -> nil
        end;
        AlCase_5 when AlCase_5 =:= 41; AlCase_5 =:= 43; AlCase_5 =:= 45; AlCase_5 =:= 188; AlCase_5 =:= 248 -> B_2 = al_nth(1, O0),
        Ix_2 = al_nth(2, O0),
        V = al_nth(3, O0),
        case (al_truthy(RDeadP) andalso ((B_2 =:= R) orelse (Ix_2 =:= R) orelse (V =:= R))) of
            true ->
                Nb_1 = case (B_2 =:= R) of
                    true -> S;
                    false -> B_2
                end,
                Nix_1 = case (Ix_2 =:= R) of
                    true -> S;
                    false -> Ix_2
                end,
                Nv = case (V =:= R) of
                    true -> S;
                    false -> V
                end,
                T4_1 = al_cdr(al_cdr(al_cdr(al_cdr(O0)))),
                case (is_list(T4_1) andalso T4_1 =/= []) of
                    true -> [O0Op, Nb_1, Nix_1, Nv, al_car(T4_1)];
                    false -> [O0Op, Nb_1, Nix_1, Nv]
                end;
            false -> nil
        end;
        AlCase_6 when AlCase_6 =:= 3; AlCase_6 =:= 39; AlCase_6 =:= 136; AlCase_6 =:= 144 -> case (al_truthy(RDeadP) andalso ((al_nth(1, O0) =:= R) orelse (al_nth(3, O0) =:= R))) of
            true ->
                [
                    O0Op,
                    case (al_nth(1, O0) =:= R) of
                        true -> S;
                        false -> al_nth(1, O0)
                    end,
                    al_nth(2, O0),
                    case (al_nth(3, O0) =:= R) of
                        true -> S;
                        false -> al_nth(3, O0)
                    end
                ];
            false -> nil
        end;
        142 -> case (al_truthy(RDeadP) andalso (al_nth(1, O0) =:= R)) of
            true -> [142, S, al_nth(2, O0), al_nth(3, O0)];
            false -> nil
        end;
        AlCase_7 when AlCase_7 =:= 23; AlCase_7 =:= 24; AlCase_7 =:= 25; AlCase_7 =:= 26; AlCase_7 =:= 27; AlCase_7 =:= 37 -> case (al_truthy(RDeadP) andalso (al_nth(2, O0) =:= R) andalso (not (al_nth(1, O0) =:= R))) of
            true -> [O0Op, al_nth(1, O0), S];
            false -> nil
        end;
        AlCase_8 when AlCase_8 =:= 56; AlCase_8 =:= 69; AlCase_8 =:= 189 -> case ((al_nth(2, O0) =:= R) andalso (al_truthy(RDeadP) orelse (al_nth(1, O0) =:= R))) of
            true -> [O0Op, al_nth(1, O0), S];
            false -> nil
        end;
        AlCase_9 when AlCase_9 =:= 78; AlCase_9 =:= 139 -> case (al_truthy(RDeadP) andalso (al_nth(2, O0) =:= R) andalso (not (al_nth(1, O0) =:= R))) of
            true -> [O0Op, al_nth(1, O0), S];
            false -> nil
        end;
        77 -> case ((al_nth(2, O0) =:= R) andalso (al_truthy(RDeadP) orelse (al_nth(1, O0) =:= R))) of
            true -> [77, al_nth(1, O0), S, al_nth(3, O0)];
            false -> nil
        end;
        76 -> case (al_truthy(RDeadP) andalso (al_nth(3, O0) =:= R) andalso (not (al_nth(2, O0) =:= R))) of
            true -> [76, al_nth(1, O0), al_nth(2, O0), S];
            false -> nil
        end;
        145 -> case ((al_nth(3, O0) =:= R) andalso (al_truthy(RDeadP) orelse (al_nth(2, O0) =:= R))) of
            true -> [145, al_nth(1, O0), al_nth(2, O0), S];
            false -> nil
        end;
        17 -> case (al_truthy(RDeadP) andalso (al_nth(2, O0) =:= R) andalso (not (S =:= 11))) of
            true -> [17, al_nth(1, O0), S];
            false -> nil
        end;
        AlCase_10 when AlCase_10 =:= 71; AlCase_10 =:= 79; AlCase_10 =:= 92 -> case (al_truthy(RDeadP) andalso (al_nth(2, O0) =:= R)) of
            true -> [O0Op, al_nth(1, O0), S];
            false -> nil
        end;
        AlCase_11 when AlCase_11 =:= 81; AlCase_11 =:= 95; AlCase_11 =:= 97; AlCase_11 =:= 106; AlCase_11 =:= 111; AlCase_11 =:= 114; AlCase_11 =:= 121; AlCase_11 =:= 126; AlCase_11 =:= 127; AlCase_11 =:= 134; AlCase_11 =:= 171 -> case (al_truthy(RDeadP) andalso (al_nth(2, O0) =:= R)) of
            true -> [O0Op, al_nth(1, O0), S, al_nth(3, O0)];
            false -> nil
        end;
        AlCase_12 when AlCase_12 =:= 96; AlCase_12 =:= 98; AlCase_12 =:= 107; AlCase_12 =:= 115; AlCase_12 =:= 122; AlCase_12 =:= 128; AlCase_12 =:= 151 -> case (al_truthy(RDeadP) andalso (al_nth(1, O0) =:= R)) of
            true -> [O0Op, S, al_nth(2, O0), al_nth(3, O0)];
            false -> nil
        end;
        _ -> nil
    end.

%% Rewrite from the last block to the first, prepending each rewritten body once.
%% Keep the accumulated suffix out of the block rewriter so its local folds cannot cross labels.
% local
xa_be_x64_lv_emit_blks(Blks, I, Nb, LblToBid, LiveInM, CallArityM, RetMask, SafeSlotMin, NzM, LocalSlotM, Acc) ->
    case (I < 0) of
        true -> Acc;
        false ->
            Blk = al_at(Blks, I),
            Next = al_wrap((I + 1)),
            FtRaw = case (al_truthy(al_at(Blk, 3)) andalso (Next < Nb)) of
                true -> xa_be_x64_lv_get(LiveInM, Next);
                false -> nil
            end,
            LiveOut = case (FtRaw =:= nil orelse FtRaw =:= []) of
                true -> 0;
                false -> FtRaw
            end,
            Lbls = al_at(Blk, 1),
            NzR = case ((not (NzM =:= nil orelse NzM =:= [])) andalso
                (I > 0) andalso
                (not al_truthy(al_at(al_at(Blks, al_wrap((I - 1))), 3))) andalso
                (is_list(Lbls) andalso Lbls =/= []) andalso
                al_null(al_cdr(Lbls)) andalso
                al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, al_car(Lbls))))) of
                true ->
                    V = maps:get(al_nth(1, al_car(Lbls)), NzM, nil),
                    case (V =:= nil orelse V =:= []) of
                        true -> -1;
                        false -> V
                    end;
                false -> -1
            end,
            RwInsts = xa_be_x64_lv_rewrite_blk(
                al_at(Blk, 2),
                LiveOut,
                nil,
                nil,
                LblToBid,
                LiveInM,
                CallArityM,
                RetMask,
                SafeSlotMin,
                NzR,
                LocalSlotM
            ),
            xa_be_x64_lv_emit_blks(
                Blks,
                al_wrap((I - 1)),
                Nb,
                LblToBid,
                LiveInM,
                CallArityM,
                RetMask,
                SafeSlotMin,
                NzM,
                LocalSlotM,
                xa_append_fast(Lbls, xa_append_fast(RwInsts, Acc))
            )
    end.

%% Exact 17-bit (16 GPR + RFLAGS) backward liveness and dead-def/copy-retarget optimization over one function's IR,
%% stripping unreferenced local labels inline (preserving `cold-first`), fast-pathing single-block leaf functions,
%% seeding `mv-ret-p` so `raw-mv` and multi-return `no-tc` functions keep `rdx`/`rcx`/`r8` live at `ret`,
%% and using pre-summarized O(1) block fixpoint sweeps for multi-block functions.
xa_be_x64_liveness_opt_r3(IrList, RefM, ColdFirst, CallArityM, SafeSlotMin, MvRetP) ->
    case (IrList =:= nil orelse IrList =:= []) of
        true -> IrList;
        false ->
            Dcl = xa_be_x64_lv_dup_cold_load(IrList, RefM, ColdFirst),
            Ir0 = al_car(Dcl),
            Ref0 = al_cdr(Dcl),
            Lslots = xa_be_x64_lv_local_slots(Ir0, SafeSlotMin),
            Sp = xa_be_x64_lv_split(Ir0, Ref0, ColdFirst, 0, nil, nil, nil, MvRetP, nil, #{}),
            BlksRaw = al_nth(0, Sp),
            LblToBid = al_nth(1, Sp),
            RetMask = case al_truthy(al_nth(2, Sp)) of
                true -> 61759;
                false -> 61497
            end,
            case (BlksRaw =:= nil orelse BlksRaw =:= []) of
                true -> Ir0;
                false -> case (al_null(al_cdr(BlksRaw)) andalso (not al_truthy(al_at(al_car(BlksRaw), 4)))) of
                    true -> B0 = al_car(BlksRaw),
                    Rev0 = al_at(B0, 2),
                    Lop = case (is_list(Rev0) andalso Rev0 =/= []) of
                        true -> al_car(al_car(Rev0));
                        false -> -1
                    end,
                    SelfJmp = (((Lop =:= 7) orelse (Lop =:= 8)) andalso maps:is_key(al_nth(1, al_car(Rev0)), LblToBid)),
                    case (not al_truthy(SelfJmp)) of
                        true ->
                            Rw0 = xa_be_x64_lv_rewrite_blk(
                                Rev0,
                                0,
                                nil,
                                nil,
                                LblToBid,
                                nil,
                                CallArityM,
                                RetMask,
                                SafeSlotMin,
                                -1,
                                Lslots
                            ),
                            xa_append_fast(al_at(B0, 1), Rw0);
                        false ->
                            Blks = xa_be_x64_lv_prep_blks(BlksRaw, LblToBid, CallArityM, RetMask, nil),
                            LiveInM = xa_be_x64_lv_solve(Blks, 1),
                            case (LiveInM =:= nil orelse LiveInM =:= []) of
                                true -> Ir0;
                                false ->
                                    xa_be_x64_lv_emit_blks(
                                        Blks,
                                        0,
                                        1,
                                        LblToBid,
                                        LiveInM,
                                        CallArityM,
                                        RetMask,
                                        SafeSlotMin,
                                        nil,
                                        Lslots,
                                        nil
                                    )
                            end
                    end;
                    false -> Blks_1 = xa_be_x64_lv_prep_blks(BlksRaw, LblToBid, CallArityM, RetMask, nil),
                    Nb = al_len(Blks_1),
                    LiveInM_1 = xa_be_x64_lv_solve(Blks_1, Nb),
                    case (LiveInM_1 =:= nil orelse LiveInM_1 =:= []) of
                        true -> Ir0;
                        false ->
                            NzM = case (Nb > 1) of
                                true -> xa_be_x64_lv_nz_lbls(Blks_1, 0, Nb, #{});
                                false -> nil
                            end,
                            OutIr = xa_be_x64_lv_emit_blks(
                                Blks_1,
                                al_wrap((Nb - 1)),
                                Nb,
                                LblToBid,
                                LiveInM_1,
                                CallArityM,
                                RetMask,
                                SafeSlotMin,
                                NzM,
                                Lslots,
                                nil
                            ),
                            xa_be_x64_lv_sink_setcc_cold(OutIr, ColdFirst, LblToBid, LiveInM_1)
                    end
                end
            end
    end.

%% Backwards-compatible 5-argument liveness pass entry point (`mv-ret-p` inferred from TC ops only).
xa_be_x64_liveness_opt_r2(IrList, RefM, ColdFirst, CallArityM, SafeSlotMin) ->
    xa_be_x64_liveness_opt_r3(IrList, RefM, ColdFirst, CallArityM, SafeSlotMin, nil).

%% Backwards-compatible 4-argument liveness pass entry point (spill-cache promotion disabled).
xa_be_x64_liveness_opt_ex(IrList, RefM, ColdFirst, CallArityM) ->
    xa_be_x64_liveness_opt_r2(IrList, RefM, ColdFirst, CallArityM, nil).

%% Backwards-compatible 1-argument liveness pass entry point.
xa_be_x64_liveness_opt(IrList) ->
    xa_be_x64_liveness_opt_ex(IrList, nil, nil, nil).

%% Copy the unchanged run up to `stop` onto the reversed edited prefix, only when an edit needs it.
% local
xa_be_x64_br_flush(Xs, Stop, Acc) ->
    case (Xs =:= Stop) of
        true -> Acc;
        false -> xa_be_x64_br_flush(al_cdr(Xs), Stop, al_cons(al_car(Xs), Acc))
    end.

%% Trim exposed fallthrough branches, sharing the untouched suffix. `prev` is the last emitted instruction,
%% whether it lives in the pending original run or the already edited prefix.
% local
xa_be_x64_br_clean_loop(Xs, Pending, Prev, HasLj, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(xa_rev_prepend(Acc, Pending), HasLj);
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            case al_car(Ins) of
                5 -> Dst = al_nth(2, Ins),
                case al_truthy(xa_be_x64_peep_leading_lbl_p(R1, Dst)) of
                    true -> xa_be_x64_br_clean_loop(R1, R1, Prev, HasLj, xa_be_x64_br_flush(Pending, Xs, Acc));
                    false -> case ((is_list(R1) andalso R1 =/= []) andalso
                        (caar(R1) =:= 7) andalso
                        al_truthy(xa_be_x64_peep_local_lbl_p(al_car(al_cdr(al_car(R1))))) andalso
                        al_truthy(xa_be_x64_peep_leading_lbl_p(al_cdr(R1), Dst))) of
                        true -> Dst2 = al_car(al_cdr(al_car(R1))),
                        Rest = al_cdr(R1),
                        Pre = xa_be_x64_br_flush(Pending, Xs, Acc),
                        case al_truthy(xa_be_x64_peep_leading_lbl_p(Rest, Dst2)) of
                            true -> xa_be_x64_br_clean_loop(Rest, Rest, Prev, HasLj, Pre);
                            false ->
                                J = [5, xa_be_x64_invert_cc(al_car(al_cdr(Ins))), Dst2],
                                xa_be_x64_br_clean_loop(Rest, Rest, J, HasLj, al_cons(J, Pre))
                        end;
                        false -> xa_be_x64_br_clean_loop(R1, Pending, Ins, HasLj, Acc)
                    end
                end;
                7 -> Dst_1 = al_car(al_cdr(Ins)),
                case al_truthy(xa_be_x64_peep_leading_lbl_p(R1, Dst_1)) of
                    true -> xa_be_x64_br_clean_loop(R1, R1, Prev, HasLj, xa_be_x64_br_flush(Pending, Xs, Acc));
                    false -> case ((is_list(Prev) andalso Prev =/= []) andalso
                        (al_car(Prev) =:= 5) andalso
                        al_truthy(xa_be_x64_peep_local_lbl_p(Dst_1)) andalso
                        al_truthy(xa_be_x64_peep_leading_lbl_p(R1, al_nth(2, Prev)))) of
                        true -> J_1 = [5, xa_be_x64_invert_cc(al_car(al_cdr(Prev))), Dst_1],
                        Pre_1 = xa_be_x64_br_flush(Pending, Xs, Acc),
                        xa_be_x64_br_clean_loop(R1, R1, J_1, HasLj, al_cons(J_1, al_cdr(Pre_1)));
                        false -> xa_be_x64_br_clean_loop(
                            R1,
                            Pending,
                            Ins,
                            case HasLj of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xa_be_x64_peep_local_lbl_p(Dst_1)
                            end,
                            Acc
                        )
                    end
                end;
                _ -> xa_be_x64_br_clean_loop(R1, Pending, Ins, HasLj, Acc)
            end
    end.

%% Return `(cleaned-ir . has-local-jmp)` to let the caller skip stub analysis on straight-line code.
% local
xa_be_x64_br_clean(Ir) ->
    xa_be_x64_br_clean_loop(Ir, Ir, nil, nil, nil).

%% Scan IR to count direct branch refs to local labels, detect fallthrough/aliased labels, and mark indirect targets.
xa_be_x64_stub_scan(Xs, PrevTermP, RefCnt, FallM, BadM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [RefCnt, FallM, BadM];
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            Op = al_car(Ins),
            case Op of
                0 -> L = al_nth(1, Ins),
                NextLbl = ((is_list(R1) andalso R1 =/= []) andalso (al_car(al_car(R1)) =:= 0)),
                Fm1 = case ((not al_truthy(PrevTermP)) orelse al_truthy(NextLbl)) of
                    true -> al_put(FallM, L, true);
                    false -> FallM
                end,
                xa_be_x64_stub_scan(R1, nil, RefCnt, Fm1, BadM);
                AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6 -> L_1 = al_nth(2, Ins),
                C = maps:get(L_1, RefCnt, nil),
                xa_be_x64_stub_scan(
                    R1,
                    nil,
                    al_put(RefCnt, L_1, case (C =:= nil orelse C =:= []) of
                        true -> 1;
                        false -> al_wrap((C + 1))
                    end),
                    FallM,
                    BadM
                );
                AlCase_2 when AlCase_2 =:= 7; AlCase_2 =:= 8 -> L_2 = al_nth(1, Ins),
                C_1 = maps:get(L_2, RefCnt, nil),
                xa_be_x64_stub_scan(
                    R1,
                    true,
                    al_put(RefCnt, L_2, case (C_1 =:= nil orelse C_1 =:= []) of
                        true -> 1;
                        false -> al_wrap((C_1 + 1))
                    end),
                    FallM,
                    BadM
                );
                AlCase_3 when AlCase_3 =:= 21; AlCase_3 =:= 60 -> xa_be_x64_stub_scan(R1, true, RefCnt, FallM, BadM);
                AlCase_4 when AlCase_4 =:= 15; AlCase_4 =:= 16 -> xa_be_x64_stub_scan(R1, nil, RefCnt, FallM, al_put(BadM, al_nth(2, Ins), true));
                AlCase_5 when AlCase_5 =:= 17; AlCase_5 =:= 47 -> xa_be_x64_stub_scan(R1, nil, RefCnt, FallM, al_put(BadM, al_nth(1, Ins), true));
                _ -> xa_be_x64_stub_scan(R1, nil, RefCnt, FallM, BadM)
            end
    end.

%% Run post-liveness micro-peepholes with optional `align32-p` and explicit `single-ret-p` ABI guarantee.
xa_be_x64_post_peep_raw_opts(Ir, Align32P, SingleRetP) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> Ir;
        false ->
            Ir1 = xa_be_x64_pp_raw_loop(Ir, xa_be_x64_pp_lbl_tails(Ir, #{}), Align32P, SingleRetP, nil),
            case al_truthy(SingleRetP) of
                true -> xa_be_x64_pp_ext_pass(Ir1);
                false -> Ir1
            end
    end.

%% Run post-liveness micro-peepholes conservatively without assuming single-register return ABI.
xa_be_x64_post_peep_raw(Ir) ->
    xa_be_x64_post_peep_raw_opts(Ir, nil, nil).

%% True when no block in `blks` forwards multi-value returns via tailcall or `h.catch-ret`.
% local
xa_be_x64_no_mv_fwd_blks_p(Blks, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Tm = xa_air_blk_term(xa_air_v_blk_at(Blks, I)),
            Top = case (Tm =:= nil orelse Tm =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Tm))
            end,
            case ((Top =:= "tailcall") orelse
                (Top =:= "tailcall.u") orelse
                (Top =:= "tailcall.rt") orelse
                (Top =:= "tailcall.clo") orelse
                (Top =:= "h.catch-ret")) of
                true -> nil;
                false -> xa_be_x64_no_mv_fwd_blks_p(Blks, al_wrap((I + 1)), N)
            end
    end.

%% True when `air-fn` can only return at most 1 GPR value (in `rax`), never multi-value `rax:rdx:rcx:r8`.
% local
xa_be_x64_single_ret_fn_p(AirFn) ->
    case (xa_list_len(xa_air_fn_rets(AirFn)) =< 1) of
        true ->
            begin
                Blks = xa_air_fn_blocks(AirFn),
                xa_be_x64_no_mv_fwd_blks_p(Blks, 0, xa_air_v_nblks(Blks))
            end;
        false -> nil
    end.

%% Replace rbp-framed prologue/epilogue in spill-free uncounted functions (`no-tc`+`noguard`, or call/trap-free leaves)
%% with compact push/pop, and strip redundant `gs:[224]` clears on verified `"sv-nomv"` functions.
xa_be_x64_compact_raw_frame(Ir, AirFn, Fr, NoguardP, HasFpGetP) ->
    Ir0 = xa_be_x64_dedup_lea_r11(xa_be_x64_strip_sv_nomv(Ir, AirFn)),
    NoTcP = xa_air_v_has_attr_p(xa_air_fn_attrs(AirFn), "no-tc"),
    RawOk = case al_truthy(NoguardP) of true -> NoTcP; false -> nil end,
    Fname = xa_air_fn_name(AirFn),
    IsRtFn = case is_list(Fname) of
        true ->
            case (al_len(Fname) >= 3) of true -> string_eq_at(Fname, 0, "rt_"); false -> nil end;
        false -> nil
    end,
    SingleRetP = case al_truthy(NoguardP) of true -> xa_be_x64_single_ret_fn_p(AirFn); false -> nil end,
    Ir1 = case al_truthy(SingleRetP) of
        true ->
            xa_be_x64_post_peep_raw_opts(
                Ir0,
                case al_truthy(NoTcP) of
                    true ->
                        ((not al_truthy(IsRtFn)) andalso
                            (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(AirFn), "opt-size"))));
                    false -> nil
                end,
                true
            );
        false -> Ir0
    end,
    Res = case ((Ir1 =:= nil orelse Ir1 =:= []) orelse
        al_truthy(HasFpGetP) orelse
        (xa_be_x64_fr_tier2_out_bytes(Fr) > 0) orelse
        al_truthy(xa_be_x64_tier2_in_p(AirFn)) orelse
        al_truthy(xa_be_x64_fr_counted_p(Fr)) orelse
        al_truthy(xa_be_x64_fr_frameless_p(Fr)) orelse
        (al_truthy(IsRtFn) andalso (not al_truthy(RawOk)))) of
        true -> Ir1;
        false ->
            Sc = xa_be_x64_crf_scan(Ir1, xa_be_x64_crf_lbls(Ir1, #{}), nil, nil, nil, nil, 0),
            case ((Sc =:= nil orelse Sc =:= []) orelse
                ((not al_truthy(RawOk)) andalso
                    (al_truthy(al_nth(1, Sc)) orelse al_truthy(al_nth(2, Sc)) orelse al_truthy(al_nth(3, Sc))))) of
                true ->
                    case al_truthy(RawOk) of
                        true -> xa_be_x64_framed_raw_opt(xa_be_x64_trim_framed_cs(Ir1), (not al_truthy(IsRtFn)));
                        false -> Ir1
                    end;
                false ->
                    Saves = al_nth(0, Sc),
                    HasRetCall = al_nth(1, Sc),
                    HasTrapCall = al_nth(2, Sc),
                    HasTrapJmp = al_nth(3, Sc),
                    UsedCs = al_nth(4, Sc),
                    Kept0 = xa_be_x64_crf_filter_saves(Saves, UsedCs, nil),
                    Dem = xa_be_x64_crf_demote_loop(Ir1, Kept0, xa_be_x64_pp_lbl_tails(Ir1, #{}), nil),
                    Ir2 = al_car(Dem),
                    Kept = al_cdr(Dem),
                    K = xa_list_len(Kept),
                    EvenK = ((K band 1) =:= 0),
                    TailOpt = case (K =:= 0) of
                        true ->
                            case al_truthy(HasRetCall) of true -> xa_be_x64_crf_all_tail_p(Ir2, Saves); false -> nil end;
                        false -> nil
                    end,
                    EffRetCall = case al_truthy(HasRetCall) of true -> (not al_truthy(TailOpt)); false -> nil end,
                    Pad8 = case al_truthy(EffRetCall) of true -> EvenK; false -> nil end,
                    PadTraps = case (not al_truthy(EffRetCall)) of
                        true ->
                            case al_truthy(HasTrapCall) of true -> EvenK; false -> nil end;
                        false -> nil
                    end,
                    case (al_truthy(xa_be_x64_crf_has_heap_p(Kept)) orelse
                        (al_truthy(HasTrapJmp) andalso ((not al_truthy(EvenK)) orelse al_truthy(Pad8)))) of
                        true ->
                            case al_truthy(RawOk) of
                                true -> xa_be_x64_framed_raw_opt(xa_be_x64_trim_framed_cs(Ir1), (not al_truthy(IsRtFn)));
                                false -> Ir1
                            end;
                        false ->
                            xa_be_x64_crf_rewrite(
                                Ir2,
                                Saves,
                                xa_be_x64_crf_push_rev(Kept, Pad8, nil),
                                xa_be_x64_crf_pop_rev(Kept, Pad8),
                                PadTraps,
                                TailOpt,
                                nil,
                                nil
                            )
                    end
            end
    end,
    xa_be_x64_uarch_post(xa_be_x64_pp_add_jcc_pass(Res), Fr, HasFpGetP).

%% Classify an IR opcode for the scalar XMM passes: 0 touches no XMM register, 1 is an allowed scalar (low-lane) XMM
%% op, 2 is a branch, call or return ending straight-line facts, 3 is a vector op that can observe or move bits 127:64
%% of an XMM register (it disqualifies the whole function; unknown future opcodes count as vector ops).
xa_be_x64_xs_class(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 79; AlCase_1 =:= 80; AlCase_1 =:= 86; AlCase_1 =:= 87; AlCase_1 =:= 88; AlCase_1 =:= 89; AlCase_1 =:= 90; AlCase_1 =:= 91; AlCase_1 =:= 92; AlCase_1 =:= 93; AlCase_1 =:= 94; AlCase_1 =:= 95; AlCase_1 =:= 96; AlCase_1 =:= 105; AlCase_1 =:= 114; AlCase_1 =:= 115; AlCase_1 =:= 116; AlCase_1 =:= 117; AlCase_1 =:= 118; AlCase_1 =:= 119; AlCase_1 =:= 152; AlCase_1 =:= 161; AlCase_1 =:= 162; AlCase_1 =:= 168; AlCase_1 =:= 180; AlCase_1 =:= 184; AlCase_1 =:= 185; AlCase_1 =:= 196; AlCase_1 =:= 197 -> 1;
        AlCase_2 when AlCase_2 =:= 5; AlCase_2 =:= 6; AlCase_2 =:= 7; AlCase_2 =:= 8; AlCase_2 =:= 9; AlCase_2 =:= 21; AlCase_2 =:= 46; AlCase_2 =:= 47; AlCase_2 =:= 48; AlCase_2 =:= 49; AlCase_2 =:= 50; AlCase_2 =:= 53; AlCase_2 =:= 59; AlCase_2 =:= 60 -> 2;
        AlCase_3 when AlCase_3 =:= 81; AlCase_3 =:= 82; AlCase_3 =:= 83; AlCase_3 =:= 84; AlCase_3 =:= 85; AlCase_3 =:= 97; AlCase_3 =:= 98; AlCase_3 =:= 99; AlCase_3 =:= 100; AlCase_3 =:= 101; AlCase_3 =:= 102; AlCase_3 =:= 106; AlCase_3 =:= 107; AlCase_3 =:= 108; AlCase_3 =:= 109; AlCase_3 =:= 110; AlCase_3 =:= 111; AlCase_3 =:= 112; AlCase_3 =:= 113; AlCase_3 =:= 121; AlCase_3 =:= 122; AlCase_3 =:= 123; AlCase_3 =:= 124; AlCase_3 =:= 125; AlCase_3 =:= 126; AlCase_3 =:= 127; AlCase_3 =:= 128; AlCase_3 =:= 129; AlCase_3 =:= 130; AlCase_3 =:= 131; AlCase_3 =:= 132; AlCase_3 =:= 133; AlCase_3 =:= 134; AlCase_3 =:= 151; AlCase_3 =:= 153; AlCase_3 =:= 154; AlCase_3 =:= 155; AlCase_3 =:= 156; AlCase_3 =:= 157; AlCase_3 =:= 158; AlCase_3 =:= 159; AlCase_3 =:= 160; AlCase_3 =:= 164; AlCase_3 =:= 165; AlCase_3 =:= 166; AlCase_3 =:= 167; AlCase_3 =:= 169; AlCase_3 =:= 170; AlCase_3 =:= 171; AlCase_3 =:= 172; AlCase_3 =:= 173; AlCase_3 =:= 174; AlCase_3 =:= 175; AlCase_3 =:= 176; AlCase_3 =:= 179; AlCase_3 =:= 181 -> 3;
        _ -> case (Op >= 192) of
            true -> 3;
            false -> 0
        end
    end.

%% True when `xs` touches XMM registers only through scalar ops, so no instruction reads, stores or moves bits 127:64
%% into a low lane, a GPR, memory or RFLAGS, and touches at least one: every XMM register is then a 64-bit scalar.
xa_be_x64_xs_scalar_ir_p(Xs, Seen) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Seen;
        false ->
            case xa_be_x64_xs_class(al_car(al_car(Xs))) of
                3 -> nil;
                1 -> xa_be_x64_xs_scalar_ir_p(al_cdr(Xs), true);
                _ -> xa_be_x64_xs_scalar_ir_p(al_cdr(Xs), Seen)
            end
    end.

%% Packed scalar-view XMM effect of an allowed op: bits 0..15 = registers read, bits 16..31 = registers whose low lane
%% is overwritten without being read. Read-modify-write ops (`addsd`, `cvtsd2ss`, `addss`, `vfmadd`) only read.
xa_be_x64_xs_ud(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 79; AlCase_1 =:= 92; AlCase_1 =:= 95; AlCase_1 =:= 114; AlCase_1 =:= 180; AlCase_1 =:= 196; AlCase_1 =:= 197 -> al_wrap((1 bsl (al_wrap((16 + al_nth(1, Ins))) band 63)));
        AlCase_2 when AlCase_2 =:= 80; AlCase_2 =:= 93 -> al_wrap((1 bsl (al_nth(2, Ins) band 63)));
        AlCase_3 when AlCase_3 =:= 96; AlCase_3 =:= 115 -> al_wrap((1 bsl (al_nth(3, Ins) band 63)));
        AlCase_4 when AlCase_4 =:= 90; AlCase_4 =:= 94; AlCase_4 =:= 116; AlCase_4 =:= 152 -> (al_wrap((1 bsl (al_wrap((16 + al_nth(1, Ins))) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        AlCase_5 when AlCase_5 =:= 86; AlCase_5 =:= 87; AlCase_5 =:= 88; AlCase_5 =:= 89; AlCase_5 =:= 91; AlCase_5 =:= 117; AlCase_5 =:= 118; AlCase_5 =:= 119; AlCase_5 =:= 184; AlCase_5 =:= 185 -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        AlCase_6 when AlCase_6 =:= 161; AlCase_6 =:= 162 -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))));
        168 -> case (al_nth(1, Ins) =:= al_nth(2, Ins)) of
            true -> al_wrap((1 bsl (al_wrap((16 + al_nth(1, Ins))) band 63)));
            false -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))))
        end;
        _ -> 0
    end.

%% Scalar-view XMM liveness before `ins` from the 16-bit mask `live` after it. Branches, calls and returns make every
%% XMM register live (their targets and callees are not analysed); labels pass liveness through to the fallthrough.
xa_be_x64_xs_live_before(Ins, Live) ->
    Cls = xa_be_x64_xs_class(al_car(Ins)),
    case (Cls =:= 2) of
        true -> 65535;
        false -> case (Cls =:= 1) of
            true -> Ud = xa_be_x64_xs_ud(Ins),
            ((Live band (65535 bxor (Ud bsr 16))) bor (Ud band 65535));
            false -> Live
        end
    end.

%% The XMM register an allowed scalar op writes, fully or partially, or -1 when it writes none.
xa_be_x64_xs_dst(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 79; AlCase_1 =:= 86; AlCase_1 =:= 87; AlCase_1 =:= 88; AlCase_1 =:= 89; AlCase_1 =:= 90; AlCase_1 =:= 92; AlCase_1 =:= 94; AlCase_1 =:= 95; AlCase_1 =:= 114; AlCase_1 =:= 116; AlCase_1 =:= 117; AlCase_1 =:= 118; AlCase_1 =:= 119; AlCase_1 =:= 152; AlCase_1 =:= 161; AlCase_1 =:= 162; AlCase_1 =:= 168; AlCase_1 =:= 180; AlCase_1 =:= 184; AlCase_1 =:= 185; AlCase_1 =:= 196; AlCase_1 =:= 197 -> al_nth(1, Ins);
        _ -> -1
    end.

%% True for a scalar op whose only effect is writing the low lane of its first operand without reading it (a register
%% copy, a GPR move, a frame/pool load or a zero idiom), so it can be deleted once that register is dead.
xa_be_x64_xs_pure_def_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 79; AlCase_1 =:= 94; AlCase_1 =:= 152; AlCase_1 =:= 180 -> true;
        AlCase_2 when AlCase_2 =:= 95; AlCase_2 =:= 114 -> (al_nth(2, Ins) =:= 5);
        168 -> (al_nth(1, Ins) =:= al_nth(2, Ins));
        _ -> nil
    end.

%% Retarget a pure low-lane producer of XMM `(nth 1 ins)` (load, SIB load, pool load, GPR move, int conversion, copy,
%% `sqrtsd`, `cvtss2sd`) to write `b` instead, reading the same sources at the same point; nil for any other op.
xa_be_x64_xs_retarget(Ins, B) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 79; AlCase_1 =:= 92; AlCase_1 =:= 90; AlCase_1 =:= 94; AlCase_1 =:= 116; AlCase_1 =:= 152; AlCase_1 =:= 180 -> [al_car(Ins), B, al_nth(2, Ins)];
        AlCase_2 when AlCase_2 =:= 95; AlCase_2 =:= 114 -> [al_car(Ins), B, al_nth(2, Ins), al_nth(3, Ins)];
        AlCase_3 when AlCase_3 =:= 196; AlCase_3 =:= 197 -> [al_car(Ins), B, al_nth(2, Ins), al_nth(3, Ins), al_nth(4, Ins), al_nth(5, Ins)];
        _ -> nil
    end.

%% Fold `ins` with the instruction `o0` emitted right after it (`l0` = XMM live after `o0`): `movsd d, s; sqrtsd d, d`
%% becomes `sqrtsd d, s`, and a pure producer of `a` whose value `o0` = `movsd b, a` copies on while `a` dies is
%% retargeted to write `b`. Returns the replacement for both instructions, `'drop` when both vanish, or nil.
xa_be_x64_xs_pair_rw(Ins, O0, L0) ->
    Op = al_car(Ins),
    Op0 = al_car(O0),
    case ((Op =:= 94) andalso
        ((Op0 =:= 90) orelse (Op0 =:= 116)) andalso
        (al_nth(1, O0) =:= al_nth(1, Ins)) andalso
        (al_nth(2, O0) =:= al_nth(1, Ins))) of
        true -> [Op0, al_nth(1, Ins), al_nth(2, Ins)];
        false -> case (((Op0 =:= 94) orelse (Op0 =:= 152)) andalso
            (al_nth(2, O0) =:= al_nth(1, Ins)) andalso
            (not (al_nth(1, O0) =:= al_nth(1, Ins))) andalso
            ((L0 band al_wrap((1 bsl (al_nth(1, Ins) band 63)))) =:= 0)) of
            true -> N = xa_be_x64_xs_retarget(Ins, al_nth(1, O0)),
            case (N =:= nil orelse N =:= []) of
                true -> nil;
                false -> case (((al_car(N) =:= 94) orelse (al_car(N) =:= 152)) andalso (al_nth(1, N) =:= al_nth(2, N))) of
                    true -> drop;
                    false -> case (al_car(N) =:= 94) of
                        true -> [152, al_nth(1, N), al_nth(2, N)];
                        false -> N
                    end
                end
            end;
            false -> nil
        end
    end.

%% Emit `ins` (a scalar `movsd d, s` register copy becomes the full-width `movdqa d, s`, which register renaming
%% eliminates and which carries no false dependency on `d`) or fold it into the next emitted instruction.
xa_be_x64_xs_bwd_pair(Ins, Rem, Live, Out, Outl) ->
    O0 = case (is_list(Out) andalso Out =/= []) of
        true -> al_car(Out);
        false -> nil
    end,
    L0 = case (is_list(Outl) andalso Outl =/= []) of
        true -> al_car(Outl);
        false -> 65535
    end,
    N = case (O0 =:= nil orelse O0 =:= []) of
        true -> nil;
        false -> xa_be_x64_xs_pair_rw(Ins, O0, L0)
    end,
    case (N =:= nil orelse N =:= []) of
        true -> E = case (al_car(Ins) =:= 94) of
            true -> [152, al_nth(1, Ins), al_nth(2, Ins)];
            false -> Ins
        end,
        xa_be_x64_xs_bwd(Rem, xa_be_x64_xs_live_before(Ins, Live), al_cons(E, Out), al_cons(Live, Outl));
        false -> case (N =:= drop) of
            true -> xa_be_x64_xs_bwd(Rem, L0, al_cdr(Out), al_cdr(Outl));
            false -> xa_be_x64_xs_bwd(
                Rem,
                xa_be_x64_xs_live_before(N, L0),
                al_cons(N, al_cdr(Out)),
                al_cons(L0, al_cdr(Outl))
            )
        end
    end.

%% Backward block-local scalar XMM liveness rewrite of reversed IR `rev` (`live` = XMM live after `(car rev)`, `outl`
%% parallels `out` with each instruction's live-after mask): drops self copies and dead pure defs, then folds pairs.
xa_be_x64_xs_bwd(Rev, Live, Out, Outl) ->
    case (Rev =:= nil orelse Rev =:= []) of
        true -> Out;
        false ->
            Ins = al_car(Rev),
            Op = al_car(Ins),
            Cls = xa_be_x64_xs_class(Op),
            case (Cls =:= 2) of
                true -> xa_be_x64_xs_bwd(al_cdr(Rev), 65535, al_cons(Ins, Out), al_cons(Live, Outl));
                false -> case (not (Cls =:= 1)) of
                    true -> xa_be_x64_xs_bwd(al_cdr(Rev), Live, al_cons(Ins, Out), al_cons(Live, Outl));
                    false -> case (((Op =:= 94) orelse (Op =:= 152)) andalso (al_nth(1, Ins) =:= al_nth(2, Ins))) of
                        true -> xa_be_x64_xs_bwd(al_cdr(Rev), Live, Out, Outl);
                        false -> case (al_truthy(xa_be_x64_xs_pure_def_p(Ins)) andalso
                            ((Live band al_wrap((1 bsl (al_nth(1, Ins) band 63)))) =:= 0)) of
                            true -> xa_be_x64_xs_bwd(al_cdr(Rev), Live, Out, Outl);
                            false -> xa_be_x64_xs_bwd_pair(Ins, al_cdr(Rev), Live, Out, Outl)
                        end
                    end
                end
            end
    end.

%% Drop every `(key . x)` fact of alist `m` whose XMM register is `x`.
xa_be_x64_xs_kill_reg(M, X, Acc) ->
    case (M =:= nil orelse M =:= []) of
        true -> Acc;
        false -> case (al_cdr(al_car(M)) =:= X) of
            true -> xa_be_x64_xs_kill_reg(al_cdr(M), X, Acc);
            false -> xa_be_x64_xs_kill_reg(al_cdr(M), X, al_cons(al_car(M), Acc))
        end
    end.

%% Drop every register-equality fact `(a . b)` of alist `m` naming XMM register `x` on either side.
xa_be_x64_xs_kill_eq(M, X, Acc) ->
    case (M =:= nil orelse M =:= []) of
        true -> Acc;
        false -> case ((al_car(al_car(M)) =:= X) orelse (al_cdr(al_car(M)) =:= X)) of
            true -> xa_be_x64_xs_kill_eq(al_cdr(M), X, Acc);
            false -> xa_be_x64_xs_kill_eq(al_cdr(M), X, al_cons(al_car(M), Acc))
        end
    end.

%% Drop every slot fact `(off . x)` whose 8-byte slot `[rbp + off]` overlaps the written bytes `[k, k + w)`.
xa_be_x64_xs_kill_slot(M, K, W, Acc) ->
    case (M =:= nil orelse M =:= []) of
        true -> Acc;
        false -> case al_truthy(begin
            Off = al_car(al_car(M)),
            ((Off < al_wrap((K + W))) andalso (K < al_wrap((Off + 8))))
        end) of
            true -> xa_be_x64_xs_kill_slot(al_cdr(M), K, W, Acc);
            false -> xa_be_x64_xs_kill_slot(al_cdr(M), K, W, al_cons(al_car(M), Acc))
        end
    end.

%% The XMM register a slot fact records for `[rbp + off]`, or -1.
xa_be_x64_xs_slot_get(M, Off) ->
    case (M =:= nil orelse M =:= []) of
        true -> -1;
        false -> case (al_car(al_car(M)) =:= Off) of
            true -> al_cdr(al_car(M));
            false -> xa_be_x64_xs_slot_get(al_cdr(M), Off)
        end
    end.

%% True when equality alist `m` records that XMM registers `a` and `b` hold the same low lane.
xa_be_x64_xs_eq_p(M, A, B) ->
    case (M =:= nil orelse M =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            P = al_car(M),
            (((al_car(P) =:= A) andalso (al_cdr(P) =:= B)) orelse
                ((al_car(P) =:= B) andalso (al_cdr(P) =:= A)))
        end) of
            true -> true;
            false -> xa_be_x64_xs_eq_p(al_cdr(M), A, B)
        end
    end.

%% Collapse `(4/15/16 cr val); (1 t s); (1 s cr); (1 cr t)` (or symmetric `(1 t cr); (1 cr s); (1 s t)`) with dead `t`
%% into `(1 cr s); (4/15/16 s val)`, eliminating 2-cycle parallel-copy swaps after rematerialized return constants.
xa_be_x64_lv_fold_const_swap(Ins, Op, Rem, O0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask) ->
    case (((Op =:= 4) orelse (Op =:= 15) orelse (Op =:= 16)) andalso
        al_pairp(al_cdr(Out)) andalso
        al_pairp(al_cdr(al_cdr(Out)))) of
        true ->
            Cr = al_nth(1, Ins),
            T0 = al_nth(1, O0),
            S0 = al_nth(2, O0),
            O1 = al_nth(1, Out),
            O2 = al_nth(2, Out),
            L2 = al_nth(2, OutLives),
            S = case ((al_car(O1) =:= 1) andalso
                (al_car(O2) =:= 1) andalso
                (al_nth(1, O1) =:= S0) andalso
                (al_nth(2, O1) =:= Cr) andalso
                (al_nth(1, O2) =:= Cr) andalso
                (al_nth(2, O2) =:= T0)) of
                true -> S0;
                false -> case ((al_car(O1) =:= 1) andalso
                    (al_car(O2) =:= 1) andalso
                    (S0 =:= Cr) andalso
                    (al_nth(1, O1) =:= Cr) andalso
                    (al_nth(1, O2) =:= al_nth(2, O1)) andalso
                    (al_nth(2, O2) =:= T0)) of
                    true -> al_nth(2, O1);
                    false -> -1
                end
            end,
            case ((S >= 0) andalso
                (not (S =:= Cr)) andalso
                (not (T0 =:= Cr)) andalso
                (not (T0 =:= S)) andalso
                (not (Cr =:= 4)) andalso
                (not (Cr =:= 5)) andalso
                (not (S =:= 4)) andalso
                (not (S =:= 5)) andalso
                (not (T0 =:= 4)) andalso
                (not (T0 =:= 5)) andalso
                ((L2 band al_wrap((1 bsl (T0 band 63)))) =:= 0)) of
                true ->
                    N2 = [Op, S, al_nth(2, Ins)],
                    N1 = [1, Cr, S],
                    Lm = xa_be_x64_lv_step(N2, L2, LblToBid, LiveInM, CallArityM, RetMask),
                    Nl = xa_be_x64_lv_step(N1, Lm, LblToBid, LiveInM, CallArityM, RetMask),
                    [
                        Rem,
                        Nl,
                        [N1 | al_cons(N2, al_cdr(al_cdr(al_cdr(Out))))],
                        [Lm | al_cons(L2, al_cdr(al_cdr(al_cdr(OutLives))))]
                    ];
                false -> nil
            end;
        false -> nil
    end.

%% True when `(3 5 off r)` precedes `ins` within `fuel` non-clobbering ops (proving `r` still caches `[rbp+off]`).
% local
% -spec xa_be_x64_lv_has_prior_spill_p(any(), any(), any(), integer()) -> any().
xa_be_x64_lv_has_prior_spill_p(R, Off, Rem, Fuel) ->
    case ((Rem =:= nil orelse Rem =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            X = al_car(Rem),
            Op = al_car(X),
            case ((Op =:= 3) andalso
                (al_nth(1, X) =:= 5) andalso
                (al_nth(2, X) =:= Off) andalso
                (al_nth(3, X) =:= R)) of
                true -> true;
                false -> case ((Op =:= 5) orelse
                    (Op =:= 6) orelse
                    (Op =:= 10) orelse
                    (Op =:= 13) orelse
                    (Op =:= 22) orelse
                    (Op =:= 28) orelse
                    (((Op =:= 1) orelse
                            (Op =:= 2) orelse
                            (Op =:= 4) orelse
                            (Op =:= 14) orelse
                            (Op =:= 38) orelse
                            (Op =:= 135)) andalso
                        (not (al_nth(1, X) =:= R)))) of
                    true -> xa_be_x64_lv_has_prior_spill_p(R, Off, al_cdr(Rem), al_wrap((Fuel - 1)));
                    false -> nil
                end
            end
    end.

%% Handle `(14 r base disp)` folds in `lv-rewrite-blk`: preserve cached spill reg across `lea; test; jcc; reload`,
%% or fold `lea` directly into a following memory/SIB op (at distance 0 or across 1..2 independent pure/load ops).
xa_be_x64_lv_rw_lea(Ins, Rem, O0, O0Op, L0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask) ->
    R = al_nth(1, Ins),
    Base = al_nth(2, Ins),
    Disp = al_nth(3, Ins),
    F0 = case al_truthy(xa_be_x64_lv_lea_dies_p(R, O0, L0)) of
        true -> xa_be_x64_lv_fold_lea_mem(R, Base, Disp, O0);
        false -> nil
    end,
    case (not (F0 =:= nil orelse F0 =:= [])) of
        true -> [
            Rem,
            xa_be_x64_lv_step(F0, L0, LblToBid, LiveInM, CallArityM, RetMask),
            al_cons(F0, al_cdr(Out)),
            al_cons(L0, al_cdr(OutLives))
        ];
        false -> case ((R =:= Base) andalso
            (not (R =:= 4)) andalso
            (not (R =:= 5)) andalso
            (O0Op =:= 13) andalso
            (al_nth(1, O0) =:= R) andalso
            ((L0 band al_wrap((1 bsl (R band 63)))) =:= 0) andalso
            al_pairp(al_cdr(Out)) andalso
            al_pairp(al_cdr(al_cdr(Out))) andalso
            al_truthy(begin
                O1 = al_nth(1, Out),
                O2 = al_nth(2, Out),
                case ((al_car(O1) =:= 5) orelse (al_car(O1) =:= 6)) of
                    true ->
                        case (al_car(O2) =:= 2) of
                            true ->
                                case (al_nth(2, O2) =:= 5) of
                                    true ->
                                        case (al_nth(3, O2) < -8) of
                                            true ->
                                                case (not (al_nth(1, O2) =:= 4)) of
                                                    true ->
                                                        case (not (al_nth(1, O2) =:= 5)) of
                                                            true ->
                                                                xa_be_x64_lv_has_prior_spill_p(R, al_nth(3, O2), Rem, 6);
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
                end
            end)) of
            true -> O1_1 = al_nth(1, Out),
            O2_1 = al_nth(2, Out),
            L2 = al_nth(2, OutLives),
            Dst = al_nth(1, O2_1),
            Tin = xa_be_x64_lv_tgt_in(al_nth(2, O1_1), LblToBid, LiveInM),
            Tf = case (Tin < 0) of
                true -> -1;
                false ->
                    xa_be_x64_lv_pick_free_sc(
                        -1,
                        (L2 bor (Tin bor (al_wrap((1 bsl (R band 63))) bor al_wrap((1 bsl (Dst band 63)))))),
                        case (is_number(al_nth(2, O0)) andalso (al_nth(2, O0) >= 0) andalso (al_nth(2, O0) =< 127)) of
                            true -> [10, 0, 1, 2, 6, 7, 8, 9];
                            false -> [10, 1, 2, 6, 7, 8, 9]
                        end
                    )
            end,
            case (Tf < 0) of
                true -> nil;
                false ->
                    Bseq = [O1_1, [13, Tf, al_nth(2, O0)], [14, Tf, R, Disp]],
                    Rev = case (Dst =:= R) of
                        true -> Bseq;
                        false -> al_cons([1, Dst, R], Bseq)
                    end,
                    Res = xa_be_x64_lv_prepend_rewritten(
                        Rev,
                        L2,
                        al_cdr(al_cdr(al_cdr(Out))),
                        al_cdr(al_cdr(al_cdr(OutLives))),
                        LblToBid,
                        LiveInM,
                        CallArityM,
                        RetMask
                    ),
                    [Rem, al_nth(0, Res), al_nth(1, Res), al_nth(2, Res)]
            end;
            false -> case (al_pairp(al_cdr(Out)) andalso
                al_truthy(xa_be_x64_lv_lea_dies_p(R, al_nth(1, Out), al_nth(1, OutLives))) andalso
                al_truthy(begin
                    Mw = xa_be_x64_lv_straight_rw_mask(O0),
                    ((Mw >= 0) andalso
                        ((Mw band (al_wrap((1 bsl (R band 63))) bor al_wrap((1 bsl (Base band 63))))) =:= 0) andalso
                        (not (O0Op =:= 3)) andalso
                        (not (O0Op =:= 39)) andalso
                        (not (O0Op =:= 136)) andalso
                        (not (O0Op =:= 144)) andalso
                        (not (O0Op =:= 142)))
                end)) of
                true -> F1 = xa_be_x64_lv_fold_lea_mem(R, Base, Disp, al_nth(1, Out)),
                case (F1 =:= nil orelse F1 =:= []) of
                    true -> nil;
                    false ->
                        L1 = al_nth(1, OutLives),
                        LMid = xa_be_x64_lv_step(F1, L1, LblToBid, LiveInM, CallArityM, RetMask),
                        [
                            Rem,
                            xa_be_x64_lv_step(O0, LMid, LblToBid, LiveInM, CallArityM, RetMask),
                            [O0 | al_cons(F1, al_cdr(al_cdr(Out)))],
                            [LMid | al_cons(L1, al_cdr(al_cdr(OutLives)))]
                        ]
                end;
                false -> case (al_pairp(al_cdr(Out)) andalso
                    al_pairp(al_cdr(al_cdr(Out))) andalso
                    al_truthy(xa_be_x64_lv_lea_dies_p(R, al_nth(2, Out), al_nth(2, OutLives))) andalso
                    al_truthy(begin
                        M0 = xa_be_x64_lv_straight_rw_mask(O0),
                        M1 = xa_be_x64_lv_straight_rw_mask(al_nth(1, Out)),
                        Rb = (al_wrap((1 bsl (R band 63))) bor al_wrap((1 bsl (Base band 63)))),
                        ((M0 >= 0) andalso (M1 >= 0) andalso (((M0 bor M1) band Rb) =:= 0))
                    end)) of
                    true -> F2 = xa_be_x64_lv_fold_lea_mem(R, Base, Disp, al_nth(2, Out)),
                    case (F2 =:= nil orelse F2 =:= []) of
                        true -> nil;
                        false ->
                            Res_1 = xa_be_x64_lv_prepend_rewritten(
                                [F2, al_nth(1, Out), O0],
                                al_nth(2, OutLives),
                                al_cdr(al_cdr(al_cdr(Out))),
                                al_cdr(al_cdr(al_cdr(OutLives))),
                                LblToBid,
                                LiveInM,
                                CallArityM,
                                RetMask
                            ),
                            [Rem, al_nth(0, Res_1), al_nth(1, Res_1), al_nth(2, Res_1)]
                    end;
                    false -> nil
                end
            end
        end
    end.

%% The frame bytes `(off . width)` that `ins` stores at `[rbp + off]`, `'all` when it may write any frame slot
%% (rbp-based indexed stores and atomics, string moves, writing rbp or letting the frame address escape), else nil.
%% Stores through any other base register never reach the unescaped frame, as in the forward GPR slot cache.
xa_be_x64_xs_frame_write(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 3; AlCase_1 =:= 142; AlCase_1 =:= 96 -> case (al_nth(1, Ins) =:= 5) of
            true -> al_cons(al_nth(2, Ins), 8);
            false -> nil
        end;
        AlCase_2 when AlCase_2 =:= 136; AlCase_2 =:= 115 -> case (al_nth(1, Ins) =:= 5) of
            true -> al_cons(al_nth(2, Ins), 4);
            false -> nil
        end;
        144 -> case (al_nth(1, Ins) =:= 5) of
            true -> al_cons(al_nth(2, Ins), 2);
            false -> nil
        end;
        39 -> case (al_nth(1, Ins) =:= 5) of
            true -> al_cons(al_nth(2, Ins), 1);
            false -> nil
        end;
        AlCase_3 when AlCase_3 =:= 41; AlCase_3 =:= 43; AlCase_3 =:= 45; AlCase_3 =:= 188; AlCase_3 =:= 190; AlCase_3 =:= 211; AlCase_3 =:= 248 -> case ((al_nth(1, Ins) =:= 5) orelse (al_nth(2, Ins) =:= 5)) of
            true -> all;
            false -> nil
        end;
        AlCase_4 when AlCase_4 =:= 72; AlCase_4 =:= 73; AlCase_4 =:= 74 -> case (al_nth(1, Ins) =:= 5) of
            true -> all;
            false -> nil
        end;
        AlCase_5 when AlCase_5 =:= 54; AlCase_5 =:= 55; AlCase_5 =:= 243; AlCase_5 =:= 244 -> all;
        _ -> case (al_truthy(xa_be_x64_sh_rbp_escape_p(Ins)) orelse
            (not ((xa_be_x64_rcs_def_mask(Ins, nil) band 32) =:= 0))) of
            true -> all;
            false -> nil
        end
    end.

%% Same-block XMM fact update for an instruction kept as is: kill slot facts its frame store overlaps and every fact
%% about the XMM register it writes, then record a frame spill `movsd [rbp + off], x` (off within `smin..-8`).
xa_be_x64_xs_fwd_step(Ins, Smin, Sm, Em) ->
    W = xa_be_x64_xs_frame_write(Ins),
    Sm1 = case (W =:= all) of
        true -> nil;
        false -> case (W =:= nil orelse W =:= []) of
            true -> Sm;
            false -> xa_be_x64_xs_kill_slot(Sm, al_car(W), al_cdr(W), nil)
        end
    end,
    X = xa_be_x64_xs_dst(Ins),
    Sm2 = case (X < 0) of
        true -> Sm1;
        false -> xa_be_x64_xs_kill_reg(Sm1, X, nil)
    end,
    Em2 = case (X < 0) of
        true -> Em;
        false -> xa_be_x64_xs_kill_eq(Em, X, nil)
    end,
    case ((al_car(Ins) =:= 96) andalso
        (al_nth(1, Ins) =:= 5) andalso
        (al_nth(2, Ins) < 0) andalso
        (al_nth(2, Ins) >= Smin) andalso
        (not al_truthy(xa_be_x64_list_longer_p(Sm2, 24)))) of
        true -> al_cons(al_cons(al_cons(al_nth(2, Ins), al_nth(3, Ins)), Sm2), Em2);
        false -> al_cons(Sm2, Em2)
    end.

%% Forward same-block XMM store-to-load forwarding and copy elimination over straight-line code: a reload of a frame
%% slot whose spilled value still sits in an XMM register becomes a register copy (or vanishes), and a copy between
%% registers already holding the same low lane vanishes. Labels, calls, jumps and returns clear every fact; frame
%% slots are raw (non-GC) scalar spills, so no copying-GC update can reach them.
xa_be_x64_xs_fwd(Xs, Smin, Sm, Em, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 0) orelse
                ((xa_be_x64_xs_class(Op) =:= 2) andalso (not (Op =:= 5)) andalso (not (Op =:= 6)))) of
                true -> xa_be_x64_xs_fwd(R1, Smin, nil, nil, al_cons(Ins, Acc));
                false -> case ((Op =:= 95) andalso
                    (al_nth(2, Ins) =:= 5) andalso
                    (al_nth(3, Ins) < 0) andalso
                    (al_nth(3, Ins) >= Smin)) of
                    true -> X = al_nth(1, Ins),
                    Off = al_nth(3, Ins),
                    Y = xa_be_x64_xs_slot_get(Sm, Off),
                    Sm1 = xa_be_x64_xs_kill_reg(Sm, X, nil),
                    Em1 = xa_be_x64_xs_kill_eq(Em, X, nil),
                    case (Y =:= X) of
                        true -> xa_be_x64_xs_fwd(R1, Smin, Sm, Em, Acc);
                        false -> case (Y >= 0) of
                            true -> xa_be_x64_xs_fwd(
                                R1,
                                Smin,
                                al_cons(al_cons(Off, X), Sm1),
                                al_cons(al_cons(X, Y), Em1),
                                al_cons([94, X, Y], Acc)
                            );
                            false -> xa_be_x64_xs_fwd(
                                R1,
                                Smin,
                                case al_truthy(xa_be_x64_list_longer_p(Sm1, 24)) of
                                    true -> nil;
                                    false -> al_cons(al_cons(Off, X), Sm1)
                                end,
                                Em1,
                                al_cons(Ins, Acc)
                            )
                        end
                    end;
                    false -> case (((Op =:= 94) orelse (Op =:= 152)) andalso
                        ((al_nth(1, Ins) =:= al_nth(2, Ins)) orelse
                            al_truthy(xa_be_x64_xs_eq_p(Em, al_nth(1, Ins), al_nth(2, Ins))))) of
                        true -> xa_be_x64_xs_fwd(R1, Smin, Sm, Em, Acc);
                        false -> case ((Op =:= 94) orelse (Op =:= 152)) of
                            true -> D = al_nth(1, Ins),
                            xa_be_x64_xs_fwd(
                                R1,
                                Smin,
                                xa_be_x64_xs_kill_reg(Sm, D, nil),
                                al_cons(al_cons(D, al_nth(2, Ins)), xa_be_x64_xs_kill_eq(Em, D, nil)),
                                al_cons(Ins, Acc)
                            );
                            false -> St = xa_be_x64_xs_fwd_step(Ins, Smin, Sm, Em),
                            xa_be_x64_xs_fwd(R1, Smin, al_car(St), al_cdr(St), al_cons(Ins, Acc))
                        end
                    end
                end
            end
    end.

%% Break partial-register false XMM dependencies before `cvtsi2sd d, r` and cross-register `sqrtsd`/`cvtss2sd`/
%% `cvtsd2ss` (`d != s`) by inserting a 0-latency `pxor d, d` (op 168, flag-preserving) unless `prev` already zeroed `d`.
% local
xa_be_x64_xs_dep_break(Xs, Prev, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            NeedP = ((Op =:= 92) orelse
                (((Op =:= 90) orelse (Op =:= 116) orelse (Op =:= 117)) andalso
                    (not (al_nth(1, Ins) =:= al_nth(2, Ins))))),
            case (al_truthy(NeedP) andalso
                (not ((is_list(Prev) andalso Prev =/= []) andalso
                    (al_car(Prev) =:= 168) andalso
                    (al_nth(1, Prev) =:= al_nth(1, Ins)) andalso
                    (al_nth(2, Prev) =:= al_nth(1, Ins))))) of
                true ->
                    D = al_nth(1, Ins),
                    xa_be_x64_xs_dep_break(al_cdr(Xs), Ins, [Ins | al_cons([168, D, D], Acc)]);
                false -> xa_be_x64_xs_dep_break(al_cdr(Xs), Ins, al_cons(Ins, Acc))
            end
    end.

%% Rewrite `jb Lf; je Lt; [jmp Lf]` (from ordered FP `==`) to `jne Lf; jb Lf; [jmp Lt]` (dropping `jmp Lt` when `Lt`
%% follows), or to the 2-branch `jne Lf; jae Lt` when `Lf:` is the immediate fallthrough label, so `<` and `>` share
%% one predictable `jne` and the carry branch only fires on NaN (0% taken on finite floats).
% local
xa_be_x64_fcmp_br_opt(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            I0 = al_car(Xs),
            R1 = al_cdr(Xs),
            I1 = case (is_list(R1) andalso R1 =/= []) of
                true -> al_car(R1);
                false -> nil
            end,
            R2 = case (is_list(R1) andalso R1 =/= []) of
                true -> al_cdr(R1);
                false -> nil
            end,
            I2 = case (is_list(R2) andalso R2 =/= []) of
                true -> al_car(R2);
                false -> nil
            end,
            case ((al_car(I0) =:= 5) andalso
                (al_nth(1, I0) =:= "b") andalso
                (is_list(I1) andalso I1 =/= []) andalso
                (al_car(I1) =:= 5) andalso
                (al_nth(1, I1) =:= "e") andalso
                (not (al_nth(2, I0) =:= al_nth(2, I1))) andalso
                (is_list(I2) andalso I2 =/= [])) of
                true ->
                    Lf = al_nth(2, I0),
                    Lt = al_nth(2, I1),
                    case ((al_car(I2) =:= 7) andalso (al_nth(1, I2) =:= Lf)) of
                        true -> R3 = al_cdr(R2),
                        FallT = ((is_list(R3) andalso R3 =/= []) andalso
                            (al_car(al_car(R3)) =:= 0) andalso
                            (al_nth(1, al_car(R3)) =:= Lt)),
                        A1 = [[5, "b", Lf] | al_cons([5, "ne", Lf], Acc)],
                        xa_be_x64_fcmp_br_opt(
                            R3,
                            case al_truthy(FallT) of
                                true -> A1;
                                false -> al_cons([7, Lt], A1)
                            end
                        );
                        false -> case ((al_car(I2) =:= 0) andalso (al_nth(1, I2) =:= Lf)) of
                            true -> xa_be_x64_fcmp_br_opt(R2, [[5, "ae", Lt] | al_cons([5, "ne", Lf], Acc)]);
                            false -> xa_be_x64_fcmp_br_opt(R1, al_cons(I0, Acc))
                        end
                    end;
                false -> xa_be_x64_fcmp_br_opt(R1, al_cons(I0, Acc))
            end
    end.

%% Scalar XMM machine peepholes for a function whose XMM use is purely scalar (never SIMD): same-block XMM
%% store-to-load forwarding and copy elimination (framed functions with an unescaped frame), then block-local XMM
%% liveness rewrites, emitting every remaining `movsd` register copy as a rename-eliminated full `movdqa`, followed by
%% low-mispredict `f64=` branch ordering and partial-XMM dependency breaking (`pxor` before `cvtsi2sd`/`sqrtsd`).
xa_be_x64_xs_peep(Ir, Fr, HasFpGetP, SafeSlotMin) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> Ir;
        false ->
            S1 = case (al_truthy(xa_be_x64_fr_has_simd(Fr)) orelse (not al_truthy(xa_be_x64_xs_scalar_ir_p(Ir, nil)))) of
                true -> Ir;
                false ->
                    F = case (al_truthy(HasFpGetP) orelse al_truthy(xa_be_x64_fr_frameless_p(Fr))) of
                        true -> Ir;
                        false -> xa_be_x64_xs_fwd(Ir, SafeSlotMin, nil, nil, nil)
                    end,
                    xa_be_x64_xs_bwd(lists:reverse(F), 65535, nil, nil)
            end,
            xa_be_x64_xs_dep_break(xa_be_x64_fcmp_br_opt(S1, nil), nil, nil)
    end.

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


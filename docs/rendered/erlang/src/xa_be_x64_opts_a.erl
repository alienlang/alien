% [Alien pure view (erlang) | 163 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_x64_lv_arity_use_mask/1, xa_be_x64_lv_call_use_mask/2, xa_be_x64_lv_get/2, xa_be_x64_lv_step/6, xa_be_x64_lv_body_ud/4, xa_be_x64_lv_split/10, xa_be_x64_lv_prep_blks/5, xa_be_x64_lv_solve/2, xa_be_x64_lv_dead_def_p/2, xa_be_x64_lv_retarget_prod/4, xa_be_x64_lv_retarget_rmw/3, xa_be_x64_lv_prod_use_mask/1, xa_be_x64_lv_fold_lea_mem/4, xa_be_x64_lv_lea_dies_p/3, xa_be_x64_lv_transp_touches_p/2, xa_be_x64_lv_cmov_transp_p/1, xa_be_x64_lv_find_cmov_post/4, xa_be_x64_lv_find_cmov_pre/5, xa_be_x64_lv_prepend_rewritten/8, xa_be_x64_lv_sc_rw_mask/2, xa_be_x64_lv_pick_free_sc/3, xa_be_x64_lv_sc_find/6, xa_be_x64_lv_try_mov_next/11, xa_be_x64_lv_try_mov_next2/11, xa_be_x64_lv_straight_rw_mask/1, xa_be_x64_lv_tgt_in/3, xa_be_x64_lv_rewrite_blk/10, xa_be_x64_lv_rw_setcc/9, xa_be_x64_lv_rw_mov/11, xa_be_x64_lv_rw_mov_subst/5, xa_be_x64_liveness_opt_r3/6, xa_be_x64_liveness_opt_r2/5, xa_be_x64_liveness_opt_ex/4, xa_be_x64_liveness_opt/1, xa_be_x64_stub_scan/5, xa_be_x64_stub_body/3, xa_be_x64_stub_skip/1, xa_be_x64_stub_rewrite/5, xa_be_x64_ddb_unreferenced_bs_p/5, xa_be_x64_ddb_root_lbls_p/2, xa_be_x64_ddb_seed/7, xa_be_x64_ddb_bfs/5, xa_be_x64_ddb_emit/5, xa_be_x64_ddb_resolve/3, xa_be_x64_ddb_apply_tramps/4, xa_be_x64_drop_dead_blks/2, xa_be_x64_post_lv_br_clean/4, xa_be_x64_dss_mark_span/3, xa_be_x64_dss_scan/2, xa_be_x64_dss_filter/5, xa_be_x64_dead_slot_stores/4, xa_be_x64_dss_any_dead_p/4, xa_be_x64_lcse_kill/3, xa_be_x64_ll_prescan/4, xa_be_x64_lea_cse/4, xa_be_x64_invertible_cc_p/1, xa_be_x64_rot_plain_op_p/1, xa_be_x64_rot_hdr/3, xa_be_x64_rot_last_back/6, xa_be_x64_rot_split/3, xa_be_x64_rot_falls_p/1, xa_be_x64_rot_latches/7, xa_be_x64_rotate_loops/4, xa_be_x64_list_longer_p/2, xa_be_x64_dup_back_edges/7, xa_be_x64_ret_body/3, xa_be_x64_dup_ret_jumps/5, xa_be_x64_collect_ref_lbls/2, xa_be_x64_jmp_tgts/2, xa_be_x64_hdr_exits/3, xa_be_x64_loop_layout/5, xa_be_x64_fcs_split_pro/2, xa_be_x64_fcs_save_maps/3, xa_be_x64_fwd_const_slots/5, xa_be_x64_pp_tight_loop_p/3, xa_be_x64_pp_flags_dead_p/2, xa_be_x64_crf_demote_loop/4, xa_be_x64_trim_framed_cs/1, xa_be_x64_pp_dead_at_lbl_p/4, xa_be_x64_pp_const_ret_p/4, xa_be_x64_pp_lbl_overwrites_p/3, xa_be_x64_pp_overwrites_soon_p/4, xa_be_x64_pp_overwrites_soon_sr_p/5, xa_be_x64_pp_dead_at_tgt_p/4, xa_be_x64_emit_pool_v16_load/5, xa_be_x64_emit_f64_bits_xmm/3, xa_be_x64_load_op_xmm_pooled/8]).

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
xa_be_x64_lv_try_mov_next2(Ins, Op, O0, O1, L1, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask) ->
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
                false -> case (((Xop =:= 41) orelse ((Xop =:= 43) andalso (W >= 32))) andalso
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

%% Rewrite one basic block backwards using exact 17-bit liveness (`out-lives` parallels `out`, holding the exact
%% live-after mask of each instruction in `out`): dead-def deletion, zero-idiom `xor32`, dead-dst `and->test`,
%% `setcc+movzx+test+jcc/cmovcc` collapse, zero-test elision, `lea`/`add`/`shl`/`lea-sib` SIB folding, multi-cmp
%% `movzx/movl+shl+cmp` elision, spill-cache promotion, and producer-to-copy retargeting.
xa_be_x64_lv_rewrite_blk(RevInsts, Live, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask, SafeSlotMin, NzR) ->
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
                    NzR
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
                        NzR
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
                                NzR
                            );
                        false ->
                            OpHit = case Op of
                                AlCase_1 when AlCase_1 =:= 10; AlCase_1 =:= 28 -> xa_be_x64_lv_rw_test(Ins, Rem, Live, O0, L0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask);
                                140 -> xa_be_x64_lv_rw_setcc(Ins, Rem, O0, Out, OutLives, LblToBid, LiveInM, CallArityM, RetMask);
                                AlCase_2 when AlCase_2 =:= 38; AlCase_2 =:= 40; AlCase_2 =:= 135; AlCase_2 =:= 42 -> R_1 = al_nth(1, Ins),
                                case ((Op =:= 42) andalso
                                    (O0Op =:= 145) andalso
                                    (al_nth(1, O0) =:= 32) andalso
                                    (al_nth(3, O0) =:= R_1) andalso
                                    ((al_nth(2, O0) =:= R_1) orelse ((L0 band al_wrap((1 bsl (R_1 band 63)))) =:= 0))) of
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
                                        (al_nth(1, O0) =:= R_1) andalso
                                        (not (R_1 =:= 4)) andalso
                                        (not (R_1 =:= 5)) andalso
                                        is_number(al_nth(2, O0)) andalso
                                        (al_nth(2, O0) >= 1) andalso
                                        (al_nth(2, O0) =< 3)) of
                                        true -> K = al_nth(2, O0),
                                        Ch = xa_be_x64_lv_shl_cmp_chain(
                                            R_1,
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
                                                Res_1 = xa_be_x64_lv_prepend_rewritten(
                                                    xa_append_fast(al_nth(0, Ch), [Ins]),
                                                    al_nth(1, Ch),
                                                    al_nth(2, Ch),
                                                    al_nth(3, Ch),
                                                    LblToBid,
                                                    LiveInM,
                                                    CallArityM,
                                                    RetMask
                                                ),
                                                [Rem, al_nth(0, Res_1), al_nth(1, Res_1), al_nth(2, Res_1)]
                                        end;
                                        false -> nil
                                    end
                                end;
                                15 -> R_2 = al_nth(1, Ins),
                                case (((L0 band al_wrap((1 bsl (R_2 band 63)))) =:= 0) andalso
                                    (((O0Op =:= 2) andalso (al_nth(2, O0) =:= R_2) andalso (al_nth(3, O0) =:= 0)) orelse
                                        ((O0Op =:= 3) andalso
                                            (al_nth(1, O0) =:= R_2) andalso
                                            (al_nth(2, O0) =:= 0) andalso
                                            (not (al_nth(3, O0) =:= R_2)) andalso
                                            (not (al_nth(3, O0) =:= 11)) andalso
                                            ((L0 band 2048) =:= 0)))) of
                                    true ->
                                        Lbl = al_nth(2, Ins),
                                        Nins_1 = case (O0Op =:= 2) of
                                            true -> [16, al_nth(1, O0), Lbl];
                                            false -> [17, Lbl, al_nth(3, O0)]
                                        end,
                                        Nlive_1 = xa_be_x64_lv_step(Nins_1, L0, LblToBid, LiveInM, CallArityM, RetMask),
                                        [Rem, Nlive_1, al_cons(Nins_1, al_cdr(Out)), al_cons(L0, al_cdr(OutLives))];
                                    false -> nil
                                end;
                                AlCase_3 when AlCase_3 =:= 11; AlCase_3 =:= 12 -> D_1 = al_nth(1, Ins),
                                Dp = case (Op =:= 11) of
                                    true -> al_nth(2, Ins);
                                    false -> al_wrap((0 - al_nth(2, Ins)))
                                end,
                                case ((O0Op =:= 23) andalso
                                    (al_nth(1, O0) =:= D_1) andalso
                                    (not (D_1 =:= 4)) andalso
                                    (not (D_1 =:= 5)) andalso
                                    al_truthy(begin
                                        S_1 = al_nth(2, O0),
                                        ((not (S_1 =:= D_1)) andalso (not (S_1 =:= 4)) andalso (not (S_1 =:= 5)))
                                    end) andalso
                                    ((L0 band 65536) =:= 0) andalso
                                    al_truthy(xa_be_x64_i32_fits(Dp))) of
                                    true ->
                                        F = [148, D_1, D_1, al_nth(2, O0), 0, Dp],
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
                                        NzR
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
                                                NzR
                                            );
                                        false ->
                                            Mv2 = case al_pairp(al_cdr(Out)) of
                                                true ->
                                                    xa_be_x64_lv_try_mov_next2(
                                                        Ins,
                                                        Op,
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
                                                        NzR
                                                    );
                                                false ->
                                                    Nlive_2 = case ((Op =:= 140) andalso (O0Op =:= 141) andalso (al_nth(1, O0) =:= al_nth(2, Ins))) of
                                                        true -> ((L0 band (131071 bxor al_wrap((1 bsl (al_nth(2, Ins) band 63))))) bor 65536);
                                                        false -> xa_be_x64_lv_step(Ins, Live, LblToBid, LiveInM, CallArityM, RetMask)
                                                    end,
                                                    xa_be_x64_lv_rewrite_blk(
                                                        Rem,
                                                        Nlive_2,
                                                        al_cons(Ins, Out),
                                                        al_cons(Live, OutLives),
                                                        LblToBid,
                                                        LiveInM,
                                                        CallArityM,
                                                        RetMask,
                                                        SafeSlotMin,
                                                        NzR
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
                false -> M = xa_be_x64_lv_find_cmov_pre(R, al_cdr(Out), al_cdr(OutLives), 2, nil),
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
                true -> nil;
                false ->
                    Nlive_3 = xa_be_x64_lv_step(Nins, L0, LblToBid, LiveInM, CallArityM, RetMask),
                    [Rem, Nlive_3, al_cons(Nins, al_cdr(Out)), al_cons(L0, al_cdr(OutLives))]
            end;
            false -> nil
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
xa_be_x64_lv_emit_blks(Blks, I, Nb, LblToBid, LiveInM, CallArityM, RetMask, SafeSlotMin, NzM, Acc) ->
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
                NzR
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
            Sp = xa_be_x64_lv_split(IrList, RefM, ColdFirst, 0, nil, nil, nil, MvRetP, nil, #{}),
            BlksRaw = al_nth(0, Sp),
            LblToBid = al_nth(1, Sp),
            RetMask = case al_truthy(al_nth(2, Sp)) of
                true -> 61759;
                false -> 61497
            end,
            case (BlksRaw =:= nil orelse BlksRaw =:= []) of
                true -> IrList;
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
                            Rw0 = xa_be_x64_lv_rewrite_blk(Rev0, 0, nil, nil, LblToBid, nil, CallArityM, RetMask, SafeSlotMin, -1),
                            xa_append_fast(al_at(B0, 1), Rw0);
                        false ->
                            Blks = xa_be_x64_lv_prep_blks(BlksRaw, LblToBid, CallArityM, RetMask, nil),
                            LiveInM = xa_be_x64_lv_solve(Blks, 1),
                            case (LiveInM =:= nil orelse LiveInM =:= []) of
                                true -> IrList;
                                false -> xa_be_x64_lv_emit_blks(Blks, 0, 1, LblToBid, LiveInM, CallArityM, RetMask, SafeSlotMin, nil, nil)
                            end
                    end;
                    false -> Blks_1 = xa_be_x64_lv_prep_blks(BlksRaw, LblToBid, CallArityM, RetMask, nil),
                    Nb = al_len(Blks_1),
                    LiveInM_1 = xa_be_x64_lv_solve(Blks_1, Nb),
                    case (LiveInM_1 =:= nil orelse LiveInM_1 =:= []) of
                        true -> IrList;
                        false ->
                            NzM = case (Nb > 1) of
                                true -> xa_be_x64_lv_nz_lbls(Blks_1, 0, Nb, #{});
                                false -> nil
                            end,
                            xa_be_x64_lv_emit_blks(
                                Blks_1,
                                al_wrap((Nb - 1)),
                                Nb,
                                LblToBid,
                                LiveInM_1,
                                CallArityM,
                                RetMask,
                                SafeSlotMin,
                                NzM,
                                nil
                            )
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

%% Extract a 1..4-instruction straight-line stub body followed by `(7 tgt)`, returning `(cons body tgt)` or nil.
xa_be_x64_stub_body(Xs, K, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 7) andalso (K > 0)) of
                true -> al_cons(lists:reverse(Acc), al_nth(1, Ins));
                false -> case ((K >= 4) orelse
                    (Op =:= 0) orelse
                    (Op =:= 5) orelse
                    (Op =:= 6) orelse
                    (Op =:= 7) orelse
                    (Op =:= 8) orelse
                    (Op =:= 9) orelse
                    (Op =:= 21) orelse
                    (Op =:= 51) orelse
                    (Op =:= 191) orelse
                    (Op =:= 59) orelse
                    (Op =:= 60) orelse
                    (Op =:= 75) orelse
                    (Op =:= 186)) of
                    true -> nil;
                    false -> xa_be_x64_stub_body(al_cdr(Xs), al_wrap((K + 1)), al_cons(Ins, Acc))
                end
            end
    end.

%% Find possible hoistable stubs before allocating the full reference and fallthrough tables.
%% A stub must follow a terminator, cannot alias the next label, and ends in a local direct jump.
% local
xa_be_x64_stub_candidates(Xs, PrevTerm, KeepLbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Rest = al_cdr(Xs),
            Op = al_car(Ins),
            case Op of
                0 -> L = al_car(al_cdr(Ins)),
                Sb = case (al_truthy(PrevTerm) andalso
                    al_truthy(xa_be_x64_peep_local_lbl_p(L)) andalso
                    (not (L =:= KeepLbl))) of
                    true -> xa_be_x64_stub_body(Rest, 0, nil);
                    false -> nil
                end,
                Dst = case al_truthy(Sb) of
                    true -> al_cdr(Sb);
                    false -> nil
                end,
                xa_be_x64_stub_candidates(
                    Rest,
                    nil,
                    KeepLbl,
                    case (al_truthy(Sb) andalso
                        al_truthy(xa_be_x64_peep_local_lbl_p(Dst)) andalso
                        (not (L =:= Dst)) andalso
                        (not (Dst =:= KeepLbl))) of
                        true -> al_cons(al_cons(L, Sb), Acc);
                        false -> Acc
                    end
                );
                AlCase_1 when AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 21; AlCase_1 =:= 60 -> xa_be_x64_stub_candidates(Rest, true, KeepLbl, Acc);
                _ -> xa_be_x64_stub_candidates(Rest, nil, KeepLbl, Acc)
            end
    end.

%% Select stubs with one destination predecessor and neither fallthrough nor address-taken aliases.
%% Process them in source order so conflicting candidates keep the original winner.
% local
xa_be_x64_stub_collect(Cands, RefCnt, FallM, BadM, DropM, RedirM, SpliceM, UsedM) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> [DropM, RedirM, SpliceM];
        false ->
            Entry = al_car(Cands),
            Ls = al_car(Entry),
            Sb = al_cdr(Entry),
            Lt = al_cdr(Sb),
            Sc = maps:get(Ls, RefCnt, nil),
            case ((not (Sc =:= nil orelse Sc =:= [])) andalso
                (Sc >= 1) andalso
                (maps:get(Lt, RefCnt, nil) =:= 1) andalso
                (not maps:is_key(Ls, FallM)) andalso
                (not maps:is_key(Ls, BadM)) andalso
                (not maps:is_key(Ls, UsedM)) andalso
                (not maps:is_key(Lt, FallM)) andalso
                (not maps:is_key(Lt, BadM)) andalso
                (not maps:is_key(Lt, UsedM))) of
                true ->
                    xa_be_x64_stub_collect(
                        al_cdr(Cands),
                        RefCnt,
                        FallM,
                        BadM,
                        al_put(DropM, Ls, true),
                        al_put(RedirM, Ls, Lt),
                        al_put(SpliceM, Lt, al_car(Sb)),
                        al_put(al_put(UsedM, Ls, true), Lt, true)
                    );
                false -> xa_be_x64_stub_collect(al_cdr(Cands), RefCnt, FallM, BadM, DropM, RedirM, SpliceM, UsedM)
            end
    end.

%% Skip a dropped stub's instructions up through its terminating `(7 tgt)`.
xa_be_x64_stub_skip(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= 7) of
            true -> al_cdr(Xs);
            false -> xa_be_x64_stub_skip(al_cdr(Xs))
        end
    end.

%% Apply single-predecessor stub hoisting: drop hoisted stubs, redirect branches to `L_tgt`, and splice body at `L_tgt`.
xa_be_x64_stub_rewrite(Xs, DropM, RedirM, SpliceM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 0) andalso maps:is_key(al_nth(1, Ins), DropM)) of
                true -> xa_be_x64_stub_rewrite(xa_be_x64_stub_skip(al_cdr(Xs)), DropM, RedirM, SpliceM, Acc);
                false -> case ((Op =:= 0) andalso maps:is_key(al_nth(1, Ins), SpliceM)) of
                    true -> xa_be_x64_stub_rewrite(
                        al_cdr(Xs),
                        DropM,
                        RedirM,
                        SpliceM,
                        xa_rev_prepend(maps:get(al_nth(1, Ins), SpliceM, nil), al_cons(Ins, Acc))
                    );
                    false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso maps:is_key(al_nth(2, Ins), RedirM)) of
                        true -> xa_be_x64_stub_rewrite(
                            al_cdr(Xs),
                            DropM,
                            RedirM,
                            SpliceM,
                            al_cons([Op, al_nth(1, Ins), maps:get(al_nth(2, Ins), RedirM, nil)], Acc)
                        );
                        false -> case (((Op =:= 7) orelse (Op =:= 8)) andalso maps:is_key(al_nth(1, Ins), RedirM)) of
                            true -> xa_be_x64_stub_rewrite(
                                al_cdr(Xs),
                                DropM,
                                RedirM,
                                SpliceM,
                                al_cons([Op, maps:get(al_nth(1, Ins), RedirM, nil)], Acc)
                            );
                            false -> xa_be_x64_stub_rewrite(al_cdr(Xs), DropM, RedirM, SpliceM, al_cons(Ins, Acc))
                        end
                    end
                end
            end
    end.

%% Collect branch/address references and the only label shapes that may need CFG cleanup.
%% Keep candidate trampolines until all RIP-relative references are known, including forward ones.
% local
xa_be_x64_ddb_index(Xs, AfterTerm, AllM, AddrM, Dead, Tramps) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [AllM, AddrM, Dead, Tramps];
        false ->
            Ins = al_car(Xs),
            Rest = al_cdr(Xs),
            Op = al_car(Ins),
            case Op of
                0 -> L = al_nth(1, Ins),
                case al_truthy(xa_be_x64_peep_local_lbl_p(L)) of
                    true ->
                        Next = case (Rest =:= nil orelse Rest =:= []) of
                            true -> nil;
                            false -> al_car(Rest)
                        end,
                        Dst = case ((is_list(Next) andalso Next =/= []) andalso (al_car(Next) =:= 7)) of
                            true -> al_nth(1, Next);
                            false -> nil
                        end,
                        xa_be_x64_ddb_index(
                            Rest,
                            AfterTerm,
                            AllM,
                            AddrM,
                            case (al_truthy(AfterTerm) andalso (not maps:is_key(L, AllM))) of
                                true -> al_cons(L, Dead);
                                false -> Dead
                            end,
                            case ((not (Dst =:= nil orelse Dst =:= [])) andalso
                                al_truthy(xa_be_x64_peep_local_lbl_p(Dst)) andalso
                                (not (L =:= Dst))) of
                                true -> al_put(Tramps, L, Dst);
                                false -> Tramps
                            end
                        );
                    false -> xa_be_x64_ddb_index(Rest, nil, AllM, AddrM, Dead, Tramps)
                end;
                AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 17; AlCase_1 =:= 47 -> L_1 = case ((Op =:= 5) orelse (Op =:= 6) orelse (Op =:= 15) orelse (Op =:= 16)) of
                    true -> al_nth(2, Ins);
                    false -> al_nth(1, Ins)
                end,
                LocP = xa_be_x64_peep_local_lbl_p(L_1),
                All1 = case (al_truthy(LocP) andalso (not maps:is_key(L_1, AllM))) of
                    true -> al_put(AllM, L_1, true);
                    false -> AllM
                end,
                Addr1 = case (al_truthy(LocP) andalso
                    ((Op =:= 15) orelse (Op =:= 16) orelse (Op =:= 17) orelse (Op =:= 47)) andalso
                    (not maps:is_key(L_1, AddrM))) of
                    true -> al_put(AddrM, L_1, true);
                    false -> AddrM
                end,
                Dead1 = case (al_truthy(AfterTerm) andalso
                    ((Dead =:= nil orelse Dead =:= []) orelse (not (al_car(Dead) =:= 'unlabeled-dead')))) of
                    true -> al_cons('unlabeled-dead', Dead);
                    false -> Dead
                end,
                xa_be_x64_ddb_index(Rest, ((Op =:= 7) orelse (Op =:= 8)), All1, Addr1, Dead1, Tramps);
                AlCase_2 when AlCase_2 =:= 21; AlCase_2 =:= 60; AlCase_2 =:= 75 -> xa_be_x64_ddb_index(
                    Rest,
                    true,
                    AllM,
                    AddrM,
                    case (al_truthy(AfterTerm) andalso
                        ((Dead =:= nil orelse Dead =:= []) orelse (not (al_car(Dead) =:= 'unlabeled-dead')))) of
                        true -> al_cons('unlabeled-dead', Dead);
                        false -> Dead
                    end,
                    Tramps
                );
                AlCase_3 when AlCase_3 =:= 51; AlCase_3 =:= 191 -> xa_be_x64_ddb_index(Rest, AfterTerm, AllM, AddrM, Dead, Tramps);
                _ -> xa_be_x64_ddb_index(
                    Rest,
                    nil,
                    AllM,
                    AddrM,
                    case (al_truthy(AfterTerm) andalso
                        ((Dead =:= nil orelse Dead =:= []) orelse (not (al_car(Dead) =:= 'unlabeled-dead')))) of
                        true -> al_cons('unlabeled-dead', Dead);
                        false -> Dead
                    end,
                    Tramps
                )
            end
    end.

%% xa-be-x64-ddb-index with each referenced fixnum label of `lo..hi` marked in slot `l - lo` of `sb` (filled in place)
%% instead of `all-m`, which keeps every other referenced label; returns `(list all-m addr-m dead tramps sb)`.
% local
% !unique: Sb: !i64-vec
% -spec xa_be_x64_ddb_index_bs(any(), any(), any(), list(integer()), integer(), integer(), any(), any(), any()) -> any().
xa_be_x64_ddb_index_bs(Xs, AfterTerm, AllM, Sb, Lo, Hi, AddrM, Dead, Tramps) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [AllM, AddrM, Dead, Tramps, Sb];
        false ->
            Ins = al_car(Xs),
            Rest = al_cdr(Xs),
            Op = al_car(Ins),
            case Op of
                0 -> L = al_nth(1, Ins),
                case al_truthy(xa_be_x64_peep_local_lbl_p(L)) of
                    true ->
                        Next = case (Rest =:= nil orelse Rest =:= []) of
                            true -> nil;
                            false -> al_car(Rest)
                        end,
                        Dst = case ((is_list(Next) andalso Next =/= []) andalso (al_car(Next) =:= 7)) of
                            true -> al_nth(1, Next);
                            false -> nil
                        end,
                        Dead1 = case (al_truthy(AfterTerm) andalso
                            (not al_truthy(case (is_number(L) andalso (L >= Lo) andalso (L =< Hi)) of
                                true -> (al_at(Sb, al_wrap((L - Lo))) =:= 1);
                                false -> maps:is_key(L, AllM)
                            end))) of
                            true -> al_cons(L, Dead);
                            false -> Dead
                        end,
                        xa_be_x64_ddb_index_bs(
                            Rest,
                            AfterTerm,
                            AllM,
                            Sb,
                            Lo,
                            Hi,
                            AddrM,
                            Dead1,
                            case ((not (Dst =:= nil orelse Dst =:= [])) andalso
                                al_truthy(xa_be_x64_peep_local_lbl_p(Dst)) andalso
                                (not (L =:= Dst))) of
                                true -> al_put(Tramps, L, Dst);
                                false -> Tramps
                            end
                        );
                    false -> xa_be_x64_ddb_index_bs(Rest, nil, AllM, Sb, Lo, Hi, AddrM, Dead, Tramps)
                end;
                AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 17; AlCase_1 =:= 47 -> L_1 = case ((Op =:= 5) orelse (Op =:= 6) orelse (Op =:= 15) orelse (Op =:= 16)) of
                    true -> al_nth(2, Ins);
                    false -> al_nth(1, Ins)
                end,
                TermP = ((Op =:= 7) orelse (Op =:= 8)),
                Dead1_1 = case (al_truthy(AfterTerm) andalso
                    ((Dead =:= nil orelse Dead =:= []) orelse (not (al_car(Dead) =:= 'unlabeled-dead')))) of
                    true -> al_cons('unlabeled-dead', Dead);
                    false -> Dead
                end,
                AddrM1 = case ((Op =:= 15) orelse (Op =:= 16) orelse (Op =:= 17) orelse (Op =:= 47)) of
                    true ->
                        case (al_truthy(xa_be_x64_peep_local_lbl_p(L_1)) andalso (not maps:is_key(L_1, AddrM))) of
                            true -> al_put(AddrM, L_1, true);
                            false -> AddrM
                        end;
                    false -> AddrM
                end,
                case (is_number(L_1) andalso (L_1 >= Lo) andalso (L_1 =< Hi)) of
                    true ->
                        xa_be_x64_ddb_index_bs(
                            Rest,
                            TermP,
                            AllM,
                            i64_vec_set(Sb, al_wrap((L_1 - Lo)), 1),
                            Lo,
                            Hi,
                            AddrM1,
                            Dead1_1,
                            Tramps
                        );
                    false ->
                        xa_be_x64_ddb_index_bs(
                            Rest,
                            TermP,
                            case (al_truthy(xa_be_x64_peep_local_lbl_p(L_1)) andalso (not maps:is_key(L_1, AllM))) of
                                true -> al_put(AllM, L_1, true);
                                false -> AllM
                            end,
                            Sb,
                            Lo,
                            Hi,
                            AddrM1,
                            Dead1_1,
                            Tramps
                        )
                end;
                AlCase_2 when AlCase_2 =:= 21; AlCase_2 =:= 60; AlCase_2 =:= 75 -> xa_be_x64_ddb_index_bs(
                    Rest,
                    true,
                    AllM,
                    Sb,
                    Lo,
                    Hi,
                    AddrM,
                    case (al_truthy(AfterTerm) andalso
                        ((Dead =:= nil orelse Dead =:= []) orelse (not (al_car(Dead) =:= 'unlabeled-dead')))) of
                        true -> al_cons('unlabeled-dead', Dead);
                        false -> Dead
                    end,
                    Tramps
                );
                AlCase_3 when AlCase_3 =:= 51; AlCase_3 =:= 191 -> xa_be_x64_ddb_index_bs(Rest, AfterTerm, AllM, Sb, Lo, Hi, AddrM, Dead, Tramps);
                _ -> xa_be_x64_ddb_index_bs(
                    Rest,
                    nil,
                    AllM,
                    Sb,
                    Lo,
                    Hi,
                    AddrM,
                    case (al_truthy(AfterTerm) andalso
                        ((Dead =:= nil orelse Dead =:= []) orelse (not (al_car(Dead) =:= 'unlabeled-dead')))) of
                        true -> al_cons('unlabeled-dead', Dead);
                        false -> Dead
                    end,
                    Tramps
                )
            end
    end.

%% Marks the fixnum labels of `ks` within `lo..hi` in `sb` (the jump-table seed labels of xa-be-x64-ddb-index-bs).
% local
% !unique: Sb: !i64-vec, -> !i64-vec
% -spec xa_be_x64_ddb_seed_bits(any(), list(integer()), integer(), integer()) -> list(integer()).
xa_be_x64_ddb_seed_bits(Ks, Sb, Lo, Hi) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Sb;
        false -> case al_truthy(begin
            K = al_car(Ks),
            (is_number(K) andalso (K >= Lo) andalso (K =< Hi))
        end) of
            true -> xa_be_x64_ddb_seed_bits(al_cdr(Ks), i64_vec_set(Sb, al_wrap((al_car(Ks) - Lo)), 1), Lo, Hi);
            false -> xa_be_x64_ddb_seed_bits(al_cdr(Ks), Sb, Lo, Hi)
        end
    end.

%% xa-be-x64-ddb-unreferenced-p over the referenced set of xa-be-x64-ddb-index-bs (`sb` for `lo..hi`, else `refs`).
xa_be_x64_ddb_unreferenced_bs_p(Candidates, Refs, Sb, Lo, Hi) ->
    case (Candidates =:= nil orelse Candidates =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            C = al_car(Candidates),
            (not al_truthy(case (is_number(C) andalso (C >= Lo) andalso (C =< Hi)) of
            true -> (al_at(Sb, al_wrap((C - Lo))) =:= 1);
            false -> maps:is_key(C, Refs)
        end))
        end) of
            true -> true;
            false -> xa_be_x64_ddb_unreferenced_bs_p(al_cdr(Candidates), Refs, Sb, Lo, Hi)
        end
    end.

%% If every candidate is referenced, no local block can trigger dead-block reachability.
% local
xa_be_x64_ddb_unreferenced_p(Candidates, Refs) ->
    case (Candidates =:= nil orelse Candidates =:= []) of
        true -> nil;
        false -> case (not maps:is_key(al_car(Candidates), Refs)) of
            true -> true;
            false -> xa_be_x64_ddb_unreferenced_p(al_cdr(Candidates), Refs)
        end
    end.

%% True if any label in `lbls` is non-local or present in `root-m` (jump-table target or address-taken handler).
xa_be_x64_ddb_root_lbls_p(Lbls, RootM) ->
    case (Lbls =:= nil orelse Lbls =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            L = al_nth(1, al_car(Lbls)),
            ((not al_truthy(xa_be_x64_peep_local_lbl_p(L))) orelse maps:is_key(L, RootM))
        end) of
            true -> true;
            false -> xa_be_x64_ddb_root_lbls_p(al_cdr(Lbls), RootM)
        end
    end.

%% Seed BFS worklist and reachable `!map` with entry block 0 plus all non-local/data-ref/address-taken root blocks,
%% then run `xa-be-x64-ddb-bfs` directly to keep `reach` uniquely owned (`!map`).
% !unique: Reach: !map
% -spec xa_be_x64_ddb_seed(any(), any(), any(), any(), any(), any(), map()) -> any().
xa_be_x64_ddb_seed(Blks, I, Nb, RootM, L2b, Work, Reach) ->
    case (I >= Nb) of
        true -> xa_be_x64_ddb_bfs(Blks, Nb, L2b, Work, Reach);
        false -> case ((I =:= 0) orelse al_truthy(xa_be_x64_ddb_root_lbls_p(al_at(al_at(Blks, I), 1), RootM))) of
            true -> xa_be_x64_ddb_seed(Blks, al_wrap((I + 1)), Nb, RootM, L2b, al_cons(I, Work), al_put(Reach, I, true));
            false -> xa_be_x64_ddb_seed(Blks, al_wrap((I + 1)), Nb, RootM, L2b, Work, Reach)
        end
    end.

%% Iterative BFS over local CFG edges computing the exact `!map` of reachable block ids.
% !unique: Reach: !map
% -spec xa_be_x64_ddb_bfs(any(), any(), any(), any(), map()) -> any().
xa_be_x64_ddb_bfs(Blks, Nb, L2b, Work, Reach) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> Reach;
        false ->
            Bid = al_car(Work),
            B = al_at(Blks, Bid),
            xa_be_x64_ddb_bfs_ins(
                al_at(B, 2),
                al_at(B, 3),
                al_wrap((Bid + 1)),
                Blks,
                Nb,
                L2b,
                al_cdr(Work),
                Reach
            )
    end.

%% Walks one block's reversed instructions pushing unseen local branch/jump targets onto BFS `work` and `!map` `reach`.
% local
% !unique: Reach: !map
% -spec xa_be_x64_ddb_bfs_ins(any(), any(), any(), any(), any(), any(), any(), map()) -> any().
xa_be_x64_ddb_bfs_ins(RevIns, FtP, FtId, Blks, Nb, L2b, Work, Reach) ->
    case (RevIns =:= nil orelse RevIns =:= []) of
        true ->
            case (al_truthy(FtP) andalso (FtId < Nb) andalso (not maps:is_key(FtId, Reach))) of
                true -> xa_be_x64_ddb_bfs(Blks, Nb, L2b, al_cons(FtId, Work), al_put(Reach, FtId, true));
                false -> xa_be_x64_ddb_bfs(Blks, Nb, L2b, Work, Reach)
            end;
        false ->
            Ins = al_car(RevIns),
            Op = al_car(Ins),
            Tgt = case ((Op =:= 5) orelse (Op =:= 6)) of
                true -> al_nth(2, Ins);
                false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                    true -> al_nth(1, Ins);
                    false -> nil
                end
            end,
            Tbid = case (Tgt =:= nil orelse Tgt =:= []) of
                true -> nil;
                false -> maps:get(Tgt, L2b, nil)
            end,
            case ((not (Tbid =:= nil orelse Tbid =:= [])) andalso (not maps:is_key(Tbid, Reach))) of
                true ->
                    xa_be_x64_ddb_bfs_ins(
                        al_cdr(RevIns),
                        FtP,
                        FtId,
                        Blks,
                        Nb,
                        L2b,
                        al_cons(Tbid, Work),
                        al_put(Reach, Tbid, true)
                    );
                false -> xa_be_x64_ddb_bfs_ins(al_cdr(RevIns), FtP, FtId, Blks, Nb, L2b, Work, Reach)
            end
    end.

%% Emit reachable blocks back into a flat x86-64 IR list, keeping any bare `(51)` alignment directive
%% that `lv-split` separated immediately before a reachable block header.
xa_be_x64_ddb_emit(Blks, I, Nb, Reach, Acc) ->
    case (I >= Nb) of
        true -> lists:reverse(Acc);
        false -> case maps:is_key(I, Reach) of
            true -> B = al_at(Blks, I),
            _Th1 = Acc,
            _Th2 = xa_rev_prepend(al_at(B, 1), _Th1),
            _Th3 = xa_rev_prepend(lists:reverse(al_at(B, 2)), _Th2),
            xa_be_x64_ddb_emit(Blks, al_wrap((I + 1)), Nb, Reach, _Th3);
            false -> case ((al_wrap((I + 1)) < Nb) andalso
                maps:is_key(al_wrap((I + 1)), Reach) andalso
                al_truthy(begin
                    B_1 = al_at(Blks, I),
                    (al_null(al_at(B_1, 1)) andalso ((al_at(B_1, 2) =:= [[51]]) orelse (al_at(B_1, 2) =:= [[191]])))
                end)) of
                true -> xa_be_x64_ddb_emit(
                    Blks,
                    al_wrap((I + 1)),
                    Nb,
                    Reach,
                    al_cons(al_car(al_at(al_at(Blks, I), 2)), Acc)
                );
                false -> xa_be_x64_ddb_emit(Blks, al_wrap((I + 1)), Nb, Reach, Acc)
            end
        end
    end.

%% Exclude address-taken trampoline labels and caller-supplied roots from threading.
% local
xa_be_x64_ddb_prune_tramps(Labels, RootM, Tramps) ->
    case (Labels =:= nil orelse Labels =:= []) of
        true -> Tramps;
        false ->
            L = al_car(Labels),
            xa_be_x64_ddb_prune_tramps(
                al_cdr(Labels),
                RootM,
                case maps:is_key(L, RootM) of
                    true -> maps:remove(L, Tramps);
                    false -> Tramps
                end
            )
    end.

%% Resolve local trampoline chain `L -> tramp-m[L] -> ...` with bounded fuel (safe on cycles).
xa_be_x64_ddb_resolve(Lbl, TrampM, Fuel) ->
    case ((Fuel =< 0) orelse (not maps:is_key(Lbl, TrampM))) of
        true -> Lbl;
        false ->
            Nxt = maps:get(Lbl, TrampM, nil),
            case (Nxt =:= Lbl) of
                true -> Lbl;
                false -> xa_be_x64_ddb_resolve(Nxt, TrampM, al_wrap((Fuel - 1)))
            end
    end.

%% Rewrite `(5/6 cc L)` and `(7/8 L)` through `tramp-m`, returning `(cons rewritten-ir changed-p)`.
xa_be_x64_ddb_apply_tramps(Xs, TrampM, Chg, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(lists:reverse(Acc), Chg);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 5) orelse (Op =:= 6)) andalso maps:is_key(al_nth(2, Ins), TrampM)) of
                true -> Nt = xa_be_x64_ddb_resolve(al_nth(2, Ins), TrampM, 8),
                case (Nt =:= al_nth(2, Ins)) of
                    true -> xa_be_x64_ddb_apply_tramps(al_cdr(Xs), TrampM, Chg, al_cons(Ins, Acc));
                    false -> xa_be_x64_ddb_apply_tramps(al_cdr(Xs), TrampM, true, al_cons([Op, al_nth(1, Ins), Nt], Acc))
                end;
                false -> case (((Op =:= 7) orelse (Op =:= 8)) andalso maps:is_key(al_nth(1, Ins), TrampM)) of
                    true -> Nt_1 = xa_be_x64_ddb_resolve(al_nth(1, Ins), TrampM, 8),
                    case (Nt_1 =:= al_nth(1, Ins)) of
                        true -> xa_be_x64_ddb_apply_tramps(al_cdr(Xs), TrampM, Chg, al_cons(Ins, Acc));
                        false -> xa_be_x64_ddb_apply_tramps(al_cdr(Xs), TrampM, true, al_cons([Op, Nt_1], Acc))
                    end;
                    false -> xa_be_x64_ddb_apply_tramps(al_cdr(Xs), TrampM, Chg, al_cons(Ins, Acc))
                end
            end
    end.

%% Thread empty local trampolines and remove unreachable local basic blocks (such as 0-indegree trampolines or dead
%% exits left after branch folding, jump threading, shrink-wrapping, or external-tailcall rewrites) so ACR CFG
%% verification sees no orphan roots and `xa-peephole-o2` leaves no dead trampoline blocks behind.
xa_be_x64_drop_dead_blks(Ir, Ref0) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> Ir;
        false ->
            R0 = case (Ref0 =:= nil orelse Ref0 =:= []) of
                true -> #{};
                false -> Ref0
            end,
            Rg = xa_be_x64_peep_def_lbl_span(Ir, 0, 0, nil),
            BsP = ((not (Rg =:= nil orelse Rg =:= [])) andalso (al_wrap((al_cdr(Rg) - al_car(Rg))) =< 65535)),
            Lo = case al_truthy(BsP) of
                true -> al_car(Rg);
                false -> 0
            end,
            Hi = case al_truthy(BsP) of
                true -> al_cdr(Rg);
                false -> -1
            end,
            Idx = case al_truthy(BsP) of
                true ->
                    xa_be_x64_ddb_index_bs(
                        Ir,
                        nil,
                        R0,
                        xa_be_x64_ddb_seed_bits(
                            case (al_len(R0) =:= 0) of
                                true -> nil;
                                false -> maps:keys(R0)
                            end,
                            al_vec(lists:duplicate(al_wrap((al_wrap((Hi - Lo)) + 1)), 0)),
                            Lo,
                            Hi
                        ),
                        Lo,
                        Hi,
                        R0,
                        nil,
                        #{}
                    );
                false -> xa_be_x64_ddb_index(Ir, nil, R0, R0, nil, #{})
            end,
            Tm0 = al_nth(3, Idx),
            Tm = case (al_len(Tm0) =:= 0) of
                true -> Tm0;
                false -> xa_be_x64_ddb_prune_tramps(maps:keys(Tm0), al_nth(1, Idx), Tm0)
            end,
            Tr = case (al_len(Tm) =:= 0) of
                true -> [Ir];
                false -> xa_be_x64_ddb_apply_tramps(Ir, Tm, nil, nil)
            end,
            Ir1 = al_car(Tr),
            case (not (al_truthy(al_cdr(Tr)) orelse
                al_truthy(case al_truthy(BsP) of
                    true -> xa_be_x64_ddb_unreferenced_bs_p(al_nth(2, Idx), al_nth(0, Idx), al_nth(4, Idx), Lo, Hi);
                    false -> xa_be_x64_ddb_unreferenced_p(al_nth(2, Idx), al_nth(0, Idx))
                end))) of
                true -> Ir1;
                false ->
                    Sp = xa_be_x64_lv_split(Ir1, nil, nil, 0, nil, nil, nil, nil, nil, #{}),
                    BlksRaw = al_nth(0, Sp),
                    L2b = al_nth(1, Sp),
                    case (BlksRaw =:= nil orelse BlksRaw =:= []) of
                        true -> Ir1;
                        false ->
                            Blks = xa_air_list_to_vec(BlksRaw),
                            Nb = al_len(Blks),
                            Reach = xa_be_x64_ddb_seed(Blks, 0, Nb, al_nth(1, Idx), L2b, nil, #{}),
                            case (al_len(Reach) =:= Nb) of
                                true -> Ir1;
                                false -> xa_be_x64_ddb_emit(Blks, 0, Nb, Reach, nil)
                            end
                    end
            end
    end.

%% Hoist single-predecessor cold edge stubs into their unique target blocks and collapse exposed fallthrough branches.
xa_be_x64_post_lv_br_clean(Ir, Ref0, ColdFirst, CountedP) ->
    KeepLbl = case ((is_list(ColdFirst) andalso ColdFirst =/= []) andalso (al_car(ColdFirst) =:= 0)) of
        true -> al_nth(1, ColdFirst);
        false -> nil
    end,
    Bc1 = xa_be_x64_br_clean(Ir),
    Ir1 = al_car(Bc1),
    Cands = case al_truthy(al_cdr(Bc1)) of
        true -> xa_be_x64_stub_candidates(Ir1, nil, KeepLbl, nil);
        false -> nil
    end,
    Ir2 = case (Cands =:= nil orelse Cands =:= []) of
        true -> Ir1;
        false ->
            Sc = xa_be_x64_stub_scan(Ir1, nil, #{}, #{}, Ref0),
            Col = xa_be_x64_stub_collect(Cands, al_nth(0, Sc), al_nth(1, Sc), al_nth(2, Sc), #{}, #{}, #{}, #{}),
            case (al_len(al_nth(0, Col)) =:= 0) of
                true -> Ir1;
                false -> al_car(xa_be_x64_br_clean(xa_be_x64_stub_rewrite(Ir1, al_nth(0, Col), al_nth(1, Col), al_nth(2, Col), nil)))
            end
    end,
    xa_be_x64_drop_dead_blks(
        Ir2,
        case (KeepLbl =:= nil orelse KeepLbl =:= []) of
            true -> Ref0;
            false ->
                al_put(case (Ref0 =:= nil orelse Ref0 =:= []) of
            true -> #{};
            false -> Ref0
        end, KeepLbl, true)
        end
    ).

%% Mark an 8-byte aligned range `[off .. off + n - 8]` in `used-m` for dead stack-slot store analysis.
xa_be_x64_dss_mark_span(Off, N, UsedM) ->
    case (N =< 0) of
        true -> UsedM;
        false ->
            xa_be_x64_dss_mark_span(
                al_wrap((Off + 8)),
                al_wrap((N - 8)),
                case maps:is_key(Off, UsedM) of
                    true -> UsedM;
                    false -> al_put(UsedM, Off, true)
                end
            )
    end.

%% Mark the `[rbp - 8q]` save slot of one no-heap-regs header field `q` (`2..6`, `0` = none) in `used-m`.
% local
xa_be_x64_dss_nhr_q(Q, UsedM) ->
    case ((Q >= 2) andalso (Q =< 6)) of
        true -> al_put(UsedM, al_wrap((0 - al_wrap((Q bsl 3)))), true);
        false -> UsedM
    end.

%% Mark the `r12`/`r13` save slots a `push-i` no-heap-regs header `0x5A5A5A00 | (q12 << 4) | q13` declares: on an error
%% trap rt_restore_heap_regs reloads `r12`/`r13` from them, so their saves stay live after the epilogue reload is folded.
% local
xa_be_x64_dss_nhr_mark(H, UsedM) ->
    case (is_number(H) andalso ((H band -256) =:= 1515870720)) of
        true -> xa_be_x64_dss_nhr_q((H band 15), xa_be_x64_dss_nhr_q(((H bsr 4) band 15), UsedM));
        false -> UsedM
    end.

%% Scan IR for all read/address-taken `[rbp + off]` slots (including the no-heap-regs header save slots, see
%% xa-be-x64-dss-nhr-mark); returns `'bail` if any negative-rbp address escapes or is unaligned.
xa_be_x64_dss_scan(Xs, UsedM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> UsedM;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case Op of
                20 -> xa_be_x64_dss_scan(al_cdr(Xs), xa_be_x64_dss_nhr_mark(al_nth(1, Ins), UsedM));
                AlCase_1 when AlCase_1 =:= 2; AlCase_1 =:= 38; AlCase_1 =:= 135; AlCase_1 =:= 143; AlCase_1 =:= 245 -> case (al_nth(2, Ins) =:= 5) of
                    true ->
                        Off = al_nth(3, Ins),
                        case (Off < 0) of
                            true ->
                                case (not ((Off band 7) =:= 0)) of
                                    true -> bail;
                                    false ->
                                        xa_be_x64_dss_scan(
                                            al_cdr(Xs),
                                            case maps:is_key(Off, UsedM) of
                                                true -> UsedM;
                                                false -> al_put(UsedM, Off, true)
                                            end
                                        )
                                end;
                            false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                        end;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                AlCase_2 when AlCase_2 =:= 95; AlCase_2 =:= 114 -> case ((al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) < 0)) of
                    true ->
                        case (not ((al_nth(3, Ins) band 7) =:= 0)) of
                            true -> bail;
                            false -> xa_be_x64_dss_scan(al_cdr(Xs), al_put(UsedM, al_nth(3, Ins), true))
                        end;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                AlCase_3 when AlCase_3 =:= 81; AlCase_3 =:= 97; AlCase_3 =:= 111; AlCase_3 =:= 126; AlCase_3 =:= 134; AlCase_3 =:= 171 -> case ((al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) < 0)) of
                    true ->
                        case (not ((al_nth(3, Ins) band 7) =:= 0)) of
                            true -> bail;
                            false -> xa_be_x64_dss_scan(al_cdr(Xs), xa_be_x64_dss_mark_span(al_nth(3, Ins), 16, UsedM))
                        end;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                AlCase_4 when AlCase_4 =:= 106; AlCase_4 =:= 121; AlCase_4 =:= 127 -> case ((al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) < 0)) of
                    true ->
                        case (not ((al_nth(3, Ins) band 7) =:= 0)) of
                            true -> bail;
                            false -> xa_be_x64_dss_scan(al_cdr(Xs), xa_be_x64_dss_mark_span(al_nth(3, Ins), 32, UsedM))
                        end;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                AlCase_5 when AlCase_5 =:= 98; AlCase_5 =:= 151 -> case ((al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) < 0)) of
                    true ->
                        case (not ((al_nth(2, Ins) band 7) =:= 0)) of
                            true -> bail;
                            false -> xa_be_x64_dss_scan(al_cdr(Xs), xa_be_x64_dss_mark_span(al_nth(2, Ins), 16, UsedM))
                        end;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                AlCase_6 when AlCase_6 =:= 107; AlCase_6 =:= 122; AlCase_6 =:= 128 -> case ((al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) < 0)) of
                    true ->
                        case (not ((al_nth(2, Ins) band 7) =:= 0)) of
                            true -> bail;
                            false -> xa_be_x64_dss_scan(al_cdr(Xs), xa_be_x64_dss_mark_span(al_nth(2, Ins), 32, UsedM))
                        end;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                AlCase_7 when AlCase_7 =:= 39; AlCase_7 =:= 136; AlCase_7 =:= 144; AlCase_7 =:= 96; AlCase_7 =:= 115 -> case ((al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) < 0)) of
                    true ->
                        case (not ((al_nth(2, Ins) band 7) =:= 0)) of
                            true -> bail;
                            false -> xa_be_x64_dss_scan(al_cdr(Xs), al_put(UsedM, al_nth(2, Ins), true))
                        end;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                AlCase_8 when AlCase_8 =:= 14; AlCase_8 =:= 148 -> case ((al_nth(2, Ins) =:= 5) andalso
                    (case (Op =:= 14) of
                        true -> al_nth(3, Ins);
                        false -> al_nth(5, Ins)
                    end < 0)) of
                    true -> bail;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                AlCase_9 when AlCase_9 =:= 40; AlCase_9 =:= 42; AlCase_9 =:= 44; AlCase_9 =:= 187; AlCase_9 =:= 196; AlCase_9 =:= 197; AlCase_9 =:= 120; AlCase_9 =:= 246; AlCase_9 =:= 247 -> case (al_nth(2, Ins) =:= 5) of
                    true -> bail;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                AlCase_10 when AlCase_10 =:= 41; AlCase_10 =:= 43; AlCase_10 =:= 45; AlCase_10 =:= 188; AlCase_10 =:= 190; AlCase_10 =:= 248; AlCase_10 =:= 72; AlCase_10 =:= 73; AlCase_10 =:= 74 -> case (al_nth(1, Ins) =:= 5) of
                    true -> bail;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                210 -> case ((al_nth(2, Ins) =:= 5) orelse (al_nth(3, Ins) =:= 5)) of
                    true -> bail;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                211 -> case ((al_nth(1, Ins) =:= 5) orelse (al_nth(2, Ins) =:= 5)) of
                    true -> bail;
                    false -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
                end;
                _ -> xa_be_x64_dss_scan(al_cdr(Xs), UsedM)
            end
    end.

%% Drop stores `(3 5 off r)` / `(142 5 off imm)` to raw/tmp slots strictly below `gc-floor` that are never read.
xa_be_x64_dss_filter(Xs, GcFloor, SafeSlotMin, UsedM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 3) orelse (Op =:= 142)) andalso
                (al_nth(1, Ins) =:= 5) andalso
                al_truthy(begin
                    Off = al_nth(2, Ins),
                    ((Off < GcFloor) andalso (Off >= SafeSlotMin) andalso (not maps:is_key(Off, UsedM)))
                end)) of
                true -> xa_be_x64_dss_filter(al_cdr(Xs), GcFloor, SafeSlotMin, UsedM, Acc);
                false -> xa_be_x64_dss_filter(al_cdr(Xs), GcFloor, SafeSlotMin, UsedM, al_cons(Ins, Acc))
            end
    end.

%% Eliminate dead stores to non-GC raw/scratch stack slots (`off < gc-floor`, `off >= safe-slot-min`) with zero reads.
xa_be_x64_dead_slot_stores(Ir, Fr, SafeSlotMin, HasFpGetP) ->
    GcFloor = case al_truthy(xa_be_x64_fr_counted_p(Fr)) of
        true -> al_wrap((-8 - al_wrap((8 * xa_be_x64_fr_n_tot(Fr)))));
        false -> -8
    end,
    case (al_truthy(HasFpGetP) orelse
        al_truthy(xa_be_x64_fr_frameless_p(Fr)) orelse
        (SafeSlotMin >= GcFloor) orelse
        (al_wrap((0 - xa_be_x64_fr_tot_bytes(Fr))) >= GcFloor)) of
        true -> Ir;
        false ->
            UsedM = xa_be_x64_dss_scan(Ir, #{}),
            case ((UsedM =:= bail) orelse
                (not al_truthy(xa_be_x64_dss_any_dead_p(Ir, GcFloor, SafeSlotMin, UsedM)))) of
                true -> Ir;
                false -> xa_be_x64_dss_filter(Ir, GcFloor, SafeSlotMin, UsedM, nil)
            end
    end.

%% True when some store of `xs` is one `xa-be-x64-dss-filter` drops (so a function without any keeps its list).
xa_be_x64_dss_any_dead_p(Xs, GcFloor, SafeSlotMin, UsedM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 3) orelse (Op =:= 142)) of
                true ->
                    case (al_nth(1, Ins) =:= 5) of
                        true ->
                            begin
                                Off = al_nth(2, Ins),
                                ((Off < GcFloor) andalso (Off >= SafeSlotMin) andalso (not maps:is_key(Off, UsedM)))
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> true;
            false -> xa_be_x64_dss_any_dead_p(al_cdr(Xs), GcFloor, SafeSlotMin, UsedM)
        end
    end.

%% Drop every lea fact `(d . (s . disp))` of alist `lm` that defines or reads register `r`.
xa_be_x64_lcse_kill(Lm, R, Acc) ->
    case (Lm =:= nil orelse Lm =:= []) of
        true -> Acc;
        false -> case ((al_car(al_car(Lm)) =:= R) orelse (al_car(al_cdr(al_car(Lm))) =:= R)) of
            true -> xa_be_x64_lcse_kill(al_cdr(Lm), R, Acc);
            false -> xa_be_x64_lcse_kill(al_cdr(Lm), R, al_cons(al_car(Lm), Acc))
        end
    end.

%% One pre-scan for the post-forward passes: returns `(list has-align16 lea-cse-worth jmp-targets)`, where
%% lea-cse-worth is true once `n` register-based `lea d, [s + disp]` (d != s, the only shape `xa-be-x64-lea-cse`
%% drops) have been seen and jmp-targets maps every label an unconditional `(7 L)` targets.
xa_be_x64_ll_prescan(Xs, N, A16, Jm) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [A16, (N =< 0), Jm];
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 7) of
                true -> xa_be_x64_ll_prescan(al_cdr(Xs), N, A16, al_put(Jm, al_nth(1, Ins), true));
                false -> case ((Op =:= 51) orelse (Op =:= 191)) of
                    true -> xa_be_x64_ll_prescan(al_cdr(Xs), N, true, Jm);
                    false -> case ((Op =:= 14) andalso
                        (not (al_nth(1, Ins) =:= al_nth(2, Ins))) andalso
                        (not (al_nth(2, Ins) =:= 4)) andalso
                        (not (al_nth(2, Ins) =:= 5))) of
                        true -> xa_be_x64_ll_prescan(al_cdr(Xs), al_wrap((N - 1)), A16, Jm);
                        false -> xa_be_x64_ll_prescan(al_cdr(Xs), N, A16, Jm)
                    end
                end
            end
    end.

%% Forward redundant-`lea` elimination over the peepholed IR: `lea d, [s + disp]` is dropped when d already holds
%% exactly s + disp (the same lea executed earlier on every path, with neither d nor s written since). Facts survive
%% fallthrough-only labels and the fallthrough of a jcc, and are dropped at referenced labels, unconditional
%% transfers, calls and any instruction whose GPR writes are not known exactly.
xa_be_x64_lea_cse(Xs, Ref, Lm, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 1) orelse (Op =:= 2) orelse (Op =:= 4)) of
                true -> xa_be_x64_lea_cse(
                    R1,
                    Ref,
                    case (Lm =:= nil orelse Lm =:= []) of
                        true -> Lm;
                        false -> xa_be_x64_lcse_kill(Lm, al_nth(1, Ins), nil)
                    end,
                    al_cons(Ins, Acc)
                );
                false -> case (Op =:= 3) of
                    true -> xa_be_x64_lea_cse(R1, Ref, Lm, al_cons(Ins, Acc));
                    false -> case (Op =:= 0) of
                        true -> xa_be_x64_lea_cse(
                            R1,
                            Ref,
                            case (maps:is_key(al_nth(1, Ins), Ref) orelse
                                (not al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, Ins))))) of
                                true -> nil;
                                false -> Lm
                            end,
                            al_cons(Ins, Acc)
                        );
                        false -> case al_truthy(case Op of
                            AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 10; AlCase_1 =:= 13; AlCase_1 =:= 22; AlCase_1 =:= 28; AlCase_1 =:= 51; AlCase_1 =:= 191; AlCase_1 =:= 91 -> true;
                            _ -> nil
                        end) of
                            true -> xa_be_x64_lea_cse(R1, Ref, Lm, al_cons(Ins, Acc));
                            false -> case (Op =:= 14) of
                                true -> D = al_nth(1, Ins),
                                B = al_nth(2, Ins),
                                Disp = al_nth(3, Ins),
                                case ((not (D =:= B)) andalso
                                    (not (B =:= 4)) andalso
                                    (not (B =:= 5)) andalso
                                    al_truthy(begin
                                        H = xa_be_x64_peep_al_get(D, Lm),
                                        ((is_list(H) andalso H =/= []) andalso (al_car(H) =:= B) andalso (al_cdr(H) =:= Disp))
                                    end)) of
                                    true -> xa_be_x64_lea_cse(R1, Ref, Lm, Acc);
                                    false -> case ((D =:= B) orelse (B =:= 4) orelse (B =:= 5) orelse (D =:= 4) orelse (D =:= 5)) of
                                        true -> xa_be_x64_lea_cse(R1, Ref, xa_be_x64_lcse_kill(Lm, D, nil), al_cons(Ins, Acc));
                                        false -> xa_be_x64_lea_cse(
                                            R1,
                                            Ref,
                                            al_cons([D | al_cons(B, Disp)], xa_be_x64_lcse_kill(Lm, D, nil)),
                                            al_cons(Ins, Acc)
                                        )
                                    end
                                end;
                                false -> case al_truthy(case Op of
                                    AlCase_2 when AlCase_2 =:= 39; AlCase_2 =:= 41; AlCase_2 =:= 43; AlCase_2 =:= 45; AlCase_2 =:= 188; AlCase_2 =:= 190; AlCase_2 =:= 248; AlCase_2 =:= 71; AlCase_2 =:= 96; AlCase_2 =:= 98; AlCase_2 =:= 107; AlCase_2 =:= 115; AlCase_2 =:= 122; AlCase_2 =:= 128; AlCase_2 =:= 136; AlCase_2 =:= 142; AlCase_2 =:= 144; AlCase_2 =:= 150; AlCase_2 =:= 151 -> true;
                                    _ -> nil
                                end) of
                                    true -> xa_be_x64_lea_cse(R1, Ref, Lm, al_cons(Ins, Acc));
                                    false -> case (al_truthy(xa_be_x64_peep_single_gpr_def_p(Op)) orelse (Op =:= 163)) of
                                        true -> xa_be_x64_lea_cse(
                                            R1,
                                            Ref,
                                            case (Lm =:= nil orelse Lm =:= []) of
                                                true -> Lm;
                                                false -> xa_be_x64_lcse_kill(Lm, al_nth(1, Ins), nil)
                                            end,
                                            al_cons(Ins, Acc)
                                        );
                                        false -> case ((Op =:= 76) orelse (Op =:= 140) orelse (Op =:= 145)) of
                                            true -> xa_be_x64_lea_cse(
                                                R1,
                                                Ref,
                                                case (Lm =:= nil orelse Lm =:= []) of
                                                    true -> Lm;
                                                    false -> xa_be_x64_lcse_kill(Lm, al_nth(2, Ins), nil)
                                                end,
                                                al_cons(Ins, Acc)
                                            );
                                            false -> case al_truthy(case Op of
                                                AlCase_3 when AlCase_3 =:= 79; AlCase_3 =:= 81; AlCase_3 =:= 82; AlCase_3 =:= 83; AlCase_3 =:= 85; AlCase_3 =:= 86; AlCase_3 =:= 87; AlCase_3 =:= 88; AlCase_3 =:= 89; AlCase_3 =:= 90; AlCase_3 =:= 92; AlCase_3 =:= 94; AlCase_3 =:= 95; AlCase_3 =:= 97; AlCase_3 =:= 99; AlCase_3 =:= 100; AlCase_3 =:= 101; AlCase_3 =:= 102; AlCase_3 =:= 105; AlCase_3 =:= 106; AlCase_3 =:= 108; AlCase_3 =:= 109; AlCase_3 =:= 110; AlCase_3 =:= 111; AlCase_3 =:= 112; AlCase_3 =:= 113; AlCase_3 =:= 114; AlCase_3 =:= 116; AlCase_3 =:= 117; AlCase_3 =:= 118; AlCase_3 =:= 119; AlCase_3 =:= 121; AlCase_3 =:= 123; AlCase_3 =:= 124; AlCase_3 =:= 125; AlCase_3 =:= 126; AlCase_3 =:= 127; AlCase_3 =:= 129; AlCase_3 =:= 130; AlCase_3 =:= 131; AlCase_3 =:= 133; AlCase_3 =:= 134; AlCase_3 =:= 152; AlCase_3 =:= 153; AlCase_3 =:= 154; AlCase_3 =:= 155; AlCase_3 =:= 156; AlCase_3 =:= 157; AlCase_3 =:= 158; AlCase_3 =:= 159; AlCase_3 =:= 160; AlCase_3 =:= 161; AlCase_3 =:= 162; AlCase_3 =:= 164; AlCase_3 =:= 165; AlCase_3 =:= 166; AlCase_3 =:= 167; AlCase_3 =:= 168; AlCase_3 =:= 169; AlCase_3 =:= 170; AlCase_3 =:= 171; AlCase_3 =:= 172; AlCase_3 =:= 173; AlCase_3 =:= 174; AlCase_3 =:= 175; AlCase_3 =:= 176; AlCase_3 =:= 179; AlCase_3 =:= 180; AlCase_3 =:= 181; AlCase_3 =:= 184; AlCase_3 =:= 185; AlCase_3 =:= 192; AlCase_3 =:= 193; AlCase_3 =:= 194; AlCase_3 =:= 195; AlCase_3 =:= 196; AlCase_3 =:= 197; AlCase_3 =:= 198; AlCase_3 =:= 199; AlCase_3 =:= 200; AlCase_3 =:= 201; AlCase_3 =:= 202; AlCase_3 =:= 203; AlCase_3 =:= 204; AlCase_3 =:= 205; AlCase_3 =:= 206; AlCase_3 =:= 208; AlCase_3 =:= 209; AlCase_3 =:= 210; AlCase_3 =:= 211; AlCase_3 =:= 212; AlCase_3 =:= 213; AlCase_3 =:= 214; AlCase_3 =:= 215; AlCase_3 =:= 216; AlCase_3 =:= 217; AlCase_3 =:= 218; AlCase_3 =:= 219; AlCase_3 =:= 220; AlCase_3 =:= 221; AlCase_3 =:= 222; AlCase_3 =:= 223; AlCase_3 =:= 224; AlCase_3 =:= 225; AlCase_3 =:= 226 -> true;
                                                _ -> nil
                                            end) of
                                                true -> xa_be_x64_lea_cse(R1, Ref, Lm, al_cons(Ins, Acc));
                                                false -> xa_be_x64_lea_cse(R1, Ref, nil, al_cons(Ins, Acc))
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

%% True for the condition codes `xa-be-x64-invert-cc` accepts (integer and overflow/sign flags; never parity).
xa_be_x64_invertible_cc_p(Cc) ->
    (is_list(Cc) andalso
        ((Cc =:= "e") orelse
            (Cc =:= "ne") orelse
            (Cc =:= "l") orelse
            (Cc =:= "ge") orelse
            (Cc =:= "le") orelse
            (Cc =:= "g") orelse
            (Cc =:= "b") orelse
            (Cc =:= "ae") orelse
            (Cc =:= "be") orelse
            (Cc =:= "a") orelse
            (Cc =:= "o") orelse
            (Cc =:= "no") orelse
            (Cc =:= "s") orelse
            (Cc =:= "ns"))).

%% True for straight-line ops a moved or duplicated loop test or return block may contain: anything but a label,
%% branch, call, return, pause, syscall, data or alignment directive.
xa_be_x64_rot_plain_op_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 9; AlCase_1 =:= 21; AlCase_1 =:= 46; AlCase_1 =:= 47; AlCase_1 =:= 48; AlCase_1 =:= 49; AlCase_1 =:= 50; AlCase_1 =:= 51; AlCase_1 =:= 191; AlCase_1 =:= 53; AlCase_1 =:= 59; AlCase_1 =:= 60; AlCase_1 =:= 75; AlCase_1 =:= 186 -> nil;
        _ -> true
    end.

%% Parse a loop-header test right after its label: 1..12 straight-line instructions, one `(5 cc E)` exit with an
%% invertible integer cc to a local label, then the body's local label `(0 B1)`. Returns
%% `(list rev-code cc E B1 rest)` (rest follows the `(0 B1)`), or nil.
xa_be_x64_rot_hdr(Xs, K, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (K > 12)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 5) andalso
                (K > 0) andalso
                al_truthy(xa_be_x64_invertible_cc_p(al_nth(1, Ins))) andalso
                al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(2, Ins))) andalso
                al_pairp(al_cdr(Xs)) andalso
                (al_car(al_car(al_cdr(Xs))) =:= 0) andalso
                al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, al_car(al_cdr(Xs))))) andalso
                (not (al_nth(1, al_car(al_cdr(Xs))) =:= al_nth(2, Ins)))) of
                true -> [Acc, al_nth(1, Ins), al_nth(2, Ins), al_nth(1, al_car(al_cdr(Xs))), al_cdr(al_cdr(Xs))];
                false -> case al_truthy(xa_be_x64_rot_plain_op_p(Op)) of
                    true -> xa_be_x64_rot_hdr(al_cdr(Xs), al_wrap((K + 1)), al_cons(Ins, Acc));
                    false -> nil
                end
            end
    end.

%% Scan the hot remainder `xs` (stopping at `cold-first`) for the LAST unconditional back edge `(7 h)`, counting
%% calls before it. Returns `(list idx calls-before)` for that jump, or nil when there is none.
xa_be_x64_rot_last_back(Xs, H, ColdFirst, I, Calls, Best) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse
        ((is_list(ColdFirst) andalso ColdFirst =/= []) andalso
            (al_car(al_car(Xs)) =:= al_car(ColdFirst)) andalso
            (al_car(Xs) =:= ColdFirst))) of
        true -> Best;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 7) andalso (al_nth(1, Ins) =:= H)) of
                true -> xa_be_x64_rot_last_back(al_cdr(Xs), H, ColdFirst, al_wrap((I + 1)), Calls, [I, Calls]);
                false -> case ((Op =:= 9) orelse (Op =:= 59)) of
                    true -> xa_be_x64_rot_last_back(al_cdr(Xs), H, ColdFirst, al_wrap((I + 1)), al_wrap((Calls + 1)), Best);
                    false -> xa_be_x64_rot_last_back(al_cdr(Xs), H, ColdFirst, al_wrap((I + 1)), Calls, Best)
                end
            end
    end.

%% Split `xs` after `n` elements, returning `(cons reversed-prefix suffix)`.
xa_be_x64_rot_split(Xs, N, Acc) ->
    case ((N =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> al_cons(Acc, Xs);
        false -> xa_be_x64_rot_split(al_cdr(Xs), al_wrap((N - 1)), al_cons(al_car(Xs), Acc))
    end.

%% True when the last emitted instruction `(car acc)` can fall through into what follows it.
xa_be_x64_rot_falls_p(Acc) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> true;
        false ->
            Op = al_car(al_car(Acc)),
            (not ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 21) orelse (Op =:= 60)))
    end.

%% Turn the reversed loop body `rev` into forward order, replacing every other latch `(7 h)` by the inverted test copy
%% `test; j!cc B1; jmp E` (`rtest` is the reversed test code), so no iteration pays a jump to the bottom test plus the
%% jump back.
xa_be_x64_rot_latches(Rev, H, Rtest, InvCc, B1, ELbl, Acc) ->
    case (Rev =:= nil orelse Rev =:= []) of
        true -> Acc;
        false -> case ((al_car(al_car(Rev)) =:= 7) andalso (al_nth(1, al_car(Rev)) =:= H)) of
            true -> xa_be_x64_rot_latches(
                al_cdr(Rev),
                H,
                Rtest,
                InvCc,
                B1,
                ELbl,
                xa_rev_prepend(Rtest, [[5, InvCc, B1] | al_cons([7, ELbl], Acc)])
            );
            false -> xa_be_x64_rot_latches(al_cdr(Rev), H, Rtest, InvCc, B1, ELbl, al_cons(al_car(Rev), Acc))
        end
    end.

%% Rotate aligned loops of the forward-peepholed IR (before liveness) so their exit test sits at the bottom:
%%   [P] (51) H: test; jcc E; B1: body; jmp H          ->  [P] [jmp H] (51) B1: body; H: test; j!cc B1; jmp E
%% Every CFG edge is kept (H's exit and fallthrough edges become the inverted jcc and the explicit jmp E; the old
%% fallthrough into H becomes jmp H), so the back-edge jmp disappears from every iteration and the 16-byte padding
%% now follows an unconditional jump instead of executing on loop entry. Other latches `jmp H` inside the body get
%% their own copy of a test of at most 6 instructions (`test; j!cc B1; jmp E`). Loops whose body (up to the last back
%% edge) contains a call are not rotated and lose their alignment padding, which only costs NOPs there. Only the hot
%% region (before `cold-first`) is searched for back edges. Returns `(cons ir referenced-label-map)`.
xa_be_x64_rotate_loops(Xs, Ref, ColdFirst, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(lists:reverse(Acc), Ref);
        false -> case ((al_car(al_car(Xs)) =:= 51) andalso
            al_pairp(al_cdr(Xs)) andalso
            (al_car(al_car(al_cdr(Xs))) =:= 0) andalso
            al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, al_car(al_cdr(Xs)))))) of
            true -> H = al_nth(1, al_car(al_cdr(Xs))),
            Hdr = xa_be_x64_rot_hdr(al_cdr(al_cdr(Xs)), 0, nil),
            ScanFrom = case (Hdr =:= nil orelse Hdr =:= []) of
                true -> al_cdr(al_cdr(Xs));
                false -> al_nth(4, Hdr)
            end,
            Lb = xa_be_x64_rot_last_back(ScanFrom, H, ColdFirst, 0, 0, nil),
            case ((not (Lb =:= nil orelse Lb =:= [])) andalso (al_nth(1, Lb) > 0)) of
                true -> xa_be_x64_rotate_loops(al_cdr(Xs), Ref, ColdFirst, Acc);
                false -> case ((Hdr =:= nil orelse Hdr =:= []) orelse (Lb =:= nil orelse Lb =:= [])) of
                    true -> xa_be_x64_rotate_loops(al_cdr(Xs), Ref, ColdFirst, al_cons(al_car(Xs), Acc));
                    false -> Cc = al_nth(1, Hdr),
                    ELbl = al_nth(2, Hdr),
                    B1 = al_nth(3, Hdr),
                    Sp = xa_be_x64_rot_split(al_nth(4, Hdr), al_nth(0, Lb), nil),
                    Tail = al_cdr(al_cdr(Sp)),
                    Acc1 = case al_truthy(xa_be_x64_rot_falls_p(Acc)) of
                        true -> al_cons([7, H], Acc);
                        false -> Acc
                    end,
                    Acc2 = [[0, B1] | al_cons([51], Acc1)],
                    Inv = xa_be_x64_invert_cc(Cc),
                    Body = case al_truthy(xa_be_x64_list_longer_p(al_nth(0, Hdr), 6)) of
                        true -> lists:reverse(al_car(Sp));
                        false -> xa_be_x64_rot_latches(al_car(Sp), H, al_nth(0, Hdr), Inv, B1, ELbl, nil)
                    end,
                    Moved = al_cons([0, H], xa_rev_prepend(al_nth(0, Hdr), [[5, Inv, B1] | al_cons([7, ELbl], Tail)])),
                    xa_be_x64_rotate_loops(xa_append_fast(Body, Moved), al_put(Ref, B1, true), ColdFirst, Acc2)
                end
            end;
            false -> xa_be_x64_rotate_loops(al_cdr(Xs), Ref, ColdFirst, al_cons(al_car(Xs), Acc))
        end
    end.

%% True when list `xs` has more than `n` elements (stops after n + 1).
xa_be_x64_list_longer_p(Xs, N) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (N =< 0) of
            true -> true;
            false -> xa_be_x64_list_longer_p(al_cdr(Xs), al_wrap((N - 1)))
        end
    end.

%% True when inverted loop body starting at `xs` reaches back-edge `(7 h)` within `k` ops without calls or indirect jumps.
% local
xa_be_x64_tight_b1_p(Xs, H, K) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (K =< 0)) of
        true -> nil;
        false -> case ((al_car(al_car(Xs)) =:= 7) andalso (al_nth(1, al_car(Xs)) =:= H)) of
            true -> true;
            false -> case al_truthy(begin
                Op = al_car(al_car(Xs)),
                ((Op =:= 9) orelse (Op =:= 59) orelse (Op =:= 60))
            end) of
                true -> nil;
                false -> xa_be_x64_tight_b1_p(al_cdr(Xs), H, al_wrap((K - 1)))
            end
        end
    end.

%% Replace each hot back-edge `jmp H` to a collected unaligned loop header by a copy of H's test that branches back
%% into the body: `H-test; j!cc B1; jmp E` (loop inversion by duplication), aligning tight `B1` bodies to 16 bytes.
xa_be_x64_dup_back_edges(Xs, Hdrs, Seen, ColdFirst, InCold, Acc, Ref) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(lists:reverse(Acc), Ref);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            Cold1 = case InCold of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((is_list(ColdFirst) andalso ColdFirst =/= []) andalso
                        (al_car(Ins) =:= al_car(ColdFirst)) andalso
                        (Ins =:= ColdFirst))
            end,
            case al_truthy(Cold1) of
                true -> al_cons(xa_rev_prepend(Acc, Xs), Ref);
                false -> case ((Op =:= 0) andalso maps:is_key(al_nth(1, Ins), Hdrs)) of
                    true -> Lbl = al_nth(1, Ins),
                    B1 = al_nth(3, maps:get(Lbl, Hdrs, nil)),
                    S0 = al_put(Seen, Lbl, true),
                    S1 = case (maps:is_key('no-align', S0) orelse (maps:get(B1, S0, nil) =:= true)) of
                        true -> S0;
                        false -> al_put(S0, B1, al_cons(b1, Lbl))
                    end,
                    xa_be_x64_dup_back_edges(al_cdr(Xs), Hdrs, S1, ColdFirst, Cold1, al_cons(Ins, Acc), Ref);
                    false -> case ((Op =:= 0) andalso
                        al_pairp(maps:get(al_nth(1, Ins), Seen, nil)) andalso
                        (al_car(maps:get(al_nth(1, Ins), Seen, nil)) =:= b1) andalso
                        (not ((is_list(Acc) andalso Acc =/= []) andalso
                            ((al_car(al_car(Acc)) =:= 51) orelse (al_car(al_car(Acc)) =:= 191)))) andalso
                        al_truthy(xa_be_x64_tight_b1_p(al_cdr(Xs), al_cdr(maps:get(al_nth(1, Ins), Seen, nil)), 64))) of
                        true -> xa_be_x64_dup_back_edges(al_cdr(Xs), Hdrs, Seen, ColdFirst, Cold1, [Ins | al_cons([51], Acc)], Ref);
                        false -> case ((Op =:= 7) andalso
                            (not al_truthy(Cold1)) andalso
                            (maps:get(al_nth(1, Ins), Seen, nil) =:= true)) of
                            true -> H = maps:get(al_nth(1, Ins), Hdrs, nil),
                            B1_1 = al_nth(3, H),
                            Acc1 = [[7, al_nth(2, H)] | al_cons([5, xa_be_x64_invert_cc(al_nth(1, H)), B1_1], xa_append_fast(al_nth(0, H), Acc))],
                            xa_be_x64_dup_back_edges(al_cdr(Xs), Hdrs, Seen, ColdFirst, Cold1, Acc1, al_put(Ref, B1_1, true));
                            false -> xa_be_x64_dup_back_edges(al_cdr(Xs), Hdrs, Seen, ColdFirst, Cold1, al_cons(Ins, Acc), Ref)
                        end
                    end
                end
            end
    end.

%% One walk collecting both halves of the layout pass's label survey: `label -> (list rev-code cc E B1)` for unaligned
%% loop-header candidates (a local label some `jmp` targets, per `jm`, whose block is a 1..6 instruction straight-line
%% test, one invertible `jcc E`, then the body label B1) and `label -> code` for every local label whose block is a
%% small return block (a local label followed by at most 4 straight-line instructions and `ret`, the `ret`
%% included). Headers stop at `cold-first` (rotation never moves cold code); return
%% blocks span the whole list and are collected for all local labels, not only the jmp-targeted ones, because header
%% duplication grows the jump-target set with the header exits and must not pay a second traversal to see them.
%% Back-edge duplication only rewrites `jmp H` edges, which `xa-be-x64-ret-body` already refuses, so no return block
%% it collected here changes and none appears. Returns `(hdrs . rets)`.
% local
% -spec xa_be_x64_hdr_ret_scan(any(), any(), integer(), any(), any(), any(), any()) -> any().
xa_be_x64_hdr_ret_scan(Xs, ColdFirst, PrevOp, InCold, Jm, Hdrs, Rets) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Hdrs, Rets);
        false ->
            Ins = al_car(Xs),
            Cold1 = case InCold of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((is_list(ColdFirst) andalso ColdFirst =/= []) andalso
                        (al_car(Ins) =:= al_car(ColdFirst)) andalso
                        (Ins =:= ColdFirst))
            end,
            case ((al_car(Ins) =:= 0) andalso al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, Ins)))) of
                true ->
                    Lbl = al_nth(1, Ins),
                    TgtP = maps:is_key(Lbl, Jm),
                    Hdr = case (al_truthy(Cold1) orelse (PrevOp =:= 51) orelse (not al_truthy(TgtP))) of
                        true -> nil;
                        false -> xa_be_x64_rot_hdr(al_cdr(Xs), 0, nil)
                    end,
                    Body = xa_be_x64_ret_body(al_cdr(Xs), 0, nil),
                    xa_be_x64_hdr_ret_scan(
                        al_cdr(Xs),
                        ColdFirst,
                        0,
                        Cold1,
                        Jm,
                        case ((not (Hdr =:= nil orelse Hdr =:= [])) andalso
                            (not al_truthy(xa_be_x64_list_longer_p(al_nth(0, Hdr), 6)))) of
                            true -> al_put(Hdrs, Lbl, [al_nth(0, Hdr), al_nth(1, Hdr), al_nth(2, Hdr), al_nth(3, Hdr)]);
                            false -> Hdrs
                        end,
                        case (Body =:= nil orelse Body =:= []) of
                            true -> Rets;
                            false -> al_put(Rets, Lbl, Body)
                        end
                    );
                false -> xa_be_x64_hdr_ret_scan(al_cdr(Xs), ColdFirst, al_car(Ins), Cold1, Jm, Hdrs, Rets)
            end
    end.

%% Keep only the surveyed return blocks whose label some `jmp` targets (per `jm`): the set xa-be-x64-dup-ret-jumps
%% may copy, so no edge is lost by duplicating a block that only ends a function path.
% local
xa_be_x64_rets_for_tgts(Ks, Rets, Jm, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            K = al_car(Ks),
            xa_be_x64_rets_for_tgts(
                al_cdr(Ks),
                Rets,
                Jm,
                case maps:is_key(K, Jm) of
                    true -> al_put(M, K, maps:get(K, Rets, nil));
                    false -> M
                end
            )
    end.

%% Return the forward code of a return block body (up to and including `ret`, at most 4 plain instructions), or nil.
xa_be_x64_ret_body(Xs, K, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (K > 4)) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= 21) of
            true -> lists:reverse(al_cons(al_car(Xs), Acc));
            false -> case al_truthy(xa_be_x64_rot_plain_op_p(al_car(al_car(Xs)))) of
                true -> xa_be_x64_ret_body(al_cdr(Xs), al_wrap((K + 1)), al_cons(al_car(Xs), Acc));
                false -> nil
            end
        end
    end.

%% Replace hot `jmp L` to a small return block by a copy of that block (saving the jump on every such exit).
xa_be_x64_dup_ret_jumps(Xs, Rets, ColdFirst, InCold, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Cold1 = case InCold of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((is_list(ColdFirst) andalso ColdFirst =/= []) andalso
                        (al_car(Ins) =:= al_car(ColdFirst)) andalso
                        (Ins =:= ColdFirst))
            end,
            case al_truthy(Cold1) of
                true -> xa_rev_prepend(Acc, Xs);
                false -> case ((al_car(Ins) =:= 7) andalso maps:is_key(al_nth(1, Ins), Rets)) of
                    true -> xa_be_x64_dup_ret_jumps(
                        al_cdr(Xs),
                        Rets,
                        ColdFirst,
                        Cold1,
                        xa_rev_prepend(maps:get(al_nth(1, Ins), Rets, nil), Acc)
                    );
                    false -> xa_be_x64_dup_ret_jumps(al_cdr(Xs), Rets, ColdFirst, Cold1, al_cons(Ins, Acc))
                end
            end
    end.

%% Collect local jump/address references for liveness label stripping. Global labels are never stripped.
xa_be_x64_collect_ref_lbls(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case Op of
                AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 15; AlCase_1 =:= 16 -> Lbl = al_nth(2, Ins),
                xa_be_x64_collect_ref_lbls(
                    al_cdr(Xs),
                    case al_truthy(xa_be_x64_peep_local_lbl_p(Lbl)) of
                        true -> al_put(M, Lbl, true);
                        false -> M
                    end
                );
                AlCase_2 when AlCase_2 =:= 7; AlCase_2 =:= 8; AlCase_2 =:= 17; AlCase_2 =:= 47 -> Lbl_1 = al_car(al_cdr(Ins)),
                xa_be_x64_collect_ref_lbls(
                    al_cdr(Xs),
                    case al_truthy(xa_be_x64_peep_local_lbl_p(Lbl_1)) of
                        true -> al_put(M, Lbl_1, true);
                        false -> M
                    end
                );
                _ -> xa_be_x64_collect_ref_lbls(al_cdr(Xs), M)
            end
    end.

%% Collect the labels targeted by an unconditional `(7 L)` into map `m`.
xa_be_x64_jmp_tgts(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> case (al_car(al_car(Xs)) =:= 7) of
            true -> xa_be_x64_jmp_tgts(al_cdr(Xs), al_put(M, al_nth(1, al_car(Xs)), true));
            false -> xa_be_x64_jmp_tgts(al_cdr(Xs), M)
        end
    end.

%% Add the exit label E of every collected header (`label -> (list rev-code cc E B1)`) to map `m`.
xa_be_x64_hdr_exits(Ks, Hdrs, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false -> xa_be_x64_hdr_exits(al_cdr(Ks), Hdrs, al_put(M, al_nth(2, maps:get(al_car(Ks), Hdrs, nil)), true))
    end.

%% Loop layout and exit cleanup between the forward passes and liveness: rotate aligned loops, invert small unaligned
%% loops by duplicating their test at each back edge, then copy small return blocks over the jumps that reach them.
%% `jm0` maps the `jmp` targets of `xs`. Returns `(cons ir referenced-label-map)`; the IR is the input list itself
%% (`eq`) when nothing applied.
xa_be_x64_loop_layout(Xs, Ref, ColdFirst, Has51P, Jm0) ->
    Rot = case al_truthy(Has51P) of
        true -> xa_be_x64_rotate_loops(Xs, Ref, ColdFirst, nil);
        false -> al_cons(Xs, Ref)
    end,
    Jm = case al_truthy(Has51P) of
        true -> xa_be_x64_jmp_tgts(al_car(Rot), #{});
        false -> Jm0
    end,
    Hr = case (al_len(Jm) =:= 0) of
        true -> al_cons(Jm, Jm);
        false -> xa_be_x64_hdr_ret_scan(al_car(Rot), ColdFirst, 0, nil, Jm, #{}, #{})
    end,
    Hdrs = al_car(Hr),
    Rets0 = al_cdr(Hr),
    NoHdr = (al_len(Hdrs) =:= 0),
    Dup = case al_truthy(NoHdr) of
        true -> Rot;
        false ->
            xa_be_x64_dup_back_edges(
                al_car(Rot),
                Hdrs,
                case ((is_list(Xs) andalso Xs =/= []) andalso
                    (al_car(al_car(Xs)) =:= 0) andalso
                    is_list(al_nth(1, al_car(Xs))) andalso
                    al_truthy(string_eq_at(al_nth(1, al_car(Xs)), 0, "rt_"))) of
                    true -> al_put(#{}, 'no-align', true);
                    false -> #{}
                end,
                ColdFirst,
                nil,
                nil,
                al_cdr(Rot)
            )
    end,
    Jm2 = case al_truthy(NoHdr) of
        true -> Jm;
        false -> xa_be_x64_hdr_exits(maps:keys(Hdrs), Hdrs, Jm)
    end,
    Rets = case (al_len(Jm2) =:= 0) of
        true -> Jm2;
        false -> xa_be_x64_rets_for_tgts(maps:keys(Rets0), Rets0, Jm2, #{})
    end,
    case (al_len(Rets) =:= 0) of
        true -> Dup;
        false -> al_cons(xa_be_x64_dup_ret_jumps(al_car(Dup), Rets, ColdFirst, nil, nil), al_cdr(Dup))
    end.

%% Bitmask of callee-saved GPRs (`rbx=3, r12..r15`) written by `ins`, or `61448` (all five) for unlisted ops.
%% Returning direct calls (op 9) preserve `saved-cs` in uncounted frames (`r12`/`r13` only enter `saved-cs` in NHR).
% local
xa_be_x64_fcs_write_cs_mask(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 3; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 9; AlCase_1 =:= 10; AlCase_1 =:= 13; AlCase_1 =:= 17; AlCase_1 =:= 18; AlCase_1 =:= 20; AlCase_1 =:= 21; AlCase_1 =:= 22; AlCase_1 =:= 28; AlCase_1 =:= 39; AlCase_1 =:= 41; AlCase_1 =:= 43; AlCase_1 =:= 45; AlCase_1 =:= 50; AlCase_1 =:= 51; AlCase_1 =:= 52; AlCase_1 =:= 63; AlCase_1 =:= 64; AlCase_1 =:= 65; AlCase_1 =:= 66; AlCase_1 =:= 238; AlCase_1 =:= 71; AlCase_1 =:= 75; AlCase_1 =:= 79; AlCase_1 =:= 81; AlCase_1 =:= 82; AlCase_1 =:= 83; AlCase_1 =:= 85; AlCase_1 =:= 86; AlCase_1 =:= 87; AlCase_1 =:= 88; AlCase_1 =:= 89; AlCase_1 =:= 90; AlCase_1 =:= 91; AlCase_1 =:= 92; AlCase_1 =:= 94; AlCase_1 =:= 95; AlCase_1 =:= 96; AlCase_1 =:= 97; AlCase_1 =:= 98; AlCase_1 =:= 99; AlCase_1 =:= 100; AlCase_1 =:= 101; AlCase_1 =:= 102; AlCase_1 =:= 105; AlCase_1 =:= 106; AlCase_1 =:= 107; AlCase_1 =:= 108; AlCase_1 =:= 109; AlCase_1 =:= 110; AlCase_1 =:= 111; AlCase_1 =:= 112; AlCase_1 =:= 113; AlCase_1 =:= 114; AlCase_1 =:= 115; AlCase_1 =:= 116; AlCase_1 =:= 117; AlCase_1 =:= 118; AlCase_1 =:= 119; AlCase_1 =:= 121; AlCase_1 =:= 122; AlCase_1 =:= 123; AlCase_1 =:= 124; AlCase_1 =:= 125; AlCase_1 =:= 126; AlCase_1 =:= 127; AlCase_1 =:= 128; AlCase_1 =:= 129; AlCase_1 =:= 130; AlCase_1 =:= 131; AlCase_1 =:= 133; AlCase_1 =:= 134; AlCase_1 =:= 136; AlCase_1 =:= 142; AlCase_1 =:= 144; AlCase_1 =:= 150; AlCase_1 =:= 151; AlCase_1 =:= 152; AlCase_1 =:= 153; AlCase_1 =:= 154; AlCase_1 =:= 155; AlCase_1 =:= 156; AlCase_1 =:= 157; AlCase_1 =:= 158; AlCase_1 =:= 159; AlCase_1 =:= 160; AlCase_1 =:= 161; AlCase_1 =:= 162; AlCase_1 =:= 164; AlCase_1 =:= 165; AlCase_1 =:= 166; AlCase_1 =:= 167; AlCase_1 =:= 168; AlCase_1 =:= 169; AlCase_1 =:= 170; AlCase_1 =:= 171; AlCase_1 =:= 172; AlCase_1 =:= 173; AlCase_1 =:= 174; AlCase_1 =:= 175; AlCase_1 =:= 176; AlCase_1 =:= 178; AlCase_1 =:= 179; AlCase_1 =:= 180; AlCase_1 =:= 181; AlCase_1 =:= 184; AlCase_1 =:= 185; AlCase_1 =:= 186; AlCase_1 =:= 188; AlCase_1 =:= 190; AlCase_1 =:= 191; AlCase_1 =:= 192; AlCase_1 =:= 248; AlCase_1 =:= 193; AlCase_1 =:= 194; AlCase_1 =:= 195; AlCase_1 =:= 196; AlCase_1 =:= 197; AlCase_1 =:= 198; AlCase_1 =:= 199; AlCase_1 =:= 200; AlCase_1 =:= 201; AlCase_1 =:= 202; AlCase_1 =:= 203; AlCase_1 =:= 204; AlCase_1 =:= 205; AlCase_1 =:= 206; AlCase_1 =:= 208; AlCase_1 =:= 209; AlCase_1 =:= 210; AlCase_1 =:= 211; AlCase_1 =:= 212; AlCase_1 =:= 213; AlCase_1 =:= 214; AlCase_1 =:= 215; AlCase_1 =:= 216; AlCase_1 =:= 217; AlCase_1 =:= 218; AlCase_1 =:= 219; AlCase_1 =:= 220; AlCase_1 =:= 221; AlCase_1 =:= 222; AlCase_1 =:= 223; AlCase_1 =:= 224; AlCase_1 =:= 225; AlCase_1 =:= 226 -> 0;
        AlCase_2 when AlCase_2 =:= 1; AlCase_2 =:= 2; AlCase_2 =:= 4; AlCase_2 =:= 11; AlCase_2 =:= 12; AlCase_2 =:= 14; AlCase_2 =:= 15; AlCase_2 =:= 16; AlCase_2 =:= 19; AlCase_2 =:= 23; AlCase_2 =:= 24; AlCase_2 =:= 25; AlCase_2 =:= 26; AlCase_2 =:= 27; AlCase_2 =:= 29; AlCase_2 =:= 30; AlCase_2 =:= 31; AlCase_2 =:= 32; AlCase_2 =:= 33; AlCase_2 =:= 34; AlCase_2 =:= 35; AlCase_2 =:= 36; AlCase_2 =:= 37; AlCase_2 =:= 38; AlCase_2 =:= 40; AlCase_2 =:= 42; AlCase_2 =:= 44; AlCase_2 =:= 56; AlCase_2 =:= 57; AlCase_2 =:= 58; AlCase_2 =:= 61; AlCase_2 =:= 62; AlCase_2 =:= 67; AlCase_2 =:= 69; AlCase_2 =:= 70; AlCase_2 =:= 77; AlCase_2 =:= 78; AlCase_2 =:= 80; AlCase_2 =:= 84; AlCase_2 =:= 93; AlCase_2 =:= 120; AlCase_2 =:= 132; AlCase_2 =:= 135; AlCase_2 =:= 137; AlCase_2 =:= 138; AlCase_2 =:= 207; AlCase_2 =:= 139; AlCase_2 =:= 141; AlCase_2 =:= 143; AlCase_2 =:= 148; AlCase_2 =:= 163; AlCase_2 =:= 177; AlCase_2 =:= 183; AlCase_2 =:= 187; AlCase_2 =:= 189; AlCase_2 =:= 245; AlCase_2 =:= 246; AlCase_2 =:= 247 -> R = al_nth(1, Ins),
        case ((R =:= 3) orelse (R =:= 12) orelse (R =:= 13) orelse (R =:= 14) orelse (R =:= 15)) of
            true -> al_wrap((1 bsl (R band 63)));
            false -> 0
        end;
        AlCase_3 when AlCase_3 =:= 76; AlCase_3 =:= 140; AlCase_3 =:= 145 -> R_1 = al_nth(2, Ins),
        case ((R_1 =:= 3) orelse (R_1 =:= 12) orelse (R_1 =:= 13) orelse (R_1 =:= 14) orelse (R_1 =:= 15)) of
            true -> al_wrap((1 bsl (R_1 band 63)));
            false -> 0
        end;
        AlCase_4 when AlCase_4 =:= 72; AlCase_4 =:= 73; AlCase_4 =:= 74 -> R_2 = al_nth(3, Ins),
        case ((R_2 =:= 3) orelse (R_2 =:= 12) orelse (R_2 =:= 13) orelse (R_2 =:= 14) orelse (R_2 =:= 15)) of
            true -> al_wrap((1 bsl (R_2 band 63)));
            false -> 0
        end;
        _ -> 61448
    end.

%% Skip leading entry labels and match canonical uncounted prologue; returns `(list rev-prefix saves tail)` or nil.
xa_be_x64_fcs_split_pro(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= 0) of
            true -> xa_be_x64_fcs_split_pro(al_cdr(Xs), al_cons(al_car(Xs), Acc));
            false -> case ((al_car(Xs) =:= [18, 5]) andalso
                al_pairp(al_cdr(Xs)) andalso
                (al_car(al_cdr(Xs)) =:= [1, 5, 4]) andalso
                al_pairp(al_cdr(al_cdr(Xs))) andalso
                al_pairp(al_car(al_cdr(al_cdr(Xs)))) andalso
                (al_car(al_car(al_cdr(al_cdr(Xs)))) =:= 20)) of
                true -> A1 = [al_car(al_cdr(al_cdr(Xs))) | [al_car(al_cdr(Xs)) | al_cons(al_car(Xs), Acc)]],
                R0 = al_cdr(al_cdr(al_cdr(Xs))),
                HasSub = ((is_list(R0) andalso R0 =/= []) andalso
                    al_pairp(al_car(R0)) andalso
                    (al_car(al_car(R0)) =:= 12) andalso
                    (al_nth(1, al_car(R0)) =:= 4)),
                A2 = case al_truthy(HasSub) of
                    true -> al_cons(al_car(R0), A1);
                    false -> A1
                end,
                R1 = case al_truthy(HasSub) of
                    true -> al_cdr(R0);
                    false -> R0
                end,
                xa_be_x64_fcs_match_saves(R1, #{}, nil, A2);
                false -> nil
            end
        end
    end.

%% Match consecutive callee-saved prologue stores `(3 5 off cs)` into `(list rev-prefix saves tail)`.
% local
xa_be_x64_fcs_match_saves(Xs, Seen, Saves, Acc) ->
    case ((is_list(Xs) andalso Xs =/= []) andalso
        al_pairp(al_car(Xs)) andalso
        (al_car(al_car(Xs)) =:= 3) andalso
        (al_nth(1, al_car(Xs)) =:= 5) andalso
        (al_nth(2, al_car(Xs)) < -8) andalso
        al_truthy(begin
            R = al_nth(3, al_car(Xs)),
            (((R =:= 3) orelse (R =:= 12) orelse (R =:= 13) orelse (R =:= 14) orelse (R =:= 15)) andalso
                (not maps:is_key(R, Seen)))
        end)) of
        true -> Off = al_nth(2, al_car(Xs)),
        R_1 = al_nth(3, al_car(Xs)),
        xa_be_x64_fcs_match_saves(
            al_cdr(Xs),
            al_put(Seen, R_1, true),
            al_cons(al_cons(Off, R_1), Saves),
            al_cons(al_car(Xs), Acc)
        );
        false -> case (Saves =:= nil orelse Saves =:= []) of
            true -> nil;
            false -> [Acc, lists:reverse(Saves), Xs]
        end
    end.

%% Walk consecutive entry `(3 5 off src)` spills, `(1 dst src)` moves, and unreferenced entry labels recording origins
%% and chronological `cs-ord` (so duplicate coalescing always keeps the earliest-defined callee-saved register).
% local
xa_be_x64_fcs_scan_entry(Xs, RefLbls, SavedCs, SavedOffs, SafeMin, ValM, SlotM, CsM, CsOrd, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [Acc, SlotM, CsM, Xs, lists:reverse(CsOrd)];
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 0) andalso (not maps:is_key(al_nth(1, Ins), RefLbls))) of
                true -> xa_be_x64_fcs_scan_entry(
                    al_cdr(Xs),
                    RefLbls,
                    SavedCs,
                    SavedOffs,
                    SafeMin,
                    ValM,
                    SlotM,
                    CsM,
                    CsOrd,
                    al_cons(Ins, Acc)
                );
                false -> case ((Op =:= 3) andalso
                    (al_nth(1, Ins) =:= 5) andalso
                    (al_nth(2, Ins) < -8) andalso
                    (al_nth(2, Ins) >= SafeMin) andalso
                    (not maps:is_key(al_nth(2, Ins), SavedOffs)) andalso
                    (not (al_nth(3, Ins) =:= 4)) andalso
                    (not (al_nth(3, Ins) =:= 5))) of
                    true -> Off = al_nth(2, Ins),
                    Src = al_nth(3, Ins),
                    Orig = case maps:is_key(Src, ValM) of
                        true -> maps:get(Src, ValM, nil);
                        false -> Src
                    end,
                    Sm1 = al_put(SlotM, Off, case maps:is_key(Off, SlotM) of
    true -> -1;
    false -> Orig
end),
                    xa_be_x64_fcs_scan_entry(
                        al_cdr(Xs),
                        RefLbls,
                        SavedCs,
                        SavedOffs,
                        SafeMin,
                        ValM,
                        Sm1,
                        CsM,
                        CsOrd,
                        al_cons(Ins, Acc)
                    );
                    false -> case ((Op =:= 1) andalso
                        (not (al_nth(1, Ins) =:= 4)) andalso
                        (not (al_nth(1, Ins) =:= 5)) andalso
                        (not (al_nth(2, Ins) =:= 4)) andalso
                        (not (al_nth(2, Ins) =:= 5))) of
                        true -> Dst = al_nth(1, Ins),
                        Src_1 = al_nth(2, Ins),
                        Orig_1 = case maps:is_key(Src_1, ValM) of
                            true -> maps:get(Src_1, ValM, nil);
                            false -> Src_1
                        end,
                        Vm1 = al_put(ValM, Dst, Orig_1),
                        IsCs = maps:is_key(Dst, SavedCs),
                        Cm1 = case al_truthy(IsCs) of
                            true ->
                                al_put(CsM, Dst, case maps:is_key(Dst, CsM) of
    true -> -1;
    false -> Orig_1
end);
                            false -> CsM
                        end,
                        Co1 = case (al_truthy(IsCs) andalso (not maps:is_key(Dst, CsM))) of
                            true -> al_cons(Dst, CsOrd);
                            false -> CsOrd
                        end,
                        xa_be_x64_fcs_scan_entry(
                            al_cdr(Xs),
                            RefLbls,
                            SavedCs,
                            SavedOffs,
                            SafeMin,
                            Vm1,
                            SlotM,
                            Cm1,
                            Co1,
                            al_cons(Ins, Acc)
                        );
                        false -> [Acc, SlotM, CsM, Xs, lists:reverse(CsOrd)]
                    end
                end
            end
    end.

%% Build initial `off -> cs` candidate map from entry spills and callee-saved moves sharing an entry origin.
% local
xa_be_x64_fcs_build_cands(Offs, SlotM, CsKs, CsM, Acc) ->
    case (Offs =:= nil orelse Offs =:= []) of
        true -> Acc;
        false ->
            Off = al_car(Offs),
            Orig = maps:get(Off, SlotM, nil),
            Hit = case (Orig < 0) of
                true -> -1;
                false -> xa_be_x64_fcs_find_cs(CsKs, CsM, Orig)
            end,
            xa_be_x64_fcs_build_cands(
                al_cdr(Offs),
                SlotM,
                CsKs,
                CsM,
                case (Hit >= 0) of
                    true -> al_put(Acc, Off, Hit);
                    false -> Acc
                end
            )
    end.

%% Find a callee-saved register in `cs-ks` whose entry origin equals `orig`, or -1.
% local
xa_be_x64_fcs_find_cs(Ks, CsM, Orig) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> -1;
        false -> case (maps:get(al_car(Ks), CsM, nil) =:= Orig) of
            true -> al_car(Ks);
            false -> xa_be_x64_fcs_find_cs(al_cdr(Ks), CsM, Orig)
        end
    end.

%% Match an epilogue restore suffix (0..6 restores matching `save-m` followed by `mov rsp,rbp; pop rbp; ret`).
% local
xa_be_x64_fcs_epi_tail(Xs, SaveM, N) ->
    case (N > 6) of
        true -> nil;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            (al_car(Xs) =:= [1, 4, 5]) andalso
            al_pairp(al_cdr(Xs)) andalso
            (al_car(al_cdr(Xs)) =:= [19, 5]) andalso
            al_pairp(al_cdr(al_cdr(Xs))) andalso
            (al_car(al_cdr(al_cdr(Xs))) =:= [21])) of
            true -> al_cdr(al_cdr(al_cdr(Xs)));
            false -> case ((is_list(Xs) andalso Xs =/= []) andalso
                (al_car(al_car(Xs)) =:= 2) andalso
                (al_nth(2, al_car(Xs)) =:= 5) andalso
                al_truthy(begin
                    R = al_nth(1, al_car(Xs)),
                    Off = al_nth(3, al_car(Xs)),
                    (maps:is_key(R, SaveM) andalso (maps:get(R, SaveM, nil) =:= Off))
                end)) of
                true -> xa_be_x64_fcs_epi_tail(al_cdr(Xs), SaveM, al_wrap((N + 1)));
                false -> nil
            end
        end
    end.

%% Drop every `off -> cs` entry in `cands` whose slot overlaps `[d, d+sz)` or whose register bit is in `wmask`.
% local
xa_be_x64_fcs_prune(Ks, Cands, D, Sz, Wmask, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Off = al_car(Ks),
            Cs = maps:get(Off, Cands, nil),
            SlotHit = ((not (D =:= nil orelse D =:= [])) andalso
                (al_wrap((D + Sz)) > Off) andalso
                (D < al_wrap((Off + 8)))),
            RegHit = (not ((Wmask band al_wrap((1 bsl (Cs band 63)))) =:= 0)),
            xa_be_x64_fcs_prune(
                al_cdr(Ks),
                Cands,
                D,
                Sz,
                Wmask,
                case (al_truthy(SlotHit) orelse al_truthy(RegHit)) of
                    true -> Acc;
                    false -> al_put(Acc, Off, Cs)
                end
            )
    end.

%% Validate `cands` over the entire post-entry body, dropping any candidate whose slot or callee-saved reg is written.
% local
xa_be_x64_fcs_validate(Xs, Cands, SaveM) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (al_len(Cands) =:= 0)) of
        true -> Cands;
        false -> case (not al_null(xa_be_x64_fcs_epi_tail(Xs, SaveM, 0))) of
            true -> xa_be_x64_fcs_validate(xa_be_x64_fcs_epi_tail(Xs, SaveM, 0), Cands, SaveM);
            false -> Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 14) andalso (al_nth(2, Ins) =:= 5)) of
                true -> #{};
                false -> case ((Op =:= 148) andalso ((al_nth(2, Ins) =:= 5) orelse (al_nth(3, Ins) =:= 5))) of
                    true -> #{};
                    false -> case (((Op =:= 41) orelse
                            (Op =:= 43) orelse
                            (Op =:= 45) orelse
                            (Op =:= 188) orelse
                            (Op =:= 190) orelse
                            (Op =:= 211) orelse
                            (Op =:= 248)) andalso
                        ((al_nth(1, Ins) =:= 5) orelse (al_nth(2, Ins) =:= 5))) of
                        true -> #{};
                        false -> StBp = case al_truthy(case Op of
                            AlCase_1 when AlCase_1 =:= 3; AlCase_1 =:= 39; AlCase_1 =:= 136; AlCase_1 =:= 144; AlCase_1 =:= 142; AlCase_1 =:= 72; AlCase_1 =:= 73; AlCase_1 =:= 74; AlCase_1 =:= 96; AlCase_1 =:= 98; AlCase_1 =:= 115; AlCase_1 =:= 151; AlCase_1 =:= 107; AlCase_1 =:= 122; AlCase_1 =:= 128 -> true;
                            _ -> nil
                        end) of
                            true ->
                                (al_nth(1, Ins) =:= 5);
                            false -> nil
                        end,
                        D = case al_truthy(StBp) of
                            true -> al_nth(2, Ins);
                            false -> nil
                        end,
                        Sz = case (not al_truthy(StBp)) of
                            true -> 0;
                            false -> case ((Op =:= 107) orelse (Op =:= 122) orelse (Op =:= 128)) of
                                true -> 32;
                                false -> case ((Op =:= 98) orelse (Op =:= 151)) of
                                    true -> 16;
                                    false -> 8
                                end
                            end
                        end,
                        Wm = xa_be_x64_fcs_write_cs_mask(Ins),
                        C1 = case (al_truthy(StBp) orelse (not (Wm =:= 0))) of
                            true -> xa_be_x64_fcs_prune(maps:keys(Cands), Cands, D, Sz, Wm, #{});
                            false -> Cands
                        end,
                        xa_be_x64_fcs_validate(al_cdr(Xs), C1, SaveM)
                    end
                end
            end
        end
    end.

%% Rewrite `(2 dst 5 off)` reloads in `xs` to `(1 dst cs)` for each proven invariant `off -> cs` in `cands`.
% local
xa_be_x64_fcs_rewrite(Xs, Cands, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            case ((al_car(Ins) =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso maps:is_key(al_nth(3, Ins), Cands)) of
                true ->
                    xa_be_x64_fcs_rewrite(
                        al_cdr(Xs),
                        Cands,
                        al_cons([1, al_nth(1, Ins), maps:get(al_nth(3, Ins), Cands, nil)], Acc)
                    );
                false -> xa_be_x64_fcs_rewrite(al_cdr(Xs), Cands, al_cons(Ins, Acc))
            end
    end.

%% Build maps `saved-cs` (`cs -> off`) and `saved-offs` (`off -> t`) from prologue `saves`.
xa_be_x64_fcs_save_maps(Saves, Csm, Offm) ->
    case (Saves =:= nil orelse Saves =:= []) of
        true -> al_cons(Csm, Offm);
        false ->
            xa_be_x64_fcs_save_maps(
                al_cdr(Saves),
                al_put(Csm, al_cdr(al_car(Saves)), al_car(al_car(Saves))),
                al_put(Offm, al_car(al_car(Saves)), true)
            )
    end.

%% Build `cs1 -> cs2` duplicate map for pairs of invariant entry callee-saved registers sharing the same origin.
% local
xa_be_x64_fcs_build_dup_cs(Ks, CsM, Seen, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Cs = al_car(Ks),
            Orig = maps:get(Cs, CsM, nil),
            case (Orig < 0) of
                true -> xa_be_x64_fcs_build_dup_cs(al_cdr(Ks), CsM, Seen, Acc);
                false -> case maps:is_key(Orig, Seen) of
                    true -> xa_be_x64_fcs_build_dup_cs(al_cdr(Ks), CsM, Seen, al_put(Acc, Cs, maps:get(Orig, Seen, nil)));
                    false -> xa_be_x64_fcs_build_dup_cs(al_cdr(Ks), CsM, al_put(Seen, Orig, Cs), Acc)
                end
            end
    end.

%% Substitute every register occurrence of key `cs1` -> `cs2` in `dup-m` across straight-line/body instruction `ins`.
% local
xa_be_x64_fcs_subst_reg(R, DupM) ->
    case (is_number(R) andalso maps:is_key(R, DupM)) of
        true -> maps:get(R, DupM, nil);
        false -> R
    end.

%% Substitute register operands of `ins` using `dup-m` (returns `(cons ok new-ins)`; `ok=nil` on unmodeled op).
%% Passthrough ops (`0 5 6 7 8 9 20 21 50 51 52 75 150 186 191`) have zero callee-saved GPR operands per xa_ir_asm_enc;
%% `18` (`push r`) and `19` (`pop r`) intentionally bail out via `else`.
% local
xa_be_x64_fcs_subst_ins(Ins, DupM) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 9; AlCase_1 =:= 20; AlCase_1 =:= 21; AlCase_1 =:= 50; AlCase_1 =:= 51; AlCase_1 =:= 52; AlCase_1 =:= 75; AlCase_1 =:= 150; AlCase_1 =:= 186; AlCase_1 =:= 191 -> al_cons(true, Ins);
        AlCase_2 when AlCase_2 =:= 1; AlCase_2 =:= 22; AlCase_2 =:= 23; AlCase_2 =:= 24; AlCase_2 =:= 25; AlCase_2 =:= 26; AlCase_2 =:= 27; AlCase_2 =:= 28; AlCase_2 =:= 29; AlCase_2 =:= 30; AlCase_2 =:= 37; AlCase_2 =:= 56; AlCase_2 =:= 69; AlCase_2 =:= 78; AlCase_2 =:= 139; AlCase_2 =:= 189; AlCase_2 =:= 163 -> [true | [Op, xa_be_x64_fcs_subst_reg(al_nth(1, Ins), DupM), xa_be_x64_fcs_subst_reg(al_nth(2, Ins), DupM)]];
        AlCase_3 when AlCase_3 =:= 2; AlCase_3 =:= 14; AlCase_3 =:= 38; AlCase_3 =:= 135; AlCase_3 =:= 143; AlCase_3 =:= 245 -> [true | [
    Op,
    xa_be_x64_fcs_subst_reg(al_nth(1, Ins), DupM),
    xa_be_x64_fcs_subst_reg(al_nth(2, Ins), DupM),
    al_nth(3, Ins)
]];
        AlCase_4 when AlCase_4 =:= 3; AlCase_4 =:= 39; AlCase_4 =:= 136; AlCase_4 =:= 144; AlCase_4 =:= 72; AlCase_4 =:= 73; AlCase_4 =:= 74 -> [true | [
    Op,
    xa_be_x64_fcs_subst_reg(al_nth(1, Ins), DupM),
    al_nth(2, Ins),
    xa_be_x64_fcs_subst_reg(al_nth(3, Ins), DupM)
]];
        AlCase_5 when AlCase_5 =:= 4; AlCase_5 =:= 10; AlCase_5 =:= 11; AlCase_5 =:= 12; AlCase_5 =:= 13; AlCase_5 =:= 31; AlCase_5 =:= 32; AlCase_5 =:= 33; AlCase_5 =:= 34; AlCase_5 =:= 35; AlCase_5 =:= 36; AlCase_5 =:= 137; AlCase_5 =:= 183 -> [true | [Op, xa_be_x64_fcs_subst_reg(al_nth(1, Ins), DupM), al_nth(2, Ins)]];
        AlCase_6 when AlCase_6 =:= 57; AlCase_6 =:= 58; AlCase_6 =:= 61; AlCase_6 =:= 62; AlCase_6 =:= 63; AlCase_6 =:= 64; AlCase_6 =:= 65; AlCase_6 =:= 66; AlCase_6 =:= 238; AlCase_6 =:= 67; AlCase_6 =:= 138; AlCase_6 =:= 207; AlCase_6 =:= 141 -> [true | [Op, xa_be_x64_fcs_subst_reg(al_nth(1, Ins), DupM)]];
        142 -> [true | [Op, xa_be_x64_fcs_subst_reg(al_nth(1, Ins), DupM), al_nth(2, Ins), al_nth(3, Ins)]];
        AlCase_7 when AlCase_7 =:= 15; AlCase_7 =:= 16; AlCase_7 =:= 70 -> [true | [Op, xa_be_x64_fcs_subst_reg(al_nth(1, Ins), DupM), al_nth(2, Ins)]];
        AlCase_8 when AlCase_8 =:= 17; AlCase_8 =:= 71 -> [true | [Op, al_nth(1, Ins), xa_be_x64_fcs_subst_reg(al_nth(2, Ins), DupM)]];
        AlCase_9 when AlCase_9 =:= 40; AlCase_9 =:= 42; AlCase_9 =:= 44; AlCase_9 =:= 120; AlCase_9 =:= 187; AlCase_9 =:= 41; AlCase_9 =:= 43; AlCase_9 =:= 45; AlCase_9 =:= 188; AlCase_9 =:= 246; AlCase_9 =:= 247; AlCase_9 =:= 248 -> A1 = xa_be_x64_fcs_subst_reg(al_nth(1, Ins), DupM),
        A2 = xa_be_x64_fcs_subst_reg(al_nth(2, Ins), DupM),
        A3 = xa_be_x64_fcs_subst_reg(al_nth(3, Ins), DupM),
        al_cons(true, case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(Ins))))) of
    true -> [Op, A1, A2, A3, al_nth(4, Ins)];
    false -> [Op, A1, A2, A3]
end);
        AlCase_10 when AlCase_10 =:= 148; AlCase_10 =:= 190 -> [true | [
    Op,
    xa_be_x64_fcs_subst_reg(al_nth(1, Ins), DupM),
    xa_be_x64_fcs_subst_reg(al_nth(2, Ins), DupM),
    xa_be_x64_fcs_subst_reg(al_nth(3, Ins), DupM),
    al_nth(4, Ins),
    al_nth(5, Ins)
]];
        AlCase_11 when AlCase_11 =:= 76; AlCase_11 =:= 145 -> [true | [
    Op,
    al_nth(1, Ins),
    xa_be_x64_fcs_subst_reg(al_nth(2, Ins), DupM),
    xa_be_x64_fcs_subst_reg(al_nth(3, Ins), DupM)
]];
        77 -> [true | [
    Op,
    xa_be_x64_fcs_subst_reg(al_nth(1, Ins), DupM),
    xa_be_x64_fcs_subst_reg(al_nth(2, Ins), DupM),
    al_nth(3, Ins)
]];
        140 -> [true | [Op, al_nth(1, Ins), xa_be_x64_fcs_subst_reg(al_nth(2, Ins), DupM)]];
        _ -> al_cons(nil, Ins)
    end.

%% Prune any `cs1 -> cs2` pair from `dup-m` where either `cs1` or `cs2` is written in `xs` (outside epilogues).
% local
xa_be_x64_fcs_val_dup(Xs, DupM, SaveM) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (al_len(DupM) =:= 0)) of
        true -> DupM;
        false -> case (not al_null(xa_be_x64_fcs_epi_tail(Xs, SaveM, 0))) of
            true -> xa_be_x64_fcs_val_dup(xa_be_x64_fcs_epi_tail(Xs, SaveM, 0), DupM, SaveM);
            false -> Ins = al_car(Xs),
            Wm = xa_be_x64_fcs_write_cs_mask(Ins),
            D1 = case (Wm =:= 0) of
                true -> DupM;
                false -> xa_be_x64_fcs_prune_dup(maps:keys(DupM), DupM, Wm, #{})
            end,
            xa_be_x64_fcs_val_dup(al_cdr(Xs), D1, SaveM)
        end
    end.

%% Filter `dup-m` dropping any `cs1 -> cs2` where either `cs1` or `cs2` appears in `wmask`.
% local
xa_be_x64_fcs_prune_dup(Ks, DupM, Wmask, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            C1 = al_car(Ks),
            C2 = maps:get(C1, DupM, nil),
            xa_be_x64_fcs_prune_dup(
                al_cdr(Ks),
                DupM,
                Wmask,
                case (((Wmask band al_wrap((1 bsl (C1 band 63)))) =:= 0) andalso
                    ((Wmask band al_wrap((1 bsl (C2 band 63)))) =:= 0)) of
                    true -> al_put(Acc, C1, C2);
                    false -> Acc
                end
            )
    end.

%% Rewrite body `xs` substituting `dup-m` (leaving epilogues intact); returns rewritten list or nil on unmodeled op.
% local
xa_be_x64_fcs_rewrite_dup(Xs, DupM, SaveM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (not al_null(xa_be_x64_fcs_epi_tail(Xs, SaveM, 0))) of
            true -> Et = xa_be_x64_fcs_epi_tail(Xs, SaveM, 0),
            xa_be_x64_fcs_rewrite_dup(Et, DupM, SaveM, xa_be_x64_fcs_push_until(Xs, Et, Acc));
            false -> Sr = xa_be_x64_fcs_subst_ins(al_car(Xs), DupM),
            case al_null(al_car(Sr)) of
                true -> nil;
                false -> xa_be_x64_fcs_rewrite_dup(al_cdr(Xs), DupM, SaveM, al_cons(al_cdr(Sr), Acc))
            end
        end
    end.

%% Push elements of `xs` onto `acc` until `eq` to `stop`.
% local
xa_be_x64_fcs_push_until(Xs, Stop, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Xs =:= Stop)) of
        true -> Acc;
        false -> xa_be_x64_fcs_push_until(al_cdr(Xs), Stop, al_cons(al_car(Xs), Acc))
    end.

%% Drop entry `(1 cs1 src)` moves in reversed post-prologue `rev-ent` for eliminated duplicate regs in `dup-m`,
%% and substitute `cs1 -> cs2` in any remaining entry move/spill reading `cs1`.
% local
xa_be_x64_fcs_drop_dup_entry(RevEnt, DupM, Acc) ->
    case (RevEnt =:= nil orelse RevEnt =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(RevEnt),
            Op = al_car(Ins),
            case ((Op =:= 1) andalso maps:is_key(al_nth(1, Ins), DupM)) of
                true -> xa_be_x64_fcs_drop_dup_entry(al_cdr(RevEnt), DupM, Acc);
                false -> case (Op =:= 1) of
                    true -> xa_be_x64_fcs_drop_dup_entry(
                        al_cdr(RevEnt),
                        DupM,
                        al_cons([1, al_nth(1, Ins), xa_be_x64_fcs_subst_reg(al_nth(2, Ins), DupM)], Acc)
                    );
                    false -> case (Op =:= 3) of
                        true -> xa_be_x64_fcs_drop_dup_entry(
                            al_cdr(RevEnt),
                            DupM,
                            al_cons([3, al_nth(1, Ins), al_nth(2, Ins), xa_be_x64_fcs_subst_reg(al_nth(3, Ins), DupM)], Acc)
                        );
                        false -> xa_be_x64_fcs_drop_dup_entry(al_cdr(RevEnt), DupM, al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% Forward function-invariant entry spill slots `[rbp+off]` to callee-saved registers holding the same entry value,
%% and coalesce duplicate invariant entry callee-saved registers (`cs1 -> cs2`) so `trim-framed-cs` can drop `cs1`.
%% Runs only on uncounted framed functions (`counted-p == nil` strictly implies `n-tot == 0`, zero GC-rooted slots per
%% `xa-be-x64-build-frame-opts`) without `l.fp.get`, before forward peephole copy propagation.
xa_be_x64_fwd_const_slots(IrList, RefLbls, Fr, SafeSlotMin, HasFpGetP) ->
    case ((IrList =:= nil orelse IrList =:= []) orelse
        al_truthy(HasFpGetP) orelse
        al_truthy(xa_be_x64_fr_counted_p(Fr)) orelse
        (not (xa_be_x64_fr_n_tot(Fr) =:= 0)) orelse
        al_truthy(xa_be_x64_fr_frameless_p(Fr))) of
        true -> IrList;
        false ->
            Sp = xa_be_x64_fcs_split_pro(IrList, nil),
            case (Sp =:= nil orelse Sp =:= []) of
                true -> IrList;
                false ->
                    Sms = xa_be_x64_fcs_save_maps(al_nth(1, Sp), #{}, #{}),
                    Er = xa_be_x64_fcs_scan_entry(
                        al_nth(2, Sp),
                        RefLbls,
                        al_car(Sms),
                        al_cdr(Sms),
                        SafeSlotMin,
                        #{},
                        #{},
                        #{},
                        nil,
                        nil
                    ),
                    CsOrd = al_nth(4, Er),
                    C0 = xa_be_x64_fcs_build_cands(maps:keys(al_nth(1, Er)), al_nth(1, Er), CsOrd, al_nth(2, Er), #{}),
                    C1 = case (al_len(C0) =:= 0) of
                        true -> C0;
                        false -> xa_be_x64_fcs_validate(al_nth(3, Er), C0, al_car(Sms))
                    end,
                    B1 = case (al_len(C1) =:= 0) of
                        true -> al_nth(3, Er);
                        false -> xa_be_x64_fcs_rewrite(al_nth(3, Er), C1, nil)
                    end,
                    D0 = xa_be_x64_fcs_build_dup_cs(CsOrd, al_nth(2, Er), #{}, #{}),
                    D1 = case (al_len(D0) =:= 0) of
                        true -> D0;
                        false -> xa_be_x64_fcs_val_dup(B1, D0, al_car(Sms))
                    end,
                    B2 = case (al_len(D1) =:= 0) of
                        true -> nil;
                        false -> xa_be_x64_fcs_rewrite_dup(B1, D1, al_car(Sms), nil)
                    end,
                    case (not (B2 =:= nil orelse B2 =:= [])) of
                        true -> xa_rev_prepend(
                            al_nth(0, Sp),
                            xa_append_fast(xa_be_x64_fcs_drop_dup_entry(al_nth(0, Er), D1, nil), B2)
                        );
                        false -> case (al_len(C1) > 0) of
                            true -> xa_rev_prepend(al_nth(0, Sp), xa_rev_prepend(al_nth(0, Er), B1));
                            false -> IrList
                        end
                    end
            end
    end.

%% True when `(0 lbl)` is followed within `fuel` call-free instructions by a backward branch to `lbl` (tight inner loop).
% -spec xa_be_x64_pp_tight_loop_p(any(), any(), integer()) -> any().
xa_be_x64_pp_tight_loop_p(Lbl, Xs, Fuel) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 5) orelse (Op =:= 6)) andalso (al_nth(2, Ins) =:= Lbl)) of
                true -> true;
                false -> case (((Op =:= 7) orelse (Op =:= 8)) andalso (al_nth(1, Ins) =:= Lbl)) of
                    true -> true;
                    false -> case ((Op =:= 9) orelse (Op =:= 21) orelse (Op =:= 59) orelse (Op =:= 60)) of
                        true -> nil;
                        false -> xa_be_x64_pp_tight_loop_p(Lbl, al_cdr(Xs), al_wrap((Fuel - 1)))
                    end
                end
            end
    end.

%% Bit contribution of a GPR read of `r` for CRF `cs -> r11` analysis: bit 0 = reads `cs`, bit 3 = reads `r11`.
% local
xa_be_x64_crf_rd(R, Cs) ->
    case (R =:= Cs) of
        true -> 1;
        false -> case (R =:= 11) of
            true -> 8;
            false -> 0
        end
    end.

%% Bit contribution of an unconditional 64-bit write of `r` (write + kill): bits 1..2 for `cs`, bits 4..5 for `r11`.
% local
xa_be_x64_crf_wk(R, Cs) ->
    case (R =:= Cs) of
        true -> 6;
        false -> case (R =:= 11) of
            true -> 48;
            false -> 0
        end
    end.

%% Bit contribution of a partial or conditional write of `r` (write, no kill): bit 1 for `cs`, bit 4 for `r11`.
% local
xa_be_x64_crf_wr(R, Cs) ->
    case (R =:= Cs) of
        true -> 2;
        false -> case (R =:= 11) of
            true -> 16;
            false -> 0
        end
    end.

%% Classify `ins` with respect to `(cs, r11)` for CRF demotion: bits 0..2 = read/write/kill `cs`,
%% bits 3..5 = read/write/kill `r11`, bit 6 = returning call, or `-1` on any unmodeled or disallowed op.
% local
xa_be_x64_crf_rw11(Ins, Cs, SaveOff) ->
    Op = al_car(Ins),
    case ((Op =:= 3) andalso
        (al_nth(1, Ins) =:= 5) andalso
        (al_nth(2, Ins) =:= SaveOff) andalso
        (al_nth(3, Ins) =:= Cs)) of
        true -> 0;
        false -> case ((Op =:= 2) andalso
            (al_nth(1, Ins) =:= Cs) andalso
            (al_nth(2, Ins) =:= 5) andalso
            (al_nth(3, Ins) =:= SaveOff)) of
            true -> 0;
            false -> case ((Ins =:= [18, 5]) orelse (Ins =:= [19, 5]) orelse (Op =:= 20)) of
                true -> 0;
                false -> case Op of
                    AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 21; AlCase_1 =:= 50; AlCase_1 =:= 51; AlCase_1 =:= 52; AlCase_1 =:= 75; AlCase_1 =:= 186; AlCase_1 =:= 191 -> 0;
                    9 -> Tgt = al_nth(1, Ins),
                    case al_truthy(xa_be_x64_noreturn_rt_p(Tgt)) of
                        true -> 0;
                        false -> case ((Tgt =:= "rt_tail_guard") orelse (Tgt =:= "rt_tail_guard_chk")) of
                            true -> -1;
                            false -> 112
                        end
                    end;
                    AlCase_2 when AlCase_2 =:= 27; AlCase_2 =:= 163 -> D = al_nth(1, Ins),
                    S = al_nth(2, Ins),
                    case (D =:= S) of
                        true -> xa_be_x64_crf_wk(D, Cs);
                        false -> (xa_be_x64_crf_wk(D, Cs) bor (xa_be_x64_crf_rd(D, Cs) bor xa_be_x64_crf_rd(S, Cs)))
                    end;
                    AlCase_3 when AlCase_3 =:= 4; AlCase_3 =:= 15; AlCase_3 =:= 16 -> xa_be_x64_crf_wk(al_nth(1, Ins), Cs);
                    AlCase_4 when AlCase_4 =:= 1; AlCase_4 =:= 2; AlCase_4 =:= 14; AlCase_4 =:= 38; AlCase_4 =:= 56; AlCase_4 =:= 69; AlCase_4 =:= 77; AlCase_4 =:= 135; AlCase_4 =:= 143; AlCase_4 =:= 245; AlCase_4 =:= 189 -> (xa_be_x64_crf_wk(al_nth(1, Ins), Cs) bor xa_be_x64_crf_rd(al_nth(2, Ins), Cs));
                    AlCase_5 when AlCase_5 =:= 78; AlCase_5 =:= 139 -> (xa_be_x64_crf_wr(al_nth(1, Ins), Cs) bor (xa_be_x64_crf_rd(al_nth(1, Ins), Cs) bor xa_be_x64_crf_rd(al_nth(2, Ins), Cs)));
                    AlCase_6 when AlCase_6 =:= 40; AlCase_6 =:= 42; AlCase_6 =:= 44; AlCase_6 =:= 120; AlCase_6 =:= 148; AlCase_6 =:= 187; AlCase_6 =:= 246; AlCase_6 =:= 247 -> (xa_be_x64_crf_wk(al_nth(1, Ins), Cs) bor (xa_be_x64_crf_rd(al_nth(2, Ins), Cs) bor xa_be_x64_crf_rd(al_nth(3, Ins), Cs)));
                    AlCase_7 when AlCase_7 =:= 23; AlCase_7 =:= 24; AlCase_7 =:= 25; AlCase_7 =:= 26; AlCase_7 =:= 29; AlCase_7 =:= 30; AlCase_7 =:= 37 -> (xa_be_x64_crf_wk(al_nth(1, Ins), Cs) bor (xa_be_x64_crf_rd(al_nth(1, Ins), Cs) bor xa_be_x64_crf_rd(al_nth(2, Ins), Cs)));
                    AlCase_8 when AlCase_8 =:= 11; AlCase_8 =:= 12; AlCase_8 =:= 31; AlCase_8 =:= 32; AlCase_8 =:= 33; AlCase_8 =:= 34; AlCase_8 =:= 35; AlCase_8 =:= 36; AlCase_8 =:= 57; AlCase_8 =:= 58; AlCase_8 =:= 61; AlCase_8 =:= 62; AlCase_8 =:= 67; AlCase_8 =:= 137; AlCase_8 =:= 138; AlCase_8 =:= 207; AlCase_8 =:= 141; AlCase_8 =:= 183 -> (xa_be_x64_crf_wk(al_nth(1, Ins), Cs) bor xa_be_x64_crf_rd(al_nth(1, Ins), Cs));
                    AlCase_9 when AlCase_9 =:= 10; AlCase_9 =:= 13; AlCase_9 =:= 63; AlCase_9 =:= 64; AlCase_9 =:= 65; AlCase_9 =:= 66; AlCase_9 =:= 238; AlCase_9 =:= 142 -> xa_be_x64_crf_rd(al_nth(1, Ins), Cs);
                    AlCase_10 when AlCase_10 =:= 22; AlCase_10 =:= 28 -> (xa_be_x64_crf_rd(al_nth(1, Ins), Cs) bor xa_be_x64_crf_rd(al_nth(2, Ins), Cs));
                    AlCase_11 when AlCase_11 =:= 3; AlCase_11 =:= 39; AlCase_11 =:= 136; AlCase_11 =:= 144; AlCase_11 =:= 74 -> (xa_be_x64_crf_rd(al_nth(1, Ins), Cs) bor xa_be_x64_crf_rd(al_nth(3, Ins), Cs));
                    AlCase_12 when AlCase_12 =:= 41; AlCase_12 =:= 43; AlCase_12 =:= 45; AlCase_12 =:= 188; AlCase_12 =:= 190; AlCase_12 =:= 248 -> (xa_be_x64_crf_rd(al_nth(1, Ins), Cs) bor (xa_be_x64_crf_rd(al_nth(2, Ins), Cs) bor xa_be_x64_crf_rd(al_nth(3, Ins), Cs)));
                    17 -> case (al_nth(2, Ins) =:= Cs) of
                        true -> -1;
                        false -> xa_be_x64_crf_rd(al_nth(2, Ins), Cs)
                    end;
                    AlCase_13 when AlCase_13 =:= 72; AlCase_13 =:= 73 -> (xa_be_x64_crf_rd(al_nth(1, Ins), Cs) bor (xa_be_x64_crf_rd(al_nth(3, Ins), Cs) bor xa_be_x64_crf_wk(al_nth(3, Ins), Cs)));
                    76 -> (xa_be_x64_crf_wr(al_nth(2, Ins), Cs) bor (xa_be_x64_crf_rd(al_nth(2, Ins), Cs) bor xa_be_x64_crf_rd(al_nth(3, Ins), Cs)));
                    140 -> (xa_be_x64_crf_wr(al_nth(2, Ins), Cs) bor xa_be_x64_crf_rd(al_nth(2, Ins), Cs));
                    145 -> (xa_be_x64_crf_wk(al_nth(2, Ins), Cs) bor xa_be_x64_crf_rd(al_nth(3, Ins), Cs));
                    _ -> -1
                end
            end
        end
    end.

%% Build `lbl -> index` map for instruction vector `v`; returns nil if any label is duplicated.
% local
xa_be_x64_crf_lbl_idx(V, I, N, LblM) ->
    case (I >= N) of
        true -> LblM;
        false ->
            Ins = al_at(V, I),
            case (al_car(Ins) =:= 0) of
                true ->
                    Lbl = al_nth(1, Ins),
                    case maps:is_key(Lbl, LblM) of
                        true -> nil;
                        false -> xa_be_x64_crf_lbl_idx(V, al_wrap((I + 1)), N, al_put(LblM, Lbl, I))
                    end;
                false -> xa_be_x64_crf_lbl_idx(V, al_wrap((I + 1)), N, LblM)
            end
    end.

%% Populate per-instruction `(cs, r11)` rw masks in `rw`; returns nil on any unmodeled op or same-ins `cs`+`r11` touch.
% local
% !unique: Rw: !i64-vec
% -spec xa_be_x64_crf_fill_rw(any(), any(), any(), any(), any(), list(integer())) -> any().
xa_be_x64_crf_fill_rw(V, I, N, Cs, SaveOff, Rw) ->
    case (I >= N) of
        true -> Rw;
        false ->
            M = xa_be_x64_crf_rw11(al_at(V, I), Cs, SaveOff),
            case ((M < 0) orelse ((not ((M band 7) =:= 0)) andalso (not ((M band 56) =:= 0)))) of
                true -> nil;
                false -> xa_be_x64_crf_fill_rw(V, al_wrap((I + 1)), N, Cs, SaveOff, i64_vec_set(Rw, I, M))
            end
    end.

%% Compute 2-bit live-out mask `(bit0=cs, bit1=r11)` after instruction `i` in `v`, or `-1` on invalid control flow.
% local
xa_be_x64_crf_live_out(V, I, N, LblM, LiveIn) ->
    Ins = al_at(V, I),
    Op = al_car(Ins),
    Next = al_wrap((I + 1)),
    case (Op =:= 21) of
        true -> 0;
        false -> case ((Op =:= 9) andalso al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
            true -> 0;
            false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                true -> Tgt = al_nth(1, Ins),
                case maps:is_key(Tgt, LblM) of
                    true -> al_at(LiveIn, maps:get(Tgt, LblM, nil));
                    false -> case al_truthy(xa_be_x64_noreturn_rt_p(Tgt)) of
                        true -> 0;
                        false -> -1
                    end
                end;
                false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                    true -> Tgt_1 = al_nth(2, Ins),
                    TIn = case maps:is_key(Tgt_1, LblM) of
                        true -> al_at(LiveIn, maps:get(Tgt_1, LblM, nil));
                        false -> case al_truthy(xa_be_x64_noreturn_rt_p(Tgt_1)) of
                            true -> 0;
                            false -> -1
                        end
                    end,
                    case ((TIn < 0) orelse (Next >= N)) of
                        true -> -1;
                        false -> (al_at(LiveIn, Next) bor TIn)
                    end;
                    false -> case (Next < N) of
                        true -> al_at(LiveIn, Next);
                        false -> case (Op =:= 75) of
                            true -> 0;
                            false -> -1
                        end
                    end
                end
            end
        end
    end.

%% Backward fixed-point liveness sweep for `(cs, r11)` across `v[n-1..0]`; returns converged `live-in` or nil.
% local
% !unique: LiveIn: !i64-vec
% -spec xa_be_x64_crf_lv_sweep(any(), any(), any(), any(), any(), list(integer()), any(), any()) -> any().
xa_be_x64_crf_lv_sweep(V, I, N, LblM, Rw, LiveIn, Iter, Chg) ->
    case (I < 0) of
        true -> case (not al_truthy(Chg)) of
            true -> LiveIn;
            false -> case (Iter >= al_wrap((N + 4))) of
                true -> nil;
                false -> xa_be_x64_crf_lv_sweep(V, al_wrap((N - 1)), N, LblM, Rw, LiveIn, al_wrap((Iter + 1)), nil)
            end
        end;
        false -> Ins = al_at(V, I),
        Op = al_car(Ins),
        Next = al_wrap((I + 1)),
        Out = case (Op =:= 21) of
            true -> 0;
            false -> case ((Op =:= 9) andalso al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
                true -> 0;
                false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                    true -> Tgt = al_nth(1, Ins),
                    case maps:is_key(Tgt, LblM) of
                        true -> al_at(LiveIn, maps:get(Tgt, LblM, nil));
                        false -> case al_truthy(xa_be_x64_noreturn_rt_p(Tgt)) of
                            true -> 0;
                            false -> -1
                        end
                    end;
                    false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                        true -> Tgt_1 = al_nth(2, Ins),
                        TIn = case maps:is_key(Tgt_1, LblM) of
                            true -> al_at(LiveIn, maps:get(Tgt_1, LblM, nil));
                            false -> case al_truthy(xa_be_x64_noreturn_rt_p(Tgt_1)) of
                                true -> 0;
                                false -> -1
                            end
                        end,
                        case ((TIn < 0) orelse (Next >= N)) of
                            true -> -1;
                            false -> (al_at(LiveIn, Next) bor TIn)
                        end;
                        false -> case (Next < N) of
                            true -> al_at(LiveIn, Next);
                            false -> case (Op =:= 75) of
                                true -> 0;
                                false -> -1
                            end
                        end
                    end
                end
            end
        end,
        case (Out < 0) of
            true -> nil;
            false ->
                M = al_at(Rw, I),
                Rd = (case (not ((M band 1) =:= 0)) of
    true -> 1;
    false -> 0
end bor case (not ((M band 8) =:= 0)) of
    true -> 2;
    false -> 0
end),
                Kl = (case (not ((M band 4) =:= 0)) of
    true -> 1;
    false -> 0
end bor case (not ((M band 32) =:= 0)) of
    true -> 2;
    false -> 0
end),
                Nin = ((Out band (Kl bxor 3)) bor Rd),
                Old = al_at(LiveIn, I),
                case (Nin =:= Old) of
                    true -> xa_be_x64_crf_lv_sweep(V, al_wrap((I - 1)), N, LblM, Rw, LiveIn, Iter, Chg);
                    false -> xa_be_x64_crf_lv_sweep(V, al_wrap((I - 1)), N, LblM, Rw, i64_vec_set(LiveIn, I, Nin), Iter, true)
                end
        end
    end.

%% Verify zero interference between `cs` and `r11` (and zero returning calls with `cs` live-out) across `v[i..n)`.
% local
xa_be_x64_crf_no_conflict_p(V, I, N, LblM, Rw, LiveIn) ->
    case (I >= N) of
        true -> true;
        false ->
            In = al_at(LiveIn, I),
            Out = xa_be_x64_crf_live_out(V, I, N, LblM, LiveIn),
            M = al_at(Rw, I),
            case ((Out < 0) orelse
                (In =:= 3) orelse
                (Out =:= 3) orelse
                ((not ((M band 2) =:= 0)) andalso (not ((Out band 2) =:= 0))) orelse
                ((not ((M band 16) =:= 0)) andalso (not ((Out band 1) =:= 0))) orelse
                ((not ((M band 64) =:= 0)) andalso (not ((Out band 1) =:= 0)))) of
                true -> nil;
                false -> xa_be_x64_crf_no_conflict_p(V, al_wrap((I + 1)), N, LblM, Rw, LiveIn)
            end
    end.

%% Rewrite every body occurrence of `cs` to `r11` (11), keeping prologue save `(3 5 save-off cs)`, epilogue restore
%% `(2 cs 5 save-off)`, and frame push/pop `(18 5)` / `(19 5)` intact for `xa-be-x64-crf-rewrite`.
% local
xa_be_x64_crf_subst_all(Xs, Cs, SaveOff, DupM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 3) andalso
                    (al_nth(1, Ins) =:= 5) andalso
                    (al_nth(2, Ins) =:= SaveOff) andalso
                    (al_nth(3, Ins) =:= Cs)) orelse
                ((Op =:= 2) andalso
                    (al_nth(1, Ins) =:= Cs) andalso
                    (al_nth(2, Ins) =:= 5) andalso
                    (al_nth(3, Ins) =:= SaveOff)) orelse
                (Ins =:= [18, 5]) orelse
                (Ins =:= [19, 5])) of
                true -> xa_be_x64_crf_subst_all(al_cdr(Xs), Cs, SaveOff, DupM, al_cons(Ins, Acc));
                false -> Sr = xa_be_x64_fcs_subst_ins(Ins, DupM),
                case al_truthy(al_car(Sr)) of
                    true -> xa_be_x64_crf_subst_all(al_cdr(Xs), Cs, SaveOff, DupM, al_cons(al_cdr(Sr), Acc));
                    false -> nil
                end
            end
    end.

%% True when RFLAGS is dead (overwritten before any flag-reading op) in straight-line `xs` (up to `fuel` ops).
% -spec xa_be_x64_pp_flags_dead_p(any(), integer()) -> any().
xa_be_x64_pp_flags_dead_p(Xs, Fuel) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 9) orelse
                (Op =:= 21) orelse
                (Op =:= 10) orelse
                (Op =:= 11) orelse
                (Op =:= 12) orelse
                (Op =:= 13) orelse
                (Op =:= 22) orelse
                (Op =:= 23) orelse
                (Op =:= 24) orelse
                (Op =:= 25) orelse
                (Op =:= 26) orelse
                (Op =:= 27) orelse
                (Op =:= 28) orelse
                (Op =:= 31) orelse
                (Op =:= 32) orelse
                (Op =:= 33) orelse
                (Op =:= 163)) of
                true -> true;
                false -> case ((Op =:= 5) orelse
                    (Op =:= 6) orelse
                    (Op =:= 7) orelse
                    (Op =:= 8) orelse
                    (Op =:= 76) orelse
                    (Op =:= 140) orelse
                    (Op =:= 29) orelse
                    (Op =:= 30)) of
                    true -> nil;
                    false -> case ((Op =:= 0) orelse
                        (Op =:= 1) orelse
                        (Op =:= 2) orelse
                        (Op =:= 3) orelse
                        (Op =:= 4) orelse
                        (Op =:= 14) orelse
                        (Op =:= 38) orelse
                        (Op =:= 39) orelse
                        (Op =:= 40) orelse
                        (Op =:= 41) orelse
                        (Op =:= 42) orelse
                        (Op =:= 43) orelse
                        (Op =:= 44) orelse
                        (Op =:= 45) orelse
                        (Op =:= 51) orelse
                        (Op =:= 186) orelse
                        (Op =:= 191) orelse
                        (Op =:= 135) orelse
                        (Op =:= 136) orelse
                        (Op =:= 142) orelse
                        (Op =:= 143) orelse
                        (Op =:= 144) orelse
                        (Op =:= 148) orelse
                        (Op =:= 187) orelse
                        (Op =:= 188) orelse
                        (Op =:= 245) orelse
                        (Op =:= 246) orelse
                        (Op =:= 247) orelse
                        (Op =:= 248)) of
                        true -> xa_be_x64_pp_flags_dead_p(al_cdr(Xs), al_wrap((Fuel - 1)));
                        false -> nil
                    end
                end
            end
    end.

%% Scan a framed `no-tc`+`noguard` body collecting callee-saved regs referenced outside exact save/restore slots.
% local
xa_be_x64_framed_used_cs(Xs, SaveM, Used) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Used;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 2) andalso
                (al_nth(2, Ins) =:= 5) andalso
                maps:is_key(al_nth(1, Ins), SaveM) andalso
                (maps:get(al_nth(1, Ins), SaveM, nil) =:= al_nth(3, Ins))) of
                true -> xa_be_x64_framed_used_cs(al_cdr(Xs), SaveM, Used);
                false -> case ((Ins =:= [1, 4, 5]) orelse (Ins =:= [19, 5]) orelse (Ins =:= [18, 5])) of
                    true -> xa_be_x64_framed_used_cs(al_cdr(Xs), SaveM, Used);
                    false -> xa_be_x64_framed_used_cs(al_cdr(Xs), SaveM, (Used bor xa_be_x64_crf_ins_cs_mask(Ins)))
                end
            end
    end.

%% Rewrite a callee-saved reg `cs` to `r11` (11) across `xs` when exact CFG liveness proves `cs` is never live on
%% entry, never live across a returning call, and never interferes with `r11`. Returns rewritten `xs` or nil.
% local
xa_be_x64_crf_demote_one(Xs, Cs, SaveOff, _LtM, _Acc) ->
    V = xa_air_list_to_vec(Xs),
    N = al_len(V),
    LblM = case (N =< 0) of
        true -> nil;
        false -> xa_be_x64_crf_lbl_idx(V, 0, N, #{})
    end,
    Rw = case (LblM =:= nil orelse LblM =:= []) of
        true -> nil;
        false -> xa_be_x64_crf_fill_rw(V, 0, N, Cs, SaveOff, al_vec(lists:duplicate(N, 0)))
    end,
    LiveIn = case (Rw =:= nil orelse Rw =:= []) of
        true -> nil;
        false -> xa_be_x64_crf_lv_sweep(V, al_wrap((N - 1)), N, LblM, Rw, al_vec(lists:duplicate(N, 0)), 0, nil)
    end,
    case ((not (LiveIn =:= nil orelse LiveIn =:= [])) andalso
        (al_at(LiveIn, 0) =:= 0) andalso
        al_truthy(xa_be_x64_crf_no_conflict_p(V, 0, N, LblM, Rw, LiveIn))) of
        true -> xa_be_x64_crf_subst_all(Xs, Cs, SaveOff, al_put(#{}, Cs, 11), nil);
        false -> nil
    end.

%% Try to demote each callee-saved reg in `kept` to `r11` (eliminating `push`/`pop`); returns `(cons new-ir new-kept)`.
xa_be_x64_crf_demote_loop(Ir, Kept, LtM, AccKept) ->
    case (Kept =:= nil orelse Kept =:= []) of
        true -> al_cons(Ir, lists:reverse(AccKept));
        false ->
            Sv = al_car(Kept),
            Dem = xa_be_x64_crf_demote_one(Ir, al_cdr(Sv), al_car(Sv), LtM, nil),
            case (Dem =:= nil orelse Dem =:= []) of
                true -> xa_be_x64_crf_demote_loop(Ir, al_cdr(Kept), LtM, al_cons(Sv, AccKept));
                false -> xa_be_x64_crf_demote_loop(Dem, al_cdr(Kept), LtM, AccKept)
            end
    end.

%% Drop unused callee-saved saves/restores from a framed `no-tc`+`noguard` function and update its `(20 hdr)` tag.
% local
xa_be_x64_framed_strip_cs(Xs, DropM, NewHdr, DonePro, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((not al_truthy(DonePro)) andalso (Op =:= 20)) of
                true -> xa_be_x64_framed_strip_cs(al_cdr(Xs), DropM, NewHdr, true, al_cons([20, NewHdr], Acc));
                false -> case ((Op =:= 3) andalso
                    (al_nth(1, Ins) =:= 5) andalso
                    maps:is_key(al_nth(3, Ins), DropM) andalso
                    (maps:get(al_nth(3, Ins), DropM, nil) =:= al_nth(2, Ins))) of
                    true -> xa_be_x64_framed_strip_cs(al_cdr(Xs), DropM, NewHdr, DonePro, Acc);
                    false -> case ((Op =:= 2) andalso
                        (al_nth(2, Ins) =:= 5) andalso
                        maps:is_key(al_nth(1, Ins), DropM) andalso
                        (maps:get(al_nth(1, Ins), DropM, nil) =:= al_nth(3, Ins))) of
                        true -> xa_be_x64_framed_strip_cs(al_cdr(Xs), DropM, NewHdr, DonePro, Acc);
                        false -> xa_be_x64_framed_strip_cs(al_cdr(Xs), DropM, NewHdr, DonePro, al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% Build `cs -> off` map for unused saves (absent from `used-cs`) and `kept` `(reg-name . off)` pairs for hdr tag.
%% Names all 5 callee-saved GPRs (`rbx`, `r12`..`r15`) and returns nil if any kept register or `r12`/`r13` slot is unsupported.
% local
xa_be_x64_framed_split_cs(Saves, UsedCs, DropM, Kept) ->
    case (Saves =:= nil orelse Saves =:= []) of
        true -> al_cons(DropM, lists:reverse(Kept));
        false ->
            Sv = al_car(Saves),
            Off = al_car(Sv),
            R = al_cdr(Sv),
            case ((UsedCs band al_wrap((1 bsl (R band 63)))) =:= 0) of
                true -> xa_be_x64_framed_split_cs(al_cdr(Saves), UsedCs, al_put(DropM, R, Off), Kept);
                false ->
                    Rn = case (R =:= 3) of
                        true -> "rbx";
                        false -> case (R =:= 12) of
                            true -> "r12";
                            false -> case (R =:= 13) of
                                true -> "r13";
                                false -> case (R =:= 14) of
                                    true -> "r14";
                                    false -> case (R =:= 15) of
                                        true -> "r15";
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end,
                    Q = (al_wrap((0 - Off)) bsr 3),
                    case ((Rn =:= nil orelse Rn =:= []) orelse
                        (((R =:= 12) orelse (R =:= 13)) andalso
                            ((not ((Off band 7) =:= 0)) orelse (Q < 2) orelse (Q > 6)))) of
                        true -> nil;
                        false -> xa_be_x64_framed_split_cs(al_cdr(Saves), UsedCs, DropM, al_cons(al_cons(Rn, Off), Kept))
                    end
            end
    end.

%% Trim unused callee-saved saves/restores in a framed `no-tc`+`noguard` function (when `crf` could not fire).
xa_be_x64_trim_framed_cs(Ir) ->
    Sp = xa_be_x64_fcs_split_pro(Ir, nil),
    case (Sp =:= nil orelse Sp =:= []) of
        true -> Ir;
        false ->
            Saves = al_nth(1, Sp),
            Sm = al_car(xa_be_x64_fcs_save_maps(Saves, #{}, #{})),
            Used = xa_be_x64_framed_used_cs(al_nth(2, Sp), Sm, 0),
            Sd = xa_be_x64_framed_split_cs(Saves, Used, #{}, nil),
            case ((Sd =:= nil orelse Sd =:= []) orelse (al_len(al_car(Sd)) =:= 0)) of
                true -> Ir;
                false -> xa_be_x64_framed_strip_cs(Ir, al_car(Sd), xa_be_x64_nhr_hdr_tag(al_cdr(Sd)), nil, nil)
            end
    end.

%% True when GPR `r` (non-callee-saved caller reg) is dead at label `lbl`: the target returns a constant
%% (`mov r0, imm` / `xor r0, r0`) after optional callee-saved pops (`19`), `add rsp` (`11 4`), or rbp epilogue.
xa_be_x64_pp_dead_at_lbl_p(R, Lbl, LtM, SingleRetP) ->
    Tail = maps:get(Lbl, LtM, nil),
    case ((Tail =:= nil orelse Tail =:= []) orelse
        (R =:= 3) orelse
        (R =:= 4) orelse
        (R =:= 5) orelse
        (R =:= 12) orelse
        (R =:= 13) orelse
        (R =:= 14) orelse
        (R =:= 15)) of
        true -> nil;
        false -> xa_be_x64_pp_const_ret_p(R, Tail, 12, SingleRetP)
    end.

%% True when GPR `r` is a caller-saved scratch register never used as a SysV argument (only rax=0, r10=10, r11=11).
% local
xa_be_x64_pp_non_arg_p(R) ->
    ((R =:= 0) orelse (R =:= 10) orelse (R =:= 11)).

%% Walk up to `fuel` instructions at a target checking that `r` is never read before `ret` or an overwrite of `r`.
% -spec xa_be_x64_pp_const_ret_p(any(), any(), integer(), any()) -> any().
xa_be_x64_pp_const_ret_p(R, Xs, Fuel, SingleRetP) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 21) of
                true -> case al_truthy(SingleRetP) of
                    true -> (not (R =:= 0));
                    false -> ((R =:= 10) orelse (R =:= 11))
                end;
                false -> case (((Op =:= 7) orelse (Op =:= 9)) andalso al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
                    true -> xa_be_x64_pp_non_arg_p(R);
                    false -> case ((Op =:= 4) andalso (al_car(al_cdr(Ins)) =:= R)) of
                        true -> true;
                        false -> case (((Op =:= 27) orelse (Op =:= 163)) andalso
                            (al_car(al_cdr(Ins)) =:= R) andalso
                            (al_nth(2, Ins) =:= R)) of
                            true -> true;
                            false -> case ((Op =:= 4) orelse
                                (((Op =:= 27) orelse (Op =:= 163)) andalso (al_car(al_cdr(Ins)) =:= al_nth(2, Ins)))) of
                                true -> xa_be_x64_pp_const_ret_p(R, al_cdr(Xs), al_wrap((Fuel - 1)), SingleRetP);
                                false -> case ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso (not (al_car(al_cdr(Ins)) =:= R))) of
                                    true -> xa_be_x64_pp_const_ret_p(R, al_cdr(Xs), al_wrap((Fuel - 1)), SingleRetP);
                                    false -> case ((Op =:= 33) andalso (not (al_car(al_cdr(Ins)) =:= R))) of
                                        true -> xa_be_x64_pp_const_ret_p(R, al_cdr(Xs), al_wrap((Fuel - 1)), SingleRetP);
                                        false -> case ((Op =:= 190) andalso
                                            (not (al_nth(1, Ins) =:= R)) andalso
                                            (not (al_nth(2, Ins) =:= R)) andalso
                                            (not (al_nth(3, Ins) =:= R))) of
                                            true -> xa_be_x64_pp_const_ret_p(R, al_cdr(Xs), al_wrap((Fuel - 1)), SingleRetP);
                                            false -> case ((Ins =:= [1, 4, 5]) orelse
                                                (Op =:= 19) orelse
                                                ((Op =:= 11) andalso (al_car(al_cdr(Ins)) =:= 4))) of
                                                true -> xa_be_x64_pp_const_ret_p(R, al_cdr(Xs), al_wrap((Fuel - 1)), SingleRetP);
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

%% True when the first non-label instruction at label `lbl` in `lt-m` immediately overwrites GPR `a` without reading it.
xa_be_x64_pp_lbl_overwrites_p(A, Lbl, LtM) ->
    xa_be_x64_pp_first_ow_p(A, maps:get(Lbl, LtM, nil), 4).

%% Walk up to `fuel` leading labels/NOPs checking if the first real instruction overwrites `a` without reading `a`.
%% Single-base `[base+disp]` ops (`2, 14, 135`) check `base=(nth 2)`; indexed ops (`40, 42, 44, 120, 148, 187`) check both `base` and `idx`.
% local
% -spec xa_be_x64_pp_first_ow_p(any(), any(), integer()) -> any().
xa_be_x64_pp_first_ow_p(A, Xs, Fuel) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 0) orelse (Op =:= 51) orelse (Op =:= 191)) of
                true -> xa_be_x64_pp_first_ow_p(A, al_cdr(Xs), al_wrap((Fuel - 1)));
                false -> case ((Op =:= 4) andalso (al_car(al_cdr(Ins)) =:= A)) of
                    true -> true;
                    false -> case (((Op =:= 27) orelse (Op =:= 163)) andalso
                        (al_car(al_cdr(Ins)) =:= A) andalso
                        (al_nth(2, Ins) =:= A)) of
                        true -> true;
                        false -> case (((Op =:= 1) orelse
                                (Op =:= 2) orelse
                                (Op =:= 14) orelse
                                (Op =:= 38) orelse
                                (Op =:= 135) orelse
                                (Op =:= 143) orelse
                                (Op =:= 245)) andalso
                            (al_car(al_cdr(Ins)) =:= A) andalso
                            (not (al_nth(2, Ins) =:= A))) of
                            true -> true;
                            false -> case (((Op =:= 40) orelse
                                    (Op =:= 42) orelse
                                    (Op =:= 44) orelse
                                    (Op =:= 120) orelse
                                    (Op =:= 148) orelse
                                    (Op =:= 187) orelse
                                    (Op =:= 246) orelse
                                    (Op =:= 247)) andalso
                                (al_car(al_cdr(Ins)) =:= A) andalso
                                (not (al_nth(2, Ins) =:= A)) andalso
                                (not (al_nth(3, Ins) =:= A))) of
                                true -> true;
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Tail-recursive worklist proving GPR `a` is overwritten before any read along every `(xs . fuel)` branch path.
%% At `ret` (21) `r10`/`r11` are always dead; volatile non-return GPRs (`rcx,rdx,r8,r9`) are dead only when `single-ret-p` is true.
% local
xa_be_x64_pp_ow_work(A, Work, LtM, SingleRetP) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> true;
        false ->
            Item = al_car(Work),
            Xs = al_car(Item),
            Fuel = al_cdr(Item),
            RestW = al_cdr(Work),
            case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
                true -> nil;
                false ->
                    Ins = al_car(Xs),
                    Op = al_car(Ins),
                    case ((Op =:= 0) orelse (Op =:= 51) orelse (Op =:= 191) orelse (Op =:= 186)) of
                        true -> xa_be_x64_pp_ow_work(A, al_cons(al_cons(al_cdr(Xs), al_wrap((Fuel - 1))), RestW), LtM, SingleRetP);
                        false -> case (Op =:= 21) of
                            true -> case ((A =:= 10) orelse
                                (A =:= 11) orelse
                                (al_truthy(SingleRetP) andalso ((A =:= 1) orelse (A =:= 2) orelse (A =:= 8) orelse (A =:= 9)))) of
                                true -> xa_be_x64_pp_ow_work(A, RestW, LtM, SingleRetP);
                                false -> nil
                            end;
                            false -> case (((Op =:= 7) orelse (Op =:= 9)) andalso al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
                                true -> case al_truthy(xa_be_x64_pp_non_arg_p(A)) of
                                    true -> xa_be_x64_pp_ow_work(A, RestW, LtM, SingleRetP);
                                    false -> nil
                                end;
                                false -> case (((Op =:= 7) orelse (Op =:= 8)) andalso maps:is_key(al_nth(1, Ins), LtM)) of
                                    true -> xa_be_x64_pp_ow_work(
                                        A,
                                        al_cons(al_cons(maps:get(al_nth(1, Ins), LtM, nil), al_wrap((Fuel - 1))), RestW),
                                        LtM,
                                        SingleRetP
                                    );
                                    false -> case ((((Op =:= 1) orelse
                                                (Op =:= 2) orelse
                                                (Op =:= 14) orelse
                                                (Op =:= 38) orelse
                                                (Op =:= 135) orelse
                                                (Op =:= 143) orelse
                                                (Op =:= 245)) andalso
                                            (al_car(al_cdr(Ins)) =:= A) andalso
                                            (not (al_nth(2, Ins) =:= A))) orelse
                                        (((Op =:= 40) orelse
                                                (Op =:= 42) orelse
                                                (Op =:= 44) orelse
                                                (Op =:= 120) orelse
                                                (Op =:= 148) orelse
                                                (Op =:= 187) orelse
                                                (Op =:= 246) orelse
                                                (Op =:= 247)) andalso
                                            (al_car(al_cdr(Ins)) =:= A) andalso
                                            (not (al_nth(2, Ins) =:= A)) andalso
                                            (not (al_nth(3, Ins) =:= A))) orelse
                                        ((Op =:= 4) andalso (al_car(al_cdr(Ins)) =:= A)) orelse
                                        (((Op =:= 27) orelse (Op =:= 163)) andalso
                                            (al_car(al_cdr(Ins)) =:= A) andalso
                                            (al_nth(2, Ins) =:= A))) of
                                        true -> xa_be_x64_pp_ow_work(A, RestW, LtM, SingleRetP);
                                        false -> case ((((Op =:= 1) orelse
                                                    (Op =:= 2) orelse
                                                    (Op =:= 14) orelse
                                                    (Op =:= 38) orelse
                                                    (Op =:= 135) orelse
                                                    (Op =:= 143) orelse
                                                    (Op =:= 245)) andalso
                                                (not (al_car(al_cdr(Ins)) =:= A)) andalso
                                                (not (al_nth(2, Ins) =:= A))) orelse
                                            (((Op =:= 40) orelse
                                                    (Op =:= 42) orelse
                                                    (Op =:= 44) orelse
                                                    (Op =:= 120) orelse
                                                    (Op =:= 148) orelse
                                                    (Op =:= 187) orelse
                                                    (Op =:= 246) orelse
                                                    (Op =:= 247)) andalso
                                                (not (al_car(al_cdr(Ins)) =:= A)) andalso
                                                (not (al_nth(2, Ins) =:= A)) andalso
                                                (not (al_nth(3, Ins) =:= A))) orelse
                                            (((Op =:= 4) orelse
                                                    (Op =:= 10) orelse
                                                    (Op =:= 11) orelse
                                                    (Op =:= 12) orelse
                                                    (Op =:= 13) orelse
                                                    (Op =:= 31) orelse
                                                    (Op =:= 32) orelse
                                                    (Op =:= 33) orelse
                                                    (Op =:= 34) orelse
                                                    (Op =:= 35) orelse
                                                    (Op =:= 36) orelse
                                                    (Op =:= 61) orelse
                                                    (Op =:= 62) orelse
                                                    (Op =:= 137) orelse
                                                    (Op =:= 138) orelse
                                                    (Op =:= 207) orelse
                                                    (Op =:= 141) orelse
                                                    (Op =:= 142) orelse
                                                    (Op =:= 183)) andalso
                                                (not (al_car(al_cdr(Ins)) =:= A))) orelse
                                            ((Op =:= 140) andalso (not (al_nth(2, Ins) =:= A))) orelse
                                            (((Op =:= 22) orelse
                                                    (Op =:= 25) orelse
                                                    (Op =:= 26) orelse
                                                    (Op =:= 27) orelse
                                                    (Op =:= 23) orelse
                                                    (Op =:= 24) orelse
                                                    (Op =:= 28) orelse
                                                    (Op =:= 163)) andalso
                                                (not (al_car(al_cdr(Ins)) =:= A)) andalso
                                                (not (al_nth(2, Ins) =:= A))) orelse
                                            (((Op =:= 3) orelse (Op =:= 39) orelse (Op =:= 136) orelse (Op =:= 144)) andalso
                                                (not (al_car(al_cdr(Ins)) =:= A)) andalso
                                                (not (al_nth(3, Ins) =:= A))) orelse
                                            (((Op =:= 188) orelse (Op =:= 190) orelse (Op =:= 248)) andalso
                                                (not (al_nth(1, Ins) =:= A)) andalso
                                                (not (al_nth(2, Ins) =:= A)) andalso
                                                (not (al_nth(3, Ins) =:= A))) orelse
                                            ((Op =:= 77) andalso (not (al_car(al_cdr(Ins)) =:= A)) andalso (not (al_nth(2, Ins) =:= A)))) of
                                            true -> xa_be_x64_pp_ow_work(A, al_cons(al_cons(al_cdr(Xs), al_wrap((Fuel - 1))), RestW), LtM, SingleRetP);
                                            false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                                                true -> Tgt = al_nth(2, Ins),
                                                case (al_truthy(xa_be_x64_pp_dead_at_lbl_p(A, Tgt, LtM, SingleRetP)) orelse
                                                    al_truthy(xa_be_x64_pp_lbl_overwrites_p(A, Tgt, LtM))) of
                                                    true -> xa_be_x64_pp_ow_work(A, al_cons(al_cons(al_cdr(Xs), al_wrap((Fuel - 1))), RestW), LtM, SingleRetP);
                                                    false -> case ((Fuel > 12) andalso maps:is_key(Tgt, LtM)) of
                                                        true -> xa_be_x64_pp_ow_work(
                                                            A,
                                                            [al_cons(al_cdr(Xs), al_wrap((Fuel - 1))) | al_cons(al_cons(maps:get(Tgt, LtM, nil), al_wrap((Fuel - 12))), RestW)],
                                                            LtM,
                                                            SingleRetP
                                                        );
                                                        false -> nil
                                                    end
                                                end;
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

%% True when `xs` overwrites GPR `a` without reading it (conservative: only `r10`/`r11` dead at `ret`).
% -spec xa_be_x64_pp_overwrites_soon_p(any(), any(), any(), integer()) -> any().
xa_be_x64_pp_overwrites_soon_p(A, Xs, LtM, Fuel) ->
    xa_be_x64_pp_ow_work(A, [al_cons(Xs, Fuel)], LtM, nil).

%% Single-return-aware variant: treats volatile non-return GPRs (`rcx,rdx,r8,r9`) as dead at `ret` only when `single-ret-p` is true.
% -spec xa_be_x64_pp_overwrites_soon_sr_p(any(), any(), any(), integer(), any()) -> any().
xa_be_x64_pp_overwrites_soon_sr_p(A, Xs, LtM, Fuel, SingleRetP) ->
    xa_be_x64_pp_ow_work(A, [al_cons(Xs, Fuel)], LtM, SingleRetP).

%% True when `r` is dead at branch target `lbl` (either returning a constant or overwritten before any read).
xa_be_x64_pp_dead_at_tgt_p(R, Lbl, LtM, SingleRetP) ->
    case xa_be_x64_pp_dead_at_lbl_p(R, Lbl, LtM, SingleRetP) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_be_x64_pp_lbl_overwrites_p(R, Lbl, LtM) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_be_x64_pp_overwrites_soon_sr_p(R, maps:get(Lbl, LtM, nil), LtM, 36, SingleRetP)
            end
    end.

%% Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 16B constant pool entry matching `(lo, hi)`
%% whose label carries prefix `pfx` (`"xbx_dfk_"` or `"xbx_vb16_"`), returning the existing label or nil.
% local
xa_be_x64_find_fp_pool_lbl(Xs, Lo, Hi, Pfx, Lim) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Lim =< 0)) of
        true -> nil;
        false ->
            D0 = al_car(Xs),
            R1 = al_cdr(Xs),
            case ((is_list(D0) andalso D0 =/= []) andalso
                (al_car(D0) =:= 46) andalso
                (al_car(al_cdr(D0)) =:= Hi) andalso
                (is_list(R1) andalso R1 =/= []) andalso
                al_pairp(al_car(R1)) andalso
                (al_car(al_car(R1)) =:= 46) andalso
                (al_car(al_cdr(al_car(R1))) =:= Lo)) of
                true ->
                    R2 = al_cdr(R1),
                    case ((is_list(R2) andalso R2 =/= []) andalso
                        al_pairp(al_car(R2)) andalso
                        (al_car(al_car(R2)) =:= 0) andalso
                        is_list(al_car(al_cdr(al_car(R2)))) andalso
                        al_truthy(begin
                            P = string_find(al_car(al_cdr(al_car(R2))), Pfx, 0),
                            (is_number(P) andalso (P >= 0))
                        end) andalso
                        al_pairp(al_cdr(R2)) andalso
                        (al_car(al_cdr(R2)) =:= [50])) of
                        true -> al_car(al_cdr(al_car(R2)));
                        false -> xa_be_x64_find_fp_pool_lbl(R1, Lo, Hi, Pfx, al_wrap((Lim - 1)))
                    end;
                false -> xa_be_x64_find_fp_pool_lbl(R1, Lo, Hi, Pfx, al_wrap((Lim - 1)))
            end
    end.

%% Load a deduplicated 16-byte static data constant `(lo, hi)` into `xreg` via RIP-relative `movdqu` (op 180),
%% reusing any matching `pfx` pool slot already emitted in `cmod`.
xa_be_x64_emit_pool_v16_load(Lo, Hi, Pfx, Xreg, St) ->
    Hit = xa_be_x64_find_fp_pool_lbl(xa_cmod_xcmdata(al_nth(2, St)), Lo, Hi, Pfx, 512),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> xa_be_x64_emit([180, Xreg, Hit], St);
        false ->
            Lp = xa_be_x64_new_data_lbl(Pfx, St),
            Lbl = al_car(Lp),
            St1 = al_cdr(Lp),
            Cm1 = begin
                _Th1 = al_nth(2, St1),
                _Th2 = xa_cmod_emit_data([50], _Th1),
                _Th3 = xa_cmod_emit_data([0, Lbl], _Th2),
                _Th4 = xa_cmod_emit_data([46, Lo], _Th3),
                xa_cmod_emit_data([46, Hi], _Th4)
            end,
            xa_be_x64_emit([180, Xreg, Lbl], [al_nth(0, St1), al_nth(1, St1), Cm1])
    end.

%% Materialize 64-bit IEEE-754 bits into `xreg`: `pxor` for +0.0 (never -0.0), else deduplicated RIP-relative `movdqu`.
xa_be_x64_emit_f64_bits_xmm(Bits, Xreg, St) ->
    case (Bits =:= 0) of
        true -> xa_be_x64_emit([168, Xreg, Xreg], St);
        false -> xa_be_x64_emit_pool_v16_load(Bits, 0, "xbx_dfk_", Xreg, St)
    end.

%% Load an AIR operand into `xreg`, pooling `imm-f` constants via `xa-be-x64-emit-f64-bits-xmm` and narrowing to f32
%% via `cvtsd2ss` when `ety` is `"f32"` (skipping `cvtsd2ss` for +0.0).
xa_be_x64_load_op_xmm_pooled(Op, Ety, Xreg, LocMap, Vmap, Fr, DataMap, St) ->
    case (xa_air_v_op_tag(Op) =:= 'imm-f') of
        true ->
            Bits = xa_be_a64_imm_f_bits(xa_air_v_op_arg1(Op)),
            case (Bits =:= 0) of
                true -> xa_be_x64_emit([168, Xreg, Xreg], St);
                false ->
                    St1 = xa_be_x64_emit_pool_v16_load(Bits, 0, "xbx_dfk_", Xreg, St),
                    case (Ety =:= "f32") of
                        true -> xa_be_x64_emit([117, Xreg, Xreg], St1);
                        false -> St1
                    end
            end;
        false ->
            St1_1 = xa_be_x64_load_op_xmm(Op, Xreg, LocMap, Vmap, Fr, DataMap, St),
            case ((Ety =:= "f32") andalso (not (xa_air_v_op_tag(Op) =:= var))) of
                true -> xa_be_x64_emit([117, Xreg, Xreg], St1_1);
                false -> St1_1
            end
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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


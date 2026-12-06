% [Alien pure view (erlang) | 125 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_a64_sw_rewrite_pfx/11, xa_be_a64_sw_dead_lbls/6, xa_be_a64_sw_drop_dead_exits/4, xa_be_a64_sw_scan_pure_loop/6, xa_be_a64_sw_find_lbl_tail/2, xa_be_a64_sw_classify_loop_tgts/9, xa_be_a64_sw_alloc_lbl_map/4, xa_be_a64_sw_clone_loop_insns/3, xa_be_a64_sw_emit_loop_exits/6, xa_be_a64_sw_emit_loop_frs/4, xa_be_a64_sw_try_pure_loop/7, xa_be_a64_tco_fn_ok_p/3, xa_be_a64_tco_match_epi/5, xa_be_a64_tco_collect_epis/2, xa_be_a64_tco_rewrite/4, xa_be_a64_peep_sibling_tco/4, xa_be_a64_ccsw_cold_callee_p/1, xa_be_a64_ccsw_reads_flags_p/1, xa_be_a64_ccsw_setup_ok_p/4, xa_be_a64_ccsw_parse_cold_blk/8, xa_be_a64_ccsw_match_hot_epi/2, xa_be_a64_ccsw_partition/5, xa_be_a64_ccsw_rt_arg_mask/1, xa_be_a64_ccsw_items_mask/3, xa_be_a64_ccsw_insns_mask/3, xa_be_a64_ccsw_entry_copies/2, xa_be_a64_ccsw_cs_list/3, xa_be_a64_ccsw_assign/5, xa_be_a64_ccsw_solve_cold_lives/5, xa_be_a64_ccsw_find_bl_live/3, xa_be_a64_ccsw_extract_bl_lives/7, xa_be_a64_ccsw_cold_lbl_set/2, xa_be_a64_ccsw_slot_pairs/5, xa_be_a64_ccsw_emit_saves/2, xa_be_a64_ccsw_emit_loads/2, xa_be_a64_ccsw_emit_nils/3, xa_be_a64_ccsw_subst_list/3, xa_be_a64_ccsw_emit_bridge_a/7, xa_be_a64_ccsw_emit_items/9, xa_be_a64_cold_call_sw/6, xa_be_a64_shrink_wrap/5, xa_be_a64_jtbl_reg_bref/5, xa_be_a64_jtbl_reg_arms/5, xa_be_a64_collect_jtbl_blks/7, xa_be_a64_find_shared_epi/7, xa_be_a64_emit_fn_body_ex/16, xa_be_a64_emit_fn_body/14, xa_be_a64_sv_scan_blks/5, xa_be_a64_sv_init_loop/4, xa_be_a64_sv_deps_ok_p/2, xa_be_a64_sv_prune_pass/4, xa_be_a64_sv_fixpoint/2, xa_be_a64_compute_sv_lbls/2, xa_be_a64_peep_sink_cold_mov/1, xa_be_a64_peep_final_reloads/3, xa_be_a64_ra_remat/5, xa_be_a64_ra_remat_nhr/6, xa_be_a64_remat_st_loop/3, xa_be_a64_remat_selftest/0, xa_be_a64_compile_fn_with_tgt_sv/8, xa_be_a64_compile_fn_with_tgt_sv_nhr/9, xa_be_a64_compile_fn_with_tgt/7, xa_be_a64_compile_fn_opts/6, xa_be_a64_compile_fn/5, xa_be_a64_build_data_map_loop/2, xa_be_a64_compile_mod_loop_with_tgt/8, xa_be_a64_compile_mod_loop_opts/7, xa_be_a64_compile_mod_loop/6, xa_be_a64_cmod_chunk_init/2, xa_be_a64_cmod_merge_final/10, xa_be_a64_par_take_drop/3, xa_be_a64_par_merge_intern/2, xa_be_a64_par_split_tasks_sv/14, xa_be_a64_par_split_tasks/13, xa_be_a64_par_compile_chunk/1, xa_be_a64_par_merge_res/14, xa_be_a64_compile_mod_par/6, xa_be_a64_compile_fns_packed_loop_sv/9, xa_be_a64_compile_fns_packed_loop_nhr/10, xa_be_a64_compile_fns_packed_loop/8, xa_be_a64_par_compile_packed_chunk/1, xa_be_a64_par_merge_packed_res/14, xa_be_a64_compile_mod_packed_par/6, xa_be_a64_compile_mod_packed_par_nhr/7, xa_be_a64_compile_full_rt_packed/5, xa_be_a64_ast_sv_builtin_p/1, xa_be_a64_ast_sv_push_cond/3, xa_be_a64_ast_sv_push_case/3, xa_be_a64_ast_sv_push_all/3, xa_be_a64_ast_sv_expr_loop/4, xa_be_a64_ast_sv_init/5, xa_be_a64_compute_ast_sv_lbls/3, xa_be_a64_split_fused_chunks_loop/13, xa_be_a64_dedup_refs_loop/3, xa_be_a64_par_fused_chunk_loop/17, xa_be_a64_par_fused_chunk/1, xa_be_a64_par_merge_fused_res/17, xa_be_a64_compile_mod_par_opts/7, xa_be_a64_compile_mod_full_opts/7, xa_be_a64_compile_mod_opts/5, xa_be_a64_compile_mod/4]).

%% Straight-line proof that caller-saved GPR `r` (`0..7`) is overwritten before read at the start of `xs` (never crosses branches/calls/labels).
% local
xa_be_a64_sw_reg_dead_body_p(Xs, R, Fuel) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case al_truthy(xa_be_a64_peep_kills_gpr_p(Ins, R)) of
                true -> true;
                false -> case al_truthy(case Op of
                    AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= svc; AlCase_1 =:= brk -> true;
                    _ -> nil
                end) of
                    true -> nil;
                    false -> case al_truthy(xa_be_a64_peep_not_reads_gpr_p(Ins, R)) of
                        true -> xa_be_a64_sw_reg_dead_body_p(al_cdr(Xs), R, al_wrap((Fuel - 1)));
                        false -> nil
                    end
                end
            end
    end.

%% Skip leading labels at a target tail and test whether caller-saved GPR `r` is overwritten before any read.
% local
xa_be_a64_sw_reg_dead_at_p(Xs, R) ->
    Body = xa_be_a64_peep_first_nonlbl_tail(Xs),
    case (Body =:= nil orelse Body =:= []) of
        true -> nil;
        false -> xa_be_a64_sw_reg_dead_body_p(Body, R, 8)
    end.

%% Return true if any restore `(mov-rr _ s)` in `rs` reads GPR `r`.
% local
xa_be_a64_sw_restores_read_p(Rs, R) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> nil;
        false -> case ((al_car(al_car(Rs)) =:= 'mov-rr') andalso (al_nth(2, al_car(Rs)) =:= R)) of
            true -> true;
            false -> xa_be_a64_sw_restores_read_p(al_cdr(Rs), R)
        end
    end.

%% Drop dead caller-saved (`x0..x7`) rename restores whose destination is proven overwritten before read at `target-xs`.
% local
xa_be_a64_sw_prune_restores(Rs, TargetXs, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (TargetXs =:= nil orelse TargetXs =:= []) of
            true -> xa_append_fast(lists:reverse(Acc), Rs);
            false -> Ins = al_car(Rs),
            R1 = al_cdr(Rs),
            case ((al_car(Ins) =:= 'mov-rr') andalso
                (al_nth(1, Ins) >= 0) andalso
                (al_nth(1, Ins) =< 7) andalso
                (not al_truthy(xa_be_a64_sw_restores_read_p(R1, al_nth(1, Ins)))) andalso
                al_truthy(xa_be_a64_sw_reg_dead_at_p(TargetXs, al_nth(1, Ins)))) of
                true -> xa_be_a64_sw_prune_restores(R1, TargetXs, Acc);
                false -> xa_be_a64_sw_prune_restores(R1, TargetXs, al_cons(Ins, Acc))
            end
        end
    end.

%% Emit rewritten hoisted prefix, shared `.Lsw_*` / `.Lswp_*` direct, split, 2-way, inverted-split, and framed stubs.
%% If a `'framed` branch targets `rem-lbl` (with identical `restores`), it jumps directly to shared `fall-lbl` on `pro`.
xa_be_a64_sw_rewrite_pfx(Xs, Pro, RemLbl, FallLbl, FallRestores, FullRest, StubLblM, HrefM, Cmod, PfxAcc, StubsAcc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [lists:reverse(PfxAcc), lists:reverse(StubsAcc), HrefM, Cmod];
        false ->
            It = al_car(Xs),
            case (al_car(It) =:= 'sw-br') of
                true ->
                    BrIns = al_nth(1, It),
                    Tgt = al_nth(2, It),
                    Stub = al_nth(3, It),
                    Stag = case (is_list(Stub) andalso Stub =/= []) of
                        true -> al_car(Stub);
                        false -> nil
                    end,
                    Hc = maps:get(Tgt, HrefM, nil),
                    Href1 = case (Stag =:= framed) of
                        true -> HrefM;
                        false ->
                            al_put(HrefM, Tgt, case (Hc =:= nil orelse Hc =:= []) of
    true -> 1;
    false -> al_wrap((Hc + 1))
end)
                    end,
                    case (Stag =:= framed) of
                        true -> case ((not (RemLbl =:= nil orelse RemLbl =:= [])) andalso
                            (not (FallLbl =:= nil orelse FallLbl =:= [])) andalso
                            (al_nth(1, Stub) =:= RemLbl) andalso
                            (al_nth(2, Stub) =:= FallRestores)) of
                            true ->
                                xa_be_a64_sw_rewrite_pfx(
                                    al_cdr(Xs),
                                    Pro,
                                    RemLbl,
                                    FallLbl,
                                    FallRestores,
                                    FullRest,
                                    StubLblM,
                                    Href1,
                                    Cmod,
                                    al_cons(xa_be_a64_sw_retarget_br(BrIns, FallLbl), PfxAcc),
                                    StubsAcc
                                );
                            false ->
                                Lp = xa_cmod_label(".Lswp_", Cmod),
                                Plbl = al_car(Lp),
                                Cmod1 = al_cdr(Lp),
                                Rm1 = xa_be_a64_sw_prune_restores(
                                    al_nth(2, Stub),
                                    xa_be_a64_sw_find_lbl_tail(FullRest, al_nth(1, Stub)),
                                    nil
                                ),
                                St1 = al_cons([b, al_nth(1, Stub)], xa_rev_prepend(Rm1, xa_rev_prepend(Pro, al_cons([lbl, Plbl], StubsAcc)))),
                                xa_be_a64_sw_rewrite_pfx(
                                    al_cdr(Xs),
                                    Pro,
                                    RemLbl,
                                    FallLbl,
                                    FallRestores,
                                    FullRest,
                                    StubLblM,
                                    Href1,
                                    Cmod1,
                                    al_cons(xa_be_a64_sw_retarget_br(BrIns, Plbl), PfxAcc),
                                    St1
                                )
                        end;
                        false -> case (Stag =:= split) of
                            true -> Lp_1 = xa_cmod_label(".Lsw_", Cmod),
                            Slbl = al_car(Lp_1),
                            Cmod1_1 = al_cdr(Lp_1),
                            Lp2 = xa_cmod_label(".Lswp_", Cmod1_1),
                            Plbl_1 = al_car(Lp2),
                            Cmod2 = al_cdr(Lp2),
                            Rm1_1 = xa_be_a64_sw_prune_restores(
                                al_nth(5, Stub),
                                xa_be_a64_sw_find_lbl_tail(FullRest, al_nth(3, Stub)),
                                nil
                            ),
                            St1_1 = xa_rev_prepend(
                                al_nth(4, Stub),
                                al_cons(xa_be_a64_sw_retarget_br(al_nth(2, Stub), Plbl_1), xa_rev_prepend(al_nth(1, Stub), al_cons([lbl, Slbl], StubsAcc)))
                            ),
                            St2 = al_cons([b, al_nth(3, Stub)], xa_rev_prepend(Rm1_1, xa_rev_prepend(Pro, al_cons([lbl, Plbl_1], St1_1)))),
                            xa_be_a64_sw_rewrite_pfx(
                                al_cdr(Xs),
                                Pro,
                                RemLbl,
                                FallLbl,
                                FallRestores,
                                FullRest,
                                StubLblM,
                                Href1,
                                Cmod2,
                                al_cons(xa_be_a64_sw_retarget_br(BrIns, Slbl), PfxAcc),
                                St2
                            );
                            false -> case (Stag =:= exit2) of
                                true -> Lp_2 = xa_cmod_label(".Lsw_", Cmod),
                                Slbl_1 = al_car(Lp_2),
                                Cmod1_2 = al_cdr(Lp_2),
                                Em = xa_be_a64_sw_emit_steps(al_nth(1, Stub), Pro, Cmod1_2, #{}, [[lbl, Slbl_1]], StubsAcc),
                                St1_2 = xa_rev_prepend(al_nth(2, Stub), al_nth(0, Em)),
                                Sa1 = xa_append_fast(St1_2, al_nth(1, Em)),
                                xa_be_a64_sw_rewrite_pfx(
                                    al_cdr(Xs),
                                    Pro,
                                    RemLbl,
                                    FallLbl,
                                    FallRestores,
                                    FullRest,
                                    StubLblM,
                                    Href1,
                                    al_nth(2, Em),
                                    al_cons(xa_be_a64_sw_retarget_br(BrIns, Slbl_1), PfxAcc),
                                    Sa1
                                );
                                false -> case (Stag =:= 'inv-split') of
                                    true -> Lp_3 = xa_cmod_label(".Lsw_", Cmod),
                                    Slbl_2 = al_car(Lp_3),
                                    Cmod1_3 = al_cdr(Lp_3),
                                    Lp2_1 = xa_cmod_label(".Lswp_", Cmod1_3),
                                    Plbl_2 = al_car(Lp2_1),
                                    Cmod2_1 = al_cdr(Lp2_1),
                                    Rm1_2 = xa_be_a64_sw_prune_restores(
                                        al_nth(3, Stub),
                                        xa_be_a64_sw_find_lbl_tail(FullRest, al_nth(1, Stub)),
                                        nil
                                    ),
                                    Em_1 = xa_be_a64_sw_emit_steps(al_nth(2, Stub), Pro, Cmod2_1, #{}, [[lbl, Slbl_2]], StubsAcc),
                                    St1_3 = al_cons([b, Plbl_2], al_nth(0, Em_1)),
                                    Sa1_1 = xa_append_fast(St1_3, al_nth(1, Em_1)),
                                    Sa2 = al_cons([b, al_nth(1, Stub)], xa_rev_prepend(Rm1_2, xa_rev_prepend(Pro, al_cons([lbl, Plbl_2], Sa1_1)))),
                                    xa_be_a64_sw_rewrite_pfx(
                                        al_cdr(Xs),
                                        Pro,
                                        RemLbl,
                                        FallLbl,
                                        FallRestores,
                                        FullRest,
                                        StubLblM,
                                        Href1,
                                        al_nth(2, Em_1),
                                        al_cons(xa_be_a64_sw_retarget_br(BrIns, Slbl_2), PfxAcc),
                                        Sa2
                                    );
                                    false -> Key = al_cons(Tgt, Stub),
                                    case maps:is_key(Key, StubLblM) of
                                        true ->
                                            xa_be_a64_sw_rewrite_pfx(
                                                al_cdr(Xs),
                                                Pro,
                                                RemLbl,
                                                FallLbl,
                                                FallRestores,
                                                FullRest,
                                                StubLblM,
                                                Href1,
                                                Cmod,
                                                al_cons(xa_be_a64_sw_retarget_br(BrIns, maps:get(Key, StubLblM, nil)), PfxAcc),
                                                StubsAcc
                                            );
                                        false ->
                                            Lp_4 = xa_cmod_label(".Lsw_", Cmod),
                                            Slbl_3 = al_car(Lp_4),
                                            Cmod1_4 = al_cdr(Lp_4),
                                            St1_4 = xa_rev_prepend(Stub, al_cons([lbl, Slbl_3], StubsAcc)),
                                            xa_be_a64_sw_rewrite_pfx(
                                                al_cdr(Xs),
                                                Pro,
                                                RemLbl,
                                                FallLbl,
                                                FallRestores,
                                                FullRest,
                                                al_put(StubLblM, Key, Slbl_3),
                                                Href1,
                                                Cmod1_4,
                                                al_cons(xa_be_a64_sw_retarget_br(BrIns, Slbl_3), PfxAcc),
                                                St1_4
                                            )
                                    end
                                end
                            end
                        end
                    end;
                false ->
                    xa_be_a64_sw_rewrite_pfx(
                        al_cdr(Xs),
                        Pro,
                        RemLbl,
                        FallLbl,
                        FallRestores,
                        FullRest,
                        StubLblM,
                        HrefM,
                        Cmod,
                        al_cons(It, PfxAcc),
                        StubsAcc
                    )
            end
    end.

%% Build the set of original exit labels rendered completely dead after hoisting (all refs hoisted, no fall-in, no inner lbl).
xa_be_a64_sw_dead_lbls(Ks, HrefM, RefM, FallM, CleanM, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            L = al_car(Ks),
            Hc = maps:get(L, HrefM, nil),
            Rc = maps:get(L, RefM, nil),
            Eb = maps:get(L, CleanM, nil),
            xa_be_a64_sw_dead_lbls(
                al_cdr(Ks),
                HrefM,
                RefM,
                FallM,
                CleanM,
                case (al_truthy(xa_be_a64_peep_local_lbl_p(L)) andalso
                    (not maps:is_key(L, FallM)) andalso
                    (not (Eb =:= nil orelse Eb =:= [])) andalso
                    ((al_nth(0, Eb) =:= ret) orelse (al_nth(0, Eb) =:= tail) orelse (al_nth(0, Eb) =:= trap)) andalso
                    (not al_truthy(al_nth(4, Eb))) andalso
                    (not (Hc =:= nil orelse Hc =:= [])) andalso
                    (not (Rc =:= nil orelse Rc =:= [])) andalso
                    (Hc =:= Rc)) of
                    true -> al_put(Acc, L, true);
                    false -> Acc
                end
            )
    end.

%% Strip completely dead single-block exit bodies for labels in `dead-m` from `rem`, stopping before any other `(lbl ...)`.
xa_be_a64_sw_drop_dead_exits(Xs, DeadM, Skipping, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (al_truthy(Skipping) andalso (Op =:= lbl)) of
                true -> case maps:is_key(al_nth(1, Ins), DeadM) of
                    true -> xa_be_a64_sw_drop_dead_exits(al_cdr(Xs), DeadM, true, Acc);
                    false -> xa_be_a64_sw_drop_dead_exits(al_cdr(Xs), DeadM, nil, al_cons(Ins, Acc))
                end;
                false -> case al_truthy(Skipping) of
                    true -> IsEnd = ((Op =:= ret) orelse (Op =:= b) orelse (Op =:= 'b-far') orelse (Op =:= brk) orelse (Op =:= br)),
                    xa_be_a64_sw_drop_dead_exits(al_cdr(Xs), DeadM, (not al_truthy(IsEnd)), Acc);
                    false -> case ((Op =:= lbl) andalso maps:is_key(al_nth(1, Ins), DeadM)) of
                        true -> xa_be_a64_sw_drop_dead_exits(al_cdr(Xs), DeadM, true, Acc);
                        false -> xa_be_a64_sw_drop_dead_exits(al_cdr(Xs), DeadM, nil, al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% Scan a pure entry loop starting at `(lbl hdr)` up to `(b hdr)` (<= 32 pure ops, zero `x16`/`x17`/`x19..x28`),
%% returning `(list loop-insns int-lbl-m br-tgts)` or nil.
xa_be_a64_sw_scan_pure_loop(Xs, Hdr, K, IntM, Tgts, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (K > 32)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= b) andalso (al_nth(1, Ins) =:= Hdr)) of
                true -> [lists:reverse(al_cons(Ins, Acc)), IntM, Tgts];
                false -> case ((Op =:= lbl) andalso al_truthy(xa_be_a64_peep_local_lbl_p(al_nth(1, Ins)))) of
                    true -> xa_be_a64_sw_scan_pure_loop(
                        al_cdr(Xs),
                        Hdr,
                        al_wrap((K + 1)),
                        al_put(IntM, al_nth(1, Ins), true),
                        Tgts,
                        al_cons(Ins, Acc)
                    );
                    false -> case (not al_null(xa_be_a64_sw_br_info(Ins))) of
                        true -> Bi = xa_be_a64_sw_br_info(Ins),
                        Rr = al_nth(1, Bi),
                        Tgt = al_nth(2, Bi),
                        case ((not al_truthy(xa_be_a64_peep_local_lbl_p(Tgt))) orelse
                            ((Rr >= 0) andalso (not ((al_wrap((1 bsl (Rr band 63))) band 536805376) =:= 0)))) of
                            true -> nil;
                            false ->
                                xa_be_a64_sw_scan_pure_loop(
                                    al_cdr(Xs),
                                    Hdr,
                                    al_wrap((K + 1)),
                                    IntM,
                                    al_cons(Tgt, Tgts),
                                    al_cons(Ins, Acc)
                                )
                        end;
                        false -> Pi = xa_be_a64_sw_pure_info(Ins),
                        case ((not (Pi =:= nil orelse Pi =:= [])) andalso
                            ((al_car(Pi) band 536805376) =:= 0) andalso
                            ((al_cdr(Pi) band 536805376) =:= 0)) of
                            true -> xa_be_a64_sw_scan_pure_loop(al_cdr(Xs), Hdr, al_wrap((K + 1)), IntM, Tgts, al_cons(Ins, Acc));
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Find the instruction list immediately following `(lbl tgt)` in `xs`, or nil.
xa_be_a64_sw_find_lbl_tail(Xs, Tgt) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case ((al_car(al_car(Xs)) =:= lbl) andalso (al_nth(1, al_car(Xs)) =:= Tgt)) of
            true -> al_cdr(Xs);
            false -> xa_be_a64_sw_find_lbl_tail(al_cdr(Xs), Tgt)
        end
    end.

%% Classify every branch target of a pure entry loop into internal, frameless exit (direct, `'exit2`, or `'inv-split`),
%% or framed target (`<= 2`); returns `(list ok-p exit-stubs-m framed-lbls)` or nil.
xa_be_a64_sw_classify_loop_tgts(Tgts, IntM, Ex2M, FullRest, X16Ok, X17Ok, ExitM, FrM, FrCnt) ->
    case (Tgts =:= nil orelse Tgts =:= []) of
        true ->
            case ((al_len(ExitM) >= 1) andalso (FrCnt =< 2)) of
                true -> [true, ExitM, FrM];
                false -> nil
            end;
        false ->
            Tgt = al_car(Tgts),
            case (maps:is_key(Tgt, IntM) orelse maps:is_key(Tgt, ExitM) orelse maps:is_key(Tgt, FrM)) of
                true -> xa_be_a64_sw_classify_loop_tgts(al_cdr(Tgts), IntM, Ex2M, FullRest, X16Ok, X17Ok, ExitM, FrM, FrCnt);
                false -> case maps:is_key(Tgt, Ex2M) of
                    true -> St = xa_be_a64_sw_build_stub_r6(maps:get(Tgt, Ex2M, nil), #{}, nil, 536608768, nil, nil),
                    case (St =:= nil orelse St =:= []) of
                        true -> nil;
                        false ->
                            xa_be_a64_sw_classify_loop_tgts(
                                al_cdr(Tgts),
                                IntM,
                                Ex2M,
                                FullRest,
                                X16Ok,
                                X17Ok,
                                al_put(ExitM, Tgt, St),
                                FrM,
                                FrCnt
                            )
                    end;
                    false -> Ltail = case ((al_truthy(X16Ok) orelse al_truthy(xa_be_a64_sw_lbl_scratch_dead_p(FullRest, Tgt, 16))) andalso
                        (al_truthy(X17Ok) orelse al_truthy(xa_be_a64_sw_lbl_scratch_dead_p(FullRest, Tgt, 17)))) of
                        true -> xa_be_a64_sw_find_lbl_tail(FullRest, Tgt);
                        false -> nil
                    end,
                    Inv = case (Ltail =:= nil orelse Ltail =:= []) of
                        true -> nil;
                        false -> xa_be_a64_sw_parse_inv_split(Tgt, Ltail, 0, nil, nil, 0, Ex2M)
                    end,
                    InvSt = case (Inv =:= nil orelse Inv =:= []) of
                        true -> nil;
                        false -> xa_be_a64_sw_build_stub_r6(Inv, #{}, nil, 536608768, nil, nil)
                    end,
                    case (not (InvSt =:= nil orelse InvSt =:= [])) of
                        true -> xa_be_a64_sw_classify_loop_tgts(
                            al_cdr(Tgts),
                            IntM,
                            Ex2M,
                            FullRest,
                            X16Ok,
                            X17Ok,
                            al_put(ExitM, Tgt, InvSt),
                            FrM,
                            FrCnt
                        );
                        false -> case ((FrCnt < 2) andalso (not (Ltail =:= nil orelse Ltail =:= []))) of
                            true -> xa_be_a64_sw_classify_loop_tgts(
                                al_cdr(Tgts),
                                IntM,
                                Ex2M,
                                FullRest,
                                X16Ok,
                                X17Ok,
                                ExitM,
                                al_put(FrM, Tgt, true),
                                al_wrap((FrCnt + 1))
                            );
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Allocate fresh `.Lswl_*`/`.Lsw_*`/`.Lswp_*` labels for a cloned pure entry loop.
xa_be_a64_sw_alloc_lbl_map(Ks, Pfx, Cmod, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(M, Cmod);
        false ->
            Lp = xa_cmod_label(Pfx, Cmod),
            Nl = al_car(Lp),
            xa_be_a64_sw_alloc_lbl_map(al_cdr(Ks), Pfx, al_cdr(Lp), al_put(M, al_car(Ks), Nl))
    end.

%% Rewrite labels and branch targets inside a cloned pure entry loop using `lmap`.
xa_be_a64_sw_clone_loop_insns(Xs, Lmap, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= lbl) of
                true -> xa_be_a64_sw_clone_loop_insns(
                    al_cdr(Xs),
                    Lmap,
                    al_cons([lbl, maps:get(al_nth(1, Ins), Lmap, nil)], Acc)
                );
                false -> case (Op =:= b) of
                    true -> xa_be_a64_sw_clone_loop_insns(
                        al_cdr(Xs),
                        Lmap,
                        al_cons([b, maps:get(al_nth(1, Ins), Lmap, nil)], Acc)
                    );
                    false -> case (not al_null(xa_be_a64_sw_br_info(Ins))) of
                        true -> Tgt = al_nth(2, xa_be_a64_sw_br_info(Ins)),
                        xa_be_a64_sw_clone_loop_insns(
                            al_cdr(Xs),
                            Lmap,
                            al_cons(xa_be_a64_sw_retarget_br(Ins, maps:get(Tgt, Lmap, nil)), Acc)
                        );
                        false -> xa_be_a64_sw_clone_loop_insns(al_cdr(Xs), Lmap, al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% Emit frameless exit stubs (flat, `'exit2`, or `'inv-split`) for a cloned pure entry loop; returns `(cons insns cmod)`.
xa_be_a64_sw_emit_loop_exits(Ks, ExitM, Lmap, Pro, Cmod, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(lists:reverse(Acc), Cmod);
        false ->
            K = al_car(Ks),
            Slbl = maps:get(K, Lmap, nil),
            Stub = maps:get(K, ExitM, nil),
            Stag = case (is_list(Stub) andalso Stub =/= []) of
                true -> al_car(Stub);
                false -> nil
            end,
            case (Stag =:= exit2) of
                true -> Em = xa_be_a64_sw_emit_steps(al_nth(1, Stub), Pro, Cmod, #{}, [[lbl, Slbl]], Acc),
                St1 = xa_rev_prepend(al_nth(2, Stub), al_nth(0, Em)),
                Sa1 = xa_append_fast(St1, al_nth(1, Em)),
                xa_be_a64_sw_emit_loop_exits(al_cdr(Ks), ExitM, Lmap, Pro, al_nth(2, Em), Sa1);
                false -> case (Stag =:= 'inv-split') of
                    true -> Steps = al_nth(2, Stub),
                    S0 = al_car(Steps),
                    Inv0 = case ((is_list(S0) andalso S0 =/= []) andalso
                        al_pairp(al_cdr(Steps)) andalso
                        al_pairp(al_nth(2, S0)) andalso
                        (not (al_car(al_nth(2, S0)) =:= exit2)) andalso
                        (xa_list_len(al_nth(2, S0)) =< 4)) of
                        true -> xa_be_a64_peep_invert_br(al_nth(1, S0), 0);
                        false -> nil
                    end,
                    case (not (Inv0 =:= nil orelse Inv0 =:= [])) of
                        true ->
                            Lp1 = xa_cmod_label(".Lsw_", Cmod),
                            Rlbl = al_car(Lp1),
                            Lp2 = xa_cmod_label(".Lswp_", al_cdr(Lp1)),
                            Plbl = al_car(Lp2),
                            Em_1 = xa_be_a64_sw_emit_steps(al_cdr(Steps), Pro, al_cdr(Lp2), #{}, [[lbl, Rlbl]], Acc),
                            Fast = xa_rev_prepend(
                                al_nth(2, S0),
                                al_cons(xa_be_a64_sw_retarget_br(Inv0, Rlbl), xa_rev_prepend(al_nth(0, S0), [[lbl, Slbl]]))
                            ),
                            RestB = al_cons([b, Plbl], al_nth(0, Em_1)),
                            Sa1_1 = xa_append_fast(RestB, xa_append_fast(Fast, al_nth(1, Em_1))),
                            Sa2 = al_cons([b, al_nth(1, Stub)], xa_rev_prepend(Pro, al_cons([lbl, Plbl], Sa1_1))),
                            xa_be_a64_sw_emit_loop_exits(al_cdr(Ks), ExitM, Lmap, Pro, al_nth(2, Em_1), Sa2);
                        false ->
                            Lp2_1 = xa_cmod_label(".Lswp_", Cmod),
                            Plbl_1 = al_car(Lp2_1),
                            Em_2 = xa_be_a64_sw_emit_steps(Steps, Pro, al_cdr(Lp2_1), #{}, [[lbl, Slbl]], Acc),
                            St1_1 = al_cons([b, Plbl_1], al_nth(0, Em_2)),
                            Sa1_2 = xa_append_fast(St1_1, al_nth(1, Em_2)),
                            Sa2_1 = al_cons([b, al_nth(1, Stub)], xa_rev_prepend(Pro, al_cons([lbl, Plbl_1], Sa1_2))),
                            xa_be_a64_sw_emit_loop_exits(al_cdr(Ks), ExitM, Lmap, Pro, al_nth(2, Em_2), Sa2_1)
                    end;
                    false -> xa_be_a64_sw_emit_loop_exits(
                        al_cdr(Ks),
                        ExitM,
                        Lmap,
                        Pro,
                        Cmod,
                        xa_rev_prepend(Stub, al_cons([lbl, Slbl], Acc))
                    )
                end
            end
    end.

%% Emit framed transition stubs `<pro>; (b L_fr)` for a cloned pure entry loop.
xa_be_a64_sw_emit_loop_frs(Ks, Pro, Lmap, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Ks),
            xa_be_a64_sw_emit_loop_frs(
                al_cdr(Ks),
                Pro,
                Lmap,
                al_cons([b, K], xa_rev_prepend(Pro, al_cons([lbl, maps:get(K, Lmap, nil)], Acc)))
            )
    end.

%% Pure entry-loop frameless shrink-wrap (for flat-list loops like `bm-count-list`): clones a pure caller-saved-only
%% entry loop before `pro`, exiting framelessly on base cases and materializing `pro` lazily on the first framed branch.
xa_be_a64_sw_try_pure_loop(PrePro, Pro, Rest, Ex2M, X16Ok, X17Ok, Cmod) ->
    case ((Rest =:= nil orelse Rest =:= []) orelse
        (not (al_car(al_car(Rest)) =:= lbl)) orelse
        (not al_truthy(xa_be_a64_peep_local_lbl_p(al_nth(1, al_car(Rest))))) orelse
        (xa_list_len(Pro) > 16)) of
        true -> nil;
        false ->
            Hdr = al_nth(1, al_car(Rest)),
            Sc = xa_be_a64_sw_scan_pure_loop(al_cdr(Rest), Hdr, 0, al_put(#{}, Hdr, true), nil, [al_car(Rest)]),
            case (Sc =:= nil orelse Sc =:= []) of
                true -> nil;
                false ->
                    Cl = xa_be_a64_sw_classify_loop_tgts(al_nth(2, Sc), al_nth(1, Sc), Ex2M, Rest, X16Ok, X17Ok, #{}, #{}, 0),
                    case (Cl =:= nil orelse Cl =:= []) of
                        true -> nil;
                        false ->
                            ExitM = al_nth(1, Cl),
                            FrM = al_nth(2, Cl),
                            R1 = xa_be_a64_sw_alloc_lbl_map(maps:keys(al_nth(1, Sc)), ".Lswl_", Cmod, #{}),
                            R2 = xa_be_a64_sw_alloc_lbl_map(maps:keys(ExitM), ".Lsw_", al_cdr(R1), al_car(R1)),
                            R3 = xa_be_a64_sw_alloc_lbl_map(maps:keys(FrM), ".Lswp_", al_cdr(R2), al_car(R2)),
                            Lmap = al_car(R3),
                            Cloop = xa_be_a64_sw_clone_loop_insns(al_nth(0, Sc), Lmap, nil),
                            ExPr = xa_be_a64_sw_emit_loop_exits(maps:keys(ExitM), ExitM, Lmap, Pro, al_cdr(R3), nil),
                            FrInsns = xa_be_a64_sw_emit_loop_frs(maps:keys(FrM), Pro, Lmap, nil),
                            Ir1 = xa_append_fast(
                                PrePro,
                                xa_append_fast(Cloop, xa_append_fast(al_car(ExPr), xa_append_fast(Rest, FrInsns)))
                            ),
                            al_cons(Ir1, al_cdr(ExPr))
                    end
            end
    end.

%% Verify a framed function has no escaping `x29` addresses, no `[sp, ...]` outgoing arg stores, and at least one SV `bl`
%% candidate for sibling tail-call optimization.
xa_be_a64_tco_fn_ok_p(Xs, SvM, HasCand) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> HasCand;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case Op of
                bl -> Tgt = al_nth(1, Ins),
                case (is_list(Tgt) andalso al_truthy(xa_be_a64_str_pfx_p(Tgt, "rt_acr_"))) of
                    true -> nil;
                    false ->
                        Cand = case is_list(Tgt) of
                            true ->
                                case (not al_truthy(xa_be_a64_peep_noreturn_trap_p(Tgt))) of
                                    true ->
                                        case xa_be_a64_peep_rt_sv_p(Tgt) of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                ((not (SvM =:= nil orelse SvM =:= [])) andalso
                                                    (not (SvM =:= true)) andalso
                                                    maps:is_key(Tgt, SvM))
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        xa_be_a64_tco_fn_ok_p(
                            al_cdr(Xs),
                            SvM,
                            case HasCand of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Cand end
                        )
                end;
                AlCase_1 when AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'adds-i'; AlCase_1 =:= 'subs-i'; AlCase_1 =:= 'adds-i12'; AlCase_1 =:= 'subs-i12' -> case (al_nth(2, Ins) =:= 29) of
                    true -> nil;
                    false -> xa_be_a64_tco_fn_ok_p(al_cdr(Xs), SvM, HasCand)
                end;
                AlCase_2 when AlCase_2 =:= 'add-r'; AlCase_2 =:= 'sub-r'; AlCase_2 =:= 'adds-r'; AlCase_2 =:= 'subs-r'; AlCase_2 =:= 'add-ext'; AlCase_2 =:= 'sub-ext'; AlCase_2 =:= 'add-r-lsl'; AlCase_2 =:= 'add-r-lsr'; AlCase_2 =:= 'add-r-asr'; AlCase_2 =:= 'sub-r-lsl'; AlCase_2 =:= 'sub-r-lsr'; AlCase_2 =:= 'sub-r-asr'; AlCase_2 =:= 'ldr-rx'; AlCase_2 =:= 'ldr-rw'; AlCase_2 =:= 'ldrsw-rx'; AlCase_2 =:= 'ldr-rh'; AlCase_2 =:= 'ldrsh-rx'; AlCase_2 =:= 'ldr-rb'; AlCase_2 =:= 'ldrsb-rx'; AlCase_2 =:= 'ldr-rd'; AlCase_2 =:= 'ldr-rs'; AlCase_2 =:= 'ldr-rq'; AlCase_2 =:= 'str-rx'; AlCase_2 =:= 'str-rw'; AlCase_2 =:= 'str-rh'; AlCase_2 =:= 'str-rb'; AlCase_2 =:= 'str-rd'; AlCase_2 =:= 'str-rs'; AlCase_2 =:= 'str-rq' -> case ((al_nth(2, Ins) =:= 29) orelse
                    (al_nth(3, Ins) =:= 29) orelse
                    (al_nth(2, Ins) =:= 31) orelse
                    (al_nth(3, Ins) =:= 31)) of
                    true -> nil;
                    false -> xa_be_a64_tco_fn_ok_p(al_cdr(Xs), SvM, HasCand)
                end;
                'mov-rr' -> case ((al_nth(2, Ins) =:= 29) andalso (not (al_nth(1, Ins) =:= 31))) of
                    true -> nil;
                    false -> xa_be_a64_tco_fn_ok_p(al_cdr(Xs), SvM, HasCand)
                end;
                AlCase_3 when AlCase_3 =:= 'str-x'; AlCase_3 =:= 'stur-x'; AlCase_3 =:= 'str-w'; AlCase_3 =:= 'stur-w'; AlCase_3 =:= 'str-h'; AlCase_3 =:= 'stur-h'; AlCase_3 =:= 'str-b'; AlCase_3 =:= 'stur-b'; AlCase_3 =:= 'str-d'; AlCase_3 =:= 'stur-d'; AlCase_3 =:= 'str-s'; AlCase_3 =:= 'stur-s'; AlCase_3 =:= 'str-q'; AlCase_3 =:= 'stur-q' -> case (al_nth(2, Ins) =:= 31) of
                    true -> nil;
                    false -> xa_be_a64_tco_fn_ok_p(al_cdr(Xs), SvM, HasCand)
                end;
                AlCase_4 when AlCase_4 =:= 'stp-off'; AlCase_4 =:= 'stp-d-off'; AlCase_4 =:= 'stp-q-off' -> case (al_nth(3, Ins) =:= 31) of
                    true -> nil;
                    false -> xa_be_a64_tco_fn_ok_p(al_cdr(Xs), SvM, HasCand)
                end;
                _ -> xa_be_a64_tco_fn_ok_p(al_cdr(Xs), SvM, HasCand)
            end
    end.

%% Parse a canonical framed epilogue `[optional str xzr,[x28,#224]]; 0..8 cs restores; mov sp,x29; ldp x29,x30; ret`
%% (or 1-hop `b L_epi` via `epi-m`), returning `(cons forward-epi-without-ret-or-mvclr tail)` or nil.
xa_be_a64_tco_match_epi(Xs, Nrest, SeenClr, EpiM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((not al_truthy(SeenClr)) andalso (Nrest =:= 0) andalso (Ins =:= ['str-x', 31, 28, 224])) of
                true -> xa_be_a64_tco_match_epi(al_cdr(Xs), Nrest, true, EpiM, Acc);
                false -> case ((Nrest < 8) andalso
                    (Op =:= 'ldur-x') andalso
                    (al_nth(2, Ins) =:= 29) andalso
                    (al_nth(3, Ins) < 0) andalso
                    (al_nth(1, Ins) >= 19) andalso
                    (al_nth(1, Ins) =< 25)) of
                    true -> xa_be_a64_tco_match_epi(al_cdr(Xs), al_wrap((Nrest + 1)), SeenClr, EpiM, al_cons(Ins, Acc));
                    false -> case ((Nrest < 8) andalso
                        (Op =:= 'ldp-off') andalso
                        (al_nth(3, Ins) =:= 29) andalso
                        (al_nth(4, Ins) < 0) andalso
                        (al_nth(1, Ins) >= 19) andalso
                        (al_nth(1, Ins) =< 25) andalso
                        (al_nth(2, Ins) >= 19) andalso
                        (al_nth(2, Ins) =< 25)) of
                        true -> xa_be_a64_tco_match_epi(al_cdr(Xs), al_wrap((Nrest + 1)), SeenClr, EpiM, al_cons(Ins, Acc));
                        false -> case ((Nrest < 8) andalso
                            (Op =:= 'ldur-d') andalso
                            (al_nth(2, Ins) =:= 29) andalso
                            (al_nth(3, Ins) < 0) andalso
                            (al_nth(1, Ins) >= 8) andalso
                            (al_nth(1, Ins) =< 15)) of
                            true -> xa_be_a64_tco_match_epi(al_cdr(Xs), al_wrap((Nrest + 1)), SeenClr, EpiM, al_cons(Ins, Acc));
                            false -> case ((Nrest < 8) andalso
                                (Op =:= 'ldp-d-off') andalso
                                (al_nth(3, Ins) =:= 29) andalso
                                (al_nth(4, Ins) < 0) andalso
                                (al_nth(1, Ins) >= 8) andalso
                                (al_nth(1, Ins) =< 15) andalso
                                (al_nth(2, Ins) >= 8) andalso
                                (al_nth(2, Ins) =< 15)) of
                                true -> xa_be_a64_tco_match_epi(al_cdr(Xs), al_wrap((Nrest + 1)), SeenClr, EpiM, al_cons(Ins, Acc));
                                false -> case ((Ins =:= ['mov-rr', 31, 29]) andalso
                                    al_pairp(al_cdr(Xs)) andalso
                                    (al_nth(1, Xs) =:= ['ldp-post', 29, 30, 31, 2]) andalso
                                    al_pairp(al_cdr(al_cdr(Xs))) andalso
                                    (al_car(al_nth(2, Xs)) =:= ret)) of
                                    true -> al_cons(lists:reverse([['ldp-post', 29, 30, 31, 2] | al_cons(['mov-rr', 31, 29], Acc)]), al_cdr(al_cdr(al_cdr(Xs))));
                                    false -> case ((Nrest =:= 0) andalso
                                        (Op =:= b) andalso
                                        (not (EpiM =:= nil orelse EpiM =:= [])) andalso
                                        maps:is_key(al_nth(1, Ins), EpiM)) of
                                        true -> al_cons(maps:get(al_nth(1, Ins), EpiM, nil), al_cdr(Xs));
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Collect local shared-epilogue labels (`L -> forward-epi-insns`) for sibling TCO.
xa_be_a64_tco_collect_epis(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false ->
            Ins = al_car(Xs),
            case ((al_car(Ins) =:= lbl) andalso al_truthy(xa_be_a64_peep_local_lbl_p(al_nth(1, Ins)))) of
                true ->
                    Ep = xa_be_a64_tco_match_epi(al_cdr(Xs), 0, nil, nil, nil),
                    xa_be_a64_tco_collect_epis(
                        al_cdr(Xs),
                        case (Ep =:= nil orelse Ep =:= []) of
                            true -> M;
                            false -> al_put(M, al_nth(1, Ins), al_car(Ep))
                        end
                    );
                false -> xa_be_a64_tco_collect_epis(al_cdr(Xs), M)
            end
    end.

%% Rewrite `bl sv-callee; [str xzr,[x28,#224]]; <epi>; ret` into `<epi>; b sv-callee`.
xa_be_a64_tco_rewrite(Xs, SvM, EpiM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            case ((al_car(Ins) =:= bl) andalso
                al_truthy(begin
                    Tgt = al_nth(1, Ins),
                    case is_list(Tgt) of
                        true ->
                            case (not al_truthy(xa_be_a64_peep_noreturn_trap_p(Tgt))) of
                                true ->
                                    case xa_be_a64_peep_rt_sv_p(Tgt) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            ((not (SvM =:= nil orelse SvM =:= [])) andalso
                                                (not (SvM =:= true)) andalso
                                                maps:is_key(Tgt, SvM))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
                end)) of
                true ->
                    Ep = xa_be_a64_tco_match_epi(al_cdr(Xs), 0, nil, EpiM, nil),
                    case (Ep =:= nil orelse Ep =:= []) of
                        true -> xa_be_a64_tco_rewrite(al_cdr(Xs), SvM, EpiM, al_cons(Ins, Acc));
                        false ->
                            xa_be_a64_tco_rewrite(
                                al_cdr(Ep),
                                SvM,
                                EpiM,
                                al_cons([b, al_nth(1, Ins)], xa_rev_prepend(al_car(Ep), Acc))
                            )
                    end;
                false -> xa_be_a64_tco_rewrite(al_cdr(Xs), SvM, EpiM, al_cons(Ins, Acc))
            end
    end.

%% Sibling tail-call optimization for framed non-profiled functions without escaping `x29` or stack args:
%% turns `bl sv-callee; [str xzr,[x28,#224]]; <canonical epilogue>; ret` into `<canonical epilogue>; b sv-callee`.
xa_be_a64_peep_sibling_tco(Ir, Fr, HasFpGetP, SvM) ->
    case ((Ir =:= nil orelse Ir =:= []) orelse
        al_truthy(xa_be_a64_fr_frameless_p(Fr)) orelse
        (not al_null(xa_be_a64_fr_prof_fid(Fr))) orelse
        (xa_be_a64_fr_alloca_base(Fr) < 0) orelse
        al_truthy(HasFpGetP)) of
        true -> Ir;
        false -> case (not al_truthy(xa_be_a64_tco_fn_ok_p(Ir, SvM, nil))) of
            true -> Ir;
            false -> EpiM = xa_be_a64_tco_collect_epis(Ir, #{}),
            xa_be_a64_tco_rewrite(Ir, SvM, EpiM, nil)
        end
    end.

%% Identify cold slow-path runtime helpers eligible for cold-call frameless hot-path shrink-wrapping.
xa_be_a64_ccsw_cold_callee_p(Lbl) ->
    (is_list(Lbl) andalso
        (al_len(Lbl) >= 6) andalso
        (al_at(Lbl, 0) =:= 114) andalso
        (al_at(Lbl, 1) =:= 116) andalso
        (al_at(Lbl, 2) =:= 95) andalso
        ((Lbl =:= "rt_b_char_code_at") orelse
            (Lbl =:= "rt_b_vec_ref") orelse
            (Lbl =:= "rt_b_string_ref") orelse
            (Lbl =:= "rt_alloc") orelse
            (Lbl =:= "rt_alloc_slow") orelse
            (Lbl =:= "rt_alloc_big") orelse
            (Lbl =:= "rt_add2") orelse
            (Lbl =:= "rt_sub2") orelse
            (Lbl =:= "rt_mul2") orelse
            (Lbl =:= "rt_div2") orelse
            (Lbl =:= "rt_add2_fold") orelse
            (Lbl =:= "rt_sub2_fold") orelse
            (Lbl =:= "rt_mul2_fold") orelse
            (Lbl =:= "rt_mod2") orelse
            (Lbl =:= "rt_neg") orelse
            (Lbl =:= "rt_cmp") orelse
            (Lbl =:= "rt_b_lt") orelse
            (Lbl =:= "rt_b_gt") orelse
            (Lbl =:= "rt_b_le") orelse
            (Lbl =:= "rt_b_ge") orelse
            (Lbl =:= "rt_b_num_eq") orelse
            (Lbl =:= "rt_b_at") orelse
            (Lbl =:= "rt_rem_slot") orelse
            (Lbl =:= "rt_b_bytes_skip_ws") orelse
            (Lbl =:= "rt_b_bytes_scan_atom") orelse
            (Lbl =:= "rt_b_bytes_find_byte") orelse
            (Lbl =:= "rt_b_error"))).

%% True if `ins` reads NZCV flags.
xa_be_a64_ccsw_reads_flags_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cset; AlCase_1 =:= csel; AlCase_1 =:= csinc; AlCase_1 =:= csinv; AlCase_1 =:= csneg; AlCase_1 =:= 'ccmp-i'; AlCase_1 =:= 'fcsel-d' -> true;
        _ -> nil
    end.

%% Check whether straight-line `xs` reads `x16` or `x17` before defining it, or reads NZCV before defining it.
xa_be_a64_ccsw_setup_ok_p(Xs, D16, D17, Df) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((not al_truthy(Df)) andalso al_truthy(xa_be_a64_ccsw_reads_flags_p(Ins))) of
                true -> nil;
                false -> case ((not al_truthy(D16)) andalso (not al_truthy(xa_be_a64_peep_not_reads_gpr_p(Ins, 16)))) of
                    true -> nil;
                    false -> case ((not al_truthy(D17)) andalso (not al_truthy(xa_be_a64_peep_not_reads_gpr_p(Ins, 17)))) of
                        true -> nil;
                        false -> xa_be_a64_ccsw_setup_ok_p(
                            al_cdr(Xs),
                            case D16 of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xa_be_a64_peep_kills_gpr_p(Ins, 16)
                            end,
                            case D17 of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xa_be_a64_peep_kills_gpr_p(Ins, 17)
                            end,
                            case Df of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    xa_be_a64_peep_flag_sink_p(Op)
                            end
                        )
                    end
                end
            end
    end.

%% Split a cold block starting right after `(lbl L_cold)` into a cold-block spec:
%% - `(list 'trap lbl setup callee rest-after)` for noreturn trap blocks, or
%% - `(list 'cold lbl setup callee post term-ins uses-fp-p rest-after)` for single cold-call blocks, or nil.
xa_be_a64_ccsw_parse_cold_blk(Lbl, Xs, SeenBl, SetupRev, Callee, PostRev, UsesFp, K) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (K > 26)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case (Op =:= lbl) of
                true -> nil;
                false -> case ((not al_truthy(SeenBl)) andalso (Op =:= bl)) of
                    true -> Tgt = al_nth(1, Ins),
                    case ((not al_truthy(UsesFp)) andalso
                        al_truthy(xa_be_a64_peep_noreturn_trap_p(Tgt)) andalso
                        (is_list(R1) andalso R1 =/= []) andalso
                        (al_car(al_car(R1)) =:= brk)) of
                        true -> case al_truthy(xa_be_a64_ccsw_setup_ok_p(lists:reverse(SetupRev), nil, nil, nil)) of
                            true -> [trap, Lbl, lists:reverse(SetupRev), Tgt, al_cdr(R1)];
                            false -> nil
                        end;
                        false -> case al_truthy(xa_be_a64_ccsw_cold_callee_p(Tgt)) of
                            true -> Setup = lists:reverse(SetupRev),
                            case al_truthy(xa_be_a64_ccsw_setup_ok_p(Setup, nil, nil, nil)) of
                                true -> xa_be_a64_ccsw_parse_cold_blk(Lbl, R1, true, Setup, Tgt, nil, UsesFp, al_wrap((K + 1)));
                                false -> nil
                            end;
                            false -> nil
                        end
                    end;
                    false -> case (al_truthy(SeenBl) andalso
                        (Op =:= b) andalso
                        al_truthy(xa_be_a64_peep_local_lbl_p(al_nth(1, Ins)))) of
                        true -> [cold, Lbl, SetupRev, Callee, lists:reverse(PostRev), Ins, UsesFp, R1];
                        false -> case (al_truthy(SeenBl) andalso
                            (Ins =:= ['mov-rr', 31, 29]) andalso
                            (is_list(R1) andalso R1 =/= []) andalso
                            (al_car(R1) =:= ['ldp-post', 29, 30, 31, 2]) andalso
                            al_pairp(al_cdr(R1)) andalso
                            ((al_car(al_nth(1, R1)) =:= ret) orelse
                                ((al_car(al_nth(1, R1)) =:= b) andalso
                                    (not al_truthy(xa_be_a64_peep_local_lbl_p(al_nth(1, al_nth(1, R1)))))))) of
                            true -> [cold, Lbl, SetupRev, Callee, lists:reverse(PostRev), al_nth(1, R1), UsesFp, al_cdr(al_cdr(R1))];
                            false -> case al_truthy(case Op of
                                AlCase_1 when AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= br; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= ret; AlCase_1 =:= brk; AlCase_1 =:= svc; AlCase_1 =:= 'stp-pre'; AlCase_1 =:= 'ldp-post' -> true;
                                _ -> nil
                            end) of
                                true -> nil;
                                false -> case (not al_truthy(xa_be_a64_rcs_known_op_p(Op))) of
                                    true -> nil;
                                    false -> case ((Op =:= 'adr-lbl') andalso al_truthy(xa_be_a64_peep_local_lbl_p(al_nth(2, Ins)))) of
                                        true -> nil;
                                        false -> case (al_truthy(SeenBl) andalso
                                            (Op =:= 'ldur-x') andalso
                                            (al_nth(2, Ins) =:= 29) andalso
                                            (al_nth(1, Ins) >= 19) andalso
                                            (al_nth(1, Ins) =< 25)) of
                                            true -> xa_be_a64_ccsw_parse_cold_blk(Lbl, R1, true, SetupRev, Callee, PostRev, UsesFp, al_wrap((K + 1)));
                                            false -> case (al_truthy(SeenBl) andalso
                                                (Op =:= 'ldp-off') andalso
                                                (al_nth(3, Ins) =:= 29) andalso
                                                (al_nth(1, Ins) >= 19) andalso
                                                (al_nth(1, Ins) =< 25) andalso
                                                (al_nth(2, Ins) >= 19) andalso
                                                (al_nth(2, Ins) =< 25)) of
                                                true -> xa_be_a64_ccsw_parse_cold_blk(Lbl, R1, true, SetupRev, Callee, PostRev, UsesFp, al_wrap((K + 1)));
                                                false -> case al_truthy(xa_be_a64_rcs_uses_fp_sp_lr_p(Ins)) of
                                                    true -> case ((((Op =:= 'stur-x') orelse (Op =:= 'ldur-x')) andalso
                                                            (al_nth(2, Ins) =:= 29) andalso
                                                            (al_nth(3, Ins) < -8) andalso
                                                            (al_nth(1, Ins) < 29)) orelse
                                                        (((Op =:= 'stp-off') orelse (Op =:= 'ldp-off')) andalso
                                                            (al_nth(3, Ins) =:= 29) andalso
                                                            (al_nth(4, Ins) < -1) andalso
                                                            (al_nth(1, Ins) < 29) andalso
                                                            (al_nth(2, Ins) < 29))) of
                                                        true ->
                                                            xa_be_a64_ccsw_parse_cold_blk(
                                                                Lbl,
                                                                R1,
                                                                SeenBl,
                                                                case al_truthy(SeenBl) of
                                                                    true -> SetupRev;
                                                                    false -> al_cons(Ins, SetupRev)
                                                                end,
                                                                Callee,
                                                                case al_truthy(SeenBl) of
                                                                    true -> al_cons(Ins, PostRev);
                                                                    false -> PostRev
                                                                end,
                                                                true,
                                                                al_wrap((K + 1))
                                                            );
                                                        false -> nil
                                                    end;
                                                    false -> case ((not al_truthy(SeenBl)) andalso
                                                        (not (((xa_be_a64_peep_live_ud(Ins, 0, 0, nil) bsr 29) band 66584576) =:= 0))) of
                                                        true -> nil;
                                                        false ->
                                                            xa_be_a64_ccsw_parse_cold_blk(
                                                                Lbl,
                                                                R1,
                                                                SeenBl,
                                                                case al_truthy(SeenBl) of
                                                                    true -> SetupRev;
                                                                    false -> al_cons(Ins, SetupRev)
                                                                end,
                                                                Callee,
                                                                case al_truthy(SeenBl) of
                                                                    true -> al_cons(Ins, PostRev);
                                                                    false -> PostRev
                                                                end,
                                                                UsesFp,
                                                                al_wrap((K + 1))
                                                            )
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
            end
    end.

%% Skip a canonical framed hot epilogue `0..8 cs restores; mov sp,x29; ldp x29,x30; (ret | b ext)`,
%% returning `(cons term-ins tail)` or nil.
xa_be_a64_ccsw_match_hot_epi(Xs, Nrest) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Nrest < 8) andalso
                (Op =:= 'ldur-x') andalso
                (al_nth(2, Ins) =:= 29) andalso
                (al_nth(3, Ins) < 0) andalso
                (al_nth(1, Ins) >= 19) andalso
                (al_nth(1, Ins) =< 25)) of
                true -> xa_be_a64_ccsw_match_hot_epi(al_cdr(Xs), al_wrap((Nrest + 1)));
                false -> case ((Nrest < 8) andalso
                    (Op =:= 'ldp-off') andalso
                    (al_nth(3, Ins) =:= 29) andalso
                    (al_nth(4, Ins) < 0) andalso
                    (al_nth(1, Ins) >= 19) andalso
                    (al_nth(1, Ins) =< 25) andalso
                    (al_nth(2, Ins) >= 19) andalso
                    (al_nth(2, Ins) =< 25)) of
                    true -> xa_be_a64_ccsw_match_hot_epi(al_cdr(Xs), al_wrap((Nrest + 1)));
                    false -> case ((Ins =:= ['mov-rr', 31, 29]) andalso
                        al_pairp(al_cdr(Xs)) andalso
                        (al_nth(1, Xs) =:= ['ldp-post', 29, 30, 31, 2]) andalso
                        al_pairp(al_cdr(al_cdr(Xs))) andalso
                        al_truthy(begin
                            Tm = al_nth(2, Xs),
                            ((al_car(Tm) =:= ret) orelse
                                ((al_car(Tm) =:= b) andalso (not al_truthy(xa_be_a64_peep_local_lbl_p(al_nth(1, Tm))))))
                        end)) of
                        true -> al_cons(al_nth(2, Xs), al_cdr(al_cdr(al_cdr(Xs))));
                        false -> nil
                    end
                end
            end
    end.

%% Partition `rest` into hot items (ordinary insns + `'epi-term` stripped epilogues + `'cold-blk` specs),
%% returning `(list ok-p items-rev n-cold any-cold-fp)` or `(list nil nil 0 nil)`.
xa_be_a64_ccsw_partition(Xs, PrevTerm, NCold, AnyFp, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [((NCold >= 1) andalso (NCold =< 12)), lists:reverse(Acc), NCold, AnyFp];
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case (not al_truthy(xa_be_a64_rcs_known_op_p(Op))) of
                true -> [nil, nil, 0, nil];
                false -> case ((Op =:= blr) orelse
                    (Op =:= br) orelse
                    (Op =:= svc) orelse
                    (Op =:= 'stp-pre') orelse
                    (Op =:= 'ldp-post')) of
                    true -> [nil, nil, 0, nil];
                    false -> case ((Op =:= 'adr-lbl') andalso al_truthy(xa_be_a64_peep_local_lbl_p(al_nth(2, Ins)))) of
                        true -> [nil, nil, 0, nil];
                        false -> case (al_truthy(PrevTerm) andalso
                            (Op =:= lbl) andalso
                            al_truthy(xa_be_a64_peep_local_lbl_p(al_nth(1, Ins)))) of
                            true -> Cb = xa_be_a64_ccsw_parse_cold_blk(al_nth(1, Ins), R1, nil, nil, nil, nil, nil, 0),
                            case (not (Cb =:= nil orelse Cb =:= [])) of
                                true ->
                                    IsTrap = (al_nth(0, Cb) =:= trap),
                                    xa_be_a64_ccsw_partition(
                                        case al_truthy(IsTrap) of
                                            true -> al_nth(4, Cb);
                                            false -> al_nth(7, Cb)
                                        end,
                                        true,
                                        case al_truthy(IsTrap) of
                                            true -> NCold;
                                            false -> al_wrap((NCold + 1))
                                        end,
                                        case AnyFp of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                case (not al_truthy(IsTrap)) of true -> al_nth(6, Cb); false -> nil end
                                        end,
                                        al_cons(Cb, Acc)
                                    );
                                false -> xa_be_a64_ccsw_partition(R1, nil, NCold, AnyFp, al_cons(Ins, Acc))
                            end;
                            false -> case (Op =:= bl) of
                                true -> [nil, nil, 0, nil];
                                false -> case al_truthy(xa_be_a64_rcs_uses_fp_sp_lr_p(Ins)) of
                                    true -> Ep = xa_be_a64_ccsw_match_hot_epi(Xs, 0),
                                    case (Ep =:= nil orelse Ep =:= []) of
                                        true -> [nil, nil, 0, nil];
                                        false -> xa_be_a64_ccsw_partition(al_cdr(Ep), true, NCold, AnyFp, al_cons(al_car(Ep), Acc))
                                    end;
                                    false -> Pt = ((Op =:= b) orelse (Op =:= 'b-far') orelse (Op =:= ret) orelse (Op =:= brk)),
                                    xa_be_a64_ccsw_partition(R1, Pt, NCold, AnyFp, al_cons(Ins, Acc))
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Return the exact argument GPR bitmask for known cold slow-path runtime helpers, defaulting conservatively to 255 (`x0..x7`).
xa_be_a64_ccsw_rt_arg_mask(Lbl) ->
    case (Lbl =:= "rt_neg") of
        true -> 1;
        false -> case ((Lbl =:= "rt_b_char_code_at") orelse
            (Lbl =:= "rt_b_vec_ref") orelse
            (Lbl =:= "rt_b_string_ref") orelse
            (Lbl =:= "rt_add2") orelse
            (Lbl =:= "rt_sub2") orelse
            (Lbl =:= "rt_mul2") orelse
            (Lbl =:= "rt_div2") orelse
            (Lbl =:= "rt_mod2") orelse
            (Lbl =:= "rt_add2_fold") orelse
            (Lbl =:= "rt_sub2_fold") orelse
            (Lbl =:= "rt_mul2_fold") orelse
            (Lbl =:= "rt_cmp") orelse
            (Lbl =:= "rt_b_lt") orelse
            (Lbl =:= "rt_b_gt") orelse
            (Lbl =:= "rt_b_le") orelse
            (Lbl =:= "rt_b_ge") orelse
            (Lbl =:= "rt_b_num_eq") orelse
            (Lbl =:= "rt_b_at")) of
            true -> 3;
            false -> case ((Lbl =:= "rt_b_bytes_skip_ws") orelse (Lbl =:= "rt_b_bytes_scan_atom")) of
                true -> 7;
                false -> case (Lbl =:= "rt_b_bytes_find_byte") of
                    true -> 15;
                    false -> 255
                end
            end
        end
    end.

%% Collect the 29-bit mask of all GPRs touched across partitioned items (including call argument masks for cold `bl`s).
xa_be_a64_ccsw_items_mask(Items, CallUseM, Mask) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Mask;
        false ->
            It = al_car(Items),
            Tag = al_car(It),
            case (Tag =:= trap) of
                true -> M1 = xa_be_a64_ccsw_insns_mask(al_nth(2, It), CallUseM, Mask),
                xa_be_a64_ccsw_items_mask(al_cdr(Items), CallUseM, (M1 bor 1));
                false -> case (Tag =:= cold) of
                    true -> M1_1 = xa_be_a64_ccsw_insns_mask(al_nth(2, It), CallUseM, Mask),
                    Cm = case ((not (CallUseM =:= nil orelse CallUseM =:= [])) andalso maps:is_key(al_nth(3, It), CallUseM)) of
                        true -> maps:get(al_nth(3, It), CallUseM, nil);
                        false -> xa_be_a64_ccsw_rt_arg_mask(al_nth(3, It))
                    end,
                    M2 = xa_be_a64_ccsw_insns_mask(al_nth(4, It), CallUseM, (M1_1 bor (Cm bor 1))),
                    xa_be_a64_ccsw_items_mask(al_cdr(Items), CallUseM, M2);
                    false -> Ud = xa_be_a64_peep_live_ud(It, 0, 0, CallUseM),
                    M1_2 = (Mask bor ((Ud band 536870911) bor (Ud bsr 29))),
                    xa_be_a64_ccsw_items_mask(al_cdr(Items), CallUseM, M1_2)
                end
            end
    end.

%% Accumulate 29-bit touched GPR mask over a flat instruction list.
xa_be_a64_ccsw_insns_mask(Xs, CallUseM, Mask) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Mask;
        false ->
            Ud = xa_be_a64_peep_live_ud(al_car(Xs), 0, 0, CallUseM),
            M1 = (Mask bor ((Ud band 536870911) bor (Ud bsr 29))),
            xa_be_a64_ccsw_insns_mask(al_cdr(Xs), CallUseM, M1)
    end.

%% Collect leading entry copies `(mov-rr cs arg_r)` (recording `1 <= arg_r <= 7`, skipping `arg_r == 0`) at start of
%% `items`, returning `(cons entry-copy-alist remaining-items)`.
xa_be_a64_ccsw_entry_copies(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> [lists:reverse(Acc)];
        false ->
            It = al_car(Items),
            case ((al_car(It) =:= 'mov-rr') andalso
                (al_nth(1, It) >= 19) andalso
                (al_nth(1, It) =< 25) andalso
                (al_nth(2, It) >= 0) andalso
                (al_nth(2, It) =< 7)) of
                true ->
                    xa_be_a64_ccsw_entry_copies(
                        al_cdr(Items),
                        case (al_nth(2, It) >= 1) of
                            true -> al_cons(al_cons(al_nth(1, It), al_nth(2, It)), Acc);
                            false -> Acc
                        end
                    );
                false -> al_cons(lists:reverse(Acc), Items)
            end
    end.

%% Extract sorted list of callee-saved GPR ids `19..25` present in 29-bit mask `m`.
xa_be_a64_ccsw_cs_list(M, R, Acc) ->
    case (R > 25) of
        true -> lists:reverse(Acc);
        false -> case (not ((M band al_wrap((1 bsl (R band 63)))) =:= 0)) of
            true -> xa_be_a64_ccsw_cs_list(M, al_wrap((R + 1)), al_cons(R, Acc));
            false -> xa_be_a64_ccsw_cs_list(M, al_wrap((R + 1)), Acc)
        end
    end.

%% Assign distinct unused caller-saved GPRs (`x9..x15, x8..x1`, never `x0`) to each `cs` in `cs-list`,
%% preferring an entry-copy source `arg_r` when `arg_r` is completely untouched in `rest-mask`. Returns `remap-m` or nil.
xa_be_a64_ccsw_assign(CsList, EcAl, RestMask, UsedM, RemapM) ->
    case (CsList =:= nil orelse CsList =:= []) of
        true -> RemapM;
        false ->
            Cs = al_car(CsList),
            Ec = xa_be_a64_peep_al_get(Cs, EcAl),
            Pref = case ((not (Ec =:= nil orelse Ec =:= [])) andalso
                (((RestMask bor UsedM) band al_wrap((1 bsl (Ec band 63)))) =:= 0)) of
                true -> Ec;
                false -> -1
            end,
            Tr = case (Pref >= 0) of
                true -> Pref;
                false -> xa_be_a64_rcs_pick_free((RestMask bor UsedM), [9, 10, 11, 12, 13, 14, 15, 8, 7, 6, 5, 4, 3, 2, 1])
            end,
            case (Tr < 0) of
                true -> nil;
                false ->
                    xa_be_a64_ccsw_assign(
                        al_cdr(CsList),
                        EcAl,
                        RestMask,
                        (UsedM bor al_wrap((1 bsl (Tr band 63)))),
                        al_put(RemapM, Cs, Tr)
                    )
            end
    end.

%% Compute `live_after_bl` for every cold block label in `rest` via exact 29-bit liveness; returns `cold-live-m` or nil
%% if any callee-saved reg is live at entry or any caller-saved `x1..x17` is live across a cold `bl`.
xa_be_a64_ccsw_solve_cold_lives(Rest, CsMask, CsOffM, ColdLblM, CallUseM) ->
    IrM = xa_be_a64_rcs_mask_sr(Rest, CsOffM, nil),
    Sp = xa_be_a64_rcs_split_blks(IrM, 0, nil, nil, nil, 0, 0, CsMask, CallUseM, #{}, nil),
    RevBlks = al_car(Sp),
    LblM = al_cdr(Sp),
    case (RevBlks =:= nil orelse RevBlks =:= []) of
        true -> nil;
        false ->
            LinM = xa_be_a64_rcs_live_solve(RevBlks, LblM, #{}, CsMask, CallUseM, 12),
            case (LinM =:= nil orelse LinM =:= []) of
                true -> nil;
                false ->
                    E0 = maps:get(0, LinM, nil),
                    case (not ((case (E0 =:= nil orelse E0 =:= []) of
                        true -> 0;
                        false -> E0
                    end band CsMask) =:= 0)) of
                        true -> nil;
                        false -> xa_be_a64_ccsw_extract_bl_lives(RevBlks, LblM, LinM, CsMask, ColdLblM, CallUseM, #{})
                    end
            end
    end.

%% Walk one reversed cold block backward from `lout` to find the exact 29-bit mask live immediately after its `bl`.
xa_be_a64_ccsw_find_bl_live(RevInsns, Live, CallUseM) ->
    case (RevInsns =:= nil orelse RevInsns =:= []) of
        true -> nil;
        false ->
            Ins = al_car(RevInsns),
            Op = al_car(Ins),
            case (Op =:= bl) of
                true -> Live;
                false -> case ((Op =:= 'ldp-post') orelse (Ins =:= ['mov-rr', 31, 29])) of
                    true -> xa_be_a64_ccsw_find_bl_live(al_cdr(RevInsns), Live, CallUseM);
                    false -> Ud = xa_be_a64_peep_live_ud(Ins, 469766143, 469762049, CallUseM),
                    Nlive = ((Live band (536870911 bxor (Ud bsr 29))) bor (Ud band 536870911)),
                    xa_be_a64_ccsw_find_bl_live(al_cdr(RevInsns), Nlive, CallUseM)
                end
            end
    end.

%% Extract `L_cold -> live_after_bl` for all cold call blocks, failing closed if any `x1..x17` (`262142`) is live after `bl`.
xa_be_a64_ccsw_extract_bl_lives(RevBlks, LblM, LinM, CsMask, ColdLblM, CallUseM, Acc) ->
    case (RevBlks =:= nil orelse RevBlks =:= []) of
        true -> Acc;
        false ->
            Blk = al_car(RevBlks),
            Rins = al_nth(1, Blk),
            Fwd0 = lists:reverse(Rins),
            Lbl = case ((is_list(Fwd0) andalso Fwd0 =/= []) andalso (al_car(al_car(Fwd0)) =:= lbl)) of
                true -> al_nth(1, al_car(Fwd0));
                false -> nil
            end,
            case ((not (Lbl =:= nil orelse Lbl =:= [])) andalso maps:is_key(Lbl, ColdLblM)) of
                true ->
                    Bid = al_nth(0, Blk),
                    Lout = xa_be_a64_rcs_blk_live_out(
                        al_nth(4, Blk),
                        al_nth(5, Blk),
                        al_nth(6, Blk),
                        al_wrap((Bid + 1)),
                        LblM,
                        LinM,
                        CsMask,
                        CallUseM
                    ),
                    BlLive = xa_be_a64_ccsw_find_bl_live(Rins, Lout, CallUseM),
                    case ((BlLive =:= nil orelse BlLive =:= []) orelse (not ((BlLive band 262142) =:= 0))) of
                        true -> nil;
                        false ->
                            xa_be_a64_ccsw_extract_bl_lives(
                                al_cdr(RevBlks),
                                LblM,
                                LinM,
                                CsMask,
                                ColdLblM,
                                CallUseM,
                                al_put(Acc, Lbl, BlLive)
                            )
                    end;
                false -> xa_be_a64_ccsw_extract_bl_lives(al_cdr(RevBlks), LblM, LinM, CsMask, ColdLblM, CallUseM, Acc)
            end
    end.

%% Collect local labels of all `'cold` specs into a lookup set.
xa_be_a64_ccsw_cold_lbl_set(Items, M) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> M;
        false ->
            It = al_car(Items),
            xa_be_a64_ccsw_cold_lbl_set(
                al_cdr(Items),
                case (al_car(It) =:= cold) of
                    true -> al_put(M, al_nth(1, It), true);
                    false -> M
                end
            )
    end.

%% Build a list of `(cons remapped-reg slot-off)` for live regs in `cs-list` starting at `off0` (stepping by -8).
xa_be_a64_ccsw_slot_pairs(CsList, LiveM, RemapM, Off, Acc) ->
    case (CsList =:= nil orelse CsList =:= []) of
        true -> al_cons(lists:reverse(Acc), Off);
        false ->
            R = al_car(CsList),
            case (not ((LiveM band al_wrap((1 bsl (R band 63)))) =:= 0)) of
                true ->
                    xa_be_a64_ccsw_slot_pairs(
                        al_cdr(CsList),
                        LiveM,
                        RemapM,
                        al_wrap((Off - 8)),
                        al_cons(al_cons(maps:get(R, RemapM, nil), Off), Acc)
                    );
                false -> xa_be_a64_ccsw_slot_pairs(al_cdr(CsList), LiveM, RemapM, Off, Acc)
            end
    end.

%% Emit `(stur-x r 29 off)` for every `(r . off)` pair onto reversed accumulator `acc`.
xa_be_a64_ccsw_emit_saves(Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pairs),
            xa_be_a64_ccsw_emit_saves(al_cdr(Pairs), al_cons(['stur-x', al_car(P), 29, al_cdr(P)], Acc))
    end.

%% Emit `(ldur-x r 29 off)` for every `(r . off)` pair onto reversed accumulator `acc`.
xa_be_a64_ccsw_emit_loads(Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pairs),
            xa_be_a64_ccsw_emit_loads(al_cdr(Pairs), al_cons(['ldur-x', al_car(P), 29, al_cdr(P)], Acc))
    end.

%% Emit `k` nil initializations `(stur-x 16 29 off)` starting at `off` (stepping by -8) onto reversed `acc`.
xa_be_a64_ccsw_emit_nils(K, Off, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false ->
            xa_be_a64_ccsw_emit_nils(
                al_wrap((K - 1)),
                al_wrap((Off - 8)),
                al_cons(['stur-x', 16, 29, Off], Acc)
            )
    end.

%% Substitute `remap-m` across a forward instruction list onto reversed accumulator `acc` (dropping self-moves).
xa_be_a64_ccsw_subst_list(Xs, RemapM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            Rw = xa_be_a64_rcs_subst_ins(al_car(Xs), RemapM),
            xa_be_a64_ccsw_subst_list(
                al_cdr(Xs),
                RemapM,
                case (Rw =:= drop) of
                    true -> Acc;
                    false -> al_cons(Rw, Acc)
                end
            )
    end.

%% Emit one Case-A cold-call bridge block (with counted GC header/nil-fills when `counted-p`) onto reversed `acc`.
xa_be_a64_ccsw_emit_bridge_a(Cb, Fr, CsGc, CsRaw, RemapM, LiveAfter, Acc) ->
    Lbl = al_nth(1, Cb),
    Setup = al_nth(2, Cb),
    Callee = al_nth(3, Cb),
    Post = al_nth(4, Cb),
    Term = al_nth(5, Cb),
    CountedP = xa_be_a64_fr_counted_p(Fr),
    NTot = case al_truthy(CountedP) of
        true -> xa_be_a64_fr_n_tot(Fr);
        false -> 0
    end,
    GcPr = case al_truthy(CountedP) of
        true -> xa_be_a64_ccsw_slot_pairs(CsGc, LiveAfter, RemapM, -16, nil);
        false -> al_cons(nil, -16)
    end,
    GcSaves = al_car(GcPr),
    NGcUsed = xa_list_len(GcSaves),
    NNil = case al_truthy(CountedP) of
        true -> al_wrap((NTot - NGcUsed));
        false -> 0
    end,
    RawOff0 = al_wrap((-16 - al_wrap((8 * NTot)))),
    RawPr = xa_be_a64_ccsw_slot_pairs(CsRaw, LiveAfter, RemapM, RawOff0, nil),
    RawSaves = al_car(RawPr),
    TotSlots = al_wrap((NTot + xa_list_len(RawSaves))),
    FrameSz = xa_be_a64_align_up(al_wrap((8 + al_wrap((8 * TotSlots)))), 16),
    A0 = [['sub-i', 31, 31, FrameSz] | [['mov-rr', 29, 31] | [['stp-pre', 29, 30, 31, -2] | al_cons([lbl, Lbl], Acc)]]],
    A1 = case (NTot > 0) of
        true -> [['stur-x', 16, 29, -8] | al_cons([movz, 16, NTot, 0], A0)];
        false -> al_cons(['stur-x', 31, 29, -8], A0)
    end,
    A2 = xa_be_a64_ccsw_emit_saves(GcSaves, A1),
    _Th1 = case (NNil > 0) of
        true -> xa_be_a64_ccsw_emit_nils(NNil, al_cdr(GcPr), al_cons([movz, 16, 7, 0], A2));
        false -> A2
    end,
    _Th2 = xa_be_a64_ccsw_emit_saves(RawSaves, _Th1),
    _Th3 = xa_be_a64_ccsw_subst_list(Setup, RemapM, _Th2),
    _Th4 = al_cons([bl, Callee], _Th3),
    _Th5 = xa_be_a64_ccsw_emit_loads(GcSaves, _Th4),
    _Th6 = xa_be_a64_ccsw_emit_loads(RawSaves, _Th5),
    _Th7 = xa_be_a64_ccsw_subst_list(Post, RemapM, _Th6),
    _Th8 = al_cons(['mov-rr', 31, 29], _Th7),
    _Th9 = al_cons(['ldp-post', 29, 30, 31, 2], _Th8),
    al_cons(Term, _Th9).

%% Emit all partitioned hot items and cold bridges onto reversed accumulator `acc`.
xa_be_a64_ccsw_emit_items(Items, Fr, Pro, AnyFp, CsGc, CsRaw, RemapM, ColdLiveM, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Items),
            Tag = al_car(It),
            case (Tag =:= trap) of
                true -> A0 = xa_be_a64_ccsw_subst_list(al_nth(2, It), RemapM, al_cons([lbl, al_nth(1, It)], Acc)),
                A1 = [[brk, 0] | [[bl, al_nth(3, It)] | [['mov-rr', 29, 31] | al_cons(['stp-pre', 29, 30, 31, -2], A0)]]],
                xa_be_a64_ccsw_emit_items(al_cdr(Items), Fr, Pro, AnyFp, CsGc, CsRaw, RemapM, ColdLiveM, A1);
                false -> case (Tag =:= cold) of
                    true -> case al_truthy(AnyFp) of
                        true ->
                            A0_1 = xa_rev_prepend(Pro, al_cons([lbl, al_nth(1, It)], Acc)),
                            A1_1 = xa_rev_prepend(al_nth(2, It), A0_1),
                            A2 = al_cons([bl, al_nth(3, It)], A1_1),
                            A3 = xa_rev_prepend(al_nth(4, It), A2),
                            A4 = [al_nth(5, It) | [['ldp-post', 29, 30, 31, 2] | al_cons(['mov-rr', 31, 29], A3)]],
                            xa_be_a64_ccsw_emit_items(al_cdr(Items), Fr, Pro, AnyFp, CsGc, CsRaw, RemapM, ColdLiveM, A4);
                        false ->
                            A1_2 = xa_be_a64_ccsw_emit_bridge_a(
                                It,
                                Fr,
                                CsGc,
                                CsRaw,
                                RemapM,
                                maps:get(al_nth(1, It), ColdLiveM, nil),
                                Acc
                            ),
                            xa_be_a64_ccsw_emit_items(al_cdr(Items), Fr, Pro, AnyFp, CsGc, CsRaw, RemapM, ColdLiveM, A1_2)
                    end;
                    false -> Rw = case (al_len(RemapM) =:= 0) of
                        true -> It;
                        false -> xa_be_a64_rcs_subst_ins(It, RemapM)
                    end,
                    xa_be_a64_ccsw_emit_items(
                        al_cdr(Items),
                        Fr,
                        Pro,
                        AnyFp,
                        CsGc,
                        CsRaw,
                        RemapM,
                        ColdLiveM,
                        case (Rw =:= drop) of
                            true -> Acc;
                            false -> al_cons(Rw, Acc)
                        end
                    )
                end
            end
    end.

%% Cold-call frameless hot-path shrink-wrapping: when a framed function's ONLY calls are cold slow-path runtime helpers
%% (`rt_b_vec_ref`, `rt_b_char_code_at`, `rt_alloc`, `rt_add2`, etc.) or noreturn traps and its hot path uses zero
%% stack slots, strip the function prologue/epilogue completely, remap callee-saved `x19..x25` into free caller-saved
%% GPRs on the hot path, and materialize counted GC-safe bridge frames strictly inside each cold call block.
xa_be_a64_cold_call_sw(Ir, Fr, CloSelfVids, HasFpGetP, CallUseM, Cmod) ->
    case ((Ir =:= nil orelse Ir =:= []) orelse
        al_truthy(xa_be_a64_fr_frameless_p(Fr)) orelse
        (not al_null(xa_be_a64_fr_prof_fid(Fr))) orelse
        al_truthy(xa_be_a64_fr_has_simd(Fr)) orelse
        (not al_null(xa_be_a64_fr_saved_fpsave(Fr))) orelse
        (xa_be_a64_fr_alloca_base(Fr) < 0) orelse
        al_truthy(HasFpGetP) orelse
        al_truthy(xa_cmod_sandbox_p(Cmod)) orelse
        (xa_be_a64_fr_tot_below(Fr) > 4095) orelse
        (xa_be_a64_fr_n_tot(Fr) > 24)) of
        true -> Ir;
        false ->
            Sp = xa_be_a64_sw_split_pro(Ir, 0, nil, nil, nil, nil, 0, 0),
            case ((Sp =:= nil orelse Sp =:= []) orelse (not (al_nth(3, Sp) =:= 0))) of
                true -> Ir;
                false ->
                    PrePro = al_nth(0, Sp),
                    Pro = al_nth(1, Sp),
                    Rest = al_nth(2, Sp),
                    Part = xa_be_a64_ccsw_partition(Rest, nil, 0, nil, nil),
                    Ue1617 = case al_truthy(al_nth(0, Part)) of
                        true ->
                            case xa_be_a64_peep_reg_ue_p(Rest, 16, true) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xa_be_a64_peep_reg_ue_p(Rest, 17, true)
                            end;
                        false -> true
                    end,
                    case (al_truthy(Ue1617) orelse (not al_truthy(al_nth(0, Part)))) of
                        true -> Ir;
                        false ->
                            Items = al_nth(1, Part),
                            AnyFp = al_nth(3, Part),
                            AllMask = xa_be_a64_ccsw_items_mask(Items, CallUseM, 0),
                            CsUsed = xa_be_a64_ccsw_cs_list(AllMask, 19, nil),
                            case (al_truthy(AnyFp) andalso (not (CsUsed =:= nil orelse CsUsed =:= []))) of
                                true -> Ir;
                                false -> case (CsUsed =:= nil orelse CsUsed =:= []) of
                                    true -> xa_append_fast(PrePro, xa_be_a64_ccsw_emit_items(Items, Fr, Pro, AnyFp, nil, nil, #{}, #{}, nil));
                                    false -> CountedP = xa_be_a64_fr_counted_p(Fr),
                                    CsGc = case al_truthy(CountedP) of
                                        true -> xa_be_a64_ccsw_cs_list((AllMask band 7864320), 19, nil);
                                        false -> nil
                                    end,
                                    CsRaw = case al_truthy(CountedP) of
                                        true -> xa_be_a64_ccsw_cs_list((AllMask band 58720256), 23, nil);
                                        false -> CsUsed
                                    end,
                                    EcPr = xa_be_a64_ccsw_entry_copies(Items, nil),
                                    RestMask = xa_be_a64_ccsw_items_mask(
                                        al_cdr(EcPr),
                                        CallUseM,
                                        case (is_list(CloSelfVids) andalso CloSelfVids =/= []) of
                                            true -> 512;
                                            false -> 0
                                        end
                                    ),
                                    RemapM = case (al_truthy(CountedP) andalso (xa_list_len(CsGc) > xa_be_a64_fr_n_tot(Fr))) of
                                        true -> nil;
                                        false -> xa_be_a64_ccsw_assign(CsUsed, al_car(EcPr), RestMask, 0, #{})
                                    end,
                                    case (RemapM =:= nil orelse RemapM =:= []) of
                                        true -> Ir;
                                        false ->
                                            RawOffs = xa_append_fast(xa_be_a64_fr_saved_raw_offs(Fr), xa_be_a64_fr_saved_rawsave(Fr)),
                                            Sb = xa_be_a64_rcs_build_saved(RawOffs, nil, #{}, 0),
                                            CsOffM = al_nth(1, Sb),
                                            CsMask = (AllMask band 66584576),
                                            ColdLblM = xa_be_a64_ccsw_cold_lbl_set(Items, #{}),
                                            ColdLiveM = xa_be_a64_ccsw_solve_cold_lives(Rest, CsMask, CsOffM, ColdLblM, CallUseM),
                                            case (ColdLiveM =:= nil orelse ColdLiveM =:= []) of
                                                true -> Ir;
                                                false ->
                                                    xa_append_fast(
                                                        PrePro,
                                                        xa_be_a64_ccsw_emit_items(Items, Fr, Pro, nil, CsGc, CsRaw, RemapM, ColdLiveM, nil)
                                                    )
                                            end
                                    end
                                end
                            end
                    end
            end
    end.

%% Early-exit AArch64 prologue shrink-wrapping: hoists pure entry checks, temp-renamed checks (`x10..x15, x8`),
%% framed-target prefix branches, direct/1-hop-split/2-way/inverted-split early exits, and pure entry loops above
%% `stp x29, x30, [sp, #-16]!` while keeping exact 16-byte `sp` alignment and `BTBL` backtraces on trap stubs.
xa_be_a64_shrink_wrap(Ir, Fr, NoguardP, HasFpGetP, Cmod) ->
    case ((Ir =:= nil orelse Ir =:= []) orelse
        al_truthy(xa_be_a64_fr_frameless_p(Fr)) orelse
        (not al_null(xa_be_a64_fr_prof_fid(Fr))) orelse
        (xa_be_a64_fr_alloca_base(Fr) < 0) orelse
        al_truthy(HasFpGetP) orelse
        al_truthy(xa_cmod_sandbox_p(Cmod))) of
        true -> al_cons(Ir, Cmod);
        false ->
            Sp = xa_be_a64_sw_split_pro(Ir, 0, nil, nil, nil, nil, 0, 0),
            case (Sp =:= nil orelse Sp =:= []) of
                true -> al_cons(Ir, Cmod);
                false ->
                    PrePro = al_nth(0, Sp),
                    Pro = al_nth(1, Sp),
                    Rest = al_nth(2, Sp),
                    SpillM = al_nth(3, Sp),
                    ForbidWm = (536608768 bor SpillM),
                    ProLen = xa_list_len(Pro),
                    AllowSplit = (ProLen =< 16),
                    MayPloop = case (SpillM =:= 0) of
                        true ->
                            case al_truthy(AllowSplit) of
                                true ->
                                    case (is_list(Rest) andalso Rest =/= []) of
                                        true ->
                                            case (al_car(al_car(Rest)) =:= lbl) of
                                                true ->
                                                    xa_be_a64_peep_local_lbl_p(al_car(al_cdr(al_car(Rest))));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    PloopSc = case al_truthy(MayPloop) of
                        true ->
                            Hdr = al_car(al_cdr(al_car(Rest))),
                            xa_be_a64_sw_scan_pure_loop(al_cdr(Rest), Hdr, 0, al_put(#{}, Hdr, true), nil, [al_car(Rest)]);
                        false -> nil
                    end,
                    CandM = case (not (PloopSc =:= nil orelse PloopSc =:= [])) of
                        true -> nil;
                        false -> xa_be_a64_sw_prefix_cands(Rest, #{}, #{}, ForbidWm, nil, nil, nil, nil)
                    end,
                    case ((PloopSc =:= nil orelse PloopSc =:= []) andalso (CandM =:= nil orelse CandM =:= [])) of
                        true -> al_cons(Ir, Cmod);
                        false ->
                            EpiLblM = xa_be_a64_sw_collect_epi_lbls(Rest, #{}),
                            AllExitM = xa_be_a64_sw_collect_all_exits(Rest, EpiLblM, #{}),
                            Ex2M = case al_truthy(AllowSplit) of
                                true -> xa_be_a64_sw_collect_exit2s(Rest, AllExitM, EpiLblM, AllExitM);
                                false -> AllExitM
                            end,
                            Ue1617 = xa_be_a64_peep_regs1617_ue_loop(Rest, nil, nil, 0),
                            X16Ok = ((Ue1617 band 1) =:= 0),
                            X17Ok = ((Ue1617 band 2) =:= 0),
                            Ploop = case (not (PloopSc =:= nil orelse PloopSc =:= [])) of
                                true -> xa_be_a64_sw_try_pure_loop(PrePro, Pro, Rest, Ex2M, X16Ok, X17Ok, Cmod);
                                false -> nil
                            end,
                            case (not (Ploop =:= nil orelse Ploop =:= [])) of
                                true -> Ploop;
                                false ->
                                    CandM1 = case (CandM =:= nil orelse CandM =:= []) of
                                        true -> xa_be_a64_sw_prefix_cands(Rest, #{}, #{}, ForbidWm, nil, nil, nil, nil);
                                        false -> CandM
                                    end,
                                    case (CandM1 =:= nil orelse CandM1 =:= []) of
                                        true -> al_cons(Ir, Cmod);
                                        false ->
                                            Es = xa_be_a64_sw_scan_exits(
                                                Rest,
                                                Rest,
                                                CandM1,
                                                EpiLblM,
                                                Ex2M,
                                                AllowSplit,
                                                X16Ok,
                                                X17Ok,
                                                nil,
                                                #{},
                                                #{},
                                                #{}
                                            ),
                                            CleanM = al_nth(0, Es),
                                            RefM = al_nth(1, Es),
                                            FallM = al_nth(2, Es),
                                            case (al_len(CleanM) =:= 0) of
                                                true -> al_cons(Ir, Cmod);
                                                false ->
                                                    St = al_vec([Rest, CleanM, AllowSplit, X16Ok, X17Ok, ProLen]),
                                                    Cut = xa_be_a64_sw_scan_prefix_r6(
                                                        Rest,
                                                        St,
                                                        #{},
                                                        #{},
                                                        nil,
                                                        ForbidWm,
                                                        0,
                                                        0,
                                                        nil,
                                                        0,
                                                        nil,
                                                        nil,
                                                        nil,
                                                        nil,
                                                        nil
                                                    ),
                                                    case (Cut =:= nil orelse Cut =:= []) of
                                                        true -> al_cons(Ir, Cmod);
                                                        false ->
                                                            Restores = al_nth(1, Cut),
                                                            Rem0 = al_nth(2, Cut),
                                                            JoinLbl = al_nth(3, Cut),
                                                            JoinOrig = al_nth(4, Cut),
                                                            RemLbl = case ((is_list(Rem0) andalso Rem0 =/= []) andalso (al_car(al_car(Rem0)) =:= lbl)) of
                                                                true -> al_nth(1, al_car(Rem0));
                                                                false -> nil
                                                            end,
                                                            Flp = case (not (RemLbl =:= nil orelse RemLbl =:= [])) of
                                                                true -> xa_cmod_label(".Lswf_", Cmod);
                                                                false -> al_cons(nil, Cmod)
                                                            end,
                                                            FallLbl = al_car(Flp),
                                                            Cmod0 = al_cdr(Flp),
                                                            Rw = xa_be_a64_sw_rewrite_pfx(
                                                                lists:reverse(al_nth(0, Cut)),
                                                                Pro,
                                                                RemLbl,
                                                                FallLbl,
                                                                Restores,
                                                                Rest,
                                                                #{},
                                                                #{},
                                                                Cmod0,
                                                                nil,
                                                                nil
                                                            ),
                                                            PfxRw = al_nth(0, Rw),
                                                            Stubs = al_nth(1, Rw),
                                                            HrefM = al_nth(2, Rw),
                                                            Cmod1 = al_nth(3, Rw),
                                                            ProWithFl = case (FallLbl =:= nil orelse FallLbl =:= []) of
                                                                true -> Pro;
                                                                false -> al_cons([lbl, FallLbl], Pro)
                                                            end,
                                                            Restores1 = xa_be_a64_sw_prune_restores(Restores, Rem0, nil),
                                                            case (not (JoinLbl =:= nil orelse JoinLbl =:= [])) of
                                                                true ->
                                                                    Lp = xa_cmod_label(".Lswb_", Cmod1),
                                                                    Blbl = al_car(Lp),
                                                                    Cmod2 = al_cdr(Lp),
                                                                    Tail0 = case (Stubs =:= nil orelse Stubs =:= []) of
                                                                        true -> Rem0;
                                                                        false -> xa_append_fast(Rem0, Stubs)
                                                                    end,
                                                                    AfterPro = xa_append_fast(Restores1, al_cons([b, Blbl], xa_append_fast(JoinOrig, al_cons([lbl, Blbl], Tail0)))),
                                                                    Ir1 = xa_append_fast(PrePro, xa_append_fast(PfxRw, xa_append_fast(ProWithFl, AfterPro))),
                                                                    al_cons(Ir1, Cmod2);
                                                                false ->
                                                                    DeadM = xa_be_a64_sw_dead_lbls(maps:keys(HrefM), HrefM, RefM, FallM, CleanM, #{}),
                                                                    Rem1 = case (al_len(DeadM) > 0) of
                                                                        true -> xa_be_a64_sw_drop_dead_exits(Rem0, DeadM, nil, nil);
                                                                        false -> Rem0
                                                                    end,
                                                                    Tail = case (Stubs =:= nil orelse Stubs =:= []) of
                                                                        true -> Rem1;
                                                                        false -> xa_append_fast(Rem1, Stubs)
                                                                    end,
                                                                    Body1 = case (Restores1 =:= nil orelse Restores1 =:= []) of
                                                                        true -> Tail;
                                                                        false -> xa_append_fast(Restores1, Tail)
                                                                    end,
                                                                    Ir1_1 = xa_append_fast(PrePro, xa_append_fast(PfxRw, xa_append_fast(ProWithFl, Body1))),
                                                                    al_cons(Ir1_1, Cmod1)
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Allocate one direct string alias label (`xjtb_*`) for an edge-copy-free jump-table target block.
xa_be_a64_jtbl_reg_bref(Bref0, AirFn, Ctx0, Jmap, Cmod) ->
    BjoinM = al_at(Ctx0, 9),
    Bref = case (BjoinM =:= nil orelse BjoinM =:= []) of
        true -> Bref0;
        false -> xa_be_a64_resolve_bref(Bref0, BjoinM, 6)
    end,
    DstBid = maps:get(xa_air_v_op_arg1(Bref), al_at(Ctx0, 7), nil),
    case ((DstBid =:= nil orelse DstBid =:= []) orelse
        maps:is_key(DstBid, Jmap) orelse
        al_truthy(xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(Bref))) orelse
        al_pairp(xa_be_a64_bref_edge_movs(Bref, AirFn, Ctx0))) of
        true -> al_cons(Jmap, Cmod);
        false ->
            Lp = xa_cmod_next_id(Cmod),
            Cm1 = al_cdr(Lp),
            Lbl = xa_obj_sym("xjtb_", al_car(Lp), Cm1),
            al_cons(al_put(Jmap, DstBid, Lbl), Cm1)
    end.

%% Register direct jump-table block labels for all arms of one dense switch.
xa_be_a64_jtbl_reg_arms(Arms, AirFn, Ctx0, Jmap, Cmod) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> al_cons(Jmap, Cmod);
        false ->
            R = xa_be_a64_jtbl_reg_bref(xa_air_v_op_arg2(al_car(Arms)), AirFn, Ctx0, Jmap, Cmod),
            xa_be_a64_jtbl_reg_arms(al_cdr(Arms), AirFn, Ctx0, al_car(R), al_cdr(R))
    end.

%% Scan a function's blocks once to assign direct string labels to edge-copy-free jump-table target blocks.
xa_be_a64_collect_jtbl_blks(Blks, I, N, AirFn, Ctx0, Jmap, Cmod) ->
    case (I >= N) of
        true -> al_cons(Jmap, Cmod);
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Tm = xa_air_blk_term(Blk),
            case ((not (Tm =:= nil orelse Tm =:= [])) andalso
                (xa_be_a64_op_str(xa_air_term_op(Tm)) =:= "switch")) of
                true ->
                    Jinfo = xa_be_a64_switch_jtbl_info(xa_air_term_args(Tm), xa_air_fn_valtbl(AirFn)),
                    case (Jinfo =:= nil orelse Jinfo =:= []) of
                        true -> xa_be_a64_collect_jtbl_blks(Blks, al_wrap((I + 1)), N, AirFn, Ctx0, Jmap, Cmod);
                        false ->
                            R1 = xa_be_a64_jtbl_reg_bref(al_nth(5, Jinfo), AirFn, Ctx0, Jmap, Cmod),
                            R2 = xa_be_a64_jtbl_reg_arms(al_nth(4, Jinfo), AirFn, Ctx0, al_car(R1), al_cdr(R1)),
                            xa_be_a64_collect_jtbl_blks(Blks, al_wrap((I + 1)), N, AirFn, Ctx0, al_car(R2), al_cdr(R2))
                    end;
                false -> xa_be_a64_collect_jtbl_blks(Blks, al_wrap((I + 1)), N, AirFn, Ctx0, Jmap, Cmod)
            end
    end.

%% Scan emitted block order for cold single-GPR 0-FP `ret` blocks that can share a framed epilogue
%% without adding branches to any hot return path. Returns `(host-bid . cold-map)` or nil.
xa_be_a64_find_shared_epi(Ord, Blks, Rets, Valtbl, HotBid, FirstCold, ColdM) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true ->
            Host = case (not (HotBid =:= nil orelse HotBid =:= [])) of
                true -> HotBid;
                false -> FirstCold
            end,
            Nc = al_len(ColdM),
            case ((not (Host =:= nil orelse Host =:= [])) andalso
                (((not (HotBid =:= nil orelse HotBid =:= [])) andalso (Nc >= 1)) orelse (Nc >= 2))) of
                true -> al_cons(Host, ColdM);
                false -> nil
            end;
        false ->
            Bid = al_car(Ord),
            Blk = xa_air_v_blk_at(Blks, Bid),
            Tm = xa_air_blk_term(Blk),
            case ((not (Tm =:= nil orelse Tm =:= [])) andalso (xa_be_a64_op_str(xa_air_term_op(Tm)) =:= "ret")) of
                true ->
                    Part = xa_be_a64_partition_ret_args(xa_air_term_args(Tm), Rets, Valtbl, nil, nil),
                    case (al_null(al_cdr(Part)) andalso (xa_list_len(al_car(Part)) =< 1)) of
                        true ->
                            ColdP = xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "cold"),
                            case al_truthy(ColdP) of
                                true ->
                                    xa_be_a64_find_shared_epi(
                                        al_cdr(Ord),
                                        Blks,
                                        Rets,
                                        Valtbl,
                                        HotBid,
                                        case (FirstCold =:= nil orelse FirstCold =:= []) of
                                            true -> Bid;
                                            false -> FirstCold
                                        end,
                                        al_put(ColdM, Bid, true)
                                    );
                                false ->
                                    xa_be_a64_find_shared_epi(
                                        al_cdr(Ord),
                                        Blks,
                                        Rets,
                                        Valtbl,
                                        case (HotBid =:= nil orelse HotBid =:= []) of
                                            true -> Bid;
                                            false -> HotBid
                                        end,
                                        FirstCold,
                                        ColdM
                                    )
                            end;
                        false -> xa_be_a64_find_shared_epi(al_cdr(Ord), Blks, Rets, Valtbl, HotBid, FirstCold, ColdM)
                    end;
                false -> xa_be_a64_find_shared_epi(al_cdr(Ord), Blks, Rets, Valtbl, HotBid, FirstCold, ColdM)
            end
    end.

%% Emit one function's prologue, entry parameter setup, lowered blocks, shared cold epilogue, and cold stubs.
xa_be_a64_emit_fn_body_ex(AirLFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, FnLblMap, DataMap, BlkLblMap, Bmap, UseCntM, BjoinM, EmitOrd, HasSwP, Cmod1) ->
    Fname = xa_air_fn_name(AirLFn),
    FnLbl = xa_be_a64_fn_lbl(Fname, FnLblMap),
    Fattrs = xa_air_fn_attrs(AirLFn),
    NoguardP = xa_air_v_has_attr_p(Fattrs, "noguard"),
    EntryAliases = xa_be_a64_fn_entry_aliases(Fattrs, nil),
    SplanM = xa_be_a64_save_plan_map(xa_air_ra_res_save_plan(RaRes), #{}),
    Ctx0 = al_vec([FnLblMap, DataMap, LocMap, Vmap, Fr, RaRes, BlkLblMap, Bmap, UseCntM, BjoinM, SplanM]),
    Blks = xa_air_fn_blocks(AirLFn),
    Jres = case al_truthy(HasSwP) of
        true -> xa_be_a64_collect_jtbl_blks(Blks, 0, xa_air_v_nblks(Blks), AirLFn, Ctx0, #{}, Cmod1);
        false -> al_cons(nil, Cmod1)
    end,
    Cmod2 = al_cdr(Jres),
    EpiHit = case ((not al_truthy(xa_be_a64_fr_frameless_p(Fr))) andalso al_null(xa_be_a64_fr_prof_fid(Fr))) of
        true ->
            xa_be_a64_find_shared_epi(
                EmitOrd,
                Blks,
                xa_air_fn_rets(AirLFn),
                xa_air_fn_valtbl(AirLFn),
                nil,
                nil,
                #{}
            );
        false -> nil
    end,
    EpiR = case (EpiHit =:= nil orelse EpiHit =:= []) of
        true -> al_cons(nil, Cmod2);
        false -> xa_cmod_label(".Lepi_", Cmod2)
    end,
    EpiInfo = case (EpiHit =:= nil orelse EpiHit =:= []) of
        true -> nil;
        false -> [al_car(EpiHit), al_car(EpiR), al_cdr(EpiHit)]
    end,
    NoTcP = xa_be_a64_fn_no_tc_p(AirLFn),
    Ctx = al_vec([
        FnLblMap,
        DataMap,
        LocMap,
        Vmap,
        Fr,
        RaRes,
        BlkLblMap,
        Bmap,
        UseCntM,
        BjoinM,
        SplanM,
        al_car(Jres),
        EpiInfo,
        Cmod1,
        NoTcP
    ]),
    St0 = [nil, nil, al_cdr(EpiR)],
    St1 = xa_be_a64_emit_prologue_opts(FnLbl, EntryAliases, NoguardP, Fr, St0),
    St2 = xa_be_a64_emit_entry_params(AirLFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, St1),
    St3 = xa_be_a64_lower_blks_loop(EmitOrd, AirLFn, Ctx, St2),
    IrList = xa_rev_prepend(al_nth(0, St3), lists:reverse(al_nth(1, St3))),
    al_cons(IrList, al_nth(2, St3)).

%% Emit one function's lowered AArch64 IR using default switch and bool-join settings.
xa_be_a64_emit_fn_body(AirLFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, FnLblMap, DataMap, BlkLblMap, Bmap, UseCntM, EmitOrd, Cmod1) ->
    xa_be_a64_emit_fn_body_ex(
        AirLFn,
        RaRes,
        LocMap,
        Vmap,
        Fr,
        Target,
        CloSelfVids,
        FnLblMap,
        DataMap,
        BlkLblMap,
        Bmap,
        UseCntM,
        nil,
        EmitOrd,
        true,
        Cmod1
    ).

%% Scan one AIR-L function's block terminators to check single-value return eligibility, returning `(cons ok-p tail-dep-lbls)`.
xa_be_a64_sv_scan_blks(Blks, I, N, FnLblMap, Deps) ->
    case (I >= N) of
        true -> al_cons(true, Deps);
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Tm = xa_air_blk_term(Blk),
            case (Tm =:= nil orelse Tm =:= []) of
                true -> xa_be_a64_sv_scan_blks(Blks, al_wrap((I + 1)), N, FnLblMap, Deps);
                false ->
                    Top = xa_be_a64_op_str(xa_air_term_op(Tm)),
                    Targs = xa_air_term_args(Tm),
                    case (Top =:= "ret") of
                        true -> case (xa_list_len(Targs) > 1) of
                            true -> [nil];
                            false -> xa_be_a64_sv_scan_blks(Blks, al_wrap((I + 1)), N, FnLblMap, Deps)
                        end;
                        false -> case ((Top =:= "tailcall") orelse (Top =:= "tailcall.u")) of
                            true -> Flbl = xa_be_a64_fn_lbl(xa_air_v_callee_name(Targs), FnLblMap),
                            xa_be_a64_sv_scan_blks(Blks, al_wrap((I + 1)), N, FnLblMap, al_cons(Flbl, Deps));
                            false -> case (Top =:= "tailcall.rt") of
                                true -> Rnm = xa_air_v_callee_name(Targs),
                                case al_truthy(xa_be_a64_peep_rt_sv_p(Rnm)) of
                                    true -> xa_be_a64_sv_scan_blks(Blks, al_wrap((I + 1)), N, FnLblMap, Deps);
                                    false -> [nil]
                                end;
                                false -> case ((Top =:= "tailcall.clo") orelse (Top =:= "h.catch-ret")) of
                                    true -> [nil];
                                    false -> xa_be_a64_sv_scan_blks(Blks, al_wrap((I + 1)), N, FnLblMap, Deps)
                                end
                            end
                        end
                    end
            end
    end.

%% Initial optimistic scan over `funcs`, returning `(cons sv-map dep-alist)` for greatest-fixpoint single-value pruning.
xa_be_a64_sv_init_loop(Funcs, FnLblMap, SvM, Deps) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(SvM, Deps);
        false ->
            Fn = al_car(Funcs),
            Blks = xa_air_fn_blocks(Fn),
            Flbl = xa_be_a64_fn_lbl(xa_air_fn_name(Fn), FnLblMap),
            Sr = xa_be_a64_sv_scan_blks(Blks, 0, xa_air_v_nblks(Blks), FnLblMap, nil),
            case al_truthy(al_car(Sr)) of
                true ->
                    xa_be_a64_sv_init_loop(
                        al_cdr(Funcs),
                        FnLblMap,
                        al_put(SvM, Flbl, true),
                        case al_null(al_cdr(Sr)) of
                            true -> Deps;
                            false -> al_cons(al_cons(Flbl, al_cdr(Sr)), Deps)
                        end
                    );
                false -> xa_be_a64_sv_init_loop(al_cdr(Funcs), FnLblMap, SvM, Deps)
            end
    end.

%% Check whether every tailcall dependency label in `ds` remains present in `sv-m`.
xa_be_a64_sv_deps_ok_p(Ds, SvM) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> true;
        false -> case (not maps:is_key(al_car(Ds), SvM)) of
            true -> nil;
            false -> xa_be_a64_sv_deps_ok_p(al_cdr(Ds), SvM)
        end
    end.

%% One pruning pass of greatest-fixpoint single-value analysis over `deps`, returning `(list sv-m1 next-deps changed-p)`.
xa_be_a64_sv_prune_pass(Deps, SvM, Keep, Chg) ->
    case (Deps =:= nil orelse Deps =:= []) of
        true -> [SvM, Keep, Chg];
        false ->
            Ent = al_car(Deps),
            Flbl = al_car(Ent),
            case (not maps:is_key(Flbl, SvM)) of
                true -> xa_be_a64_sv_prune_pass(al_cdr(Deps), SvM, Keep, Chg);
                false -> case al_truthy(xa_be_a64_sv_deps_ok_p(al_cdr(Ent), SvM)) of
                    true -> xa_be_a64_sv_prune_pass(al_cdr(Deps), SvM, al_cons(Ent, Keep), Chg);
                    false -> xa_be_a64_sv_prune_pass(al_cdr(Deps), maps:remove(Flbl, SvM), Keep, true)
                end
            end
    end.

%% Iterate single-value tailcall pruning to a fixed point.
xa_be_a64_sv_fixpoint(Deps, SvM) ->
    Pr = xa_be_a64_sv_prune_pass(Deps, SvM, nil, nil),
    case al_truthy(al_nth(2, Pr)) of
        true -> xa_be_a64_sv_fixpoint(al_nth(1, Pr), al_nth(0, Pr));
        false -> al_nth(0, Pr)
    end.

%% Compute the exact set of module function labels guaranteed to return with `[x28 + 224] == 0`.
xa_be_a64_compute_sv_lbls(Funcs, FnLblMap) ->
    Ir = xa_be_a64_sv_init_loop(Funcs, FnLblMap, #{}, nil),
    case al_null(al_cdr(Ir)) of
        true -> al_car(Ir);
        false -> xa_be_a64_sv_fixpoint(al_cdr(Ir), al_car(Ir))
    end.

%% Zero-alloc prescan checking whether `xs` contains any fallthrough `(b L); (lbl L)` or adjacent same-reg reload.
% local
xa_be_a64_peep_has_final_reload_p(Xs, SafeSlotMin, Prev) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= b) andalso
                al_pairp(al_cdr(Xs)) andalso
                (al_car(al_car(al_cdr(Xs))) =:= lbl) andalso
                (al_car(al_cdr(Ins)) =:= al_car(al_cdr(al_car(al_cdr(Xs)))))) of
                true -> true;
                false -> case ((SafeSlotMin < -8) andalso
                    (Op =:= 'ldur-x') andalso
                    (al_nth(2, Ins) =:= 29) andalso
                    (al_car(al_cdr(Ins)) < 29) andalso
                    (al_nth(3, Ins) < -8) andalso
                    (al_nth(3, Ins) >= SafeSlotMin) andalso
                    (not (Prev =:= nil orelse Prev =:= [])) andalso
                    al_truthy(case al_car(Prev) of
                        'stur-x' -> (al_cdr(Prev) =:= al_cdr(Ins));
                        'stp-off' -> case (al_nth(3, Prev) =:= 29) of
                            true ->
                                begin
                                    Off = al_wrap((al_nth(4, Prev) * 8)),
                                    Rt = al_car(al_cdr(Ins)),
                                    (((al_nth(3, Ins) =:= Off) andalso (al_car(al_cdr(Prev)) =:= Rt)) orelse
                                        ((al_nth(3, Ins) =:= al_wrap((Off + 8))) andalso (al_nth(2, Prev) =:= Rt)))
                                end;
                            false -> nil
                        end;
                        _ -> nil
                    end)) of
                    true -> true;
                    false -> xa_be_a64_peep_has_final_reload_p(al_cdr(Xs), SafeSlotMin, Ins)
                end
            end
    end.

%% Scan IR once to gather saturated label reference counts, non-fallthrough local labels, and whether any sinkable `mov-rr` exists.
% local
xa_be_a64_scm_scan(Xs, PrevTerm, RefM, NfM, HasCand) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [RefM, NfM, HasCand];
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case Op of
                lbl -> L = al_car(al_cdr(Ins)),
                Nf1 = case (al_truthy(PrevTerm) andalso al_truthy(xa_be_a64_peep_local_lbl_p(L))) of
                    true -> al_put(NfM, L, true);
                    false -> NfM
                end,
                xa_be_a64_scm_scan(al_cdr(Xs), nil, RefM, Nf1, HasCand);
                AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far' -> xa_be_a64_scm_scan(
                    al_cdr(Xs),
                    true,
                    xa_be_a64_peep_bump_ref(RefM, al_car(al_cdr(Ins))),
                    NfM,
                    HasCand
                );
                AlCase_2 when AlCase_2 =:= br; AlCase_2 =:= ret; AlCase_2 =:= brk -> xa_be_a64_scm_scan(al_cdr(Xs), true, RefM, NfM, HasCand);
                AlCase_3 when AlCase_3 =:= 'u64-lbl'; AlCase_3 =:= addr -> xa_be_a64_scm_scan(
                    al_cdr(Xs),
                    nil,
                    xa_be_a64_peep_bump_ref(RefM, al_car(al_cdr(Ins))),
                    NfM,
                    HasCand
                );
                AlCase_4 when AlCase_4 =:= bcond; AlCase_4 =:= 'bcond-far'; AlCase_4 =:= cbz; AlCase_4 =:= 'cbz-far'; AlCase_4 =:= cbnz; AlCase_4 =:= 'cbnz-far'; AlCase_4 =:= 'adr-lbl'; AlCase_4 =:= 'adr-lbl-add'; AlCase_4 =:= 'adr-ldr-x' -> xa_be_a64_scm_scan(al_cdr(Xs), nil, xa_be_a64_peep_bump_ref(RefM, al_nth(2, Ins)), NfM, HasCand);
                AlCase_5 when AlCase_5 =:= tbz; AlCase_5 =:= 'tbz-far'; AlCase_5 =:= tbnz; AlCase_5 =:= 'tbnz-far'; AlCase_5 =:= 'adr-str-x' -> xa_be_a64_scm_scan(al_cdr(Xs), nil, xa_be_a64_peep_bump_ref(RefM, al_nth(3, Ins)), NfM, HasCand);
                'mov-rr' -> D = al_car(al_cdr(Ins)),
                S = al_nth(2, Ins),
                Ok = case HasCand of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        ((D >= 0) andalso
                            (D =< 28) andalso
                            (S >= 0) andalso
                            (S =< 28) andalso
                            (not (D =:= S)) andalso
                            (not (D =:= 16)) andalso
                            (not (D =:= 17)) andalso
                            (not (S =:= 16)) andalso
                            (not (S =:= 17)))
                end,
                xa_be_a64_scm_scan(al_cdr(Xs), nil, RefM, NfM, Ok);
                _ -> xa_be_a64_scm_scan(al_cdr(Xs), nil, RefM, NfM, HasCand)
            end
    end.

%% Prove GPR bit `dbit` is unconditionally overwritten before any read within `fuel` straight-line fallthrough ops.
% local
xa_be_a64_scm_dead_ft_p(Xs, Dbit, Fuel) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case Op of
                AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= svc; AlCase_1 =:= brk -> nil;
                _ -> Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
                Use = (Ud band 536870911),
                Def = (Ud bsr 29),
                case (not ((Use band Dbit) =:= 0)) of
                    true -> nil;
                    false -> case (not ((Def band Dbit) =:= 0)) of
                        true -> true;
                        false -> xa_be_a64_scm_dead_ft_p(al_cdr(Xs), Dbit, al_wrap((Fuel - 1)))
                    end
                end
            end
    end.

%% Match `(mov-rr d s)` followed by 0..4 non-conflicting ops and a conditional branch to a single-pred non-fallthrough label
%% where `d` is killed on the fallthrough path; returns the target label or nil.
% local
xa_be_a64_scm_match(Xs, D, Dbit, Sbit, RefM, NfM, InsM, Fuel) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel < 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case Op of
                AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= svc; AlCase_1 =:= brk -> nil;
                AlCase_2 when AlCase_2 =:= bcond; AlCase_2 =:= 'bcond-far'; AlCase_2 =:= cbz; AlCase_2 =:= 'cbz-far'; AlCase_2 =:= cbnz; AlCase_2 =:= 'cbnz-far'; AlCase_2 =:= tbz; AlCase_2 =:= 'tbz-far'; AlCase_2 =:= tbnz; AlCase_2 =:= 'tbnz-far' -> IsTb = ((Op =:= tbz) orelse (Op =:= 'tbz-far') orelse (Op =:= tbnz) orelse (Op =:= 'tbnz-far')),
                IsBc = ((Op =:= bcond) orelse (Op =:= 'bcond-far')),
                Tgt = case al_truthy(IsTb) of
                    true -> al_nth(3, Ins);
                    false -> al_nth(2, Ins)
                end,
                case ((al_truthy(IsBc) orelse (not (al_car(al_cdr(Ins)) =:= D))) andalso
                    al_truthy(xa_be_a64_peep_local_lbl_p(Tgt)) andalso
                    (maps:get(Tgt, RefM, nil) =:= 1) andalso
                    maps:is_key(Tgt, NfM) andalso
                    (not maps:is_key(Tgt, InsM)) andalso
                    al_truthy(xa_be_a64_scm_dead_ft_p(al_cdr(Xs), Dbit, 5))) of
                    true -> Tgt;
                    false -> nil
                end;
                _ -> case (Fuel =:= 0) of
                    true -> nil;
                    false ->
                        Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
                        Use = (Ud band 536870911),
                        Def = (Ud bsr 29),
                        case ((((Use bor Def) band Dbit) =:= 0) andalso ((Def band Sbit) =:= 0)) of
                            true -> xa_be_a64_scm_match(al_cdr(Xs), D, Dbit, Sbit, RefM, NfM, InsM, al_wrap((Fuel - 1)));
                            false -> nil
                        end
                end
            end
    end.

%% Collect `(drop-m . ins-m)` maps of hot-path `mov-rr` instructions safe to sink into single-pred cold targets.
% local
xa_be_a64_scm_collect(Xs, Idx, RefM, NfM, DropM, InsM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(DropM, InsM);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 'mov-rr') of
                true ->
                    D = al_car(al_cdr(Ins)),
                    S = al_nth(2, Ins),
                    case ((D >= 0) andalso
                        (D =< 28) andalso
                        (S >= 0) andalso
                        (S =< 28) andalso
                        (not (D =:= S)) andalso
                        (not (D =:= 16)) andalso
                        (not (D =:= 17)) andalso
                        (not (S =:= 16)) andalso
                        (not (S =:= 17))) of
                        true ->
                            Tgt = xa_be_a64_scm_match(
                                al_cdr(Xs),
                                D,
                                xa_be_a64_peep_gbit(D),
                                xa_be_a64_peep_gbit(S),
                                RefM,
                                NfM,
                                InsM,
                                4
                            ),
                            case (Tgt =:= nil orelse Tgt =:= []) of
                                true -> xa_be_a64_scm_collect(al_cdr(Xs), al_wrap((Idx + 1)), RefM, NfM, DropM, InsM);
                                false ->
                                    xa_be_a64_scm_collect(
                                        al_cdr(Xs),
                                        al_wrap((Idx + 1)),
                                        RefM,
                                        NfM,
                                        al_put(DropM, Idx, true),
                                        al_put(InsM, Tgt, Ins)
                                    )
                            end;
                        false -> xa_be_a64_scm_collect(al_cdr(Xs), al_wrap((Idx + 1)), RefM, NfM, DropM, InsM)
                    end;
                false -> xa_be_a64_scm_collect(al_cdr(Xs), al_wrap((Idx + 1)), RefM, NfM, DropM, InsM)
            end
    end.

%% Rewrite `xs` by dropping sunk `mov-rr` instructions at their original indices and inserting them at their target labels.
% local
xa_be_a64_scm_apply(Xs, Idx, DropM, InsM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            case maps:is_key(Idx, DropM) of
                true -> xa_be_a64_scm_apply(al_cdr(Xs), al_wrap((Idx + 1)), DropM, InsM, Acc);
                false -> case ((al_car(Ins) =:= lbl) andalso maps:is_key(al_car(al_cdr(Ins)), InsM)) of
                    true -> xa_be_a64_scm_apply(
                        al_cdr(Xs),
                        al_wrap((Idx + 1)),
                        DropM,
                        InsM,
                        [maps:get(al_car(al_cdr(Ins)), InsM, nil) | al_cons(Ins, Acc)]
                    );
                    false -> xa_be_a64_scm_apply(al_cdr(Xs), al_wrap((Idx + 1)), DropM, InsM, al_cons(Ins, Acc))
                end
            end
    end.

%% Zero-alloc lookahead checking whether a `mov-rr d s` is followed within 0..4 ops by a local conditional branch
%% whose fallthrough kills `d`.
% local
xa_be_a64_scm_quick_hit_p(Xs, D, Dbit, Sbit, Fuel) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel < 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case Op of
                AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= svc; AlCase_1 =:= brk -> nil;
                AlCase_2 when AlCase_2 =:= bcond; AlCase_2 =:= 'bcond-far'; AlCase_2 =:= cbz; AlCase_2 =:= 'cbz-far'; AlCase_2 =:= cbnz; AlCase_2 =:= 'cbnz-far'; AlCase_2 =:= tbz; AlCase_2 =:= 'tbz-far'; AlCase_2 =:= tbnz; AlCase_2 =:= 'tbnz-far' -> IsTb = ((Op =:= tbz) orelse (Op =:= 'tbz-far') orelse (Op =:= tbnz) orelse (Op =:= 'tbnz-far')),
                IsBc = ((Op =:= bcond) orelse (Op =:= 'bcond-far')),
                Tgt = case al_truthy(IsTb) of
                    true -> al_nth(3, Ins);
                    false -> al_nth(2, Ins)
                end,
                case (al_truthy(IsBc) orelse (not (al_car(al_cdr(Ins)) =:= D))) of
                    true ->
                        case al_truthy(xa_be_a64_peep_local_lbl_p(Tgt)) of
                            true ->
                                xa_be_a64_scm_dead_ft_p(al_cdr(Xs), Dbit, 5);
                            false -> nil
                        end;
                    false -> nil
                end;
                _ -> case (Fuel =:= 0) of
                    true -> nil;
                    false ->
                        Ud = xa_be_a64_peep_live_ud(Ins, 0, 0, nil),
                        Use = (Ud band 536870911),
                        Def = (Ud bsr 29),
                        case ((((Use bor Def) band Dbit) =:= 0) andalso ((Def band Sbit) =:= 0)) of
                            true -> xa_be_a64_scm_quick_hit_p(al_cdr(Xs), D, Dbit, Sbit, al_wrap((Fuel - 1)));
                            false -> nil
                        end
                end
            end
    end.

%% Zero-alloc prescan checking whether `ir` has any potential cold-branch `mov-rr` candidate before building label maps.
% local
xa_be_a64_scm_quick_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            case ((al_car(Ins) =:= 'mov-rr') andalso
                al_truthy(begin
                    D = al_car(al_cdr(Ins)),
                    S = al_nth(2, Ins),
                    case (D >= 0) of
                        true ->
                            case (D =< 28) of
                                true ->
                                    case (S >= 0) of
                                        true ->
                                            case (S =< 28) of
                                                true ->
                                                    case (not (D =:= S)) of
                                                        true ->
                                                            case (not (D =:= 16)) of
                                                                true ->
                                                                    case (not (D =:= 17)) of
                                                                        true ->
                                                                            case (not (S =:= 16)) of
                                                                                true ->
                                                                                    case (not (S =:= 17)) of
                                                                                        true ->
                                                                                            xa_be_a64_scm_quick_hit_p(al_cdr(Xs), D, xa_be_a64_peep_gbit(D), xa_be_a64_peep_gbit(S), 4);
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
                    end
                end)) of
                true -> true;
                false -> xa_be_a64_scm_quick_p(al_cdr(Xs))
            end
    end.

%% Sink hot-path `mov-rr` instructions across 0..4 non-conflicting ops and a conditional branch into single-predecessor
%% non-fallthrough target blocks whenever the destination register is killed on the fallthrough path.
xa_be_a64_peep_sink_cold_mov(Ir) ->
    case ((Ir =:= nil orelse Ir =:= []) orelse (not al_truthy(xa_be_a64_scm_quick_p(Ir)))) of
        true -> Ir;
        false ->
            Sc = xa_be_a64_scm_scan(Ir, nil, #{}, #{}, nil),
            RefM = al_nth(0, Sc),
            NfM = al_nth(1, Sc),
            HasCand = al_nth(2, Sc),
            case ((not al_truthy(HasCand)) orelse (al_len(NfM) =:= 0)) of
                true -> Ir;
                false ->
                    Cm = xa_be_a64_scm_collect(Ir, 0, RefM, NfM, #{}, #{}),
                    case (al_len(al_car(Cm)) =:= 0) of
                        true -> Ir;
                        false -> xa_be_a64_scm_apply(Ir, 0, al_car(Cm), al_cdr(Cm), nil)
                    end
            end
    end.

%% Drop unreachable dead `(b L)` (and its preceding unreferenced local labels) after an unconditional control transfer.
% local
xa_be_a64_peep_drop_dead_jmps(Xs, RefM, Dead, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= lbl) of
                true -> L = al_car(al_cdr(Ins)),
                case (al_truthy(xa_be_a64_peep_local_lbl_p(L)) andalso (not maps:is_key(L, RefM))) of
                    true -> xa_be_a64_peep_drop_dead_jmps(al_cdr(Xs), RefM, Dead, Acc);
                    false -> xa_be_a64_peep_drop_dead_jmps(al_cdr(Xs), RefM, nil, al_cons(Ins, Acc))
                end;
                false -> case (al_truthy(Dead) andalso (Op =:= b)) of
                    true -> xa_be_a64_peep_drop_dead_jmps(al_cdr(Xs), RefM, true, Acc);
                    false -> case ((Op =:= b) orelse (Op =:= 'b-far') orelse (Op =:= br) orelse (Op =:= ret) orelse (Op =:= brk)) of
                        true -> xa_be_a64_peep_drop_dead_jmps(al_cdr(Xs), RefM, true, al_cons(Ins, Acc));
                        false -> xa_be_a64_peep_drop_dead_jmps(al_cdr(Xs), RefM, nil, al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% Fast single-purpose scan collecting only local `L: b M` mappings (zero `cond-m` map allocation) and fallthrough `b L`.
% local
xa_be_a64_peep_build_jmp_only(Xs, JmpM, HasFt) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(JmpM, HasFt);
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            Op = al_car(Ins),
            case ((Op =:= lbl) andalso al_truthy(xa_be_a64_peep_local_lbl_p(al_car(al_cdr(Ins))))) of
                true -> L = al_car(al_cdr(Ins)),
                Tl = xa_be_a64_peep_first_nonlbl_tail(R1),
                Nxt = case (Tl =:= nil orelse Tl =:= []) of
                    true -> nil;
                    false -> al_car(Tl)
                end,
                case ((not (Nxt =:= nil orelse Nxt =:= [])) andalso
                    (al_car(Nxt) =:= b) andalso
                    al_truthy(xa_be_a64_peep_local_lbl_p(al_car(al_cdr(Nxt)))) andalso
                    (not (al_car(al_cdr(Nxt)) =:= L))) of
                    true -> xa_be_a64_peep_build_jmp_only(R1, al_put(JmpM, L, al_car(al_cdr(Nxt))), HasFt);
                    false -> xa_be_a64_peep_build_jmp_only(R1, JmpM, HasFt)
                end;
                false -> case ((not al_truthy(HasFt)) andalso
                    (Op =:= b) andalso
                    al_truthy(xa_be_a64_peep_leading_lbl_p(R1, al_car(al_cdr(Ins))))) of
                    true -> xa_be_a64_peep_build_jmp_only(R1, JmpM, true);
                    false -> xa_be_a64_peep_build_jmp_only(R1, JmpM, HasFt)
                end
            end
    end.

%% Fast late jump-threading pass after shrink-wrap/DCE: threads local `L: b M` chains and removes any orphaned `b M` stubs.
% local
xa_be_a64_peep_thread_jmps_late(IrList) ->
    R = xa_be_a64_peep_build_jmp_only(IrList, #{}, nil),
    Jm = al_car(R),
    HasJm = (al_len(Jm) > 0),
    case (not (al_truthy(HasJm) orelse al_truthy(al_cdr(R)))) of
        true -> IrList;
        false ->
            Rw = xa_be_a64_peep_rewrite_jmps_ex(
                IrList,
                case al_truthy(HasJm) of
                    true -> Jm;
                    false -> nil
                end,
                nil,
                nil
            ),
            Refs = case al_truthy(HasJm) of
                true -> xa_be_a64_peep_count_refs(Rw, #{});
                false -> nil
            end,
            case (Refs =:= nil orelse Refs =:= []) of
                true -> Rw;
                false -> xa_be_a64_peep_drop_dead_jmps(Rw, Refs, nil, nil)
            end
    end.

%% Drop an adjacent same-register reload of a private frame slot or a fallthrough `(b L); (lbl L)` after late passes.
%% Keep the store (including GC roots), and never cross a label, call, or other instruction.
xa_be_a64_peep_final_reloads(Xs, SafeSlotMin, Acc) ->
    case ((Acc =:= nil orelse Acc =:= []) andalso
        (not al_truthy(xa_be_a64_peep_has_final_reload_p(Xs, SafeSlotMin, nil)))) of
        true -> Xs;
        false -> xa_be_a64_peep_final_reloads_loop(Xs, SafeSlotMin, Acc)
    end.

%% Rewriting loop for `xa-be-a64-peep-final-reloads` invoked only when at least one reload or fallthrough jump exists.
% local
xa_be_a64_peep_final_reloads_loop(Xs, SafeSlotMin, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Previous = case (Acc =:= nil orelse Acc =:= []) of
                true -> nil;
                false -> al_car(Acc)
            end,
            case ((al_car(Ins) =:= b) andalso
                al_pairp(al_cdr(Xs)) andalso
                (al_car(al_car(al_cdr(Xs))) =:= lbl) andalso
                (al_car(al_cdr(Ins)) =:= al_car(al_cdr(al_car(al_cdr(Xs)))))) of
                true -> xa_be_a64_peep_final_reloads_loop(al_cdr(Xs), SafeSlotMin, Acc);
                false -> case ((SafeSlotMin < -8) andalso
                    (al_car(Ins) =:= 'ldur-x') andalso
                    (al_nth(2, Ins) =:= 29) andalso
                    (al_car(al_cdr(Ins)) < 29) andalso
                    (al_nth(3, Ins) < -8) andalso
                    (al_nth(3, Ins) >= SafeSlotMin) andalso
                    (not (Previous =:= nil orelse Previous =:= [])) andalso
                    al_truthy(case al_car(Previous) of
                        'stur-x' -> (al_cdr(Previous) =:= al_cdr(Ins));
                        'stp-off' -> case (al_nth(3, Previous) =:= 29) of
                            true ->
                                begin
                                    Off = al_wrap((al_nth(4, Previous) * 8)),
                                    Rt = al_car(al_cdr(Ins)),
                                    (((al_nth(3, Ins) =:= Off) andalso (al_car(al_cdr(Previous)) =:= Rt)) orelse
                                        ((al_nth(3, Ins) =:= al_wrap((Off + 8))) andalso (al_nth(2, Previous) =:= Rt)))
                                end;
                            false -> nil
                        end;
                        _ -> nil
                    end)) of
                    true -> xa_be_a64_peep_final_reloads_loop(al_cdr(Xs), SafeSlotMin, Acc);
                    false -> xa_be_a64_peep_final_reloads_loop(al_cdr(Xs), SafeSlotMin, al_cons(Ins, Acc))
                end
            end
    end.

%% Check whether one block contains any volatile memory op (`l.load.vol` or `l.store.vol`).
% local
xa_be_a64_blk_has_vol_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(begin
            Op = xa_air_inst_op(xa_air_v_inst_at(Insts, I)),
            ((Op =:= 'l.load.vol') orelse
                (Op =:= "l.load.vol") orelse
                (Op =:= 'l.store.vol') orelse
                (Op =:= "l.store.vol"))
        end) of
            true -> true;
            false -> xa_be_a64_blk_has_vol_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% Check whether any block in `blks` contains a volatile load or store, so post-peephole LDP/STP pairing stays frame-only.
% local
xa_be_a64_fn_has_vol_p(Blks, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(xa_air_v_blk_at(Blks, I)),
            case al_truthy(xa_be_a64_blk_has_vol_p(Insts, 0, xa_air_v_ninsts(Insts))) of
                true -> true;
                false -> xa_be_a64_fn_has_vol_p(Blks, al_wrap((I + 1)), N)
            end
    end.

%% MIR build plus allocation `(air-fn mir-res ra-res)`: small constants live across a safepoint are first cloned at
%% their uses (xa-air-ra-remat-presplit); if the allocator still spills one, the function is re-lowered once with the
%% spilled constants rematerialized (xa-air-ra-remat-fn) when that keeps the frame no larger. The O(N) fast
%% allocator does neither.
xa_be_a64_ra_remat(AirFn0, FastRaP, CheckP, Target, FnLblMap) ->
    xa_be_a64_ra_remat_nhr(AirFn0, FastRaP, CheckP, Target, FnLblMap, nil).

%% `xa-be-a64-ra-remat` lowering direct calls to members of the NHR callee map `nhr-m` as non-safepoint calls.
xa_be_a64_ra_remat_nhr(AirFn0, FastRaP, CheckP, Target, FnLblMap, NhrM) ->
    AirFn = case al_truthy(FastRaP) of
        true -> AirFn0;
        false -> xa_air_ra_remat_presplit(AirFn0, Target)
    end,
    Mir0 = xa_be_a64_build_mir_with_scan_nhr(AirFn, Target, FnLblMap, NhrM),
    Ra0 = case al_truthy(FastRaP) of
        true -> xa_air_ra_allocate_fast_opts(al_nth(0, Mir0), Target, CheckP);
        false -> xa_air_ra_allocate_opts(al_nth(0, Mir0), Target, CheckP)
    end,
    Fn1 = case al_truthy(FastRaP) of
        true -> nil;
        false -> xa_air_ra_remat_fn(AirFn, al_nth(0, Mir0), Ra0, Target)
    end,
    case (Fn1 =:= nil orelse Fn1 =:= []) of
        true -> [AirFn, Mir0, Ra0];
        false ->
            Mir1 = xa_be_a64_build_mir_with_scan_nhr(Fn1, Target, FnLblMap, NhrM),
            Ra1 = xa_air_ra_allocate_opts(al_nth(0, Mir1), Target, CheckP),
            case al_truthy(xa_air_ra_remat_better_p(Ra0, Ra1)) of
                true -> [Fn1, Mir1, Ra1];
                false -> [AirFn, Mir0, Ra0]
            end
    end.

%% True when every RA remat fixture source rematerializes through both real backend MIR builders with a smaller frame.
xa_be_a64_remat_st_loop(Srcs, Tx, Ta) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> true;
        false ->
            F = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(al_car(Srcs))))),
            case (al_truthy(xa_air_ra_bs_remat_ok_p(
                    F,
                    xa_be_x64_build_mir(F, Tx),
                    xa_be_x64_ra_remat(F, nil, true, Tx, nil),
                    Tx
                )) andalso
                al_truthy(xa_air_ra_bs_remat_ok_p(
                    F,
                    xa_be_a64_build_mir_with_scan(F, Ta, nil),
                    xa_be_a64_ra_remat(F, nil, true, Ta, nil),
                    Ta
                ))) of
                true -> xa_be_a64_remat_st_loop(al_cdr(Srcs), Tx, Ta);
                false -> nil
            end
    end.

%% Backend-level remat gate (`--call xa-be-a64-remat-selftest`): `(t "remat" 2)` when both fixtures pass on both targets.
xa_be_a64_remat_selftest() ->
    Srcs = [xa_air_ra_bs_remat_src(), xa_air_ra_bs_remat_src2()],
    [
        xa_be_a64_remat_st_loop(Srcs, xa_air_ra_target_x64(), xa_air_ra_target_a64()),
        "remat",
        xa_list_len(Srcs)
    ].

%% Compile one AIR-L function to peephole-optimized AArch64 IR using a prebuilt RA target and an optional module `sv-m`.
xa_be_a64_compile_fn_with_tgt_sv(AirLFn0, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM) ->
    xa_be_a64_compile_fn_with_tgt_sv_nhr(
        AirLFn0,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        Target,
        SvM,
        nil
    ).

%% `xa-be-a64-compile-fn-with-tgt-sv` with no-heap-regs facts `nhr` (nil, `'local`, or a module NHR map; see
%% `xa-be-a64-nhr-resolve`); runtime stubs tagged `a64-aead-hw` take their hand-written AESE/PMULL leaf body.
xa_be_a64_compile_fn_with_tgt_sv_nhr(AirLFn0, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM, Nhr) ->
    case al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(AirLFn0), "a64-aead-hw")) of
        true ->
            Fname = xa_air_fn_name(AirLFn0),
            xa_air_ok([xa_a64_aead_leaf_ir(Fname, xa_be_a64_fn_lbl(Fname, FnLblMap)), Cmod, [0, 0, 0, fast]]);
        false -> xa_be_a64_compile_air_fn_sv(AirLFn0, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM, Nhr)
    end.

%% Compile one AIR-L function body to peephole-optimized AArch64 IR with resolved NHR call facts `nhr`.
% local
xa_be_a64_compile_air_fn_sv(AirLFn0, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM, Nhr) ->
    Rm = xa_be_a64_ra_remat_nhr(
        AirLFn0,
        FastRaP,
        CheckP,
        Target,
        FnLblMap,
        xa_be_a64_nhr_resolve(Nhr, AirLFn0, Cmod, FastRaP)
    ),
    AirLFn = al_nth(0, Rm),
    MirRes = al_nth(1, Rm),
    Mfn = al_nth(0, MirRes),
    Vmap = al_nth(1, MirRes),
    Bmap = al_nth(3, MirRes),
    CloSelfVids = al_nth(4, MirRes),
    Fscan = al_nth(5, MirRes),
    CallUseM = al_nth(6, MirRes),
    RaRes = al_nth(2, Rm),
    RaChk = case al_truthy(CheckP) of
        true -> xa_air_ra_check_result(Mfn, Target, RaRes);
        false -> [true, nil]
    end,
    case al_null(al_nth(0, RaChk)) of
        true -> xa_air_err(("Post-RA check failed in " ++ (xa_air_fn_name(AirLFn) ++ (": " ++ xa_be_a64_join_errs(al_nth(1, RaChk))))));
        false ->
            Fname = xa_air_fn_name(AirLFn),
            NoguardP = xa_air_v_has_attr_p(xa_air_fn_attrs(AirLFn), "noguard"),
            Blks = xa_air_fn_blocks(AirLFn),
            Nblks = xa_air_v_nblks(Blks),
            BlRes = xa_be_a64_reserve_blk_lbls(Nblks, Cmod),
            BlkLblMap = al_car(BlRes),
            Cmod1 = al_cdr(BlRes),
            LocMap = case xa_air_ra_res_loc_vec(RaRes) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_ra_res_loc_map(RaRes)
            end,
            NVregs = al_len(xa_air_ra_mfn_vregs(Mfn)),
            UseCntM = al_cons(Vmap, xa_be_a64_count_fn_uses_v(Blks, Nblks, Vmap, NVregs)),
            HasSw = al_nth(2, Fscan),
            HasFp = al_nth(3, Fscan),
            BjoinM0 = xa_be_a64_build_bool_joins(Blks, 0, Nblks, UseCntM, #{}),
            BjoinM = case (al_len(BjoinM0) =:= 0) of
                true -> nil;
                false -> BjoinM0
            end,
            EmitOrd0 = xa_be_a64_partition_cold_order_ex(xa_air_ra_res_order(RaRes), Blks, BjoinM, nil, nil),
            EmitOrd = al_car(xa_air_opt_loop_layout(EmitOrd0, Blks, Bmap, nil, nil)),
            Fr0 = xa_be_a64_build_frame_with_scan(AirLFn, Mfn, RaRes, al_nth(2, MirRes), Fscan, nil),
            Em0 = xa_be_a64_emit_fn_body_ex(
                AirLFn,
                RaRes,
                LocMap,
                Vmap,
                Fr0,
                Target,
                CloSelfVids,
                FnLblMap,
                DataMap,
                BlkLblMap,
                Bmap,
                UseCntM,
                BjoinM,
                EmitOrd,
                HasSw,
                Cmod1
            ),
            NeedRetry = case al_truthy(xa_be_a64_fr_frameless_p(Fr0)) of
                true ->
                    xa_be_a64_ir_uses_neg_fp_p(al_car(Em0));
                false -> nil
            end,
            Fr = case al_truthy(NeedRetry) of
                true -> xa_be_a64_build_frame_with_scan(AirLFn, Mfn, RaRes, al_nth(2, MirRes), Fscan, true);
                false -> Fr0
            end,
            Em = case al_truthy(NeedRetry) of
                true ->
                    xa_be_a64_emit_fn_body_ex(
                        AirLFn,
                        RaRes,
                        LocMap,
                        Vmap,
                        Fr,
                        Target,
                        CloSelfVids,
                        FnLblMap,
                        DataMap,
                        BlkLblMap,
                        Bmap,
                        UseCntM,
                        BjoinM,
                        EmitOrd,
                        HasSw,
                        Cmod1
                    );
                false -> Em0
            end,
            SafeSlotMin = case al_truthy(HasFp) of
                true -> 0;
                false -> case (xa_be_a64_fr_alloca_base(Fr) < 0) of
                    true -> xa_be_a64_fr_tmp3(Fr);
                    false -> -1000000000
                end
            end,
            IrPeep = xa_be_a64_peephole_core_sv(xa_be_a64_peep_pre(al_car(Em)), SafeSlotMin, HasSw, CallUseM, SvM),
            IrTco = xa_be_a64_peep_sibling_tco(IrPeep, Fr, HasFp, SvM),
            IrRcs = xa_be_a64_remap_callee_saved(IrTco, Fr, CloSelfVids, HasFp, CallUseM),
            IrDss = xa_be_a64_dead_slot_stores(IrRcs, Fr, SafeSlotMin, HasFp),
            IrTrim = xa_be_a64_trim_frame(IrDss, Fr),
            IrCcsw = xa_be_a64_cold_call_sw(IrTrim, Fr, CloSelfVids, HasFp, CallUseM, al_cdr(Em)),
            SwRes = xa_be_a64_shrink_wrap(IrCcsw, Fr, NoguardP, HasFp, al_cdr(Em)),
            IrScm = xa_be_a64_peep_sink_cold_mov(al_car(SwRes)),
            IrThr = xa_be_a64_peep_thread_jmps_late(IrScm),
            HasVol = xa_be_a64_fn_has_vol_p(Blks, 0, Nblks),
            IrPair = xa_be_a64_peep_pair_ldst_ex(xa_be_a64_peep_post(IrThr), nil, HasVol),
            IrList = xa_be_a64_peep_final_reloads(IrPair, SafeSlotMin, nil),
            NewCmod = al_cdr(SwRes),
            NGcSlots = xa_be_a64_fr_n_tot(Fr),
            TotBytes = xa_be_a64_fr_tot_below(Fr),
            MinGuard = case al_truthy(xa_be_a64_fr_frameless_p(Fr)) of
                true -> 0;
                false -> al_wrap((TotBytes + 16))
            end,
            Chk = case al_truthy(CheckP) of
                true -> xa_be_a64_check_ir_full(IrList, xa_be_a64_fr_counted_p(Fr), NGcSlots, NoguardP, MinGuard);
                false -> [true]
            end,
            case al_null(al_car(Chk)) of
                true -> xa_air_err(("Post-emission A64 IR check failed in " ++ (Fname ++ (": " ++ xa_be_a64_join_errs(al_cdr(Chk))))));
                false -> xa_air_ok([IrList, NewCmod, [NVregs, NGcSlots, TotBytes, xa_air_ra_res_mode(RaRes)]])
            end
    end.

%% Compile one AIR-L function to peephole-optimized AArch64 IR using a prebuilt RA target: MIR build,
%% full or fast RA, optimistic frameless emission with automatic framed retry, and optional IR check.
xa_be_a64_compile_fn_with_tgt(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target) ->
    xa_be_a64_compile_fn_with_tgt_sv(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, nil).

%% Compile one AIR-L function to peephole-optimized AArch64 IR using a fresh AArch64 RA target.
xa_be_a64_compile_fn_opts(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP) ->
    xa_be_a64_compile_fn_with_tgt(
        AirLFn,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        xa_air_ra_target_a64()
    ).

%% Compile one AIR-L function to AArch64 IR with post-RA and post-emission checks enabled.
xa_be_a64_compile_fn(AirLFn, FnLblMap, DataMap, Cmod, FastRaP) ->
    xa_be_a64_compile_fn_opts(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, true).

%% Build a lookup map from AIR module `(data name kind payload)` declarations.
xa_be_a64_build_data_map_loop(Entries, Dm) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> Dm;
        false ->
            D = al_car(Entries),
            xa_be_a64_build_data_map_loop(
                al_cdr(Entries),
                al_put(Dm, al_str(al_nth(0, D)), [al_str(al_nth(1, D)), al_nth(2, D)])
            )
    end.

%% Compile a list of AIR-L functions sequentially with a hoisted RA target while threading `cmod`.
xa_be_a64_compile_mod_loop_with_tgt(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> xa_air_ok([lists:reverse(Acc), Cmod]);
        false ->
            Res = xa_be_a64_compile_fn_with_tgt(al_car(Funcs), FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target),
            case al_truthy(xa_air_err_p(Res)) of
                true -> Res;
                false ->
                    Payload = al_cdr(Res),
                    FnIr = al_nth(0, Payload),
                    Cmod1 = al_nth(1, Payload),
                    xa_be_a64_compile_mod_loop_with_tgt(
                        al_cdr(Funcs),
                        FnLblMap,
                        DataMap,
                        Cmod1,
                        FastRaP,
                        CheckP,
                        Target,
                        al_cons(FnIr, Acc)
                    )
            end
    end.

%% Compile a list of AIR-L functions sequentially while hoisting the AArch64 RA target once.
xa_be_a64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Acc) ->
    xa_be_a64_compile_mod_loop_with_tgt(
        Funcs,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        xa_air_ra_target_a64(),
        Acc
    ).

%% Compile a module's functions sequentially with post-RA and post-emission checks enabled.
xa_be_a64_compile_mod_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Acc) ->
    xa_be_a64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, true, Acc).

%% Fork a clean per-worker `cmod` with a disjoint label-id base and empty local intern logs for parallel compilation.
xa_be_a64_cmod_chunk_init(Mod, BaseId) ->
    V = al_cdr(al_cdr(al_cdr(Mod))),
    Nv = al_put(al_put(al_put(al_put(al_put(al_put(V, 5, nil), 7, nil), 9, nil), 11, nil), 12, nil), 13, nil),
    [nil | [nil | al_cons(BaseId, Nv)]].

%% Write merged symbol/string/bigint/quote/data intern tables and advanced id counter back into `cmod`.
xa_be_a64_cmod_merge_final(Mod, NewId, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    V = al_cdr(al_cdr(al_cdr(Mod))),
    V1 = al_put(al_put(al_put(al_put(V, 6, Syms), 7, Symord), 8, Strs), 9, Strord),
    V2 = al_put(al_put(al_put(al_put(V1, 10, Bigs), 11, Bigord), 12, Quos), 13, Data),
    [nil | [nil | al_cons(NewId, al_put(V2, 5, nil))]].

%% Split the first `k` items off a work list to partition functions across parallel compiler workers.
xa_be_a64_par_take_drop(Xs, K, Acc) ->
    case ((K =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> al_cons(lists:reverse(Acc), Xs);
        false -> xa_be_a64_par_take_drop(al_cdr(Xs), (K - 1), al_cons(al_car(Xs), Acc))
    end.

%% Merge a worker's newly interned symbol, string, or bigint entries into the master lookup map.
xa_be_a64_par_merge_intern(Ord, Tbl) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Tbl;
        false ->
            It = al_car(Ord),
            T0 = case (Tbl =:= nil orelse Tbl =:= []) of
                true -> #{};
                false -> Tbl
            end,
            case (not maps:is_key(al_cdr(It), T0)) of
                true -> xa_be_a64_par_merge_intern(al_cdr(Ord), al_put(T0, al_cdr(It), al_car(It)));
                false -> xa_be_a64_par_merge_intern(al_cdr(Ord), T0)
            end
    end.

%% Partition a function list into `nworkers` balanced worker tasks with disjoint `cmod` id ranges and optional `sv-m`.
xa_be_a64_par_split_tasks_sv(Funcs, K, Nworkers, Q, R, Id0, IdStep, Cmod, FnLblMap, DataMap, FastRaP, CheckP, SvM, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ck = (Q + case (K < R) of
    true -> 1;
    false -> 0
end),
            Pr = xa_be_a64_par_take_drop(Funcs, Ck, nil),
            Task = [(Id0 + ((K + 1) * IdStep)), al_car(Pr), Cmod, FnLblMap, DataMap, FastRaP, CheckP, SvM],
            xa_be_a64_par_split_tasks_sv(
                al_cdr(Pr),
                (K + 1),
                Nworkers,
                Q,
                R,
                Id0,
                IdStep,
                Cmod,
                FnLblMap,
                DataMap,
                FastRaP,
                CheckP,
                SvM,
                al_cons(Task, Acc)
            )
    end.

%% Partition a function list into `nworkers` balanced worker tasks with disjoint `cmod` id ranges.
xa_be_a64_par_split_tasks(Funcs, K, Nworkers, Q, R, Id0, IdStep, Cmod, FnLblMap, DataMap, FastRaP, CheckP, Acc) ->
    xa_be_a64_par_split_tasks_sv(
        Funcs,
        K,
        Nworkers,
        Q,
        R,
        Id0,
        IdStep,
        Cmod,
        FnLblMap,
        DataMap,
        FastRaP,
        CheckP,
        nil,
        Acc
    ).

%% Worker entry point compiling one chunk of AIR-L functions to AArch64 IR lists.
xa_be_a64_par_compile_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkFuncs = al_nth(1, Task),
    Cmod = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    FastRaP = al_nth(5, Task),
    CheckP = al_nth(6, Task),
    M0 = xa_be_a64_cmod_chunk_init(Cmod, BaseId),
    xa_be_a64_compile_mod_loop_opts(ChunkFuncs, FnLblMap, DataMap, M0, FastRaP, CheckP, nil).

%% Merge parallel worker IR lists and intern tables back into deterministic order.
xa_be_a64_par_merge_res(ResVec, Idx, Nchunks, Cmod, NewId, IrsRev, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    case (Idx >= Nchunks) of
        true ->
            xa_air_ok(
                [
                    lists:reverse(IrsRev),
                    xa_be_a64_cmod_merge_final(Cmod, NewId, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data)
                ]
            );
        false ->
            Cr = al_at(ResVec, Idx),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> Cr;
                false ->
                    Pl = al_cdr(Cr),
                    Cirs = al_nth(0, Pl),
                    Cm = al_nth(1, Pl),
                    Csymord = xa_cmod_xcmsymord(Cm),
                    Cstrord = xa_cmod_xcmstrord(Cm),
                    Cbigord = xa_cmod_xcmbigord(Cm),
                    Cquos = xa_cmod_xcmquos(Cm),
                    Cdata = xa_cmod_xcmdata(Cm),
                    xa_be_a64_par_merge_res(
                        ResVec,
                        al_wrap((Idx + 1)),
                        Nchunks,
                        Cmod,
                        NewId,
                        xa_rev_prepend(Cirs, IrsRev),
                        xa_be_a64_par_merge_intern(Csymord, Syms),
                        xa_append_fast(Csymord, Symord),
                        xa_be_a64_par_merge_intern(Cstrord, Strs),
                        xa_append_fast(Cstrord, Strord),
                        xa_be_a64_par_merge_intern(Cbigord, Bigs),
                        xa_append_fast(Cbigord, Bigord),
                        xa_append_fast(Cquos, Quos),
                        xa_append_fast(Cdata, Data)
                    )
            end
    end.

%% Compile AIR-L functions on 8 `pmap-vec` workers when `nfuncs >= 32` (quote labels pre-registered), else sequentially.
xa_be_a64_compile_mod_par(Funcs, FnLblMap, DataMap, Cmod0, FastRaP, CheckP) ->
    Nfuncs = xa_list_len(Funcs),
    Cmod = case (Nfuncs < 32) of
        true -> Cmod0;
        false -> xa_cmod_prereg_quote_dm(DataMap, Cmod0)
    end,
    case (Nfuncs < 32) of
        true -> xa_be_a64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, nil);
        false ->
            Nworkers = 8,
            Q = al_div(Nfuncs, Nworkers),
            R = al_mod(Nfuncs, Nworkers),
            Id0 = xa_cmod_xcmid(Cmod),
            IdStep = 10000000,
            Tasks = xa_be_a64_par_split_tasks(
                Funcs,
                0,
                Nworkers,
                Q,
                R,
                Id0,
                IdStep,
                Cmod,
                FnLblMap,
                DataMap,
                FastRaP,
                CheckP,
                nil
            ),
            ResVec = pmap_vec(fun xa_be_a64_par_compile_chunk/1, Tasks),
            NewId = (Id0 + ((Nworkers + 1) * IdStep)),
            xa_be_a64_par_merge_res(
                ResVec,
                0,
                Nworkers,
                Cmod,
                NewId,
                nil,
                xa_cmod_xcmsyms(Cmod),
                xa_cmod_xcmsymord(Cmod),
                xa_cmod_xcmstrs(Cmod),
                xa_cmod_xcmstrord(Cmod),
                xa_cmod_xcmbigs(Cmod),
                xa_cmod_xcmbigord(Cmod),
                xa_cmod_xcmquos(Cmod),
                xa_cmod_xcmdata(Cmod)
            )
    end.

%% Compile and immediately stream-assemble functions into one packed `i64-vec` code chunk using optional module `sv-m`.
xa_be_a64_compile_fns_packed_loop_sv(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, Sst, SvM) ->
    xa_be_a64_compile_fns_packed_loop_nhr(
        Funcs,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        Target,
        Sst,
        SvM,
        nil
    ).

%% `xa-be-a64-compile-fns-packed-loop-sv` threading no-heap-regs facts `nhr` (see `xa-be-a64-nhr-resolve`).
xa_be_a64_compile_fns_packed_loop_nhr(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, Sst, SvM, Nhr) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> xa_air_ok([xa_be_a64_stream_finish_chunk(Sst), Cmod]);
        false ->
            Res = xa_be_a64_compile_fn_with_tgt_sv_nhr(
                al_car(Funcs),
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                CheckP,
                Target,
                SvM,
                Nhr
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> Res;
                false ->
                    Payload = al_cdr(Res),
                    FnIr = al_nth(0, Payload),
                    Cmod1 = al_nth(1, Payload),
                    Sst1 = xa_be_a64_stream_add_fn_ir(FnIr, 0, Sst),
                    xa_be_a64_compile_fns_packed_loop_nhr(
                        al_cdr(Funcs),
                        FnLblMap,
                        DataMap,
                        Cmod1,
                        FastRaP,
                        CheckP,
                        Target,
                        Sst1,
                        SvM,
                        Nhr
                    )
            end
    end.

%% Compile and immediately stream-assemble functions into one packed `i64-vec` code chunk to bound peak memory.
xa_be_a64_compile_fns_packed_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, Sst) ->
    xa_be_a64_compile_fns_packed_loop_sv(
        Funcs,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        Target,
        Sst,
        nil
    ).

%% Worker entry point compiling and stream-assembling a chunk of functions into a packed code chunk.
xa_be_a64_par_compile_packed_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkFuncs = al_nth(1, Task),
    Cmod = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    FastRaP = al_nth(5, Task),
    CheckP = al_nth(6, Task),
    SvM = case (xa_list_len(Task) > 7) of
        true -> al_nth(7, Task);
        false -> nil
    end,
    Nhr = case (xa_list_len(Task) > 8) of
        true -> al_nth(8, Task);
        false -> nil
    end,
    M0 = xa_be_a64_cmod_chunk_init(Cmod, BaseId),
    xa_be_a64_compile_fns_packed_loop_nhr(
        ChunkFuncs,
        FnLblMap,
        DataMap,
        M0,
        FastRaP,
        CheckP,
        xa_air_ra_target_a64(),
        xa_be_a64_stream_new(0, nil),
        SvM,
        Nhr
    ).

%% Merge parallel-assembled packed code chunks and intern tables in deterministic worker order.
xa_be_a64_par_merge_packed_res(ResVec, Idx, Nchunks, Cmod, NewId, ChunksRev, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    case (Idx >= Nchunks) of
        true ->
            xa_air_ok(
                [
                    lists:reverse(ChunksRev),
                    xa_be_a64_cmod_merge_final(Cmod, NewId, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data)
                ]
            );
        false ->
            Cr = al_at(ResVec, Idx),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> Cr;
                false ->
                    Pl = al_cdr(Cr),
                    Ch = al_nth(0, Pl),
                    Cm = al_nth(1, Pl),
                    Csymord = xa_cmod_xcmsymord(Cm),
                    Cstrord = xa_cmod_xcmstrord(Cm),
                    Cbigord = xa_cmod_xcmbigord(Cm),
                    Cquos = xa_cmod_xcmquos(Cm),
                    Cdata = xa_cmod_xcmdata(Cm),
                    xa_be_a64_par_merge_packed_res(
                        ResVec,
                        al_wrap((Idx + 1)),
                        Nchunks,
                        Cmod,
                        NewId,
                        al_cons(Ch, ChunksRev),
                        xa_be_a64_par_merge_intern(Csymord, Syms),
                        xa_append_fast(Csymord, Symord),
                        xa_be_a64_par_merge_intern(Cstrord, Strs),
                        xa_append_fast(Cstrord, Strord),
                        xa_be_a64_par_merge_intern(Cbigord, Bigs),
                        xa_append_fast(Cbigord, Bigord),
                        xa_append_fast(Cquos, Quos),
                        xa_append_fast(Cdata, Data)
                    )
            end
    end.

%% Compile and stream-assemble a module into packed code chunks using 8 parallel workers for `nfuncs >= 32`.
xa_be_a64_compile_mod_packed_par(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP) ->
    xa_be_a64_compile_mod_packed_par_nhr(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, nil).

%% `xa-be-a64-compile-mod-packed-par` with no-heap-regs facts `nhr` (nil for runtime modules, a module map for user code).
xa_be_a64_compile_mod_packed_par_nhr(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Nhr) ->
    Nfuncs = xa_list_len(Funcs),
    SvM = xa_be_a64_compute_sv_lbls(Funcs, FnLblMap),
    case (Nfuncs < 32) of
        true ->
            R = xa_be_a64_compile_fns_packed_loop_nhr(
                Funcs,
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                CheckP,
                xa_air_ra_target_a64(),
                xa_be_a64_stream_new(0, nil),
                SvM,
                Nhr
            ),
            case al_truthy(xa_air_err_p(R)) of
                true -> R;
                false -> xa_air_ok([[al_nth(0, al_cdr(R))], al_nth(1, al_cdr(R))])
            end;
        false ->
            Nworkers = 8,
            Q = al_div(Nfuncs, Nworkers),
            R_1 = al_mod(Nfuncs, Nworkers),
            Id0 = xa_cmod_xcmid(Cmod),
            IdStep = 10000000,
            Tasks = xa_be_a64_par_tasks_add_nhr(
                xa_be_a64_par_split_tasks_sv(
                    Funcs,
                    0,
                    Nworkers,
                    Q,
                    R_1,
                    Id0,
                    IdStep,
                    Cmod,
                    FnLblMap,
                    DataMap,
                    FastRaP,
                    CheckP,
                    SvM,
                    nil
                ),
                0,
                Nworkers,
                Nhr
            ),
            ResVec = pmap_vec(fun xa_be_a64_par_compile_packed_chunk/1, Tasks),
            NewId = (Id0 + ((Nworkers + 1) * IdStep)),
            xa_be_a64_par_merge_packed_res(
                ResVec,
                0,
                Nworkers,
                Cmod,
                NewId,
                nil,
                xa_cmod_xcmsyms(Cmod),
                xa_cmod_xcmsymord(Cmod),
                xa_cmod_xcmstrs(Cmod),
                xa_cmod_xcmstrord(Cmod),
                xa_cmod_xcmbigs(Cmod),
                xa_cmod_xcmbigord(Cmod),
                xa_cmod_xcmquos(Cmod),
                xa_cmod_xcmdata(Cmod)
            )
    end.

%% Analyze only the raw forms that can affect the single-value return summary. The lowered worker audit
%% below makes this prediction safe even if a future Alien-S construct is not recognized here.
% local
xa_be_a64_rt_sv_body(Xs, Next, Deps, FnLblMap) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> case (Next =:= nil orelse Next =:= []) of
            true -> al_cons(true, Deps);
            false -> xa_be_a64_rt_sv_body(al_car(Next), al_cdr(Next), Deps, FnLblMap)
        end;
        false -> case (not al_pairp(al_car(Xs))) of
            true -> xa_be_a64_rt_sv_body(al_cdr(Xs), Next, Deps, FnLblMap);
            false -> F = al_car(Xs),
            Op = al_car(F),
            case Op of
                ret -> case al_pairp(al_cdr(al_cdr(F))) of
                    true -> nil;
                    false -> xa_be_a64_rt_sv_body(al_cdr(Xs), Next, Deps, FnLblMap)
                end;
                'tailcall-clo' -> nil;
                tailcall -> Nm = xa_air_rt_lbl_str(al_car(al_cdr(F))),
                case al_truthy(xa_air_rt_nogc_ext_p(Nm)) of
                    true ->
                        case al_truthy(xa_be_a64_peep_rt_sv_p(Nm)) of
                            true -> xa_be_a64_rt_sv_body(al_cdr(Xs), Next, Deps, FnLblMap);
                            false -> nil
                        end;
                    false -> xa_be_a64_rt_sv_body(al_cdr(Xs), Next, al_cons(xa_be_a64_fn_lbl(Nm, FnLblMap), Deps), FnLblMap)
                end;
                impl -> xa_be_a64_rt_sv_body(
                    xa_air_rt_pick_impl(al_cdr(F), "aarch64"),
                    al_cons(al_cdr(Xs), Next),
                    Deps,
                    FnLblMap
                );
                _ -> xa_be_a64_rt_sv_body(F, al_cons(al_cdr(Xs), Next), Deps, FnLblMap)
            end
        end
    end.

%% Seed the shared return map and tail dependencies with the original (not lowered) runtime form order.
% local
xa_be_a64_rt_sv_init(Rforms, FnLblMap, SvM, Deps) ->
    case (Rforms =:= nil orelse Rforms =:= []) of
        true -> xa_be_a64_sv_fixpoint(Deps, SvM);
        false ->
            Hdr = xa_air_rt_parse_routine_hdr(al_car(Rforms)),
            Nm = xa_be_a64_fn_lbl(al_car(Hdr), FnLblMap),
            R = xa_be_a64_rt_sv_body(al_nth(4, Hdr), nil, nil, FnLblMap),
            case (R =:= nil orelse R =:= []) of
                true -> xa_be_a64_rt_sv_init(al_cdr(Rforms), FnLblMap, SvM, Deps);
                false ->
                    xa_be_a64_rt_sv_init(
                        al_cdr(Rforms),
                        FnLblMap,
                        al_put(SvM, Nm, true),
                        case al_null(al_cdr(R)) of
                            true -> Deps;
                            false -> al_cons(al_cons(Nm, al_cdr(R)), Deps)
                        end
                    )
            end
    end.

%% Confirm global predictions against each lowered AIR-L function and the same tail dependency relation.
% local
xa_be_a64_rt_sv_matches_p(Fns, FnLblMap, SvM) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> true;
        false ->
            Fn = al_car(Fns),
            Blks = xa_air_fn_blocks(Fn),
            Nm = xa_be_a64_fn_lbl(xa_air_fn_name(Fn), FnLblMap),
            R = xa_be_a64_sv_scan_blks(Blks, 0, xa_air_v_nblks(Blks), FnLblMap, nil),
            Ok = case al_truthy(al_car(R)) of true -> xa_be_a64_sv_deps_ok_p(al_cdr(R), SvM); false -> nil end,
            case ((not (Ok =:= nil orelse Ok =:= [])) =:= maps:is_key(Nm, SvM)) of
                true ->
                    xa_be_a64_rt_sv_matches_p(al_cdr(Fns), FnLblMap, SvM);
                false -> nil
            end
    end.

%% Lower and assemble one trusted runtime slice on the same worker, keeping AIR-L off the handoff path.
% local
xa_be_a64_full_rt_chunk(Task) ->
    RtLbls = al_nth(3, Task),
    Shared = al_nth(7, Task),
    Fns = xa_air_rt_lower_routines(al_nth(1, Task), "aarch64", al_car(Shared)),
    SvM = al_cdr(Shared),
    Cm = xa_be_a64_cmod_chunk_init(al_nth(2, Task), al_car(Task)),
    case al_truthy(xa_be_a64_rt_sv_matches_p(Fns, RtLbls, SvM)) of
        true ->
            xa_be_a64_compile_fns_packed_loop_sv(
                Fns,
                RtLbls,
                al_nth(4, Task),
                Cm,
                nil,
                nil,
                xa_air_ra_target_a64(),
                xa_be_a64_stream_new(0, nil),
                SvM
            );
        false -> nil
    end.

%% A prediction mismatch discards every packed worker result before linking.
% local
xa_be_a64_full_rt_lowered_p(Chunks, I, N) ->
    case (I >= N) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not al_null(al_at(Chunks, I))) of
                true ->
                    xa_be_a64_full_rt_lowered_p(Chunks, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Keep the original eight-way partition and deterministic symbol ranges, exchanging packed code, not lowered AIR-L.
xa_be_a64_compile_full_rt_packed(Rforms, Sigs, FnLblMap, DataMap, Cmod) ->
    Nworkers = 8,
    N = xa_list_len(Rforms),
    Q = al_wrap(al_div(N, Nworkers)),
    R = al_mod(N, Nworkers),
    Id0 = xa_cmod_xcmid(Cmod),
    IdStep = 10000000,
    SvM = xa_be_a64_rt_sv_init(Rforms, FnLblMap, #{}, nil),
    Tasks = xa_be_a64_par_split_tasks_sv(
        Rforms,
        0,
        Nworkers,
        Q,
        R,
        Id0,
        IdStep,
        Cmod,
        FnLblMap,
        DataMap,
        nil,
        nil,
        al_cons(Sigs, SvM),
        nil
    ),
    ResVec = pmap_vec(fun xa_be_a64_full_rt_chunk/1, Tasks),
    NewId = al_wrap((Id0 + al_wrap((al_wrap((Nworkers + 1)) * IdStep)))),
    case al_truthy(xa_be_a64_full_rt_lowered_p(ResVec, 0, Nworkers)) of
        true ->
            xa_be_a64_par_merge_packed_res(
                ResVec,
                0,
                Nworkers,
                Cmod,
                NewId,
                nil,
                xa_cmod_xcmsyms(Cmod),
                xa_cmod_xcmsymord(Cmod),
                xa_cmod_xcmstrs(Cmod),
                xa_cmod_xcmstrord(Cmod),
                xa_cmod_xcmbigs(Cmod),
                xa_cmod_xcmbigord(Cmod),
                xa_cmod_xcmquos(Cmod),
                xa_cmod_xcmdata(Cmod)
            );
        false ->
            xa_be_a64_compile_mod_packed_par(
                xa_air_rt_lower_routines(Rforms, "aarch64", Sigs),
                FnLblMap,
                DataMap,
                Cmod,
                nil,
                nil
            )
    end.

%% Return true for known single-value Alien builtins guaranteed to return 1 value with `[x28+224] == 0`.
xa_be_a64_ast_sv_builtin_p(Bn) ->
    (is_list(Bn) andalso
        (al_len(Bn) >= 1) andalso
        ((Bn =:= "+") orelse
            (Bn =:= "-") orelse
            (Bn =:= "*") orelse
            (Bn =:= "/") orelse
            (Bn =:= "mod") orelse
            (Bn =:= "fx+") orelse
            (Bn =:= "fx-") orelse
            (Bn =:= "fx*") orelse
            (Bn =:= "fx/") orelse
            (Bn =:= "fxmod") orelse
            (Bn =:= "fxand") orelse
            (Bn =:= "fxor") orelse
            (Bn =:= "fxxor") orelse
            (Bn =:= "fxshl") orelse
            (Bn =:= "fxshr") orelse
            (Bn =:= "fx=") orelse
            (Bn =:= "fx<") orelse
            (Bn =:= "fx<=") orelse
            (Bn =:= "fx>") orelse
            (Bn =:= "fx>=") orelse
            (Bn =:= "=") orelse
            (Bn =:= "<") orelse
            (Bn =:= "<=") orelse
            (Bn =:= ">") orelse
            (Bn =:= ">=") orelse
            (Bn =:= "eq") orelse
            (Bn =:= "equal") orelse
            (Bn =:= "null") orelse
            (Bn =:= "not") orelse
            (Bn =:= "pairp") orelse
            (Bn =:= "symbolp") orelse
            (Bn =:= "stringp") orelse
            (Bn =:= "numberp") orelse
            (Bn =:= "f64p") orelse
            (Bn =:= "vecp") orelse
            (Bn =:= "mapp") orelse
            (Bn =:= "car") orelse
            (Bn =:= "cdr") orelse
            (Bn =:= "cadr") orelse
            (Bn =:= "cddr") orelse
            (Bn =:= "caar") orelse
            (Bn =:= "cdar") orelse
            (Bn =:= "cons") orelse
            (Bn =:= "list") orelse
            (Bn =:= "vec") orelse
            (Bn =:= "len") orelse
            (Bn =:= "length") orelse
            (Bn =:= "at") orelse
            (Bn =:= "put") orelse
            (Bn =:= "get") orelse
            (Bn =:= "get-or") orelse
            (Bn =:= "has") orelse
            (Bn =:= "del") orelse
            (Bn =:= "cat") orelse
            (Bn =:= "sub") orelse
            (Bn =:= "byte") orelse
            (Bn =:= "char-code") orelse
            (Bn =:= "char-code-at") orelse
            (Bn =:= "substring") orelse
            (Bn =:= "reverse") orelse
            (Bn =:= "string-append") orelse
            (Bn =:= "string-downcase") orelse
            (Bn =:= "bytes-concat") orelse
            (Bn =:= "bytes-skip-ws") orelse
            (Bn =:= "bytes-scan-atom") orelse
            (Bn =:= "bytes-find-byte") orelse
            (Bn =:= "str-range-to-sym") orelse
            (Bn =:= "str-range-to-str") orelse
            (Bn =:= "slice") orelse
            (Bn =:= "vec-ref") orelse
            (Bn =:= "vec-len") orelse
            (Bn =:= "map") orelse
            (Bn =:= "make-map") orelse
            (Bn =:= "map-get") orelse
            (Bn =:= "map-put") orelse
            (Bn =:= "map-get-or") orelse
            (Bn =:= "map-has") orelse
            (Bn =:= "map-del") orelse
            (Bn =:= "map-keys") orelse
            (Bn =:= "map-len") orelse
            (Bn =:= "int") orelse
            (Bn =:= "str") orelse
            (Bn =:= "sym") orelse
            (Bn =:= "format-sexp") orelse
            (Bn =:= "string-to-symbol") orelse
            (Bn =:= "symbol-to-string") orelse
            (Bn =:= "string-to-number") orelse
            (Bn =:= "number-to-string") orelse
            (Bn =:= "error") orelse
            (Bn =:= "string-ref") orelse
            (Bn =:= "append") orelse
            (Bn =:= "assoc") orelse
            (Bn =:= "nth") orelse
            (Bn =:= "elt") orelse
            (Bn =:= "member"))).

%% Push tail expression of every `cond` clause onto the AST single-value scan stack.
xa_be_a64_ast_sv_push_cond(Cls, Env, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl))) of
                true ->
                    Tl = case al_pairp(al_cdr(Cl)) of
                        true -> al_car(lists:reverse(al_cdr(Cl)));
                        false -> al_car(Cl)
                    end,
                    xa_be_a64_ast_sv_push_cond(al_cdr(Cls), Env, al_cons(al_cons(Tl, Env), Stk));
                false -> xa_be_a64_ast_sv_push_cond(al_cdr(Cls), Env, Stk)
            end
    end.

%% Push tail expression of every `case` clause onto the AST single-value scan stack.
xa_be_a64_ast_sv_push_case(Cls, Env, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso
                al_truthy(xa_air_proper_list_p(Cl)) andalso
                al_pairp(al_cdr(Cl))) of
                true ->
                    xa_be_a64_ast_sv_push_case(
                        al_cdr(Cls),
                        Env,
                        al_cons(al_cons(al_car(lists:reverse(al_cdr(Cl))), Env), Stk)
                    );
                false -> xa_be_a64_ast_sv_push_case(al_cdr(Cls), Env, Stk)
            end
    end.

%% Push every expression in `es` onto the AST single-value scan stack (used for `or`, where any arm may return).
xa_be_a64_ast_sv_push_all(Es, Env, Stk) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Stk;
        false -> xa_be_a64_ast_sv_push_all(al_cdr(Es), Env, al_cons(al_cons(al_car(Es), Env), Stk))
    end.

%% Iteratively scan tail AST expressions of one function to verify single-value return; returns `(cons ok-p dep-lbls)`.
xa_be_a64_ast_sv_expr_loop(Stk, FnSigs, FnLblMap, Deps) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(true, Deps);
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_car(It),
            Env = al_cdr(It),
            case ((not (is_list(E) andalso E =/= [])) orelse (not al_truthy(xa_air_proper_list_p(E)))) of
                true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                false -> case (not is_atom(al_car(E))) of
                    true -> [nil];
                    false -> Hn0 = al_str(al_car(E)),
                    IsAli = xa_bi_alias_p(Hn0),
                    Hn = case al_truthy(IsAli) of
                        true -> xa_bi_name(Hn0);
                        false -> Hn0
                    end,
                    Args = al_cdr(E),
                    case ((Hn =:= "quote") orelse
                        (Hn =:= "lambda") orelse
                        (Hn =:= "__xa_vec_lit") orelse
                        (Hn =:= "__xa_while") orelse
                        (Hn =:= "__xa_setq") orelse
                        (Hn =:= "__xa_raw_f64_struct") orelse
                        (Hn =:= "__xa_raw_f64_ref") orelse
                        (Hn =:= "__xa_raw_i64_struct") orelse
                        (Hn =:= "__xa_raw_i64_ref") orelse
                        (Hn =:= "__xa_plain_vec_p") orelse
                        (Hn =:= "__xa_raw_f64_struct_p") orelse
                        (Hn =:= "__xa_raw_i64_struct_p")) of
                        true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                        false -> case (Hn =:= "values") of
                            true -> case (xa_list_len(Args) =:= 1) of
                                true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                false -> [nil]
                            end;
                            false -> case (Hn =:= "__xa_uniq") of
                                true -> xa_be_a64_ast_sv_expr_loop(
                                    case al_pairp(al_cdr(Args)) of
                                        true -> al_cons(al_cons(al_nth(1, Args), Env), Rem);
                                        false -> Rem
                                    end,
                                    FnSigs,
                                    FnLblMap,
                                    Deps
                                );
                                false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena") orelse (Hn =:= "and")) of
                                    true -> xa_be_a64_ast_sv_expr_loop(
                                        case (Args =:= nil orelse Args =:= []) of
                                            true -> Rem;
                                            false -> al_cons(al_cons(al_car(lists:reverse(Args)), Env), Rem)
                                        end,
                                        FnSigs,
                                        FnLblMap,
                                        Deps
                                    );
                                    false -> case (Hn =:= "or") of
                                        true -> xa_be_a64_ast_sv_expr_loop(xa_be_a64_ast_sv_push_all(Args, Env, Rem), FnSigs, FnLblMap, Deps);
                                        false -> case (Hn =:= "if") of
                                            true -> case al_null(al_cdr(Args)) of
                                                true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                                false ->
                                                    S1 = al_cons(al_cons(al_nth(1, Args), Env), Rem),
                                                    S2 = case al_pairp(al_cdr(al_cdr(Args))) of
                                                        true -> al_cons(al_cons(al_nth(2, Args), Env), S1);
                                                        false -> S1
                                                    end,
                                                    xa_be_a64_ast_sv_expr_loop(S2, FnSigs, FnLblMap, Deps)
                                            end;
                                            false -> case (Hn =:= "cond") of
                                                true -> xa_be_a64_ast_sv_expr_loop(xa_be_a64_ast_sv_push_cond(Args, Env, Rem), FnSigs, FnLblMap, Deps);
                                                false -> case (Hn =:= "case") of
                                                    true -> case (Args =:= nil orelse Args =:= []) of
                                                        true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                                        false ->
                                                            xa_be_a64_ast_sv_expr_loop(
                                                                xa_be_a64_ast_sv_push_case(al_cdr(Args), Env, Rem),
                                                                FnSigs,
                                                                FnLblMap,
                                                                Deps
                                                            )
                                                    end;
                                                    false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                                        true -> case ((Args =:= nil orelse Args =:= []) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                                            true -> [nil];
                                                            false ->
                                                                Nenv = xa_air_l_bind_let_names(al_car(Args), Env),
                                                                Bdy = al_cdr(Args),
                                                                xa_be_a64_ast_sv_expr_loop(
                                                                    case (Bdy =:= nil orelse Bdy =:= []) of
                                                                        true -> Rem;
                                                                        false -> al_cons(al_cons(al_car(lists:reverse(Bdy)), Nenv), Rem)
                                                                    end,
                                                                    FnSigs,
                                                                    FnLblMap,
                                                                    Deps
                                                                )
                                                        end;
                                                        false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                                            true -> case ((Args =:= nil orelse Args =:= []) orelse
                                                                al_null(al_cdr(Args)) orelse
                                                                (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                                                true -> [nil];
                                                                false ->
                                                                    Nenv_1 = xa_air_l_bind_sym_names(al_car(Args), Env),
                                                                    Bdy_1 = al_cdr(al_cdr(Args)),
                                                                    xa_be_a64_ast_sv_expr_loop(
                                                                        case (Bdy_1 =:= nil orelse Bdy_1 =:= []) of
                                                                            true -> Rem;
                                                                            false -> al_cons(al_cons(al_car(lists:reverse(Bdy_1)), Nenv_1), Rem)
                                                                        end,
                                                                        FnSigs,
                                                                        FnLblMap,
                                                                        Deps
                                                                    )
                                                            end;
                                                            false -> case (Hn =:= "apply") of
                                                                true -> case ((is_list(Args) andalso Args =/= []) andalso
                                                                    is_atom(al_car(Args)) andalso
                                                                    al_truthy(begin
                                                                        An0 = al_str(al_car(Args)),
                                                                        AAli = xa_bi_alias_p(An0),
                                                                        An = case al_truthy(AAli) of
                                                                            true -> xa_bi_name(An0);
                                                                            false -> An0
                                                                        end,
                                                                        case (al_truthy(AAli) orelse (not al_truthy(xa_sb_has_p(An0, Env)))) of
                                                                            true ->
                                                                                ((An =:= "+") orelse
                                                                                    (An =:= "*") orelse
                                                                                    (An =:= "list") orelse
                                                                                    (An =:= "vec") orelse
                                                                                    (An =:= "append") orelse
                                                                                    (An =:= "string-append"));
                                                                            false -> nil
                                                                        end
                                                                    end)) of
                                                                    true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                                                    false -> [nil]
                                                                end;
                                                                false -> case ((Hn =:= "catch-return") orelse (Hn =:= "return-val") orelse (Hn =:= "->>")) of
                                                                    true -> [nil];
                                                                    false -> case al_truthy(IsAli) of
                                                                        true -> case al_truthy(xa_be_a64_ast_sv_builtin_p(Hn)) of
                                                                            true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                                                            false -> [nil]
                                                                        end;
                                                                        false -> case al_truthy(xa_sb_has_p(Hn, Env)) of
                                                                            true -> [nil];
                                                                            false -> case al_truthy(xa_sb_has_p(Hn, FnSigs)) of
                                                                                true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, al_cons(xa_be_a64_fn_lbl(Hn, FnLblMap), Deps));
                                                                                false -> case al_truthy(xa_be_a64_ast_sv_builtin_p(Hn)) of
                                                                                    true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                                                                    false -> [nil]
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
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Initial scan of parsed top-level AST defs for single-value return eligibility in the fused parallel pipeline.
xa_be_a64_ast_sv_init(Defs, FnSigs, FnLblMap, SvM, Deps) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_cons(SvM, Deps);
        false ->
            D = al_car(Defs),
            Fname = al_nth(0, D),
            Sig = xa_sb_get_val(Fname, FnSigs),
            Body = al_nth(4, D),
            IsMain = al_nth(5, D),
            case ((not al_truthy(IsMain)) andalso
                (not (Sig =:= nil orelse Sig =:= [])) andalso
                (not (al_nth(1, Sig) > 1)) andalso
                (is_list(Body) andalso Body =/= [])) of
                true ->
                    Flbl = xa_be_a64_fn_lbl(Fname, FnLblMap),
                    Env0 = xa_air_l_seed_param_names_set(al_nth(9, D), #{}),
                    Sr = xa_be_a64_ast_sv_expr_loop([al_cons(al_car(lists:reverse(Body)), Env0)], FnSigs, FnLblMap, nil),
                    case al_truthy(al_car(Sr)) of
                        true ->
                            xa_be_a64_ast_sv_init(
                                al_cdr(Defs),
                                FnSigs,
                                FnLblMap,
                                al_put(SvM, Flbl, true),
                                case al_null(al_cdr(Sr)) of
                                    true -> Deps;
                                    false -> al_cons(al_cons(Flbl, al_cdr(Sr)), Deps)
                                end
                            );
                        false -> xa_be_a64_ast_sv_init(al_cdr(Defs), FnSigs, FnLblMap, SvM, Deps)
                    end;
                false -> xa_be_a64_ast_sv_init(al_cdr(Defs), FnSigs, FnLblMap, SvM, Deps)
            end
    end.

%% Compute the conservative set of top-level user function labels guaranteed to return with `[x28+224] == 0`
%% for the fused parallel AArch64 pipeline (`>=64` defs).
xa_be_a64_compute_ast_sv_lbls(Defs, FnSigs, FnLblMap) ->
    Ir = xa_be_a64_ast_sv_init(Defs, FnSigs, FnLblMap, #{}, nil),
    case al_null(al_cdr(Ir)) of
        true -> al_car(Ir);
        false -> xa_be_a64_sv_fixpoint(al_cdr(Ir), al_car(Ir))
    end.

%% Partition top-level AST definitions into parallel tasks with disjoint label-id and data-id ranges
%% for the fused AST -> AIR-H -> AIR-L -> AArch64 packed pipeline (`prof` and `sv-m` ride along).
xa_be_a64_split_fused_chunks_loop(Items, K, Nworkers, Q, R, Id0, Cmodp, FnSigs, FnLblMap0, TopFn, Prof, SvM, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ck = (Q + case (K < R) of
    true -> 1;
    false -> 0
end),
            Pr = xa_be_a64_par_take_drop(Items, Ck, nil),
            Task = [
                K,
                (Id0 + ((K + 1) * 10000000)),
                ((K + 1) * 1000000),
                al_car(Pr),
                Cmodp,
                FnSigs,
                FnLblMap0,
                TopFn,
                Prof,
                SvM
            ],
            xa_be_a64_split_fused_chunks_loop(
                al_cdr(Pr),
                (K + 1),
                Nworkers,
                Q,
                R,
                Id0,
                Cmodp,
                FnSigs,
                FnLblMap0,
                TopFn,
                Prof,
                SvM,
                al_cons(Task, Acc)
            )
    end.

%% Deduplicate string runtime references incrementally into `(seen . acc)` while streaming fused chunks.
xa_be_a64_dedup_refs_loop(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Seen, Acc);
        false ->
            X = al_car(Xs),
            case (is_list(X) andalso (not maps:is_key(X, Seen))) of
                true -> xa_be_a64_dedup_refs_loop(al_cdr(Xs), al_put(Seen, X, true), al_cons(X, Acc));
                false -> xa_be_a64_dedup_refs_loop(al_cdr(Xs), Seen, Acc)
            end
    end.

%% Run per-function AIR-H opt, H2L lowering, AIR-L opt, optional `--profile` fid tagging, incremental ref/bclo/JIT
%% scanning, AArch64 codegen (with module `sv-m`), and streaming assembly in one fused pass.
xa_be_a64_par_fused_chunk_loop(Hfuncs, DataKinds, Funs, TopFn, Prof, SvM, FnLblMap, DataMap, BcloTbl, Mod, Sst, Target, JitP, BcloSeen, BcloAcc, RtSeen, RtAcc) ->
    case (Hfuncs =:= nil orelse Hfuncs =:= []) of
        true -> [Mod, Sst, JitP, BcloSeen, BcloAcc, RtAcc];
        false ->
            Afn1 = xa_air_opt_h_fn(al_car(Hfuncs)),
            Afn2 = xa_air_h2l_fn_with_data(Afn1, DataKinds),
            Afn3 = xa_air_opt_l_fn(Afn2),
            Afn4 = case (Prof =:= nil orelse Prof =:= []) of
                true -> Afn3;
                false -> xa_air_attach_prof_fid_one(Afn3, Funs, TopFn)
            end,
            Blks = xa_air_fn_blocks(Afn4),
            Nb = xa_air_v_nblks(Blks),
            FnRefs = case al_truthy(JitP) of
                true -> nil;
                false -> xa_air_rt_shake_scan_blks(Blks, 0, Nb, nil)
            end,
            Br = case al_truthy(JitP) of
                true -> al_cons(BcloSeen, BcloAcc);
                false -> xa_air_rt_collect_blks_bclos(Blks, 0, Nb, BcloTbl, BcloSeen, BcloAcc)
            end,
            NbSeen = al_car(Br),
            NbAcc = al_cdr(Br),
            Jit1 = case JitP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_air_rt_jit_fn_name_p(xa_air_fn_name(Afn4)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xa_air_m4b_any_full_runtime_ref_p(FnRefs) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (not (NbAcc =:= BcloAcc)) of
                                        true ->
                                            xa_air_m4b_any_full_runtime_ref_p(NbAcc);
                                        false -> nil
                                    end
                            end
                    end
            end,
            Rr = case al_truthy(Jit1) of
                true -> al_cons(RtSeen, RtAcc);
                false -> xa_be_a64_dedup_refs_loop(FnRefs, RtSeen, RtAcc)
            end,
            Res = xa_be_a64_compile_fn_with_tgt_sv_nhr(Afn4, FnLblMap, DataMap, Mod, nil, nil, Target, SvM, local),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    FnIr = al_nth(0, Payload),
                    NewMod = al_nth(1, Payload),
                    Nsst = xa_be_a64_stream_add_fn_ir(FnIr, 0, Sst),
                    xa_be_a64_par_fused_chunk_loop(
                        al_cdr(Hfuncs),
                        DataKinds,
                        Funs,
                        TopFn,
                        Prof,
                        SvM,
                        FnLblMap,
                        DataMap,
                        BcloTbl,
                        xa_be_a64_cmod_reset_code(NewMod),
                        Nsst,
                        Target,
                        Jit1,
                        NbSeen,
                        NbAcc,
                        al_car(Rr),
                        al_cdr(Rr)
                    )
            end
    end.

%% Worker entry point for large programs (>=64 defs): lowers AST defs through AIR to a packed AArch64 chunk
%% and streams runtime shaker references, builtin closure refs, and JIT usage flags incrementally.
xa_be_a64_par_fused_chunk(Task) ->
    K = al_nth(0, Task),
    BaseId = al_nth(1, Task),
    BaseDid = al_nth(2, Task),
    ChunkDefs = al_nth(3, Task),
    Cmodp = al_nth(4, Task),
    FnSigs = al_nth(5, Task),
    FnLblMap0 = al_nth(6, Task),
    TopFn = al_nth(7, Task),
    Prof = al_nth(8, Task),
    SvM = case (xa_list_len(Task) > 9) of
        true -> al_nth(9, Task);
        false -> nil
    end,
    St0 = xa_air_l_mk_st(FnSigs, #{}, nil, BaseDid),
    St0a = xa_air_l_st_set_opts(St0, true, nil, nil, TopFn),
    Lr = xa_air_l_lower_defs_loop(ChunkDefs, St0a, nil),
    case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false ->
            Hfuncs = al_car(al_cdr(Lr)),
            ChunkData = al_cdr(al_cdr(Lr)),
            DataMap = xa_air_build_data_map_loop(ChunkData, #{}),
            DataKinds = xa_air_h2l_build_data_kinds(ChunkData, #{}),
            Objpfx = ("_c" ++ (al_str(K) ++ "_")),
            FnLblMap = xa_air_reg_lifted_lams_pfx_loop(Hfuncs, FnLblMap0, Objpfx, 0),
            M0a = xa_be_a64_cmod_chunk_init(Cmodp, BaseId),
            M0 = xa_be_a64_cmod_set_data(
                M0a,
                xa_air_emit_lam_clos_loop(Hfuncs, FnLblMap, TopFn, FnLblMap0, xa_cmod_xcmdata(M0a))
            ),
            BcloTbl = xa_air_rt_bclo_table(),
            Target = xa_air_ra_target_a64(),
            Res = xa_be_a64_par_fused_chunk_loop(
                Hfuncs,
                DataKinds,
                xa_cmod_xcmfuns(M0),
                TopFn,
                Prof,
                SvM,
                FnLblMap,
                DataMap,
                BcloTbl,
                M0,
                xa_be_a64_stream_new(0, nil),
                Target,
                nil,
                #{},
                nil,
                #{},
                nil
            ),
            Mf = al_nth(0, Res),
            Csst = al_nth(1, Res),
            Jit0 = al_nth(2, Res),
            Bseen0 = al_nth(3, Res),
            Bacc0 = al_nth(4, Res),
            RtRefs = al_nth(5, Res),
            Chunk = xa_be_a64_stream_finish_chunk(Csst),
            B1 = case al_truthy(Jit0) of
                true -> al_cons(Bseen0, Bacc0);
                false -> xa_air_rt_scan_sexp_bclos(ChunkData, BcloTbl, Bseen0, Bacc0)
            end,
            B2 = case al_truthy(Jit0) of
                true -> B1;
                false -> xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(Mf), BcloTbl, al_car(B1), al_cdr(B1))
            end,
            B3 = case al_truthy(Jit0) of
                true -> B2;
                false -> xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(Mf), BcloTbl, al_car(B2), al_cdr(B2))
            end,
            BcloRefs = case al_truthy(Jit0) of
                true -> nil;
                false -> lists:reverse(al_cdr(B3))
            end,
            UsesJitP = case Jit0 of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_m4b_any_full_runtime_ref_p(BcloRefs)
            end,
            URefs = case al_truthy(UsesJitP) of
                true -> nil;
                false -> RtRefs
            end,
            xa_air_ok([Chunk, Mf, URefs, BcloRefs, UsesJitP])
    end.

%% Merge results of fused parallel workers (packed chunks, cmod interns, runtime refs, bclo refs, JIT flag).
xa_be_a64_par_merge_fused_res(ResVec, Idx, Nchunks, Cmod, NewId, ChunksRev, UrefsRev, BcloRefs, UsesJitP, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    case (Idx >= Nchunks) of
        true ->
            xa_air_ok(
                [
                    lists:reverse(ChunksRev),
                    xa_be_a64_cmod_merge_final(Cmod, NewId, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data),
                    lists:reverse(UrefsRev),
                    BcloRefs,
                    UsesJitP
                ]
            );
        false ->
            Cr = al_at(ResVec, Idx),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> Cr;
                false ->
                    Pl = al_cdr(Cr),
                    Ch = al_nth(0, Pl),
                    Cm = al_nth(1, Pl),
                    Curefs = al_nth(2, Pl),
                    Cbclos = al_nth(3, Pl),
                    Cjit = al_nth(4, Pl),
                    Csymord = xa_cmod_xcmsymord(Cm),
                    Cstrord = xa_cmod_xcmstrord(Cm),
                    Cbigord = xa_cmod_xcmbigord(Cm),
                    Cquos = xa_cmod_xcmquos(Cm),
                    Cdata = xa_cmod_xcmdata(Cm),
                    xa_be_a64_par_merge_fused_res(
                        ResVec,
                        al_wrap((Idx + 1)),
                        Nchunks,
                        Cmod,
                        NewId,
                        al_cons(Ch, ChunksRev),
                        xa_rev_prepend(Curefs, UrefsRev),
                        xa_be_a64_merge_bclos(BcloRefs, Cbclos),
                        case UsesJitP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Cjit end,
                        xa_be_a64_par_merge_intern(Csymord, Syms),
                        xa_append_fast(Csymord, Symord),
                        xa_be_a64_par_merge_intern(Cstrord, Strs),
                        xa_append_fast(Cstrord, Strord),
                        xa_be_a64_par_merge_intern(Cbigord, Bigs),
                        xa_append_fast(Cbigord, Bigord),
                        xa_append_fast(Cquos, Quos),
                        xa_append_fast(Cdata, Data)
                    )
            end
    end.

%% Verify and parallel-compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
xa_be_a64_compile_mod_par_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, VerifyP, CheckP) ->
    Vres = case al_truthy(VerifyP) of
        true -> xa_air_verify_mod_opts(AirLMod, AllowPrivP);
        false -> [true, nil]
    end,
    case al_null(al_nth(0, Vres)) of
        true -> xa_air_err(("AIR module verification failed: " ++ xa_be_a64_join_errs(al_nth(1, Vres))));
        false ->
            Dm = xa_be_a64_build_data_map_loop(xa_air_mod_data(AirLMod), #{}),
            xa_be_a64_compile_mod_par(xa_air_mod_funcs(AirLMod), FnLblMap, Dm, Cmod, FastRaP, CheckP)
    end.

%% Verify and sequentially compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
xa_be_a64_compile_mod_full_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, VerifyP, CheckP) ->
    Vres = case al_truthy(VerifyP) of
        true -> xa_air_verify_mod_opts(AirLMod, AllowPrivP);
        false -> [true, nil]
    end,
    case al_null(al_nth(0, Vres)) of
        true -> xa_air_err(("AIR module verification failed: " ++ xa_be_a64_join_errs(al_nth(1, Vres))));
        false ->
            Dm = xa_be_a64_build_data_map_loop(xa_air_mod_data(AirLMod), #{}),
            xa_be_a64_compile_mod_loop_opts(xa_air_mod_funcs(AirLMod), FnLblMap, Dm, Cmod, FastRaP, CheckP, nil)
    end.

%% Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
xa_be_a64_compile_mod_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP) ->
    xa_be_a64_compile_mod_full_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, true, true).

%% Public entry point to verify and compile a standard AIR-L module to AArch64 IR lists.
xa_be_a64_compile_mod(AirLMod, FnLblMap, Cmod, FastRaP) ->
    xa_be_a64_compile_mod_opts(AirLMod, FnLblMap, Cmod, FastRaP, nil).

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


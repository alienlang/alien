% [Alien pure view (erlang) | 145 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_v_stack_arena_depth/2, xa_air_v_stack_catch_frame/1, xa_air_v_stack_catch_arena_depth/1, xa_air_v_check_late_catch_vars/8, xa_air_v_check_late_handler_blk/6, xa_air_v_check_late_handler_insts/9, xa_air_v_push_unvisited/3, xa_air_v_check_late_handler_wl/9, xa_air_v_check_late_handler_reach/8, xa_air_v_step_region_insts/13, xa_air_v_prop_rstack_targets/9, xa_air_v_prop_rstack_handlers/7, xa_air_v_region_depth_loop/9, xa_air_v_kill_arena_above/4, xa_air_v_add_arena_dsts/4, xa_air_v_check_killed_vars/7, xa_air_v_step_arena_insts/13, xa_air_v_merge_arena_vals_loop/4, xa_air_v_arena_vals_eq_loop/3, xa_air_v_arena_vals_eq_p/3, xa_air_v_arena_edge_params/7, xa_air_v_prop_arena_edges/10, xa_air_v_prop_arena_handlers/8, xa_air_v_arena_df_loop/8, xa_air_v_arena_emit_blks/10, xa_air_v_check_unreach_regions/9, xa_air_v_check_regions_cfg/5, xa_air_v_check_regions_ext/4, xa_air_v_check_regions/3, xa_air_v_args_any_in_map_p/2, xa_air_v_inst_defines_heap_ptr_p/2, xa_air_v_heap_ptr_insts/5, xa_air_v_heap_ptr_edge_params/4, xa_air_v_heap_ptr_prop_edges/4, xa_air_v_heap_ptr_fixpoint/6, xa_air_v_compute_heap_ptrs/2, xa_air_v_wb_op_p/1, xa_air_v_wb_val_ops/2, xa_air_v_any_op_is_val_p/2, xa_air_v_check_wb_inst/8, xa_air_v_args_have_young_fact_p/1, xa_air_v_check_young_dsts/11, xa_air_v_step_young_insts/12, xa_air_v_young_edge_params/4, xa_air_v_young_meet_in/6, xa_air_v_blk_has_catch_call_p/3, xa_air_v_young_df_loop/12, xa_air_v_check_young_blk_params/6, xa_air_v_young_emit_blks/11, xa_air_v_check_young_and_wb/10, xa_air_v_check_p1_vars/7, xa_air_v_check_p1_call_ptrs/8, xa_air_v_poison_all/3, xa_air_v_add_ptr_dsts/2, xa_air_v_poison_ptr_dsts/2, xa_air_v_p1_mem_key/0, xa_air_v_p1_stores_ptr_p/3, xa_air_v_step_p1_insts/15, xa_air_v_p1_edge_params/6, xa_air_v_p1_prop_edges/9, xa_air_v_p1_prop_handlers/8, xa_air_v_p1_df_loop/10, xa_air_v_tailcall_safepoint_p/3, xa_air_v_p1_emit_blks/13, xa_air_v_hdr_kind_tag/1, xa_air_v_hdr_kind_valid_p/1, xa_air_v_hdr_kind_has_val_p/1, xa_air_v_hdr_kind_size_ok_p/2, xa_air_v_hdr_kind_priv_alloc_p/1, xa_air_v_hdr_kind_no_fill_p/1, xa_air_v_hdr_range_hits_val_p/4, xa_air_v_write_base_op/2, xa_air_v_seq_offs/3, xa_air_v_req_init_offsets/1, xa_air_v_check_req_offs/8, xa_air_v_emit_untagged_errs/7, xa_air_v_check_alloc_imm_args/9, xa_air_v_check_untagged_store/11, xa_air_v_step_alloc_insts/14, xa_air_v_alloc_merge_wmap_loop/4, xa_air_v_alloc_wmap_eq_p/2, xa_air_v_alloc_merge_one/2, xa_air_v_alloc_merge_loop/4, xa_air_v_alloc_eq_loop/3, xa_air_v_alloc_eq_p/3, xa_air_v_alloc_edge_params/4, xa_air_v_alloc_prop_edges/7, xa_air_v_alloc_df_loop/11, xa_air_v_alloc_exit_term_p/1, xa_air_v_alloc_emit_blks/13, xa_air_v_seed_ptr_params/3, xa_air_v_check_p1_and_alloc_ext/10, xa_air_v_check_p1_and_alloc/7, xa_air_v_var_consumed_p/4, xa_air_v_check_consumed_vars/9, xa_air_v_inc_use_vars/4, xa_air_v_count_uses_insts/6, xa_air_v_count_fn_uses/5, xa_air_v_step_consume_insts/14, xa_air_v_consume_edge_params/6, xa_air_v_consume_prop/8, xa_air_v_consume_prop_handlers/7, xa_air_v_consume_df_loop/8, xa_air_v_consume_emit_blks/11, xa_air_v_check_consume_uses/6, xa_air_v_check_consume/5, xa_air_m4a_check_tc_slots/2, xa_air_m4a_check_reject_all/3, xa_air_m4a_check_pass_all/3, xa_air_m4a_check_parse_reject/2, xa_air_m4a_errs_have_p/2, xa_air_m4a_check_reject_msg/3, xa_air_m4a_ptr_mem_errs/1, xa_air_m4a_neg_unpriv_cases/0, xa_air_m4a_neg_priv_cases_a/0, xa_air_m4a_neg_priv_cases_b/0, xa_air_m4a_neg_priv_cases/0, xa_air_m4a_bad_data_parse_cases/0, xa_air_m4a_r1_neg_cases_a/0, xa_air_m4a_r1_neg_cases_b/0, xa_air_m4a_r1_neg_cases/0, xa_air_m4a_r1_pos_cases/0, xa_air_m4a_ow_neg_cases/0, xa_air_m4a_ow_pos_cases/0, xa_air_m4a_priv_src/0, xa_air_m4a_priv_stage/1, xa_air_m4a_unpriv_stage/1, xa_air_m4a_priv_neg_stage/1, xa_air_m4a_data_stage/1, xa_air_m4a_r1_stage/1, xa_air_m4a_ow_stage/1, xa_air_m4a_mmio_stage/1, xa_air_m4a_tailcall_stage/1, xa_air_m4a_eff_caps_stage/1, xa_air_m4a_verify_ext/2, xa_air_m4a_eff_caps_clo_stage/1, xa_air_m4a_air_fill/3, xa_air_m4a_eff_caps_par_stage/1, xa_air_m4a_selftest/0, xa_air_w13b_audit_sinks/2, xa_air_w13b_rep_n/3, xa_air_w13b_selftest/0, xa_air_w13b_mk_abi_c/4, xa_air_w13b_verify_st/1, xa_air_st_zeros/2]).

%% Counts the number of active arena frames currently nested on a LIFO region stack.
xa_air_v_stack_arena_depth(Rstk, Acc) ->
    case (Rstk =:= nil orelse Rstk =:= []) of
        true -> Acc;
        false -> case (al_car(Rstk) =:= arena) of
            true -> xa_air_v_stack_arena_depth(al_cdr(Rstk), al_wrap((Acc + 1)));
            false -> xa_air_v_stack_arena_depth(al_cdr(Rstk), Acc)
        end
    end.

%% Returns the innermost active (catch hid blk idx) frame on a LIFO region stack, or nil.
xa_air_v_stack_catch_frame(Rstk) ->
    case (Rstk =:= nil orelse Rstk =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Rstk)) andalso (al_car(al_car(Rstk)) =:= 'catch')) of
            true -> al_car(Rstk);
            false -> xa_air_v_stack_catch_frame(al_cdr(Rstk))
        end
    end.

%% Returns the arena nesting depth strictly below the innermost active catch frame on `rstk`.
xa_air_v_stack_catch_arena_depth(Rstk) ->
    case (Rstk =:= nil orelse Rstk =:= []) of
        true -> 0;
        false -> case (al_pairp(al_car(Rstk)) andalso (al_car(al_car(Rstk)) =:= 'catch')) of
            true -> xa_air_v_stack_arena_depth(al_cdr(Rstk), 0);
            false -> xa_air_v_stack_catch_arena_depth(al_cdr(Rstk))
        end
    end.

%% Rejects handler uses of SSA values defined in the same block at or after the h.catch.enter site.
xa_air_v_check_late_catch_vars(Vars, CeBlk, CeIdx, Valtbl, FnName, BlkName, Src, Errs) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> Errs;
        false ->
            Vn = al_car(Vars),
            Ve = xa_air_v_val_entry(Vn, Valtbl),
            case (Ve =:= nil orelse Ve =:= []) of
                true -> xa_air_v_check_late_catch_vars(al_cdr(Vars), CeBlk, CeIdx, Valtbl, FnName, BlkName, Src, Errs);
                false ->
                    DefBlk = al_nth(3, Ve),
                    DefIdx = al_nth(4, Ve),
                    case ((DefBlk =:= CeBlk) andalso (DefIdx >= CeIdx)) of
                        true ->
                            xa_air_v_check_late_catch_vars(
                                al_cdr(Vars),
                                CeBlk,
                                CeIdx,
                                Valtbl,
                                FnName,
                                BlkName,
                                Src,
                                xa_air_v_push_err(
                                    Errs,
                                    FnName,
                                    BlkName,
                                    Src,
                                    ("Catch handler uses value " ++ (al_str(Vn) ++ " defined after h.catch.enter"))
                                )
                            );
                        false -> xa_air_v_check_late_catch_vars(al_cdr(Vars), CeBlk, CeIdx, Valtbl, FnName, BlkName, Src, Errs)
                    end
            end
    end.

%% Audits all instruction and terminator uses in a handler block for post-h.catch.enter definitions.
xa_air_v_check_late_handler_blk(Hblk, CeBlk, CeIdx, Valtbl, FnName, Errs) ->
    Bname = xa_air_blk_name(Hblk),
    Insts = xa_air_blk_insts(Hblk),
    N = xa_air_v_ninsts(Insts),
    E1 = xa_air_v_check_late_handler_insts(Insts, 0, N, CeBlk, CeIdx, Valtbl, FnName, Bname, Errs),
    Term = xa_air_blk_term(Hblk),
    case (Term =:= nil orelse Term =:= []) of
        true -> E1;
        false ->
            xa_air_v_check_late_catch_vars(
                xa_air_v_term_vars(Term),
                CeBlk,
                CeIdx,
                Valtbl,
                FnName,
                Bname,
                xa_air_term_src(Term),
                E1
            )
    end.

%% Checks all instructions in a handler-reachable block for illegal late-catch variable uses.
xa_air_v_check_late_handler_insts(Insts, I, N, CeBlk, CeIdx, Valtbl, FnName, BlkName, Errs) ->
    case (I >= N) of
        true -> Errs;
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            xa_air_v_check_late_handler_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                CeBlk,
                CeIdx,
                Valtbl,
                FnName,
                BlkName,
                xa_air_v_check_late_catch_vars(
                    xa_air_v_inst_vars(Inst),
                    CeBlk,
                    CeIdx,
                    Valtbl,
                    FnName,
                    BlkName,
                    xa_air_inst_src(Inst),
                    Errs
                )
            )
    end.

%% Enqueues unvisited successor blocks onto a traversal worklist while updating the visited set.
xa_air_v_push_unvisited(Succs, Wl, Visited) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> al_cons(Wl, Visited);
        false ->
            S = al_car(Succs),
            case al_truthy(xa_sb_has_p(S, Visited)) of
                true -> xa_air_v_push_unvisited(al_cdr(Succs), Wl, Visited);
                false -> xa_air_v_push_unvisited(al_cdr(Succs), al_cons(S, Wl), xa_sb_put(S, true, Visited))
            end
    end.

%% Worklist traversal checking all blocks reachable from a catch handler for post-h.catch.enter uses.
xa_air_v_check_late_handler_wl(Wl, Visited, CeBlk, CeIdx, Blocks, SuccsM, Valtbl, FnName, Errs) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Errs;
        false ->
            Bid = al_car(Wl),
            Rem = al_cdr(Wl),
            Blk = xa_air_v_blk_at(Blocks, Bid),
            E1 = xa_air_v_check_late_handler_blk(Blk, CeBlk, CeIdx, Valtbl, FnName, Errs),
            Succs = xa_sb_get_val(Bid, SuccsM),
            Pr = xa_air_v_push_unvisited(Succs, Rem, Visited),
            xa_air_v_check_late_handler_wl(
                al_car(Pr),
                al_cdr(Pr),
                CeBlk,
                CeIdx,
                Blocks,
                SuccsM,
                Valtbl,
                FnName,
                E1
            )
    end.

%% Initiates handler reachability checking (excluding re-entry to the catch block) for late variable uses.
xa_air_v_check_late_handler_reach(Hid, CeBlk, CeIdx, Blocks, SuccsM, Valtbl, FnName, Errs) ->
    case (Hid =:= CeBlk) of
        true -> Errs;
        false ->
            Vis = xa_sb_put(Hid, true, xa_sb_put(CeBlk, true, #{})),
            xa_air_v_check_late_handler_wl([Hid], Vis, CeBlk, CeIdx, Blocks, SuccsM, Valtbl, FnName, Errs)
    end.

%% Abstractly executes catch/arena enter and exit ops on the LIFO region stack, flagging non-LIFO mismatches.
xa_air_v_step_region_insts(Insts, I, N, B, Rstk, Blocks, Blkidx, SuccsM, Valtbl, FnName, BlkName, Errs, HandlerTargets) ->
    case (I >= N) of
        true -> [Rstk, Errs, lists:reverse(HandlerTargets)];
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Inst),
            Opstr = al_str(Op),
            Flags = xa_air_v_op_flags(xa_air_op_info(Op)),
            Src = xa_air_inst_src(Inst),
            case ((not ((Flags band 128) =:= 0)) orelse (Opstr =:= "h.catch.enter")) of
                true -> Hes = xa_air_v_inst_handler_edges_args(xa_air_inst_args(Inst), Blkidx, nil),
                Hid = case (is_list(Hes) andalso Hes =/= []) of
                    true -> al_car(al_car(Hes));
                    false -> nil
                end,
                E1 = case (Hid =:= nil orelse Hid =:= []) of
                    true -> Errs;
                    false -> case (SuccsM =:= nil orelse SuccsM =:= []) of
                        true -> xa_air_v_check_late_handler_blk(xa_air_v_blk_at(Blocks, Hid), B, I, Valtbl, FnName, Errs);
                        false -> xa_air_v_check_late_handler_reach(Hid, B, I, Blocks, SuccsM, Valtbl, FnName, Errs)
                    end
                end,
                Nht = case (Hid =:= nil orelse Hid =:= []) of
                    true -> HandlerTargets;
                    false -> al_cons([Hid, Rstk], HandlerTargets)
                end,
                Nr = al_cons(['catch', Hid, B, I], Rstk),
                xa_air_v_step_region_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    B,
                    Nr,
                    Blocks,
                    Blkidx,
                    SuccsM,
                    Valtbl,
                    FnName,
                    BlkName,
                    E1,
                    Nht
                );
                false -> case ((not ((Flags band 256) =:= 0)) orelse (Opstr =:= "h.catch.exit")) of
                    true -> case ((Rstk =:= nil orelse Rstk =:= []) orelse
                        (not (al_pairp(al_car(Rstk)) andalso (al_car(al_car(Rstk)) =:= 'catch')))) of
                        true ->
                            xa_air_v_step_region_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                B,
                                Rstk,
                                Blocks,
                                Blkidx,
                                SuccsM,
                                Valtbl,
                                FnName,
                                BlkName,
                                xa_air_v_push_err(
                                    Errs,
                                    FnName,
                                    BlkName,
                                    Src,
                                    "h.catch.exit without matching active catch frame (non-LIFO)"
                                ),
                                HandlerTargets
                            );
                        false ->
                            xa_air_v_step_region_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                B,
                                al_cdr(Rstk),
                                Blocks,
                                Blkidx,
                                SuccsM,
                                Valtbl,
                                FnName,
                                BlkName,
                                Errs,
                                HandlerTargets
                            )
                    end;
                    false -> case ((not ((Flags band 32) =:= 0)) orelse (Opstr =:= "h.arena.enter")) of
                        true -> xa_air_v_step_region_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            B,
                            al_cons(arena, Rstk),
                            Blocks,
                            Blkidx,
                            SuccsM,
                            Valtbl,
                            FnName,
                            BlkName,
                            Errs,
                            HandlerTargets
                        );
                        false -> case ((not ((Flags band 64) =:= 0)) orelse (Opstr =:= "h.arena.exit")) of
                            true -> case ((Rstk =:= nil orelse Rstk =:= []) orelse (not (al_car(Rstk) =:= arena))) of
                                true ->
                                    xa_air_v_step_region_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        B,
                                        Rstk,
                                        Blocks,
                                        Blkidx,
                                        SuccsM,
                                        Valtbl,
                                        FnName,
                                        BlkName,
                                        xa_air_v_push_err(
                                            Errs,
                                            FnName,
                                            BlkName,
                                            Src,
                                            "h.arena.exit without matching active arena frame (non-LIFO)"
                                        ),
                                        HandlerTargets
                                    );
                                false ->
                                    xa_air_v_step_region_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        B,
                                        al_cdr(Rstk),
                                        Blocks,
                                        Blkidx,
                                        SuccsM,
                                        Valtbl,
                                        FnName,
                                        BlkName,
                                        Errs,
                                        HandlerTargets
                                    )
                            end;
                            false -> xa_air_v_step_region_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                B,
                                Rstk,
                                Blocks,
                                Blkidx,
                                SuccsM,
                                Valtbl,
                                FnName,
                                BlkName,
                                Errs,
                                HandlerTargets
                            )
                        end
                    end
                end
            end
    end.

%% Propagates an exit region stack to successor blocks and flags stack mismatches at CFG merge points.
xa_air_v_prop_rstack_targets(Targets, Rstk, Blocks, RstackM, Wl, InWl, FnName, Src, Errs) ->
    case (Targets =:= nil orelse Targets =:= []) of
        true -> [RstackM, Wl, InWl, Errs];
        false ->
            Tb = al_car(Targets),
            Rh = xa_sb_get(Tb, RstackM),
            case (Rh =:= nil orelse Rh =:= []) of
                true -> Wp = xa_air_v_wl_push(Tb, Wl, InWl),
                xa_air_v_prop_rstack_targets(
                    al_cdr(Targets),
                    Rstk,
                    Blocks,
                    xa_sb_put(Tb, Rstk, RstackM),
                    al_car(Wp),
                    al_cdr(Wp),
                    FnName,
                    Src,
                    Errs
                );
                false -> case (al_cdr(Rh) =:= Rstk) of
                    true -> xa_air_v_prop_rstack_targets(al_cdr(Targets), Rstk, Blocks, RstackM, Wl, InWl, FnName, Src, Errs);
                    false -> Tbname = xa_air_blk_name(xa_air_v_blk_at(Blocks, Tb)),
                    xa_air_v_prop_rstack_targets(
                        al_cdr(Targets),
                        Rstk,
                        Blocks,
                        RstackM,
                        Wl,
                        InWl,
                        FnName,
                        Src,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            Tbname,
                            Src,
                            ("Region stack mismatch at merge block " ++ al_str(Tbname))
                        )
                    )
                end
            end
    end.

%% Propagates the pre-catch region stack to each h.catch.enter handler target.
xa_air_v_prop_rstack_handlers(Hlist, Blocks, RstackM, Wl, InWl, FnName, Errs) ->
    case (Hlist =:= nil orelse Hlist =:= []) of
        true -> [RstackM, Wl, InWl, Errs];
        false ->
            H = al_car(Hlist),
            Res = xa_air_v_prop_rstack_targets(
                [al_car(H)],
                al_nth(1, H),
                Blocks,
                RstackM,
                Wl,
                InWl,
                FnName,
                nil,
                Errs
            ),
            xa_air_v_prop_rstack_handlers(
                al_cdr(Hlist),
                Blocks,
                al_car(Res),
                al_nth(1, Res),
                al_nth(2, Res),
                FnName,
                al_nth(3, Res)
            )
    end.

%% Worklist pass verifying consistent LIFO catch/arena stacks across reachable blocks and empty stacks on exit.
xa_air_v_region_depth_loop(Wl, InWl, Blocks, Blkidx, SuccsM, Valtbl, RstackM, FnName, Errs) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> al_cons(RstackM, Errs);
        false ->
            B = al_car(Wl),
            RemWl = al_cdr(Wl),
            RemIwl = xa_air_v_set_del(B, InWl),
            Rh = xa_sb_get(B, RstackM),
            Rstk = al_cdr(Rh),
            Blk = xa_air_v_blk_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Insts = xa_air_blk_insts(Blk),
            Sres = xa_air_v_step_region_insts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                B,
                Rstk,
                Blocks,
                Blkidx,
                SuccsM,
                Valtbl,
                FnName,
                Bname,
                Errs,
                nil
            ),
            Orstk = al_car(Sres),
            E1 = al_nth(1, Sres),
            Htargets = al_nth(2, Sres),
            Term = xa_air_blk_term(Blk),
            E2 = case (Term =:= nil orelse Term =:= []) of
                true -> E1;
                false ->
                    Top = al_str(xa_air_term_op(Term)),
                    Tsrc = xa_air_term_src(Term),
                    case (Top =:= "ret") of
                        true -> case (Orstk =:= nil orelse Orstk =:= []) of
                            true -> E1;
                            false -> xa_air_v_push_err(E1, FnName, Bname, Tsrc, "ret with non-empty catch/arena region stack")
                        end;
                        false -> case al_truthy(xa_air_v_tailcall_op_p(Top)) of
                            true -> case (Orstk =:= nil orelse Orstk =:= []) of
                                true -> E1;
                                false -> xa_air_v_push_err(E1, FnName, Bname, Tsrc, (Top ++ " illegal inside catch/arena region"))
                            end;
                            false -> E1
                        end
                    end
            end,
            Tedges = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_v_term_edges_loop(xa_air_term_args(Term), Blkidx, nil)
            end,
            Tsuccs = xa_air_v_edges_to_succs(Tedges, nil),
            Pres1 = xa_air_v_prop_rstack_targets(
                Tsuccs,
                Orstk,
                Blocks,
                RstackM,
                RemWl,
                RemIwl,
                FnName,
                case (Term =:= nil orelse Term =:= []) of
                    true -> nil;
                    false -> xa_air_term_src(Term)
                end,
                E2
            ),
            Pres2 = xa_air_v_prop_rstack_handlers(
                Htargets,
                Blocks,
                al_car(Pres1),
                al_nth(1, Pres1),
                al_nth(2, Pres1),
                FnName,
                al_nth(3, Pres1)
            ),
            xa_air_v_region_depth_loop(
                al_nth(1, Pres2),
                al_nth(2, Pres2),
                Blocks,
                Blkidx,
                SuccsM,
                Valtbl,
                al_car(Pres2),
                FnName,
                al_nth(3, Pres2)
            )
    end.

%% Moves arena-allocated SSA values deeper than the new arena depth from live avals into the killed set.
xa_air_v_kill_arena_above(Vnames, Avals, Killed, NewAd) ->
    case (Vnames =:= nil orelse Vnames =:= []) of
        true -> al_cons(Avals, Killed);
        false ->
            Vn = al_car(Vnames),
            Ad = xa_sb_get_val(Vn, Avals),
            case ((not (Ad =:= nil orelse Ad =:= [])) andalso (Ad > NewAd)) of
                true ->
                    xa_air_v_kill_arena_above(
                        al_cdr(Vnames),
                        xa_air_v_set_del(Vn, Avals),
                        xa_sb_put(Vn, true, Killed),
                        NewAd
                    );
                false -> xa_air_v_kill_arena_above(al_cdr(Vnames), Avals, Killed, NewAd)
            end
    end.

%% Records newly defined val destinations at the current arena depth and clears them from the killed set.
xa_air_v_add_arena_dsts(Dsts, Ad, Avals, Killed) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> al_cons(Avals, Killed);
        false ->
            D = al_car(Dsts),
            Nm = xa_air_v_dst_name(D),
            Ty = xa_air_v_dst_type(D),
            K2 = xa_air_v_set_del(Nm, Killed),
            A2 = case ((Ad > 0) andalso al_truthy(xa_air_v_type_is_p(Ty, "val"))) of
                true -> xa_sb_put(Nm, Ad, Avals);
                false -> Avals
            end,
            xa_air_v_add_arena_dsts(al_cdr(Dsts), Ad, A2, K2)
    end.

%% Reports verifier errors whenever an instruction or terminator references an arena val killed by h.arena.exit.
xa_air_v_check_killed_vars(Vars, Killed, EmitP, FnName, BlkName, Src, Errs) ->
    case ((EmitP =:= nil orelse EmitP =:= []) orelse (Vars =:= nil orelse Vars =:= [])) of
        true -> Errs;
        false ->
            Vn = al_car(Vars),
            case (not al_truthy(xa_sb_has_p(Vn, Killed))) of
                true -> xa_air_v_check_killed_vars(al_cdr(Vars), Killed, EmitP, FnName, BlkName, Src, Errs);
                false ->
                    xa_air_v_check_killed_vars(
                        al_cdr(Vars),
                        Killed,
                        EmitP,
                        FnName,
                        BlkName,
                        Src,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            ("Use of killed arena val " ++ (al_str(Vn) ++ " after h.arena.exit"))
                        )
                    )
            end
    end.

%% Steps arena-lifetime tracking across a block, killing values on h.arena.exit and collecting handler snapshots.
xa_air_v_step_arena_insts(Insts, I, N, Rstk, Avals, Killed, OrderedVars, Blkidx, EmitP, FnName, BlkName, Errs, HandlerOuts) ->
    case (I >= N) of
        true -> [Rstk, Avals, Killed, Errs, HandlerOuts];
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Inst),
            Opstr = al_str(Op),
            Flags = xa_air_v_op_flags(xa_air_op_info(Op)),
            Dsts = xa_air_inst_dsts(Inst),
            Src = xa_air_inst_src(Inst),
            Ad = xa_air_v_stack_arena_depth(Rstk, 0),
            E1 = xa_air_v_check_killed_vars(xa_air_v_inst_vars(Inst), Killed, EmitP, FnName, BlkName, Src, Errs),
            Cf = xa_air_v_stack_catch_frame(Rstk),
            Nh1 = case ((not (Cf =:= nil orelse Cf =:= [])) andalso
                (not al_null(al_nth(1, Cf))) andalso
                al_truthy(xa_air_v_any_call_op_p(Opstr))) of
                true ->
                    Hid = al_nth(1, Cf),
                    HAd = xa_air_v_stack_catch_arena_depth(Rstk),
                    Akeys = case ((Avals =:= nil orelse Avals =:= []) orelse (al_len(Avals) =:= 0)) of
                        true -> nil;
                        false -> maps:keys(Avals)
                    end,
                    Kres = xa_air_v_kill_arena_above(Akeys, Avals, Killed, HAd),
                    al_cons([[[Hid, nil, true]], al_car(Kres), al_cdr(Kres)], HandlerOuts);
                false -> HandlerOuts
            end,
            case ((not ((Flags band 128) =:= 0)) orelse (Opstr =:= "h.catch.enter")) of
                true -> Hedges = xa_air_v_inst_handler_edges_args(xa_air_inst_args(Inst), Blkidx, nil),
                Akeys_1 = case ((Avals =:= nil orelse Avals =:= []) orelse (al_len(Avals) =:= 0)) of
                    true -> nil;
                    false -> maps:keys(Avals)
                end,
                Res = xa_air_v_kill_arena_above(Akeys_1, Avals, Killed, Ad),
                Hout = [Hedges, al_car(Res), al_cdr(Res)],
                Dk = xa_air_v_add_arena_dsts(Dsts, Ad, Avals, Killed),
                Hid_1 = case (is_list(Hedges) andalso Hedges =/= []) of
                    true -> al_car(al_car(Hedges));
                    false -> nil
                end,
                Nr = al_cons(['catch', Hid_1, 0, 0], Rstk),
                xa_air_v_step_arena_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Nr,
                    al_car(Dk),
                    al_cdr(Dk),
                    OrderedVars,
                    Blkidx,
                    EmitP,
                    FnName,
                    BlkName,
                    E1,
                    al_cons(Hout, Nh1)
                );
                false -> case ((not ((Flags band 256) =:= 0)) orelse (Opstr =:= "h.catch.exit")) of
                    true -> Nr_1 = case ((is_list(Rstk) andalso Rstk =/= []) andalso
                        al_pairp(al_car(Rstk)) andalso
                        (al_car(al_car(Rstk)) =:= 'catch')) of
                        true -> al_cdr(Rstk);
                        false -> Rstk
                    end,
                    Nad = xa_air_v_stack_arena_depth(Nr_1, 0),
                    Dk_1 = xa_air_v_add_arena_dsts(Dsts, Nad, Avals, Killed),
                    xa_air_v_step_arena_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Nr_1,
                        al_car(Dk_1),
                        al_cdr(Dk_1),
                        OrderedVars,
                        Blkidx,
                        EmitP,
                        FnName,
                        BlkName,
                        E1,
                        Nh1
                    );
                    false -> case ((not ((Flags band 32) =:= 0)) orelse (Opstr =:= "h.arena.enter")) of
                        true -> Nr_2 = al_cons(arena, Rstk),
                        Nad_1 = al_wrap((Ad + 1)),
                        Dk_2 = xa_air_v_add_arena_dsts(Dsts, Nad_1, Avals, Killed),
                        xa_air_v_step_arena_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Nr_2,
                            al_car(Dk_2),
                            al_cdr(Dk_2),
                            OrderedVars,
                            Blkidx,
                            EmitP,
                            FnName,
                            BlkName,
                            E1,
                            Nh1
                        );
                        false -> case ((not ((Flags band 64) =:= 0)) orelse (Opstr =:= "h.arena.exit")) of
                            true -> Nr_3 = case ((is_list(Rstk) andalso Rstk =/= []) andalso (al_car(Rstk) =:= arena)) of
                                true -> al_cdr(Rstk);
                                false -> Rstk
                            end,
                            Nad_2 = xa_air_v_stack_arena_depth(Nr_3, 0),
                            Akeys_2 = case ((Avals =:= nil orelse Avals =:= []) orelse (al_len(Avals) =:= 0)) of
                                true -> nil;
                                false -> maps:keys(Avals)
                            end,
                            Kres_1 = xa_air_v_kill_arena_above(Akeys_2, Avals, Killed, Nad_2),
                            Dk_3 = xa_air_v_add_arena_dsts(Dsts, Nad_2, al_car(Kres_1), al_cdr(Kres_1)),
                            xa_air_v_step_arena_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Nr_3,
                                al_car(Dk_3),
                                al_cdr(Dk_3),
                                OrderedVars,
                                Blkidx,
                                EmitP,
                                FnName,
                                BlkName,
                                E1,
                                Nh1
                            );
                            false -> Dk_4 = xa_air_v_add_arena_dsts(Dsts, Ad, Avals, Killed),
                            xa_air_v_step_arena_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Rstk,
                                al_car(Dk_4),
                                al_cdr(Dk_4),
                                OrderedVars,
                                Blkidx,
                                EmitP,
                                FnName,
                                BlkName,
                                E1,
                                Nh1
                            )
                        end
                    end
                end
            end
    end.

%% Joins two arena-depth maps at a merge point by taking the maximum (deepest) arena depth per value.
xa_air_v_merge_arena_vals_loop(Keys, M1, M2, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            V1 = xa_sb_get_val(K, M1),
            V2 = xa_sb_get_val(K, M2),
            case ((V1 =:= nil orelse V1 =:= []) andalso (V2 =:= nil orelse V2 =:= [])) of
                true -> xa_air_v_merge_arena_vals_loop(al_cdr(Keys), M1, M2, Acc);
                false -> case (V1 =:= nil orelse V1 =:= []) of
                    true -> xa_air_v_merge_arena_vals_loop(al_cdr(Keys), M1, M2, xa_sb_put(K, V2, Acc));
                    false -> case (V2 =:= nil orelse V2 =:= []) of
                        true -> xa_air_v_merge_arena_vals_loop(al_cdr(Keys), M1, M2, xa_sb_put(K, V1, Acc));
                        false -> V = case (V1 >= V2) of
                            true -> V1;
                            false -> V2
                        end,
                        xa_air_v_merge_arena_vals_loop(al_cdr(Keys), M1, M2, xa_sb_put(K, V, Acc))
                    end
                end
            end
    end.

%% Checks key-by-key depth equality between two arena-value depth maps of equal size.
xa_air_v_arena_vals_eq_loop(Keys, M1, M2) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> true;
        false ->
            K = al_car(Keys),
            V1 = xa_sb_get_val(K, M1),
            V2 = xa_sb_get_val(K, M2),
            case ((V1 =:= nil orelse V1 =:= []) andalso (V2 =:= nil orelse V2 =:= [])) of
                true -> xa_air_v_arena_vals_eq_loop(al_cdr(Keys), M1, M2);
                false -> case ((V1 =:= nil orelse V1 =:= []) orelse (V2 =:= nil orelse V2 =:= [])) of
                    true -> nil;
                    false -> case (V1 =:= V2) of
                        true -> xa_air_v_arena_vals_eq_loop(al_cdr(Keys), M1, M2);
                        false -> nil
                    end
                end
            end
    end.

%% Tests whether two arena-value depth maps are identical for dataflow fixpoint convergence.
xa_air_v_arena_vals_eq_p(M1, M2, OrderedVars) ->
    N1 = case (M1 =:= nil orelse M1 =:= []) of
        true -> 0;
        false -> al_len(M1)
    end,
    N2 = case (M2 =:= nil orelse M2 =:= []) of
        true -> 0;
        false -> al_len(M2)
    end,
    case (not (N1 =:= N2)) of
        true -> nil;
        false -> case (N1 =:= 0) of
            true -> true;
            false -> xa_air_v_arena_vals_eq_loop(maps:keys(M1), M1, M2)
        end
    end.

%% Transfers arena-depth and killed status from edge arguments to a successor block's parameters.
xa_air_v_arena_edge_params(ArgOps, Params, TbAd, Aout, Kout, Aacc, Kacc) ->
    case ((ArgOps =:= nil orelse ArgOps =:= []) orelse (Params =:= nil orelse Params =:= [])) of
        true -> al_cons(Aacc, Kacc);
        false ->
            Aop = al_car(ArgOps),
            Bp = al_car(Params),
            Bnm = xa_air_v_param_name(Bp),
            Bty = xa_air_v_param_type(Bp),
            case (xa_air_v_op_tag(Aop) =:= var) of
                true ->
                    Anm = xa_air_v_op_arg1(Aop),
                    K2 = case (not al_truthy(xa_sb_has_p(Anm, Kout))) of
                        true -> Kacc;
                        false -> xa_sb_put(Bnm, true, Kacc)
                    end,
                    Ad = xa_sb_get_val(Anm, Aout),
                    A2 = case (al_truthy(xa_air_v_type_is_p(Bty, "val")) andalso (not (Ad =:= nil orelse Ad =:= []))) of
                        true -> xa_sb_put(Bnm, Ad, Aacc);
                        false -> Aacc
                    end,
                    xa_air_v_arena_edge_params(al_cdr(ArgOps), al_cdr(Params), TbAd, Aout, Kout, A2, K2);
                false -> xa_air_v_arena_edge_params(al_cdr(ArgOps), al_cdr(Params), TbAd, Aout, Kout, Aacc, Kacc)
            end
    end.

%% Propagates arena-value and killed sets across outgoing CFG edges, enqueuing successors on changes.
xa_air_v_prop_arena_edges(Edges, Aout, Kout, Blocks, RstackM, AinM, KinM, Wl, InWl, OrderedVars) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> [AinM, KinM, Wl, InWl];
        false ->
            Ed = al_car(Edges),
            Tb = al_car(Ed),
            ArgOps = al_nth(1, Ed),
            Tblk = xa_air_v_blk_at(Blocks, Tb),
            Tparams = xa_air_blk_params(Tblk),
            Rh = xa_sb_get(Tb, RstackM),
            TbAd = case (Rh =:= nil orelse Rh =:= []) of
                true -> 0;
                false -> xa_air_v_stack_arena_depth(al_cdr(Rh), 0)
            end,
            Aclean = xa_air_v_set_del_params(Tparams, Aout),
            Kclean = xa_air_v_set_del_params(Tparams, Kout),
            Ep = xa_air_v_arena_edge_params(ArgOps, Tparams, TbAd, Aout, Kout, Aclean, Kclean),
            EdgeA = al_car(Ep),
            EdgeK = al_cdr(Ep),
            OldAh = xa_sb_get(Tb, AinM),
            OldKh = xa_sb_get(Tb, KinM),
            SeenP = (not (OldAh =:= nil orelse OldAh =:= [])),
            NewA = case (SeenP =:= nil orelse SeenP =:= []) of
                true -> EdgeA;
                false -> case (al_null(al_cdr(OldAh)) orelse (al_len(al_cdr(OldAh)) =:= 0)) of
                    true -> EdgeA;
                    false -> case ((EdgeA =:= nil orelse EdgeA =:= []) orelse (al_len(EdgeA) =:= 0)) of
                        true -> al_cdr(OldAh);
                        false -> xa_air_v_merge_arena_vals_loop(maps:keys(EdgeA), al_cdr(OldAh), EdgeA, al_cdr(OldAh))
                    end
                end
            end,
            NewK = case (SeenP =:= nil orelse SeenP =:= []) of
                true -> EdgeK;
                false -> xa_air_v_set_union(al_cdr(OldKh), EdgeK, OrderedVars)
            end,
            Changed = case (SeenP =:= nil orelse SeenP =:= []) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (not al_truthy(xa_air_v_arena_vals_eq_p(al_cdr(OldAh), NewA, OrderedVars))) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xa_air_v_set_grew_p(al_cdr(OldKh), NewK)
                    end
            end,
            Wp = case al_truthy(Changed) of
                true -> xa_air_v_wl_push(Tb, Wl, InWl);
                false -> al_cons(Wl, InWl)
            end,
            xa_air_v_prop_arena_edges(
                al_cdr(Edges),
                Aout,
                Kout,
                Blocks,
                RstackM,
                xa_sb_put(Tb, NewA, AinM),
                xa_sb_put(Tb, NewK, KinM),
                al_car(Wp),
                al_cdr(Wp),
                OrderedVars
            )
    end.

%% Propagates mid-block catch/call arena snapshots to handler targets during arena dataflow.
xa_air_v_prop_arena_handlers(Houts, Blocks, RstackM, AinM, KinM, Wl, InWl, OrderedVars) ->
    case (Houts =:= nil orelse Houts =:= []) of
        true -> [AinM, KinM, Wl, InWl];
        false ->
            Ho = al_car(Houts),
            Res = xa_air_v_prop_arena_edges(
                al_car(Ho),
                al_nth(1, Ho),
                al_nth(2, Ho),
                Blocks,
                RstackM,
                AinM,
                KinM,
                Wl,
                InWl,
                OrderedVars
            ),
            xa_air_v_prop_arena_handlers(
                al_cdr(Houts),
                Blocks,
                RstackM,
                al_car(Res),
                al_nth(1, Res),
                al_nth(2, Res),
                al_nth(3, Res),
                OrderedVars
            )
    end.

%% Forward fixpoint dataflow computing may-be-arena-allocated and may-be-killed value sets across blocks.
xa_air_v_arena_df_loop(Wl, InWl, Blocks, Blkidx, RstackM, AinM, KinM, OrderedVars) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> al_cons(AinM, KinM);
        false ->
            B = al_car(Wl),
            RemWl = al_cdr(Wl),
            RemIwl = xa_air_v_set_del(B, InWl),
            Rh = xa_sb_get(B, RstackM),
            case (Rh =:= nil orelse Rh =:= []) of
                true -> xa_air_v_arena_df_loop(RemWl, RemIwl, Blocks, Blkidx, RstackM, AinM, KinM, OrderedVars);
                false ->
                    Rstk = al_cdr(Rh),
                    Blk = xa_air_v_blk_at(Blocks, B),
                    Insts = xa_air_blk_insts(Blk),
                    Ai = begin
                        H = xa_sb_get(B, AinM),
                        case (H =:= nil orelse H =:= []) of
                            true -> #{};
                            false -> al_cdr(H)
                        end
                    end,
                    Ki = begin
                        H_1 = xa_sb_get(B, KinM),
                        case (H_1 =:= nil orelse H_1 =:= []) of
                            true -> #{};
                            false -> al_cdr(H_1)
                        end
                    end,
                    Sres = xa_air_v_step_arena_insts(
                        Insts,
                        0,
                        xa_air_v_ninsts(Insts),
                        Rstk,
                        Ai,
                        Ki,
                        OrderedVars,
                        Blkidx,
                        nil,
                        nil,
                        nil,
                        nil,
                        nil
                    ),
                    Orstk = al_car(Sres),
                    Aout = al_nth(1, Sres),
                    Kout = al_nth(2, Sres),
                    Houts0 = al_nth(4, Sres),
                    Term = xa_air_blk_term(Blk),
                    Cf = xa_air_v_stack_catch_frame(Orstk),
                    Houts = case ((not (Term =:= nil orelse Term =:= [])) andalso
                        (not (Cf =:= nil orelse Cf =:= [])) andalso
                        (not al_null(al_nth(1, Cf))) andalso
                        (al_str(xa_air_term_op(Term)) =:= "h.catch-ret")) of
                        true ->
                            Hid = al_nth(1, Cf),
                            HAd = xa_air_v_stack_catch_arena_depth(Orstk),
                            Akeys = case ((Aout =:= nil orelse Aout =:= []) orelse (al_len(Aout) =:= 0)) of
                                true -> nil;
                                false -> maps:keys(Aout)
                            end,
                            Kres = xa_air_v_kill_arena_above(Akeys, Aout, Kout, HAd),
                            al_cons([[[Hid, nil, true]], al_car(Kres), al_cdr(Kres)], Houts0);
                        false -> Houts0
                    end,
                    Tedges = case (Term =:= nil orelse Term =:= []) of
                        true -> nil;
                        false -> xa_air_v_term_edges_loop(xa_air_term_args(Term), Blkidx, nil)
                    end,
                    P1 = xa_air_v_prop_arena_edges(
                        Tedges,
                        Aout,
                        Kout,
                        Blocks,
                        RstackM,
                        AinM,
                        KinM,
                        RemWl,
                        RemIwl,
                        OrderedVars
                    ),
                    P2 = xa_air_v_prop_arena_handlers(
                        Houts,
                        Blocks,
                        RstackM,
                        al_car(P1),
                        al_nth(1, P1),
                        al_nth(2, P1),
                        al_nth(3, P1),
                        OrderedVars
                    ),
                    xa_air_v_arena_df_loop(
                        al_nth(2, P2),
                        al_nth(3, P2),
                        Blocks,
                        Blkidx,
                        RstackM,
                        al_car(P2),
                        al_nth(1, P2),
                        OrderedVars
                    )
            end
    end.

%% Emits final use-after-h.arena.exit diagnostics across all blocks using the converged arena dataflow result.
xa_air_v_arena_emit_blks(Blocks, B, Nb, RstackM, AinM, KinM, OrderedVars, Blkidx, FnName, Errs) ->
    case (B >= Nb) of
        true -> Errs;
        false ->
            Rh = xa_sb_get(B, RstackM),
            Rstk = case (Rh =:= nil orelse Rh =:= []) of
                true -> nil;
                false -> al_cdr(Rh)
            end,
            Blk = xa_air_v_blk_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Insts = xa_air_blk_insts(Blk),
            Ai = begin
                H = xa_sb_get(B, AinM),
                case (H =:= nil orelse H =:= []) of
                    true -> #{};
                    false -> al_cdr(H)
                end
            end,
            Ki = begin
                H_1 = xa_sb_get(B, KinM),
                case (H_1 =:= nil orelse H_1 =:= []) of
                    true -> #{};
                    false -> al_cdr(H_1)
                end
            end,
            Sres = xa_air_v_step_arena_insts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                Rstk,
                Ai,
                Ki,
                OrderedVars,
                Blkidx,
                true,
                FnName,
                Bname,
                Errs,
                nil
            ),
            Kout = al_nth(2, Sres),
            E1 = al_nth(3, Sres),
            Term = xa_air_blk_term(Blk),
            E2 = case (Term =:= nil orelse Term =:= []) of
                true -> E1;
                false ->
                    xa_air_v_check_killed_vars(
                        xa_air_v_term_vars(Term),
                        Kout,
                        true,
                        FnName,
                        Bname,
                        xa_air_term_src(Term),
                        E1
                    )
            end,
            xa_air_v_arena_emit_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                RstackM,
                AinM,
                KinM,
                OrderedVars,
                Blkidx,
                FnName,
                E2
            )
    end.

%% Checks unreachable blocks in isolation for non-LIFO region ops and ret/tailcall with open regions.
xa_air_v_check_unreach_regions(Blocks, B, Nb, RstackM, Blkidx, SuccsM, Valtbl, FnName, Errs) ->
    case (B >= Nb) of
        true -> Errs;
        false -> case al_truthy(xa_sb_has_p(B, RstackM)) of
            true -> xa_air_v_check_unreach_regions(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                RstackM,
                Blkidx,
                SuccsM,
                Valtbl,
                FnName,
                Errs
            );
            false -> Blk = xa_air_v_blk_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Insts = xa_air_blk_insts(Blk),
            Sres = xa_air_v_step_region_insts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                B,
                nil,
                Blocks,
                Blkidx,
                SuccsM,
                Valtbl,
                FnName,
                Bname,
                Errs,
                nil
            ),
            Orstk = al_car(Sres),
            E1 = al_nth(1, Sres),
            Term = xa_air_blk_term(Blk),
            E2 = case (Term =:= nil orelse Term =:= []) of
                true -> E1;
                false ->
                    Top = al_str(xa_air_term_op(Term)),
                    Tsrc = xa_air_term_src(Term),
                    case ((Top =:= "ret") andalso (not (Orstk =:= nil orelse Orstk =:= []))) of
                        true -> xa_air_v_push_err(E1, FnName, Bname, Tsrc, "ret with non-empty catch/arena region stack");
                        false -> case (al_truthy(xa_air_v_tailcall_op_p(Top)) andalso (not (Orstk =:= nil orelse Orstk =:= []))) of
                            true -> xa_air_v_push_err(E1, FnName, Bname, Tsrc, (Top ++ " illegal inside catch/arena region"));
                            false -> E1
                        end
                    end
            end,
            xa_air_v_check_unreach_regions(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                RstackM,
                Blkidx,
                SuccsM,
                Valtbl,
                FnName,
                E2
            )
        end
    end.

%% Orchestrates LIFO catch/arena stack verification and (when arena ops exist) arena lifetime kill checking.
xa_air_v_check_regions_cfg(Fn, OrderedVars, CheckArenaP, SuccsM, Errs) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blocks),
    Blkidx = xa_air_fn_blkidx(Fn),
    Valtbl = xa_air_fn_valtbl(Fn),
    FnName = xa_air_fn_name(Fn),
    Dres = xa_air_v_region_depth_loop(
        [0],
        xa_sb_put(0, true, #{}),
        Blocks,
        Blkidx,
        SuccsM,
        Valtbl,
        xa_sb_put(0, nil, #{}),
        FnName,
        Errs
    ),
    RstackM = al_car(Dres),
    E1 = al_cdr(Dres),
    E2 = xa_air_v_check_unreach_regions(Blocks, 0, Nb, RstackM, Blkidx, SuccsM, Valtbl, FnName, E1),
    case (CheckArenaP =:= nil orelse CheckArenaP =:= []) of
        true -> al_cons(RstackM, E2);
        false ->
            Ares = xa_air_v_arena_df_loop(
                [0],
                xa_sb_put(0, true, #{}),
                Blocks,
                Blkidx,
                RstackM,
                xa_sb_put(0, #{}, #{}),
                xa_sb_put(0, #{}, #{}),
                OrderedVars
            ),
            al_cons(RstackM, xa_air_v_arena_emit_blks(
    Blocks,
    0,
    Nb,
    RstackM,
    al_car(Ares),
    al_cdr(Ares),
    OrderedVars,
    Blkidx,
    FnName,
    E2
))
    end.

%% Builds the CFG and runs region verification with optional arena-kill checking.
xa_air_v_check_regions_ext(Fn, OrderedVars, CheckArenaP, Errs) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blocks),
    Blkidx = xa_air_fn_blkidx(Fn),
    Cfg = xa_air_v_build_cfg_loop(Blocks, 0, Nb, Blkidx, #{}, #{}, #{}, #{}, #{}),
    xa_air_v_check_regions_cfg(Fn, OrderedVars, CheckArenaP, al_nth(1, Cfg), Errs).

%% Runs full catch/arena region and arena-kill verification on a function.
xa_air_v_check_regions(Fn, OrderedVars, Errs) ->
    xa_air_v_check_regions_ext(Fn, OrderedVars, true, Errs).

%% Tests whether any var operand in an argument list is present in a taint or tracking map.
xa_air_v_args_any_in_map_p(Args, M) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false ->
            A = al_car(Args),
            case ((xa_air_v_op_tag(A) =:= var) andalso al_truthy(xa_sb_has_p(xa_air_v_op_arg1(A), M))) of
                true -> true;
                false -> xa_air_v_args_any_in_map_p(al_cdr(Args), M)
            end
    end.

%% Tests whether an instruction introduces or propagates a raw heap ptr (l.addr/l.alloc or tainted ptr input).
xa_air_v_inst_defines_heap_ptr_p(Inst, Hptrs) ->
    Dsts = xa_air_inst_dsts(Inst),
    Opstr = al_str(xa_air_inst_op(Inst)),
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> nil;
        false -> case ((Opstr =:= "l.addr") orelse (Opstr =:= "l.alloc") orelse (Opstr =:= "l.alloc.fill")) of
            true -> true;
            false -> case al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(al_car(Dsts)), "ptr")) of
                true -> xa_air_v_args_any_in_map_p(xa_air_inst_args(Inst), Hptrs);
                false -> nil
            end
        end
    end.

%% Scans a block's instructions to taint newly defined heap-derived ptr SSA values.
xa_air_v_heap_ptr_insts(Insts, I, N, M, Changed) ->
    case (I >= N) of
        true -> al_cons(M, Changed);
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Dsts = xa_air_inst_dsts(Inst),
            case ((is_list(Dsts) andalso Dsts =/= []) andalso
                al_truthy(xa_air_v_inst_defines_heap_ptr_p(Inst, M))) of
                true ->
                    Dnm = xa_air_v_dst_name(al_car(Dsts)),
                    case (not al_truthy(xa_sb_has_p(Dnm, M))) of
                        true -> xa_air_v_heap_ptr_insts(Insts, al_wrap((I + 1)), N, xa_sb_put(Dnm, true, M), true);
                        false -> xa_air_v_heap_ptr_insts(Insts, al_wrap((I + 1)), N, M, Changed)
                    end;
                false -> xa_air_v_heap_ptr_insts(Insts, al_wrap((I + 1)), N, M, Changed)
            end
    end.

%% Propagates heap-pointer taint from CFG edge arguments into successor block parameters.
xa_air_v_heap_ptr_edge_params(ArgOps, Params, Hptrs, Changed) ->
    case ((ArgOps =:= nil orelse ArgOps =:= []) orelse (Params =:= nil orelse Params =:= [])) of
        true -> al_cons(Hptrs, Changed);
        false ->
            Aop = al_car(ArgOps),
            Pname = xa_air_v_param_name(al_car(Params)),
            case ((xa_air_v_op_tag(Aop) =:= var) andalso
                al_truthy(xa_sb_has_p(xa_air_v_op_arg1(Aop), Hptrs)) andalso
                (not al_truthy(xa_sb_has_p(Pname, Hptrs)))) of
                true -> xa_air_v_heap_ptr_edge_params(al_cdr(ArgOps), al_cdr(Params), xa_sb_put(Pname, true, Hptrs), true);
                false -> xa_air_v_heap_ptr_edge_params(al_cdr(ArgOps), al_cdr(Params), Hptrs, Changed)
            end
    end.

%% Propagates heap-pointer taint along all outgoing CFG edges of a block.
xa_air_v_heap_ptr_prop_edges(Edges, Blocks, Hptrs, Changed) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> al_cons(Hptrs, Changed);
        false ->
            Ed = al_car(Edges),
            Tb = al_car(Ed),
            Tparams = xa_air_blk_params(xa_air_v_blk_at(Blocks, Tb)),
            Res = xa_air_v_heap_ptr_edge_params(al_nth(1, Ed), Tparams, Hptrs, Changed),
            xa_air_v_heap_ptr_prop_edges(al_cdr(Edges), Blocks, al_car(Res), al_cdr(Res))
    end.

%% Iterates heap-pointer taint propagation over all blocks and edges until fixpoint.
xa_air_v_heap_ptr_fixpoint(Blocks, B, Nb, EdgesM, Hptrs, Changed) ->
    case (B >= Nb) of
        true ->
            case (Changed =:= nil orelse Changed =:= []) of
                true -> Hptrs;
                false -> xa_air_v_heap_ptr_fixpoint(Blocks, 0, Nb, EdgesM, Hptrs, nil)
            end;
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            R1 = xa_air_v_heap_ptr_insts(Insts, 0, xa_air_v_ninsts(Insts), Hptrs, Changed),
            Edges = xa_sb_get_val(B, EdgesM),
            R2 = xa_air_v_heap_ptr_prop_edges(Edges, Blocks, al_car(R1), al_cdr(R1)),
            xa_air_v_heap_ptr_fixpoint(Blocks, al_wrap((B + 1)), Nb, EdgesM, al_car(R2), al_cdr(R2))
    end.

%% Computes the set of all SSA ptr values that may point into the GC-managed heap.
xa_air_v_compute_heap_ptrs(Blocks, EdgesM) ->
    xa_air_v_heap_ptr_fixpoint(Blocks, 0, xa_air_v_nblks(Blocks), EdgesM, #{}, nil).

%% Lists low-level store/atomic opcodes that bypass the GC write barrier and require a young base for val stores.
xa_air_v_wb_op_p(Opstr) ->
    ((Opstr =:= "l.store") orelse
        (Opstr =:= "l.store.vol") orelse
        (Opstr =:= "l.storex") orelse
        (Opstr =:= "l.store.rel") orelse
        (Opstr =:= "l.store.sc") orelse
        (Opstr =:= "l.cas") orelse
        (Opstr =:= "l.xchg") orelse
        (Opstr =:= "v.store")).

%% Extracts the stored value operand(s) from a barrier-less store, l.xchg, or l.cas instruction.
xa_air_v_wb_val_ops(Opstr, Args) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    case ((Opstr =:= "l.store") orelse
        (Opstr =:= "l.store.vol") orelse
        (Opstr =:= "l.store.rel") orelse
        (Opstr =:= "l.store.sc") orelse
        (Opstr =:= "l.xchg")) of
        true -> case ((is_list(Rem) andalso Rem =/= []) andalso al_pairp(al_cdr(al_cdr(Rem)))) of
            true -> [al_nth(2, Rem)];
            false -> nil
        end;
        false -> case (Opstr =:= "l.cas") of
            true -> case ((is_list(Rem) andalso Rem =/= []) andalso al_pairp(al_cdr(al_cdr(al_cdr(Rem))))) of
                true -> [al_nth(2, Rem), al_nth(3, Rem)];
                false -> nil
            end;
            false -> case ((Opstr =:= "l.storex") orelse (Opstr =:= "v.store")) of
                true -> case (is_list(Rem) andalso Rem =/= []) of
                    true -> [al_car(lists:reverse(Rem))];
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Tests whether any operand in a list has GC-managed val type.
xa_air_v_any_op_is_val_p(Ops, Valtbl) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_v_type_is_p(xa_air_v_op_type(al_car(Ops), Valtbl), "val")) of
            true -> true;
            false -> xa_air_v_any_op_is_val_p(al_cdr(Ops), Valtbl)
        end
    end.

%% Rejects barrier-less val stores into a val or heap-ptr base not provably young (requiring l.store.wb).
xa_air_v_check_wb_inst(Inst, Valtbl, Hptrs, Yset, EmitP, FnName, BlkName, Errs) ->
    case (EmitP =:= nil orelse EmitP =:= []) of
        true -> Errs;
        false ->
            Opstr = al_str(xa_air_inst_op(Inst)),
            case al_null(xa_air_v_wb_op_p(Opstr)) of
                true -> Errs;
                false ->
                    Args = xa_air_inst_args(Inst),
                    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                    Mty = case al_truthy(HasTy) of
                        true -> xa_air_v_op_arg1(al_car(Args));
                        false -> nil
                    end,
                    Rem = case al_truthy(HasTy) of
                        true -> al_cdr(Args);
                        false -> Args
                    end,
                    BaseOp = case (is_list(Rem) andalso Rem =/= []) of
                        true -> al_car(Rem);
                        false -> nil
                    end,
                    ValOps = xa_air_v_wb_val_ops(Opstr, Args),
                    IsValStore = case xa_air_v_type_is_p(Mty, "val") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_air_v_any_op_is_val_p(ValOps, Valtbl)
                    end,
                    case ((IsValStore =:= nil orelse IsValStore =:= []) orelse (not (xa_air_v_op_tag(BaseOp) =:= var))) of
                        true -> Errs;
                        false ->
                            Bname = xa_air_v_op_arg1(BaseOp),
                            Bty = xa_air_v_val_type(Bname, Valtbl),
                            NeedsYoung = case xa_air_v_type_is_p(Bty, "val") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xa_sb_has_p(Bname, Hptrs)
                            end,
                            case (al_truthy(NeedsYoung) andalso (not al_truthy(xa_sb_has_p(Bname, Yset)))) of
                                true ->
                                    xa_air_v_push_err(
                                        Errs,
                                        FnName,
                                        BlkName,
                                        xa_air_inst_src(Inst),
                                        xa_cat4(
                                            "Plain ",
                                            Opstr,
                                            " of val into non-young base ",
                                            (al_str(Bname) ++ " (requires l.store.wb)")
                                        )
                                    );
                                false -> Errs
                            end
                    end
            end
    end.

%% Tests whether an h.refine operand list attempts to assert the young fact.
xa_air_v_args_have_young_fact_p(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false ->
            A = al_car(Args),
            case ((xa_air_v_op_tag(A) =:= 'imm-fact') andalso (al_str(xa_air_v_op_arg1(A)) =:= "young")) of
                true -> true;
                false -> xa_air_v_args_have_young_fact_p(al_cdr(Args))
            end
    end.

%% Rejects destinations carrying a young fact not backed by the verifier's recomputed young set.
xa_air_v_check_young_dsts(Dsts, Opstr, Args, Valtbl, InstFacts, Yset, EmitP, FnName, BlkName, Src, Errs) ->
    case ((EmitP =:= nil orelse EmitP =:= []) orelse (Dsts =:= nil orelse Dsts =:= [])) of
        true -> Errs;
        false ->
            Dname = xa_air_v_dst_name(al_car(Dsts)),
            Vfacts = xa_air_v_val_facts(Dname, Valtbl),
            HasY = case xa_air_v_has_fact_p(Vfacts, "young") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_air_v_has_fact_p(InstFacts, "young") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (Opstr =:= "h.refine") of true -> xa_air_v_args_have_young_fact_p(Args); false -> nil end
                    end
            end,
            case (al_truthy(HasY) andalso (not al_truthy(xa_sb_has_p(Dname, Yset)))) of
                true ->
                    xa_air_v_check_young_dsts(
                        al_cdr(Dsts),
                        Opstr,
                        Args,
                        Valtbl,
                        InstFacts,
                        Yset,
                        EmitP,
                        FnName,
                        BlkName,
                        Src,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            ("Value " ++ (al_str(Dname) ++ " carries young fact but is not provably young"))
                        )
                    );
                false ->
                    xa_air_v_check_young_dsts(
                        al_cdr(Dsts),
                        Opstr,
                        Args,
                        Valtbl,
                        InstFacts,
                        Yset,
                        EmitP,
                        FnName,
                        BlkName,
                        Src,
                        Errs
                    )
            end
    end.

%% Recomputes provably young values through a block, killing at safepoints/arenas and birthing on small l.alloc.
xa_air_v_step_young_insts(Insts, I, N, Yset, Valtbl, Hptrs, FnMap, PrivP, EmitP, FnName, BlkName, Errs) ->
    case (I >= N) of
        true -> al_cons(Yset, Errs);
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Inst),
            Opstr = al_str(Op),
            Args = xa_air_inst_args(Inst),
            Dsts = xa_air_inst_dsts(Inst),
            Ifacts = xa_air_inst_facts(Inst),
            Src = xa_air_inst_src(Inst),
            Flags = xa_air_v_op_flags(xa_air_op_info(Op)),
            E1 = case al_truthy(PrivP) of
                true -> Errs;
                false -> xa_air_v_check_wb_inst(Inst, Valtbl, Hptrs, Yset, EmitP, FnName, BlkName, Errs)
            end,
            KillsY = case xa_air_v_safepoint_op_p(Inst, Opstr, Flags, FnMap, PrivP) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((not ((Flags band 96) =:= 0)) orelse
                        (Opstr =:= "h.arena.enter") orelse
                        (Opstr =:= "h.arena.exit"))
            end,
            Y1 = case al_truthy(KillsY) of
                true -> #{};
                false -> Yset
            end,
            Y2 = case ((Opstr =:= "l.alloc") orelse (Opstr =:= "l.alloc.fill")) of
                true -> case ((is_list(Dsts) andalso Dsts =/= []) andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    (xa_air_v_op_tag(al_car(Args)) =:= 'imm-i')) of
                    true ->
                        Sz = xa_air_v_op_arg1(al_car(Args)),
                        case ((Sz > 0) andalso (Sz =< xa_air_young_max()) andalso (al_mod(Sz, 8) == 0)) of
                            true -> xa_sb_put(xa_air_v_dst_name(al_car(Dsts)), true, Y1);
                            false -> Y1
                        end;
                    false -> Y1
                end;
                false -> case (Opstr =:= "l.tag") of
                    true -> case ((is_list(Dsts) andalso Dsts =/= []) andalso
                        (is_list(Args) andalso Args =/= []) andalso
                        (xa_air_v_op_tag(al_car(Args)) =:= var) andalso
                        al_truthy(xa_sb_has_p(xa_air_v_op_arg1(al_car(Args)), Y1))) of
                        true -> xa_sb_put(xa_air_v_dst_name(al_car(Dsts)), true, Y1);
                        false -> Y1
                    end;
                    false -> xa_air_v_set_del_dsts(Dsts, Y1)
                end
            end,
            E2 = xa_air_v_check_young_dsts(Dsts, Opstr, Args, Valtbl, Ifacts, Y2, EmitP, FnName, BlkName, Src, E1),
            xa_air_v_step_young_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Y2,
                Valtbl,
                Hptrs,
                FnMap,
                PrivP,
                EmitP,
                FnName,
                BlkName,
                E2
            )
    end.

%% Propagates provably young membership from CFG edge arguments to successor block parameters.
xa_air_v_young_edge_params(ArgOps, Params, Yout, M) ->
    case ((ArgOps =:= nil orelse ArgOps =:= []) orelse (Params =:= nil orelse Params =:= [])) of
        true -> M;
        false ->
            Aop = al_car(ArgOps),
            Pname = xa_air_v_param_name(al_car(Params)),
            case ((xa_air_v_op_tag(Aop) =:= var) andalso al_truthy(xa_sb_has_p(xa_air_v_op_arg1(Aop), Yout))) of
                true -> xa_air_v_young_edge_params(al_cdr(ArgOps), al_cdr(Params), Yout, xa_sb_put(Pname, true, M));
                false -> xa_air_v_young_edge_params(al_cdr(ArgOps), al_cdr(Params), Yout, M)
            end
    end.

%% Computes the must-be-young set at block entry by intersecting incoming edges (emptying on handler edges).
xa_air_v_young_meet_in(InEdges, Bparams, YoutM, OrderedVars, Acc, HasAny) ->
    case (InEdges =:= nil orelse InEdges =:= []) of
        true ->
            case al_truthy(HasAny) of
                true -> Acc;
                false -> #{}
            end;
        false ->
            Ed = al_car(InEdges),
            Pred = al_car(Ed),
            ArgOps = al_nth(1, Ed),
            HandlerP = al_nth(2, Ed),
            Ph = xa_sb_get(Pred, YoutM),
            case (Ph =:= nil orelse Ph =:= []) of
                true -> xa_air_v_young_meet_in(al_cdr(InEdges), Bparams, YoutM, OrderedVars, Acc, HasAny);
                false -> case al_truthy(HandlerP) of
                    true -> #{};
                    false -> Py = al_cdr(Ph),
                    CleanPy = xa_air_v_set_del_params(Bparams, Py),
                    EdgeY = xa_air_v_young_edge_params(ArgOps, Bparams, Py, CleanPy),
                    case (HasAny =:= nil orelse HasAny =:= []) of
                        true -> xa_air_v_young_meet_in(al_cdr(InEdges), Bparams, YoutM, OrderedVars, EdgeY, true);
                        false ->
                            xa_air_v_young_meet_in(
                                al_cdr(InEdges),
                                Bparams,
                                YoutM,
                                OrderedVars,
                                xa_air_v_set_inter(Acc, EdgeY, OrderedVars),
                                true
                            )
                    end
                end
            end
    end.

%% Tests whether a block's instruction sequence contains any non-tail call instruction.
xa_air_v_blk_has_catch_call_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Opstr = al_str(xa_air_inst_op(xa_air_v_inst_at(Insts, I))),
            case al_truthy(xa_air_v_any_call_op_p(Opstr)) of
                true -> true;
                false -> xa_air_v_blk_has_catch_call_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% Forward must-analysis worklist computing provably young entry and exit sets across reachable blocks.
xa_air_v_young_df_loop(Wl, InWl, Blocks, SuccsM, InEdgesM, YinM, YoutM, Valtbl, Hptrs, FnMap, PrivP, OrderedVars) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> al_cons(YinM, YoutM);
        false ->
            B = al_car(Wl),
            RemWl = al_cdr(Wl),
            RemIwl = xa_air_v_set_del(B, InWl),
            Blk = xa_air_v_blk_at(Blocks, B),
            Bparams = xa_air_blk_params(Blk),
            NewYin = case (B =:= 0) of
                true -> #{};
                false ->
                    Ies = xa_sb_get_val(B, InEdgesM),
                    xa_air_v_young_meet_in(Ies, Bparams, YoutM, OrderedVars, nil, nil)
            end,
            OldYinH = xa_sb_get(B, YinM),
            OldYoutH = xa_sb_get(B, YoutM),
            NeedRun = ((OldYoutH =:= nil orelse OldYoutH =:= []) orelse
                (OldYinH =:= nil orelse OldYinH =:= []) orelse
                (not al_truthy(xa_air_v_set_eq_p(al_cdr(OldYinH), NewYin, OrderedVars)))),
            case (NeedRun =:= nil orelse NeedRun =:= []) of
                true ->
                    xa_air_v_young_df_loop(
                        RemWl,
                        RemIwl,
                        Blocks,
                        SuccsM,
                        InEdgesM,
                        YinM,
                        YoutM,
                        Valtbl,
                        Hptrs,
                        FnMap,
                        PrivP,
                        OrderedVars
                    );
                false ->
                    Insts = xa_air_blk_insts(Blk),
                    Sres = xa_air_v_step_young_insts(
                        Insts,
                        0,
                        xa_air_v_ninsts(Insts),
                        NewYin,
                        Valtbl,
                        Hptrs,
                        FnMap,
                        PrivP,
                        nil,
                        nil,
                        nil,
                        nil
                    ),
                    NewYout = al_car(Sres),
                    Succs = xa_sb_get_val(B, SuccsM),
                    Wp = case ((OldYoutH =:= nil orelse OldYoutH =:= []) orelse
                        (not al_truthy(xa_air_v_set_eq_p(al_cdr(OldYoutH), NewYout, OrderedVars)))) of
                        true -> xa_air_v_wl_push_list(Succs, RemWl, RemIwl);
                        false -> al_cons(RemWl, RemIwl)
                    end,
                    xa_air_v_young_df_loop(
                        al_car(Wp),
                        al_cdr(Wp),
                        Blocks,
                        SuccsM,
                        InEdgesM,
                        xa_sb_put(B, NewYin, YinM),
                        xa_sb_put(B, NewYout, YoutM),
                        Valtbl,
                        Hptrs,
                        FnMap,
                        PrivP,
                        OrderedVars
                    )
            end
    end.

%% Rejects block parameters carrying a young fact that does not hold on all incoming paths.
xa_air_v_check_young_blk_params(Params, Yin, Valtbl, FnName, BlkName, Errs) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Errs;
        false ->
            P = al_car(Params),
            Nm = xa_air_v_param_name(P),
            Pfacts = xa_air_v_param_facts(P),
            Vfacts = xa_air_v_val_facts(Nm, Valtbl),
            HasY = case xa_air_v_has_fact_p(Pfacts, "young") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_v_has_fact_p(Vfacts, "young")
            end,
            case (al_truthy(HasY) andalso (not al_truthy(xa_sb_has_p(Nm, Yin)))) of
                true ->
                    xa_air_v_check_young_blk_params(
                        al_cdr(Params),
                        Yin,
                        Valtbl,
                        FnName,
                        BlkName,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            nil,
                            ("Parameter " ++ (al_str(Nm) ++ " carries young fact but is not provably young on all paths"))
                        )
                    );
                false -> xa_air_v_check_young_blk_params(al_cdr(Params), Yin, Valtbl, FnName, BlkName, Errs)
            end
    end.

%% Emits young-fact and write-barrier violations across all blocks using converged young entry sets.
xa_air_v_young_emit_blks(Blocks, B, Nb, RpoNum, YinM, Valtbl, Hptrs, FnMap, PrivP, FnName, Errs) ->
    case (B >= Nb) of
        true -> Errs;
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Yin = case (not al_truthy(xa_sb_has_p(B, RpoNum))) of
                true -> #{};
                false ->
                    H = xa_sb_get(B, YinM),
                    case (H =:= nil orelse H =:= []) of
                        true -> #{};
                        false -> al_cdr(H)
                    end
            end,
            E1 = xa_air_v_check_young_blk_params(xa_air_blk_params(Blk), Yin, Valtbl, FnName, Bname, Errs),
            Insts = xa_air_blk_insts(Blk),
            Sres = xa_air_v_step_young_insts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                Yin,
                Valtbl,
                Hptrs,
                FnMap,
                PrivP,
                true,
                FnName,
                Bname,
                E1
            ),
            xa_air_v_young_emit_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                RpoNum,
                YinM,
                Valtbl,
                Hptrs,
                FnMap,
                PrivP,
                FnName,
                al_cdr(Sres)
            )
    end.

%% Runs the young recomputation dataflow pass and checks young facts and write-barrier invariants.
xa_air_v_check_young_and_wb(Fn, Rpo, RpoNum, SuccsM, InEdgesM, Hptrs, FnMap, PrivP, OrderedVars, Errs) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blocks),
    Valtbl = xa_air_fn_valtbl(Fn),
    FnName = xa_air_fn_name(Fn),
    Winit = xa_air_v_wl_init_loop(Rpo, nil, #{}),
    Dfres = xa_air_v_young_df_loop(
        al_car(Winit),
        al_cdr(Winit),
        Blocks,
        SuccsM,
        InEdgesM,
        #{},
        #{},
        Valtbl,
        Hptrs,
        FnMap,
        PrivP,
        OrderedVars
    ),
    xa_air_v_young_emit_blks(
        Blocks,
        0,
        Nb,
        RpoNum,
        al_car(Dfres),
        Valtbl,
        Hptrs,
        FnMap,
        PrivP,
        FnName,
        Errs
    ).

%% Reports Rule P1 violations when an instruction or terminator reads a raw ptr poisoned by a safepoint.
xa_air_v_check_p1_vars(Vars, Poisoned, EmitP, FnName, BlkName, Src, Errs) ->
    case ((EmitP =:= nil orelse EmitP =:= []) orelse (Vars =:= nil orelse Vars =:= [])) of
        true -> Errs;
        false ->
            Vn = al_car(Vars),
            case (not al_truthy(xa_sb_has_p(Vn, Poisoned))) of
                true -> xa_air_v_check_p1_vars(al_cdr(Vars), Poisoned, EmitP, FnName, BlkName, Src, Errs);
                false ->
                    xa_air_v_check_p1_vars(
                        al_cdr(Vars),
                        Poisoned,
                        EmitP,
                        FnName,
                        BlkName,
                        Src,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            ("Rule P1 violation: ptr " ++ (al_str(Vn) ++ " used after a safepoint"))
                        )
                    )
            end
    end.

%% Reports Rule P1 violations when a live heap ptr is passed to a safepointing external or closure call.
xa_air_v_check_p1_call_ptrs(Vars, Defd, EmitP, Opstr, FnName, BlkName, Src, Errs) ->
    case ((EmitP =:= nil orelse EmitP =:= []) orelse (Vars =:= nil orelse Vars =:= [])) of
        true -> Errs;
        false ->
            Vn = al_car(Vars),
            case (not al_truthy(xa_sb_has_p(Vn, Defd))) of
                true -> xa_air_v_check_p1_call_ptrs(al_cdr(Vars), Defd, EmitP, Opstr, FnName, BlkName, Src, Errs);
                false ->
                    xa_air_v_check_p1_call_ptrs(
                        al_cdr(Vars),
                        Defd,
                        EmitP,
                        Opstr,
                        FnName,
                        BlkName,
                        Src,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat4("Rule P1 violation: live heap ptr ", al_str(Vn), " passed to safepointing ", Opstr)
                        )
                    )
            end
    end.

%% Marks all currently live ptr variables in defd as poisoned upon crossing a GC safepoint.
xa_air_v_poison_all(Keys, Defd, Poisoned) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Poisoned;
        false ->
            K = al_car(Keys),
            case (not al_truthy(xa_sb_has_p(K, Defd))) of
                true -> xa_air_v_poison_all(al_cdr(Keys), Defd, Poisoned);
                false -> xa_air_v_poison_all(al_cdr(Keys), Defd, xa_sb_put(K, true, Poisoned))
            end
    end.

%% Records newly defined ptr-typed instruction destinations into the live defd set.
xa_air_v_add_ptr_dsts(Dsts, Defd) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> Defd;
        false ->
            D = al_car(Dsts),
            Nd = case al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(D), "ptr")) of
                true -> xa_sb_put(xa_air_v_dst_name(D), true, Defd);
                false -> Defd
            end,
            xa_air_v_add_ptr_dsts(al_cdr(Dsts), Nd)
    end.

%% Propagates safepoint poisoning to ptr destinations derived from already-poisoned operands.
xa_air_v_poison_ptr_dsts(Dsts, Poisoned) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> Poisoned;
        false ->
            D = al_car(Dsts),
            Np = case al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(D), "ptr")) of
                true -> xa_sb_put(xa_air_v_dst_name(D), true, Poisoned);
                false -> Poisoned
            end,
            xa_air_v_poison_ptr_dsts(al_cdr(Dsts), Np)
    end.

%% Rule P1 pseudo-root standing for every memory word that may hold a stored raw ptr: a safepoint poisons it like a
%% live SSA ptr, and a ptr reloaded from memory afterwards inherits that poison ("(mem)" is never an AIR SSA name).
xa_air_v_p1_mem_key() ->
    "(mem)".

%% True when a store or atomic writes a live SSA ptr (a member of `defd`) into memory.
xa_air_v_p1_stores_ptr_p(Opstr, Args, Defd) ->
    case al_truthy(xa_air_v_ptr_mem_store_op_p(Opstr)) of
        true ->
            begin
                V = xa_air_v_last_arg(Args),
                case (xa_air_v_op_tag(V) =:= var) of
                    true ->
                        xa_sb_has_p(xa_air_v_op_arg1(V), Defd);
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Abstractly executes Rule P1 across a block, poisoning raw ptrs at safepoints and snapshotting catch edges.
xa_air_v_step_p1_insts(Insts, I, N, Rstk, Defd, Poisoned, FnMap, PrivP, OrderedVars, Blkidx, EmitP, FnName, BlkName, Errs, HandlerStates) ->
    case (I >= N) of
        true -> [Rstk, Defd, Poisoned, Errs, HandlerStates];
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Inst),
            Opstr = al_str(Op),
            Args = xa_air_inst_args(Inst),
            Dsts = xa_air_inst_dsts(Inst),
            Src = xa_air_inst_src(Inst),
            Flags = xa_air_v_op_flags(xa_air_op_info(Op)),
            Ivars = xa_air_v_inst_vars(Inst),
            E1 = xa_air_v_check_p1_vars(Ivars, Poisoned, EmitP, FnName, BlkName, Src, Errs),
            SpP = xa_air_v_is_safepoint_p(Inst, FnMap, PrivP),
            IsCall = xa_air_v_any_call_op_p(Opstr),
            CalleeKnown = case ((Opstr =:= "call") orelse (Opstr =:= "call.u")) of
                true ->
                    begin
                        Cn = xa_air_v_callee_name(Args),
                        case (not (Cn =:= nil orelse Cn =:= [])) of true -> xa_sb_has_p(Cn, FnMap); false -> nil end
                    end;
                false -> nil
            end,
            E2 = case (al_truthy(SpP) andalso
                al_truthy(IsCall) andalso
                (CalleeKnown =:= nil orelse CalleeKnown =:= [])) of
                true -> xa_air_v_check_p1_call_ptrs(Ivars, Defd, EmitP, Opstr, FnName, BlkName, Src, E1);
                false -> E1
            end,
            P1 = case al_truthy(SpP) of
                true ->
                    case ((Defd =:= nil orelse Defd =:= []) orelse (al_len(Defd) =:= 0)) of
                        true -> Poisoned;
                        false -> xa_air_v_poison_all(maps:keys(Defd), Defd, Poisoned)
                    end;
                false -> Poisoned
            end,
            P2 = xa_air_v_set_del_dsts(Dsts, P1),
            DefdBase = case al_truthy(SpP) of
                true -> #{};
                false -> Defd
            end,
            D0 = xa_air_v_add_ptr_dsts(Dsts, DefdBase),
            D1 = case al_truthy(xa_air_v_p1_stores_ptr_p(Opstr, Args, Defd)) of
                true -> xa_sb_put(xa_air_v_p1_mem_key(), true, D0);
                false -> D0
            end,
            P3 = case (al_truthy(xa_air_v_args_any_in_map_p(Args, Poisoned)) orelse
                (al_truthy(xa_air_v_ptr_mem_load_op_p(Opstr)) andalso
                    al_truthy(xa_sb_has_p(xa_air_v_p1_mem_key(), Poisoned)))) of
                true -> xa_air_v_poison_ptr_dsts(Dsts, P2);
                false -> P2
            end,
            Cf = xa_air_v_stack_catch_frame(Rstk),
            IsCe = ((not ((Flags band 128) =:= 0)) orelse (Opstr =:= "h.catch.enter")),
            NeedHs = case IsCe of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (not (Cf =:= nil orelse Cf =:= [])) of
                        true ->
                            case (not al_null(al_nth(1, Cf))) of true -> IsCall; false -> nil end;
                        false -> nil
                    end
            end,
            P3Catch = case al_truthy(NeedHs) of
                true ->
                    case ((D1 =:= nil orelse D1 =:= []) orelse (al_len(D1) =:= 0)) of
                        true -> P3;
                        false -> xa_air_v_poison_all(maps:keys(D1), D1, P3)
                    end;
                false -> P3
            end,
            Hs1 = case ((not (Cf =:= nil orelse Cf =:= [])) andalso
                (not al_null(al_nth(1, Cf))) andalso
                al_truthy(IsCall)) of
                true ->
                    Hid = al_nth(1, Cf),
                    al_cons([[[Hid, nil, true]], D1, P3Catch], HandlerStates);
                false -> HandlerStates
            end,
            case al_truthy(IsCe) of
                true -> Hes = xa_air_v_inst_handler_edges_args(Args, Blkidx, nil),
                Hid_1 = case (is_list(Hes) andalso Hes =/= []) of
                    true -> al_car(al_car(Hes));
                    false -> nil
                end,
                Hs2 = al_cons([Hes, D1, P3Catch], Hs1),
                Nr = al_cons(['catch', Hid_1, 0, 0], Rstk),
                xa_air_v_step_p1_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Nr,
                    D1,
                    P3,
                    FnMap,
                    PrivP,
                    OrderedVars,
                    Blkidx,
                    EmitP,
                    FnName,
                    BlkName,
                    E2,
                    Hs2
                );
                false -> case ((not ((Flags band 256) =:= 0)) orelse (Opstr =:= "h.catch.exit")) of
                    true -> Nr_1 = case ((is_list(Rstk) andalso Rstk =/= []) andalso
                        al_pairp(al_car(Rstk)) andalso
                        (al_car(al_car(Rstk)) =:= 'catch')) of
                        true -> al_cdr(Rstk);
                        false -> Rstk
                    end,
                    xa_air_v_step_p1_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Nr_1,
                        D1,
                        P3,
                        FnMap,
                        PrivP,
                        OrderedVars,
                        Blkidx,
                        EmitP,
                        FnName,
                        BlkName,
                        E2,
                        Hs1
                    );
                    false -> case ((not ((Flags band 32) =:= 0)) orelse (Opstr =:= "h.arena.enter")) of
                        true -> xa_air_v_step_p1_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_cons(arena, Rstk),
                            D1,
                            P3,
                            FnMap,
                            PrivP,
                            OrderedVars,
                            Blkidx,
                            EmitP,
                            FnName,
                            BlkName,
                            E2,
                            Hs1
                        );
                        false -> case ((not ((Flags band 64) =:= 0)) orelse (Opstr =:= "h.arena.exit")) of
                            true -> Nr_2 = case ((is_list(Rstk) andalso Rstk =/= []) andalso (al_car(Rstk) =:= arena)) of
                                true -> al_cdr(Rstk);
                                false -> Rstk
                            end,
                            xa_air_v_step_p1_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Nr_2,
                                D1,
                                P3,
                                FnMap,
                                PrivP,
                                OrderedVars,
                                Blkidx,
                                EmitP,
                                FnName,
                                BlkName,
                                E2,
                                Hs1
                            );
                            false -> xa_air_v_step_p1_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Rstk,
                                D1,
                                P3,
                                FnMap,
                                PrivP,
                                OrderedVars,
                                Blkidx,
                                EmitP,
                                FnName,
                                BlkName,
                                E2,
                                Hs1
                            )
                        end
                    end
                end
            end
    end.

%% Transfers live and poisoned ptr status from CFG edge arguments to successor block parameters.
xa_air_v_p1_edge_params(ArgOps, Params, Dout, Pout, Dacc, Pacc) ->
    case ((ArgOps =:= nil orelse ArgOps =:= []) orelse (Params =:= nil orelse Params =:= [])) of
        true -> al_cons(Dacc, Pacc);
        false ->
            Aop = al_car(ArgOps),
            Pname = xa_air_v_param_name(al_car(Params)),
            case (xa_air_v_op_tag(Aop) =:= var) of
                true ->
                    Anm = xa_air_v_op_arg1(Aop),
                    D2 = case (not al_truthy(xa_sb_has_p(Anm, Dout))) of
                        true -> Dacc;
                        false -> xa_sb_put(Pname, true, Dacc)
                    end,
                    P2 = case (not al_truthy(xa_sb_has_p(Anm, Pout))) of
                        true -> Pacc;
                        false -> xa_sb_put(Pname, true, Pacc)
                    end,
                    xa_air_v_p1_edge_params(al_cdr(ArgOps), al_cdr(Params), Dout, Pout, D2, P2);
                false -> xa_air_v_p1_edge_params(al_cdr(ArgOps), al_cdr(Params), Dout, Pout, Dacc, Pacc)
            end
    end.

%% Propagates Rule P1 defd and poisoned sets along outgoing CFG edges, enqueuing successors on growth.
xa_air_v_p1_prop_edges(Edges, Dout, Pout, Blocks, DinM, PinM, Wl, InWl, OrderedVars) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> [DinM, PinM, Wl, InWl];
        false ->
            Ed = al_car(Edges),
            Tb = al_car(Ed),
            ArgOps = al_nth(1, Ed),
            Tblk = xa_air_v_blk_at(Blocks, Tb),
            Tparams = xa_air_blk_params(Tblk),
            Dclean = xa_air_v_set_del_params(Tparams, Dout),
            Pclean = xa_air_v_set_del_params(Tparams, Pout),
            Ep = xa_air_v_p1_edge_params(ArgOps, Tparams, Dout, Pout, Dclean, Pclean),
            EdgeD = al_car(Ep),
            EdgeP = al_cdr(Ep),
            OldDh = xa_sb_get(Tb, DinM),
            OldPh = xa_sb_get(Tb, PinM),
            SeenP = (not (OldDh =:= nil orelse OldDh =:= [])),
            NewD = case (SeenP =:= nil orelse SeenP =:= []) of
                true -> EdgeD;
                false -> xa_air_v_set_union(al_cdr(OldDh), EdgeD, OrderedVars)
            end,
            NewP = case (SeenP =:= nil orelse SeenP =:= []) of
                true -> EdgeP;
                false -> xa_air_v_set_union(al_cdr(OldPh), EdgeP, OrderedVars)
            end,
            Changed = case (SeenP =:= nil orelse SeenP =:= []) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_air_v_set_grew_p(al_cdr(OldDh), NewD) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xa_air_v_set_grew_p(al_cdr(OldPh), NewP)
                    end
            end,
            Wp = case al_truthy(Changed) of
                true -> xa_air_v_wl_push(Tb, Wl, InWl);
                false -> al_cons(Wl, InWl)
            end,
            xa_air_v_p1_prop_edges(
                al_cdr(Edges),
                Dout,
                Pout,
                Blocks,
                xa_sb_put(Tb, NewD, DinM),
                xa_sb_put(Tb, NewP, PinM),
                al_car(Wp),
                al_cdr(Wp),
                OrderedVars
            )
    end.

%% Propagates mid-block catch/call Rule P1 states (with live ptrs poisoned) to handler targets.
xa_air_v_p1_prop_handlers(Hstates, Blkidx, Blocks, DinM, PinM, Wl, InWl, OrderedVars) ->
    case (Hstates =:= nil orelse Hstates =:= []) of
        true -> [DinM, PinM, Wl, InWl];
        false ->
            Hs = al_car(Hstates),
            Raw = al_car(Hs),
            Hedges = case ((is_list(Raw) andalso Raw =/= []) andalso
                al_pairp(al_car(Raw)) andalso
                is_number(al_car(al_car(Raw)))) of
                true -> Raw;
                false -> xa_air_v_inst_handler_edges_args(Raw, Blkidx, nil)
            end,
            Res = xa_air_v_p1_prop_edges(
                Hedges,
                al_nth(1, Hs),
                al_nth(2, Hs),
                Blocks,
                DinM,
                PinM,
                Wl,
                InWl,
                OrderedVars
            ),
            xa_air_v_p1_prop_handlers(
                al_cdr(Hstates),
                Blkidx,
                Blocks,
                al_car(Res),
                al_nth(1, Res),
                al_nth(2, Res),
                al_nth(3, Res),
                OrderedVars
            )
    end.

%% Forward fixpoint dataflow computing live and safepoint-poisoned ptr sets across reachable blocks.
xa_air_v_p1_df_loop(Wl, InWl, Blocks, Blkidx, RstackM, DinM, PinM, FnMap, PrivP, OrderedVars) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> al_cons(DinM, PinM);
        false ->
            B = al_car(Wl),
            RemWl = al_cdr(Wl),
            RemIwl = xa_air_v_set_del(B, InWl),
            Rh = xa_sb_get(B, RstackM),
            Rstk = case (Rh =:= nil orelse Rh =:= []) of
                true -> nil;
                false -> al_cdr(Rh)
            end,
            Blk = xa_air_v_blk_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Di = begin
                H = xa_sb_get(B, DinM),
                case (H =:= nil orelse H =:= []) of
                    true -> #{};
                    false -> al_cdr(H)
                end
            end,
            Pi = begin
                H_1 = xa_sb_get(B, PinM),
                case (H_1 =:= nil orelse H_1 =:= []) of
                    true -> #{};
                    false -> al_cdr(H_1)
                end
            end,
            Sres = xa_air_v_step_p1_insts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                Rstk,
                Di,
                Pi,
                FnMap,
                PrivP,
                OrderedVars,
                Blkidx,
                nil,
                nil,
                nil,
                nil,
                nil
            ),
            Orstk = al_car(Sres),
            Dout = al_nth(1, Sres),
            Pout = al_nth(2, Sres),
            Hstates0 = al_nth(4, Sres),
            Term = xa_air_blk_term(Blk),
            Cf = xa_air_v_stack_catch_frame(Orstk),
            Hstates = case ((not (Term =:= nil orelse Term =:= [])) andalso
                (not (Cf =:= nil orelse Cf =:= [])) andalso
                (not al_null(al_nth(1, Cf))) andalso
                (al_str(xa_air_term_op(Term)) =:= "h.catch-ret")) of
                true ->
                    Dkeys = case ((Dout =:= nil orelse Dout =:= []) orelse (al_len(Dout) =:= 0)) of
                        true -> nil;
                        false -> maps:keys(Dout)
                    end,
                    al_cons([[[al_nth(1, Cf), nil, true]], Dout, xa_air_v_poison_all(Dkeys, Dout, Pout)], Hstates0);
                false -> Hstates0
            end,
            Tedges = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_v_term_edges_loop(xa_air_term_args(Term), Blkidx, nil)
            end,
            R1 = xa_air_v_p1_prop_edges(Tedges, Dout, Pout, Blocks, DinM, PinM, RemWl, RemIwl, OrderedVars),
            R2 = xa_air_v_p1_prop_handlers(
                Hstates,
                Blkidx,
                Blocks,
                al_car(R1),
                al_nth(1, R1),
                al_nth(2, R1),
                al_nth(3, R1),
                OrderedVars
            ),
            xa_air_v_p1_df_loop(
                al_nth(2, R2),
                al_nth(3, R2),
                Blocks,
                Blkidx,
                RstackM,
                al_car(R2),
                al_nth(1, R2),
                FnMap,
                PrivP,
                OrderedVars
            )
    end.

%% Determines whether a tailcall terminator may trigger GC, honoring callee effects and privileged nogc.
xa_air_v_tailcall_safepoint_p(Term, FnMap, PrivP) ->
    Opstr = al_str(xa_air_term_op(Term)),
    Args = xa_air_term_args(Term),
    Attrs = xa_air_term_attrs(Term),
    case ((Opstr =:= "tailcall") orelse (Opstr =:= "tailcall.u")) of
        true -> Cname = xa_air_v_callee_name(Args),
        case (Cname =:= nil orelse Cname =:= []) of
            true -> true;
            false ->
                Callee = xa_sb_get_val(Cname, FnMap),
                case (Callee =:= nil orelse Callee =:= []) of
                    true -> true;
                    false ->
                        Ceff = xa_air_fn_effects(Callee),
                        case (Ceff =:= nil orelse Ceff =:= []) of
                            true -> nil;
                            false -> (not ((Ceff band 28) =:= 0))
                        end
                end
        end;
        false -> case (Opstr =:= "tailcall.clo") of
            true -> true;
            false -> case (Opstr =:= "tailcall.rt") of
                true -> Ng = xa_air_v_get_attr(Attrs, "nogc"),
                Aeres = xa_air_v_attr_eff_mask(Attrs, 0, nil),
                case (al_truthy(PrivP) andalso
                    (not (Ng =:= nil orelse Ng =:= [])) andalso
                    (not al_null(al_cdr(Ng))) andalso
                    ((al_cdr(Aeres) band 28) =:= 0)) of
                    true -> nil;
                    false -> true
                end;
                false -> nil
            end
        end
    end.

%% Emits final Rule P1 diagnostics for instructions and terminators across all blocks.
xa_air_v_p1_emit_blks(Blocks, B, Nb, RpoNum, RstackM, DinM, PinM, Blkidx, FnMap, PrivP, OrderedVars, FnName, Errs) ->
    case (B >= Nb) of
        true -> Errs;
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Insts = xa_air_blk_insts(Blk),
            Rh = xa_sb_get(B, RstackM),
            Rstk = case (Rh =:= nil orelse Rh =:= []) of
                true -> nil;
                false -> al_cdr(Rh)
            end,
            Reach = xa_sb_has_p(B, RpoNum),
            Di = case al_truthy(Reach) of
                true ->
                    H = xa_sb_get(B, DinM),
                    case (H =:= nil orelse H =:= []) of
                        true -> #{};
                        false -> al_cdr(H)
                    end;
                false -> #{}
            end,
            Pi = case al_truthy(Reach) of
                true ->
                    H_1 = xa_sb_get(B, PinM),
                    case (H_1 =:= nil orelse H_1 =:= []) of
                        true -> #{};
                        false -> al_cdr(H_1)
                    end;
                false -> #{}
            end,
            Sres = xa_air_v_step_p1_insts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                Rstk,
                Di,
                Pi,
                FnMap,
                PrivP,
                OrderedVars,
                Blkidx,
                true,
                FnName,
                Bname,
                Errs,
                nil
            ),
            Dout = al_nth(1, Sres),
            Pout = al_nth(2, Sres),
            E1 = al_nth(3, Sres),
            Term = xa_air_blk_term(Blk),
            case (Term =:= nil orelse Term =:= []) of
                true ->
                    xa_air_v_p1_emit_blks(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        RpoNum,
                        RstackM,
                        DinM,
                        PinM,
                        Blkidx,
                        FnMap,
                        PrivP,
                        OrderedVars,
                        FnName,
                        E1
                    );
                false ->
                    Tvars = xa_air_v_term_vars(Term),
                    E2 = xa_air_v_check_p1_vars(Tvars, Pout, true, FnName, Bname, xa_air_term_src(Term), E1),
                    TcOp = al_str(xa_air_term_op(Term)),
                    TcKnown = case ((TcOp =:= "tailcall") orelse (TcOp =:= "tailcall.u")) of
                        true ->
                            begin
                                Cn = xa_air_v_callee_name(xa_air_term_args(Term)),
                                case (not (Cn =:= nil orelse Cn =:= [])) of true -> xa_sb_has_p(Cn, FnMap); false -> nil end
                            end;
                        false -> nil
                    end,
                    E3 = case ((TcKnown =:= nil orelse TcKnown =:= []) andalso
                        al_truthy(xa_air_v_tailcall_safepoint_p(Term, FnMap, PrivP))) of
                        true -> xa_air_v_check_p1_call_ptrs(Tvars, Dout, true, TcOp, FnName, Bname, xa_air_term_src(Term), E2);
                        false -> E2
                    end,
                    xa_air_v_p1_emit_blks(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        RpoNum,
                        RstackM,
                        DinM,
                        PinM,
                        Blkidx,
                        FnMap,
                        PrivP,
                        OrderedVars,
                        FnName,
                        E3
                    )
            end
    end.

%% Maps a numeric heap header kind byte (8, 16, 24, 32, 48, or default) to its 3-bit runtime pointer tag.
xa_air_v_hdr_kind_tag(Kind) ->
    case (Kind == 8) of
        true -> 1;
        false -> case (Kind == 16) of
            true -> 2;
            false -> case (Kind == 24) of
                true -> 3;
                false -> case (Kind == 32) of
                    true -> 4;
                    false -> case (Kind == 48) of
                        true -> 6;
                        false -> 5
                    end
                end
            end
        end
    end.

%% Validates that an allocation header's low kind byte matches a defined heap object kind.
xa_air_v_hdr_kind_valid_p(Kind) ->
    ((Kind == 8) orelse
        (Kind == 16) orelse
        (Kind == 24) orelse
        (Kind == 32) orelse
        (Kind == 40) orelse
        (Kind == 48) orelse
        (Kind == 56) orelse
        (Kind == 72) orelse
        (Kind == 88) orelse
        (Kind == 104) orelse
        (Kind == 120) orelse
        (Kind == 136) orelse
        (Kind == 152) orelse
        (Kind == 168) orelse
        (Kind == 176) orelse
        (Kind == 184) orelse
        (Kind == 200) orelse
        (Kind == 216) orelse
        (Kind == 208) orelse
        (Kind == 232) orelse
        (Kind == 248)).

%% Identifies heap object header kinds that contain at least one GC-traced `val` field.
xa_air_v_hdr_kind_has_val_p(Kind) ->
    ((Kind == 8) orelse
        (Kind == 24) orelse
        (Kind == 32) orelse
        (Kind == 40) orelse
        (Kind == 104) orelse
        (Kind == 120) orelse
        (Kind == 152) orelse
        (Kind == 168) orelse
        (Kind == 176) orelse
        (Kind == 200) orelse
        (Kind == 232)).

%% Validates that an allocation byte size satisfies the exact or minimum size rule for a heap header kind.
xa_air_v_hdr_kind_size_ok_p(Kind, Sz) ->
    case (Kind == 8) of
        true -> (Sz == 24);
        false -> case ((Kind == 40) orelse (Kind == 72) orelse (Kind == 216)) of
            true -> (Sz == 16);
            false -> case ((Kind == 168) orelse (Kind == 176)) of
                true -> (Sz == 24);
                false -> case ((Kind == 24) orelse (Kind == 200)) of
                    true -> (Sz == 32);
                    false -> case (Kind == 48) of
                        true -> (Sz >= 24);
                        false -> case (Kind == 32) of
                            true -> (Sz >= 40);
                            false -> case (Kind == 208) of
                                true -> (Sz >= 56);
                                false -> case ((Kind == 16) orelse
                                    (Kind == 56) orelse
                                    (Kind == 88) orelse
                                    (Kind == 104) orelse
                                    (Kind == 120) orelse
                                    (Kind == 136) orelse
                                    (Kind == 152) orelse
                                    (Kind == 184) orelse
                                    (Kind == 232) orelse
                                    (Kind == 248)) of
                                    true -> (Sz >= 16);
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Identifies internal runtime header kinds whose allocation is restricted to privileged modules.
xa_air_v_hdr_kind_priv_alloc_p(Kind) ->
    ((Kind == 24) orelse
        (Kind == 32) orelse
        (Kind == 168) orelse
        (Kind == 176) orelse
        (Kind == 200) orelse
        (Kind == 208) orelse
        (Kind == 232)).

%% Identifies header kinds with non-`val` payload fields that cannot be initialized solely via `l.alloc.fill`.
xa_air_v_hdr_kind_no_fill_p(Kind) ->
    case xa_air_v_hdr_kind_priv_alloc_p(Kind) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Kind == 120) orelse (Kind == 152))
    end.

%% Checks whether a byte range `[off, off + width)` overlaps any GC-traced `val` field for a header kind and size.
xa_air_v_hdr_range_hits_val_p(Kind, Hsz, Off, Width) ->
    End = (Off + Width),
    case (Kind == 8) of
        true -> ((Off < 24) andalso (End > 8));
        false -> case ((Kind == 24) orelse
            (Kind == 40) orelse
            (Kind == 120) orelse
            (Kind == 152) orelse
            (Kind == 176) orelse
            (Kind == 200)) of
            true -> ((Off < 16) andalso (End > 8));
            false -> case (Kind == 168) of
                true -> ((Off < 24) andalso (End > 16));
                false -> case (Kind == 32) of
                    true -> ((Off < Hsz) andalso (End > 32));
                    false -> case ((Kind == 104) orelse (Kind == 232)) of
                        true -> ((Off < Hsz) andalso (End > 16));
                        false -> nil
                    end
                end
            end
        end
    end.

%% Extracts the destination base-pointer operand from bulk, indexed, vector, or atomic write ops, or nil.
xa_air_v_write_base_op(Opstr, Args) ->
    case ((Opstr =:= "l.memset") orelse (Opstr =:= "l.memcpy")) of
        true -> case (is_list(Args) andalso Args =/= []) of
            true -> al_car(Args);
            false -> nil
        end;
        false -> case ((Opstr =:= "l.storex") orelse
            (Opstr =:= "v.store") orelse
            (Opstr =:= "l.cas") orelse
            (Opstr =:= "l.xadd") orelse
            (Opstr =:= "l.xchg")) of
            true -> Rem = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')) of
                true -> al_cdr(Args);
                false -> Args
            end,
            case (is_list(Rem) andalso Rem =/= []) of
                true -> al_car(Rem);
                false -> nil
            end;
            false -> nil
        end
    end.

%% Generates an 8-byte-stepped list of field byte offsets up to a size limit for init checking.
xa_air_v_seq_offs(Off, Lim, Acc) ->
    case (Off >= Lim) of
        true -> lists:reverse(Acc);
        false -> xa_air_v_seq_offs(al_wrap((Off + 8)), Lim, al_cons(Off, Acc))
    end.

%% Computes required val field offsets to initialize before l.tag (or fill-only for large variable objects).
xa_air_v_req_init_offsets(Hdr) ->
    case ((Hdr =:= nil orelse Hdr =:= []) orelse
        (not is_number(Hdr)) orelse
        (Hdr < 0) orelse
        (not (al_mod(Hdr, 8) == 0))) of
        true -> nil;
        false ->
            Kind = al_mod(Hdr, 256),
            Sz = al_div((Hdr - al_mod(Hdr, 256)), 256),
            case (Kind == 8) of
                true -> [8, 16];
                false -> case (Kind == 24) of
                    true -> [8];
                    false -> case (Kind == 40) of
                        true -> [8];
                        false -> case (Kind == 120) of
                            true -> [8];
                            false -> case (Kind == 152) of
                                true -> [8];
                                false -> case (Kind == 168) of
                                    true -> [16];
                                    false -> case (Kind == 176) of
                                        true -> [8];
                                        false -> case (Kind == 200) of
                                            true -> [8];
                                            false -> case (Kind == 32) of
                                                true -> case (Sz > 4096) of
                                                    true -> ['fill-only'];
                                                    false -> case (Sz >= 40) of
                                                        true -> xa_air_v_seq_offs(32, Sz, nil);
                                                        false -> nil
                                                    end
                                                end;
                                                false -> case ((Kind == 104) orelse (Kind == 232)) of
                                                    true -> case (Sz > 4096) of
                                                        true -> ['fill-only'];
                                                        false -> case (Sz >= 24) of
                                                            true -> xa_air_v_seq_offs(16, Sz, nil);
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
                end
            end
    end.

%% Verifies that every required val field offset of an l.alloc pointer was initialized before l.tag.
xa_air_v_check_req_offs(Req, Wmap, AnyP, Pname, FnName, BlkName, Src, Errs) ->
    case (al_truthy(AnyP) orelse (Req =:= nil orelse Req =:= [])) of
        true -> Errs;
        false -> case (al_car(Req) =:= 'fill-only') of
            true -> xa_air_v_push_err(
                Errs,
                FnName,
                BlkName,
                Src,
                ("Large variable-size val allocation " ++ (al_str(Pname) ++ " requires l.alloc.fill before l.tag"))
            );
            false -> Off = al_car(Req),
            case (not al_truthy(xa_sb_has_p(Off, Wmap))) of
                true ->
                    xa_air_v_check_req_offs(
                        al_cdr(Req),
                        Wmap,
                        AnyP,
                        Pname,
                        FnName,
                        BlkName,
                        Src,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat4(
                                "l.alloc ptr ",
                                al_str(Pname),
                                " missing val l.store init at offset ",
                                xa_cat3(al_str(Off), " before l.tag", "")
                            )
                        )
                    );
                false -> xa_air_v_check_req_offs(al_cdr(Req), Wmap, AnyP, Pname, FnName, BlkName, Src, Errs)
            end
        end
    end.

%% Emits diagnostics for any l.alloc pointers left untagged at a safepoint, catch edge, or exit.
xa_air_v_emit_untagged_errs(Keys, Untagged, MsgSfx, FnName, BlkName, Src, Errs) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Errs;
        false ->
            K = al_car(Keys),
            case (not al_truthy(xa_sb_has_p(K, Untagged))) of
                true -> xa_air_v_emit_untagged_errs(al_cdr(Keys), Untagged, MsgSfx, FnName, BlkName, Src, Errs);
                false ->
                    xa_air_v_emit_untagged_errs(
                        al_cdr(Keys),
                        Untagged,
                        MsgSfx,
                        FnName,
                        BlkName,
                        Src,
                        xa_air_v_push_err(Errs, FnName, BlkName, Src, xa_cat3("l.alloc result ", al_str(K), MsgSfx))
                    )
            end
    end.

%% Validates constant l.alloc/l.alloc.fill size alignment, header kind validity, and header/size agreement.
xa_air_v_check_alloc_imm_args(Opstr, Args, Valtbl, DataMap, PrivP, FnName, BlkName, Src, Errs) ->
    A0 = case (is_list(Args) andalso Args =/= []) of
        true -> al_nth(0, Args);
        false -> nil
    end,
    A1 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
        true -> al_nth(1, Args);
        false -> nil
    end,
    A2 = case ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_pairp(al_cdr(al_cdr(Args)))) of
        true -> al_nth(2, Args);
        false -> nil
    end,
    IsFill = (Opstr =:= "l.alloc.fill"),
    FillValP = case al_truthy(IsFill) of true -> xa_air_v_op_is_val_p(A2, Valtbl, DataMap); false -> nil end,
    HasSz = (xa_air_v_op_tag(A0) =:= 'imm-i'),
    Sz = case al_truthy(HasSz) of
        true -> xa_air_v_op_arg1(A0);
        false -> nil
    end,
    E1 = case (al_truthy(HasSz) andalso ((Sz < 8) orelse (not (al_mod(Sz, 8) == 0)))) of
        true ->
            xa_air_v_push_err(
                Errs,
                FnName,
                BlkName,
                Src,
                (Opstr ++ " constant size must be >= 8 and 8-byte aligned")
            );
        false -> Errs
    end,
    HasHdr = (xa_air_v_op_tag(A1) =:= 'imm-i'),
    Hdr = case al_truthy(HasHdr) of
        true -> xa_air_v_op_arg1(A1);
        false -> nil
    end,
    case (HasHdr =:= nil orelse HasHdr =:= []) of
        true -> case (PrivP =:= nil orelse PrivP =:= []) of
            true ->
                xa_air_v_push_err(
                    E1,
                    FnName,
                    BlkName,
                    Src,
                    (Opstr ++ " requires constant header in unprivileged mode")
                );
            false -> E1
        end;
        false -> case ((Hdr < 0) orelse (not (al_mod(Hdr, 8) == 0))) of
            true -> xa_air_v_push_err(
                E1,
                FnName,
                BlkName,
                Src,
                (Opstr ++ " constant header must be >= 0 and multiple of 8")
            );
            false -> Kind = al_mod(Hdr, 256),
            Hsz = al_div((Hdr - Kind), 256),
            Ea = case al_truthy(xa_air_v_hdr_kind_valid_p(Kind)) of
                true -> E1;
                false -> xa_air_v_push_err(E1, FnName, BlkName, Src, (Opstr ++ (" unknown header kind " ++ al_str(Kind))))
            end,
            Ea2 = case (al_truthy(xa_air_v_hdr_kind_valid_p(Kind)) andalso
                (not al_truthy(xa_air_v_hdr_kind_size_ok_p(Kind, Hsz)))) of
                true ->
                    xa_air_v_push_err(
                        Ea,
                        FnName,
                        BlkName,
                        Src,
                        xa_cat4(Opstr, " header kind ", al_str(Kind), (" invalid size " ++ al_str(Hsz)))
                    );
                false -> Ea
            end,
            Eb = case (al_truthy(HasSz) andalso (not (Hsz == Sz))) of
                true -> xa_air_v_push_err(
                    Ea2,
                    FnName,
                    BlkName,
                    Src,
                    xa_cat4(Opstr, " header size ", al_str(Hsz), (" does not match alloc size " ++ al_str(Sz)))
                );
                false -> case ((HasSz =:= nil orelse HasSz =:= []) andalso (PrivP =:= nil orelse PrivP =:= [])) of
                    true -> xa_air_v_push_err(
                        Ea2,
                        FnName,
                        BlkName,
                        Src,
                        (Opstr ++ " with constant header requires matching constant size")
                    );
                    false -> Ea2
                end
            end,
            Ec = case ((PrivP =:= nil orelse PrivP =:= []) andalso al_truthy(xa_air_v_hdr_kind_priv_alloc_p(Kind))) of
                true -> xa_air_v_push_err(
                    Eb,
                    FnName,
                    BlkName,
                    Src,
                    xa_cat4(Opstr, " on header kind ", al_str(Kind), " requires privileged module")
                );
                false -> case ((PrivP =:= nil orelse PrivP =:= []) andalso
                    al_truthy(IsFill) andalso
                    al_truthy(xa_air_v_hdr_kind_no_fill_p(Kind))) of
                    true -> xa_air_v_push_err(
                        Eb,
                        FnName,
                        BlkName,
                        Src,
                        ("l.alloc.fill not allowed on mixed-layout header kind " ++ al_str(Kind))
                    );
                    false -> Eb
                end
            end,
            case (al_truthy(IsFill) andalso
                (not al_truthy(FillValP)) andalso
                (al_truthy(xa_air_v_hdr_kind_has_val_p(Kind)) orelse
                    (not al_null(xa_air_v_req_init_offsets(Hdr))))) of
                true -> xa_air_v_push_err(
                    Ec,
                    FnName,
                    BlkName,
                    Src,
                    ("l.alloc.fill on GC-scanned header kind " ++ (al_str(Kind) ++ " requires tagged val fill operand"))
                );
                false -> case ((PrivP =:= nil orelse PrivP =:= []) andalso
                    al_truthy(IsFill) andalso
                    al_truthy(FillValP) andalso
                    (not al_truthy(xa_air_v_hdr_kind_has_val_p(Kind)))) of
                    true -> xa_air_v_push_err(
                        Ec,
                        FnName,
                        BlkName,
                        Src,
                        ("l.alloc.fill with tagged val fill not allowed on raw header kind " ++ al_str(Kind))
                    );
                    false -> Ec
                end
            end
        end
    end.

%% Validates writes to an untagged unprivileged allocation before `l.tag`, blocking header/OOB/raw-into-val stores.
xa_air_v_check_untagged_store(Opstr, Args, St, Valtbl, DataMap, PrivP, FnName, BlkName, Src, EmitP, Errs) ->
    Mops = xa_air_v_mem_operands(Args),
    Mty = al_nth(0, Mops),
    OffOp = al_nth(2, Mops),
    ValOp = al_nth(3, Mops),
    Vty = xa_air_v_op_type(ValOp, Valtbl),
    ValStoreOk = case ((Opstr =:= "l.store.wb") orelse
        (Mty =:= nil orelse Mty =:= []) orelse
        al_truthy(xa_air_v_type_is_p(Mty, "val"))) of
        true ->
            xa_air_v_op_is_val_p(ValOp, Valtbl, DataMap);
        false -> nil
    end,
    Hdr = al_car(St),
    Wmap = al_nth(1, St),
    Pref = al_nth(2, St),
    HasHdr = (is_number(Hdr) andalso (Hdr >= 0) andalso (al_mod(Hdr, 8) == 0)),
    Kind = case al_truthy(HasHdr) of
        true -> al_mod(Hdr, 256);
        false -> -1
    end,
    Hsz = case al_truthy(HasHdr) of
        true -> al_div((Hdr - Kind), 256);
        false -> 0
    end,
    Tb = case (not (Mty =:= nil orelse Mty =:= [])) of
        true -> xa_air_type_bytes(Mty);
        false -> case (not (Vty =:= nil orelse Vty =:= [])) of
            true -> xa_air_type_bytes(Vty);
            false -> 8
        end
    end,
    Sw = case (Tb > 0) of
        true -> Tb;
        false -> 8
    end,
    case (not (xa_air_v_op_tag(OffOp) =:= 'imm-i')) of
        true -> E1 = case (al_truthy(EmitP) andalso (PrivP =:= nil orelse PrivP =:= [])) of
            true ->
                xa_air_v_push_err(
                    Errs,
                    FnName,
                    BlkName,
                    Src,
                    (Opstr ++ " to untagged l.alloc ptr requires constant offset")
                );
            false -> Errs
        end,
        al_cons(St, E1);
        false -> Off = xa_air_v_op_arg1(OffOp),
        case ((PrivP =:= nil orelse PrivP =:= []) andalso
            al_truthy(HasHdr) andalso
            ((Off < 8) orelse ((Off + Sw) > Hsz))) of
            true -> E1_1 = case al_truthy(EmitP) of
                true ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        BlkName,
                        Src,
                        xa_cat4(Opstr, " to untagged l.alloc ptr offset ", al_str(Off), " out of payload bounds")
                    );
                false -> Errs
            end,
            al_cons(St, E1_1);
            false -> case (al_truthy(HasHdr) andalso al_truthy(xa_air_v_hdr_range_hits_val_p(Kind, Hsz, Off, Sw))) of
                true -> case (al_truthy(ValStoreOk) andalso (Sw == 8) andalso (al_mod(Off, 8) == 0)) of
                    true -> al_cons([Hdr, xa_sb_put(Off, true, Wmap), Pref], Errs);
                    false ->
                        E1_2 = case (al_truthy(EmitP) andalso (PrivP =:= nil orelse PrivP =:= [])) of
                            true ->
                                xa_air_v_push_err(
                                    Errs,
                                    FnName,
                                    BlkName,
                                    Src,
                                    xa_cat4(
                                        Opstr,
                                        " non-val or unaligned write to GC-scanned offset ",
                                        al_str(Off),
                                        " of untagged l.alloc ptr"
                                    )
                                );
                            false -> Errs
                        end,
                        al_cons([Hdr, xa_air_v_set_del(Off, Wmap), Pref], E1_2)
                end;
                false -> case ((PrivP =:= nil orelse PrivP =:= []) andalso
                    al_truthy(HasHdr) andalso
                    (Kind == 104) andalso
                    (Off < 16)) of
                    true -> case ((Off == 8) andalso
                        (Sw == 8) andalso
                        al_truthy(xa_air_v_type_is_p(Vty, "i64")) andalso
                        (xa_air_v_op_tag(ValOp) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(ValOp) >= 0) andalso
                        (xa_air_v_op_arg1(ValOp) =< al_div((Hsz - 16), 8))) of
                        true -> al_cons([Hdr, xa_sb_put('vec-len-ok', true, Wmap), Pref], Errs);
                        false ->
                            E1_3 = case al_truthy(EmitP) of
                                true ->
                                    xa_air_v_push_err(
                                        Errs,
                                        FnName,
                                        BlkName,
                                        Src,
                                        (Opstr ++ " to untagged vec length at offset 8 must be constant i64 in 0..(sz-16)/8")
                                    );
                                false -> Errs
                            end,
                            al_cons([Hdr, xa_air_v_set_del('vec-len-ok', Wmap), Pref], E1_3)
                    end;
                    false -> case al_truthy(ValStoreOk) of
                        true -> al_cons([Hdr, xa_sb_put(Off, true, Wmap), Pref], Errs);
                        false -> al_cons(St, Errs)
                    end
                end
            end
        end
    end.

%% Steps through one block tracking untagged `l.alloc` pointers and checking pre-`l.tag` init and safepoint safety.
xa_air_v_step_alloc_insts(Insts, I, N, Rstk, Untagged, Valtbl, DataMap, FnMap, PrivP, OrderedVars, EmitP, FnName, BlkName, Errs) ->
    case (I >= N) of
        true -> [Rstk, Untagged, Errs];
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Inst),
            Opstr = al_str(Op),
            Args = xa_air_inst_args(Inst),
            Dsts = xa_air_inst_dsts(Inst),
            Src = xa_air_inst_src(Inst),
            Flags = xa_air_v_op_flags(xa_air_op_info(Op)),
            SpP = xa_air_v_is_safepoint_p(Inst, FnMap, PrivP),
            case ((Opstr =:= "l.alloc") orelse (Opstr =:= "l.alloc.fill")) of
                true -> E0 = case al_truthy(EmitP) of
                    true -> xa_air_v_check_alloc_imm_args(Opstr, Args, Valtbl, DataMap, PrivP, FnName, BlkName, Src, Errs);
                    false -> Errs
                end,
                E1 = case (al_truthy(EmitP) andalso (al_len(Untagged) > 0)) of
                    true ->
                        xa_air_v_emit_untagged_errs(
                            OrderedVars,
                            Untagged,
                            " not tagged with l.tag before safepoint",
                            FnName,
                            BlkName,
                            Src,
                            E0
                        );
                    false -> E0
                end,
                U1 = case al_truthy(SpP) of
                    true -> #{};
                    false -> Untagged
                end,
                Hdr = case ((is_list(Args) andalso Args =/= []) andalso
                    al_pairp(al_cdr(Args)) andalso
                    (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i')) of
                    true -> xa_air_v_op_arg1(al_nth(1, Args));
                    false -> nil
                end,
                Prefilled = case (Opstr =:= "l.alloc.fill") of
                    true ->
                        case (is_list(Args) andalso Args =/= []) of
                            true ->
                                case al_pairp(al_cdr(Args)) of
                                    true ->
                                        case al_pairp(al_cdr(al_cdr(Args))) of
                                            true ->
                                                xa_air_v_op_is_val_p(al_nth(2, Args), Valtbl, DataMap);
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end,
                U2 = case (is_list(Dsts) andalso Dsts =/= []) of
                    true -> xa_sb_put(xa_air_v_dst_name(al_car(Dsts)), [Hdr, #{}, Prefilled], U1);
                    false -> U1
                end,
                xa_air_v_step_alloc_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Rstk,
                    U2,
                    Valtbl,
                    DataMap,
                    FnMap,
                    PrivP,
                    OrderedVars,
                    EmitP,
                    FnName,
                    BlkName,
                    E1
                );
                false -> case ((Opstr =:= "l.store") orelse
                    (Opstr =:= "l.store.vol") orelse
                    (Opstr =:= "l.store.rel") orelse
                    (Opstr =:= "l.store.sc") orelse
                    (Opstr =:= "l.store.wb")) of
                    true -> Mops = xa_air_v_mem_operands(Args),
                    BaseOp = al_nth(1, Mops),
                    Bnm = case (xa_air_v_op_tag(BaseOp) =:= var) of
                        true -> xa_air_v_op_arg1(BaseOp);
                        false -> nil
                    end,
                    St = case (Bnm =:= nil orelse Bnm =:= []) of
                        true -> nil;
                        false -> xa_sb_get_val(Bnm, Untagged)
                    end,
                    case (St =:= nil orelse St =:= []) of
                        true ->
                            xa_air_v_step_alloc_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Rstk,
                                Untagged,
                                Valtbl,
                                DataMap,
                                FnMap,
                                PrivP,
                                OrderedVars,
                                EmitP,
                                FnName,
                                BlkName,
                                Errs
                            );
                        false ->
                            Sr = xa_air_v_check_untagged_store(
                                Opstr,
                                Args,
                                St,
                                Valtbl,
                                DataMap,
                                PrivP,
                                FnName,
                                BlkName,
                                Src,
                                EmitP,
                                Errs
                            ),
                            U1_1 = xa_sb_put(Bnm, al_car(Sr), Untagged),
                            xa_air_v_step_alloc_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Rstk,
                                U1_1,
                                Valtbl,
                                DataMap,
                                FnMap,
                                PrivP,
                                OrderedVars,
                                EmitP,
                                FnName,
                                BlkName,
                                al_cdr(Sr)
                            )
                    end;
                    false -> case (Opstr =:= "l.tag") of
                        true -> POp = case (is_list(Args) andalso Args =/= []) of
                            true -> al_car(Args);
                            false -> nil
                        end,
                        TOp = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                            true -> al_nth(1, Args);
                            false -> nil
                        end,
                        Pname = case (xa_air_v_op_tag(POp) =:= var) of
                            true -> xa_air_v_op_arg1(POp);
                            false -> nil
                        end,
                        St_1 = case (Pname =:= nil orelse Pname =:= []) of
                            true -> nil;
                            false -> xa_sb_get_val(Pname, Untagged)
                        end,
                        E1_1 = case ((EmitP =:= nil orelse EmitP =:= []) orelse (St_1 =:= nil orelse St_1 =:= [])) of
                            true -> Errs;
                            false ->
                                Hdr_1 = al_car(St_1),
                                ETag = case (is_number(Hdr_1) andalso
                                    (Hdr_1 >= 0) andalso
                                    (al_mod(Hdr_1, 8) == 0) andalso
                                    (xa_air_v_op_tag(TOp) =:= 'imm-i')) of
                                    true ->
                                        Kind = al_mod(Hdr_1, 256),
                                        ExpTg = xa_air_v_hdr_kind_tag(Kind),
                                        GotTg = xa_air_v_op_arg1(TOp),
                                        case (GotTg == ExpTg) of
                                            true -> Errs;
                                            false ->
                                                xa_air_v_push_err(
                                                    Errs,
                                                    FnName,
                                                    BlkName,
                                                    Src,
                                                    xa_cat5(
                                                        "l.tag tag ",
                                                        al_str(GotTg),
                                                        " does not match header kind ",
                                                        al_str(Kind),
                                                        (" (expected " ++ (al_str(ExpTg) ++ ")"))
                                                    )
                                                )
                                        end;
                                    false -> Errs
                                end,
                                EVlen = case ((PrivP =:= nil orelse PrivP =:= []) andalso
                                    is_number(Hdr_1) andalso
                                    (Hdr_1 >= 0) andalso
                                    (al_mod(Hdr_1, 8) == 0) andalso
                                    (al_mod(Hdr_1, 256) == 104) andalso
                                    (not al_truthy(xa_sb_has_p('vec-len-ok', al_nth(1, St_1))))) of
                                    true ->
                                        xa_air_v_push_err(
                                            ETag,
                                            FnName,
                                            BlkName,
                                            Src,
                                            ("vec allocation " ++ (al_str(Pname) ++ " missing valid i64 length store at offset 8 before l.tag"))
                                        );
                                    false -> ETag
                                end,
                                Req = case al_truthy(al_nth(2, St_1)) of
                                    true -> nil;
                                    false -> xa_air_v_req_init_offsets(Hdr_1)
                                end,
                                xa_air_v_check_req_offs(Req, al_nth(1, St_1), al_nth(2, St_1), Pname, FnName, BlkName, Src, EVlen)
                        end,
                        U1_2 = case (Pname =:= nil orelse Pname =:= []) of
                            true -> Untagged;
                            false -> xa_air_v_set_del(Pname, Untagged)
                        end,
                        xa_air_v_step_alloc_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Rstk,
                            U1_2,
                            Valtbl,
                            DataMap,
                            FnMap,
                            PrivP,
                            OrderedVars,
                            EmitP,
                            FnName,
                            BlkName,
                            E1_1
                        );
                        false -> Wbase = case (al_truthy(EmitP) andalso (PrivP =:= nil orelse PrivP =:= [])) of
                            true -> xa_air_v_write_base_op(Opstr, Args);
                            false -> nil
                        end,
                        E0_1 = case ((not (Wbase =:= nil orelse Wbase =:= [])) andalso
                            (xa_air_v_op_tag(Wbase) =:= var) andalso
                            al_truthy(xa_sb_has_p(xa_air_v_op_arg1(Wbase), Untagged))) of
                            true ->
                                xa_air_v_push_err(
                                    Errs,
                                    FnName,
                                    BlkName,
                                    Src,
                                    xa_cat3("Illegal ", Opstr, " on untagged l.alloc ptr before l.tag")
                                );
                            false -> Errs
                        end,
                        IsCe = ((not ((Flags band 128) =:= 0)) orelse (Opstr =:= "h.catch.enter")),
                        InCatch = (not al_null(xa_air_v_stack_catch_frame(Rstk))),
                        IsCatchCall = case al_truthy(InCatch) of true -> xa_air_v_any_call_op_p(Opstr); false -> nil end,
                        E1_2 = case (al_truthy(EmitP) andalso
                            (al_truthy(SpP) orelse al_truthy(IsCe) orelse al_truthy(IsCatchCall)) andalso
                            (al_len(Untagged) > 0)) of
                            true ->
                                xa_air_v_emit_untagged_errs(
                                    OrderedVars,
                                    Untagged,
                                    case (al_truthy(IsCe) orelse al_truthy(IsCatchCall)) of
                                        true -> " not tagged with l.tag before catch handler edge";
                                        false -> " not tagged with l.tag before safepoint"
                                    end,
                                    FnName,
                                    BlkName,
                                    Src,
                                    E0_1
                                );
                            false -> E0_1
                        end,
                        Nr = case al_truthy(IsCe) of
                            true -> al_cons(['catch', nil, 0, 0], Rstk);
                            false -> case ((not ((Flags band 256) =:= 0)) orelse (Opstr =:= "h.catch.exit")) of
                                true -> case ((is_list(Rstk) andalso Rstk =/= []) andalso
                                    al_pairp(al_car(Rstk)) andalso
                                    (al_car(al_car(Rstk)) =:= 'catch')) of
                                    true -> al_cdr(Rstk);
                                    false -> Rstk
                                end;
                                false -> case ((not ((Flags band 32) =:= 0)) orelse (Opstr =:= "h.arena.enter")) of
                                    true -> al_cons(arena, Rstk);
                                    false -> case ((not ((Flags band 64) =:= 0)) orelse (Opstr =:= "h.arena.exit")) of
                                        true -> case ((is_list(Rstk) andalso Rstk =/= []) andalso (al_car(Rstk) =:= arena)) of
                                            true -> al_cdr(Rstk);
                                            false -> Rstk
                                        end;
                                        false -> Rstk
                                    end
                                end
                            end
                        end,
                        U1_3 = case al_truthy(SpP) of
                            true -> #{};
                            false -> xa_air_v_set_del_dsts(Dsts, Untagged)
                        end,
                        xa_air_v_step_alloc_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Nr,
                            U1_3,
                            Valtbl,
                            DataMap,
                            FnMap,
                            PrivP,
                            OrderedVars,
                            EmitP,
                            FnName,
                            BlkName,
                            E1_2
                        )
                    end
                end
            end
    end.

%% Intersects two initialized-offset maps so only offsets written on all incoming paths stay proven.
xa_air_v_alloc_merge_wmap_loop(Offs, W1, W2, Acc) ->
    case (Offs =:= nil orelse Offs =:= []) of
        true -> Acc;
        false ->
            Off = al_car(Offs),
            case (al_truthy(xa_sb_has_p(Off, W1)) andalso al_truthy(xa_sb_has_p(Off, W2))) of
                true -> xa_air_v_alloc_merge_wmap_loop(al_cdr(Offs), W1, W2, xa_sb_put(Off, true, Acc));
                false -> xa_air_v_alloc_merge_wmap_loop(al_cdr(Offs), W1, W2, Acc)
            end
    end.

%% Tests equality between two initialized-offset sets for allocation dataflow convergence.
xa_air_v_alloc_wmap_eq_p(W1, W2) ->
    N1 = al_len(W1),
    N2 = al_len(W2),
    case (not (N1 =:= N2)) of
        true -> nil;
        false -> case (N1 =:= 0) of
            true -> true;
            false -> (al_len(xa_air_v_alloc_merge_wmap_loop(maps:keys(W1), W1, W2, #{})) =:= N1)
        end
    end.

%% Merges two (hdr wmap prefilled) tracking records for the same untagged allocation at a CFG join.
xa_air_v_alloc_merge_one(St1, St2) ->
    Hdr = case (al_car(St1) =:= al_car(St2)) of
        true -> al_car(St1);
        false -> nil
    end,
    W1 = al_nth(1, St1),
    W2 = al_nth(1, St2),
    W = xa_air_v_alloc_merge_wmap_loop(maps:keys(W1), W1, W2, #{}),
    Anyp = case al_truthy(al_nth(2, St1)) of true -> al_nth(2, St2); false -> nil end,
    [Hdr, W, Anyp].

%% Joins two untagged-allocation maps at a merge point, combining records for shared pointers.
xa_air_v_alloc_merge_loop(Keys, U1, U2, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            S1 = xa_sb_get_val(K, U1),
            S2 = xa_sb_get_val(K, U2),
            case ((S1 =:= nil orelse S1 =:= []) andalso (S2 =:= nil orelse S2 =:= [])) of
                true -> xa_air_v_alloc_merge_loop(al_cdr(Keys), U1, U2, Acc);
                false -> case (S1 =:= nil orelse S1 =:= []) of
                    true -> xa_air_v_alloc_merge_loop(al_cdr(Keys), U1, U2, xa_sb_put(K, S2, Acc));
                    false -> case (S2 =:= nil orelse S2 =:= []) of
                        true -> xa_air_v_alloc_merge_loop(al_cdr(Keys), U1, U2, xa_sb_put(K, S1, Acc));
                        false -> xa_air_v_alloc_merge_loop(al_cdr(Keys), U1, U2, xa_sb_put(K, xa_air_v_alloc_merge_one(S1, S2), Acc))
                    end
                end
            end
    end.

%% Checks key-by-key equality between two untagged-allocation tracking maps of equal size.
xa_air_v_alloc_eq_loop(Keys, U1, U2) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> true;
        false ->
            K = al_car(Keys),
            S1 = xa_sb_get_val(K, U1),
            S2 = xa_sb_get_val(K, U2),
            case ((S1 =:= nil orelse S1 =:= []) andalso (S2 =:= nil orelse S2 =:= [])) of
                true -> xa_air_v_alloc_eq_loop(al_cdr(Keys), U1, U2);
                false -> case ((S1 =:= nil orelse S1 =:= []) orelse (S2 =:= nil orelse S2 =:= [])) of
                    true -> nil;
                    false -> case ((al_car(S1) =:= al_car(S2)) andalso
                        (al_nth(2, S1) =:= al_nth(2, S2)) andalso
                        al_truthy(xa_air_v_alloc_wmap_eq_p(al_nth(1, S1), al_nth(1, S2)))) of
                        true -> xa_air_v_alloc_eq_loop(al_cdr(Keys), U1, U2);
                        false -> nil
                    end
                end
            end
    end.

%% Tests whether two untagged-allocation maps are identical for fixpoint termination.
xa_air_v_alloc_eq_p(U1, U2, OrderedVars) ->
    N1 = case (U1 =:= nil orelse U1 =:= []) of
        true -> 0;
        false -> al_len(U1)
    end,
    N2 = case (U2 =:= nil orelse U2 =:= []) of
        true -> 0;
        false -> al_len(U2)
    end,
    case (not (N1 =:= N2)) of
        true -> nil;
        false -> case (N1 =:= 0) of
            true -> true;
            false -> xa_air_v_alloc_eq_loop(maps:keys(U1), U1, U2)
        end
    end.

%% Transfers untagged-allocation tracking state from CFG edge arguments into successor block parameters.
xa_air_v_alloc_edge_params(ArgOps, Params, Uout, Acc) ->
    case ((ArgOps =:= nil orelse ArgOps =:= []) orelse (Params =:= nil orelse Params =:= [])) of
        true -> Acc;
        false ->
            Aop = al_car(ArgOps),
            Pname = xa_air_v_param_name(al_car(Params)),
            case (xa_air_v_op_tag(Aop) =:= var) of
                true ->
                    St = xa_sb_get_val(xa_air_v_op_arg1(Aop), Uout),
                    case (St =:= nil orelse St =:= []) of
                        true -> xa_air_v_alloc_edge_params(al_cdr(ArgOps), al_cdr(Params), Uout, Acc);
                        false -> xa_air_v_alloc_edge_params(al_cdr(ArgOps), al_cdr(Params), Uout, xa_sb_put(Pname, St, Acc))
                    end;
                false -> xa_air_v_alloc_edge_params(al_cdr(ArgOps), al_cdr(Params), Uout, Acc)
            end
    end.

%% Propagates untagged-allocation tracking across outgoing CFG edges, enqueuing successors on changes.
xa_air_v_alloc_prop_edges(Edges, Uout, Blocks, UinM, Wl, InWl, OrderedVars) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> [UinM, Wl, InWl];
        false ->
            Ed = al_car(Edges),
            Tb = al_car(Ed),
            ArgOps = al_nth(1, Ed),
            Tparams = xa_air_blk_params(xa_air_v_blk_at(Blocks, Tb)),
            Uclean = xa_air_v_set_del_params(Tparams, Uout),
            EdgeU = xa_air_v_alloc_edge_params(ArgOps, Tparams, Uout, Uclean),
            OldH = xa_sb_get(Tb, UinM),
            NewU = case (OldH =:= nil orelse OldH =:= []) of
                true -> EdgeU;
                false -> case (al_null(al_cdr(OldH)) orelse (al_len(al_cdr(OldH)) =:= 0)) of
                    true -> EdgeU;
                    false -> case ((EdgeU =:= nil orelse EdgeU =:= []) orelse (al_len(EdgeU) =:= 0)) of
                        true -> al_cdr(OldH);
                        false -> xa_air_v_alloc_merge_loop(maps:keys(EdgeU), al_cdr(OldH), EdgeU, al_cdr(OldH))
                    end
                end
            end,
            Changed = ((OldH =:= nil orelse OldH =:= []) orelse
                (not al_truthy(xa_air_v_alloc_eq_p(al_cdr(OldH), NewU, OrderedVars)))),
            Wp = case al_truthy(Changed) of
                true -> xa_air_v_wl_push(Tb, Wl, InWl);
                false -> al_cons(Wl, InWl)
            end,
            xa_air_v_alloc_prop_edges(
                al_cdr(Edges),
                Uout,
                Blocks,
                xa_sb_put(Tb, NewU, UinM),
                al_car(Wp),
                al_cdr(Wp),
                OrderedVars
            )
    end.

%% Forward fixpoint dataflow tracking untagged l.alloc pointers and initialized offsets across blocks.
xa_air_v_alloc_df_loop(Wl, InWl, Blocks, Blkidx, RstackM, UinM, Valtbl, DataMap, FnMap, PrivP, OrderedVars) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> UinM;
        false ->
            B = al_car(Wl),
            RemWl = al_cdr(Wl),
            RemIwl = xa_air_v_set_del(B, InWl),
            Rh = xa_sb_get(B, RstackM),
            Rstk = case (Rh =:= nil orelse Rh =:= []) of
                true -> nil;
                false -> al_cdr(Rh)
            end,
            Blk = xa_air_v_blk_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ui = begin
                H = xa_sb_get(B, UinM),
                case (H =:= nil orelse H =:= []) of
                    true -> #{};
                    false -> al_cdr(H)
                end
            end,
            Sres = xa_air_v_step_alloc_insts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                Rstk,
                Ui,
                Valtbl,
                DataMap,
                FnMap,
                PrivP,
                OrderedVars,
                nil,
                nil,
                nil,
                nil
            ),
            Uout = al_nth(1, Sres),
            Term = xa_air_blk_term(Blk),
            Tedges = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_v_term_edges_loop(xa_air_term_args(Term), Blkidx, nil)
            end,
            R1 = xa_air_v_alloc_prop_edges(Tedges, Uout, Blocks, UinM, RemWl, RemIwl, OrderedVars),
            xa_air_v_alloc_df_loop(
                al_nth(1, R1),
                al_nth(2, R1),
                Blocks,
                Blkidx,
                RstackM,
                al_car(R1),
                Valtbl,
                DataMap,
                FnMap,
                PrivP,
                OrderedVars
            )
    end.

%% Identifies function-exiting terminators (ret, trap, h.catch-ret, tailcalls) where untagged allocs are forbidden.
xa_air_v_alloc_exit_term_p(Top) ->
    case (Top =:= "ret") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Top =:= "trap") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Top =:= "h.catch-ret") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            xa_air_v_tailcall_op_p(Top)
                    end
            end
    end.

%% Emits final allocation-initialization and untagged-pointer diagnostics across all blocks.
xa_air_v_alloc_emit_blks(Blocks, B, Nb, RpoNum, RstackM, UinM, Valtbl, DataMap, FnMap, PrivP, OrderedVars, FnName, Errs) ->
    case (B >= Nb) of
        true -> Errs;
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Insts = xa_air_blk_insts(Blk),
            Rh = xa_sb_get(B, RstackM),
            Rstk = case (Rh =:= nil orelse Rh =:= []) of
                true -> nil;
                false -> al_cdr(Rh)
            end,
            Ui = case (not al_truthy(xa_sb_has_p(B, RpoNum))) of
                true -> #{};
                false ->
                    H = xa_sb_get(B, UinM),
                    case (H =:= nil orelse H =:= []) of
                        true -> #{};
                        false -> al_cdr(H)
                    end
            end,
            Sres = xa_air_v_step_alloc_insts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                Rstk,
                Ui,
                Valtbl,
                DataMap,
                FnMap,
                PrivP,
                OrderedVars,
                true,
                FnName,
                Bname,
                Errs
            ),
            Uout = al_nth(1, Sres),
            E1 = al_nth(2, Sres),
            Term = xa_air_blk_term(Blk),
            case ((not (Term =:= nil orelse Term =:= [])) andalso
                al_truthy(xa_air_v_alloc_exit_term_p(al_str(xa_air_term_op(Term)))) andalso
                (al_len(Uout) > 0)) of
                true ->
                    xa_air_v_alloc_emit_blks(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        RpoNum,
                        RstackM,
                        UinM,
                        Valtbl,
                        DataMap,
                        FnMap,
                        PrivP,
                        OrderedVars,
                        FnName,
                        xa_air_v_emit_untagged_errs(
                            OrderedVars,
                            Uout,
                            (" not tagged with l.tag before " ++ al_str(xa_air_term_op(Term))),
                            FnName,
                            Bname,
                            xa_air_term_src(Term),
                            E1
                        )
                    );
                false ->
                    xa_air_v_alloc_emit_blks(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        RpoNum,
                        RstackM,
                        UinM,
                        Valtbl,
                        DataMap,
                        FnMap,
                        PrivP,
                        OrderedVars,
                        FnName,
                        E1
                    )
            end
    end.

%% Seeds the entry block's Rule P1 live-pointer set with any ptr-typed function or entry-block parameters.
xa_air_v_seed_ptr_params(Params, Valtbl, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            P = al_car(Params),
            Nm = xa_air_v_param_name(P),
            Ty = xa_air_v_param_type(P),
            Vty = xa_air_v_val_type(Nm, Valtbl),
            Nacc = case (al_truthy(xa_air_v_type_is_p(Ty, "ptr")) orelse al_truthy(xa_air_v_type_is_p(Vty, "ptr"))) of
                true -> xa_sb_put(Nm, true, Acc);
                false -> Acc
            end,
            xa_air_v_seed_ptr_params(al_cdr(Params), Valtbl, Nacc)
    end.

%% Runs Rule P1 safepoint checking and/or l.alloc -> init -> l.tag verification as gated by flags.
xa_air_v_check_p1_and_alloc_ext(Fn, RpoNum, RstackM, DataMap, FnMap, PrivP, OrderedVars, DoP1, DoAlloc, Errs) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blocks),
    Blkidx = xa_air_fn_blkidx(Fn),
    Valtbl = xa_air_fn_valtbl(Fn),
    FnName = xa_air_fn_name(Fn),
    E1 = case (DoP1 =:= nil orelse DoP1 =:= []) of
        true -> Errs;
        false ->
            P1B0In0 = xa_air_v_seed_ptr_params(xa_air_fn_params(Fn), Valtbl, #{}),
            P1B0In = case (Nb > 0) of
                true -> xa_air_v_seed_ptr_params(xa_air_blk_params(xa_air_v_blk_at(Blocks, 0)), Valtbl, P1B0In0);
                false -> P1B0In0
            end,
            P1res = xa_air_v_p1_df_loop(
                [0],
                xa_sb_put(0, true, #{}),
                Blocks,
                Blkidx,
                RstackM,
                xa_sb_put(0, P1B0In, #{}),
                xa_sb_put(0, #{}, #{}),
                FnMap,
                PrivP,
                OrderedVars
            ),
            xa_air_v_p1_emit_blks(
                Blocks,
                0,
                Nb,
                RpoNum,
                RstackM,
                al_car(P1res),
                al_cdr(P1res),
                Blkidx,
                FnMap,
                PrivP,
                OrderedVars,
                FnName,
                Errs
            )
    end,
    case (DoAlloc =:= nil orelse DoAlloc =:= []) of
        true -> E1;
        false ->
            UinM = xa_air_v_alloc_df_loop(
                [0],
                xa_sb_put(0, true, #{}),
                Blocks,
                Blkidx,
                RstackM,
                xa_sb_put(0, #{}, #{}),
                Valtbl,
                DataMap,
                FnMap,
                PrivP,
                OrderedVars
            ),
            xa_air_v_alloc_emit_blks(
                Blocks,
                0,
                Nb,
                RpoNum,
                RstackM,
                UinM,
                Valtbl,
                DataMap,
                FnMap,
                PrivP,
                OrderedVars,
                FnName,
                E1
            )
    end.

%% Runs both Rule P1 and allocation-lifecycle verification unconditionally on a function.
xa_air_v_check_p1_and_alloc(Fn, RpoNum, RstackM, FnMap, PrivP, OrderedVars, Errs) ->
    xa_air_v_check_p1_and_alloc_ext(
        Fn,
        RpoNum,
        RstackM,
        #{},
        FnMap,
        PrivP,
        OrderedVars,
        true,
        true,
        Errs
    ).

%% Tests whether an SSA variable or its h.refine root has been consumed by an in-place reuse op.
xa_air_v_var_consumed_p(Vn, Consumed, Valtbl, Blocks) ->
    Root = xa_air_v_refine_root(Vn, Valtbl, Blocks, #{}, 0),
    case xa_sb_has_p(Vn, Consumed) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_sb_has_p(Root, Consumed)
    end.

%% Emits diagnostics when an instruction or terminator reads a value already consumed by a reuse op.
xa_air_v_check_consumed_vars(Vars, Consumed, Valtbl, Blocks, EmitP, FnName, BlkName, Src, Errs) ->
    case ((EmitP =:= nil orelse EmitP =:= []) orelse (Vars =:= nil orelse Vars =:= [])) of
        true -> Errs;
        false ->
            Vn = al_car(Vars),
            case al_null(xa_air_v_var_consumed_p(Vn, Consumed, Valtbl, Blocks)) of
                true ->
                    xa_air_v_check_consumed_vars(
                        al_cdr(Vars),
                        Consumed,
                        Valtbl,
                        Blocks,
                        EmitP,
                        FnName,
                        BlkName,
                        Src,
                        Errs
                    );
                false ->
                    xa_air_v_check_consumed_vars(
                        al_cdr(Vars),
                        Consumed,
                        Valtbl,
                        Blocks,
                        EmitP,
                        FnName,
                        BlkName,
                        Src,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            ("Use of consumed value " ++ (al_str(Vn) ++ " after reuse op"))
                        )
                    )
            end
    end.

%% Increments root SSA use counts for each variable operand after resolving through h.refine chains.
xa_air_v_inc_use_vars(Vars, Valtbl, Blocks, UsesM) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> UsesM;
        false ->
            Root = xa_air_v_refine_root(al_car(Vars), Valtbl, Blocks, #{}, 0),
            Cur = xa_sb_get_val(Root, UsesM),
            Nuses = xa_sb_put(
                Root,
                case (Cur =:= nil orelse Cur =:= []) of
                    true -> 1;
                    false -> al_wrap((Cur + 1))
                end,
                UsesM
            ),
            xa_air_v_inc_use_vars(al_cdr(Vars), Valtbl, Blocks, Nuses)
    end.

%% Tallies non-h.refine root SSA uses across all instructions in a block for single-use uniqueness checks.
xa_air_v_count_uses_insts(Insts, I, N, Valtbl, Blocks, UsesM) ->
    case (I >= N) of
        true -> UsesM;
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Opstr = al_str(xa_air_inst_op(Inst)),
            Nuses = case (Opstr =:= "h.refine") of
                true -> UsesM;
                false -> xa_air_v_inc_use_vars(xa_air_v_inst_vars(Inst), Valtbl, Blocks, UsesM)
            end,
            xa_air_v_count_uses_insts(Insts, al_wrap((I + 1)), N, Valtbl, Blocks, Nuses)
    end.

%% Computes total root SSA use counts across all blocks' instructions and terminators in a function.
xa_air_v_count_fn_uses(Blocks, B, Nb, Valtbl, UsesM) ->
    case (B >= Nb) of
        true -> UsesM;
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            U1 = xa_air_v_count_uses_insts(Insts, 0, xa_air_v_ninsts(Insts), Valtbl, Blocks, UsesM),
            Term = xa_air_blk_term(Blk),
            U2 = case (Term =:= nil orelse Term =:= []) of
                true -> U1;
                false -> xa_air_v_inc_use_vars(xa_air_v_term_vars(Term), Valtbl, Blocks, U1)
            end,
            xa_air_v_count_fn_uses(Blocks, al_wrap((B + 1)), Nb, Valtbl, U2)
    end.

%% Verifies consuming reuse ops (unique non-constant single-use operand, no same-inst reuse) and tracks consumed roots.
xa_air_v_step_consume_insts(Insts, I, N, Rstk, Consumed, Valtbl, Blocks, Blkidx, UsesM, EmitP, FnName, BlkName, Errs, Houts) ->
    case (I >= N) of
        true -> [Rstk, Consumed, Errs, Houts];
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Inst),
            Opstr = al_str(Op),
            Flags = xa_air_v_op_flags(xa_air_op_info(Op)),
            Args = xa_air_inst_args(Inst),
            Dsts = xa_air_inst_dsts(Inst),
            Src = xa_air_inst_src(Inst),
            E1 = xa_air_v_check_consumed_vars(
                xa_air_v_inst_vars(Inst),
                Consumed,
                Valtbl,
                Blocks,
                EmitP,
                FnName,
                BlkName,
                Src,
                Errs
            ),
            IsCons = xa_air_v_is_consuming_p(Inst),
            Cargs = case (((Opstr =:= "call.rt") orelse
                    (Opstr =:= "tailcall.rt") orelse
                    (Opstr =:= "call") orelse
                    (Opstr =:= "call.u") orelse
                    (Opstr =:= "tailcall")) andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                true -> al_cdr(Args);
                false -> Args
            end,
            E2 = case (al_truthy(EmitP) andalso al_truthy(IsCons)) of
                true ->
                    case ((is_list(Cargs) andalso Cargs =/= []) andalso (xa_air_v_op_tag(al_car(Cargs)) =:= var)) of
                        true ->
                            Xnm = xa_air_v_op_arg1(al_car(Cargs)),
                            Ea = case (al_truthy(xa_air_v_chain_has_fact_loop(Xnm, "unique", Valtbl, Blocks, #{}, 0)) andalso
                                al_null(xa_air_v_val_const_origin_loop(Xnm, Valtbl, Blocks, #{}, 0))) of
                                true -> E1;
                                false ->
                                    xa_air_v_push_err(
                                        E1,
                                        FnName,
                                        BlkName,
                                        Src,
                                        ("Consuming reuse op requires unique non-constant operand on " ++ al_str(Xnm))
                                    )
                            end,
                            RestVars = xa_air_v_collect_vars_wl(al_cdr(Cargs), nil),
                            Eb = case al_truthy(xa_air_v_in_list_p(Xnm, RestVars)) of
                                true ->
                                    xa_air_v_push_err(
                                        Ea,
                                        FnName,
                                        BlkName,
                                        Src,
                                        ("Consumed value " ++ (al_str(Xnm) ++ " reused in same instruction args"))
                                    );
                                false -> Ea
                            end,
                            Root = xa_air_v_refine_root(Xnm, Valtbl, Blocks, #{}, 0),
                            Uc = begin
                                U = xa_sb_get_val(Root, UsesM),
                                case (U =:= nil orelse U =:= []) of
                                    true -> 0;
                                    false -> U
                                end
                            end,
                            case (Uc > 1) of
                                true ->
                                    xa_air_v_push_err(
                                        Eb,
                                        FnName,
                                        BlkName,
                                        Src,
                                        ("Consuming reuse op requires single-use unique operand on " ++ (al_str(Xnm) ++ (" (uses=" ++ (al_str(Uc) ++ ")"))))
                                    );
                                false -> Eb
                            end;
                        false -> xa_air_v_push_err(E1, FnName, BlkName, Src, "Consuming reuse op requires var as first operand")
                    end;
                false -> E1
            end,
            C1 = xa_air_v_set_del_dsts(Dsts, Consumed),
            C2 = case (al_truthy(IsCons) andalso
                (is_list(Cargs) andalso Cargs =/= []) andalso
                (xa_air_v_op_tag(al_car(Cargs)) =:= var)) of
                true ->
                    Xnm_1 = xa_air_v_op_arg1(al_car(Cargs)),
                    Root_1 = xa_air_v_refine_root(Xnm_1, Valtbl, Blocks, #{}, 0),
                    xa_sb_put(Root_1, true, xa_sb_put(Xnm_1, true, C1));
                false -> C1
            end,
            Cf = xa_air_v_stack_catch_frame(Rstk),
            Nh1 = case ((not (Cf =:= nil orelse Cf =:= [])) andalso
                (not al_null(al_nth(1, Cf))) andalso
                al_truthy(xa_air_v_any_call_op_p(Opstr))) of
                true -> al_cons([[[al_nth(1, Cf), nil, true]], C2], Houts);
                false -> Houts
            end,
            case ((not ((Flags band 128) =:= 0)) orelse (Opstr =:= "h.catch.enter")) of
                true -> Hes = xa_air_v_inst_handler_edges_args(Args, Blkidx, nil),
                Hid = case (is_list(Hes) andalso Hes =/= []) of
                    true -> al_car(al_car(Hes));
                    false -> nil
                end,
                xa_air_v_step_consume_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    al_cons(['catch', Hid, 0, 0], Rstk),
                    C2,
                    Valtbl,
                    Blocks,
                    Blkidx,
                    UsesM,
                    EmitP,
                    FnName,
                    BlkName,
                    E2,
                    al_cons([Hes, C2], Nh1)
                );
                false -> case ((not ((Flags band 256) =:= 0)) orelse (Opstr =:= "h.catch.exit")) of
                    true -> Nr = case ((is_list(Rstk) andalso Rstk =/= []) andalso
                        al_pairp(al_car(Rstk)) andalso
                        (al_car(al_car(Rstk)) =:= 'catch')) of
                        true -> al_cdr(Rstk);
                        false -> Rstk
                    end,
                    xa_air_v_step_consume_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Nr,
                        C2,
                        Valtbl,
                        Blocks,
                        Blkidx,
                        UsesM,
                        EmitP,
                        FnName,
                        BlkName,
                        E2,
                        Nh1
                    );
                    false -> case ((not ((Flags band 32) =:= 0)) orelse (Opstr =:= "h.arena.enter")) of
                        true -> xa_air_v_step_consume_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_cons(arena, Rstk),
                            C2,
                            Valtbl,
                            Blocks,
                            Blkidx,
                            UsesM,
                            EmitP,
                            FnName,
                            BlkName,
                            E2,
                            Nh1
                        );
                        false -> case ((not ((Flags band 64) =:= 0)) orelse (Opstr =:= "h.arena.exit")) of
                            true -> Nr_1 = case ((is_list(Rstk) andalso Rstk =/= []) andalso (al_car(Rstk) =:= arena)) of
                                true -> al_cdr(Rstk);
                                false -> Rstk
                            end,
                            xa_air_v_step_consume_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Nr_1,
                                C2,
                                Valtbl,
                                Blocks,
                                Blkidx,
                                UsesM,
                                EmitP,
                                FnName,
                                BlkName,
                                E2,
                                Nh1
                            );
                            false -> xa_air_v_step_consume_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Rstk,
                                C2,
                                Valtbl,
                                Blocks,
                                Blkidx,
                                UsesM,
                                EmitP,
                                FnName,
                                BlkName,
                                E2,
                                Nh1
                            )
                        end
                    end
                end
            end
    end.

%% Propagates consumed-value status from CFG edge arguments to successor block parameters.
xa_air_v_consume_edge_params(ArgOps, Params, Cout, Valtbl, Blocks, Acc) ->
    case ((ArgOps =:= nil orelse ArgOps =:= []) orelse (Params =:= nil orelse Params =:= [])) of
        true -> Acc;
        false ->
            Aop = al_car(ArgOps),
            Pname = xa_air_v_param_name(al_car(Params)),
            case ((xa_air_v_op_tag(Aop) =:= var) andalso
                al_truthy(xa_air_v_var_consumed_p(xa_air_v_op_arg1(Aop), Cout, Valtbl, Blocks))) of
                true ->
                    xa_air_v_consume_edge_params(
                        al_cdr(ArgOps),
                        al_cdr(Params),
                        Cout,
                        Valtbl,
                        Blocks,
                        xa_sb_put(Pname, true, Acc)
                    );
                false -> xa_air_v_consume_edge_params(al_cdr(ArgOps), al_cdr(Params), Cout, Valtbl, Blocks, Acc)
            end
    end.

%% Propagates the may-be-consumed value set along outgoing CFG edges, enqueuing successors on growth.
xa_air_v_consume_prop(Edges, Cout, Blocks, CinM, Wl, InWl, Valtbl, OrderedVars) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> [CinM, Wl, InWl];
        false ->
            Ed = al_car(Edges),
            Tb = al_car(Ed),
            ArgOps = al_nth(1, Ed),
            Tparams = xa_air_blk_params(xa_air_v_blk_at(Blocks, Tb)),
            Cclean = xa_air_v_set_del_params(Tparams, Cout),
            EdgeC = xa_air_v_consume_edge_params(ArgOps, Tparams, Cout, Valtbl, Blocks, Cclean),
            OldH = xa_sb_get(Tb, CinM),
            NewC = case (OldH =:= nil orelse OldH =:= []) of
                true -> EdgeC;
                false -> xa_air_v_set_union(al_cdr(OldH), EdgeC, OrderedVars)
            end,
            Changed = case (OldH =:= nil orelse OldH =:= []) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_v_set_grew_p(al_cdr(OldH), NewC)
            end,
            Wp = case al_truthy(Changed) of
                true -> xa_air_v_wl_push(Tb, Wl, InWl);
                false -> al_cons(Wl, InWl)
            end,
            xa_air_v_consume_prop(
                al_cdr(Edges),
                Cout,
                Blocks,
                xa_sb_put(Tb, NewC, CinM),
                al_car(Wp),
                al_cdr(Wp),
                Valtbl,
                OrderedVars
            )
    end.

%% Propagates mid-block consumed sets to catch handler targets along exception edges.
xa_air_v_consume_prop_handlers(Houts, Blocks, CinM, Wl, InWl, Valtbl, OrderedVars) ->
    case (Houts =:= nil orelse Houts =:= []) of
        true -> [CinM, Wl, InWl];
        false ->
            Ho = al_car(Houts),
            Res = xa_air_v_consume_prop(al_car(Ho), al_nth(1, Ho), Blocks, CinM, Wl, InWl, Valtbl, OrderedVars),
            xa_air_v_consume_prop_handlers(
                al_cdr(Houts),
                Blocks,
                al_car(Res),
                al_nth(1, Res),
                al_nth(2, Res),
                Valtbl,
                OrderedVars
            )
    end.

%% Forward fixpoint dataflow computing may-be-consumed SSA values across all reachable blocks.
xa_air_v_consume_df_loop(Wl, InWl, Blocks, Blkidx, RstackM, CinM, Valtbl, OrderedVars) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> CinM;
        false ->
            B = al_car(Wl),
            RemWl = al_cdr(Wl),
            RemIwl = xa_air_v_set_del(B, InWl),
            Rh = xa_sb_get(B, RstackM),
            Rstk = case (Rh =:= nil orelse Rh =:= []) of
                true -> nil;
                false -> al_cdr(Rh)
            end,
            Blk = xa_air_v_blk_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ci = begin
                H = xa_sb_get(B, CinM),
                case (H =:= nil orelse H =:= []) of
                    true -> #{};
                    false -> al_cdr(H)
                end
            end,
            Sres = xa_air_v_step_consume_insts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                Rstk,
                Ci,
                Valtbl,
                Blocks,
                Blkidx,
                nil,
                nil,
                nil,
                nil,
                nil,
                nil
            ),
            Orstk = al_car(Sres),
            Cout = al_nth(1, Sres),
            Houts0 = al_nth(3, Sres),
            Term = xa_air_blk_term(Blk),
            Cf = xa_air_v_stack_catch_frame(Orstk),
            Houts = case ((not (Term =:= nil orelse Term =:= [])) andalso
                (not (Cf =:= nil orelse Cf =:= [])) andalso
                (not al_null(al_nth(1, Cf))) andalso
                (al_str(xa_air_term_op(Term)) =:= "h.catch-ret")) of
                true -> al_cons([[[al_nth(1, Cf), nil, true]], Cout], Houts0);
                false -> Houts0
            end,
            Tedges = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_v_term_edges_loop(xa_air_term_args(Term), Blkidx, nil)
            end,
            P1 = xa_air_v_consume_prop(Tedges, Cout, Blocks, CinM, RemWl, RemIwl, Valtbl, OrderedVars),
            P2 = xa_air_v_consume_prop_handlers(
                Houts,
                Blocks,
                al_car(P1),
                al_nth(1, P1),
                al_nth(2, P1),
                Valtbl,
                OrderedVars
            ),
            xa_air_v_consume_df_loop(
                al_nth(1, P2),
                al_nth(2, P2),
                Blocks,
                Blkidx,
                RstackM,
                al_car(P2),
                Valtbl,
                OrderedVars
            )
    end.

%% Emits final use-after-consume and reuse-precondition diagnostics across all blocks.
xa_air_v_consume_emit_blks(Blocks, B, Nb, RpoNum, RstackM, CinM, Valtbl, Blkidx, UsesM, FnName, Errs) ->
    case (B >= Nb) of
        true -> Errs;
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Insts = xa_air_blk_insts(Blk),
            Rh = xa_sb_get(B, RstackM),
            Rstk = case (Rh =:= nil orelse Rh =:= []) of
                true -> nil;
                false -> al_cdr(Rh)
            end,
            Ci = case (not al_truthy(xa_sb_has_p(B, RpoNum))) of
                true -> #{};
                false ->
                    H = xa_sb_get(B, CinM),
                    case (H =:= nil orelse H =:= []) of
                        true -> #{};
                        false -> al_cdr(H)
                    end
            end,
            Sres = xa_air_v_step_consume_insts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                Rstk,
                Ci,
                Valtbl,
                Blocks,
                Blkidx,
                UsesM,
                true,
                FnName,
                Bname,
                Errs,
                nil
            ),
            Cout = al_nth(1, Sres),
            E1 = al_nth(2, Sres),
            Term = xa_air_blk_term(Blk),
            E2 = case (Term =:= nil orelse Term =:= []) of
                true -> E1;
                false ->
                    xa_air_v_check_consumed_vars(
                        xa_air_v_term_vars(Term),
                        Cout,
                        Valtbl,
                        Blocks,
                        true,
                        FnName,
                        Bname,
                        xa_air_term_src(Term),
                        E1
                    )
            end,
            xa_air_v_consume_emit_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                RpoNum,
                RstackM,
                CinM,
                Valtbl,
                Blkidx,
                UsesM,
                FnName,
                E2
            )
    end.

%% Runs consume-on-reuse dataflow and error emission using a precomputed root use-count map.
xa_air_v_check_consume_uses(Fn, RpoNum, RstackM, OrderedVars, UsesM, Errs) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blocks),
    Blkidx = xa_air_fn_blkidx(Fn),
    Valtbl = xa_air_fn_valtbl(Fn),
    FnName = xa_air_fn_name(Fn),
    CinM = xa_air_v_consume_df_loop(
        [0],
        xa_sb_put(0, true, #{}),
        Blocks,
        Blkidx,
        RstackM,
        xa_sb_put(0, #{}, #{}),
        Valtbl,
        OrderedVars
    ),
    xa_air_v_consume_emit_blks(
        Blocks,
        0,
        Nb,
        RpoNum,
        RstackM,
        CinM,
        Valtbl,
        Blkidx,
        UsesM,
        FnName,
        Errs
    ).

%% Counts root SSA uses and runs full consume-on-reuse verification on a function.
xa_air_v_check_consume(Fn, RpoNum, RstackM, OrderedVars, Errs) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blocks),
    Valtbl = xa_air_fn_valtbl(Fn),
    UsesM = xa_air_v_count_fn_uses(Blocks, 0, Nb, Valtbl, #{}),
    xa_air_v_check_consume_uses(Fn, RpoNum, RstackM, OrderedVars, UsesM, Errs).

%% Self-test helper verifying expected byte offsets and non-scanned flags for M4a privileged TC slots.
xa_air_m4a_check_tc_slots(Slots, Errs) ->
    case (Slots =:= nil orelse Slots =:= []) of
        true -> Errs;
        false ->
            S = al_car(Slots),
            Nm = al_car(S),
            Off = al_nth(1, S),
            Info = xa_air_tc_slot_info(Nm),
            E1 = case ((is_list(Info) andalso Info =/= []) andalso
                (al_car(Info) =:= Off) andalso
                al_null(al_nth(1, Info))) of
                true -> Errs;
                false -> al_cons(("tc-slot mismatch: " ++ Nm), Errs)
            end,
            xa_air_m4a_check_tc_slots(al_cdr(Slots), E1)
    end.

%% Self-test helper asserting that every negative AIR test case parses cleanly but fails verification.
xa_air_m4a_check_reject_all(Cases, PrivOpt, Errs) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> Errs;
        false ->
            C = al_car(Cases),
            Tag = al_car(C),
            Src = al_nth(1, C),
            Pr = xa_air_parse_str(Src),
            E1 = case al_null(al_car(Pr)) of
                true -> al_cons((Tag ++ ": parse failed"), Errs);
                false ->
                    Vr = xa_air_verify_mod_opts(al_cdr(Pr), PrivOpt),
                    case al_null(al_car(Vr)) of
                        true -> Errs;
                        false -> al_cons((Tag ++ ": expected reject, got pass"), Errs)
                    end
            end,
            xa_air_m4a_check_reject_all(al_cdr(Cases), PrivOpt, E1)
    end.

%% Self-test helper asserting that every positive AIR test case parses and passes verification cleanly.
xa_air_m4a_check_pass_all(Cases, PrivOpt, Errs) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> Errs;
        false ->
            C = al_car(Cases),
            Tag = al_car(C),
            Src = al_nth(1, C),
            Pr = xa_air_parse_str(Src),
            E1 = case al_null(al_car(Pr)) of
                true -> al_cons(xa_cat3(Tag, ": parse failed: ", al_str(al_cdr(Pr))), Errs);
                false ->
                    Vr = xa_air_verify_mod_opts(al_cdr(Pr), PrivOpt),
                    case al_truthy(al_car(Vr)) of
                        true -> Errs;
                        false -> al_cons(xa_cat3(Tag, ": expected pass, got ", al_str(al_nth(1, Vr))), Errs)
                    end
            end,
            xa_air_m4a_check_pass_all(al_cdr(Cases), PrivOpt, E1)
    end.

%% Self-test helper asserting that every malformed AIR test case is rejected by the parser.
xa_air_m4a_check_parse_reject(Cases, Errs) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> Errs;
        false ->
            C = al_car(Cases),
            Tag = al_car(C),
            Src = al_nth(1, C),
            Pr = xa_air_parse_str(Src),
            E1 = case al_null(al_car(Pr)) of
                true -> Errs;
                false -> al_cons((Tag ++ ": expected parse reject, got pass"), Errs)
            end,
            xa_air_m4a_check_parse_reject(al_cdr(Cases), E1)
    end.

%% True when some verifier error string in `vr-errs` contains `needle`.
xa_air_m4a_errs_have_p(VrErrs, Needle) ->
    case (not (is_list(VrErrs) andalso VrErrs =/= [])) of
        true -> nil;
        false -> case (is_list(al_car(VrErrs)) andalso (string_find(al_car(VrErrs), Needle, 0) >= 0)) of
            true -> true;
            false -> xa_air_m4a_errs_have_p(al_cdr(VrErrs), Needle)
        end
    end.

%% Self-test helper asserting each `(tag src needle)` case is rejected with an error containing `needle`, so an
%% unrelated rejection cannot mask a missing check.
xa_air_m4a_check_reject_msg(Cases, PrivOpt, Errs) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> Errs;
        false ->
            C = al_car(Cases),
            Tag = al_car(C),
            Pr = xa_air_parse_str(al_nth(1, C)),
            E1 = case al_null(al_car(Pr)) of
                true -> al_cons((Tag ++ ": parse failed"), Errs);
                false ->
                    Vr = xa_air_verify_mod_opts(al_cdr(Pr), PrivOpt),
                    case al_truthy(al_car(Vr)) of
                        true -> al_cons((Tag ++ ": expected reject, got pass"), Errs);
                        false -> case al_truthy(xa_air_m4a_errs_have_p(al_nth(1, Vr), al_nth(2, C))) of
                            true -> Errs;
                            false -> al_cons(xa_cat3(Tag, ": rejected without the expected error: ", al_str(al_nth(1, Vr))), Errs)
                        end
                    end
            end,
            xa_air_m4a_check_reject_msg(al_cdr(Cases), PrivOpt, E1)
    end.

%% Raw ptr moved through memory: unprivileged rejects at the access, privileged Rule P1 poisons the reload after a
%% safepoint, and a reload before any safepoint (or as a laundered i64) stays legal privileged runtime code.
xa_air_m4a_ptr_mem_errs(Errs) ->
    Helper = "(func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))",
    Sig = "(func f ((x val)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) (block entry ((x val)) ",
    ViaMem = (Sig ++ "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) " ++ "(= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w)))"),
    NegUnpriv = [
        [
            "unpriv-ptr-through-memory",
            ("(air-module m " ++ Helper ++ " " ++ ViaMem ++ ")"),
            "moves a raw ptr through memory"
        ],
        [
            "unpriv-ptr-loadx",
            ("(air-module m " ++ Sig ++ "(= (q ptr) (l.loadx (type ptr) x (i 0) (i 8) (i 7))) " ++ "(= (w i64) (l.load (type i64) q (i 0))) (ret w))))"),
            "l.loadx moves a raw ptr"
        ],
        [
            "unpriv-ptr-storex",
            ("(air-module m " ++ Sig ++ "(= (p ptr) (l.addr x)) (l.storex (type ptr) x (i 0) (i 8) (i 7) p) (ret (i 0)))))"),
            "l.storex moves a raw ptr"
        ]
    ],
    NegPriv = [
        [
            "p1-ptr-through-memory",
            ("(air-module m (attrs privileged) " ++ Helper ++ " " ++ ViaMem ++ ")"),
            "Rule P1 violation: ptr p2 used after a safepoint"
        ],
        [
            "p1-ptr-through-memory-join",
            ("(air-module m (attrs privileged) " ++ Helper ++ " " ++ "(func f ((x val) (k i64)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) " ++ "(block entry ((x val) (k i64)) (= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) " ++ "(= (c b1) (l.eq k (i 0))) (br c sp nosp)) " ++ "(block sp () (= (_c val) (call helper x)) (jump j)) (block nosp () (jump j)) " ++ "(block j () (= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w))))"),
            "Rule P1 violation: ptr p2 used after a safepoint"
        ]
    ],
    PosPriv = [
        [
            "p1-ptr-memory-before-safepoint",
            ("(air-module m (attrs privileged) " ++ Helper ++ " " ++ Sig ++ "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (p2 ptr) (l.load (type ptr) x (i 8))) " ++ "(= (w i64) (l.load (type i64) p2 (i 0))) (= (_c val) (call helper x)) (ret w))))")
        ],
        [
            "p1-ptr-memory-laundered-i64",
            ("(air-module m (attrs privileged) " ++ Helper ++ " " ++ Sig ++ "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) " ++ "(= (w i64) (l.load (type i64) x (i 8))) (ret w))))")
        ]
    ],
    xa_air_m4a_check_pass_all(
        PosPriv,
        true,
        xa_air_m4a_check_reject_msg(NegPriv, true, xa_air_m4a_check_reject_msg(NegUnpriv, nil, Errs))
    ).

%% Negative unprivileged-operation AIR cases.
xa_air_m4a_neg_unpriv_cases() ->
    [
        [
            "unpriv-ptr-to-i64",
            "(air-module m (func f ((p ptr)) -> (i64) (attrs (effects) (caps)) (block entry ((p ptr)) (= (r i64) (l.ptr.to.i64 p)) (ret r))))"
        ],
        [
            "unpriv-i64-to-ptr",
            "(air-module m (func f ((n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((n i64)) (= (p ptr) (l.i64.to.ptr n)) (ret p))))"
        ],
        [
            "unpriv-ptr-add",
            "(air-module m (func f ((p ptr) (n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((p ptr) (n i64)) (= (r ptr) (l.ptr.add p n)) (ret r))))"
        ],
        [
            "unpriv-val-from-i64",
            "(air-module m (func f ((n i64)) -> (val) (attrs (effects) (caps)) (block entry ((n i64)) (= (r val) (l.val.from.i64 n)) (ret r))))"
        ],
        [
            "unpriv-hp-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hp.get)) (ret r))))"
        ],
        [
            "unpriv-hp-set",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hp.set n) (ret n))))"
        ],
        [
            "unpriv-hl-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hl.get)) (ret r))))"
        ],
        [
            "unpriv-hl-set",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hl.set n) (ret n))))"
        ],
        [
            "unpriv-fp-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.fp.get)) (ret r))))"
        ],
        [
            "unpriv-sym-addr",
            "(air-module m (func f () -> (i64) (attrs (effects) (caps)) (block entry () (= (r i64) (l.sym.addr (sym rt_symtab))) (ret r))))"
        ],
        [
            "unpriv-noguard",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) noguard (caps)) (block entry ((n i64)) (ret n))))"
        ],
        [
            "unpriv-entry",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (entry \"bad\") (caps)) (block entry ((n i64)) (ret n))))"
        ],
        [
            "unpriv-entry-upper",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (\"ENTRY\" \"foo\") (caps)) (block entry ((n i64)) (ret n))))"
        ],
        [
            "unpriv-tc-caps-mask",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store caps-mask n) (ret n))))"
        ],
        [
            "unpriv-tc-sandbox-store",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store sandbox n) (ret n))))"
        ],
        [
            "unpriv-tc-sandbox-index",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((n i64)) (= (r i64) (l.tc.load sandbox n)) (ret r))))"
        ],
        [
            "unpriv-tc-neg-idx",
            "(air-module m (func f ((v val)) -> (val) (attrs (effects write) (caps)) (block entry ((v val)) (l.tc.store extra-args (i -2) v) (ret v))))"
        ],
        [
            "unpriv-tc-oob-idx",
            "(air-module m (func f () -> (val) (attrs (effects read) (caps)) (block entry () (= (v val) (l.tc.load extra-args (i 1024))) (ret v))))"
        ],
        [
            "unpriv-tc-dyn-idx",
            "(air-module m (func f ((dyn_i i64)) -> (val) (attrs (effects read) (caps)) (block entry ((dyn_i i64)) (= (v val) (l.tc.load extra-args dyn_i)) (ret v))))"
        ],
        [
            "unpriv-alloca",
            "(air-module m (func f () -> (ptr) (attrs (effects) (caps)) (block entry () (= (p ptr) (l.alloca (i 16))) (ret p))))"
        ],
        [
            "unpriv-icache-flush",
            "(air-module m (func f ((a i64) (n i64)) -> (i64) (attrs (effects sync) (caps)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
        ]
    ].

%% Negative privileged-operation AIR cases. (part a).
xa_air_m4a_neg_priv_cases_a() ->
    [
        [
            "p1-i64-to-ptr",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (a i64)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (a i64))\n                      (= (p ptr) (l.i64.to.ptr a))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ],
        [
            "p1-ptr-param",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ],
        [
            "p1-ptr-add-param",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.ptr.add p (i 8)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
        ],
        [
            "p1-load-ptr",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.load ptr p (i 0)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
        ],
        [
            "priv-tc-scalar-idx",
            "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((n i64))\n                      (l.tc.store gc-minor-cnt (i 0) n)\n                      (ret n))))"
        ],
        [
            "priv-tc-mv-oob",
            "(air-module m (attrs privileged)\n                  (func f () -> (val)\n                    (attrs (effects read) (caps))\n                    (block entry ()\n                      (= (v val) (l.tc.load val mv-roots (i 4)))\n                      (ret v))))"
        ],
        [
            "bad-sym-addr-imm",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sym.addr (i 42)))\n                      (ret r))))"
        ],
        [
            "bad-ptr-to-i64",
            "(air-module m (attrs privileged)\n                  (func f ((a i64)) -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ((a i64))\n                      (= (r i64) (l.ptr.to.i64 a))\n                      (ret r))))"
        ],
        [
            "bad-sys-arg-val",
            "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((x val))\n                      (= (r i64) (l.sys write x))\n                      (ret r))))"
        ],
        [
            "bad-sys-too-many",
            "(air-module m (attrs privileged)\n                  (func f ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64))\n                      (= (r i64) (l.sys write a b c d e g extra))\n                      (ret r))))"
        ],
        [
            "bad-sys-bogus",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sys bogus_sys))\n                      (ret r))))"
        ],
        [
            "bad-memcpy-arg",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((p ptr))\n                      (l.memcpy p p p)\n                      (ret (i 0)))))"
        ],
        [
            "bad-memcpy-val",
            "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((x val))\n                      (l.memcpy x x (i 4))\n                      (ret (i 0)))))"
        ]
    ].

%% Negative privileged-operation AIR cases. (part b).
xa_air_m4a_neg_priv_cases_b() ->
    [
        [
            "bad-memset-arg",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((p ptr))\n                      (l.memset p p (i 8))\n                      (ret (i 0)))))"
        ],
        [
            "bad-memset-data",
            "(air-module m (attrs privileged)\n                  (data d string \"abc\")\n                  (func f () -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ()\n                      (l.memset (data d) (i 65) (i 4))\n                      (ret (i 0)))))"
        ],
        [
            "dup-entry-alias",
            "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 1))))\n                  (func f2 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 2)))))"
        ],
        [
            "entry-fn-collision",
            "(air-module m (attrs privileged)\n                  (func foo () -> (i64) (attrs (effects)) (block entry () (ret (i 1))))\n                  (func bar () -> (i64) (attrs (effects) (entry \"foo\")) (block entry () (ret (i 2)))))"
        ],
        [
            "entry-reserved-collision",
            "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"_start\")) (block entry () (ret (i 1)))))"
        ],
        [
            "bad-alloca-zero",
            "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 0))) (ret p))))"
        ],
        [
            "bad-alloca-too-big",
            "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 99999))) (ret p))))"
        ],
        [
            "bad-alloca-dyn",
            "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (ptr) (attrs (effects)) (block entry ((n i64)) (= (p ptr) (l.alloca n)) (ret p))))"
        ],
        [
            "bad-alloca-dst-i64",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64) (attrs (effects)) (block entry () (= (p i64) (l.alloca (i 16))) (ret p))))"
        ],
        [
            "bad-icache-arg0-ptr",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr) (n i64)) -> (i64) (attrs (effects sync)) (block entry ((p ptr) (n i64)) (l.icache.flush p n) (ret n))))"
        ],
        [
            "bad-icache-no-sync",
            "(air-module m (attrs privileged)\n                  (func f ((a i64) (n i64)) -> (i64) (attrs (effects)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
        ],
        [
            "p1-alloca-across-call",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val))\n                      (= (p ptr) (l.alloca (i 16)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ]
    ].

%% Negative privileged-operation AIR cases.
xa_air_m4a_neg_priv_cases() ->
    (xa_air_m4a_neg_priv_cases_a() ++ xa_air_m4a_neg_priv_cases_b()).

%% Malformed data-declaration AIR cases.
xa_air_m4a_bad_data_parse_cases() ->
    [
        [
            "bad-bytes-int",
            "(air-module m (data b bytes 123) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ],
        [
            "bad-bytes-300",
            "(air-module m (data b bytes (300)) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ],
        [
            "bad-raw-sym",
            "(air-module m (data r raw bad_sym) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ]
    ].

%% Negative R1 allocation and vector AIR cases. (part a).
xa_air_m4a_r1_neg_cases_a() ->
    [
        [
            "r1-3a-fill-raw-pair",
            "(air-module t_af\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (i 1)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3a-fill-raw-vec",
            "(air-module t_af_vec\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 65536) (i 16777320) (i 1)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "r1-3b-dyn-sz-const-hdr",
            "(air-module t_af2\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc n (i 6152)))\n                      (l.store.wb (type val) p (i 8) nil)\n                      (l.store.wb (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3b-fill-dyn-sz-const-hdr",
            "(air-module t_af2b\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc.fill n (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3c-dyn-hdr-unpriv",
            "(air-module t_af3\n                  (func f ((h i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((h i64))\n                      (= (p ptr) (l.alloc (i 24) h))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-7-vmovemask-bad-imm-type",
            "(air-module t_mm_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask (type (vec i32 4)) v))\n                      (ret m))))"
        ],
        [
            "r1-7-vreduce-bad-imm-type",
            "(air-module t_red_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) (type (vec i32 4)) v))\n                      (ret r))))"
        ],
        [
            "rev-c1-fill-raw-data",
            "(air-module e1\n                  (data bad raw 956347510529)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data bad)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c1-fill-f64-data",
            "(air-module e1f\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data badf)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c1-store-f64-data",
            "(air-module e1s\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store (type val) p (i 8) (data badf))\n                      (l.store (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c2-small-pair",
            "(air-module e3\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2056) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c2-small-cell",
            "(air-module e3c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2088) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-vec-fill-no-len",
            "(air-module e4\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (big val) (h.const (i 10000)))\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) big))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ]
    ].

%% Negative R1 allocation and vector AIR cases. (part b).
xa_air_m4a_r1_neg_cases_b() ->
    [
        [
            "rev-c3-vec-fill-oob-len",
            "(air-module e4b\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 3))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-empty-vec-no-len",
            "(air-module e4c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4200)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-clo-fill",
            "(air-module e5b\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (z val) (h.const (i 0)))\n                      (= (p ptr) (l.alloc.fill (i 40) (i 10272) z))\n                      (= (clo val) (l.tag p (i 4)))\n                      (ret clo))))"
        ],
        [
            "rev-c3-rawstruct-fill",
            "(air-module e5r\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6264) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c4-raw-store-untagged-pair",
            "(air-module e8\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 8) (i 956347510529))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c4-hdr-store-untagged",
            "(air-module e8h\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 0) (i 0))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-h1-fill-ptr",
            "(air-module e6\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (vp val) (l.tag p (i 1)))\n                      (= (xp ptr) (l.addr vp))\n                      (= (q ptr) (l.alloc.fill (i 32) (i 8328) xp))\n                      (= (vq val) (l.tag q (i 5)))\n                      (ret vq))))"
        ],
        [
            "rev-h2-vreduce-bogus-op",
            "(air-module h2a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))"
        ],
        [
            "rev-h2-vreduce-two-vecs",
            "(air-module h2b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v1 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (v2 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce v1 v2))\n                      (ret r))))"
        ],
        [
            "rev-h2-vreduce-float-and",
            "(air-module h2c\n                  (func f ((p ptr)) -> (f64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (vf (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))"
        ],
        [
            "rev-h3-vmovemask-extra-arg",
            "(air-module h3a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))"
        ],
        [
            "rev-h3-vreduce-extra-arg",
            "(air-module h3b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) v (i 999)))\n                      (ret r))))"
        ],
        [
            "rev-h3-vreduce-type-extra-arg",
            "(air-module h3c\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (type (vec i64 2)) v (i 999)))\n                      (ret r))))"
        ]
    ].

%% Negative R1 allocation and vector AIR cases.
xa_air_m4a_r1_neg_cases() ->
    (xa_air_m4a_r1_neg_cases_a() ++ xa_air_m4a_r1_neg_cases_b()).

%% Positive R1 allocation and vector AIR cases.
xa_air_m4a_r1_pos_cases() ->
    [
        [
            "r1-3-pos-fill-val-pair",
            "(air-module t_af_ok1\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3-pos-fill-raw-i64vec",
            "(air-module t_af_ok2\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8328) (i 0)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-pos-vec-fill-with-len",
            "(air-module t_af_vec_ok\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 2))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-h2-pos-vreduce-upper-min",
            "(air-module t_red_upper\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))"
        ],
        [
            "r1-7-pos-vreduce-sym",
            "(air-module t_red\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r1 i64) (v.reduce (sym min) v))\n                      (= (r2 i64) (v.reduce (sym add) (type (vec i64 2)) v))\n                      (= (r3 i64) (v.reduce (type (vec i64 2)) v))\n                      (= (r4 i64) (v.reduce v))\n                      (= (s1 i64) (l.add r1 r2))\n                      (= (s2 i64) (l.add r3 r4))\n                      (= (s3 i64) (l.add s1 s2))\n                      (ret s3))))"
        ],
        [
            "r1-7-pos-vmovemask-type",
            "(air-module t_mm\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m1 i64) (v.movemask (type (vec i64 2)) v))\n                      (= (m2 i64) (v.movemask v))\n                      (= (s i64) (l.add m1 m2))\n                      (ret s))))"
        ]
    ].

%% A `tag` refinement contradicting the value's `kind` admits only the header word of a tag-N object (the union
%% member guard's subtag probe); offsets past it and any access through a non-pointer tag fail closed.
%% Negative tag-refinement offset AIR cases.
xa_air_m4a_ow_neg_cases() ->
    [
        [
            "rev-ow-pair-tag5-far",
            "(air-module ow1 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 4096))) (ret w))))"
        ],
        [
            "rev-ow-pair-tag5-car",
            "(air-module ow2 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w val) (l.load val q (i 7))) (ret w))))"
        ],
        [
            "rev-ow-string-tag5-past-hdr",
            "(air-module ow3 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 3))) (ret w))))"
        ],
        [
            "rev-ow-pair-tag0-word",
            "(air-module ow4 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 0)))\n                    (= (w i64) (l.load i64 q (i 8))) (ret w))))"
        ]
    ].

%% Positive tag-refinement offset AIR cases.
xa_air_m4a_ow_pos_cases() ->
    [
        [
            "rev-ow-pos-string-tag5-hdr",
            "(air-module ow5 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i -5))) (ret w))))"
        ],
        [
            "rev-ow-pos-pair-tag1-cdr",
            "(air-module ow6 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 1)))\n                    (= (w val) (l.load val q (i 15))) (ret w))))"
        ]
    ].

%% Privileged AIR module source exercised by the M4a self-test.
xa_air_m4a_priv_src() ->
    "(air-module m4a_priv\n              (attrs privileged)\n              (data d_bytes bytes \"abc\")\n              (data d_bytes_list bytes (65 66 67))\n              (data d_raw raw (1 2 3 4))\n              (data d_str string \"ok\")\n              (func helper ((x val)) -> (val)\n                (attrs (effects alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.cons x x))\n                  (ret c)))\n              (func rt_priv_fn ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) noguard (entry \"rt_b_not\" \"rt_b_not2\"))\n                (block entry ((x val) (n i64))\n                  (= (hp0 i64) (l.hp.get))\n                  (= (hl0 i64) (l.hl.get))\n                  (= (fp0 i64) (l.fp.get))\n                  (= (sa i64) (l.sym.addr (sym rt_symtab)))\n                  (= (p0 ptr) (l.i64.to.ptr hp0))\n                  (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                  (= (i1 i64) (l.ptr.to.i64 p1))\n                  (l.hp.set hp0)\n                  (l.hl.set hl0)\n                  (l.memcpy p1 p0 (i 8))\n                  (l.memset p1 (i 0) (i 8))\n                  (= (_wr i64) (l.sys write (i 1) p0 (i 8)))\n                  (= (ap ptr) (l.addr x))\n                  (= (ai i64) (l.ptr.to.i64 ap))\n                  (= (_c val) (call helper x))\n                  (= (ap2 ptr) (l.i64.to.ptr ai))\n                  (= (ap3 ptr) (l.ptr.add ap2 (i 8)))\n                  (l.store val ap3 (i 0) x)\n                  (= (abuf ptr) (l.alloca (i 24)))\n                  (l.store i64 abuf (i 0) (i 99))\n                  (= (abuf_i i64) (l.ptr.to.i64 abuf))\n                  (l.icache.flush abuf_i (i 32))\n                  (= (_stx i64) (l.sys statx (i -100) abuf (i 0) (i 0) abuf))\n                  (= (_prc i64) (l.sys prctl (i 15) abuf_i (i 0) (i 0) (i 0)))\n                  (= (_sec i64) (l.sys seccomp (i 0) (i 0) abuf))\n                  (= (_cr i64) (l.sys close_range (i 3) (i 10) (i 0)))\n                  (= (_fc i64) (l.sys fchmod (i 3) (i 420)))\n                  (= (_fca i64) (l.sys fchmodat (i -100) abuf (i 420) (i 0)))\n                  (= (_ac4 i64) (l.sys accept4 (i 3) abuf abuf (i 0)))\n                  (= (_prl i64) (l.sys prlimit64 (i 0) (i 7) abuf abuf))\n                  (= (v0 val) (l.val.from.i64 n))\n                  (= (tc0 i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                  (l.tc.store i64 (sym gc-minor-cnt) tc0)\n                  (l.tc.store i64 (sym old-alt-start) n)\n                  (ret v0))))".

%% Checks privileged-module parsing, round-trip printing, and verification.
xa_air_m4a_priv_stage(E0) ->
    P1 = xa_air_parse_str(xa_air_m4a_priv_src()),
    E1 = case al_null(al_car(P1)) of
        true -> al_cons(("priv-parse: " ++ al_str(al_cdr(P1))), E0);
        false ->
            S1 = xa_air_print_mod(al_cdr(P1)),
            P2 = xa_air_parse_str(S1),
            Vpriv = xa_air_verify_str_priv(S1),
            Vunpriv = xa_air_verify_str(S1),
            ERt = case (al_truthy(al_car(P2)) andalso (S1 =:= xa_air_print_mod(al_cdr(P2)))) of
                true -> E0;
                false -> al_cons("priv-roundtrip mismatch", E0)
            end,
            EVp = case al_truthy(al_car(Vpriv)) of
                true -> ERt;
                false -> al_cons(("priv-verify failed: " ++ al_str(al_nth(1, Vpriv))), ERt)
            end,
            case al_null(al_car(Vunpriv)) of
                true -> EVp;
                false -> al_cons("priv-mod unexpectedly passed unpriv verify", EVp)
            end
    end,
    E1.

%% Checks the positive TC case and rejects unprivileged operations.
xa_air_m4a_unpriv_stage(E1) ->
    PosUnprivTc = xa_air_verify_str("(air-module m_unpriv_tc\n                (func f () -> (val)\n                  (attrs (effects read) (caps))\n                  (block entry ()\n                    (= (v val) (l.tc.load extra-args (i 0)))\n                    (ret v))))"),
    E1b = case al_truthy(al_car(PosUnprivTc)) of
        true -> E1;
        false -> al_cons(("pos-unpriv-tc failed: " ++ al_str(al_nth(1, PosUnprivTc))), E1)
    end,
    NegUnpriv = xa_air_m4a_neg_unpriv_cases(),
    E2 = xa_air_m4a_check_reject_all(NegUnpriv, true, E1b),
    E2.

%% Rejects privileged P1, TC, entry, and allocation cases, then checks raw-pointer memory cases.
xa_air_m4a_priv_neg_stage(E2) ->
    NegPriv = xa_air_m4a_neg_priv_cases(),
    E3 = xa_air_m4a_ptr_mem_errs(xa_air_m4a_check_reject_all(NegPriv, true, E2)),
    E3.

%% Checks malformed data and empty-entry rejections.
xa_air_m4a_data_stage(E3) ->
    BadDataParse = xa_air_m4a_bad_data_parse_cases(),
    E3b = xa_air_m4a_check_parse_reject(BadDataParse, E3),
    AstBadData = xa_air_verify_mod(xa_air_mk_mod("m_bad_data", [["b", "bytes", 123]], nil, nil)),
    E3c = case al_null(al_car(AstBadData)) of
        true -> E3b;
        false -> al_cons("ast-bad-data unexpectedly verified", E3b)
    end,
    BadEntry = xa_air_parse_str("(air-module m (func f () -> () (attrs (entry)) (block entry () (ret))))"),
    E4 = case al_null(al_car(BadEntry)) of
        true -> E3c;
        false -> al_cons("empty (entry) unexpectedly parsed", E3c)
    end,
    E4.

%% Checks R1 allocation and vector negative and positive cases.
xa_air_m4a_r1_stage(E4) ->
    R1NegUnpriv = xa_air_m4a_r1_neg_cases(),
    E5 = xa_air_m4a_check_reject_all(R1NegUnpriv, nil, E4),
    R1PosUnpriv = xa_air_m4a_r1_pos_cases(),
    E6 = xa_air_m4a_check_pass_all(R1PosUnpriv, nil, E5),
    E6.

%% Checks tag-refinement offset negative and positive cases.
xa_air_m4a_ow_stage(E6) ->
    OwNeg = xa_air_m4a_ow_neg_cases(),
    E7 = xa_air_m4a_check_reject_all(OwNeg, nil, E6),
    OwPos = xa_air_m4a_ow_pos_cases(),
    E8 = xa_air_m4a_check_pass_all(OwPos, nil, E7),
    E8.

%% Covers device fence syntax, op-specific ordering and the volatile-store write barrier invariant.
xa_air_m4a_mmio_stage(Errs) ->
    Prefix = "(air-module mmio (func f ((dst val) (v val) (p ptr) (n i64)) -> ()\n                   (attrs (effects write sync)) (block entry ((dst val) (v val) (p ptr) (n i64)) ",
    Suffix = " (ret))))",
    Good = [
        [
            "volatile-store-and-fence",
            (Prefix ++ "(l.store.vol i64 p (i 0) n) (l.fence (ord io-rel)) (l.fence io-seq)" ++ Suffix)
        ]
    ],
    Bad = [
        ["volatile-val-store-needs-wb", (Prefix ++ "(l.store.vol val dst (i 8) v)" ++ Suffix)],
        ["io-order-is-not-atomic-order", (Prefix ++ "(l.store.rel i64 p (i 0) n (ord io-rel))" ++ Suffix)],
        ["fence-has-no-result", (Prefix ++ "(= (u i64) (l.fence) (ord io-acq))" ++ Suffix)],
        ["mixed-fence-orders", (Prefix ++ "(l.fence io-acq (ord io-seq))" ++ Suffix)],
        ["fence-does-not-ignore-operand", (Prefix ++ "(l.fence (i 42) (ord io-seq))" ++ Suffix)],
        ["fence-must-name-order", (Prefix ++ "(l.fence n)" ++ Suffix)],
        ["volatile-store-has-no-order", (Prefix ++ "(l.store.vol i64 p (i 0) n (ord sc))" ++ Suffix)],
        [
            "io-order-cannot-hide",
            (Prefix ++ "(l.store.vol i64 p (i 0) n (ord sc) (attr ordering io-rel))" ++ Suffix)
        ],
        ["term-has-no-order", (Prefix ++ "(ret (ord io-seq)))))")]
    ],
    xa_air_m4a_check_reject_all(Bad, nil, xa_air_m4a_check_pass_all(Good, nil, Errs)).

%% Tail calls hand the callee's results to the caller's caller unchanged, so a closure or `rt_b_*` target (tagged
%% `val`s) and a direct or module-defined `tailcall.rt` callee must match the caller's return types: a raw `f64` return
%% (the unboxed convention) or no results take neither a `ret-guard` nor a `val` result, while `val` callers, matching
%% raw tail calls and the never-returning `rt_b_error` stay legal.
xa_air_m4a_tailcall_stage(Errs) ->
    Eff = "(attrs (effects read write alloc move hp trap div noreturn))",
    GVal = ("(func g ((y val)) -> (val) " ++ Eff ++ " (block entry ((y val)) (ret y)))"),
    GF64 = ("(func g ((y f64)) -> (f64) " ++ Eff ++ " (block entry ((y f64)) (ret y)))"),
    RF64 = ("(func rt_raw_f64 ((y f64)) -> (f64) " ++ Eff ++ " (block entry ((y f64)) (ret y)))"),
    RI64 = ("(func rt_raw_i64 ((y i64)) -> (i64) " ++ Eff ++ " (block entry ((y i64)) (ret y)))"),
    RVal2 = ("(func rt_val2 ((y val)) -> (val val) " ++ Eff ++ " (block entry ((y val)) (ret y y)))"),
    Fv = ("(func f ((c val) (x val)) -> (f64) " ++ Eff ++ " (block entry ((c val) (x val)) "),
    Vv = ("(func f ((c val) (x val)) -> (val) " ++ Eff ++ " (block entry ((c val) (x val)) "),
    V0 = ("(func f ((c val) (x val)) -> () " ++ Eff ++ " (block entry ((c val) (x val)) "),
    Bad = [
        [
            "tcclo-guard-raw-f64-ret",
            ("(air-module m " ++ Fv ++ "(tailcall.clo c x (attr ret-guard \"f64\") (attr pure t)))))"),
            "tailcall.clo ret-guard requires single val return signature"
        ],
        [
            "tcclo-raw-f64-ret",
            ("(air-module m " ++ Fv ++ "(tailcall.clo c x (attr pure t)))))"),
            "tailcall.clo requires an all-val caller return signature"
        ],
        [
            "tcclo-void-ret",
            ("(air-module m " ++ V0 ++ "(tailcall.clo c x (attr pure t)))))"),
            "tailcall.clo requires an all-val caller return signature (the caller returns no values)"
        ],
        [
            "tcrt-funcall-raw-f64-ret",
            ("(air-module m " ++ Fv ++ "(tailcall.rt (sym rt_b_funcall) c x))))"),
            "tailcall.rt to rt_b_funcall requires an all-val caller return signature"
        ],
        [
            "tcrt-funcall-void-ret",
            ("(air-module m " ++ V0 ++ "(tailcall.rt (sym rt_b_funcall) c x))))"),
            "tailcall.rt to rt_b_funcall requires an all-val caller return signature (the caller returns no values)"
        ],
        [
            "tcrt-apply-guard-raw-f64-ret",
            ("(air-module m " ++ Fv ++ "(tailcall.rt (sym rt_b_apply) c x (attr ret-guard \"f64\")))))"),
            "tailcall.rt ret-guard requires single val return signature"
        ],
        [
            "tcrt-module-raw-f64-callee-val-ret",
            ("(air-module m " ++ RF64 ++ " (func f ((x f64)) -> (val) " ++ Eff ++ " (block entry ((x f64)) (tailcall.rt (sym rt_raw_f64) x))))"),
            "tailcall.rt to rt_raw_f64 ret #0 does not match caller return type"
        ],
        [
            "tcrt-module-raw-i64-callee-f64-ret",
            ("(air-module m " ++ RI64 ++ " (func f ((x i64)) -> (f64) " ++ Eff ++ " (block entry ((x i64)) (tailcall.rt (sym rt_raw_i64) x))))"),
            "tailcall.rt to rt_raw_i64 ret #0 does not match caller return type"
        ],
        [
            "tcrt-module-val2-callee-val-ret",
            ("(air-module m " ++ RVal2 ++ " (func f ((x val)) -> (val) " ++ Eff ++ " (block entry ((x val)) (tailcall.rt (sym rt_val2) x))))"),
            "tailcall.rt to rt_val2 return arity does not match caller"
        ],
        [
            "tc-val-callee-raw-f64-ret",
            ("(air-module m " ++ GVal ++ " " ++ Fv ++ "(tailcall (sym g) x))))"),
            "tailcall to g ret #0 does not match caller return type"
        ],
        [
            "tc-raw-f64-callee-val-ret",
            ("(air-module m " ++ GF64 ++ " (func f ((x f64)) -> (val) " ++ Eff ++ " (block entry ((x f64)) (tailcall (sym g) x))))"),
            "tailcall to g ret #0 does not match caller return type"
        ]
    ],
    Good = [
        [
            "tcclo-guard-val-ret",
            ("(air-module m " ++ Vv ++ "(tailcall.clo c x (attr ret-guard \"f64\") (attr pure t)))))")
        ],
        ["tcrt-funcall-val-ret", ("(air-module m " ++ Vv ++ "(tailcall.rt (sym rt_b_funcall) c x))))")],
        ["tcrt-error-void-ret", ("(air-module m " ++ V0 ++ "(tailcall.rt (sym rt_b_error) c x))))")],
        [
            "tcrt-module-raw-f64-callee-raw-f64-ret",
            ("(air-module m " ++ RF64 ++ " (func f ((x f64)) -> (f64) " ++ Eff ++ " (block entry ((x f64)) (tailcall.rt (sym rt_raw_f64) x))))")
        ],
        [
            "tcrt-module-val-callee-val2-ret",
            ("(air-module m " ++ GVal ++ " (func f ((x val)) -> (val val) " ++ Eff ++ " (block entry ((x val)) (tailcall.rt (sym g) x))))")
        ],
        [
            "tc-raw-f64-callee-raw-f64-ret",
            ("(air-module m " ++ GF64 ++ " (func f ((x f64)) -> (f64) " ++ Eff ++ " (block entry ((x f64)) (tailcall (sym g) x))))")
        ]
    ],
    xa_air_m4a_check_pass_all(Good, nil, xa_air_m4a_check_reject_msg(Bad, nil, Errs)).

%% Effective capability masks: a call or closure of a module function charges what its body transitively uses (the
%% frontend's rule), so an over-declared pure helper verifies, while a transitive or mutually recursive print, a closure
%% of a printing function, a declared !dyn and a call out of the module still charge their callers.
xa_air_m4a_eff_caps_stage(Errs) ->
    E = "(attrs (effects read write alloc move hp trap div) (caps io))",
    Pr = "(= (r0 val) (call.rt (sym rt_b_print) x) (cap io))",
    Gp = ("(func g ((x val)) -> (val) " ++ E ++ " (block entry ((x val)) " ++ Pr ++ " (ret x)))"),
    Gq = ("(func g ((x val)) -> (val) " ++ E ++ " (block entry ((x val)) (ret x)))"),
    Gm = ("(func g ((x val)) -> (val) " ++ E ++ " (block entry ((x val)) (= (r val) (call (sym f) x)) (ret r)))"),
    Gmp = ("(func g ((x val)) -> (val) " ++ E ++ " (block entry ((x val)) " ++ Pr ++ " (= (r val) (call (sym f) x)) (ret r)))"),
    F = ("(func f ((x val)) -> (val) " ++ E ++ " (block entry ((x val)) (tailcall (sym g) x)))"),
    M0 = "(func main () -> (val) (attrs (effects read write alloc move hp trap div) (caps)) (block entry () ",
    Cf = (M0 ++ "(= (v val) (h.const (i 3))) (tailcall (sym f) v)))"),
    Cg = (M0 ++ "(= (c val) (h.clo.new (sym g)) (cap io)) (ret c)))"),
    Fd = "(func f ((x val)) -> (val) (attrs (effects read write alloc move hp trap div) (caps io dyn)) (block entry ((x val)) (ret x)))",
    Fx = ("(func f ((x val)) -> (val) " ++ E ++ " (block entry ((x val)) (= (r val) (call (sym ext_fn) x)) (ret r)))"),
    xa_air_m4a_check_pass_all(
        [
            ["effcap-overdeclared-call", ("(air-module m " ++ Gq ++ " " ++ F ++ " " ++ Cf ++ ")")],
            ["effcap-overdeclared-closure", ("(air-module m " ++ Gq ++ " " ++ Cg ++ ")")],
            ["effcap-overdeclared-mutual", ("(air-module m " ++ Gm ++ " " ++ F ++ " " ++ Cf ++ ")")]
        ],
        nil,
        xa_air_m4a_check_reject_msg(
            [
                [
                    "effcap-transitive-print",
                    ("(air-module m " ++ Gp ++ " " ++ F ++ " " ++ Cf ++ ")"),
                    "tailcall f: requires 1"
                ],
                ["effcap-closure-print", ("(air-module m " ++ Gp ++ " " ++ Cg ++ ")"), "h.clo.new g: requires 1"],
                [
                    "effcap-mutual-print",
                    ("(air-module m " ++ Gmp ++ " " ++ F ++ " " ++ Cf ++ ")"),
                    "tailcall f: requires 1"
                ],
                ["effcap-declared-dyn", ("(air-module m " ++ Fd ++ " " ++ Cf ++ ")"), "tailcall f: requires 256"],
                ["effcap-outside-call", ("(air-module m " ++ Fx ++ " " ++ Cf ++ ")"), "tailcall f: requires 1"]
            ],
            nil,
            Errs
        )
    ).

%% Verify AIR text as an unprivileged module given the compiler's sibling closure signatures `ext` (name -> sig).
xa_air_m4a_verify_ext(Src, Ext) ->
    Pr = xa_air_parse_str(Src),
    case al_truthy(al_car(Pr)) of
        true -> xa_air_verify_mod_ext_opts(al_cdr(Pr), nil, Ext);
        false -> [nil, ["parse failed"]]
    end.

%% Effective-mask closures stay sealed: a `__xa_b_*` or `__acr_b_*` closure is the builtin's even beside a same-named
%% decoy (pure, or declaring the cap it never uses), the caps attrs of a module function's closure may only name valid
%% caps the creator holds or the target declares (bits beyond the target's are charged to the creator's own mask), and a
%% sibling (dyn Trait) thunk charges nothing.
xa_air_m4a_eff_caps_clo_stage(Errs) ->
    E = "(attrs (effects read write alloc move hp trap div) (caps",
    Xp = (" ((a val) (b val)) -> (val) " ++ E ++ " exec)) (block entry ((a val) (b val)) (ret a)))"),
    Dp = ("(func __xa_b_print ((x val)) -> (val) " ++ E ++ ")) (block entry ((x val)) (ret x)))"),
    M2 = ("(func main ((a val) (b val)) -> (val) " ++ E ++ ")) (block entry ((a val) (b val)) " ++ "(= (c val) (h.clo.new (sym "),
    M2e = ")) (cap exec)) (= (r val) (call.clo c a b) (attr pure t)) (ret r)))",
    G0 = ("(func g ((x val)) -> (val) " ++ E ++ ")) (block entry ((x val)) (ret x)))"),
    Gq = ("(func g ((x val)) -> (val) " ++ E ++ " io)) (block entry ((x val)) (ret x)))"),
    M0 = ("(func main () -> (val) " ++ E ++ ")) (block entry () (= (c val) (h.clo.new (sym "),
    Cn = "(= (c val) (h.clo.new (sym g)) (cap net)) (ret c)))",
    Mn = ("(func main () -> (val) " ++ E ++ " net)) (block entry () " ++ Cn),
    Mk = ("(func mk () -> (val) " ++ E ++ " io)) (block entry () (= (c val) (h.clo.new (sym g)) (cap io)) (ret c)))"),
    Mkn = ("(func mk () -> (val) " ++ E ++ " net)) (block entry () " ++ Cn),
    Mm = ("(func main () -> (val) " ++ E ++ ")) (block entry () (= (r val) (call (sym mk))) (ret r)))"),
    Sigs = xa_sb_put("__xat_dyn_t_u", [0, 1, 1], xa_sb_put("sib_io", [0, 1, 1], #{})),
    Vt = xa_air_m4a_verify_ext(
        ("(air-module m (func mk () -> (val) " ++ E ++ ")) (block entry () (= (c val) " ++ "(h.clo.new (sym __xat_dyn_t_u))) (ret c))) " ++ Mm ++ ")"),
        Sigs
    ),
    Vs = xa_air_m4a_verify_ext(
        ("(air-module m (func mk () -> (val) " ++ E ++ " io)) (block entry () (= (c val) " ++ "(h.clo.new (sym sib_io))) (ret c))) " ++ Mm ++ ")"),
        Sigs
    ),
    E1 = case (not al_truthy(al_car(Vt))) of
        true -> al_cons(("effcap-ext-dyn-thunk: expected pass, got " ++ al_str(al_nth(1, Vt))), Errs);
        false -> case (al_truthy(al_car(Vs)) orelse
            (not al_truthy(xa_air_m4a_errs_have_p(al_nth(1, Vs), "call mk: requires 1")))) of
            true -> al_cons(("effcap-ext-sibling: expected call mk: requires 1, got " ++ al_str(al_nth(1, Vs))), Errs);
            false -> Errs
        end
    end,
    xa_air_m4a_check_pass_all(
        [
            ["effcap-clo-attr-held", ("(air-module m " ++ G0 ++ " " ++ Mn ++ ")")],
            ["effcap-clo-attr-forgiven", ("(air-module m " ++ Gq ++ " " ++ Mk ++ " " ++ Mm ++ ")")]
        ],
        nil,
        xa_air_m4a_check_reject_msg(
            [
                [
                    "effcap-alias-decoy-exec",
                    ("(air-module m (func __xa_b_sys-exec" ++ Xp ++ " " ++ M2 ++ "__xa_b_sys-exec" ++ M2e ++ ")"),
                    "h.clo.new: requires exec"
                ],
                [
                    "effcap-acr-decoy-exec",
                    ("(air-module m (func __acr_b_sys_exec" ++ Xp ++ " " ++ M2 ++ "__acr_b_sys_exec" ++ M2e ++ ")"),
                    "h.clo.new: requires exec"
                ],
                [
                    "effcap-alias-decoy-print",
                    ("(air-module m " ++ Dp ++ " " ++ M0 ++ "__xa_b_print)) (cap io)) (ret c)))" ++ ")"),
                    "h.clo.new: requires io"
                ],
                [
                    "effcap-clo-attr-excess",
                    ("(air-module m " ++ G0 ++ " " ++ M0 ++ "g)) (cap net)) (ret c))))"),
                    "h.clo.new: requires net"
                ],
                [
                    "effcap-clo-attr-unknown",
                    ("(air-module m " ++ G0 ++ " " ++ M0 ++ "g)) (attr caps bogus)) (ret c))))"),
                    "Unknown capability bogus"
                ],
                [
                    "effcap-clo-attr-unknown-forgiven",
                    ("(air-module m " ++ Gq ++ " " ++ M0 ++ "g)) (cap io) (attr caps bogus)) (ret c))))"),
                    "Unknown capability bogus"
                ],
                [
                    "effcap-clo-attr-beyond-target",
                    ("(air-module m " ++ Gq ++ " " ++ M0 ++ "g)) (attr caps 9)) (ret c))))"),
                    "h.clo.new: requires (9)"
                ],
                [
                    "effcap-clo-attr-charged",
                    ("(air-module m " ++ G0 ++ " " ++ Mkn ++ " " ++ Mm ++ ")"),
                    "call mk: requires 8"
                ]
            ],
            nil,
            E1
        )
    ).

%% AIR text of trivial pure filler functions f_<i>..f_<n-1>, padding a module to the parallel verifier's size.
xa_air_m4a_air_fill(I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_m4a_air_fill(
                al_wrap((I + 1)),
                N,
                (Acc ++ " (func f_" ++ al_str(I) ++ " ((x val)) -> (val) (attrs (effects read write alloc move hp trap div) " ++ "(caps)) (block entry ((x val)) (ret x)))")
            )
    end.

%% The ACR pass's parallel module verifier (xa-acr-verify-mod-par) returns exactly the sequential result, effective
%% masks included: at its parallel size a pure caller of an over-declared helper passes, and a printing one fails alike.
xa_air_m4a_eff_caps_par_stage(Errs) ->
    E = "(attrs (effects read write alloc move hp trap div) (caps",
    Fill = xa_air_m4a_air_fill(0, xa_acr_pg_min_fns(), ""),
    Main = ("(func main () -> (val) " ++ E ++ ")) (block entry () (= (v val) (h.const (i 3))) (tailcall (sym g) v)))"),
    Pq = xa_air_parse_str(("(air-module m" ++ Fill ++ " (func g ((x val)) -> (val) " ++ E ++ " io)) (block entry ((x val)) " ++ "(ret x))) " ++ Main ++ ")")),
    Pp = xa_air_parse_str(("(air-module m" ++ Fill ++ " (func g ((x val)) -> (val) " ++ E ++ " io)) (block entry ((x val)) " ++ "(= (r val) (call.rt (sym rt_b_print) x) (cap io)) (ret x))) " ++ Main ++ ")")),
    Ok = case al_truthy(al_car(Pq)) of
        true ->
            case al_truthy(al_car(Pp)) of
                true ->
                    xa_acr_pg_p(xa_air_mod_funcs(al_cdr(Pq)));
                false -> nil
            end;
        false -> nil
    end,
    Vq = case al_truthy(Ok) of
        true -> xa_acr_verify_mod_par(al_cdr(Pq), nil);
        false -> nil
    end,
    Vp = case al_truthy(Ok) of
        true -> xa_acr_verify_mod_par(al_cdr(Pp), nil);
        false -> nil
    end,
    case (not al_truthy(Ok)) of
        true -> al_cons("effcap-par: parity modules did not parse at the parallel size", Errs);
        false -> case (not ((Vq =:= [true, nil]) andalso (Vq =:= xa_air_verify_mod_opts(al_cdr(Pq), nil)))) of
            true -> al_cons(("effcap-par-overdeclared: expected (t nil), got " ++ al_str(Vq)), Errs);
            false -> case (not (al_null(al_car(Vp)) andalso (Vp =:= xa_air_verify_mod_opts(al_cdr(Pp), nil)))) of
                true -> al_cons(("effcap-par-print: parallel and sequential results differ: " ++ al_str(Vp)), Errs);
                false -> Errs
            end
        end
    end.

%% End-to-end M4a self-test covering privileged ops, round-trip printing, negative privilege/P1/TC/data/entry cases
%% and tail-call return signatures.
xa_air_m4a_selftest() ->
    E0 = xa_air_m4a_check_tc_slots(
        [
            ["thread-kind", 8],
            ["old-alt-start", 64],
            ["old-alt-end", 72],
            ["semi-size", 80],
            ["is-major", 96],
            ["weak-sym-head", 104],
            ["weak-sym-dirty", 112],
            ["gc-minor-cnt", 144],
            ["gc-major-cnt", 152],
            ["gc-bytes-alloc", 160],
            ["gc-bytes-live", 168],
            ["non-main", 272],
            ["equal-depth", 440],
            ["fmt-depth", 448],
            ["errbuf", 65536],
            ["efw", 66560]
        ],
        nil
    ),
    E8 = xa_air_m4a_ow_stage(xa_air_m4a_r1_stage(xa_air_m4a_data_stage(xa_air_m4a_priv_neg_stage(xa_air_m4a_unpriv_stage(xa_air_m4a_priv_stage(E0)))))),
    E9 = xa_air_m4a_eff_caps_par_stage(xa_air_m4a_eff_caps_clo_stage(xa_air_m4a_eff_caps_stage(xa_air_m4a_tailcall_stage(xa_air_m4a_mmio_stage(E8))))),
    case (E9 =:= nil orelse E9 =:= []) of
        true -> [true, "xa-air-m4a-selftest"];
        false -> [nil, "xa-air-m4a-selftest", lists:reverse(E9)]
    end.

%% Audit every audited B3 cold-sink routine in `xa-air-dual-b3-sinks` from its actual AIR-L body in `xa-air-rt-core-mod`,
%% and confirm non-sinks (`rt_add2`, `rt_b_cons`) fail the body audit.
xa_air_w13b_audit_sinks(Sinks, Errs) ->
    Rm = xa_air_rt_core_mod("x86-64"),
    case al_truthy(xa_air_err_p(Rm)) of
        true -> al_cons("b3-rt-core-mod-err", Errs);
        false ->
            RtM = case ((is_list(Rm) andalso Rm =/= []) andalso (al_car(Rm) =:= 'air-mod')) of
                true -> Rm;
                false -> al_cdr(Rm)
            end,
            RtFm = xa_air_sroa_fn_map(xa_air_mod_funcs(RtM), #{}),
            E1 = xa_air_w13b_audit_sink_list(Sinks, RtFm, Errs),
            E2 = case (maps:is_key("rt_add2", RtFm) andalso
                al_truthy(xa_air_w13b_audit_sink_fn(maps:get("rt_add2", RtFm, nil)))) of
                true -> al_cons("b3-non-sink-rt_add2-passed", E1);
                false -> E1
            end,
            case (maps:is_key("rt_b_cons", RtFm) andalso
                al_truthy(xa_air_w13b_audit_sink_fn(maps:get("rt_b_cons", RtFm, nil)))) of
                true -> al_cons("b3-non-sink-rt_b_cons-passed", E2);
                false -> E2
            end
    end.

%% Build a list of `n` copies of `v`.
xa_air_w13b_rep_n(N, V, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_air_w13b_rep_n(al_wrap((N - 1)), V, al_cons(V, Acc))
    end.

%% W13-B unit selftest: layout engine (x64 SysV, AArch64, Win64; Tier-1, Tier-2, raw-mv, standalone raw-mv, legacy
%% SIMD overflow), real AIR-body B3 sink audit & placement, `xa-air-dual-abi-desc` (XAO1 & XAO7), and ABI verifier.
xa_air_w13b_selftest() ->
    X64 = xa_air_ra_target_x64(),
    A64 = xa_air_ra_target_a64(),
    W64 = xa_air_ra_target_win64(),
    F17 = xa_air_w13b_rep_n(17, "f64", nil),
    F33 = xa_air_w13b_rep_n(33, "f64", nil),
    Lx17 = xa_air_int_arg_layout(X64, 'raw-f64-v2', F17, ["f64"]),
    La17 = xa_air_int_arg_layout(A64, 'raw-f64-v2', F17, ["f64"]),
    Lw17 = xa_air_int_arg_layout(W64, 'raw-f64-v2', F17, ["f64"]),
    Lx33 = xa_air_int_arg_layout(X64, 'raw-f64-v2', F33, ["f64"]),
    Lmv = xa_air_int_arg_layout(X64, 'raw-mv', ["val", "val"], ["i64", "f64", "val", "f64"]),
    Lmvw = xa_air_int_arg_layout(W64, 'raw-mv', ["val"], ["f64", "f64", "f64", "f64", "f64", "f64", "f64"]),
    E0 = xa_air_w13b_audit_sinks(xa_air_dual_b3_sinks(), nil),
    E1 = case ((xa_air_int_arg_slot(Lx17, 8) =:= [fp, "xmm8"]) andalso
        (xa_air_int_arg_slot(Lx17, 14) =:= [fp, "xmm14"]) andalso
        (xa_air_int_arg_slot(Lx17, 15) =:= [tier2, 0]) andalso
        (xa_air_int_arg_slot(Lx17, 16) =:= [tier2, 1]) andalso
        (xa_air_int_tier2_count(Lx17) =:= 2)) of
        true -> E0;
        false -> al_cons("x64-v2-17", E0)
    end,
    E2 = case ((xa_air_int_arg_slot(La17, 8) =:= [fp, "d16"]) andalso
        (xa_air_int_arg_slot(La17, 15) =:= [fp, "d23"]) andalso
        (xa_air_int_arg_slot(La17, 16) =:= [tier2, 0]) andalso
        (xa_air_int_tier2_count(La17) =:= 1)) of
        true -> E1;
        false -> al_cons("a64-v2-17", E1)
    end,
    E3 = case ((xa_air_int_arg_slot(Lw17, 5) =:= [fp, "xmm5"]) andalso
        (xa_air_int_arg_slot(Lw17, 6) =:= [extra, 0, fp]) andalso
        (xa_air_int_tier2_count(Lw17) =:= 0)) of
        true -> E2;
        false -> al_cons("win64-v2-unchanged", E2)
    end,
    E4 = case ((xa_air_int_arg_slot(Lx33, 31) =:= [tier2, 16]) andalso
        (xa_air_int_arg_slot(Lx33, 32) =:= [boxed]) andalso
        (xa_air_int_tier2_count(Lx33) =:= 17)) of
        true -> E3;
        false -> al_cons("x64-v2-33-boxed", E3)
    end,
    E5 = case ((xa_air_int_arg_slot(Lmv, 0) =:= [gpr, 0]) andalso
        (xa_air_int_ret_slot(Lmv, 0) =:= [gpr, "rax"]) andalso
        (xa_air_int_ret_slot(Lmv, 1) =:= [fp, "xmm0"]) andalso
        (xa_air_int_ret_slot(Lmv, 2) =:= [gpr, "rdx"]) andalso
        (xa_air_int_ret_slot(Lmv, 3) =:= [fp, "xmm1"]) andalso
        (xa_air_int_ret_slot(Lmvw, 5) =:= [fp, "xmm5"]) andalso
        (xa_air_int_ret_slot(Lmvw, 6) =:= ['fp-overflow', 6])) of
        true -> E4;
        false -> al_cons("raw-mv-layout", E4)
    end,
    B3Blk = xa_air_mk_blk(
        0,
        "cold_err",
        nil,
        al_vec([
            xa_air_mk_inst([["p0", "ptr"]], "l.alloc", [['imm-i', 16], ['imm-i', 0]], nil, nil, nil),
            xa_air_mk_inst(nil, "call.rt", [['imm-sym', "rt_err_type"]], nil, nil, nil),
            xa_air_mk_inst(nil, "call.rt", [['imm-sym', "rt_err_len_type"], [var, "x"]], nil, nil, nil)
        ]),
        xa_air_mk_term("unreachable", nil, nil, nil),
        ["cold"]
    ),
    B3Rw = xa_air_h2l_b3_box_at_sink(B3Blk, al_put(#{}, "x", true)),
    B3Is = xa_air_blk_insts(B3Rw),
    E6 = case ((al_len(B3Is) =:= 4) andalso
        (al_str(xa_air_inst_op(al_at(B3Is, 0))) =:= "l.alloc") andalso
        (al_str(xa_air_inst_op(al_at(B3Is, 1))) =:= "call.rt") andalso
        (al_str(xa_air_inst_op(al_at(B3Is, 2))) =:= "h.f64.box") andalso
        (al_str(xa_air_inst_op(al_at(B3Is, 3))) =:= "call.rt")) of
        true -> E5;
        false -> al_cons("b3-box-placement", E5)
    end,
    Wmod0 = xa_air_parse_mod(al_car(xa_std_parse_lisp("(air-module m (func __air_lam_pt-x_f64 ((x f64)) -> (f64) (block entry ((x f64)) (ret x))))"))),
    Wfn0 = case al_truthy(xa_air_err_p(Wmod0)) of
        true -> nil;
        false -> al_car(xa_air_mod_funcs(al_cdr(Wmod0)))
    end,
    Wmod = case (Wfn0 =:= nil orelse Wfn0 =:= []) of
        true -> Wmod0;
        false ->
            xa_air_ok(
                xa_air_mk_mod(
                    "m",
                    nil,
                    [
                        xa_air_mk_fn(
                            xa_air_fn_name(Wfn0),
                            xa_air_fn_params(Wfn0),
                            xa_air_fn_rets(Wfn0),
                            xa_air_fn_effects(Wfn0),
                            xa_air_fn_caps(Wfn0),
                            xa_air_fn_blocks(Wfn0),
                            xa_air_fn_valtbl(Wfn0),
                            xa_air_fn_valord(Wfn0),
                            xa_air_fn_blkidx(Wfn0),
                            ["closed-world"]
                        )
                    ],
                    nil
                )
            )
    end,
    Umod = xa_air_parse_mod(al_car(xa_std_parse_lisp("(air-module m (func __air_lam_q_f64 ((x f64)) -> (f64) (block entry ((x f64)) (ret x))))"))),
    Xao7Min = bytes_concat(["XAO7", bytes_u32(0), xa_air_st_zeros(88, nil)]),
    D1 = case al_truthy(xa_air_err_p(Wmod)) of
        true -> "";
        false -> xa_air_dual_abi_desc(nil, al_cdr(Wmod), nil, "OBJ")
    end,
    D7 = case al_truthy(xa_air_err_p(Wmod)) of
        true -> "";
        false -> xa_air_dual_abi_desc(nil, al_cdr(Wmod), true, Xao7Min)
    end,
    Du = case al_truthy(xa_air_err_p(Umod)) of
        true -> "";
        false -> xa_air_dual_abi_desc(nil, al_cdr(Umod), nil, "OBJ")
    end,
    P1 = xa_air_dual_abi_desc_extract(nil, D1),
    Recs = case is_list(P1) of
        true -> al_car(xa_std_parse_lisp(P1));
        false -> nil
    end,
    Rec0 = case (is_list(Recs) andalso Recs =/= []) of
        true -> al_car(Recs);
        false -> nil
    end,
    Wsym = case ((is_list(Rec0) andalso Rec0 =/= []) andalso (xa_list_len(Rec0) =:= 5)) of
        true -> al_nth(1, Rec0);
        false -> ""
    end,
    E7 = case (not is_list(P1)) of
        true -> al_cons(["b4-p1-nil", D1], E6);
        false -> case (not (D7 =:= Xao7Min)) of
            true -> al_cons("b4-xao7-modified", E6);
            false -> case (not (Du =:= "OBJ")) of
                true -> al_cons(["b4-user-name-spoof", Du], E6);
                false -> case (not ((is_list(Rec0) andalso Rec0 =/= []) andalso
                    (xa_list_len(Rec0) =:= 5) andalso
                    (al_nth(0, Rec0) =:= 'abi-desc') andalso
                    is_list(Wsym) andalso
                    (al_len(Wsym) > 24) andalso
                    al_truthy(string_eq_at(Wsym, 0, "__air_w_")) andalso
                    (al_sub(Wsym, al_wrap((al_len(Wsym) - 5)), al_len(Wsym)) =:= "_pt-x") andalso
                    (al_nth(2, Rec0) =:= [params, [0, "f64", fp, "xmm0"]]) andalso
                    (al_nth(3, Rec0) =:= [rets, [0, "f64", fp, "xmm0"]]) andalso
                    (al_nth(4, Rec0) =:= ['dropped-guards']))) of
                    true -> al_cons(["b4-shape", Rec0], E6);
                    false -> E6
                end
            end
        end
    end,
    W64Fn = xa_air_mk_fn(
        "__air_lam_w64_f7",
        [
            ["a0", "f64", nil],
            ["a1", "f64", nil],
            ["a2", "f64", nil],
            ["a3", "f64", nil],
            ["a4", "f64", nil],
            ["a5", "f64", nil],
            ["a6", "f64", nil]
        ],
        ["f64"],
        0,
        0,
        al_vec([]),
        #{},
        nil,
        #{},
        ["raw-f64-v2"]
    ),
    W64Ev = xa_be_x64_tier2_dump_ev_tgt(W64Fn, nil, W64),
    E8 = case ((string_find(W64Ev, "(5 f64 fp xmm5)", 0) >= 0) andalso
        (string_find(W64Ev, "(6 f64 extra (0 fp))", 0) >= 0) andalso
        (string_find(W64Ev, "xmm6", 0) < 0)) of
        true -> E7;
        false -> al_cons("win64-mir-dump-ev", E7)
    end,
    E9 = xa_air_w13b_verify_st(E8),
    case (E9 =:= nil orelse E9 =:= []) of
        true -> [true, "xa-air-w13b-selftest"];
        false -> [nil, "xa-air-w13b-selftest", lists:reverse(E9)]
    end.

%% Build a copy of caller function `fc` with `(attr abi abiv)` attached to its first instruction `ci0`.
xa_air_w13b_mk_abi_c(Fc, Cb0, Ci0, Abiv) ->
    Nb = xa_air_mk_blk(
        0,
        "e",
        xa_air_blk_params(Cb0),
        al_vec([
            xa_air_mk_inst(
                xa_air_inst_dsts(Ci0),
                xa_air_inst_op(Ci0),
                xa_air_inst_args(Ci0),
                xa_air_inst_facts(Ci0),
                xa_air_inst_src(Ci0),
                [al_cons("abi", Abiv)]
            )
        ]),
        xa_air_blk_term(Cb0),
        nil
    ),
    xa_air_mk_fn(
        xa_air_fn_name(Fc),
        xa_air_fn_params(Fc),
        xa_air_fn_rets(Fc),
        xa_air_fn_effects(Fc),
        xa_air_fn_caps(Fc),
        al_vec([Nb]),
        xa_air_fn_valtbl(Fc),
        xa_air_fn_valord(Fc),
        xa_air_fn_blkidx(Fc),
        nil
    ).

%% M1-Opus unit check: parsed W13-B internal attrs fail `xa-air-verify-str` and inconsistent `(attr abi ...)` fails `xa-air-verify-mod`.
xa_air_w13b_verify_st(Acc) ->
    PRmv = xa_air_verify_str("(air-module m (func f ((a val)) -> (val) (attrs raw-mv) (block e ((a val)) (ret a))))"),
    PV2 = xa_air_verify_str("(air-module m (func f ((a val)) -> (val) (attrs raw-f64-v2) (block e ((a val)) (ret a))))"),
    PCw = xa_air_verify_str("(air-module m (func f ((a val)) -> (val) (attrs closed-world) (block e ((a val)) (ret a))))"),
    Pr = xa_air_parse_str("(air-module m (func g ((a val)) -> (val val) (block e ((a val)) (ret a a))) (func c ((a val)) -> (val) (block e ((a val)) (= ((x val) (y val)) (call.u (sym g) a)) (ret x))))"),
    Fns = case al_truthy(al_car(Pr)) of
        true -> xa_air_mod_funcs(al_cdr(Pr));
        false -> nil
    end,
    Fg = al_nth(0, Fns),
    Fc = al_nth(1, Fns),
    FgRmv = xa_air_mk_fn(
        xa_air_fn_name(Fg),
        xa_air_fn_params(Fg),
        xa_air_fn_rets(Fg),
        xa_air_fn_effects(Fg),
        xa_air_fn_caps(Fg),
        xa_air_fn_blocks(Fg),
        xa_air_fn_valtbl(Fg),
        xa_air_fn_valord(Fg),
        xa_air_fn_blkidx(Fg),
        ["closed-world", "raw-mv"]
    ),
    Cb0 = al_at(xa_air_fn_blocks(Fc), 0),
    Ci0 = al_at(xa_air_blk_insts(Cb0), 0),
    VMiss = xa_air_verify_mod(xa_air_mk_mod("m", nil, [FgRmv, Fc], nil)),
    VBad = xa_air_verify_mod(
        xa_air_mk_mod(
            "m",
            nil,
            [FgRmv, xa_air_w13b_mk_abi_c(Fc, Cb0, Ci0, [['raw-f64-v2'], [params, "val"], [rets, "val", "val"]])],
            nil
        )
    ),
    VSwap = xa_air_verify_mod(
        xa_air_mk_mod(
            "m",
            nil,
            [FgRmv, xa_air_w13b_mk_abi_c(Fc, Cb0, Ci0, [['raw-mv'], [rets, "val"], [params, "val", "val"]])],
            nil
        )
    ),
    VStale = xa_air_verify_mod(
        xa_air_mk_mod(
            "m",
            nil,
            [Fg, xa_air_w13b_mk_abi_c(Fc, Cb0, Ci0, [['raw-mv'], [params, "val"], [rets, "val", "val"]])],
            nil
        )
    ),
    E1 = case (al_null(al_car(PRmv)) andalso al_null(al_car(PV2)) andalso al_null(al_car(PCw))) of
        true -> Acc;
        false -> al_cons("w13b-reserved-attr-parse", Acc)
    end,
    E2 = case (al_null(al_car(VMiss)) andalso
        al_null(al_car(VBad)) andalso
        al_null(al_car(VSwap)) andalso
        al_null(al_car(VStale))) of
        true -> E1;
        false -> al_cons("w13b-verify-abi-mod", E1)
    end,
    E2.

%% Build a string of `n` NUL bytes for minimal XAO7 framing selftest fixtures.
xa_air_st_zeros(N, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> xa_air_st_zeros(al_wrap((N - 1)), al_cons(bytes_byte(0), Acc))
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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


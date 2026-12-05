% [Alien pure view (erlang) | 330 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_kw_str/1, xa_air_rt_lbl_str/1, xa_air_rt_parse_ty/1, xa_air_rt_rev_map_vars/2, xa_air_rt_in_list_p/2, xa_air_rt_del_sym_loop/3, xa_air_rt_mk_st/3, xa_air_rt_st_open_p/1, xa_air_rt_st_bname/1, xa_air_rt_st_bparams/1, xa_air_rt_st_battrs/1, xa_air_rt_st_insts/1, xa_air_rt_st_fblks/1, xa_air_rt_st_vid/1, xa_air_rt_st_bid/1, xa_air_rt_st_used/1, xa_air_rt_st_sid/1, xa_air_rt_st_env/1, xa_air_rt_st_stys/1, xa_air_rt_st_svals/1, xa_air_rt_st_loops/1, xa_air_rt_st_target/1, xa_air_rt_st_sigs/1, xa_air_rt_st_rets/1, xa_air_rt_st_asids/1, xa_air_rt_st_with_cold/2, xa_air_rt_st_set_blk/7, xa_air_rt_st_set_ids/4, xa_air_rt_st_set_vars/6, xa_air_rt_st_set_svals/2, xa_air_rt_st_set_loops/2, xa_air_rt_fresh_name_loop/3, xa_air_rt_fresh_val/2, xa_air_rt_fresh_blk/2, xa_air_rt_open_blk/4, xa_air_rt_push_inst/2, xa_air_rt_close_blk/2, xa_air_rt_emit1_attrs/6, xa_air_rt_emit1/5, xa_air_rt_emit0_attrs/4, xa_air_rt_emit0/3, xa_air_rt_bind_slot/4, xa_air_rt_extract_bindings_names/2, xa_air_rt_shadow_env/2, xa_air_rt_scan_mut_loop/3, xa_air_rt_push_forms_acc/4, xa_air_rt_push_forms/3, xa_air_rt_push_impl_bodies/3, xa_air_rt_parse_param_list/2, xa_air_rt_parse_ret_list/2, xa_air_rt_parse_entry_names/2, xa_air_rt_parse_attrs/2, xa_air_rt_parse_routine_hdr/1, xa_air_rt_nogc_ext_p/1, xa_air_rt_default_sigs/0, xa_air_rt_scan_mod_sigs/2, xa_air_rt_s_form_p/2, xa_air_rt_s_name/1, xa_air_rt_s_binding/2, xa_air_rt_s_slice/2, xa_air_rt_s_mut_slice/2, xa_air_rt_s_params/4, xa_air_rt_s_zero/0, xa_air_rt_s_small_p/1, xa_air_rt_s_fact_add/4, xa_air_rt_s_fact_add_loop/6, xa_air_rt_s_fact_add_all/2, xa_air_rt_s_relax/3, xa_air_rt_s_dists_loop/3, xa_air_rt_s_dists/2, xa_air_rt_s_bound/3, xa_air_rt_s_direct_p/4, xa_air_rt_s_prove/4, xa_air_rt_s_rev/2, xa_air_rt_s_atoms/2, xa_air_rt_s_src_edges/3, xa_air_rt_s_feasible_p/1, xa_air_rt_s_split/5, xa_air_rt_s_elim_pair/3, xa_air_rt_s_elim_ins/3, xa_air_rt_s_elim/2, xa_air_rt_s_elim_all/2, xa_air_rt_s_shift/4, xa_air_rt_s_max/2, xa_air_rt_s_join_dst/5, xa_air_rt_s_join_src/5, xa_air_rt_s_common/3, xa_air_rt_s_join/2, xa_air_rt_s_join_all/2, xa_air_rt_s_mentions_p/2, xa_air_rt_s_assigned/2, xa_air_rt_s_room_p/3, xa_air_rt_s_room_keys/5, xa_air_rt_s_syms/2, xa_air_rt_s_flow_syms/2, xa_air_rt_s_value_syms/2, xa_air_rt_s_rel_add/3, xa_air_rt_s_rel_any_p/2, xa_air_rt_s_rel_flow/4, xa_air_rt_s_rel_binds/3, xa_air_rt_s_rel_pass/3, xa_air_rt_s_rel_fix/2, xa_air_rt_s_relevant/2, xa_air_rt_s_slice_syms/2, xa_air_rt_s_rel_map/2, xa_air_rt_s_rel_p/2, xa_air_rt_s_small_lit/1, xa_air_rt_s_lin_atom/2, xa_air_rt_s_lin_peel/2, xa_air_rt_s_lin_sum/4, xa_air_rt_s_lin/3, xa_air_rt_s_fact_lin/4, xa_air_rt_s_rel_lin/3, xa_air_rt_s_nonneg_p/2, xa_air_rt_s_cmp_facts/6, xa_air_rt_s_cmp_facts_lin/6, xa_air_rt_s_cond_facts/4, xa_air_rt_s_conj_facts/4, xa_air_rt_s_assign_if/4, xa_air_rt_s_assign/4, xa_air_rt_s_assign_lin/3, xa_air_rt_s_check_mode/5, xa_air_rt_s_provable/3, xa_air_rt_s_cands_ys/6, xa_air_rt_s_loop_cands/4, xa_air_rt_s_brk_elim/4, xa_air_rt_s_expr/4, xa_air_rt_s_bool_args/5, xa_air_rt_s_expr_type/3, xa_air_rt_s_binop_p/1, xa_air_rt_s_binop_target/1, xa_air_rt_s_shift_p/1, xa_air_rt_s_shift_cnt/1, xa_air_rt_s_bindings/5, xa_air_rt_s_let_bindings/8, xa_air_rt_s_sym_names/2, xa_air_rt_s_stmts/6, xa_air_rt_s_scope/4, xa_air_rt_s_arm/4, xa_air_rt_s_while_fix/5, xa_air_rt_s_stmt/4, xa_air_rt_s_expand/1, xa_air_rt_bin_alu_op/1, xa_air_rt_cmp_op/1, xa_air_rt_fbin_op/1, xa_air_rt_fcmp_op/1, xa_air_rt_target_chain/1, xa_air_rt_target_apple_p/1, xa_air_rt_target_windows_p/1, xa_air_rt_target_pal_sys_p/1, xa_air_rt_sys_pal_name/1, xa_air_rt_apple_sys_pal_name/1, xa_air_rt_find_impl_arm/2, xa_air_rt_pick_impl_chain/2, xa_air_rt_pick_impl/2, xa_air_rt_sids_ops/3, xa_air_rt_diff_sids_loop/4, xa_air_rt_mk_blk_params/6, xa_air_rt_patch_last_jump/4, xa_air_rt_patch_fblks_loop/5, xa_air_rt_close_with_jump/3, xa_air_rt_int_lit_p/1, xa_air_rt_const_true_p/1, xa_air_rt_b1_expr_p/1, xa_air_rt_scan_break_loop/2, xa_air_rt_disp_ok_p/1, xa_air_rt_peel_i64_const/2, xa_air_rt_peel_base/1, xa_air_rt_match_scaled/2, xa_air_rt_native_sib_scale/1, xa_air_rt_fold_mem/3, xa_air_rt_step_cond/7, xa_air_rt_tc_slot_ty/1, xa_air_rt_eval_var/2, xa_air_rt_parse_mv_bindings/2, xa_air_rt_fresh_mv_dsts/5, xa_air_rt_apply_unop/3, xa_air_rt_s_guard/5, xa_air_rt_s_guards_loop/5, xa_air_rt_s_guarded/2, xa_air_rt_s_idx_specs/4, xa_air_rt_s_byte_at/5, xa_air_rt_s_load_u64/5, xa_air_rt_s_byte_put/6, xa_air_rt_finish_expr_call/4, xa_air_rt_collect_ops/2, xa_air_rt_finish_stmt_call/4, xa_air_rt_step/3, xa_air_rt_apply_k_unit/2, xa_air_rt_apply_k_val/3, xa_air_rt_bind_list_slots/2, xa_air_rt_eval_args/6, xa_air_rt_step_expr/3, xa_air_rt_step_stmt/3, xa_air_rt_seed_params/2, xa_air_rt_lower_routine_sigs/3, xa_air_rt_lower_routine/2, xa_air_rt_split_mod_items/3, xa_air_rt_lower_routines_seq/4, xa_air_rt_lower_routines/3, xa_air_rt_lower_mod_items/5, xa_air_rt_lower_mod_opts/4, xa_air_rt_lower_mod/3, xa_air_rt_routine_name/1, xa_air_rt_build_ov_map/2, xa_air_rt_merge_base_loop/4, xa_air_rt_merge_ov_loop/4, xa_air_rt_merge_routines/2, xa_air_rt_merge_routine_groups/2, xa_air_rt_flatten_data/2, xa_air_rt_lower_mod_groups/4, xa_air_rt_core_data/0, xa_air_rt_core_io_err_routines/0, xa_air_rt_core_gc_routines/0, xa_air_rt_core_num_routines/0, xa_air_rt_core_list_routines/0, xa_air_rt_core_str_routines/0, xa_air_rt_core_vec_io_routines/0, xa_air_rt_core_routines/0, xa_air_rt_core_mod/1, xa_air_rt_variadic_rt_p/1, xa_air_rt_reg_entry_aliases/3, xa_air_rt_reg_entry_names/3, xa_air_rt_build_fn_lbl_loop/2, xa_air_rt_core_fn_lbl_map/0, xa_air_rt_full_data_forms/0, xa_air_rt_full_data_forms_pal/1, xa_air_rt_full_merged_forms/0, xa_air_rt_add_tramp_lbls/1, xa_air_rt_full_merged_forms_for/1, xa_air_rt_full_mod/1, xa_air_rt_full_mod_and_lbl_map/1, xa_air_rt_hdr_lbl_loop/2, xa_air_rt_full_fn_lbl_map/0, xa_air_rt_bclo_add_specs/2, xa_air_rt_bclo_table/0, xa_air_rt_new_bclo_p/3, xa_air_rt_add_bclo/4, xa_air_rt_resolve_clo_lbl/1, xa_air_rt_push_vec_elems/4, xa_air_rt_air_tag_sym_p/1, xa_air_rt_scan_list_bclos/5, xa_air_rt_scan_sexp_bclos/4, xa_air_rt_collect_insts_bclos/6, xa_air_rt_collect_blks_bclos/6, xa_air_rt_collect_fns_bclos/4, xa_air_rt_collect_bclo_refs/2, xa_air_rt_trap_label/1, xa_air_rt_shake_add_clo_ref/2, xa_air_rt_shake_fn_refs_inst/2, xa_air_rt_shake_fn_refs_term/2, xa_air_rt_shake_scan_insts/4, xa_air_rt_shake_scan_blks/4, xa_air_rt_shake_scan_mod_fns/2, xa_air_rt_shake_collect_entry_names/3, xa_air_rt_shake_reg_attr_aliases/3, xa_air_rt_shake_build_rt_maps/4, xa_air_rt_shake_worklist/4, xa_air_rt_shake_filter_fns/3, xa_air_rt_shake_mod/3, xa_air_rt_raw_push_list/2, xa_air_rt_raw_push_let_inits/2, xa_air_rt_raw_scan_body/4, xa_air_rt_raw_build_maps_and_lbls/6, xa_air_rt_raw_build_maps/5, xa_air_rt_raw_worklist/6, xa_air_rt_raw_filter_forms/3, xa_air_rt_static_target_p/1, xa_air_rt_pal_data_label_set/2, xa_air_rt_pal_ffi_str_p/1, xa_air_rt_pal_nonffi_label_set/2, xa_air_rt_drop_pal_data/4, xa_air_rt_shake_core_roots/0, xa_air_rt_shaken_raw_from_refs_opts/5, xa_air_rt_shaken_mod_from_refs_opts/4, xa_air_rt_full_raw_and_lbl_map/0, xa_air_rt_rform_names_map/2, xa_air_rt_fn_bclo_list/2, xa_air_rt_fns_bclo_lists/3, xa_air_rt_merge_bclo_list/3, xa_air_rt_merge_fn_bclo_lists/3, xa_air_rt_bclo_refs_from_fn_lists/4, xa_air_rt_shaken_mod_and_lbl_map_opts/4, xa_air_rt_shaken_mod_and_lbl_map/3, xa_air_rt_shaken_mod/3, xa_air_rt_jit_syms_dedup/3, xa_air_rt_emit_tail_guard_x64_onto/1, xa_air_rt_raw_fd_ptr_sym_p/1, xa_air_rt_jit_skip_key_p/1, xa_air_rt_jit_filter_keys/2, xa_air_rt_jit_syms_from/1, xa_air_rt_jit_syms/0, xa_air_rt_jit_ref_p/1, xa_air_rt_any_jit_ref_p/1, xa_air_rt_jit_fn_name_p/1, xa_air_rt_any_jit_fn_p/1, xa_air_rt_mod_uses_jit_p/1, xa_air_rt_filter_defined_syms/3, xa_air_rt_fn_names_map/2, xa_air_rt_fn_subset_p/2, xa_air_rt_m4b_pad_pair_p/2, xa_air_rt_m4b_unwind_pads/2, xa_air_rt_m4b_after_label/2, xa_air_rt_m4b_pad_reloads_p/4, xa_air_rt_m4b_stale_pads/3, xa_air_rt_m4b_str_in_p/2, xa_air_rt_m4b_selftest/0, xa_air_rt_check_gc_nogc_slots/3, xa_air_rt_find_fn/2, xa_air_rt_valtbl_has_val_p/2, xa_air_rt_insts_call_p/4, xa_air_rt_blks_call_p/4, xa_air_rt_fn_calls_p/2, xa_air_rt_blks_ret_op/3, xa_air_rt_fn_ret_op/1, xa_air_rt_selftest_arch_td_p/2, xa_air_rt_selftest/0, xa_air_rt_index_routine_groups/4, xa_air_rt_emit_routine_groups/3, xa_air_rt_merge_routine_groups_indexed/1, xa_air_rt_shaken_raw_from_refs/3, xa_air_rt_raw_worklist_indexed/7, xa_air_rt_raw_live_data/3, xa_air_rt_live_data_forms/4, xa_air_rt_static_data_items/4, xa_air_rt_live_data_items/4, xa_air_rt_bclo_refs_from_lists/2, xa_air_rt_named_forms/1, xa_air_rt_index_forms_by_name/2, xa_air_rt_names_to_forms/3]).

%% Normalizes an Alien-S v2 keyword (symbol, string, or nil) to a lowercase string for dispatch.
xa_air_rt_kw_str(X) ->
    case (X =:= nil orelse X =:= []) of
        true -> "nil";
        false -> case is_atom(X) of
            true -> symbol_to_string(X);
            false -> case is_list(X) of
                true -> string:lowercase(X);
                false -> nil
            end
        end
    end.

%% Extracts a routine, data, or symbol label name verbatim from a string or symbol.
xa_air_rt_lbl_str(X) ->
    case is_list(X) of
        true -> X;
        false -> case is_atom(X) of
            true -> symbol_to_string(X);
            false -> nil
        end
    end.

%% Parses and validates an Alien-S v2 type designator against the AIR type system: a scalar type name, or a
%% `(vec ELEM LANES)` SIMD vector type (canonicalized by the AIR type parser).
xa_air_rt_parse_ty(X) ->
    case is_atom(X) of
        true -> S = symbol_to_string(X),
        case al_truthy(xa_air_type_valid_p(S)) of
            true -> S;
            false -> error(("xa-air-rt: invalid type " ++ S))
        end;
        false -> case is_list(X) of
            true -> case al_truthy(xa_air_type_valid_p(X)) of
                true -> X;
                false -> error(("xa-air-rt: invalid type " ++ X))
            end;
            false -> case (is_list(X) andalso X =/= []) of
                true -> R = xa_air_parse_type(X),
                case al_truthy(xa_air_err_p(R)) of
                    true -> error(al_cdr(R));
                    false -> al_cdr(R)
                end;
                false -> error("xa-air-rt: type must be symbol, string or (vec ELEM LANES)")
            end
        end
    end.

%% Wraps a list of SSA variable names into (var name) AIR operands in original order.
xa_air_rt_rev_map_vars(Vnames, Acc) ->
    case (Vnames =:= nil orelse Vnames =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_rev_map_vars(al_cdr(Vnames), al_cons([var, al_car(Vnames)], Acc))
    end.

%% Tail-recursive equality membership check for small Stage-0 slot-ID and symbol lists.
xa_air_rt_in_list_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xa_air_rt_in_list_p(X, al_cdr(Xs))
        end
    end.

%% Removes all occurrences of a symbol from a list while preserving relative order.
xa_air_rt_del_sym_loop(Xs, Nm, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Xs) =:= Nm) of
            true -> xa_air_rt_del_sym_loop(al_cdr(Xs), Nm, Acc);
            false -> xa_air_rt_del_sym_loop(al_cdr(Xs), Nm, al_cons(al_car(Xs), Acc))
        end
    end.

%% Allocates a fresh 7-slot hot / 9-slot cold SSA lowering state for one Alien-S v2 routine.
xa_air_rt_mk_st(Target, FnSigs, FnRets) ->
    al_vec([0, nil, nil, al_vec([0, #{}, #{}, #{}, nil, Target, FnSigs, FnRets, nil]), 0, #{}, nil]).

%% Reports whether the lowerer currently has an open basic block accepting instructions.
xa_air_rt_st_open_p(St) ->
    (not al_null(al_at(St, 6))).

%% Returns the label name of the currently open basic block, or nil when closed.
xa_air_rt_st_bname(St) ->
    B = al_at(St, 6),
    case (B =:= nil orelse B =:= []) of
        true -> nil;
        false -> al_at(B, 0)
    end.

%% Returns the SSA block-parameter list of the currently open basic block, or nil when closed.
xa_air_rt_st_bparams(St) ->
    B = al_at(St, 6),
    case (B =:= nil orelse B =:= []) of
        true -> nil;
        false -> al_at(B, 1)
    end.

%% Returns the attribute list (e.g. loop-header) of the currently open basic block.
xa_air_rt_st_battrs(St) ->
    B = al_at(St, 6),
    case (B =:= nil orelse B =:= []) of
        true -> nil;
        false -> al_at(B, 2)
    end.

%% Returns the reversed instruction accumulator for the currently open basic block.
xa_air_rt_st_insts(St) ->
    al_at(St, 1).

%% Returns the reversed list of already-closed raw basic blocks for the current routine.
xa_air_rt_st_fblks(St) ->
    al_at(St, 2).

%% Returns the next monotonically increasing SSA value-ID counter from the hot state.
xa_air_rt_st_vid(St) ->
    al_at(St, 0).

%% Returns the next basic-block-ID counter from the hot state.
xa_air_rt_st_bid(St) ->
    al_at(St, 4).

%% Returns the map of already-allocated SSA value and block names to prevent collisions.
xa_air_rt_st_used(St) ->
    al_at(St, 5).

%% Returns the next lexical variable slot-ID counter from the cold state.
xa_air_rt_st_sid(St) ->
    al_at(al_at(St, 3), 0).

%% Returns the lexical variable-name to slot-ID map active at the current program point.
xa_air_rt_st_env(St) ->
    al_at(al_at(St, 3), 1).

%% Returns the slot-ID to AIR type map for all lexical variables in the current routine.
xa_air_rt_st_stys(St) ->
    al_at(al_at(St, 3), 2).

%% Returns the current SSA operand map (slot-ID -> AIR operand) tracking mutable variable versions.
xa_air_rt_st_svals(St) ->
    al_at(al_at(St, 3), 3).

%% Returns the stack of enclosing while-loop descriptors used to lower break and continue.
xa_air_rt_st_loops(St) ->
    al_at(al_at(St, 3), 4).

%% Returns the compilation target string ("x86-64", "aarch64", or "portable") for impl selection.
xa_air_rt_st_target(St) ->
    al_at(al_at(St, 3), 5).

%% Returns the module-wide routine-name to return-type-list map for call lowering.
xa_air_rt_st_sigs(St) ->
    al_at(al_at(St, 3), 6).

%% Returns the declared return-type list of the routine currently being lowered.
xa_air_rt_st_rets(St) ->
    al_at(al_at(St, 3), 7).

%% Returns the ordered list of in-scope lexical slot IDs eligible for join-point block parameters.
xa_air_rt_st_asids(St) ->
    al_at(al_at(St, 3), 8).

%% Functionally replaces the 9-slot cold state vector while keeping all hot slots.
xa_air_rt_st_with_cold(St, Ncold) ->
    al_vec([al_at(St, 0), al_at(St, 1), al_at(St, 2), Ncold, al_at(St, 4), al_at(St, 5), al_at(St, 6)]).

%% Updates the open basic block descriptor, current instruction list, and closed block list.
xa_air_rt_st_set_blk(St, Cbid, Bname, Bparams, Battrs, InstsRev, FblksRev) ->
    al_vec([
        al_at(St, 0),
        InstsRev,
        FblksRev,
        al_at(St, 3),
        al_at(St, 4),
        al_at(St, 5),
        case (Cbid =:= nil orelse Cbid =:= []) of
            true -> nil;
            false -> al_vec([Bname, Bparams, Battrs])
        end
    ]).

%% Updates the SSA value/block ID counters and reserved-name set after allocating a fresh name.
xa_air_rt_st_set_ids(St, Vid, Bid, Used) ->
    al_vec([Vid, al_at(St, 1), al_at(St, 2), al_at(St, 3), Bid, Used, al_at(St, 6)]).

%% Replaces lexical environment, slot-type/value maps, and active slot-ID list on scope changes.
xa_air_rt_st_set_vars(St, SidCnt, Env, Stys, Svals, Asids) ->
    C = al_at(St, 3),
    xa_air_rt_st_with_cold(
        St,
        al_vec([SidCnt, Env, Stys, Svals, al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), Asids])
    ).

%% Replaces only the current slot-ID to SSA-operand map (used on set! and CFG joins).
xa_air_rt_st_set_svals(St, Svals) ->
    C = al_at(St, 3),
    xa_air_rt_st_with_cold(
        St,
        al_vec([
            al_at(C, 0),
            al_at(C, 1),
            al_at(C, 2),
            Svals,
            al_at(C, 4),
            al_at(C, 5),
            al_at(C, 6),
            al_at(C, 7),
            al_at(C, 8)
        ])
    ).

%% Replaces the active while-loop stack when entering or leaving a loop body.
xa_air_rt_st_set_loops(St, Loops) ->
    C = al_at(St, 3),
    xa_air_rt_st_with_cold(
        St,
        al_vec([
            al_at(C, 0),
            al_at(C, 1),
            al_at(C, 2),
            al_at(C, 3),
            Loops,
            al_at(C, 5),
            al_at(C, 6),
            al_at(C, 7),
            al_at(C, 8)
        ])
    ).

%% Probes prefixed numeric candidates until finding an unused SSA value or block name.
xa_air_rt_fresh_name_loop(Pfx, Id, Used) ->
    Cand = (Pfx ++ number_to_string(Id)),
    case al_truthy(xa_sb_has_p(Cand, Used)) of
        true -> xa_air_rt_fresh_name_loop(Pfx, al_wrap((Id + 1)), Used);
        false -> [Cand, al_wrap((Id + 1)), xa_sb_put(Cand, true, Used)]
    end.

%% Allocates a collision-free SSA value name with the given prefix and advances the value counter.
xa_air_rt_fresh_val(Pfx, St) ->
    R = xa_air_rt_fresh_name_loop(Pfx, xa_air_rt_st_vid(St), xa_air_rt_st_used(St)),
    al_cons(al_nth(0, R), xa_air_rt_st_set_ids(St, al_nth(1, R), xa_air_rt_st_bid(St), al_nth(2, R))).

%% Allocates a collision-free basic block label with the given prefix and advances the block counter.
xa_air_rt_fresh_blk(Pfx, St) ->
    R = xa_air_rt_fresh_name_loop(Pfx, xa_air_rt_st_bid(St), xa_air_rt_st_used(St)),
    al_cons(al_nth(0, R), xa_air_rt_st_set_ids(St, xa_air_rt_st_vid(St), al_nth(1, R), al_nth(2, R))).

%% Opens a new basic block with empty instruction list, ready to receive lowered AIR instructions.
xa_air_rt_open_blk(Bname, Bparams, Battrs, St) ->
    xa_air_rt_st_set_blk(St, 1, Bname, Bparams, Battrs, nil, xa_air_rt_st_fblks(St)).

%% Appends an AIR instruction to the currently open block, dropping instructions in unreachable code.
xa_air_rt_push_inst(Ins, St) ->
    case (not al_truthy(xa_air_rt_st_open_p(St))) of
        true -> St;
        false ->
            al_vec([
                al_at(St, 0),
                al_cons(Ins, al_at(St, 1)),
                al_at(St, 2),
                al_at(St, 3),
                al_at(St, 4),
                al_at(St, 5),
                al_at(St, 6)
            ])
    end.

%% Finalizes the open basic block with its terminator and pushes it onto the closed-blocks list.
xa_air_rt_close_blk(Term, St) ->
    case (not al_truthy(xa_air_rt_st_open_p(St))) of
        true -> St;
        false ->
            Fb = [
                xa_air_rt_st_bname(St),
                xa_air_rt_st_bparams(St),
                lists:reverse(xa_air_rt_st_insts(St)),
                Term,
                xa_air_rt_st_battrs(St)
            ],
            xa_air_rt_st_set_blk(St, nil, nil, nil, nil, nil, al_cons(Fb, xa_air_rt_st_fblks(St)))
    end.

%% Emits a single-result AIR instruction with attributes, returning ((var . ty) . next-state); the fresh
%% name and the instruction push share one hot-state rebuild (the push is dropped in unreachable code).
xa_air_rt_emit1_attrs(Pfx, Ty, Op, Args, Attrs, St) ->
    R = xa_air_rt_fresh_name_loop(Pfx, al_at(St, 0), al_at(St, 5)),
    Vn = al_car(R),
    Ins = xa_air_mk_inst([[Vn, Ty]], Op, Args, nil, nil, Attrs),
    Insts = case al_null(al_at(St, 6)) of
        true -> al_at(St, 1);
        false -> al_cons(Ins, al_at(St, 1))
    end,
    al_cons(al_cons([var, Vn], Ty), al_vec([al_nth(1, R), Insts, al_at(St, 2), al_at(St, 3), al_at(St, 4), al_nth(2, R), al_at(St, 6)])).

%% Emits a single-result AIR instruction without extra attributes, returning ((var . ty) . next-state).
xa_air_rt_emit1(Pfx, Ty, Op, Args, St) ->
    xa_air_rt_emit1_attrs(Pfx, Ty, Op, Args, nil, St).

%% Emits a zero-result side-effecting AIR instruction carrying explicit attributes (e.g. memory ordering).
xa_air_rt_emit0_attrs(Op, Args, Attrs, St) ->
    xa_air_rt_push_inst(xa_air_mk_inst(nil, Op, Args, nil, nil, Attrs), St).

%% Emits a zero-result side-effecting AIR instruction (stores, fences, memcpy, void calls).
xa_air_rt_emit0(Op, Args, St) ->
    xa_air_rt_emit0_attrs(Op, Args, nil, St).

%% Allocates a new lexical slot ID, binding a source variable name to its AIR type and initial operand.
xa_air_rt_bind_slot(Nm, Ty, Op, St) ->
    Sid = xa_air_rt_st_sid(St),
    Env = xa_sb_put(Nm, Sid, xa_air_rt_st_env(St)),
    Stys = xa_sb_put(Sid, Ty, xa_air_rt_st_stys(St)),
    Svals = xa_sb_put(Sid, Op, xa_air_rt_st_svals(St)),
    Asids = al_cons(Sid, xa_air_rt_st_asids(St)),
    xa_air_rt_st_set_vars(St, al_wrap((Sid + 1)), Env, Stys, Svals, Asids).

%% Collects identifier names introduced by a let/let*/let-mv binding list for shadowing analysis.
xa_air_rt_extract_bindings_names(Bs, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Acc;
        false ->
            B = al_car(Bs),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true ->
                    Nm = xa_air_ident_str(al_car(B)),
                    xa_air_rt_extract_bindings_names(
                        al_cdr(Bs),
                        case is_list(Nm) of
                            true -> al_cons(Nm, Acc);
                            false -> Acc
                        end
                    );
                false -> xa_air_rt_extract_bindings_names(al_cdr(Bs), Acc)
            end
    end.

%% Masks shadowed local variable names to nil in a scan environment so inner set! forms are ignored.
xa_air_rt_shadow_env(Names, Env) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Env;
        false -> xa_air_rt_shadow_env(al_cdr(Names), xa_sb_put(al_car(Names), nil, Env))
    end.

%% Worklist-scans a while-loop body for outer slot IDs mutated by set! to determine loop-header SSA params.
xa_air_rt_scan_mut_loop(Wl, SidsRev, Seen) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> lists:reverse(SidsRev);
        false ->
            Item = al_car(Wl),
            Rem = al_cdr(Wl),
            Form = al_car(Item),
            Env = al_cdr(Item),
            case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form)))) of
                true -> xa_air_rt_scan_mut_loop(Rem, SidsRev, Seen);
                false ->
                    Hd = xa_air_rt_kw_str(al_car(Form)),
                    case (Hd =:= "set!") of
                        true -> Nm = xa_air_ident_str(al_nth(1, Form)),
                        H = case is_list(Nm) of
                            true -> xa_sb_get(Nm, Env);
                            false -> nil
                        end,
                        Sid = case (H =:= nil orelse H =:= []) of
                            true -> nil;
                            false -> al_cdr(H)
                        end,
                        case ((not (Sid =:= nil orelse Sid =:= [])) andalso al_null(xa_air_rt_in_list_p(Sid, Seen))) of
                            true -> xa_air_rt_scan_mut_loop(Rem, al_cons(Sid, SidsRev), al_cons(Sid, Seen));
                            false -> xa_air_rt_scan_mut_loop(Rem, SidsRev, Seen)
                        end;
                        false -> case ((Hd =:= "let") orelse (Hd =:= "let*")) of
                            true -> Bnames = xa_air_rt_extract_bindings_names(al_nth(1, Form), nil),
                            Nenv = xa_air_rt_shadow_env(Bnames, Env),
                            Body = al_cdr(al_cdr(Form)),
                            Wl1 = xa_air_rt_push_forms(Body, Nenv, Rem),
                            xa_air_rt_scan_mut_loop(Wl1, SidsRev, Seen);
                            false -> case (Hd =:= "let-mv") of
                                true -> Bnames_1 = xa_air_rt_extract_bindings_names(al_nth(1, Form), nil),
                                Nenv_1 = xa_air_rt_shadow_env(Bnames_1, Env),
                                Body_1 = al_cdr(al_cdr(al_cdr(Form))),
                                Wl1_1 = xa_air_rt_push_forms(Body_1, Nenv_1, Rem),
                                xa_air_rt_scan_mut_loop(Wl1_1, SidsRev, Seen);
                                false -> case (Hd =:= "if") of
                                    true -> W0 = case (xa_list_len(Form) >= 4) of
                                        true -> al_cons(al_cons(al_nth(3, Form), Env), Rem);
                                        false -> Rem
                                    end,
                                    W1 = case (xa_list_len(Form) >= 3) of
                                        true -> al_cons(al_cons(al_nth(2, Form), Env), W0);
                                        false -> W0
                                    end,
                                    xa_air_rt_scan_mut_loop(W1, SidsRev, Seen);
                                    false -> case ((Hd =:= "progn") orelse (Hd =:= "when") orelse (Hd =:= "unless") orelse (Hd =:= "while")) of
                                        true -> Sub = case (Hd =:= "progn") of
                                            true -> al_cdr(Form);
                                            false -> al_cdr(al_cdr(Form))
                                        end,
                                        xa_air_rt_scan_mut_loop(xa_air_rt_push_forms(Sub, Env, Rem), SidsRev, Seen);
                                        false -> case (Hd =:= "impl") of
                                            true -> Wl1_2 = xa_air_rt_push_impl_bodies(al_cdr(Form), Env, Rem),
                                            xa_air_rt_scan_mut_loop(Wl1_2, SidsRev, Seen);
                                            false -> xa_air_rt_scan_mut_loop(Rem, SidsRev, Seen)
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Pairs each form with its lexical scan environment and prepends them onto the mutation-scan worklist.
xa_air_rt_push_forms_acc(Xs, Env, Acc, Wl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_rev_prepend(Acc, Wl);
        false -> xa_air_rt_push_forms_acc(al_cdr(Xs), Env, al_cons(al_cons(al_car(Xs), Env), Acc), Wl)
    end.

%% Enqueues a sequence of AST forms under one scan environment onto the mutation-scan worklist.
xa_air_rt_push_forms(Xs, Env, Wl) ->
    xa_air_rt_push_forms_acc(Xs, Env, nil, Wl).

%% Enqueues all target-conditional (impl ...) arm bodies for conservative loop-mutation analysis.
xa_air_rt_push_impl_bodies(Arms, Env, Wl) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> Wl;
        false ->
            Arm = al_car(Arms),
            xa_air_rt_push_impl_bodies(
                al_cdr(Arms),
                Env,
                case (is_list(Arm) andalso Arm =/= []) of
                    true -> xa_air_rt_push_forms(al_cdr(Arm), Env, Wl);
                    false -> Wl
                end
            )
    end.

%% Parses an Alien-S v2 routine parameter list ((name ty) ...) into AIR parameter descriptors.
xa_air_rt_parse_param_list(Pforms, Acc) ->
    case (Pforms =:= nil orelse Pforms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Pforms),
            case (not ((is_list(P) andalso P =/= []) andalso (xa_list_len(P) =:= 2))) of
                true -> error("xa-air-rt: routine param must be (name ty)");
                false ->
                    Nm = xa_air_ident_str(al_nth(0, P)),
                    Ty = xa_air_rt_parse_ty(al_nth(1, P)),
                    xa_air_rt_parse_param_list(al_cdr(Pforms), al_cons([Nm, Ty, nil], Acc))
            end
    end.

%% Parses and validates a routine's (-> (ty ...)) return-type list.
xa_air_rt_parse_ret_list(Rforms, Acc) ->
    case (Rforms =:= nil orelse Rforms =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_parse_ret_list(al_cdr(Rforms), al_cons(xa_air_rt_parse_ty(al_car(Rforms)), Acc))
    end.

%% Extracts string label aliases from an (entry ...) routine attribute.
xa_air_rt_parse_entry_names(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = xa_air_rt_lbl_str(al_car(Xs)),
            case is_list(S) of
                true -> xa_air_rt_parse_entry_names(al_cdr(Xs), al_cons(S, Acc));
                false -> error("xa-air-rt: invalid entry alias name")
            end
    end.

%% Parses a routine's (attrs ...) clause into normalized AIR attribute strings and (entry ...) pairs.
xa_air_rt_parse_attrs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Xs),
            case (is_atom(A) orelse is_list(A)) of
                true -> xa_air_rt_parse_attrs(al_cdr(Xs), al_cons(xa_air_rt_kw_str(A), Acc));
                false -> case ((is_list(A) andalso A =/= []) andalso al_truthy(xa_air_proper_list_p(A))) of
                    true -> Hd = xa_air_rt_kw_str(al_car(A)),
                    case (Hd =:= "entry") of
                        true ->
                            xa_air_rt_parse_attrs(
                                al_cdr(Xs),
                                al_cons(al_cons("entry", xa_air_rt_parse_entry_names(al_cdr(A), nil)), Acc)
                            );
                        false -> xa_air_rt_parse_attrs(al_cdr(Xs), al_cons(al_cons(Hd, al_cdr(A)), Acc))
                    end;
                    false -> error("xa-air-rt: invalid routine attr")
                end
            end
    end.

%% Parses a top-level (routine name params [-> rets] [(attrs ...)] body...) header.
xa_air_rt_parse_routine_hdr(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) >= 3))) of
        true -> error("xa-air-rt: malformed routine form");
        false ->
            Hd = xa_air_rt_kw_str(al_nth(0, Form)),
            Fname = xa_air_rt_lbl_str(al_nth(1, Form)),
            Params = xa_air_rt_parse_param_list(al_nth(2, Form), nil),
            Tail0 = al_cdr(al_cdr(al_cdr(Form))),
            HasArrow = ((is_list(Tail0) andalso Tail0 =/= []) andalso (xa_air_rt_kw_str(al_car(Tail0)) =:= "->")),
            Rets = case al_truthy(HasArrow) of
                true ->
                    Rf = al_nth(1, Tail0),
                    case (Rf =:= nil orelse Rf =:= []) of
                        true -> nil;
                        false -> xa_air_rt_parse_ret_list(Rf, nil)
                    end;
                false -> nil
            end,
            Tail1 = case al_truthy(HasArrow) of
                true -> al_cdr(al_cdr(Tail0));
                false -> Tail0
            end,
            HasAttrs = ((is_list(Tail1) andalso Tail1 =/= []) andalso
                al_pairp(al_car(Tail1)) andalso
                (xa_air_rt_kw_str(al_car(al_car(Tail1))) =:= "attrs")),
            Attrs = case al_truthy(HasAttrs) of
                true -> xa_air_rt_parse_attrs(al_cdr(al_car(Tail1)), nil);
                false -> nil
            end,
            Body = case al_truthy(HasAttrs) of
                true -> al_cdr(Tail1);
                false -> Tail1
            end,
            case ((not (Hd =:= "routine")) orelse (not is_list(Fname))) of
                true -> error("xa-air-rt: expected (routine name ...)");
                false -> [Fname, Params, Rets, Attrs, Body]
            end
    end.

%% Reports whether an external hand-assembled trampoline symbol is a non-GC leaf (read/write only).
xa_air_rt_nogc_ext_p(Fnm) ->
    (Fnm =:= "rt_sha256_blocks_shani").

%% Seeds the routine signature map with return types for hand-assembled trampolines and GC/allocator entries.
xa_air_rt_default_sigs() ->
    M = #{},
    M_1 = xa_sb_put("rt_gc_entry", nil, M),
    M_2 = xa_sb_put("rt_alloc", ["i64"], M_1),
    M_3 = xa_sb_put("rt_alloc_slow", ["i64"], M_2),
    M_4 = xa_sb_put("rt_call_clo", ["val"], M_3),
    M_5 = xa_sb_put("rt_call_clo_vec", ["val"], M_4),
    M_6 = xa_sb_put("rt_clone_thread", ["i64"], M_5),
    M_7 = xa_sb_put("rt_jit_invoke_tramp", ["val"], M_6),
    M_8 = xa_sb_put("rt_sb_longjmp", nil, M_7),
    M_9 = xa_sb_put("rt_sha256_blocks_shani", nil, M_8),
    M_10 = xa_sb_put("rt_b_xa_try", ["val"], M_9),
    M_11 = xa_sb_put("rt_unwind_return", nil, M_10),
    M_12 = xa_sb_put("rt_lib_run_init_on_tc", ["i64"], M_11),
    M_13 = xa_sb_put("xa_init_program", nil, M_12),
    M_13.

%% Pre-scans module forms to collect every routine's declared return-type list before lowering calls.
xa_air_rt_scan_mod_sigs(Forms, Sigs) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Sigs;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (xa_air_rt_kw_str(al_car(F)) =:= "routine")) of
                true ->
                    Hdr = xa_air_rt_parse_routine_hdr(F),
                    xa_air_rt_scan_mod_sigs(al_cdr(Forms), xa_sb_put(al_nth(0, Hdr), al_nth(2, Hdr), Sigs));
                false -> xa_air_rt_scan_mod_sigs(al_cdr(Forms), Sigs)
            end
    end.

%% Returns true if form x is a proper list of exact length n.
xa_air_rt_s_form_p(X, N) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xa_air_proper_list_p(X)) of true -> (xa_list_len(X) =:= N); false -> nil end;
        false -> nil
    end.

%% Validates a typed Alien-S identifier symbol, rejecting empty, nil/t, and reserved xa-s- names.
xa_air_rt_s_name(X) ->
    case (is_atom(X) andalso (not (X =:= nil orelse X =:= [])) andalso (not (X =:= true))) of
        true ->
            S = symbol_to_string(X),
            case (al_len(S) =:= 0) of
                true -> error("Alien-S: empty identifier");
                false -> case ((al_len(S) >= 5) andalso (al_sub(S, 0, 5) =:= "xa-s-")) of
                    true -> error("Alien-S: names beginning with xa-s- are reserved");
                    false -> S
                end
            end;
        false -> error("Alien-S: expected an identifier")
    end.

%% Looks up an identifier in the typed Alien-S lexical environment or fails on unbound names.
xa_air_rt_s_binding(X, Env) ->
    Nm = xa_air_rt_s_name(X),
    Entry = xa_sb_get(Nm, Env),
    case (Entry =:= nil orelse Entry =:= []) of
        true -> error(("Alien-S: unbound name " ++ Nm));
        false -> al_cdr(Entry)
    end.

%% Resolves a borrowed byte-slice parameter binding, rejecting scalar i64 locals.
xa_air_rt_s_slice(X, Env) ->
    B = xa_air_rt_s_binding(X, Env),
    case (is_list(B) andalso B =/= []) of
        true -> B;
        false -> error("Alien-S: expected a (slice u8) parameter")
    end.

%% Resolve a writable (slice u8 mut) parameter binding, rejecting read-only slices and scalars.
xa_air_rt_s_mut_slice(X, Env) ->
    B = xa_air_rt_s_binding(X, Env),
    case ((is_list(B) andalso B =/= []) andalso al_truthy(al_nth(2, B))) of
        true -> B;
        false -> error("Alien-S: put! requires a (slice u8 mut) parameter")
    end.

%% Parses typed Alien-S parameters into the lexical env, flattened 64-bit ABI params, and hoisted ptr binds.
xa_air_rt_s_params(Ps, Env, AbiRev, PtrRev) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [Env, lists:reverse(AbiRev), lists:reverse(PtrRev)];
        false ->
            P = al_car(Ps),
            Valid = case al_truthy(xa_air_rt_s_form_p(P, 2)) of
                true -> true;
                false -> error("Alien-S: expected (name type) parameter")
            end,
            Nm = xa_air_rt_s_name(al_car(P)),
            Ty = al_nth(1, P),
            case (not al_null(xa_sb_get(Nm, Env))) of
                true -> error(("Alien-S: duplicate parameter " ++ Nm));
                false -> case (Ty =:= i64) of
                    true -> xa_air_rt_s_params(al_cdr(Ps), xa_sb_put(Nm, i64, Env), al_cons(P, AbiRev), PtrRev);
                    false -> case ((Ty =:= [slice, u8]) orelse (Ty =:= [slice, u8, mut])) of
                        true -> Base = al_sym(("xa-s-base-" ++ Nm)),
                        Len = al_sym(("xa-s-len-" ++ Nm)),
                        Ptr = al_sym(("xa-s-ptr-" ++ Nm)),
                        Mut = (Ty =:= [slice, u8, mut]),
                        xa_air_rt_s_params(
                            al_cdr(Ps),
                            xa_sb_put(Nm, [Ptr, Len, Mut], Env),
                            [[Len, i64] | al_cons([Base, i64], AbiRev)],
                            al_cons([Ptr, ptr, ['i64->ptr', Base]], PtrRev)
                        );
                        false -> error("Alien-S: expected i64, (slice u8), or (slice u8 mut) parameter")
                    end
                end
            end
    end.

%% Atom naming the constant zero in bounds facts.
xa_air_rt_s_zero() ->
    "xa-s-zero".

%% Returns true if k is an integer with |k| < 2^31, the only constants bounds facts carry.
xa_air_rt_s_small_p(K) ->
    (is_number(K) andalso (not is_float(K)) andalso (K >= -2147483648) andalso (K =< 2147483647)).

%% Records fact a - b <= c, dropping trivial or oversized facts and keeping only the tightest c per (a, b).
xa_air_rt_s_fact_add(Fs, A, B, C) ->
    case (not al_truthy(xa_air_rt_s_small_p(C))) of
        true -> Fs;
        false -> case ((A =:= B) andalso (C >= 0)) of
            true -> Fs;
            false -> xa_air_rt_s_fact_add_loop(Fs, Fs, A, B, C, nil)
        end
    end.

%% Scans for an existing (a b c') fact: keeps fs when c' <= c, replaces it when c is tighter, else prepends.
xa_air_rt_s_fact_add_loop(Fs, Xs, A, B, C, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons([A, B, C], Fs);
        false -> case ((al_nth(0, al_car(Xs)) =:= A) andalso (al_nth(1, al_car(Xs)) =:= B)) of
            true -> case (al_nth(2, al_car(Xs)) =< C) of
                true -> Fs;
                false -> xa_rev_prepend(Acc, al_cons([A, B, C], al_cdr(Xs)))
            end;
            false -> xa_air_rt_s_fact_add_loop(Fs, al_cdr(Xs), A, B, C, al_cons(al_car(Xs), Acc))
        end
    end.

%% Records every fact of xs into fs.
xa_air_rt_s_fact_add_all(Fs, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Fs;
        false ->
            xa_air_rt_s_fact_add_all(
                xa_air_rt_s_fact_add(Fs, al_nth(0, al_car(Xs)), al_nth(1, al_car(Xs)), al_nth(2, al_car(Xs))),
                al_cdr(Xs)
            )
    end.

%% One Bellman-Ford pass: each fact (a b c) relaxes edge b -> a with weight c; returns (changed . dist).
xa_air_rt_s_relax(Cs, Dist, Changed) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> al_cons(Changed, Dist);
        false ->
            C = al_car(Cs),
            Db = xa_sb_get_val(al_nth(1, C), Dist),
            case (Db =:= nil orelse Db =:= []) of
                true -> xa_air_rt_s_relax(al_cdr(Cs), Dist, Changed);
                false ->
                    Nd = (Db + al_nth(2, C)),
                    Da = xa_sb_get_val(al_nth(0, C), Dist),
                    case ((Da =:= nil orelse Da =:= []) orelse (Nd < Da)) of
                        true -> xa_air_rt_s_relax(al_cdr(Cs), xa_sb_put(al_nth(0, C), Nd, Dist), true);
                        false -> xa_air_rt_s_relax(al_cdr(Cs), Dist, Changed)
                    end
            end
    end.

%% Repeats relaxation passes until stable; returns nil if a pass still changes after the bound (contradictory facts).
xa_air_rt_s_dists_loop(Fs, Dist, Rounds) ->
    R = xa_air_rt_s_relax(Fs, Dist, nil),
    case al_null(al_car(R)) of
        true -> al_cdr(R);
        false -> case (Rounds =< 0) of
            true -> nil;
            false -> xa_air_rt_s_dists_loop(Fs, al_cdr(R), al_wrap((Rounds - 1)))
        end
    end.

%% Maps each atom x reachable from src to the tightest c with x - src <= c, or nil when the facts contradict.
xa_air_rt_s_dists(Fs, Src) ->
    xa_air_rt_s_dists_loop(Fs, xa_sb_put(Src, 0, #{}), xa_list_len(Fs)).

%% Returns the tightest derivable c with a - b <= c, or nil when unbounded or contradictory.
xa_air_rt_s_bound(Fs, A, B) ->
    case (A =:= B) of
        true -> 0;
        false ->
            D = xa_air_rt_s_dists(Fs, B),
            case (D =:= nil orelse D =:= []) of
                true -> nil;
                false -> xa_sb_get_val(A, D)
            end
    end.

%% Returns true if fs holds a direct fact (a b c') with c' <= c (the common one-step case, no path search).
xa_air_rt_s_direct_p(Fs, A, B, C) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false -> case ((al_nth(0, al_car(Fs)) =:= A) andalso
            (al_nth(1, al_car(Fs)) =:= B) andalso
            (al_nth(2, al_car(Fs)) =< C)) of
            true -> true;
            false -> xa_air_rt_s_direct_p(al_cdr(Fs), A, B, C)
        end
    end.

%% Returns true if a - b <= c follows from fs.
xa_air_rt_s_prove(Fs, A, B, C) ->
    case al_truthy(xa_air_rt_s_direct_p(Fs, A, B, C)) of
        true -> true;
        false ->
            K = xa_air_rt_s_bound(Fs, A, B),
            ((not (K =:= nil orelse K =:= [])) andalso (K =< C))
    end.

%% Reverses every fact edge, so distances from x give bounds of x - y instead of y - x.
xa_air_rt_s_rev(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false ->
            xa_air_rt_s_rev(
                al_cdr(Fs),
                al_cons([al_nth(1, al_car(Fs)), al_nth(0, al_car(Fs)), al_nth(2, al_car(Fs))], Acc)
            )
    end.

%% Collects the distinct atoms mentioned by fs onto acc.
xa_air_rt_s_atoms(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false ->
            A = al_nth(0, al_car(Fs)),
            B = al_nth(1, al_car(Fs)),
            Acc1 = case al_truthy(xa_air_rt_in_list_p(A, Acc)) of
                true -> Acc;
                false -> al_cons(A, Acc)
            end,
            xa_air_rt_s_atoms(
                al_cdr(Fs),
                case al_truthy(xa_air_rt_in_list_p(B, Acc1)) of
                    true -> Acc1;
                    false -> al_cons(B, Acc1)
                end
            )
    end.

%% Adds edge (atom src 0) for every atom, giving one source that reaches the whole fact graph.
xa_air_rt_s_src_edges(Atoms, Src, Acc) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> Acc;
        false -> xa_air_rt_s_src_edges(al_cdr(Atoms), Src, al_cons([al_car(Atoms), Src, 0], Acc))
    end.

%% Returns true unless fs is contradictory (a negative cycle, i.e. an unreachable program point).
xa_air_rt_s_feasible_p(Fs) ->
    (not al_null(xa_air_rt_s_dists(xa_air_rt_s_src_edges(xa_air_rt_s_atoms(Fs, nil), "xa-s-src", Fs), "xa-s-src"))).

%% Splits fs around atom x into (ins outs rest): ins are (u x c) facts and outs are (x v c) facts. A self-loop
%% (x x c) (c < 0: contradictory facts, an unreachable point) moves to rest as (zero zero c), keeping the
%% contradiction without mentioning x.
xa_air_rt_s_split(Fs, X, Ins, Outs, Rest) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> [Ins, Outs, Rest];
        false -> case ((al_nth(0, al_car(Fs)) =:= X) andalso (al_nth(1, al_car(Fs)) =:= X)) of
            true -> xa_air_rt_s_split(
                al_cdr(Fs),
                X,
                Ins,
                Outs,
                al_cons([xa_air_rt_s_zero(), xa_air_rt_s_zero(), al_nth(2, al_car(Fs))], Rest)
            );
            false -> case (al_nth(1, al_car(Fs)) =:= X) of
                true -> xa_air_rt_s_split(al_cdr(Fs), X, al_cons(al_car(Fs), Ins), Outs, Rest);
                false -> case (al_nth(0, al_car(Fs)) =:= X) of
                    true -> xa_air_rt_s_split(al_cdr(Fs), X, Ins, al_cons(al_car(Fs), Outs), Rest);
                    false -> xa_air_rt_s_split(al_cdr(Fs), X, Ins, Outs, al_cons(al_car(Fs), Rest))
                end
            end
        end
    end.

%% Combines one (u x c1) fact with every (x v c2) fact into u - v <= c1 + c2.
xa_air_rt_s_elim_pair(In, Outs, Fs) ->
    case (Outs =:= nil orelse Outs =:= []) of
        true -> Fs;
        false ->
            xa_air_rt_s_elim_pair(
                In,
                al_cdr(Outs),
                xa_air_rt_s_fact_add(
                    Fs,
                    al_nth(0, In),
                    al_nth(1, al_car(Outs)),
                    (al_nth(2, In) + al_nth(2, al_car(Outs)))
                )
            )
    end.

%% Combines every (u x c1) fact with every (x v c2) fact.
xa_air_rt_s_elim_ins(Ins, Outs, Fs) ->
    case (Ins =:= nil orelse Ins =:= []) of
        true -> Fs;
        false -> xa_air_rt_s_elim_ins(al_cdr(Ins), Outs, xa_air_rt_s_elim_pair(al_car(Ins), Outs, Fs))
    end.

%% Forgets atom x but keeps every fact it implied between other atoms (Fourier-Motzkin elimination).
xa_air_rt_s_elim(Fs, X) ->
    Sp = xa_air_rt_s_split(Fs, X, nil, nil, nil),
    xa_air_rt_s_elim_ins(al_nth(0, Sp), al_nth(1, Sp), al_nth(2, Sp)).

%% Eliminates every atom named in xs.
xa_air_rt_s_elim_all(Fs, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Fs;
        false -> xa_air_rt_s_elim_all(xa_air_rt_s_elim(Fs, al_car(Xs)), al_cdr(Xs))
    end.

%% Rewrites facts for x := x + k: (x b c) becomes (x b c+k) and (a x c) becomes (a x c-k); a self-loop
%% (x x c) is unchanged by the shift.
xa_air_rt_s_shift(Fs, X, K, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false ->
            F = al_car(Fs),
            A = al_nth(0, F),
            B = al_nth(1, F),
            C = al_nth(2, F),
            xa_air_rt_s_shift(
                al_cdr(Fs),
                X,
                K,
                case ((A =:= X) andalso (B =:= X)) of
                    true -> xa_air_rt_s_fact_add(Acc, A, B, C);
                    false -> case (A =:= X) of
                        true -> xa_air_rt_s_fact_add(Acc, A, B, (C + K));
                        false -> case (B =:= X) of
                            true -> xa_air_rt_s_fact_add(Acc, A, B, (C - K));
                            false -> xa_air_rt_s_fact_add(Acc, A, B, C)
                        end
                    end
                end
            )
    end.

%% Returns the larger of two bounds.
xa_air_rt_s_max(A, B) ->
    case (A > B) of
        true -> A;
        false -> B
    end.

%% Adds the join of both paths' bounds of each a - src (a in atoms) to acc.
xa_air_rt_s_join_dst(Atoms, Src, D1, D2, Acc) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> Acc;
        false ->
            A = al_car(Atoms),
            E1 = case ((D1 =:= nil orelse D1 =:= []) orelse (A =:= Src)) of
                true -> nil;
                false -> xa_sb_get_val(A, D1)
            end,
            E2 = case ((D2 =:= nil orelse D2 =:= []) orelse (A =:= Src)) of
                true -> nil;
                false -> xa_sb_get_val(A, D2)
            end,
            xa_air_rt_s_join_dst(
                al_cdr(Atoms),
                Src,
                D1,
                D2,
                case ((E1 =:= nil orelse E1 =:= []) orelse (E2 =:= nil orelse E2 =:= [])) of
                    true -> Acc;
                    false -> xa_air_rt_s_fact_add(Acc, A, Src, xa_air_rt_s_max(E1, E2))
                end
            )
    end.

%% Adds joined bounds for every source atom in srcs.
xa_air_rt_s_join_src(Srcs, Atoms, F1, F2, Acc) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> Acc;
        false ->
            B = al_car(Srcs),
            xa_air_rt_s_join_src(
                al_cdr(Srcs),
                Atoms,
                F1,
                F2,
                xa_air_rt_s_join_dst(Atoms, B, xa_air_rt_s_dists(F1, B), xa_air_rt_s_dists(F2, B), Acc)
            )
    end.

%% Keeps the atoms of xs that also occur in ys.
xa_air_rt_s_common(Xs, Ys, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case al_truthy(xa_air_rt_in_list_p(al_car(Xs), Ys)) of
            true -> xa_air_rt_s_common(al_cdr(Xs), Ys, al_cons(al_car(Xs), Acc));
            false -> xa_air_rt_s_common(al_cdr(Xs), Ys, Acc)
        end
    end.

%% Facts holding after either of two paths: every bound derivable on both, at the weaker constant
%% (only atoms mentioned on both paths can be bounded on both; a contradictory path contributes nothing).
xa_air_rt_s_join(F1, F2) ->
    case (F1 =:= F2) of
        true -> F1;
        false -> case (not al_truthy(xa_air_rt_s_feasible_p(F1))) of
            true -> F2;
            false -> case (not al_truthy(xa_air_rt_s_feasible_p(F2))) of
                true -> F1;
                false -> Atoms = xa_air_rt_s_common(xa_air_rt_s_atoms(F1, nil), xa_air_rt_s_atoms(F2, nil), nil),
                xa_air_rt_s_join_src(Atoms, Atoms, F1, F2, nil)
            end
        end
    end.

%% Joins a list of break-point fact sets into fs.
xa_air_rt_s_join_all(Fss, Fs) ->
    case (Fss =:= nil orelse Fss =:= []) of
        true -> Fs;
        false -> xa_air_rt_s_join_all(al_cdr(Fss), xa_air_rt_s_join(al_car(Fss), Fs))
    end.

%% Returns true if the source expression x mentions any symbol in names.
xa_air_rt_s_mentions_p(Stk, Names) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case is_atom(al_car(Stk)) of
            true -> case al_truthy(xa_air_rt_in_list_p(al_car(Stk), Names)) of
                true -> true;
                false -> xa_air_rt_s_mentions_p(al_cdr(Stk), Names)
            end;
            false -> case al_pairp(al_car(Stk)) of
                true -> xa_air_rt_s_mentions_p([al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))], Names);
                false -> xa_air_rt_s_mentions_p(al_cdr(Stk), Names)
            end
        end
    end.

%% Collects the names assigned by set! anywhere in a statement worklist (conservatively ignoring shadowing).
xa_air_rt_s_assigned(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false -> case (not al_pairp(al_car(Stk))) of
            true -> xa_air_rt_s_assigned(al_cdr(Stk), Acc);
            false -> case ((al_car(al_car(Stk)) =:= 'set!') andalso
                al_pairp(al_cdr(al_car(Stk))) andalso
                is_atom(al_nth(1, al_car(Stk)))) of
                true -> Nm = symbol_to_string(al_nth(1, al_car(Stk))),
                xa_air_rt_s_assigned(
                    al_cdr(Stk),
                    case al_truthy(xa_air_rt_in_list_p(Nm, Acc)) of
                        true -> Acc;
                        false -> al_cons(Nm, Acc)
                    end
                );
                false -> xa_air_rt_s_assigned([al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))], Acc)
            end
        end
    end.

%% Returns true if atom p plus constant k stays in i64 range: some fact bounds p away from the end k moves toward.
%% Against zero the bound itself must leave room (k > 0: p <= e needs e <= INT64_MAX - k; k < 0: p >= -e needs
%% e <= 2^63 + k); against another atom y (itself in i64 range) it must keep a margin of |k|.
xa_air_rt_s_room_p(Fs, P, K) ->
    case ((P =:= xa_air_rt_s_zero()) orelse (K == 0)) of
        true -> true;
        false -> case (K > 0) of
            true -> xa_air_rt_s_room_keys(
                xa_air_rt_s_atoms(Fs, nil),
                xa_air_rt_s_dists(xa_air_rt_s_rev(Fs, nil), P),
                P,
                (0 - K),
                (9223372036854775807 - K)
            );
            false -> xa_air_rt_s_room_keys(
                xa_air_rt_s_atoms(Fs, nil),
                xa_air_rt_s_dists(Fs, P),
                P,
                K,
                (9223372036854775808 + K)
            )
        end
    end.

%% Scans atoms ks for zero bounded by at most zcap in distance map d, or another non-p atom bounded by at most lim.
xa_air_rt_s_room_keys(Ks, D, P, Lim, Zcap) ->
    case ((Ks =:= nil orelse Ks =:= []) orelse (D =:= nil orelse D =:= [])) of
        true -> nil;
        false ->
            E = case (al_car(Ks) =:= P) of
                true -> nil;
                false -> xa_sb_get_val(al_car(Ks), D)
            end,
            case (E =:= nil orelse E =:= []) of
                true -> xa_air_rt_s_room_keys(al_cdr(Ks), D, P, Lim, Zcap);
                false -> case (al_car(Ks) =:= xa_air_rt_s_zero()) of
                    true -> case (E =< Zcap) of
                        true -> true;
                        false -> xa_air_rt_s_room_keys(al_cdr(Ks), D, P, Lim, Zcap)
                    end;
                    false -> case (E =< Lim) of
                        true -> true;
                        false -> xa_air_rt_s_room_keys(al_cdr(Ks), D, P, Lim, Zcap)
                    end
                end
            end
    end.

%% Collects the symbols occurring anywhere in the forms of worklist stk onto acc.
xa_air_rt_s_syms(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false -> case is_atom(al_car(Stk)) of
            true -> xa_air_rt_s_syms(
                al_cdr(Stk),
                case (al_null(al_car(Stk)) orelse al_truthy(xa_air_rt_in_list_p(al_car(Stk), Acc))) of
                    true -> Acc;
                    false -> al_cons(al_car(Stk), Acc)
                end
            );
            false -> case al_pairp(al_car(Stk)) of
                true -> xa_air_rt_s_syms([al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))], Acc);
                false -> xa_air_rt_s_syms(al_cdr(Stk), Acc)
            end
        end
    end.

%% Collects the symbols of the forms in stk that can carry an index-relevant value onto acc: subforms headed by
%% at, at-unchecked or load-u64 yield loaded data, so neither their slice nor their index symbols count.
xa_air_rt_s_flow_syms(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false -> case is_atom(al_car(Stk)) of
            true -> xa_air_rt_s_flow_syms(
                al_cdr(Stk),
                case (al_null(al_car(Stk)) orelse al_truthy(xa_air_rt_in_list_p(al_car(Stk), Acc))) of
                    true -> Acc;
                    false -> al_cons(al_car(Stk), Acc)
                end
            );
            false -> case (al_pairp(al_car(Stk)) andalso
                al_truthy(xa_air_rt_in_list_p(al_car(al_car(Stk)), [at, 'at-unchecked', 'load-u64']))) of
                true -> xa_air_rt_s_flow_syms(al_cdr(Stk), Acc);
                false -> case al_pairp(al_car(Stk)) of
                    true -> xa_air_rt_s_flow_syms([al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))], Acc);
                    false -> xa_air_rt_s_flow_syms(al_cdr(Stk), Acc)
                end
            end
        end
    end.

%% Collects the symbols a value can be a linear alias of: locals and slices of (len s) reached through +, -
%% and the arms of an if-expression (other operators and loads cannot alias an index for the prover).
xa_air_rt_s_value_syms(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            case is_atom(X) of
                true -> xa_air_rt_s_value_syms(
                    al_cdr(Stk),
                    case ((X =:= nil orelse X =:= []) orelse al_truthy(xa_air_rt_in_list_p(X, Acc))) of
                        true -> Acc;
                        false -> al_cons(X, Acc)
                    end
                );
                false -> case (al_truthy(xa_air_rt_s_form_p(X, 2)) andalso (al_car(X) =:= len)) of
                    true -> xa_air_rt_s_value_syms(al_cons(al_nth(1, X), al_cdr(Stk)), Acc);
                    false -> case (al_truthy(xa_air_rt_s_form_p(X, 3)) andalso ((al_car(X) =:= '+') orelse (al_car(X) =:= '-'))) of
                        true -> xa_air_rt_s_value_syms([al_nth(1, X) | al_cons(al_nth(2, X), al_cdr(Stk))], Acc);
                        false -> case (al_truthy(xa_air_rt_s_form_p(X, 4)) andalso (al_car(X) =:= 'if')) of
                            true -> xa_air_rt_s_value_syms([al_nth(2, X) | al_cons(al_nth(3, X), al_cdr(Stk))], Acc);
                            false -> xa_air_rt_s_value_syms(al_cdr(Stk), Acc)
                        end
                    end
                end
            end
    end.

%% Adds the symbols of xs missing from rel; returns (changed . rel).
xa_air_rt_s_rel_add(Xs, Rel, Changed) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Changed, Rel);
        false -> case al_truthy(xa_air_rt_in_list_p(al_car(Xs), Rel)) of
            true -> xa_air_rt_s_rel_add(al_cdr(Xs), Rel, Changed);
            false -> xa_air_rt_s_rel_add(al_cdr(Xs), al_cons(al_car(Xs), Rel), true)
        end
    end.

%% Returns true if any symbol of xs is in rel.
xa_air_rt_s_rel_any_p(Xs, Rel) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_rt_in_list_p(al_car(Xs), Rel)) of
            true -> true;
            false -> xa_air_rt_s_rel_any_p(al_cdr(Xs), Rel)
        end
    end.

%% Relevance flows both ways across one assignment or binding of name x to e: a relevant x makes the symbols
%% e may alias relevant, and a relevant one of them makes x relevant (x may alias it). Returns (changed . rel).
xa_air_rt_s_rel_flow(X, E, Rel, Changed) ->
    Xs = xa_air_rt_s_value_syms([E], nil),
    case al_truthy(xa_air_rt_in_list_p(X, Rel)) of
        true -> xa_air_rt_s_rel_add(Xs, Rel, Changed);
        false -> case al_truthy(xa_air_rt_s_rel_any_p(Xs, Rel)) of
            true -> xa_air_rt_s_rel_add([X], Rel, Changed);
            false -> al_cons(Changed, Rel)
        end
    end.

%% Applies the relevance flow rule to every (name i64 init) binding of a let/let* list.
xa_air_rt_s_rel_binds(Bs, Rel, Changed) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> al_cons(Changed, Rel);
        false -> case (al_truthy(xa_air_rt_s_form_p(al_car(Bs), 3)) andalso is_atom(al_car(al_car(Bs)))) of
            true -> R = xa_air_rt_s_rel_flow(al_car(al_car(Bs)), al_nth(2, al_car(Bs)), Rel, Changed),
            xa_air_rt_s_rel_binds(al_cdr(Bs), al_cdr(R), al_car(R));
            false -> xa_air_rt_s_rel_binds(al_cdr(Bs), Rel, Changed)
        end
    end.

%% One relevance pass over a worklist of source forms: index operands of at/load-u64/put! are relevant; relevance
%% flows both ways across assignments and bindings and to every symbol of a comparison that mentions a relevant
%% one. Returns (changed . rel).
xa_air_rt_s_rel_pass(Stk, Rel, Changed) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(Changed, Rel);
        false ->
            F = al_car(Stk),
            case (not ((is_list(F) andalso F =/= []) andalso al_truthy(xa_air_proper_list_p(F)))) of
                true -> xa_air_rt_s_rel_pass(al_cdr(Stk), Rel, Changed);
                false ->
                    Op = al_car(F),
                    N = xa_list_len(F),
                    R = case (((Op =:= at) orelse (Op =:= 'load-u64') orelse (Op =:= 'put!')) andalso (N >= 3)) of
                        true -> xa_air_rt_s_rel_add(xa_air_rt_s_syms([al_nth(2, F)], nil), Rel, Changed);
                        false -> case ((Op =:= 'set!') andalso (N =:= 3) andalso is_atom(al_nth(1, F))) of
                            true -> xa_air_rt_s_rel_flow(al_nth(1, F), al_nth(2, F), Rel, Changed);
                            false -> case (((Op =:= 'let') orelse (Op =:= 'let*')) andalso (N >= 2)) of
                                true -> xa_air_rt_s_rel_binds(al_nth(1, F), Rel, Changed);
                                false -> case ((N =:= 3) andalso
                                    al_truthy(xa_air_rt_in_list_p(Op, ['<', '<=', '>', '>=', '=', '!=', 'u<', 'u<=', 'u>', 'u>=']))) of
                                    true -> Xs = xa_air_rt_s_flow_syms(al_cdr(F), nil),
                                    case al_truthy(xa_air_rt_s_rel_any_p(Xs, Rel)) of
                                        true -> xa_air_rt_s_rel_add(Xs, Rel, Changed);
                                        false -> al_cons(Changed, Rel)
                                    end;
                                    false -> al_cons(Changed, Rel)
                                end
                            end
                        end
                    end,
                    xa_air_rt_s_rel_pass(
                        xa_append_fast(
                            case (is_list(Op) andalso Op =/= []) of
                                true -> F;
                                false -> al_cdr(F)
                            end,
                            al_cdr(Stk)
                        ),
                        al_cdr(R),
                        al_car(R)
                    )
            end
    end.

%% Repeats relevance passes over the body until no symbol is added.
xa_air_rt_s_rel_fix(Body, Rel) ->
    R = xa_air_rt_s_rel_pass(Body, Rel, nil),
    case al_truthy(al_car(R)) of
        true -> xa_air_rt_s_rel_fix(Body, al_cdr(R));
        false -> al_cdr(R)
    end.

%% Map of locals that can matter to a bounds proof (by name, flow-insensitively), seeded with the slice
%% parameter names so locals tied to a length count; facts about other locals are never recorded, which keeps
%% the fact graph small and only ever loses precision.
xa_air_rt_s_relevant(Body, Seeds) ->
    xa_air_rt_s_rel_map(xa_air_rt_s_rel_fix(Body, Seeds), #{}).

%% Symbols of the slice parameters in a typed parameter list (the relevance seeds).
xa_air_rt_s_slice_syms(Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false -> case (al_truthy(xa_air_rt_s_form_p(al_car(Ps), 2)) andalso
            al_pairp(al_nth(1, al_car(Ps))) andalso
            is_atom(al_car(al_car(Ps)))) of
            true -> xa_air_rt_s_slice_syms(al_cdr(Ps), al_cons(al_car(al_car(Ps)), Acc));
            false -> xa_air_rt_s_slice_syms(al_cdr(Ps), Acc)
        end
    end.

%% Converts a symbol list into a name-string set.
xa_air_rt_s_rel_map(Syms, M) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> M;
        false -> xa_air_rt_s_rel_map(al_cdr(Syms), xa_sb_put(symbol_to_string(al_car(Syms)), true, M))
    end.

%% Returns true if fact atom a may carry facts: zero, slice lengths, and relevant locals (all, if no set is known).
xa_air_rt_s_rel_p(A, Env) ->
    Rel = xa_sb_get_val("xa-s-rel", Env),
    case (Rel =:= nil orelse Rel =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (A =:= xa_air_rt_s_zero()) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case ((al_len(A) >= 9) andalso (al_sub(A, 0, 9) =:= "xa-s-len-")) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            xa_sb_has_p(A, Rel)
                    end
            end
    end.

%% Returns k when x is an integer literal usable as a bounds-fact constant (|k| < 2^31), else nil.
xa_air_rt_s_small_lit(X) ->
    case (is_number(X) andalso (not is_float(X)) andalso al_truthy(xa_air_rt_s_small_p(X))) of
        true -> X;
        false -> nil
    end.

%% Resolves the innermost term of a constant chain: an i64 local, a slice length (len s), or a literal.
xa_air_rt_s_lin_atom(X, Env) ->
    case (not al_null(xa_air_rt_s_small_lit(X))) of
        true -> al_cons(xa_air_rt_s_zero(), X);
        false -> case is_atom(X) of
            true -> E = case (X =:= nil orelse X =:= []) of
                true -> nil;
                false -> xa_sb_get(symbol_to_string(X), Env)
            end,
            case ((not (E =:= nil orelse E =:= [])) andalso (al_cdr(E) =:= i64)) of
                true -> al_cons(symbol_to_string(X), 0);
                false -> nil
            end;
            false -> case (al_truthy(xa_air_rt_s_form_p(X, 2)) andalso (al_car(X) =:= len) andalso is_atom(al_nth(1, X))) of
                true -> E_1 = case al_null(al_nth(1, X)) of
                    true -> nil;
                    false -> xa_sb_get(symbol_to_string(al_nth(1, X)), Env)
                end,
                case ((not (E_1 =:= nil orelse E_1 =:= [])) andalso al_pairp(al_cdr(E_1))) of
                    true -> al_cons(symbol_to_string(al_nth(1, al_cdr(E_1))), 0);
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Peels `(+ e k)`, `(+ k e)` and `(- e k)` layers off x, pushing each constant (outermost last) onto ks.
%% Returns (innermost-term . constants innermost-first).
xa_air_rt_s_lin_peel(X, Ks) ->
    case (al_truthy(xa_air_rt_s_form_p(X, 3)) andalso ((al_car(X) =:= '+') orelse (al_car(X) =:= '-'))) of
        true ->
            Kr = xa_air_rt_s_small_lit(al_nth(2, X)),
            Kl = case (al_car(X) =:= '+') of
                true -> xa_air_rt_s_small_lit(al_nth(1, X));
                false -> nil
            end,
            case (not (Kr =:= nil orelse Kr =:= [])) of
                true -> xa_air_rt_s_lin_peel(
                    al_nth(1, X),
                    al_cons(case (al_car(X) =:= '+') of
                        true -> Kr;
                        false -> (0 - Kr)
                    end, Ks)
                );
                false -> case (not (Kl =:= nil orelse Kl =:= [])) of
                    true -> xa_air_rt_s_lin_peel(al_nth(2, X), al_cons(Kl, Ks));
                    false -> al_cons(X, Ks)
                end
            end;
        false -> al_cons(X, Ks)
    end.

%% Adds the peeled constants innermost-first, requiring each partial sum atom + k to stay in i64 range.
xa_air_rt_s_lin_sum(Fs, P, K, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(P, K);
        false -> K1 = (K + al_car(Ks)),
        case (al_truthy(xa_air_rt_s_small_p(K1)) andalso al_truthy(xa_air_rt_s_room_p(Fs, P, K1))) of
            true -> xa_air_rt_s_lin_sum(Fs, P, K1, al_cdr(Ks));
            false -> nil
        end
    end.

%% Returns (atom . k) when expression x equals atom + k without wrapping, or nil when x is not such a linear term.
xa_air_rt_s_lin(X, Env, Fs) ->
    Pk = xa_air_rt_s_lin_peel(X, nil),
    Base = xa_air_rt_s_lin_atom(al_car(Pk), Env),
    case (Base =:= nil orelse Base =:= []) of
        true -> nil;
        false -> xa_air_rt_s_lin_sum(Fs, al_car(Base), al_cdr(Base), al_cdr(Pk))
    end.

%% Records lin(a) - lin(b) <= c when both sides are linear terms.
xa_air_rt_s_fact_lin(Fs, La, Lb, C) ->
    case ((La =:= nil orelse La =:= []) orelse (Lb =:= nil orelse Lb =:= [])) of
        true -> Fs;
        false -> xa_air_rt_s_fact_add(Fs, al_car(La), al_car(Lb), ((C - al_cdr(La)) + al_cdr(Lb)))
    end.

%% Linear term of x when its atom may carry facts (see xa-air-rt-s-rel-p), else nil.
xa_air_rt_s_rel_lin(X, Env, Fs) ->
    L = xa_air_rt_s_lin(X, Env, Fs),
    case ((not (L =:= nil orelse L =:= [])) andalso al_truthy(xa_air_rt_s_rel_p(al_car(L), Env))) of
        true -> L;
        false -> nil
    end.

%% Returns true if linear term l is provably >= 0.
xa_air_rt_s_nonneg_p(Fs, L) ->
    case (not (L =:= nil orelse L =:= [])) of
        true ->
            xa_air_rt_s_prove(Fs, xa_air_rt_s_zero(), al_car(L), al_cdr(L));
        false -> nil
    end.

%% Adds the facts implied by comparison `(op a b)` evaluating to pol.
xa_air_rt_s_cmp_facts(Op, A, B, Pol, Env, Fs) ->
    case (Op =:= '>') of
        true -> xa_air_rt_s_cmp_facts_lin('<', B, A, Pol, Env, Fs);
        false -> case (Op =:= '>=') of
            true -> xa_air_rt_s_cmp_facts_lin('<=', B, A, Pol, Env, Fs);
            false -> case (Op =:= 'u>') of
                true -> xa_air_rt_s_cmp_facts_lin('u<', B, A, Pol, Env, Fs);
                false -> case (Op =:= 'u>=') of
                    true -> xa_air_rt_s_cmp_facts_lin('u<=', B, A, Pol, Env, Fs);
                    false -> xa_air_rt_s_cmp_facts_lin(Op, A, B, Pol, Env, Fs)
                end
            end
        end
    end.

%% Adds the facts of a normalized comparison (op is <, <=, =, !=, u< or u<=) evaluating to pol.
xa_air_rt_s_cmp_facts_lin(Op, A, B, Pol, Env, Fs) ->
    La = xa_air_rt_s_rel_lin(A, Env, Fs),
    Lb = xa_air_rt_s_rel_lin(B, Env, Fs),
    Z = al_cons(xa_air_rt_s_zero(), 0),
    case (Op =:= '<') of
        true -> case al_truthy(Pol) of
            true -> xa_air_rt_s_fact_lin(Fs, La, Lb, -1);
            false -> xa_air_rt_s_fact_lin(Fs, Lb, La, 0)
        end;
        false -> case (Op =:= '<=') of
            true -> case al_truthy(Pol) of
                true -> xa_air_rt_s_fact_lin(Fs, La, Lb, 0);
                false -> xa_air_rt_s_fact_lin(Fs, Lb, La, -1)
            end;
            false -> case (((Op =:= '=') andalso al_truthy(Pol)) orelse ((Op =:= '!=') andalso (not al_truthy(Pol)))) of
                true -> xa_air_rt_s_fact_lin(xa_air_rt_s_fact_lin(Fs, La, Lb, 0), Lb, La, 0);
                false -> case ((Op =:= 'u<') orelse (Op =:= 'u<=')) of
                    true -> Strict = case (Op =:= 'u<') of
                        true -> -1;
                        false -> 0
                    end,
                    case (al_truthy(Pol) andalso al_truthy(xa_air_rt_s_nonneg_p(Fs, Lb))) of
                        true -> xa_air_rt_s_fact_lin(xa_air_rt_s_fact_lin(Fs, Z, La, 0), La, Lb, Strict);
                        false -> case ((not al_truthy(Pol)) andalso
                            al_truthy(xa_air_rt_s_nonneg_p(Fs, La)) andalso
                            al_truthy(xa_air_rt_s_nonneg_p(Fs, Lb))) of
                            true -> xa_air_rt_s_fact_lin(Fs, Lb, La, (-1 - Strict));
                            false -> Fs
                        end
                    end;
                    false -> Fs
                end
            end
        end
    end.

%% Adds the facts implied by bool condition c evaluating to pol (and/or/not follow short-circuit order).
xa_air_rt_s_cond_facts(C, Pol, Env, Fs) ->
    case (not ((is_list(C) andalso C =/= []) andalso al_truthy(xa_air_proper_list_p(C)))) of
        true -> Fs;
        false ->
            Op = al_car(C),
            N = xa_list_len(C),
            case ((Op =:= 'not') andalso (N =:= 2)) of
                true -> xa_air_rt_s_cond_facts(al_nth(1, C), (not al_truthy(Pol)), Env, Fs);
                false -> case (Op =:= 'and') of
                    true -> case al_truthy(Pol) of
                        true -> xa_air_rt_s_conj_facts(al_cdr(C), true, Env, Fs);
                        false -> Fs
                    end;
                    false -> case (Op =:= 'or') of
                        true -> case al_truthy(Pol) of
                            true -> Fs;
                            false -> xa_air_rt_s_conj_facts(al_cdr(C), nil, Env, Fs)
                        end;
                        false -> case ((N =:= 3) andalso
                            al_truthy(xa_air_rt_in_list_p(Op, ['<', '<=', '>', '>=', '=', '!=', 'u<', 'u<=', 'u>', 'u>=']))) of
                            true -> xa_air_rt_s_cmp_facts(Op, al_nth(1, C), al_nth(2, C), Pol, Env, Fs);
                            false -> Fs
                        end
                    end
                end
            end
    end.

%% Adds the facts of every operand of an and (pol true) or or (pol false) in evaluation order.
xa_air_rt_s_conj_facts(Cs, Pol, Env, Fs) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Fs;
        false -> xa_air_rt_s_conj_facts(al_cdr(Cs), Pol, Env, xa_air_rt_s_cond_facts(al_car(Cs), Pol, Env, Fs))
    end.

%% Facts after local x takes the value of an if-expression: the join of both arms under their conditions.
xa_air_rt_s_assign_if(Fs, X, E, Env) ->
    xa_air_rt_s_join(
        xa_air_rt_s_assign(xa_air_rt_s_cond_facts(al_nth(1, E), true, Env, Fs), X, al_nth(2, E), Env),
        xa_air_rt_s_assign(xa_air_rt_s_cond_facts(al_nth(1, E), nil, Env, Fs), X, al_nth(3, E), Env)
    ).

%% Facts after local x takes the value of source expression e (if-expressions join both arms);
%% a local that cannot matter to a bounds proof just loses its facts.
xa_air_rt_s_assign(Fs, X, E, Env) ->
    case (not al_truthy(xa_air_rt_s_rel_p(X, Env))) of
        true -> xa_air_rt_s_elim(Fs, X);
        false -> case (al_truthy(xa_air_rt_s_form_p(E, 4)) andalso (al_car(E) =:= 'if')) of
            true -> xa_air_rt_s_assign_if(Fs, X, E, Env);
            false -> xa_air_rt_s_assign_lin(Fs, X, xa_air_rt_s_rel_lin(E, Env, Fs))
        end
    end.

%% Facts after local x takes the value lin l = (atom . k) (or an unknown value when l is nil).
xa_air_rt_s_assign_lin(Fs, X, L) ->
    case (L =:= nil orelse L =:= []) of
        true -> xa_air_rt_s_elim(Fs, X);
        false -> case (al_car(L) =:= X) of
            true -> xa_air_rt_s_shift(Fs, X, al_cdr(L), nil);
            false -> Fs1 = xa_air_rt_s_elim(Fs, X),
            xa_air_rt_s_fact_add(
                xa_air_rt_s_fact_add(Fs1, X, al_car(L), al_cdr(L)),
                al_car(L),
                X,
                (0 - al_cdr(L))
            )
        end
    end.

%% Chooses which index checks a w-byte access at source index idx must keep: both, neg, end, or none.
xa_air_rt_s_check_mode(Idx, Sl, W, Env, Fs) ->
    L = xa_air_rt_s_lin(Idx, Env, Fs),
    Lo = xa_air_rt_s_nonneg_p(Fs, L),
    Hi = case (not (L =:= nil orelse L =:= [])) of
        true ->
            xa_air_rt_s_prove(Fs, al_car(L), symbol_to_string(al_nth(1, Sl)), (0 - (al_cdr(L) + W)));
        false -> nil
    end,
    case (al_truthy(Lo) andalso al_truthy(Hi)) of
        true -> none;
        false -> case al_truthy(Lo) of
            true -> 'end';
            false -> case al_truthy(Hi) of
                true -> neg;
                false -> both
            end
        end
    end.

%% Keeps the facts of cands that still follow from fs.
xa_air_rt_s_provable(Fs, Cands, Acc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> lists:reverse(Acc);
        false ->
            C = al_car(Cands),
            xa_air_rt_s_provable(
                Fs,
                al_cdr(Cands),
                case al_truthy(xa_air_rt_s_prove(Fs, al_nth(0, C), al_nth(1, C), al_nth(2, C))) of
                    true -> al_cons(C, Acc);
                    false -> Acc
                end
            )
    end.

%% Adds candidate invariants relating assigned local x to every atom y the loop leaves unchanged.
xa_air_rt_s_cands_ys(Ys, X, Dfw, Dbw, Assigned, Acc) ->
    case (Ys =:= nil orelse Ys =:= []) of
        true -> Acc;
        false ->
            Y = al_car(Ys),
            Ef = case ((Dfw =:= nil orelse Dfw =:= []) orelse al_truthy(xa_air_rt_in_list_p(Y, Assigned))) of
                true -> nil;
                false -> xa_sb_get_val(Y, Dfw)
            end,
            Eb = case ((Dbw =:= nil orelse Dbw =:= []) orelse al_truthy(xa_air_rt_in_list_p(Y, Assigned))) of
                true -> nil;
                false -> xa_sb_get_val(Y, Dbw)
            end,
            Acc1 = case (Ef =:= nil orelse Ef =:= []) of
                true -> Acc;
                false -> xa_air_rt_s_fact_add(Acc, Y, X, Ef)
            end,
            xa_air_rt_s_cands_ys(
                al_cdr(Ys),
                X,
                Dfw,
                Dbw,
                Assigned,
                case (Eb =:= nil orelse Eb =:= []) of
                    true -> Acc1;
                    false -> xa_air_rt_s_fact_add(Acc1, X, Y, Eb)
                end
            )
    end.

%% Candidate loop invariants: every bound between an assigned local and an atom the loop leaves unchanged.
xa_air_rt_s_loop_cands(Xs, Fs, Assigned, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            X = al_car(Xs),
            xa_air_rt_s_loop_cands(
                al_cdr(Xs),
                Fs,
                Assigned,
                xa_air_rt_s_cands_ys(
                    xa_air_rt_s_atoms(Fs, nil),
                    X,
                    xa_air_rt_s_dists(Fs, X),
                    xa_air_rt_s_dists(xa_air_rt_s_rev(Fs, nil), X),
                    Assigned,
                    Acc
                )
            )
    end.

%% Drops facts about names from the break-point fact sets recorded since old (they leave a let scope).
xa_air_rt_s_brk_elim(Brk, Old, Names, Acc) ->
    case ((Brk =:= Old) orelse (not (is_list(Brk) andalso Brk =/= []))) of
        true -> xa_rev_prepend(Acc, Brk);
        false ->
            xa_air_rt_s_brk_elim(
                al_cdr(Brk),
                Old,
                Names,
                al_cons(xa_air_rt_s_elim_all(al_car(Brk), Names), Acc)
            )
    end.

%% Typechecks and expands a typed Alien-S expression, enforcing that its inferred type equals want.
xa_air_rt_s_expr(X, Want, Env, Fs) ->
    Typed = xa_air_rt_s_expr_type(X, Env, Fs),
    Actual = al_car(Typed),
    case (Actual =:= Want) of
        true -> al_cdr(Typed);
        false -> error(("Alien-S: expected " ++ symbol_to_string(Want) ++ ", got " ++ symbol_to_string(Actual)))
    end.

%% Expands and/or operands in order, each under the facts its evaluation implies (and: earlier true, or: earlier false).
xa_air_rt_s_bool_args(Xs, Pol, Env, Fs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            E = xa_air_rt_s_expr(al_car(Xs), bool, Env, Fs),
            xa_air_rt_s_bool_args(
                al_cdr(Xs),
                Pol,
                Env,
                xa_air_rt_s_cond_facts(al_car(Xs), Pol, Env, Fs),
                al_cons(E, Acc)
            )
    end.

%% Infers type ('i64 or 'bool) and expands a whitelisted typed Alien-S expression into routine-DSL form.
xa_air_rt_s_expr_type(X, Env, Fs) ->
    case (is_number(X) andalso (not is_float(X))) of
        true -> case ((X < -9223372036854775808) orelse (X > 9223372036854775807)) of
            true -> error("Alien-S: i64 literal out of range");
            false -> al_cons(i64, X)
        end;
        false -> case is_atom(X) of
            true -> case (xa_air_rt_s_binding(X, Env) =:= i64) of
                true -> al_cons(i64, X);
                false -> error("Alien-S: a slice isn't a scalar; use len or at")
            end;
            false -> case ((is_list(X) andalso X =/= []) andalso al_truthy(xa_air_proper_list_p(X))) of
                true -> Op = al_car(X),
                case ((Op =:= len) andalso al_truthy(xa_air_rt_s_form_p(X, 2))) of
                    true -> al_cons(i64, al_nth(1, xa_air_rt_s_slice(al_nth(1, X), Env)));
                    false -> case ((Op =:= at) andalso al_truthy(xa_air_rt_s_form_p(X, 3))) of
                        true -> Sl = xa_air_rt_s_slice(al_nth(1, X), Env),
                        Idx = xa_air_rt_s_expr(al_nth(2, X), i64, Env, Fs),
                        Mode = xa_air_rt_s_check_mode(al_nth(2, X), Sl, 1, Env, Fs),
                        al_cons(i64, case (Mode =:= none) of
    true -> [zext, i64, [load, i8, al_car(Sl), Idx]];
    false -> ['xa-s-byte-at', Mode, al_car(Sl), al_nth(1, Sl), Idx]
end);
                        false -> case ((Op =:= 'at-unchecked') andalso al_truthy(xa_air_rt_s_form_p(X, 3))) of
                            true -> Sl_1 = xa_air_rt_s_slice(al_nth(1, X), Env),
                            Idx_1 = xa_air_rt_s_expr(al_nth(2, X), i64, Env, Fs),
                            [i64 | [zext, i64, [load, i8, al_car(Sl_1), Idx_1]]];
                            false -> case ((Op =:= 'load-u64') andalso al_truthy(xa_air_rt_s_form_p(X, 3))) of
                                true -> Sl_2 = xa_air_rt_s_slice(al_nth(1, X), Env),
                                Idx_2 = xa_air_rt_s_expr(al_nth(2, X), i64, Env, Fs),
                                Mode_1 = xa_air_rt_s_check_mode(al_nth(2, X), Sl_2, 8, Env, Fs),
                                al_cons(i64, case (Mode_1 =:= none) of
    true -> [load, i64, al_car(Sl_2), Idx_2];
    false -> ['xa-s-load-u64', Mode_1, al_car(Sl_2), al_nth(1, Sl_2), Idx_2]
end);
                                false -> case ((Op =:= ctz) andalso al_truthy(xa_air_rt_s_form_p(X, 2))) of
                                    true -> [i64 | [ctz, xa_air_rt_s_expr(al_nth(1, X), i64, Env, Fs)]];
                                    false -> case ((Op =:= 'if') andalso al_truthy(xa_air_rt_s_form_p(X, 4))) of
                                        true -> C = xa_air_rt_s_expr(al_nth(1, X), bool, Env, Fs),
                                        A = xa_air_rt_s_expr(al_nth(2, X), i64, Env, xa_air_rt_s_cond_facts(al_nth(1, X), true, Env, Fs)),
                                        B = xa_air_rt_s_expr(al_nth(3, X), i64, Env, xa_air_rt_s_cond_facts(al_nth(1, X), nil, Env, Fs)),
                                        [i64 | ['if', C, A, B]];
                                        false -> case (((Op =:= 'and') orelse (Op =:= 'or')) andalso (xa_list_len(X) >= 2)) of
                                            true -> [bool | al_cons(Op, xa_air_rt_s_bool_args(al_cdr(X), (Op =:= 'and'), Env, Fs, nil))];
                                            false -> case ((Op =:= 'not') andalso al_truthy(xa_air_rt_s_form_p(X, 2))) of
                                                true -> [bool | ['not', xa_air_rt_s_expr(al_nth(1, X), bool, Env, Fs)]];
                                                false -> case (al_truthy(xa_air_rt_s_form_p(X, 3)) andalso al_truthy(xa_air_rt_s_binop_p(Op))) of
                                                    true -> Math = xa_air_rt_in_list_p(Op, ['+', '-', '*', 'bit-and', 'bit-or', 'bit-xor']),
                                                    A_1 = xa_air_rt_s_expr(al_nth(1, X), i64, Env, Fs),
                                                    B_1 = xa_air_rt_s_expr(al_nth(2, X), i64, Env, Fs),
                                                    [case al_truthy(Math) of
    true -> i64;
    false -> bool
end | [xa_air_rt_s_binop_target(Op), A_1, B_1]];
                                                    false -> case (al_truthy(xa_air_rt_s_form_p(X, 3)) andalso al_truthy(xa_air_rt_s_shift_p(Op))) of
                                                        true -> A_2 = xa_air_rt_s_expr(al_nth(1, X), i64, Env, Fs),
                                                        B_2 = xa_air_rt_s_expr(al_nth(2, X), i64, Env, Fs),
                                                        [i64 | [Op, A_2, xa_air_rt_s_shift_cnt(B_2)]];
                                                        false -> error("Alien-S: unsupported expression or wrong operand count")
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> error("Alien-S: expected an i64 expression")
            end
        end
    end.

%% Returns true if op is a whitelisted binary arithmetic, bitwise, or signed/unsigned comparison operator.
xa_air_rt_s_binop_p(Op) ->
    xa_air_rt_in_list_p(
        Op,
        [
            '+',
            '-',
            '*',
            'bit-and',
            'bit-or',
            'bit-xor',
            '=',
            '!=',
            '<',
            '<=',
            '>',
            '>=',
            'u<',
            'u<=',
            'u>',
            'u>='
        ]
    ).

%% Map a typed Alien-S binary operator symbol to the underlying routine-DSL operator.
xa_air_rt_s_binop_target(Op) ->
    case (Op =:= 'bit-and') of
        true -> 'and';
        false -> case (Op =:= 'bit-or') of
            true -> 'or';
            false -> case (Op =:= 'bit-xor') of
                true -> 'xor';
                false -> case (Op =:= '=') of
                    true -> '==';
                    false -> Op
                end
            end
        end
    end.

%% Return true if op is one of the 64-bit i64 shift operators (shl, shr, sar).
xa_air_rt_s_shift_p(Op) ->
    xa_air_rt_in_list_p(Op, [shl, shr, sar]).

%% Mask an i64 shift count modulo 64 (0..63), folding integer literals at expansion time.
xa_air_rt_s_shift_cnt(B) ->
    case is_number(B) of
        true -> al_mod((al_mod(B, 64) + 64), 64);
        false -> ['and', B, 63]
    end.

%% Expands sequential let* scalar bindings left-to-right, returning (bindings env facts names).
xa_air_rt_s_bindings(Bs, Env, Fs, Acc, Names) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> [lists:reverse(Acc), Env, Fs, Names];
        false ->
            B = al_car(Bs),
            Valid = case (al_truthy(xa_air_rt_s_form_p(B, 3)) andalso (al_nth(1, B) =:= i64)) of
                true -> true;
                false -> error("Alien-S: expected (name i64 initializer)")
            end,
            Nm = xa_air_rt_s_name(al_car(B)),
            Init = xa_air_rt_s_expr(al_nth(2, B), i64, Env, Fs),
            xa_air_rt_s_bindings(
                al_cdr(Bs),
                xa_sb_put(Nm, i64, Env),
                xa_air_rt_s_assign(Fs, Nm, al_nth(2, B), Env),
                al_cons([al_car(B), i64, Init], Acc),
                al_cons(Nm, Names)
            )
    end.

%% Expand parallel let bindings in outer-env, rejecting duplicate names in the same binding list.
%% Initializers expand under the entry facts fs0 (they read the outer scope); fs accumulates the bindings.
%% Returns (bindings body-env facts names); an initializer naming an earlier sibling records no facts.
xa_air_rt_s_let_bindings(Bs, OuterEnv, BodyEnv, Fs0, Fs, Seen, Acc, Syms) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> [lists:reverse(Acc), BodyEnv, Fs, xa_air_rt_s_sym_names(Syms, nil)];
        false ->
            B = al_car(Bs),
            Valid = case (al_truthy(xa_air_rt_s_form_p(B, 3)) andalso (al_nth(1, B) =:= i64)) of
                true -> true;
                false -> error("Alien-S: expected (name i64 initializer)")
            end,
            Nm = xa_air_rt_s_name(al_car(B)),
            Dup = case al_null(xa_sb_get(Nm, Seen)) of
                true -> true;
                false -> error(("Alien-S: duplicate let binding " ++ Nm))
            end,
            Init = xa_air_rt_s_expr(al_nth(2, B), i64, OuterEnv, Fs0),
            Fs1 = case al_truthy(xa_air_rt_s_mentions_p([al_nth(2, B)], Syms)) of
                true -> xa_air_rt_s_elim(Fs, Nm);
                false -> xa_air_rt_s_assign(Fs, Nm, al_nth(2, B), OuterEnv)
            end,
            xa_air_rt_s_let_bindings(
                al_cdr(Bs),
                OuterEnv,
                xa_sb_put(Nm, i64, BodyEnv),
                Fs0,
                Fs1,
                xa_sb_put(Nm, true, Seen),
                al_cons([al_car(B), i64, Init], Acc),
                al_cons(al_car(B), Syms)
            )
    end.

%% Converts bound symbols to their name strings.
xa_air_rt_s_sym_names(Syms, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false -> xa_air_rt_s_sym_names(al_cdr(Syms), al_cons(symbol_to_string(al_car(Syms)), Acc))
    end.

%% Expands statements in order, threading facts; returns (stmts facts exits brk).
%% After a statement that never falls through, the rest is unreachable and keeps the earlier facts.
xa_air_rt_s_stmts(Xs, Env, Fs, Brk, Acc, Exits) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [lists:reverse(Acc), Fs, Exits, Brk];
        false ->
            R = xa_air_rt_s_stmt(al_car(Xs), Env, Fs, Brk),
            xa_air_rt_s_stmts(
                al_cdr(Xs),
                Env,
                case al_truthy(al_nth(2, R)) of
                    true -> Fs;
                    false -> al_nth(1, R)
                end,
                al_nth(3, R),
                al_cons(al_nth(0, R), Acc),
                case Exits of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(2, R) end
            )
    end.

%% Expands a let/let* body and leaves its scope: facts about the bound names are forgotten (also at breaks inside).
xa_air_rt_s_scope(Head, B, Body, Brk) ->
    R = xa_air_rt_s_stmts(Body, al_nth(1, B), al_nth(2, B), Brk, nil, nil),
    Names = al_nth(3, B),
    [
        [Head | al_cons(al_nth(0, B), al_nth(0, R))],
        xa_air_rt_s_elim_all(al_nth(1, R), Names),
        al_nth(2, R),
        xa_air_rt_s_brk_elim(al_nth(3, R), Brk, Names, nil)
    ].

%% Expands one if arm as a single statement, returning (stmt facts exits brk) like xa-air-rt-s-stmt.
xa_air_rt_s_arm(X, Env, Fs, Brk) ->
    R = xa_air_rt_s_stmts([X], Env, Fs, Brk, nil, nil),
    [al_car(al_nth(0, R)), al_nth(1, R), al_nth(2, R), al_nth(3, R)].

%% Expands a while loop: candidate invariants that fail at the end of the body are dropped and the body re-expanded.
xa_air_rt_s_while_fix(X, Env, Base, Cands, Brk) ->
    Head = xa_air_rt_s_fact_add_all(Base, Cands),
    C = xa_air_rt_s_expr(al_nth(1, X), bool, Env, Head),
    R = xa_air_rt_s_stmts(
        al_cdr(al_cdr(X)),
        Env,
        xa_air_rt_s_cond_facts(al_nth(1, X), true, Env, Head),
        nil,
        nil,
        nil
    ),
    Kept = case al_truthy(al_nth(2, R)) of
        true -> Cands;
        false -> xa_air_rt_s_provable(al_nth(1, R), Cands, nil)
    end,
    case (xa_list_len(Kept) < xa_list_len(Cands)) of
        true -> xa_air_rt_s_while_fix(X, Env, Base, Kept, Brk);
        false ->
            [
                [while | al_cons(C, al_nth(0, R))],
                xa_air_rt_s_join_all(al_nth(3, R), xa_air_rt_s_cond_facts(al_nth(1, X), nil, Env, Head)),
                nil,
                Brk
            ]
    end.

%% Typechecks and expands one statement; returns (stmt facts exits brk), where brk lists break-point facts
%% of the innermost while (or is 'none outside loops) and exits is true when control never falls through.
xa_air_rt_s_stmt(X, Env, Fs, Brk) ->
    case (not ((is_list(X) andalso X =/= []) andalso al_truthy(xa_air_proper_list_p(X)))) of
        true -> error("Alien-S: expected a statement");
        false ->
            Op = al_car(X),
            N = xa_list_len(X),
            case ((Op =:= return) andalso (N =:= 2)) of
                true -> [[ret, xa_air_rt_s_expr(al_nth(1, X), i64, Env, Fs)], Fs, true, Brk];
                false -> case ((Op =:= 'set!') andalso (N =:= 3)) of
                    true -> V = al_nth(1, X),
                    case (xa_air_rt_s_binding(V, Env) =:= i64) of
                        true ->
                            [
                                ['set!', V, xa_air_rt_s_expr(al_nth(2, X), i64, Env, Fs)],
                                xa_air_rt_s_assign(Fs, symbol_to_string(V), al_nth(2, X), Env),
                                nil,
                                Brk
                            ];
                        false -> error("Alien-S: slice parameters cannot be assigned")
                    end;
                    false -> case ((Op =:= 'put!') andalso (N =:= 4)) of
                        true -> Sl = xa_air_rt_s_mut_slice(al_nth(1, X), Env),
                        Idx = xa_air_rt_s_expr(al_nth(2, X), i64, Env, Fs),
                        Val = xa_air_rt_s_expr(al_nth(3, X), i64, Env, Fs),
                        Mode = xa_air_rt_s_check_mode(al_nth(2, X), Sl, 1, Env, Fs),
                        [['xa-s-byte-put', Mode, al_car(Sl), al_nth(1, Sl), Idx, Val], Fs, nil, Brk];
                        false -> case ((Op =:= break) andalso (N =:= 1)) of
                            true -> case (Brk =:= none) of
                                true -> error("Alien-S: break outside while");
                                false -> [[break], Fs, true, al_cons(Fs, Brk)]
                            end;
                            false -> case ((Op =:= 'let') andalso (N >= 3) andalso al_truthy(xa_air_proper_list_p(al_nth(1, X)))) of
                                true -> xa_air_rt_s_scope(
                                    'let',
                                    xa_air_rt_s_let_bindings(al_nth(1, X), Env, Env, Fs, Fs, #{}, nil, nil),
                                    al_cdr(al_cdr(X)),
                                    Brk
                                );
                                false -> case ((Op =:= 'let*') andalso (N >= 3) andalso al_truthy(xa_air_proper_list_p(al_nth(1, X)))) of
                                    true -> xa_air_rt_s_scope(
                                        'let*',
                                        xa_air_rt_s_bindings(al_nth(1, X), Env, Fs, nil, nil),
                                        al_cdr(al_cdr(X)),
                                        Brk
                                    );
                                    false -> case ((Op =:= 'if') andalso ((N =:= 3) orelse (N =:= 4))) of
                                        true -> C = xa_air_rt_s_expr(al_nth(1, X), bool, Env, Fs),
                                        Rt = xa_air_rt_s_arm(al_nth(2, X), Env, xa_air_rt_s_cond_facts(al_nth(1, X), true, Env, Fs), Brk),
                                        Fe = xa_air_rt_s_cond_facts(al_nth(1, X), nil, Env, Fs),
                                        Re = case (N =:= 4) of
                                            true -> xa_air_rt_s_arm(al_nth(3, X), Env, Fe, al_nth(3, Rt));
                                            false -> [nil, Fe, nil, al_nth(3, Rt)]
                                        end,
                                        Ext = al_nth(2, Rt),
                                        Exe = al_nth(2, Re),
                                        [
                                            case (N =:= 4) of
                                                true -> ['if', C, al_nth(0, Rt), al_nth(0, Re)];
                                                false -> ['if', C, al_nth(0, Rt)]
                                            end,
                                            case (al_truthy(Ext) andalso al_truthy(Exe)) of
                                                true -> Fs;
                                                false -> case al_truthy(Ext) of
                                                    true -> al_nth(1, Re);
                                                    false -> case al_truthy(Exe) of
                                                        true -> al_nth(1, Rt);
                                                        false -> xa_air_rt_s_join(al_nth(1, Rt), al_nth(1, Re))
                                                    end
                                                end
                                            end,
                                            case al_truthy(Ext) of true -> Exe; false -> nil end,
                                            al_nth(3, Re)
                                        ];
                                        false -> case ((Op =:= while) andalso (N >= 3)) of
                                            true -> Assigned = xa_air_rt_s_assigned(al_cdr(al_cdr(X)), nil),
                                            xa_air_rt_s_while_fix(
                                                X,
                                                Env,
                                                xa_air_rt_s_elim_all(Fs, Assigned),
                                                xa_air_rt_s_loop_cands(Assigned, Fs, Assigned, nil),
                                                Brk
                                            );
                                            false -> case (Op =:= progn) of
                                                true -> R = xa_air_rt_s_stmts(al_cdr(X), Env, Fs, Brk, nil, nil),
                                                [al_cons(progn, al_nth(0, R)), al_nth(1, R), al_nth(2, R), al_nth(3, R)];
                                                false -> error("Alien-S: unsupported statement or wrong operand count")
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

%% Expands a typed Alien-S leaf `(def name (params...) -> i64 stmts...)` into a noguard routine form.
xa_air_rt_s_expand(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) >= 6) andalso
        (al_car(Form) =:= def) andalso
        al_truthy(xa_air_proper_list_p(al_nth(2, Form))) andalso
        (al_nth(3, Form) =:= '->') andalso
        (al_nth(4, Form) =:= i64))) of
        true -> error("Alien-S: expected (def name (params...) -> i64 statements...)");
        false ->
            Name = xa_air_rt_s_name(al_nth(1, Form)),
            P = xa_air_rt_s_params(al_nth(2, Form), #{}, nil, nil),
            Src = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Form))))),
            Env = xa_sb_put(
                "xa-s-rel",
                xa_air_rt_s_relevant(Src, xa_air_rt_s_slice_syms(al_nth(2, Form), nil)),
                al_nth(0, P)
            ),
            Body = al_nth(0, xa_air_rt_s_stmts(Src, Env, nil, none, nil, nil)),
            Ptrs = al_nth(2, P),
            Stmts = case (Ptrs =:= nil orelse Ptrs =:= []) of
                true -> Body;
                false -> [['let' | al_cons(Ptrs, Body)]]
            end,
            ([routine, Name, al_nth(1, P), '->', [i64], [attrs, noguard]] ++ Stmts)
    end.

%% Maps an Alien-S v2 integer/bitwise binary operator keyword to its AIR-L opcode.
xa_air_rt_bin_alu_op(Hd) ->
    case (Hd =:= "+") of
        true -> "l.add";
        false -> case (Hd =:= "-") of
            true -> "l.sub";
            false -> case (Hd =:= "*") of
                true -> "l.mul";
                false -> case (Hd =:= "sdiv") of
                    true -> "l.sdiv";
                    false -> case (Hd =:= "srem") of
                        true -> "l.srem";
                        false -> case (Hd =:= "udiv") of
                            true -> "l.udiv";
                            false -> case (Hd =:= "urem") of
                                true -> "l.urem";
                                false -> case (Hd =:= "and") of
                                    true -> "l.and";
                                    false -> case (Hd =:= "or") of
                                        true -> "l.or";
                                        false -> case (Hd =:= "xor") of
                                            true -> "l.xor";
                                            false -> case (Hd =:= "shl") of
                                                true -> "l.shl";
                                                false -> case (Hd =:= "shr") of
                                                    true -> "l.shr";
                                                    false -> case (Hd =:= "sar") of
                                                        true -> "l.sar";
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
            end
        end
    end.

%% Maps an Alien-S v2 signed or unsigned integer comparison keyword to its AIR-L opcode.
xa_air_rt_cmp_op(Hd) ->
    case (Hd =:= "==") of
        true -> "l.eq";
        false -> case (Hd =:= "!=") of
            true -> "l.ne";
            false -> case (Hd =:= "<") of
                true -> "l.lt";
                false -> case (Hd =:= "<=") of
                    true -> "l.le";
                    false -> case (Hd =:= ">") of
                        true -> "l.gt";
                        false -> case (Hd =:= ">=") of
                            true -> "l.ge";
                            false -> case (Hd =:= "u<") of
                                true -> "l.ult";
                                false -> case (Hd =:= "u<=") of
                                    true -> "l.ule";
                                    false -> case (Hd =:= "u>") of
                                        true -> "l.ugt";
                                        false -> case (Hd =:= "u>=") of
                                            true -> "l.uge";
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

%% Maps an Alien-S v2 f64 or f32 binary arithmetic keyword to its (AIR-L-opcode result-type) pair.
xa_air_rt_fbin_op(Hd) ->
    case (Hd =:= "fadd") of
        true -> ["l.fadd", "f64"];
        false -> case (Hd =:= "fsub") of
            true -> ["l.fsub", "f64"];
            false -> case (Hd =:= "fmul") of
                true -> ["l.fmul", "f64"];
                false -> case (Hd =:= "fdiv") of
                    true -> ["l.fdiv", "f64"];
                    false -> case (Hd =:= "f32-add") of
                        true -> ["l.fadd", "f32"];
                        false -> case (Hd =:= "f32-sub") of
                            true -> ["l.fsub", "f32"];
                            false -> case (Hd =:= "f32-mul") of
                                true -> ["l.fmul", "f32"];
                                false -> case (Hd =:= "f32-div") of
                                    true -> ["l.fdiv", "f32"];
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Maps an Alien-S v2 floating-point comparison keyword to its AIR l.fcmp predicate symbol.
xa_air_rt_fcmp_op(Hd) ->
    case (Hd =:= "f==") of
        true -> "oeq";
        false -> case (Hd =:= "f!=") of
            true -> "une";
            false -> case (Hd =:= "f<") of
                true -> "olt";
                false -> case (Hd =:= "f<=") of
                    true -> "ole";
                    false -> case (Hd =:= "f>") of
                        true -> "ogt";
                        false -> case (Hd =:= "f>=") of
                            true -> "oge";
                            false -> case (Hd =:= "f-ord") of
                                true -> "ord";
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Resolves an ISA string, canonical target triple, or target descriptor to its ordered (impl ...) fallback chain.
%% Legacy ISA strings ("x86-64", "aarch64") prepend "static" so zero-libc --out-elf builds emit zero external C calls.
xa_air_rt_target_chain(Target) ->
    case ((is_list(Target) andalso Target =/= []) andalso (xa_list_len(Target) >= 8)) of
        true -> xa_tgt_impl_chain(Target);
        false -> case (Target =:= "x86-64") of
            true -> ["static", "x86-64-linux", "linux-glibc", "linux", "linux-kernel", "x86-64", "portable"];
            false -> case (Target =:= "aarch64") of
                true -> ["static", "aarch64-linux", "linux-glibc", "linux", "linux-kernel", "aarch64", "portable"];
                false -> case is_list(Target) of
                    true -> Td = xa_tgt_lookup(Target),
                    case (not (Td =:= nil orelse Td =:= [])) of
                        true -> xa_tgt_impl_chain(Td);
                        false -> [Target, "portable"]
                    end;
                    false -> ["portable"]
                end
            end
        end
    end.

%% Reports whether a target string or descriptor belongs to the Apple (Darwin/iOS) target family.
xa_air_rt_target_apple_p(Target) ->
    (not al_null(xa_air_rt_in_list_p("apple", xa_air_rt_target_chain(Target)))).

%% Reports whether a target string or descriptor belongs to the Windows target family.
xa_air_rt_target_windows_p(Target) ->
    (not al_null(xa_air_rt_in_list_p("windows", xa_air_rt_target_chain(Target)))).

%% Reports whether a target lowers Linux (sys ...) forms through PAL bridge routines (Apple or Windows).
xa_air_rt_target_pal_sys_p(Target) ->
    case xa_air_rt_target_apple_p(Target) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_rt_target_windows_p(Target)
    end.

%% Maps a Linux syscall name to its PAL compatibility bridge routine when lowering for Apple or Windows.
xa_air_rt_sys_pal_name(Sname) ->
    case (Sname =:= "mmap") of
        true -> "rt_pal_sys_mmap";
        false -> case (Sname =:= "munmap") of
            true -> "rt_pal_munmap";
            false -> case (Sname =:= "mprotect") of
                true -> "rt_pal_mprotect";
                false -> case (Sname =:= "madvise") of
                    true -> "rt_pal_madvise";
                    false -> case (Sname =:= "close") of
                        true -> "rt_pal_close";
                        false -> case (Sname =:= "read") of
                            true -> "rt_pal_read";
                            false -> case (Sname =:= "write") of
                                true -> "rt_pal_write";
                                false -> case (Sname =:= "openat") of
                                    true -> "rt_pal_sys_openat";
                                    false -> case (Sname =:= "exit_group") of
                                        true -> "rt_pal_exit";
                                        false -> case (Sname =:= "sched_yield") of
                                            true -> "rt_pal_sched_yield";
                                            false -> case (Sname =:= "gettid") of
                                                true -> "rt_pal_tid";
                                                false -> case (Sname =:= "getrandom") of
                                                    true -> "rt_pal_sys_getrandom";
                                                    false -> case (Sname =:= "clock_gettime") of
                                                        true -> "rt_pal_sys_clock_gettime";
                                                        false -> case (Sname =:= "nanosleep") of
                                                            true -> "rt_pal_sys_nanosleep";
                                                            false -> case (Sname =:= "futex") of
                                                                true -> "rt_pal_sys_futex";
                                                                false -> case (Sname =:= "fcntl") of
                                                                    true -> "rt_pal_sys_fcntl";
                                                                    false -> case (Sname =:= "socket") of
                                                                        true -> "rt_pal_socket";
                                                                        false -> case (Sname =:= "bind") of
                                                                            true -> "rt_pal_bind";
                                                                            false -> case (Sname =:= "listen") of
                                                                                true -> "rt_pal_listen";
                                                                                false -> case (Sname =:= "accept4") of
                                                                                    true -> "rt_pal_sys_accept4";
                                                                                    false -> case (Sname =:= "connect") of
                                                                                        true -> "rt_pal_connect";
                                                                                        false -> case (Sname =:= "sendto") of
                                                                                            true -> "rt_pal_sendto";
                                                                                            false -> case (Sname =:= "recvfrom") of
                                                                                                true -> "rt_pal_recvfrom";
                                                                                                false -> case (Sname =:= "setsockopt") of
                                                                                                    true -> "rt_pal_setsockopt";
                                                                                                    false -> case (Sname =:= "shutdown") of
                                                                                                        true -> "rt_pal_shutdown";
                                                                                                        false -> case (Sname =:= "ppoll") of
                                                                                                            true -> "rt_pal_sys_ppoll";
                                                                                                            false -> case (Sname =:= "pipe2") of
                                                                                                                true -> "rt_pal_sys_pipe2";
                                                                                                                false -> case (Sname =:= "mkdirat") of
                                                                                                                    true -> "rt_pal_sys_mkdirat";
                                                                                                                    false -> case (Sname =:= "unlinkat") of
                                                                                                                        true -> "rt_pal_sys_unlinkat";
                                                                                                                        false -> case (Sname =:= "renameat") of
                                                                                                                            true -> "rt_pal_sys_renameat";
                                                                                                                            false -> case (Sname =:= "readlinkat") of
                                                                                                                                true -> "rt_pal_sys_readlinkat";
                                                                                                                                false -> case (Sname =:= "getcwd") of
                                                                                                                                    true -> "rt_pal_getcwd";
                                                                                                                                    false -> case (Sname =:= "fchmod") of
                                                                                                                                        true -> "rt_pal_sys_fchmod";
                                                                                                                                        false -> case (Sname =:= "fchmodat") of
                                                                                                                                            true -> "rt_pal_sys_fchmodat";
                                                                                                                                            false -> case (Sname =:= "wait4") of
                                                                                                                                                true -> "rt_pal_sys_wait4";
                                                                                                                                                false -> case (Sname =:= "kill") of
                                                                                                                                                    true -> "rt_pal_sys_kill";
                                                                                                                                                    false -> case (Sname =:= "dup3") of
                                                                                                                                                        true -> "rt_pal_sys_dup3";
                                                                                                                                                        false -> case (Sname =:= "ioctl") of
                                                                                                                                                            true -> "rt_pal_sys_ioctl";
                                                                                                                                                            false -> case (Sname =:= "rt_sigaction") of
                                                                                                                                                                true -> "rt_pal_sys_sigaction";
                                                                                                                                                                false -> case (Sname =:= "prlimit64") of
                                                                                                                                                                    true -> "rt_pal_sys_prlimit64";
                                                                                                                                                                    false -> case (Sname =:= "getrlimit") of
                                                                                                                                                                        true -> "rt_pal_sys_getrlimit";
                                                                                                                                                                        false -> case (Sname =:= "prctl") of
                                                                                                                                                                            true -> "rt_pal_sys_enosys5";
                                                                                                                                                                            false -> case (Sname =:= "seccomp") of
                                                                                                                                                                                true -> "rt_pal_sys_enosys3";
                                                                                                                                                                                false -> case (Sname =:= "close_range") of
                                                                                                                                                                                    true -> "rt_pal_sys_enosys3";
                                                                                                                                                                                    false -> case (Sname =:= "clone") of
                                                                                                                                                                                        true -> "rt_pal_sys_enosys5";
                                                                                                                                                                                        false -> case (Sname =:= "execve") of
                                                                                                                                                                                            true -> "rt_pal_sys_enosys3";
                                                                                                                                                                                            false -> case (Sname =:= "statx") of
                                                                                                                                                                                                true -> "rt_pal_sys_statx";
                                                                                                                                                                                                false -> case (Sname =:= "newfstatat") of
                                                                                                                                                                                                    true -> "rt_pal_sys_fstatat";
                                                                                                                                                                                                    false -> case (Sname =:= "getdents64") of
                                                                                                                                                                                                        true -> "rt_pal_sys_enosys3";
                                                                                                                                                                                                        false -> "rt_pal_sys_enosys0"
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

%% Compatibility alias mapping a Linux syscall name to its PAL bridge routine on Apple or Windows targets.
xa_air_rt_apple_sys_pal_name(Sname) ->
    xa_air_rt_sys_pal_name(Sname).

%% Searches (impl ...) arms for the exact key string and returns its body list or nil.
xa_air_rt_find_impl_arm(Arms, Key) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> nil;
        false ->
            A = al_car(Arms),
            K = case (is_list(A) andalso A =/= []) of
                true -> xa_air_rt_kw_str(al_car(A));
                false -> nil
            end,
            case (K =:= Key) of
                true -> al_cdr(A);
                false -> xa_air_rt_find_impl_arm(al_cdr(Arms), Key)
            end
    end.

%% Walks an ordered target-chain list, returning the first matching (impl ...) arm body or nil.
xa_air_rt_pick_impl_chain(Arms, Chain) ->
    case (Chain =:= nil orelse Chain =:= []) of
        true -> nil;
        false ->
            Hit = xa_air_rt_find_impl_arm(Arms, al_car(Chain)),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> Hit;
                false -> xa_air_rt_pick_impl_chain(Arms, al_cdr(Chain))
            end
    end.

%% Selects the highest-priority matching target arm from an (impl ...) form using the target's impl-chain.
xa_air_rt_pick_impl(Arms, Target) ->
    xa_air_rt_pick_impl_chain(Arms, xa_air_rt_target_chain(Target)).

%% Snapshots the current SSA operand for each listed slot ID to form branch/jump block arguments.
xa_air_rt_sids_ops(Sids, Svals, Acc) ->
    case (Sids =:= nil orelse Sids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Sid = al_car(Sids),
            H = xa_sb_get(Sid, Svals),
            xa_air_rt_sids_ops(
                al_cdr(Sids),
                Svals,
                al_cons(case (H =:= nil orelse H =:= []) of
                    true -> ['imm-i', 0];
                    false -> al_cdr(H)
                end, Acc)
            )
    end.

%% Finds active slot IDs whose SSA operands differ between two branches and therefore need join parameters.
xa_air_rt_diff_sids_loop(Sids, V1, V2, Acc) ->
    case (Sids =:= nil orelse Sids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Sid = al_car(Sids),
            H1 = xa_sb_get(Sid, V1),
            H2 = xa_sb_get(Sid, V2),
            O1 = case (H1 =:= nil orelse H1 =:= []) of
                true -> nil;
                false -> al_cdr(H1)
            end,
            O2 = case (H2 =:= nil orelse H2 =:= []) of
                true -> nil;
                false -> al_cdr(H2)
            end,
            xa_air_rt_diff_sids_loop(
                al_cdr(Sids),
                V1,
                V2,
                case (O1 =:= O2) of
                    true -> Acc;
                    false -> al_cons(Sid, Acc)
                end
            )
    end.

%% Creates fresh SSA block parameters for mutated slots and returns the updated slot-to-operand map.
xa_air_rt_mk_blk_params(Sids, Pfx, Stys, St, ParamsAcc, ValsMap) ->
    case (Sids =:= nil orelse Sids =:= []) of
        true -> [lists:reverse(ParamsAcc), ValsMap, St];
        false ->
            Sid = al_car(Sids),
            Ty = al_cdr(xa_sb_get(Sid, Stys)),
            Vr = xa_air_rt_fresh_val(Pfx, St),
            Vn = al_car(Vr),
            St1 = al_cdr(Vr),
            xa_air_rt_mk_blk_params(
                al_cdr(Sids),
                Pfx,
                Stys,
                St1,
                al_cons([Vn, Ty, nil], ParamsAcc),
                xa_sb_put(Sid, [var, Vn], ValsMap)
            )
    end.

%% Backpatches a branch's placeholder "__pending__" jump terminator once the join block and phi args are known.
xa_air_rt_patch_last_jump(Fblks, TargetBid, JblkName, Args) ->
    xa_air_rt_patch_fblks_loop(Fblks, TargetBid, JblkName, Args, nil).

%% Searches closed blocks for a specific predecessor block and replaces its terminator with a finalized jump.
xa_air_rt_patch_fblks_loop(Fblks, TargetBname, JblkName, Args, Acc) ->
    case (Fblks =:= nil orelse Fblks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fb = al_car(Fblks),
            case (al_nth(0, Fb) =:= TargetBname) of
                true ->
                    Nfb = [
                        al_nth(0, Fb),
                        al_nth(1, Fb),
                        al_nth(2, Fb),
                        xa_air_mk_term("jump", [['blk-ref', JblkName, Args]], nil, nil),
                        al_nth(4, Fb)
                    ],
                    xa_rev_prepend(Acc, al_cons(Nfb, al_cdr(Fblks)));
                false -> xa_air_rt_patch_fblks_loop(al_cdr(Fblks), TargetBname, JblkName, Args, al_cons(Fb, Acc))
            end
    end.

%% Closes the current open block with an unconditional jump carrying block arguments.
xa_air_rt_close_with_jump(Bname, Args, St) ->
    xa_air_rt_close_blk(xa_air_mk_term("jump", [['blk-ref', Bname, Args]], nil, nil), St).

%% Distinguishes integer literals from f64 constants during condition and memory-address folding.
xa_air_rt_int_lit_p(X) ->
    (is_number(X) andalso (not is_float(X))).

%% Detects statically true integer `==`/`!=` literal comparisons so `while` and `step-cond` can elide dead tests.
xa_air_rt_const_true_p(Form) ->
    case ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) =:= 3) andalso
        al_truthy(xa_air_rt_int_lit_p(al_nth(1, Form))) andalso
        al_truthy(xa_air_rt_int_lit_p(al_nth(2, Form)))) of
        true ->
            Hd = xa_air_rt_kw_str(al_car(Form)),
            (((Hd =:= "==") andalso (al_nth(1, Form) == al_nth(2, Form))) orelse
                ((Hd =:= "!=") andalso (not (al_nth(1, Form) == al_nth(2, Form)))));
        false -> nil
    end.

%% Recognizes expressions guaranteed to yield an AIR `b1` value for direct short-circuit branching and `select`-to-`zext` lowering.
xa_air_rt_b1_expr_p(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form)))) of
        true -> nil;
        false ->
            Hd = xa_air_rt_kw_str(al_car(Form)),
            case (not al_null(xa_air_rt_cmp_op(Hd))) of
                true -> true;
                false -> case (not al_null(xa_air_rt_fcmp_op(Hd))) of
                    true -> true;
                    false -> case (Hd =:= "not") of
                        true -> true;
                        false -> case ((Hd =:= "and") orelse (Hd =:= "or")) of
                            true -> case al_null(al_cdr(Form)) of
                                true -> true;
                                false -> xa_air_rt_b1_expr_p(al_nth(1, Form))
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Scans a loop body worklist (skipping nested `while`s and picking the active `impl` branch) to detect
%% whether any `break` exits the enclosing loop.
xa_air_rt_scan_break_loop(Wl, Target) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> nil;
        false ->
            F = al_car(Wl),
            Rest = al_cdr(Wl),
            case (not ((is_list(F) andalso F =/= []) andalso al_truthy(xa_air_proper_list_p(F)))) of
                true -> xa_air_rt_scan_break_loop(Rest, Target);
                false ->
                    Hd = xa_air_rt_kw_str(al_car(F)),
                    case (Hd =:= "break") of
                        true -> true;
                        false -> case (Hd =:= "while") of
                            true -> xa_air_rt_scan_break_loop(Rest, Target);
                            false -> case (Hd =:= "progn") of
                                true -> xa_air_rt_scan_break_loop(xa_append_fast(al_cdr(F), Rest), Target);
                                false -> case ((Hd =:= "let") orelse (Hd =:= "let*")) of
                                    true -> xa_air_rt_scan_break_loop(xa_append_fast(al_cdr(al_cdr(F)), Rest), Target);
                                    false -> case (Hd =:= "let-mv") of
                                        true -> xa_air_rt_scan_break_loop(xa_append_fast(al_cdr(al_cdr(al_cdr(F))), Rest), Target);
                                        false -> case (Hd =:= "if") of
                                            true -> Wl1 = case (xa_list_len(F) >= 4) of
                                                true -> al_cons(al_nth(3, F), Rest);
                                                false -> Rest
                                            end,
                                            xa_air_rt_scan_break_loop(al_cons(al_nth(2, F), Wl1), Target);
                                            false -> case ((Hd =:= "when") orelse (Hd =:= "unless")) of
                                                true -> xa_air_rt_scan_break_loop(xa_append_fast(al_cdr(al_cdr(F)), Rest), Target);
                                                false -> case (Hd =:= "impl") of
                                                    true -> Br = xa_air_rt_pick_impl(al_cdr(F), Target),
                                                    case (Br =:= nil orelse Br =:= []) of
                                                        true -> xa_air_rt_scan_break_loop(Rest, Target);
                                                        false -> xa_air_rt_scan_break_loop(xa_append_fast(Br, Rest), Target)
                                                    end;
                                                    false -> xa_air_rt_scan_break_loop(Rest, Target)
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

%% Guards folded memory displacements within +/-1 MiB so combined offsets stay safely within native addressing-mode limits.
xa_air_rt_disp_ok_p(D) ->
    ((D >= -1048576) andalso (D =< 1048576)).

%% Peels constant integer offsets out of nested `+`/`-` chains into a `(residual . disp)` pair whenever
%% the accumulated displacement stays in range.
xa_air_rt_peel_i64_const(Expr, Acc) ->
    case ((is_list(Expr) andalso Expr =/= []) andalso
        al_truthy(xa_air_proper_list_p(Expr)) andalso
        (xa_list_len(Expr) =:= 3)) of
        true ->
            Hd = xa_air_rt_kw_str(al_car(Expr)),
            A = al_nth(1, Expr),
            B = al_nth(2, Expr),
            case ((Hd =:= "+") andalso
                al_truthy(xa_air_rt_int_lit_p(B)) andalso
                al_truthy(xa_air_rt_disp_ok_p((Acc + B)))) of
                true -> xa_air_rt_peel_i64_const(A, (Acc + B));
                false -> case ((Hd =:= "+") andalso
                    al_truthy(xa_air_rt_int_lit_p(A)) andalso
                    al_truthy(xa_air_rt_disp_ok_p((Acc + A)))) of
                    true -> xa_air_rt_peel_i64_const(B, (Acc + A));
                    false -> case ((Hd =:= "-") andalso
                        al_truthy(xa_air_rt_int_lit_p(B)) andalso
                        al_truthy(xa_air_rt_disp_ok_p((Acc - B)))) of
                        true -> xa_air_rt_peel_i64_const(A, (Acc - B));
                        false -> al_cons(Expr, Acc)
                    end
                end
            end;
        false -> al_cons(Expr, Acc)
    end.

%% Extracts a constant byte displacement from `i64->ptr` (canceling `val->i64` round-trips) or constant `ptr+`
%% bases, returning `(base . disp)`.
xa_air_rt_peel_base(BaseForm) ->
    case ((is_list(BaseForm) andalso BaseForm =/= []) andalso al_truthy(xa_air_proper_list_p(BaseForm))) of
        true ->
            Hd = xa_air_rt_kw_str(al_car(BaseForm)),
            N = xa_list_len(BaseForm),
            case ((Hd =:= "i64->ptr") andalso (N =:= 2)) of
                true -> Pr = xa_air_rt_peel_i64_const(al_nth(1, BaseForm), 0),
                E0 = al_car(Pr),
                K0 = al_cdr(Pr),
                case ((is_list(E0) andalso E0 =/= []) andalso
                    al_truthy(xa_air_proper_list_p(E0)) andalso
                    (xa_list_len(E0) =:= 2) andalso
                    (xa_air_rt_kw_str(al_car(E0)) =:= "val->i64")) of
                    true -> al_cons(al_nth(1, E0), K0);
                    false -> case (K0 == 0) of
                        true -> al_cons(BaseForm, 0);
                        false -> al_cons(['i64->ptr', E0], K0)
                    end
                end;
                false -> case ((Hd =:= "ptr+") andalso
                    (N =:= 3) andalso
                    al_truthy(xa_air_rt_int_lit_p(al_nth(2, BaseForm))) andalso
                    al_truthy(xa_air_rt_disp_ok_p(al_nth(2, BaseForm)))) of
                    true -> al_cons(al_nth(1, BaseForm), al_nth(2, BaseForm));
                    false -> al_cons(BaseForm, 0)
                end
            end;
        false -> al_cons(BaseForm, 0)
    end.

%% Matches scaled-index expressions (`*` by scale, or `shl` by 2/3 for scale 4/8) and returns the unscaled
%% index expression or `nil` for SIB folding.
xa_air_rt_match_scaled(Expr, Scale) ->
    case ((is_list(Expr) andalso Expr =/= []) andalso
        al_truthy(xa_air_proper_list_p(Expr)) andalso
        (xa_list_len(Expr) =:= 3)) of
        true ->
            Hd = xa_air_rt_kw_str(al_car(Expr)),
            A = al_nth(1, Expr),
            B = al_nth(2, Expr),
            case ((Hd =:= "*") andalso al_truthy(xa_air_rt_int_lit_p(B)) andalso (B == Scale)) of
                true -> A;
                false -> case ((Hd =:= "*") andalso al_truthy(xa_air_rt_int_lit_p(A)) andalso (A == Scale)) of
                    true -> B;
                    false -> case ((Hd =:= "shl") andalso (Scale == 8) andalso al_truthy(xa_air_rt_int_lit_p(B)) andalso (B == 3)) of
                        true -> A;
                        false -> case ((Hd =:= "shl") andalso (Scale == 4) andalso al_truthy(xa_air_rt_int_lit_p(B)) andalso (B == 2)) of
                            true -> A;
                            false -> nil
                        end
                    end
                end
            end;
        false -> nil
    end.

%% Maps an AIR memory element type to its native SIB index scale (8, 4, 1) or 0 when indexed addressing is unsupported.
xa_air_rt_native_sib_scale(Mty) ->
    case ((Mty =:= "i64") orelse (Mty =:= "val") orelse (Mty =:= "ptr")) of
        true -> 8;
        false -> case (Mty =:= "i32") of
            true -> 4;
            false -> case (Mty =:= "i8") of
                true -> 1;
                false -> 0
            end
        end
    end.

%% Returns either (list 'load base-form off-form) or (list 'loadx base-form idx-form scale disp)
xa_air_rt_fold_mem(Mty, BaseForm, OffForm) ->
    Bp = xa_air_rt_peel_base(BaseForm),
    B0 = al_car(Bp),
    K0 = al_cdr(Bp),
    Op = xa_air_rt_peel_i64_const(OffForm, 0),
    O0 = al_car(Op),
    K1 = al_cdr(Op),
    Tot = (K0 + K1),
    Sc = xa_air_rt_native_sib_scale(Mty),
    case (al_truthy(xa_air_rt_int_lit_p(O0)) andalso al_truthy(xa_air_rt_disp_ok_p((O0 + Tot)))) of
        true -> Cdisp = (O0 + Tot),
        case ((Sc > 0) andalso
            (is_list(B0) andalso B0 =/= []) andalso
            al_truthy(xa_air_proper_list_p(B0)) andalso
            (xa_list_len(B0) =:= 2) andalso
            (xa_air_rt_kw_str(al_car(B0)) =:= "i64->ptr") andalso
            al_pairp(al_nth(1, B0)) andalso
            al_truthy(xa_air_proper_list_p(al_nth(1, B0))) andalso
            (xa_list_len(al_nth(1, B0)) =:= 3) andalso
            (xa_air_rt_kw_str(al_car(al_nth(1, B0))) =:= "+")) of
            true ->
                A1 = al_nth(1, al_nth(1, B0)),
                A2 = al_nth(2, al_nth(1, B0)),
                Idx2 = case (Sc == 1) of
                    true -> A2;
                    false -> xa_air_rt_match_scaled(A2, Sc)
                end,
                Idx1 = case (not (Idx2 =:= nil orelse Idx2 =:= [])) of
                    true -> nil;
                    false -> case (Sc == 1) of
                        true -> nil;
                        false -> xa_air_rt_match_scaled(A1, Sc)
                    end
                end,
                case (not (Idx2 =:= nil orelse Idx2 =:= [])) of
                    true -> Bp2 = xa_air_rt_peel_base(['i64->ptr', A1]),
                    case al_truthy(xa_air_rt_disp_ok_p((Cdisp + al_cdr(Bp2)))) of
                        true -> [loadx, al_car(Bp2), Idx2, Sc, (Cdisp + al_cdr(Bp2))];
                        false -> [load, B0, Cdisp]
                    end;
                    false -> case ((not (Idx1 =:= nil orelse Idx1 =:= [])) andalso is_atom(A2)) of
                        true -> Bp2_1 = xa_air_rt_peel_base(['i64->ptr', A2]),
                        case al_truthy(xa_air_rt_disp_ok_p((Cdisp + al_cdr(Bp2_1)))) of
                            true -> [loadx, al_car(Bp2_1), Idx1, Sc, (Cdisp + al_cdr(Bp2_1))];
                            false -> [load, B0, Cdisp]
                        end;
                        false -> [load, B0, Cdisp]
                    end
                end;
            false -> [load, B0, Cdisp]
        end;
        false -> case ((Sc > 1) andalso al_truthy(xa_air_rt_disp_ok_p(Tot))) of
            true -> Idx = xa_air_rt_match_scaled(O0, Sc),
            case (not (Idx =:= nil orelse Idx =:= [])) of
                true -> [loadx, B0, Idx, Sc, Tot];
                false -> case (K0 == 0) of
                    true -> [load, B0, OffForm];
                    false -> [load, B0, ['+', OffForm, K0]]
                end
            end;
            false -> case ((Sc == 1) andalso al_truthy(xa_air_rt_disp_ok_p(Tot))) of
                true -> [loadx, B0, O0, 1, Tot];
                false -> case (K0 == 0) of
                    true -> [load, B0, OffForm];
                    false -> [load, BaseForm, OffForm]
                end
            end
        end
    end.

%% Lowers boolean conditions directly into CFG branches (inverting `not`, short-circuiting `b1` `and`/`or`,
%% and eliding constant-true tests) before falling back to value evaluation.
xa_air_rt_step_cond(CondE, Tb, Targs, Fb, Fargs, Kstk, St) ->
    case al_truthy(xa_air_rt_const_true_p(CondE)) of
        true -> xa_air_rt_apply_k_unit(Kstk, xa_air_rt_close_with_jump(Tb, Targs, St));
        false -> case ((is_list(CondE) andalso CondE =/= []) andalso al_truthy(xa_air_proper_list_p(CondE))) of
            true -> Hd = xa_air_rt_kw_str(al_car(CondE)),
            N = xa_list_len(CondE),
            case ((Hd =:= "not") andalso (N =:= 2)) of
                true -> xa_air_rt_step_cond(al_nth(1, CondE), Fb, Fargs, Tb, Targs, Kstk, St);
                false -> case ((Hd =:= "and") andalso (N =:= 1)) of
                    true -> xa_air_rt_apply_k_unit(Kstk, xa_air_rt_close_with_jump(Tb, Targs, St));
                    false -> case ((Hd =:= "and") andalso (N =:= 2)) of
                        true -> xa_air_rt_step_cond(al_nth(1, CondE), Tb, Targs, Fb, Fargs, Kstk, St);
                        false -> case ((Hd =:= "and") andalso (N >= 3) andalso al_truthy(xa_air_rt_b1_expr_p(al_nth(1, CondE)))) of
                            true -> Brm = xa_air_rt_fresh_blk("ca_", St),
                            Mid = al_car(Brm),
                            RestE = case (N =:= 3) of
                                true -> al_nth(2, CondE);
                                false -> al_cons('and', al_cdr(al_cdr(CondE)))
                            end,
                            xa_air_rt_step_cond(
                                al_nth(1, CondE),
                                Mid,
                                nil,
                                Fb,
                                Fargs,
                                al_cons(['k-cond-next', Mid, RestE, Tb, Targs, Fb, Fargs], Kstk),
                                al_cdr(Brm)
                            );
                            false -> case ((Hd =:= "or") andalso (N =:= 1)) of
                                true -> xa_air_rt_apply_k_unit(Kstk, xa_air_rt_close_with_jump(Fb, Fargs, St));
                                false -> case ((Hd =:= "or") andalso (N =:= 2)) of
                                    true -> xa_air_rt_step_cond(al_nth(1, CondE), Tb, Targs, Fb, Fargs, Kstk, St);
                                    false -> case ((Hd =:= "or") andalso (N >= 3) andalso al_truthy(xa_air_rt_b1_expr_p(al_nth(1, CondE)))) of
                                        true -> Brm_1 = xa_air_rt_fresh_blk("co_", St),
                                        Mid_1 = al_car(Brm_1),
                                        RestE_1 = case (N =:= 3) of
                                            true -> al_nth(2, CondE);
                                            false -> al_cons('or', al_cdr(al_cdr(CondE)))
                                        end,
                                        xa_air_rt_step_cond(
                                            al_nth(1, CondE),
                                            Tb,
                                            Targs,
                                            Mid_1,
                                            nil,
                                            al_cons(['k-cond-next', Mid_1, RestE_1, Tb, Targs, Fb, Fargs], Kstk),
                                            al_cdr(Brm_1)
                                        );
                                        false -> xa_air_rt_step([expr, CondE], al_cons(['k-br-cond', Tb, Targs, Fb, Fargs], Kstk), St)
                                    end
                                end
                            end
                        end
                    end
                end
            end;
            false -> xa_air_rt_step([expr, CondE], al_cons(['k-br-cond', Tb, Targs, Fb, Fargs], Kstk), St)
        end
    end.

%% Resolves a thread-context (TC) slot's AIR type ("val" for GC-traced slots, "i64" for raw slots).
xa_air_rt_tc_slot_ty(Sname) ->
    Info = xa_air_tc_slot_info(Sname),
    case (Info =:= nil orelse Info =:= []) of
        true -> error(("xa-air-rt: unknown TC slot " ++ Sname));
        false -> case al_truthy(al_nth(1, Info)) of
            true -> "val";
            false -> "i64"
        end
    end.

%% Looks up a lexical variable's current SSA operand and AIR type, erroring if unbound.
xa_air_rt_eval_var(Nm, St) ->
    Key = case is_list(Nm) of
        true -> Nm;
        false -> format_sexp(Nm)
    end,
    H = xa_sb_get(Key, xa_air_rt_st_env(St)),
    Sid = case (H =:= nil orelse H =:= []) of
        true -> nil;
        false -> al_cdr(H)
    end,
    case (Sid =:= nil orelse Sid =:= []) of
        true -> error(("xa-air-rt: unbound variable " ++ Key));
        false ->
            Vop = al_cdr(xa_sb_get(Sid, xa_air_rt_st_svals(St))),
            Ty = al_cdr(xa_sb_get(Sid, xa_air_rt_st_stys(St))),
            al_cons(Vop, Ty)
    end.

%% Parses (let-mv ((name ty) ...) ...) multi-value result bindings into (name . ty) pairs.
xa_air_rt_parse_mv_bindings(Bs, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Bs),
            case (not ((is_list(B) andalso B =/= []) andalso (xa_list_len(B) =:= 2))) of
                true -> error("xa-air-rt: let-mv binding must be (name ty)");
                false ->
                    Nm = xa_air_ident_str(al_nth(0, B)),
                    Ty = xa_air_rt_parse_ty(al_nth(1, B)),
                    case (not is_list(Nm)) of
                        true -> error("xa-air-rt: let-mv binding name must be identifier");
                        false -> xa_air_rt_parse_mv_bindings(al_cdr(Bs), al_cons(al_cons(Nm, Ty), Acc))
                    end
            end
    end.

%% Allocates fresh SSA destination names for a multi-value instruction (ovf arithmetic, CAS, multi-ret call).
xa_air_rt_fresh_mv_dsts(Bs, Pfx, St, DstsRev, VarsRev) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> [lists:reverse(DstsRev), lists:reverse(VarsRev), St];
        false ->
            B = al_car(Bs),
            Nm = al_car(B),
            Ty = al_cdr(B),
            Vr = xa_air_rt_fresh_val(Pfx, St),
            Vn = al_car(Vr),
            xa_air_rt_fresh_mv_dsts(
                al_cdr(Bs),
                Pfx,
                al_cdr(Vr),
                al_cons([Vn, Ty], DstsRev),
                al_cons([Nm, Ty, [var, Vn]], VarsRev)
            )
    end.

%% Emits the AIR-L instruction for a unary Alien-S v2 operator (casts, bitops, float converts, boolean not).
xa_air_rt_apply_unop(Hd, PairOp, St) ->
    Op = al_car(PairOp),
    case (Hd =:= "val->i64") of
        true -> xa_air_rt_emit1("vb_", "i64", "l.val.bits", [Op], St);
        false -> case (Hd =:= "i64->val") of
            true -> xa_air_rt_emit1("iv_", "val", "l.val.from.i64", [Op], St);
            false -> case (Hd =:= "ptr->i64") of
                true -> xa_air_rt_emit1("pi_", "i64", "l.ptr.to.i64", [Op], St);
                false -> case (Hd =:= "i64->ptr") of
                    true -> xa_air_rt_emit1("ip_", "ptr", "l.i64.to.ptr", [Op], St);
                    false -> case (Hd =:= "fix-word") of
                        true -> xa_air_rt_emit1("fx_", "val", "l.fix.word", [Op], St);
                        false -> case (Hd =:= "neg") of
                            true -> xa_air_rt_emit1("ng_", "i64", "l.neg", [Op], St);
                            false -> case (Hd =:= "fsqrt") of
                                true -> xa_air_rt_emit1("sq_", "f64", "l.fsqrt", [Op], St);
                                false -> case (Hd =:= "i64->f64") of
                                    true -> xa_air_rt_emit1("cf_", "f64", "l.cvt.f64.i64", [Op], St);
                                    false -> case (Hd =:= "f64->i64") of
                                        true -> xa_air_rt_emit1("ci_", "i64", "l.cvt.i64.f64", [Op], St);
                                        false -> case (Hd =:= "f32->f64") of
                                            true -> xa_air_rt_emit1("cf_", "f64", "l.cvt.f64.f32", [Op], St);
                                            false -> case (Hd =:= "f64->f32") of
                                                true -> xa_air_rt_emit1("cf_", "f32", "l.cvt.f32.f64", [Op], St);
                                                false -> case (Hd =:= "popcnt") of
                                                    true -> xa_air_rt_emit1("pc_", "i64", "l.popcnt", [Op], St);
                                                    false -> case (Hd =:= "clz") of
                                                        true -> xa_air_rt_emit1("lz_", "i64", "l.clz", [Op], St);
                                                        false -> case (Hd =:= "ctz") of
                                                            true -> xa_air_rt_emit1("tz_", "i64", "l.ctz", [Op], St);
                                                            false -> case (Hd =:= "bswap32") of
                                                                true -> xa_air_rt_emit1("bs_", "i32", "l.bswap", [Op], St);
                                                                false -> case (Hd =:= "bswap64") of
                                                                    true -> xa_air_rt_emit1("bs_", "i64", "l.bswap", [Op], St);
                                                                    false -> case (Hd =:= "not") of
                                                                        true -> R1 = xa_air_rt_emit1("nz_", "i64", "l.zext", [['imm-type', "i64"], Op], St),
                                                                        xa_air_rt_emit1("nt_", "b1", "l.eq", [al_car(al_car(R1)), ['imm-i', 0]], al_cdr(R1));
                                                                        false -> error(("xa-air-rt: unknown unary op " ++ Hd))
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

%% Emits `opc a b` (true means out of bounds) in the open block and closes it with a branch to err-ref
%% or a fresh continuation block; returns (continuation-block . st) with the continuation still unopened.
xa_air_rt_s_guard(Opc, A, B, ErrRef, St) ->
    C = xa_air_rt_emit1("ck_", "b1", Opc, [A, B], St),
    Nx = xa_air_rt_fresh_blk("sck_", al_cdr(C)),
    Br = xa_air_mk_term("br", [al_car(al_car(C)), ErrRef, ['blk-ref', al_car(Nx), nil]], nil, nil),
    al_cons(al_car(Nx), xa_air_rt_close_blk(Br, al_cdr(Nx))).

%% Emits guard specs in order: `(opc a b)` traps when true (b may be 'tmp), `("sub8" x)` sets tmp = x - 8.
%% Returns (pending-block . st): pending, when non-nil, is the closed predecessor's unopened continuation.
xa_air_rt_s_guards_loop(Specs, Tmp, ErrRef, Nxt, St) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> al_cons(Nxt, St);
        false ->
            St1 = case (Nxt =:= nil orelse Nxt =:= []) of
                true -> St;
                false -> xa_air_rt_open_blk(Nxt, nil, nil, St)
            end,
            Sp = al_car(Specs),
            case (al_car(Sp) =:= "sub8") of
                true ->
                    R = xa_air_rt_emit1("lm_", "i64", "l.sub", [al_nth(1, Sp), ['imm-i', 8]], St1),
                    xa_air_rt_s_guards_loop(al_cdr(Specs), al_car(al_car(R)), ErrRef, nil, al_cdr(R));
                false ->
                    G = xa_air_rt_s_guard(
                        al_car(Sp),
                        al_nth(1, Sp),
                        case (al_nth(2, Sp) =:= tmp) of
                            true -> Tmp;
                            false -> al_nth(2, Sp)
                        end,
                        ErrRef,
                        St1
                    ),
                    xa_air_rt_s_guards_loop(al_cdr(Specs), Tmp, ErrRef, al_car(G), al_cdr(G))
            end
    end.

%% Emits typed Alien-S bounds guards (ending in a guard), one shared cold `trap bounds` block, and
%% opens the in-bounds continuation block.
xa_air_rt_s_guarded(Specs, St) ->
    Chk = case (Specs =:= nil orelse Specs =:= []) of
        true -> error("xa-air-rt: checked access without guards");
        false -> true
    end,
    Err = xa_air_rt_fresh_blk("soob_", St),
    R = xa_air_rt_s_guards_loop(Specs, nil, ['blk-ref', al_car(Err), nil], nil, al_cdr(Err)),
    _Th1 = xa_air_rt_open_blk(al_car(Err), nil, ["cold"], al_cdr(R)),
    _Th2 = xa_air_rt_close_blk(xa_air_mk_term("trap", [['imm-sym', "bounds"]], nil, nil), _Th1),
    xa_air_rt_open_blk(al_car(R), nil, nil, _Th2).

%% Guard specs for a w-byte (1 or 8) access at idx under check mode "both", "neg" (only idx >= 0 unproven),
%% "end" (only idx + w <= len unproven) or "none" (index proven; put! keeps its value guard); other modes are
%% rejected. Signed compares fail closed on negative lengths: idx >= len traps for w = 1; for w = 8, len < 8
%% traps and then idx u> len - 8 rejects both negative and too-large idx.
xa_air_rt_s_idx_specs(Mode, Len, Idx, W) ->
    Neg = ["l.lt", Idx, ['imm-i', 0]],
    HasEnd = ((Mode =:= "both") orelse (Mode =:= "end")),
    case (not (al_truthy(HasEnd) orelse (Mode =:= "neg") orelse (Mode =:= "none"))) of
        true -> error(("xa-air-rt: unknown typed Alien-S check mode " ++ al_str(Mode)));
        false -> case ((W == 8) andalso al_truthy(HasEnd)) of
            true -> [["l.lt", Len, ['imm-i', 8]], ["sub8", Len], ["l.ugt", Idx, tmp]];
            false -> case (Mode =:= "none") of
                true -> nil;
                false -> case (W == 8) of
                    true -> [Neg];
                    false -> case (Mode =:= "both") of
                        true -> [Neg, ["l.ge", Idx, Len]];
                        false -> case (Mode =:= "end") of
                            true -> [["l.ge", Idx, Len]];
                            false -> [Neg]
                        end
                    end
                end
            end
        end
    end.

%% Checked byte read for typed Alien-S `at`: emits the index guards mode requires, then zero-extends the byte.
xa_air_rt_s_byte_at(Mode, Ptr, Len, Idx, St) ->
    St1 = xa_air_rt_s_guarded(xa_air_rt_s_idx_specs(Mode, Len, Idx, 1), St),
    Byte = xa_air_rt_emit1("ld_", "i8", "l.load", [['imm-type', "i8"], Ptr, Idx], St1),
    xa_air_rt_emit1("cv_", "i64", "l.zext", [['imm-type', "i64"], al_car(al_car(Byte))], al_cdr(Byte)).

%% Checked little-endian 8-byte read for typed Alien-S `load-u64` (unaligned; both targets are little-endian).
xa_air_rt_s_load_u64(Mode, Ptr, Len, Idx, St) ->
    St1 = xa_air_rt_s_guarded(xa_air_rt_s_idx_specs(Mode, Len, Idx, 8), St),
    xa_air_rt_emit1("ld_", "i64", "l.load", [['imm-type', "i64"], Ptr, Idx], St1).

%% Checked byte store for typed Alien-S `put!`: the index guards mode requires, then a value guard
%% (unsigned val > 255) before truncating and storing i8.
xa_air_rt_s_byte_put(Mode, Ptr, Len, Idx, Val, St) ->
    Specs = xa_append_fast(xa_air_rt_s_idx_specs(Mode, Len, Idx, 1), [["l.ugt", Val, ['imm-i', 255]]]),
    St1 = xa_air_rt_s_guarded(Specs, St),
    Bval = xa_air_rt_emit1("cv_", "i8", "l.trunc", [['imm-type', "i8"], Val], St1),
    xa_air_rt_emit0("l.store", [['imm-type', "i8"], Ptr, Idx, al_car(al_car(Bval))], al_cdr(Bval)).

%% Emits the AIR instruction for a value-producing Alien-S v2 form once all argument expressions are lowered.
xa_air_rt_finish_expr_call(Kind, Extra, Vals, St) ->
    case (Kind =:= unop) of
        true -> xa_air_rt_apply_unop(Extra, al_nth(0, Vals), St);
        false -> case (Kind =:= 'ty-unop') of
            true -> Op = al_car(al_nth(0, Vals)),
            Dty = Extra,
            AirOp = al_car(Extra),
            Mty = al_cdr(Extra),
            xa_air_rt_emit1("cv_", Mty, AirOp, [['imm-type', Mty], Op], St);
            false -> case (Kind =:= binop) of
                true -> A = al_car(al_nth(0, Vals)),
                B = al_car(al_nth(1, Vals)),
                xa_air_rt_emit1("op_", al_nth(1, Extra), al_nth(0, Extra), [A, B], St);
                false -> case (Kind =:= fcmp) of
                    true -> xa_air_rt_emit1(
                        "fc_",
                        "b1",
                        "l.fcmp",
                        [['imm-sym', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals))],
                        St
                    );
                    false -> case (Kind =:= rotr32) of
                        true -> Rty = case (al_cdr(al_nth(0, Vals)) =:= "i32") of
                            true -> "i32";
                            false -> "i64"
                        end,
                        xa_air_rt_emit1("rr_", Rty, "l.rotr32", [al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals))], St);
                        false -> case (Kind =:= alloca) of
                            true -> xa_air_rt_emit1("al_", "ptr", "l.alloca", [al_car(al_nth(0, Vals))], St);
                            false -> case (Kind =:= 'ptr+') of
                                true -> xa_air_rt_emit1("pa_", "ptr", "l.ptr.add", [al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals))], St);
                                false -> case (Kind =:= select) of
                                    true -> xa_air_rt_emit1(
                                        "sl_",
                                        al_cdr(al_nth(1, Vals)),
                                        "l.select",
                                        [al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals)), al_car(al_nth(2, Vals))],
                                        St
                                    );
                                    false -> case (Kind =:= fma) of
                                        true -> xa_air_rt_emit1(
                                            "fm_",
                                            Extra,
                                            "l.fma",
                                            [al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals)), al_car(al_nth(2, Vals))],
                                            St
                                        );
                                        false -> case (Kind =:= 's-byte-at') of
                                            true -> xa_air_rt_s_byte_at(
                                                Extra,
                                                al_car(al_nth(0, Vals)),
                                                al_car(al_nth(1, Vals)),
                                                al_car(al_nth(2, Vals)),
                                                St
                                            );
                                            false -> case (Kind =:= 's-load-u64') of
                                                true -> xa_air_rt_s_load_u64(
                                                    Extra,
                                                    al_car(al_nth(0, Vals)),
                                                    al_car(al_nth(1, Vals)),
                                                    al_car(al_nth(2, Vals)),
                                                    St
                                                );
                                                false -> case (Kind =:= load) of
                                                    true -> xa_air_rt_emit1(
                                                        "ld_",
                                                        Extra,
                                                        "l.load",
                                                        [['imm-type', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals))],
                                                        St
                                                    );
                                                    false -> case (Kind =:= 'load-acq') of
                                                        true -> xa_air_rt_emit1_attrs(
                                                            "la_",
                                                            Extra,
                                                            "l.load.acq",
                                                            [['imm-type', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals))],
                                                            [["ord", "acq"]],
                                                            St
                                                        );
                                                        false -> case (Kind =:= 'load-vol') of
                                                            true -> xa_air_rt_emit1(
                                                                "lv_",
                                                                Extra,
                                                                "l.load.vol",
                                                                [['imm-type', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals))],
                                                                St
                                                            );
                                                            false -> case (Kind =:= xadd) of
                                                                true -> xa_air_rt_emit1_attrs(
                                                                    "xa_",
                                                                    Extra,
                                                                    "l.xadd",
                                                                    [['imm-type', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals)), al_car(al_nth(2, Vals))],
                                                                    [["ord", "sc"]],
                                                                    St
                                                                );
                                                                false -> case (Kind =:= xchg) of
                                                                    true -> xa_air_rt_emit1_attrs(
                                                                        "xx_",
                                                                        Extra,
                                                                        "l.xchg",
                                                                        [['imm-type', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals)), al_car(al_nth(2, Vals))],
                                                                        [["ord", "sc"]],
                                                                        St
                                                                    );
                                                                    false -> case (Kind =:= loadx) of
                                                                        true -> Mty_1 = al_nth(0, Extra),
                                                                        Sc = al_nth(1, Extra),
                                                                        Disp = al_nth(2, Extra),
                                                                        xa_air_rt_emit1(
                                                                            "lx_",
                                                                            Mty_1,
                                                                            "l.loadx",
                                                                            [
                                                                                ['imm-type', Mty_1],
                                                                                al_car(al_nth(0, Vals)),
                                                                                al_car(al_nth(1, Vals)),
                                                                                ['imm-i', Sc],
                                                                                ['imm-i', Disp]
                                                                            ],
                                                                            St
                                                                        );
                                                                        false -> case (Kind =:= 'call-expr') of
                                                                            true -> Fnm = Extra,
                                                                            H = xa_sb_get(Fnm, xa_air_rt_st_sigs(St)),
                                                                            Rets = case (H =:= nil orelse H =:= []) of
                                                                                true -> nil;
                                                                                false -> al_cdr(H)
                                                                            end,
                                                                            Rty_1 = case (is_list(Rets) andalso Rets =/= []) of
                                                                                true -> al_car(Rets);
                                                                                false -> error(("xa-air-rt: void/unknown call in expr: " ++ Fnm))
                                                                            end,
                                                                            Ops = xa_air_rt_collect_ops(Vals, nil),
                                                                            xa_air_rt_emit1("cr_", Rty_1, "call", al_cons(['imm-sym', Fnm], Ops), St);
                                                                            false -> case (Kind =:= 'call-clo-expr') of
                                                                                true -> Ops_1 = xa_air_rt_collect_ops(Vals, nil),
                                                                                xa_air_rt_emit1("cc_", "val", "call.clo", Ops_1, St);
                                                                                false -> case (Kind =:= 'call-rt-expr') of
                                                                                    true -> Fnm_1 = Extra,
                                                                                    H_1 = xa_sb_get(Fnm_1, xa_air_rt_st_sigs(St)),
                                                                                    Rets_1 = case (H_1 =:= nil orelse H_1 =:= []) of
                                                                                        true -> ["val"];
                                                                                        false -> al_cdr(H_1)
                                                                                    end,
                                                                                    Rty_2 = case (is_list(Rets_1) andalso Rets_1 =/= []) of
                                                                                        true -> al_car(Rets_1);
                                                                                        false -> "val"
                                                                                    end,
                                                                                    Ops_2 = xa_air_rt_collect_ops(Vals, nil),
                                                                                    xa_air_rt_emit1("rt_", Rty_2, "call.rt", al_cons(['imm-sym', Fnm_1], Ops_2), St);
                                                                                    false -> case (Kind =:= 'call-ext-expr') of
                                                                                        true -> Csym = al_nth(0, Extra),
                                                                                        Nfixed = al_nth(1, Extra),
                                                                                        Rty_3 = al_nth(2, Extra),
                                                                                        Ops_3 = xa_air_rt_collect_ops(Vals, nil),
                                                                                        xa_air_rt_emit1(
                                                                                            "cx_",
                                                                                            Rty_3,
                                                                                            "call.ext",
                                                                                            [['imm-sym', Csym] | al_cons(['imm-i', Nfixed], Ops_3)],
                                                                                            St
                                                                                        );
                                                                                        false -> case (Kind =:= 'call-ext-raw-expr') of
                                                                                            true -> Csym_1 = al_nth(0, Extra),
                                                                                            Nfixed_1 = al_nth(1, Extra),
                                                                                            Rty_4 = al_nth(2, Extra),
                                                                                            Ops_4 = xa_air_rt_collect_ops(Vals, nil),
                                                                                            xa_air_rt_emit1(
                                                                                                "cr_",
                                                                                                Rty_4,
                                                                                                "call.ext.raw",
                                                                                                [['imm-sym', Csym_1] | al_cons(['imm-i', Nfixed_1], Ops_4)],
                                                                                                St
                                                                                            );
                                                                                            false -> case (Kind =:= 'sys-expr') of
                                                                                                true -> Ops_5 = xa_air_rt_collect_ops(Vals, nil),
                                                                                                case al_truthy(xa_air_rt_target_pal_sys_p(xa_air_rt_st_target(St))) of
                                                                                                    true ->
                                                                                                        xa_air_rt_emit1(
                                                                                                            "sy_",
                                                                                                            "i64",
                                                                                                            "call",
                                                                                                            al_cons(['imm-sym', xa_air_rt_sys_pal_name(Extra)], Ops_5),
                                                                                                            St
                                                                                                        );
                                                                                                    false -> xa_air_rt_emit1("sy_", "i64", "l.sys", al_cons(['imm-sym', Extra], Ops_5), St)
                                                                                                end;
                                                                                                false -> case (Kind =:= vload) of
                                                                                                    true -> xa_air_rt_emit1(
                                                                                                        "vl_",
                                                                                                        Extra,
                                                                                                        "v.load",
                                                                                                        [['imm-type', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals))],
                                                                                                        St
                                                                                                    );
                                                                                                    false -> case (Kind =:= vbin) of
                                                                                                        true -> xa_air_rt_emit1(
                                                                                                            "vb_",
                                                                                                            al_cdr(al_nth(0, Vals)),
                                                                                                            Extra,
                                                                                                            [al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals))],
                                                                                                            St
                                                                                                        );
                                                                                                        false -> case (Kind =:= vfma) of
                                                                                                            true -> xa_air_rt_emit1(
                                                                                                                "vf_",
                                                                                                                al_cdr(al_nth(2, Vals)),
                                                                                                                "v.fma",
                                                                                                                [al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals)), al_car(al_nth(2, Vals))],
                                                                                                                St
                                                                                                            );
                                                                                                            false -> case (Kind =:= vbcast) of
                                                                                                                true -> xa_air_rt_emit1("vc_", Extra, "v.broadcast", [['imm-type', Extra], al_car(al_nth(0, Vals))], St);
                                                                                                                false -> case (Kind =:= vmask) of
                                                                                                                    true -> xa_air_rt_emit1(
                                                                                                                        "vm_",
                                                                                                                        "i64",
                                                                                                                        "v.movemask",
                                                                                                                        [['imm-type', al_cdr(al_nth(0, Vals))], al_car(al_nth(0, Vals))],
                                                                                                                        St
                                                                                                                    );
                                                                                                                    false -> case (Kind =:= vred) of
                                                                                                                        true -> Vty = al_cdr(al_nth(0, Vals)),
                                                                                                                        case (not al_truthy(xa_air_v_vec_type_p(Vty))) of
                                                                                                                            true -> error("xa-air-rt: vred expects a (vec ELEM LANES) operand");
                                                                                                                            false -> case (al_truthy(xa_air_v_float_type_p(al_nth(1, Vty))) andalso
                                                                                                                                ((Extra =:= "and") orelse (Extra =:= "or") orelse (Extra =:= "xor"))) of
                                                                                                                                true -> error("xa-air-rt: vred and/or/xor needs integer lanes");
                                                                                                                                false -> xa_air_rt_emit1(
                                                                                                                                    "vr_",
                                                                                                                                    al_nth(1, Vty),
                                                                                                                                    "v.reduce",
                                                                                                                                    [['imm-sym', Extra], ['imm-type', Vty], al_car(al_nth(0, Vals))],
                                                                                                                                    St
                                                                                                                                )
                                                                                                                            end
                                                                                                                        end;
                                                                                                                        false -> case (Kind =:= vwiden) of
                                                                                                                            true -> xa_air_rt_emit1("vw_", Extra, "v.widen", [['imm-type', Extra], al_car(al_nth(0, Vals))], St);
                                                                                                                            false -> case (Kind =:= vget) of
                                                                                                                                true -> xa_air_rt_emit1(
                                                                                                                                    "vg_",
                                                                                                                                    al_car(Extra),
                                                                                                                                    "v.extract",
                                                                                                                                    [['imm-type', al_car(Extra)], al_car(al_nth(0, Vals)), ['imm-i', al_cdr(Extra)]],
                                                                                                                                    St
                                                                                                                                );
                                                                                                                                false -> error("xa-air-rt: unknown expr call kind")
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

%% Strips type tags from evaluated (operand . type) pairs to produce a flat AIR argument operand list.
xa_air_rt_collect_ops(Vals, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_collect_ops(al_cdr(Vals), al_cons(al_car(al_car(Vals)), Acc))
    end.

%% Emits the AIR instruction or block terminator for a statement form once all argument expressions are lowered.
xa_air_rt_finish_stmt_call(Kind, Extra, Vals, St) ->
    case (Kind =:= 's-byte-put') of
        true -> xa_air_rt_s_byte_put(
            Extra,
            al_car(al_nth(0, Vals)),
            al_car(al_nth(1, Vals)),
            al_car(al_nth(2, Vals)),
            al_car(al_nth(3, Vals)),
            St
        );
        false -> case (Kind =:= store) of
            true -> xa_air_rt_emit0(
                "l.store",
                [['imm-type', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals)), al_car(al_nth(2, Vals))],
                St
            );
            false -> case (Kind =:= 'store-rel') of
                true -> xa_air_rt_emit0_attrs(
                    "l.store.rel",
                    [['imm-type', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals)), al_car(al_nth(2, Vals))],
                    [["ord", "rel"]],
                    St
                );
                false -> case (Kind =:= 'xadd-void') of
                    true -> al_cdr(xa_air_rt_emit1_attrs(
    "xa_",
    Extra,
    "l.xadd",
    [['imm-type', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals)), al_car(al_nth(2, Vals))],
    [["ord", "sc"]],
    St
));
                    false -> case (Kind =:= 'xchg-void') of
                        true -> al_cdr(xa_air_rt_emit1_attrs(
    "xx_",
    Extra,
    "l.xchg",
    [['imm-type', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals)), al_car(al_nth(2, Vals))],
    [["ord", "sc"]],
    St
));
                        false -> case (Kind =:= storex) of
                            true -> Mty = al_nth(0, Extra),
                            Sc = al_nth(1, Extra),
                            Disp = al_nth(2, Extra),
                            xa_air_rt_emit0(
                                "l.storex",
                                [
                                    ['imm-type', Mty],
                                    al_car(al_nth(0, Vals)),
                                    al_car(al_nth(1, Vals)),
                                    ['imm-i', Sc],
                                    ['imm-i', Disp],
                                    al_car(al_nth(2, Vals))
                                ],
                                St
                            );
                            false -> case (Kind =:= 'tc-store') of
                                true -> Sname = Extra,
                                Sty = xa_air_rt_tc_slot_ty(Sname),
                                Ops = xa_air_rt_collect_ops(Vals, nil),
                                xa_air_rt_emit0("l.tc.store", [['imm-type', Sty] | al_cons(['imm-sym', Sname], Ops)], St);
                                false -> case (Kind =:= 'hp-set') of
                                    true -> xa_air_rt_emit0("l.hp.set", [al_car(al_nth(0, Vals))], St);
                                    false -> case (Kind =:= 'hl-set') of
                                        true -> xa_air_rt_emit0("l.hl.set", [al_car(al_nth(0, Vals))], St);
                                        false -> case (Kind =:= memcpy) of
                                            true -> xa_air_rt_emit0("l.memcpy", xa_air_rt_collect_ops(Vals, nil), St);
                                            false -> case (Kind =:= memset) of
                                                true -> xa_air_rt_emit0("l.memset", xa_air_rt_collect_ops(Vals, nil), St);
                                                false -> case (Kind =:= 'icache-flush') of
                                                    true -> xa_air_rt_emit0("l.icache.flush", xa_air_rt_collect_ops(Vals, nil), St);
                                                    false -> case (Kind =:= 'let-mv') of
                                                        true -> Bs = al_nth(0, Extra),
                                                        Aop = al_nth(1, Extra),
                                                        Mty_1 = al_nth(2, Extra),
                                                        Attrs = al_nth(3, Extra),
                                                        Ops0 = xa_air_rt_collect_ops(Vals, nil),
                                                        Ops_1 = case (Mty_1 =:= nil orelse Mty_1 =:= []) of
                                                            true -> Ops0;
                                                            false -> al_cons(['imm-type', Mty_1], Ops0)
                                                        end,
                                                        Mr = xa_air_rt_fresh_mv_dsts(Bs, "mv_", St, nil, nil),
                                                        Dsts = al_nth(0, Mr),
                                                        Vars = al_nth(1, Mr),
                                                        St1 = xa_air_rt_push_inst(xa_air_mk_inst(Dsts, Aop, Ops_1, nil, nil, Attrs), al_nth(2, Mr)),
                                                        xa_air_rt_bind_list_slots(Vars, St1);
                                                        false -> case (Kind =:= 'let-mv-call') of
                                                            true -> Bs_1 = al_nth(0, Extra),
                                                            Fnm = al_nth(1, Extra),
                                                            Ops_2 = al_cons(['imm-sym', Fnm], xa_air_rt_collect_ops(Vals, nil)),
                                                            Mr_1 = xa_air_rt_fresh_mv_dsts(Bs_1, "mv_", St, nil, nil),
                                                            Dsts_1 = al_nth(0, Mr_1),
                                                            Vars_1 = al_nth(1, Mr_1),
                                                            St1_1 = xa_air_rt_push_inst(xa_air_mk_inst(Dsts_1, "call", Ops_2, nil, nil, nil), al_nth(2, Mr_1)),
                                                            xa_air_rt_bind_list_slots(Vars_1, St1_1);
                                                            false -> case (Kind =:= 'let-mv-clo') of
                                                                true -> Bs_2 = al_nth(0, Extra),
                                                                Ops_3 = xa_air_rt_collect_ops(Vals, nil),
                                                                Mr_2 = xa_air_rt_fresh_mv_dsts(Bs_2, "mv_", St, nil, nil),
                                                                Dsts_2 = al_nth(0, Mr_2),
                                                                Vars_2 = al_nth(1, Mr_2),
                                                                St1_2 = xa_air_rt_push_inst(xa_air_mk_inst(Dsts_2, "call.clo", Ops_3, nil, nil, nil), al_nth(2, Mr_2)),
                                                                xa_air_rt_bind_list_slots(Vars_2, St1_2);
                                                                false -> case (Kind =:= 'sys-void') of
                                                                    true -> Ops_4 = xa_air_rt_collect_ops(Vals, nil),
                                                                    case al_truthy(xa_air_rt_target_pal_sys_p(xa_air_rt_st_target(St))) of
                                                                        true ->
                                                                            Pnm = xa_air_rt_sys_pal_name(Extra),
                                                                            H = xa_sb_get(Pnm, xa_air_rt_st_sigs(St)),
                                                                            Rets = case (H =:= nil orelse H =:= []) of
                                                                                true -> nil;
                                                                                false -> al_cdr(H)
                                                                            end,
                                                                            case (is_list(Rets) andalso Rets =/= []) of
                                                                                true -> al_cdr(xa_air_rt_emit1("sv_", al_car(Rets), "call", al_cons(['imm-sym', Pnm], Ops_4), St));
                                                                                false -> xa_air_rt_emit0("call", al_cons(['imm-sym', Pnm], Ops_4), St)
                                                                            end;
                                                                        false -> al_cdr(xa_air_rt_emit1("sv_", "i64", "l.sys", al_cons(['imm-sym', Extra], Ops_4), St))
                                                                    end;
                                                                    false -> case (Kind =:= 'call-ext-void') of
                                                                        true -> Csym = al_nth(0, Extra),
                                                                        Nfixed = al_nth(1, Extra),
                                                                        Ops_5 = xa_air_rt_collect_ops(Vals, nil),
                                                                        xa_air_rt_emit0("call.ext", [['imm-sym', Csym] | al_cons(['imm-i', Nfixed], Ops_5)], St);
                                                                        false -> case (Kind =:= 'call-ext-raw-void') of
                                                                            true -> Csym_1 = al_nth(0, Extra),
                                                                            Nfixed_1 = al_nth(1, Extra),
                                                                            Ops_6 = xa_air_rt_collect_ops(Vals, nil),
                                                                            xa_air_rt_emit0("call.ext.raw", [['imm-sym', Csym_1] | al_cons(['imm-i', Nfixed_1], Ops_6)], St);
                                                                            false -> case (Kind =:= 'call-void') of
                                                                                true -> Fnm_1 = Extra,
                                                                                H_1 = xa_sb_get(Fnm_1, xa_air_rt_st_sigs(St)),
                                                                                Rets_1 = case (H_1 =:= nil orelse H_1 =:= []) of
                                                                                    true -> nil;
                                                                                    false -> al_cdr(H_1)
                                                                                end,
                                                                                Ops_7 = xa_air_rt_collect_ops(Vals, nil),
                                                                                case al_truthy(xa_air_rt_nogc_ext_p(Fnm_1)) of
                                                                                    true -> xa_air_rt_emit0_attrs(
                                                                                        "call.rt",
                                                                                        al_cons(['imm-sym', Fnm_1], Ops_7),
                                                                                        [["nogc", true], ["eff", 3]],
                                                                                        St
                                                                                    );
                                                                                    false -> case (is_list(Rets_1) andalso Rets_1 =/= []) of
                                                                                        true -> al_cdr(xa_air_rt_emit1("cv_", al_car(Rets_1), "call", al_cons(['imm-sym', Fnm_1], Ops_7), St));
                                                                                        false -> xa_air_rt_emit0("call", al_cons(['imm-sym', Fnm_1], Ops_7), St)
                                                                                    end
                                                                                end;
                                                                                false -> case (Kind =:= 'call-clo-void') of
                                                                                    true -> Ops_8 = xa_air_rt_collect_ops(Vals, nil),
                                                                                    al_cdr(xa_air_rt_emit1("cv_", "val", "call.clo", Ops_8, St));
                                                                                    false -> case (Kind =:= ret) of
                                                                                        true -> xa_air_rt_close_blk(xa_air_mk_term("ret", xa_air_rt_collect_ops(Vals, nil), nil, nil), St);
                                                                                        false -> case (Kind =:= tailcall) of
                                                                                            true -> Ops_9 = xa_air_rt_collect_ops(Vals, nil),
                                                                                            case al_truthy(xa_air_rt_nogc_ext_p(Extra)) of
                                                                                                true ->
                                                                                                    xa_air_rt_close_blk(
                                                                                                        xa_air_mk_term("tailcall.rt", al_cons(['imm-sym', Extra], Ops_9), nil, [["nogc", true], ["eff", 3]]),
                                                                                                        St
                                                                                                    );
                                                                                                false -> xa_air_rt_close_blk(xa_air_mk_term("tailcall", al_cons(['imm-sym', Extra], Ops_9), nil, nil), St)
                                                                                            end;
                                                                                            false -> case (Kind =:= 'tailcall-clo') of
                                                                                                true -> xa_air_rt_close_blk(xa_air_mk_term("tailcall.clo", xa_air_rt_collect_ops(Vals, nil), nil, nil), St);
                                                                                                false -> case (Kind =:= vstore) of
                                                                                                    true -> xa_air_rt_emit0(
                                                                                                        "v.store",
                                                                                                        [['imm-type', Extra], al_car(al_nth(0, Vals)), al_car(al_nth(1, Vals)), al_car(al_nth(2, Vals))],
                                                                                                        St
                                                                                                    );
                                                                                                    false -> error("xa-air-rt: unknown stmt call kind")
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
                        end
                    end
                end
            end
        end
    end.

%% Tail-recursive CPS trampoline dispatching statement, expression, value-continuation, and unit-continuation steps.
xa_air_rt_step(Task, Kstk, St) ->
    Tag = al_car(Task),
    case (Tag =:= unit) of
        true -> xa_air_rt_apply_k_unit(Kstk, St);
        false -> case (Tag =:= val) of
            true -> xa_air_rt_apply_k_val(al_nth(1, Task), Kstk, St);
            false -> case (Tag =:= expr) of
                true -> xa_air_rt_step_expr(al_nth(1, Task), Kstk, St);
                false -> case (Tag =:= stmt) of
                    true -> case (not al_truthy(xa_air_rt_st_open_p(St))) of
                        true -> xa_air_rt_apply_k_unit(Kstk, St);
                        false -> xa_air_rt_step_stmt(al_nth(1, Task), Kstk, St)
                    end;
                    false -> error("xa-air-rt: invalid CPS task")
                end
            end
        end
    end.

%% Resumes unit-returning continuations for sequencing, lexical scope exit, statement if-joins, and while exits.
xa_air_rt_apply_k_unit(Kstk, St) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> St;
        false ->
            K = al_car(Kstk),
            Krem = al_cdr(Kstk),
            Kt = al_car(K),
            case (Kt =:= 'k-seq') of
                true -> Stmts = al_nth(1, K),
                case ((Stmts =:= nil orelse Stmts =:= []) orelse (not al_truthy(xa_air_rt_st_open_p(St)))) of
                    true -> xa_air_rt_apply_k_unit(Krem, St);
                    false -> xa_air_rt_step([stmt, al_car(Stmts)], al_cons(['k-seq', al_cdr(Stmts)], Krem), St)
                end;
                false -> case (Kt =:= 'k-let-end') of
                    true -> SavedEnv = al_nth(1, K),
                    SavedAsids = al_nth(2, K),
                    xa_air_rt_apply_k_unit(
                        Krem,
                        xa_air_rt_st_set_vars(
                            St,
                            xa_air_rt_st_sid(St),
                            SavedEnv,
                            xa_air_rt_st_stys(St),
                            xa_air_rt_st_svals(St),
                            SavedAsids
                        )
                    );
                    false -> case (Kt =:= 'k-if-then') of
                        true -> ElseS = al_nth(1, K),
                        HasElse = al_nth(2, K),
                        PreSids = al_nth(3, K),
                        PreVals = al_nth(4, K),
                        ElseB = al_nth(6, K),
                        ThenOpen = xa_air_rt_st_open_p(St),
                        ThenEndB = xa_air_rt_st_bname(St),
                        ThenEndVals = xa_air_rt_st_svals(St),
                        case (not al_truthy(HasElse)) of
                            true ->
                                case (not al_truthy(ThenOpen)) of
                                    true ->
                                        St1 = xa_air_rt_st_set_svals(St, PreVals),
                                        xa_air_rt_apply_k_unit(Krem, xa_air_rt_open_blk(ElseB, nil, nil, St1));
                                    false ->
                                        Jr = xa_air_rt_fresh_blk("ifj_", St),
                                        JoinB = al_car(Jr),
                                        St1_1 = al_cdr(Jr),
                                        DiffSids = xa_air_rt_diff_sids_loop(PreSids, PreVals, ThenEndVals, nil),
                                        ThenArgs = xa_air_rt_sids_ops(DiffSids, ThenEndVals, nil),
                                        FalseArgs = xa_air_rt_sids_ops(DiffSids, PreVals, nil),
                                        St2 = xa_air_rt_close_with_jump(JoinB, ThenArgs, St1_1),
                                        St3 = xa_air_rt_open_blk(ElseB, nil, nil, St2),
                                        St4 = xa_air_rt_close_with_jump(JoinB, FalseArgs, St3),
                                        Jpr = xa_air_rt_mk_blk_params(DiffSids, "jp_", xa_air_rt_st_stys(St4), St4, nil, PreVals),
                                        xa_air_rt_apply_k_unit(
                                            Krem,
                                            xa_air_rt_open_blk(
                                                JoinB,
                                                al_nth(0, Jpr),
                                                nil,
                                                xa_air_rt_st_set_svals(al_nth(2, Jpr), al_nth(1, Jpr))
                                            )
                                        )
                                end;
                            false ->
                                St0 = case al_truthy(ThenOpen) of
                                    true -> xa_air_rt_close_with_jump("__pending__", nil, St);
                                    false -> St
                                end,
                                St1_2 = xa_air_rt_open_blk(ElseB, nil, nil, xa_air_rt_st_set_svals(St0, PreVals)),
                                xa_air_rt_step(
                                    [stmt, ElseS],
                                    al_cons(['k-if-else', PreSids, PreVals, ThenOpen, ThenEndB, ThenEndVals], Krem),
                                    St1_2
                                )
                        end;
                        false -> case (Kt =:= 'k-if-else') of
                            true -> PreSids_1 = al_nth(1, K),
                            PreVals_1 = al_nth(2, K),
                            ThenOpen_1 = al_nth(3, K),
                            ThenEndB_1 = al_nth(4, K),
                            ThenEndVals_1 = al_nth(5, K),
                            ElseOpen = xa_air_rt_st_open_p(St),
                            ElseEndB = xa_air_rt_st_bname(St),
                            ElseEndVals = xa_air_rt_st_svals(St),
                            case ((not al_truthy(ThenOpen_1)) andalso (not al_truthy(ElseOpen))) of
                                true -> xa_air_rt_apply_k_unit(Krem, St);
                                false -> case (al_truthy(ThenOpen_1) andalso (not al_truthy(ElseOpen))) of
                                    true -> Jr_1 = xa_air_rt_fresh_blk("ifj_", St),
                                    JoinB_1 = al_car(Jr_1),
                                    St1_3 = al_cdr(Jr_1),
                                    Nfblks = xa_air_rt_patch_last_jump(xa_air_rt_st_fblks(St1_3), ThenEndB_1, JoinB_1, nil),
                                    St2_1 = xa_air_rt_st_set_blk(St1_3, nil, nil, nil, nil, nil, Nfblks),
                                    St3_1 = xa_air_rt_st_set_svals(St2_1, ThenEndVals_1),
                                    xa_air_rt_apply_k_unit(Krem, xa_air_rt_open_blk(JoinB_1, nil, nil, St3_1));
                                    false -> case ((not al_truthy(ThenOpen_1)) andalso al_truthy(ElseOpen)) of
                                        true -> Jr_2 = xa_air_rt_fresh_blk("ifj_", St),
                                        JoinB_2 = al_car(Jr_2),
                                        St1_4 = al_cdr(Jr_2),
                                        St2_2 = xa_air_rt_close_with_jump(JoinB_2, nil, St1_4),
                                        St3_2 = xa_air_rt_st_set_svals(St2_2, ElseEndVals),
                                        xa_air_rt_apply_k_unit(Krem, xa_air_rt_open_blk(JoinB_2, nil, nil, St3_2));
                                        false -> Jr_3 = xa_air_rt_fresh_blk("ifj_", St),
                                        JoinB_3 = al_car(Jr_3),
                                        St1_5 = al_cdr(Jr_3),
                                        DiffSids_1 = xa_air_rt_diff_sids_loop(PreSids_1, ThenEndVals_1, ElseEndVals, nil),
                                        ThenArgs_1 = xa_air_rt_sids_ops(DiffSids_1, ThenEndVals_1, nil),
                                        ElseArgs = xa_air_rt_sids_ops(DiffSids_1, ElseEndVals, nil),
                                        St2_3 = xa_air_rt_close_with_jump(JoinB_3, ElseArgs, St1_5),
                                        Nfblks_1 = xa_air_rt_patch_last_jump(xa_air_rt_st_fblks(St2_3), ThenEndB_1, JoinB_3, ThenArgs_1),
                                        St3_3 = xa_air_rt_st_set_blk(St2_3, nil, nil, nil, nil, nil, Nfblks_1),
                                        Jpr_1 = xa_air_rt_mk_blk_params(DiffSids_1, "jp_", xa_air_rt_st_stys(St3_3), St3_3, nil, ThenEndVals_1),
                                        xa_air_rt_apply_k_unit(
                                            Krem,
                                            xa_air_rt_open_blk(
                                                JoinB_3,
                                                al_nth(0, Jpr_1),
                                                nil,
                                                xa_air_rt_st_set_svals(al_nth(2, Jpr_1), al_nth(1, Jpr_1))
                                            )
                                        )
                                    end
                                end
                            end;
                            false -> case (Kt =:= 'k-cond-next') of
                                true -> MidB = al_nth(1, K),
                                RestE = al_nth(2, K),
                                Tb = al_nth(3, K),
                                Targs = al_nth(4, K),
                                Fb = al_nth(5, K),
                                Fargs = al_nth(6, K),
                                xa_air_rt_step_cond(RestE, Tb, Targs, Fb, Fargs, Krem, xa_air_rt_open_blk(MidB, nil, nil, St));
                                false -> case (Kt =:= 'k-if-enter') of
                                    true -> ThenS = al_nth(1, K),
                                    ElseS_1 = al_nth(2, K),
                                    HasElse_1 = al_nth(3, K),
                                    PreSids_2 = al_nth(4, K),
                                    PreVals_2 = al_nth(5, K),
                                    ThenB = al_nth(6, K),
                                    ElseB_1 = al_nth(7, K),
                                    xa_air_rt_step(
                                        [stmt, ThenS],
                                        al_cons(['k-if-then', ElseS_1, HasElse_1, PreSids_2, PreVals_2, ThenB, ElseB_1], Krem),
                                        xa_air_rt_open_blk(ThenB, nil, nil, St)
                                    );
                                    false -> case (Kt =:= 'k-if-expr-enter') of
                                        true -> ThenE = al_nth(1, K),
                                        ElseE = al_nth(2, K),
                                        PreSids_3 = al_nth(3, K),
                                        PreVals_3 = al_nth(4, K),
                                        ThenB_1 = al_nth(5, K),
                                        ElseB_2 = al_nth(6, K),
                                        xa_air_rt_step(
                                            [expr, ThenE],
                                            al_cons(['k-if-expr-then', ElseE, ElseB_2, PreSids_3, PreVals_3], Krem),
                                            xa_air_rt_open_blk(ThenB_1, nil, nil, St)
                                        );
                                        false -> case (Kt =:= 'k-while-enter') of
                                            true -> HdrB = al_nth(1, K),
                                            BodyB = al_nth(2, K),
                                            AfterB = al_nth(3, K),
                                            MutSids = al_nth(4, K),
                                            AfterParams = al_nth(5, K),
                                            AfterSvals = al_nth(6, K),
                                            SavedLoops = al_nth(7, K),
                                            Body = al_nth(8, K),
                                            HasBrk = al_nth(9, K),
                                            LoopRec = [HdrB, AfterB, MutSids],
                                            St2_4 = xa_air_rt_open_blk(BodyB, nil, nil, xa_air_rt_st_set_loops(St, al_cons(LoopRec, SavedLoops))),
                                            xa_air_rt_step(
                                                [stmt, al_cons(progn, Body)],
                                                al_cons(['k-while-body-end', HdrB, AfterB, MutSids, AfterParams, AfterSvals, SavedLoops, HasBrk], Krem),
                                                St2_4
                                            );
                                            false -> case (Kt =:= 'k-while-body-end') of
                                                true -> HdrB_1 = al_nth(1, K),
                                                AfterB_1 = al_nth(2, K),
                                                MutSids_1 = al_nth(3, K),
                                                AfterParams_1 = al_nth(4, K),
                                                AfterSvals_1 = al_nth(5, K),
                                                SavedLoops_1 = al_nth(6, K),
                                                HasBrk_1 = al_nth(7, K),
                                                St0_1 = xa_air_rt_st_set_loops(St, SavedLoops_1),
                                                St1_6 = case al_truthy(xa_air_rt_st_open_p(St0_1)) of
                                                    true ->
                                                        xa_air_rt_close_with_jump(
                                                            HdrB_1,
                                                            xa_air_rt_sids_ops(MutSids_1, xa_air_rt_st_svals(St0_1), nil),
                                                            St0_1
                                                        );
                                                    false -> St0_1
                                                end,
                                                case al_truthy(HasBrk_1) of
                                                    true ->
                                                        xa_air_rt_apply_k_unit(
                                                            Krem,
                                                            xa_air_rt_open_blk(AfterB_1, AfterParams_1, nil, xa_air_rt_st_set_svals(St1_6, AfterSvals_1))
                                                        );
                                                    false -> xa_air_rt_apply_k_unit(Krem, St1_6)
                                                end;
                                                false -> error("xa-air-rt: unexpected unit kont")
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

%% Resumes value-receiving continuations for argument evaluation, n-ary folds, short-circuit logic, set!, let, if, and while.
xa_air_rt_apply_k_val(ValPair, Kstk, St) ->
    K = al_car(Kstk),
    Krem = al_cdr(Kstk),
    Kt = al_car(K),
    Op = al_car(ValPair),
    Ty = al_cdr(ValPair),
    case (Kt =:= 'k-args') of
        true -> FnKind = al_nth(1, K),
        Extra = al_nth(2, K),
        RemExprs = al_nth(3, K),
        AccPairs = al_cons(ValPair, al_nth(4, K)),
        IsStmt = al_nth(5, K),
        case (is_list(RemExprs) andalso RemExprs =/= []) of
            true ->
                xa_air_rt_step(
                    [expr, al_car(RemExprs)],
                    al_cons(['k-args', FnKind, Extra, al_cdr(RemExprs), AccPairs, IsStmt], Krem),
                    St
                );
            false ->
                Vals = lists:reverse(AccPairs),
                case al_truthy(IsStmt) of
                    true -> xa_air_rt_apply_k_unit(Krem, xa_air_rt_finish_stmt_call(FnKind, Extra, Vals, St));
                    false ->
                        Res = xa_air_rt_finish_expr_call(FnKind, Extra, Vals, St),
                        xa_air_rt_apply_k_val(al_car(Res), Krem, al_cdr(Res))
                end
        end;
        false -> case (Kt =:= 'k-fold') of
            true -> AirOp = al_nth(1, K),
            OutTy = al_nth(2, K),
            RemExprs_1 = al_nth(3, K),
            PrevPair = al_nth(4, K),
            Res_1 = case (PrevPair =:= nil orelse PrevPair =:= []) of
                true -> al_cons(ValPair, St);
                false -> xa_air_rt_emit1("fl_", OutTy, AirOp, [al_car(PrevPair), Op], St)
            end,
            case (is_list(RemExprs_1) andalso RemExprs_1 =/= []) of
                true ->
                    xa_air_rt_step(
                        [expr, al_car(RemExprs_1)],
                        al_cons(['k-fold', AirOp, OutTy, al_cdr(RemExprs_1), al_car(Res_1)], Krem),
                        al_cdr(Res_1)
                    );
                false -> xa_air_rt_apply_k_val(al_car(Res_1), Krem, al_cdr(Res_1))
            end;
            false -> case (Kt =:= 'k-and-first') of
                true -> RemExprs_2 = al_nth(1, K),
                case (RemExprs_2 =:= nil orelse RemExprs_2 =:= []) of
                    true -> xa_air_rt_apply_k_val(ValPair, Krem, St);
                    false -> case (Ty =:= "b1") of
                        true -> Brt = xa_air_rt_fresh_blk("andt_", St),
                        Tb = al_car(Brt),
                        Brj = xa_air_rt_fresh_blk("andj_", al_cdr(Brt)),
                        Jb = al_car(Brj),
                        _Th1 = Brj,
                        _Th2 = al_cdr(_Th1),
                        _Th3 = xa_air_rt_close_blk(
                            xa_air_mk_term("br", [Op, ['blk-ref', Tb, nil], ['blk-ref', Jb, [Op]]], nil, nil),
                            _Th2
                        ),
                        _Th4 = xa_air_rt_open_blk(Tb, nil, nil, _Th3),
                        xa_air_rt_step(
                            [expr, al_car(RemExprs_2)],
                            al_cons(['k-logic-rest', 'and', al_cdr(RemExprs_2), Jb], Krem),
                            _Th4
                        );
                        false -> xa_air_rt_step(
                            [expr, al_car(RemExprs_2)],
                            al_cons(['k-fold', "l.and", Ty, al_cdr(RemExprs_2), ValPair], Krem),
                            St
                        )
                    end
                end;
                false -> case (Kt =:= 'k-or-first') of
                    true -> RemExprs_3 = al_nth(1, K),
                    case (RemExprs_3 =:= nil orelse RemExprs_3 =:= []) of
                        true -> xa_air_rt_apply_k_val(ValPair, Krem, St);
                        false -> case (Ty =:= "b1") of
                            true -> Brf = xa_air_rt_fresh_blk("orf_", St),
                            Fb = al_car(Brf),
                            Brj_1 = xa_air_rt_fresh_blk("orj_", al_cdr(Brf)),
                            Jb_1 = al_car(Brj_1),
                            _Th1_1 = Brj_1,
                            _Th2_1 = al_cdr(_Th1_1),
                            _Th3_1 = xa_air_rt_close_blk(
                                xa_air_mk_term("br", [Op, ['blk-ref', Jb_1, [Op]], ['blk-ref', Fb, nil]], nil, nil),
                                _Th2_1
                            ),
                            _Th4_1 = xa_air_rt_open_blk(Fb, nil, nil, _Th3_1),
                            xa_air_rt_step(
                                [expr, al_car(RemExprs_3)],
                                al_cons(['k-logic-rest', 'or', al_cdr(RemExprs_3), Jb_1], Krem),
                                _Th4_1
                            );
                            false -> xa_air_rt_step(
                                [expr, al_car(RemExprs_3)],
                                al_cons(['k-fold', "l.or", Ty, al_cdr(RemExprs_3), ValPair], Krem),
                                St
                            )
                        end
                    end;
                    false -> case (Kt =:= 'k-logic-rest') of
                        true -> Lkind = al_nth(1, K),
                        RemExprs_4 = al_nth(2, K),
                        Jb_2 = al_nth(3, K),
                        case (RemExprs_4 =:= nil orelse RemExprs_4 =:= []) of
                            true ->
                                Vr = xa_air_rt_fresh_val("lg_", St),
                                Vn = al_car(Vr),
                                _Th1_2 = xa_air_rt_close_with_jump(Jb_2, [Op], al_cdr(Vr)),
                                _Th2_2 = xa_air_rt_open_blk(Jb_2, [[Vn, "b1", nil]], nil, _Th1_2),
                                xa_air_rt_apply_k_val(al_cons([var, Vn], "b1"), Krem, _Th2_2);
                            false ->
                                Brn = xa_air_rt_fresh_blk("lgn_", St),
                                Nb = al_car(Brn),
                                St1 = al_cdr(Brn),
                                Tref = case (Lkind =:= 'and') of
                                    true -> ['blk-ref', Nb, nil];
                                    false -> ['blk-ref', Jb_2, [Op]]
                                end,
                                Fref = case (Lkind =:= 'and') of
                                    true -> ['blk-ref', Jb_2, [Op]];
                                    false -> ['blk-ref', Nb, nil]
                                end,
                                _Th1_3 = St1,
                                _Th2_3 = xa_air_rt_close_blk(xa_air_mk_term("br", [Op, Tref, Fref], nil, nil), _Th1_3),
                                _Th3_2 = xa_air_rt_open_blk(Nb, nil, nil, _Th2_3),
                                xa_air_rt_step(
                                    [expr, al_car(RemExprs_4)],
                                    al_cons(['k-logic-rest', Lkind, al_cdr(RemExprs_4), Jb_2], Krem),
                                    _Th3_2
                                )
                        end;
                        false -> case (Kt =:= 'k-set') of
                            true -> Nm = al_nth(1, K),
                            H = xa_sb_get(Nm, xa_air_rt_st_env(St)),
                            Sid = case (H =:= nil orelse H =:= []) of
                                true -> error(("xa-air-rt: set! unbound " ++ Nm));
                                false -> al_cdr(H)
                            end,
                            St1_1 = xa_air_rt_st_set_svals(St, xa_sb_put(Sid, Op, xa_air_rt_st_svals(St))),
                            xa_air_rt_apply_k_unit(Krem, St1_1);
                            false -> case (Kt =:= 'k-let-step') of
                                true -> IsSeq = al_nth(1, K),
                                RemBs = al_nth(2, K),
                                DoneBs = al_cons([al_nth(7, K), al_nth(8, K), Op], al_nth(3, K)),
                                Body = al_nth(4, K),
                                SavedEnv = al_nth(5, K),
                                SavedAsids = al_nth(6, K),
                                St1_2 = case al_truthy(IsSeq) of
                                    true -> xa_air_rt_bind_slot(al_nth(7, K), al_nth(8, K), Op, St);
                                    false -> St
                                end,
                                case (is_list(RemBs) andalso RemBs =/= []) of
                                    true ->
                                        Nb_1 = al_car(RemBs),
                                        Nnm = xa_air_ident_str(al_nth(0, Nb_1)),
                                        Nty = xa_air_rt_parse_ty(al_nth(1, Nb_1)),
                                        xa_air_rt_step(
                                            [expr, al_nth(2, Nb_1)],
                                            al_cons(['k-let-step', IsSeq, al_cdr(RemBs), DoneBs, Body, SavedEnv, SavedAsids, Nnm, Nty], Krem),
                                            St1_2
                                        );
                                    false ->
                                        St2 = case al_truthy(IsSeq) of
                                            true -> St1_2;
                                            false -> xa_air_rt_bind_list_slots(lists:reverse(DoneBs), St1_2)
                                        end,
                                        xa_air_rt_step(
                                            [stmt, al_cons(progn, Body)],
                                            al_cons(['k-let-end', SavedEnv, SavedAsids], Krem),
                                            St2
                                        )
                                end;
                                false -> case (Kt =:= 'k-br-cond') of
                                    true -> Tb_1 = al_nth(1, K),
                                    Targs = al_nth(2, K),
                                    Fb_1 = al_nth(3, K),
                                    Fargs = al_nth(4, K),
                                    xa_air_rt_apply_k_unit(
                                        Krem,
                                        xa_air_rt_close_blk(
                                            xa_air_mk_term("br", [Op, ['blk-ref', Tb_1, Targs], ['blk-ref', Fb_1, Fargs]], nil, nil),
                                            St
                                        )
                                    );
                                    false -> case (Kt =:= 'k-if-expr-then') of
                                        true -> ElseE = al_nth(1, K),
                                        ElseB = al_nth(2, K),
                                        PreSids = al_nth(3, K),
                                        PreVals = al_nth(4, K),
                                        ThenEndB = xa_air_rt_st_bname(St),
                                        ThenEndVals = xa_air_rt_st_svals(St),
                                        St0 = xa_air_rt_close_with_jump("__pending__", nil, St),
                                        St1_3 = xa_air_rt_open_blk(ElseB, nil, nil, xa_air_rt_st_set_svals(St0, PreVals)),
                                        xa_air_rt_step(
                                            [expr, ElseE],
                                            al_cons(['k-if-expr-else', PreSids, PreVals, ThenEndB, ThenEndVals, ValPair], Krem),
                                            St1_3
                                        );
                                        false -> case (Kt =:= 'k-if-expr-else') of
                                            true -> PreSids_1 = al_nth(1, K),
                                            PreVals_1 = al_nth(2, K),
                                            ThenEndB_1 = al_nth(3, K),
                                            ThenEndVals_1 = al_nth(4, K),
                                            ThenPair = al_nth(5, K),
                                            ThenOp = al_car(ThenPair),
                                            Rty = al_cdr(ThenPair),
                                            Jr = xa_air_rt_fresh_blk("iej_", St),
                                            JoinB = al_car(Jr),
                                            St1_4 = al_cdr(Jr),
                                            DiffSids = xa_air_rt_diff_sids_loop(PreSids_1, ThenEndVals_1, xa_air_rt_st_svals(St1_4), nil),
                                            ThenArgs = al_cons(ThenOp, xa_air_rt_sids_ops(DiffSids, ThenEndVals_1, nil)),
                                            ElseArgs = al_cons(Op, xa_air_rt_sids_ops(DiffSids, xa_air_rt_st_svals(St1_4), nil)),
                                            St2_1 = xa_air_rt_close_with_jump(JoinB, ElseArgs, St1_4),
                                            Nfblks = xa_air_rt_patch_last_jump(xa_air_rt_st_fblks(St2_1), ThenEndB_1, JoinB, ThenArgs),
                                            St3 = xa_air_rt_st_set_blk(St2_1, nil, nil, nil, nil, nil, Nfblks),
                                            Vr_1 = xa_air_rt_fresh_val("ie_", St3),
                                            Rvn = al_car(Vr_1),
                                            Jpr = xa_air_rt_mk_blk_params(
                                                DiffSids,
                                                "jep_",
                                                xa_air_rt_st_stys(al_cdr(Vr_1)),
                                                al_cdr(Vr_1),
                                                nil,
                                                ThenEndVals_1
                                            ),
                                            Jparams = al_cons([Rvn, Rty, nil], al_nth(0, Jpr)),
                                            St4 = xa_air_rt_open_blk(JoinB, Jparams, nil, xa_air_rt_st_set_svals(al_nth(2, Jpr), al_nth(1, Jpr))),
                                            xa_air_rt_apply_k_val(al_cons([var, Rvn], Rty), Krem, St4);
                                            false -> error("xa-air-rt: unexpected val kont")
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

%% Commits a batch of evaluated (name ty operand) bindings into the lexical environment (parallel let / let-mv).
xa_air_rt_bind_list_slots(Items, St) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> St;
        false ->
            It = al_car(Items),
            xa_air_rt_bind_list_slots(
                al_cdr(Items),
                xa_air_rt_bind_slot(al_nth(0, It), al_nth(1, It), al_nth(2, It), St)
            )
    end.

%% Evaluates an argument expression list left-to-right in CPS before finalizing a statement or expression call.
xa_air_rt_eval_args(Kind, Extra, Exprs, IsStmt, Kstk, St) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true ->
            case al_truthy(IsStmt) of
                true -> xa_air_rt_apply_k_unit(Kstk, xa_air_rt_finish_stmt_call(Kind, Extra, nil, St));
                false ->
                    Res = xa_air_rt_finish_expr_call(Kind, Extra, nil, St),
                    xa_air_rt_apply_k_val(al_car(Res), Kstk, al_cdr(Res))
            end;
        false ->
            xa_air_rt_step(
                [expr, al_car(Exprs)],
                al_cons(['k-args', Kind, Extra, al_cdr(Exprs), nil, IsStmt], Kstk),
                St
            )
    end.

%% Lowers one value-producing Alien-S v2 expression (literals, vars, TC/heap regs, ALU, loads, calls, if-expr) via CPS.
xa_air_rt_step_expr(Form, Kstk, St) ->
    case is_float(Form) of
        true -> xa_air_rt_apply_k_val(al_cons(['imm-f', al_str(Form)], "f64"), Kstk, St);
        false -> case is_number(Form) of
            true -> xa_air_rt_apply_k_val(al_cons(['imm-i', Form], "i64"), Kstk, St);
            false -> case is_atom(Form) of
                true -> Nm = symbol_to_string(Form),
                Res = xa_air_rt_eval_var(Nm, St),
                xa_air_rt_apply_k_val(Res, Kstk, St);
                false -> case is_list(Form) of
                    true -> Res_1 = xa_air_rt_emit1("cs_", "val", "h.const", [['imm-str', Form]], St),
                    xa_air_rt_apply_k_val(al_car(Res_1), Kstk, al_cdr(Res_1));
                    false -> case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form)))) of
                        true -> error("xa-air-rt: invalid expr");
                        false -> Hd = xa_air_rt_kw_str(al_car(Form)),
                        case (Hd =:= "nil") of
                            true -> Res_2 = xa_air_rt_emit1("cn_", "val", "h.const", [['imm-nil']], St),
                            xa_air_rt_apply_k_val(al_car(Res_2), Kstk, al_cdr(Res_2));
                            false -> case (Hd =:= "true") of
                                true -> Res_3 = xa_air_rt_emit1("ct_", "val", "h.const", [['imm-t']], St),
                                xa_air_rt_apply_k_val(al_car(Res_3), Kstk, al_cdr(Res_3));
                                false -> case (Hd =:= "f") of
                                    true -> Fr = xa_air_parse_operand_f(al_nth(1, Form)),
                                    case al_truthy(xa_air_err_p(Fr)) of
                                        true -> error(al_cdr(Fr));
                                        false -> xa_air_rt_apply_k_val(al_cons(al_cdr(Fr), "f64"), Kstk, St)
                                    end;
                                    false -> case (Hd =:= "arch-id") of
                                        true -> Aid = case al_truthy(xa_air_rt_in_list_p("aarch64", xa_air_rt_target_chain(xa_air_rt_st_target(St)))) of
                                            true -> 1;
                                            false -> 0
                                        end,
                                        xa_air_rt_apply_k_val(al_cons(['imm-i', Aid], "i64"), Kstk, St);
                                        false -> case (Hd =:= "alloca") of
                                            true -> Sz = al_nth(1, Form),
                                            case (is_number(Sz) andalso (not is_float(Sz))) of
                                                true -> xa_air_rt_eval_args(alloca, nil, [Sz], nil, Kstk, St);
                                                false -> error("xa-air-rt: alloca size must be integer constant")
                                            end;
                                            false -> case (Hd =:= "sym") of
                                                true -> Sn = xa_air_rt_lbl_str(al_nth(1, Form)),
                                                Res_4 = xa_air_rt_emit1("cs_", "val", "h.const", [['imm-sym', Sn]], St),
                                                xa_air_rt_apply_k_val(al_car(Res_4), Kstk, al_cdr(Res_4));
                                                false -> case (Hd =:= "data") of
                                                    true -> Dn = xa_air_rt_lbl_str(al_nth(1, Form)),
                                                    Res_5 = xa_air_rt_emit1("cd_", "val", "h.const", [['imm-data', Dn]], St),
                                                    xa_air_rt_apply_k_val(al_car(Res_5), Kstk, al_cdr(Res_5));
                                                    false -> case (Hd =:= "hp-get") of
                                                        true -> Res_6 = xa_air_rt_emit1("hp_", "i64", "l.hp.get", nil, St),
                                                        xa_air_rt_apply_k_val(al_car(Res_6), Kstk, al_cdr(Res_6));
                                                        false -> case (Hd =:= "hl-get") of
                                                            true -> Res_7 = xa_air_rt_emit1("hl_", "i64", "l.hl.get", nil, St),
                                                            xa_air_rt_apply_k_val(al_car(Res_7), Kstk, al_cdr(Res_7));
                                                            false -> case (Hd =:= "fp-get") of
                                                                true -> Res_8 = xa_air_rt_emit1("fp_", "i64", "l.fp.get", nil, St),
                                                                xa_air_rt_apply_k_val(al_car(Res_8), Kstk, al_cdr(Res_8));
                                                                false -> case (Hd =:= "cycles") of
                                                                    true -> Res_9 = xa_air_rt_emit1("cy_", "i64", "l.cycles", nil, St),
                                                                    xa_air_rt_apply_k_val(al_car(Res_9), Kstk, al_cdr(Res_9));
                                                                    false -> case (Hd =:= "clo-self") of
                                                                        true -> Res_10 = xa_air_rt_emit1("cs_", "val", "l.clo.self", nil, St),
                                                                        xa_air_rt_apply_k_val(al_car(Res_10), Kstk, al_cdr(Res_10));
                                                                        false -> case (Hd =:= "sym-addr") of
                                                                            true -> Lbl = xa_air_rt_lbl_str(al_nth(1, Form)),
                                                                            Res_11 = xa_air_rt_emit1("sa_", "i64", "l.sym.addr", [['imm-sym', Lbl]], St),
                                                                            xa_air_rt_apply_k_val(al_car(Res_11), Kstk, al_cdr(Res_11));
                                                                            false -> case (Hd =:= "tc-load") of
                                                                                true -> Sname = xa_air_rt_kw_str(al_nth(1, Form)),
                                                                                Sty = xa_air_rt_tc_slot_ty(Sname),
                                                                                Res_12 = xa_air_rt_emit1("tc_", Sty, "l.tc.load", [['imm-type', Sty], ['imm-sym', Sname]], St),
                                                                                xa_air_rt_apply_k_val(al_car(Res_12), Kstk, al_cdr(Res_12));
                                                                                false -> case ((Hd =:= "val->i64") orelse
                                                                                    (Hd =:= "i64->val") orelse
                                                                                    (Hd =:= "ptr->i64") orelse
                                                                                    (Hd =:= "i64->ptr") orelse
                                                                                    (Hd =:= "fix-word") orelse
                                                                                    (Hd =:= "neg") orelse
                                                                                    (Hd =:= "not") orelse
                                                                                    (Hd =:= "fsqrt") orelse
                                                                                    (Hd =:= "i64->f64") orelse
                                                                                    (Hd =:= "f64->i64") orelse
                                                                                    (Hd =:= "f32->f64") orelse
                                                                                    (Hd =:= "f64->f32") orelse
                                                                                    (Hd =:= "popcnt") orelse
                                                                                    (Hd =:= "clz") orelse
                                                                                    (Hd =:= "ctz") orelse
                                                                                    (Hd =:= "bswap32") orelse
                                                                                    (Hd =:= "bswap64")) of
                                                                                    true -> xa_air_rt_eval_args(unop, Hd, [al_nth(1, Form)], nil, Kstk, St);
                                                                                    false -> case (Hd =:= "f64->bits") of
                                                                                        true -> xa_air_rt_eval_args('ty-unop', al_cons("l.bitcast", "i64"), [al_nth(1, Form)], nil, Kstk, St);
                                                                                        false -> case (Hd =:= "bits->f64") of
                                                                                            true -> xa_air_rt_eval_args('ty-unop', al_cons("l.bitcast", "f64"), [al_nth(1, Form)], nil, Kstk, St);
                                                                                            false -> case (Hd =:= "f32->bits") of
                                                                                                true -> xa_air_rt_eval_args('ty-unop', al_cons("l.bitcast", "i32"), [al_nth(1, Form)], nil, Kstk, St);
                                                                                                false -> case (Hd =:= "bits->f32") of
                                                                                                    true -> xa_air_rt_eval_args('ty-unop', al_cons("l.bitcast", "f32"), [al_nth(1, Form)], nil, Kstk, St);
                                                                                                    false -> case ((Hd =:= "zext") orelse (Hd =:= "sext") orelse (Hd =:= "trunc")) of
                                                                                                        true -> Mty = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                        Aop = ("l." ++ Hd),
                                                                                                        xa_air_rt_eval_args('ty-unop', al_cons(Aop, Mty), [al_nth(2, Form)], nil, Kstk, St);
                                                                                                        false -> case ((Hd =:= "-") andalso (xa_list_len(Form) =:= 2)) of
                                                                                                            true -> xa_air_rt_eval_args(unop, "neg", [al_nth(1, Form)], nil, Kstk, St);
                                                                                                            false -> case (Hd =:= "and") of
                                                                                                                true -> case al_null(al_cdr(Form)) of
                                                                                                                    true ->
                                                                                                                        Res_13 = xa_air_rt_emit1("tr_", "b1", "l.eq", [['imm-i', 0], ['imm-i', 0]], St),
                                                                                                                        xa_air_rt_apply_k_val(al_car(Res_13), Kstk, al_cdr(Res_13));
                                                                                                                    false -> xa_air_rt_step([expr, al_nth(1, Form)], al_cons(['k-and-first', al_cdr(al_cdr(Form))], Kstk), St)
                                                                                                                end;
                                                                                                                false -> case (Hd =:= "or") of
                                                                                                                    true -> case al_null(al_cdr(Form)) of
                                                                                                                        true ->
                                                                                                                            Res_14 = xa_air_rt_emit1("fl_", "b1", "l.eq", [['imm-i', 0], ['imm-i', 1]], St),
                                                                                                                            xa_air_rt_apply_k_val(al_car(Res_14), Kstk, al_cdr(Res_14));
                                                                                                                        false -> xa_air_rt_step([expr, al_nth(1, Form)], al_cons(['k-or-first', al_cdr(al_cdr(Form))], Kstk), St)
                                                                                                                    end;
                                                                                                                    false -> case (not al_null(xa_air_rt_bin_alu_op(Hd))) of
                                                                                                                        true -> Aop_1 = xa_air_rt_bin_alu_op(Hd),
                                                                                                                        case (xa_list_len(Form) > 3) of
                                                                                                                            true ->
                                                                                                                                xa_air_rt_step(
                                                                                                                                    [expr, al_nth(1, Form)],
                                                                                                                                    al_cons(['k-fold', Aop_1, "i64", al_cdr(al_cdr(Form)), nil], Kstk),
                                                                                                                                    St
                                                                                                                                );
                                                                                                                            false -> xa_air_rt_eval_args(binop, [Aop_1, "i64"], [al_nth(1, Form), al_nth(2, Form)], nil, Kstk, St)
                                                                                                                        end;
                                                                                                                        false -> case (not al_null(xa_air_rt_fbin_op(Hd))) of
                                                                                                                            true -> Fpair = xa_air_rt_fbin_op(Hd),
                                                                                                                            case (xa_list_len(Form) > 3) of
                                                                                                                                true ->
                                                                                                                                    xa_air_rt_step(
                                                                                                                                        [expr, al_nth(1, Form)],
                                                                                                                                        al_cons(['k-fold', al_nth(0, Fpair), al_nth(1, Fpair), al_cdr(al_cdr(Form)), nil], Kstk),
                                                                                                                                        St
                                                                                                                                    );
                                                                                                                                false -> xa_air_rt_eval_args(binop, Fpair, [al_nth(1, Form), al_nth(2, Form)], nil, Kstk, St)
                                                                                                                            end;
                                                                                                                            false -> case (not al_null(xa_air_rt_cmp_op(Hd))) of
                                                                                                                                true -> xa_air_rt_eval_args(
                                                                                                                                    binop,
                                                                                                                                    [xa_air_rt_cmp_op(Hd), "b1"],
                                                                                                                                    [al_nth(1, Form), al_nth(2, Form)],
                                                                                                                                    nil,
                                                                                                                                    Kstk,
                                                                                                                                    St
                                                                                                                                );
                                                                                                                                false -> case (not al_null(xa_air_rt_fcmp_op(Hd))) of
                                                                                                                                    true -> xa_air_rt_eval_args(fcmp, xa_air_rt_fcmp_op(Hd), [al_nth(1, Form), al_nth(2, Form)], nil, Kstk, St);
                                                                                                                                    false -> case (Hd =:= "rotr32") of
                                                                                                                                        true -> xa_air_rt_eval_args(rotr32, nil, [al_nth(1, Form), al_nth(2, Form)], nil, Kstk, St);
                                                                                                                                        false -> case (Hd =:= "mulh") of
                                                                                                                                            true -> xa_air_rt_eval_args(binop, ["l.mulh", "i64"], [al_nth(1, Form), al_nth(2, Form)], nil, Kstk, St);
                                                                                                                                            false -> case (Hd =:= "umulh") of
                                                                                                                                                true -> xa_air_rt_eval_args(binop, ["l.umulh", "i64"], [al_nth(1, Form), al_nth(2, Form)], nil, Kstk, St);
                                                                                                                                                false -> case (Hd =:= "ptr+") of
                                                                                                                                                    true -> xa_air_rt_eval_args('ptr+', nil, [al_nth(1, Form), al_nth(2, Form)], nil, Kstk, St);
                                                                                                                                                    false -> case (Hd =:= "select") of
                                                                                                                                                        true -> case ((xa_list_len(Form) =:= 4) andalso
                                                                                                                                                            al_truthy(xa_air_rt_b1_expr_p(al_nth(1, Form))) andalso
                                                                                                                                                            al_truthy(xa_air_rt_int_lit_p(al_nth(2, Form))) andalso
                                                                                                                                                            al_truthy(xa_air_rt_int_lit_p(al_nth(3, Form))) andalso
                                                                                                                                                            (al_nth(2, Form) == 1) andalso
                                                                                                                                                            (al_nth(3, Form) == 0)) of
                                                                                                                                                            true -> xa_air_rt_eval_args('ty-unop', al_cons("l.zext", "i64"), [al_nth(1, Form)], nil, Kstk, St);
                                                                                                                                                            false -> xa_air_rt_eval_args(select, nil, [al_nth(1, Form), al_nth(2, Form), al_nth(3, Form)], nil, Kstk, St)
                                                                                                                                                        end;
                                                                                                                                                        false -> case (Hd =:= "fma") of
                                                                                                                                                            true -> xa_air_rt_eval_args(fma, "f64", [al_nth(1, Form), al_nth(2, Form), al_nth(3, Form)], nil, Kstk, St);
                                                                                                                                                            false -> case (Hd =:= "f32-fma") of
                                                                                                                                                                true -> xa_air_rt_eval_args(fma, "f32", [al_nth(1, Form), al_nth(2, Form), al_nth(3, Form)], nil, Kstk, St);
                                                                                                                                                                false -> case (Hd =:= "if") of
                                                                                                                                                                    true -> Ce = al_nth(1, Form),
                                                                                                                                                                    Te = al_nth(2, Form),
                                                                                                                                                                    Ee = al_nth(3, Form),
                                                                                                                                                                    case (al_truthy(xa_air_rt_int_lit_p(Te)) andalso
                                                                                                                                                                        al_truthy(xa_air_rt_int_lit_p(Ee)) andalso
                                                                                                                                                                        (Te == 1) andalso
                                                                                                                                                                        (Ee == 0) andalso
                                                                                                                                                                        (is_list(Ce) andalso Ce =/= []) andalso
                                                                                                                                                                        al_truthy(xa_air_proper_list_p(Ce)) andalso
                                                                                                                                                                        ((not al_null(xa_air_rt_cmp_op(xa_air_rt_kw_str(al_car(Ce))))) orelse
                                                                                                                                                                            (not al_null(xa_air_rt_fcmp_op(xa_air_rt_kw_str(al_car(Ce))))))) of
                                                                                                                                                                        true -> xa_air_rt_eval_args('ty-unop', al_cons("l.zext", "i64"), [Ce], nil, Kstk, St);
                                                                                                                                                                        false ->
                                                                                                                                                                            PreSids = xa_air_rt_st_asids(St),
                                                                                                                                                                            PreVals = xa_air_rt_st_svals(St),
                                                                                                                                                                            Brt = xa_air_rt_fresh_blk("iet_", St),
                                                                                                                                                                            ThenB = al_car(Brt),
                                                                                                                                                                            Bre = xa_air_rt_fresh_blk("iee_", al_cdr(Brt)),
                                                                                                                                                                            ElseB = al_car(Bre),
                                                                                                                                                                            xa_air_rt_step_cond(
                                                                                                                                                                                Ce,
                                                                                                                                                                                ThenB,
                                                                                                                                                                                nil,
                                                                                                                                                                                ElseB,
                                                                                                                                                                                nil,
                                                                                                                                                                                al_cons(['k-if-expr-enter', Te, Ee, PreSids, PreVals, ThenB, ElseB], Kstk),
                                                                                                                                                                                al_cdr(Bre)
                                                                                                                                                                            )
                                                                                                                                                                    end;
                                                                                                                                                                    false -> case (Hd =:= "xa-s-byte-at") of
                                                                                                                                                                        true -> xa_air_rt_eval_args(
                                                                                                                                                                            's-byte-at',
                                                                                                                                                                            xa_air_rt_kw_str(al_nth(1, Form)),
                                                                                                                                                                            al_cdr(al_cdr(Form)),
                                                                                                                                                                            nil,
                                                                                                                                                                            Kstk,
                                                                                                                                                                            St
                                                                                                                                                                        );
                                                                                                                                                                        false -> case (Hd =:= "xa-s-load-u64") of
                                                                                                                                                                            true -> xa_air_rt_eval_args(
                                                                                                                                                                                's-load-u64',
                                                                                                                                                                                xa_air_rt_kw_str(al_nth(1, Form)),
                                                                                                                                                                                al_cdr(al_cdr(Form)),
                                                                                                                                                                                nil,
                                                                                                                                                                                Kstk,
                                                                                                                                                                                St
                                                                                                                                                                            );
                                                                                                                                                                            false -> case (Hd =:= "load") of
                                                                                                                                                                                true -> Mty_1 = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                                                                                                Fm = xa_air_rt_fold_mem(Mty_1, al_nth(2, Form), al_nth(3, Form)),
                                                                                                                                                                                case (al_car(Fm) =:= loadx) of
                                                                                                                                                                                    true ->
                                                                                                                                                                                        xa_air_rt_eval_args(
                                                                                                                                                                                            loadx,
                                                                                                                                                                                            [Mty_1, al_nth(3, Fm), al_nth(4, Fm)],
                                                                                                                                                                                            [al_nth(1, Fm), al_nth(2, Fm)],
                                                                                                                                                                                            nil,
                                                                                                                                                                                            Kstk,
                                                                                                                                                                                            St
                                                                                                                                                                                        );
                                                                                                                                                                                    false -> xa_air_rt_eval_args(load, Mty_1, [al_nth(1, Fm), al_nth(2, Fm)], nil, Kstk, St)
                                                                                                                                                                                end;
                                                                                                                                                                                false -> case (Hd =:= "load-acq") of
                                                                                                                                                                                    true -> Mty_2 = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                                                                                                    xa_air_rt_eval_args('load-acq', Mty_2, [al_nth(2, Form), al_nth(3, Form)], nil, Kstk, St);
                                                                                                                                                                                    false -> case (Hd =:= "load-vol") of
                                                                                                                                                                                        true -> Mty_3 = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                                                                                                        xa_air_rt_eval_args('load-vol', Mty_3, [al_nth(2, Form), al_nth(3, Form)], nil, Kstk, St);
                                                                                                                                                                                        false -> case (Hd =:= "xadd") of
                                                                                                                                                                                            true -> Mty_4 = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                                                                                                            xa_air_rt_eval_args(xadd, Mty_4, [al_nth(2, Form), al_nth(3, Form), al_nth(4, Form)], nil, Kstk, St);
                                                                                                                                                                                            false -> case (Hd =:= "xchg") of
                                                                                                                                                                                                true -> Mty_5 = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                                                                                                                xa_air_rt_eval_args(xchg, Mty_5, [al_nth(2, Form), al_nth(3, Form), al_nth(4, Form)], nil, Kstk, St);
                                                                                                                                                                                                false -> case (Hd =:= "loadx") of
                                                                                                                                                                                                    true -> Mty_6 = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                                                                                                                    Sc = al_nth(4, Form),
                                                                                                                                                                                                    Disp = al_nth(5, Form),
                                                                                                                                                                                                    xa_air_rt_eval_args(loadx, [Mty_6, Sc, Disp], [al_nth(2, Form), al_nth(3, Form)], nil, Kstk, St);
                                                                                                                                                                                                    false -> case (Hd =:= "call") of
                                                                                                                                                                                                        true -> xa_air_rt_eval_args(
                                                                                                                                                                                                            'call-expr',
                                                                                                                                                                                                            xa_air_rt_lbl_str(al_nth(1, Form)),
                                                                                                                                                                                                            al_cdr(al_cdr(Form)),
                                                                                                                                                                                                            nil,
                                                                                                                                                                                                            Kstk,
                                                                                                                                                                                                            St
                                                                                                                                                                                                        );
                                                                                                                                                                                                        false -> case (Hd =:= "call-clo") of
                                                                                                                                                                                                            true -> xa_air_rt_eval_args('call-clo-expr', nil, al_cdr(Form), nil, Kstk, St);
                                                                                                                                                                                                            false -> case (Hd =:= "call-rt") of
                                                                                                                                                                                                                true -> xa_air_rt_eval_args(
                                                                                                                                                                                                                    'call-rt-expr',
                                                                                                                                                                                                                    xa_air_rt_lbl_str(al_nth(1, Form)),
                                                                                                                                                                                                                    al_cdr(al_cdr(Form)),
                                                                                                                                                                                                                    nil,
                                                                                                                                                                                                                    Kstk,
                                                                                                                                                                                                                    St
                                                                                                                                                                                                                );
                                                                                                                                                                                                                false -> case (Hd =:= "call-ext") of
                                                                                                                                                                                                                    true -> xa_air_rt_eval_args(
                                                                                                                                                                                                                        'call-ext-expr',
                                                                                                                                                                                                                        [xa_air_rt_lbl_str(al_nth(1, Form)), al_nth(2, Form), "i64"],
                                                                                                                                                                                                                        al_cdr(al_cdr(al_cdr(Form))),
                                                                                                                                                                                                                        nil,
                                                                                                                                                                                                                        Kstk,
                                                                                                                                                                                                                        St
                                                                                                                                                                                                                    );
                                                                                                                                                                                                                    false -> case (Hd =:= "call-ext-raw") of
                                                                                                                                                                                                                        true -> xa_air_rt_eval_args(
                                                                                                                                                                                                                            'call-ext-raw-expr',
                                                                                                                                                                                                                            [xa_air_rt_lbl_str(al_nth(1, Form)), al_nth(2, Form), "i64"],
                                                                                                                                                                                                                            al_cdr(al_cdr(al_cdr(Form))),
                                                                                                                                                                                                                            nil,
                                                                                                                                                                                                                            Kstk,
                                                                                                                                                                                                                            St
                                                                                                                                                                                                                        );
                                                                                                                                                                                                                        false -> case (Hd =:= "call-ext-ty") of
                                                                                                                                                                                                                            true -> xa_air_rt_eval_args(
                                                                                                                                                                                                                                'call-ext-expr',
                                                                                                                                                                                                                                [xa_air_rt_lbl_str(al_nth(2, Form)), al_nth(3, Form), xa_air_rt_parse_ty(al_nth(1, Form))],
                                                                                                                                                                                                                                al_cdr(al_cdr(al_cdr(al_cdr(Form)))),
                                                                                                                                                                                                                                nil,
                                                                                                                                                                                                                                Kstk,
                                                                                                                                                                                                                                St
                                                                                                                                                                                                                            );
                                                                                                                                                                                                                            false -> case (Hd =:= "call-ext-raw-ty") of
                                                                                                                                                                                                                                true -> xa_air_rt_eval_args(
                                                                                                                                                                                                                                    'call-ext-raw-expr',
                                                                                                                                                                                                                                    [xa_air_rt_lbl_str(al_nth(2, Form)), al_nth(3, Form), xa_air_rt_parse_ty(al_nth(1, Form))],
                                                                                                                                                                                                                                    al_cdr(al_cdr(al_cdr(al_cdr(Form)))),
                                                                                                                                                                                                                                    nil,
                                                                                                                                                                                                                                    Kstk,
                                                                                                                                                                                                                                    St
                                                                                                                                                                                                                                );
                                                                                                                                                                                                                                false -> case (Hd =:= "sys") of
                                                                                                                                                                                                                                    true -> xa_air_rt_eval_args(
                                                                                                                                                                                                                                        'sys-expr',
                                                                                                                                                                                                                                        xa_air_rt_lbl_str(al_nth(1, Form)),
                                                                                                                                                                                                                                        al_cdr(al_cdr(Form)),
                                                                                                                                                                                                                                        nil,
                                                                                                                                                                                                                                        Kstk,
                                                                                                                                                                                                                                        St
                                                                                                                                                                                                                                    );
                                                                                                                                                                                                                                    false -> case (Hd =:= "vload") of
                                                                                                                                                                                                                                        true -> xa_air_rt_eval_args(
                                                                                                                                                                                                                                            vload,
                                                                                                                                                                                                                                            xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                                                                                                                                                            [al_nth(2, Form), al_nth(3, Form)],
                                                                                                                                                                                                                                            nil,
                                                                                                                                                                                                                                            Kstk,
                                                                                                                                                                                                                                            St
                                                                                                                                                                                                                                        );
                                                                                                                                                                                                                                        false -> case ((Hd =:= "vadd") orelse (Hd =:= "vmul") orelse (Hd =:= "veq") orelse (Hd =:= "vor")) of
                                                                                                                                                                                                                                            true -> xa_air_rt_eval_args(
                                                                                                                                                                                                                                                vbin,
                                                                                                                                                                                                                                                case (Hd =:= "vadd") of
                                                                                                                                                                                                                                                    true -> "v.add";
                                                                                                                                                                                                                                                    false -> case (Hd =:= "vmul") of
                                                                                                                                                                                                                                                        true -> "v.mul";
                                                                                                                                                                                                                                                        false -> case (Hd =:= "vor") of
                                                                                                                                                                                                                                                            true -> "v.or";
                                                                                                                                                                                                                                                            false -> "v.cmpeq"
                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                [al_nth(1, Form), al_nth(2, Form)],
                                                                                                                                                                                                                                                nil,
                                                                                                                                                                                                                                                Kstk,
                                                                                                                                                                                                                                                St
                                                                                                                                                                                                                                            );
                                                                                                                                                                                                                                            false -> case (Hd =:= "vfma") of
                                                                                                                                                                                                                                                true -> xa_air_rt_eval_args(vfma, nil, [al_nth(1, Form), al_nth(2, Form), al_nth(3, Form)], nil, Kstk, St);
                                                                                                                                                                                                                                                false -> case (Hd =:= "vbcast") of
                                                                                                                                                                                                                                                    true -> xa_air_rt_eval_args(vbcast, xa_air_rt_parse_ty(al_nth(1, Form)), [al_nth(2, Form)], nil, Kstk, St);
                                                                                                                                                                                                                                                    false -> case (Hd =:= "vzero") of
                                                                                                                                                                                                                                                        true -> Vty = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                                                                                                                                                                        Chk = case al_truthy(xa_air_v_vec_type_p(Vty)) of
                                                                                                                                                                                                                                                            true -> true;
                                                                                                                                                                                                                                                            false -> error("xa-air-rt: vzero expects (vec ELEM LANES)")
                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                        Z = case al_truthy(xa_air_v_float_type_p(al_nth(1, Vty))) of
                                                                                                                                                                                                                                                            true -> ['imm-f', "0.0"];
                                                                                                                                                                                                                                                            false -> ['imm-i', 0]
                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                        Res_15 = xa_air_rt_emit1("vz_", Vty, "v.broadcast", [['imm-type', Vty], Z], St),
                                                                                                                                                                                                                                                        xa_air_rt_apply_k_val(al_car(Res_15), Kstk, al_cdr(Res_15));
                                                                                                                                                                                                                                                        false -> case (Hd =:= "vmask") of
                                                                                                                                                                                                                                                            true -> xa_air_rt_eval_args(vmask, nil, [al_nth(1, Form)], nil, Kstk, St);
                                                                                                                                                                                                                                                            false -> case (Hd =:= "vred") of
                                                                                                                                                                                                                                                                true -> Rop = case is_atom(al_nth(1, Form)) of
                                                                                                                                                                                                                                                                    true -> symbol_to_string(al_nth(1, Form));
                                                                                                                                                                                                                                                                    false -> ""
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                case (not (xa_list_len(Form) == 3)) of
                                                                                                                                                                                                                                                                    true -> error("xa-air-rt: vred expects (vred OP v)");
                                                                                                                                                                                                                                                                    false -> case (not ((Rop =:= "add") orelse
                                                                                                                                                                                                                                                                        (Rop =:= "mul") orelse
                                                                                                                                                                                                                                                                        (Rop =:= "min") orelse
                                                                                                                                                                                                                                                                        (Rop =:= "max") orelse
                                                                                                                                                                                                                                                                        (Rop =:= "and") orelse
                                                                                                                                                                                                                                                                        (Rop =:= "or") orelse
                                                                                                                                                                                                                                                                        (Rop =:= "xor"))) of
                                                                                                                                                                                                                                                                        true -> error("xa-air-rt: vred op must be add, mul, min, max, and, or or xor");
                                                                                                                                                                                                                                                                        false -> xa_air_rt_eval_args(vred, Rop, [al_nth(2, Form)], nil, Kstk, St)
                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                                                false -> case (Hd =:= "vwiden") of
                                                                                                                                                                                                                                                                    true -> xa_air_rt_eval_args(vwiden, xa_air_rt_parse_ty(al_nth(1, Form)), [al_nth(2, Form)], nil, Kstk, St);
                                                                                                                                                                                                                                                                    false -> case (Hd =:= "vget") of
                                                                                                                                                                                                                                                                        true -> K = al_nth(3, Form),
                                                                                                                                                                                                                                                                        case (not (is_number(K) andalso (K >= 0) andalso (K < 64))) of
                                                                                                                                                                                                                                                                            true -> error("xa-air-rt: vget lane/half index must be a literal 0..63");
                                                                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                                                                xa_air_rt_eval_args(
                                                                                                                                                                                                                                                                                    vget,
                                                                                                                                                                                                                                                                                    al_cons(xa_air_rt_parse_ty(al_nth(1, Form)), K),
                                                                                                                                                                                                                                                                                    [al_nth(2, Form)],
                                                                                                                                                                                                                                                                                    nil,
                                                                                                                                                                                                                                                                                    Kstk,
                                                                                                                                                                                                                                                                                    St
                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                                                                        false -> error(("xa-air-rt: unsupported expr op " ++ case is_list(Hd) of
    true -> Hd;
    false -> format_sexp(Form)
end))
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

%% Lowers one Alien-S v2 statement (progn, let/let*/let-mv, set!, if/when/unless, while/break/continue, stores, ret/tailcall, impl).
xa_air_rt_step_stmt(Form, Kstk, St) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form)))) of
        true -> error("xa-air-rt: invalid stmt");
        false ->
            Hd = xa_air_rt_kw_str(al_car(Form)),
            case (Hd =:= "progn") of
                true -> xa_air_rt_apply_k_unit(al_cons(['k-seq', al_cdr(Form)], Kstk), St);
                false -> case ((Hd =:= "let") orelse (Hd =:= "let*")) of
                    true -> IsSeq = (Hd =:= "let*"),
                    Bs = al_nth(1, Form),
                    Body = al_cdr(al_cdr(Form)),
                    SavedEnv = xa_air_rt_st_env(St),
                    SavedAsids = xa_air_rt_st_asids(St),
                    case (Bs =:= nil orelse Bs =:= []) of
                        true -> xa_air_rt_step([stmt, al_cons(progn, Body)], Kstk, St);
                        false ->
                            B0 = al_car(Bs),
                            Nm0 = xa_air_ident_str(al_nth(0, B0)),
                            Ty0 = xa_air_rt_parse_ty(al_nth(1, B0)),
                            xa_air_rt_step(
                                [expr, al_nth(2, B0)],
                                al_cons(['k-let-step', IsSeq, al_cdr(Bs), nil, Body, SavedEnv, SavedAsids, Nm0, Ty0], Kstk),
                                St
                            )
                    end;
                    false -> case (Hd =:= "let-mv") of
                        true -> Bs_1 = xa_air_rt_parse_mv_bindings(al_nth(1, Form), nil),
                        Expr = al_nth(2, Form),
                        Body_1 = al_cdr(al_cdr(al_cdr(Form))),
                        SavedEnv_1 = xa_air_rt_st_env(St),
                        SavedAsids_1 = xa_air_rt_st_asids(St),
                        Kstk1 = [['k-seq', Body_1] | al_cons(['k-let-end', SavedEnv_1, SavedAsids_1], Kstk)],
                        Ehd = case ((is_list(Expr) andalso Expr =/= []) andalso al_truthy(xa_air_proper_list_p(Expr))) of
                            true -> xa_air_rt_kw_str(al_car(Expr));
                            false -> error("xa-air-rt: let-mv expr must be a form")
                        end,
                        case (Ehd =:= "add-ovf") of
                            true -> xa_air_rt_eval_args(
                                'let-mv',
                                [Bs_1, "l.add.ovf", nil, nil],
                                [al_nth(1, Expr), al_nth(2, Expr)],
                                true,
                                Kstk1,
                                St
                            );
                            false -> case (Ehd =:= "sub-ovf") of
                                true -> xa_air_rt_eval_args(
                                    'let-mv',
                                    [Bs_1, "l.sub.ovf", nil, nil],
                                    [al_nth(1, Expr), al_nth(2, Expr)],
                                    true,
                                    Kstk1,
                                    St
                                );
                                false -> case (Ehd =:= "mul-ovf") of
                                    true -> xa_air_rt_eval_args(
                                        'let-mv',
                                        [Bs_1, "l.mul.ovf", nil, nil],
                                        [al_nth(1, Expr), al_nth(2, Expr)],
                                        true,
                                        Kstk1,
                                        St
                                    );
                                    false -> case (Ehd =:= "cas") of
                                        true -> Mty = xa_air_rt_parse_ty(al_nth(1, Expr)),
                                        xa_air_rt_eval_args(
                                            'let-mv',
                                            [Bs_1, "l.cas", Mty, [["ord", "sc"]]],
                                            [al_nth(2, Expr), al_nth(3, Expr), al_nth(4, Expr), al_nth(5, Expr)],
                                            true,
                                            Kstk1,
                                            St
                                        );
                                        false -> case (Ehd =:= "call") of
                                            true -> xa_air_rt_eval_args(
                                                'let-mv-call',
                                                [Bs_1, xa_air_rt_lbl_str(al_nth(1, Expr))],
                                                al_cdr(al_cdr(Expr)),
                                                true,
                                                Kstk1,
                                                St
                                            );
                                            false -> case (Ehd =:= "call-clo") of
                                                true -> xa_air_rt_eval_args('let-mv-clo', [Bs_1], al_cdr(Expr), true, Kstk1, St);
                                                false -> error(("xa-air-rt: unsupported let-mv expr " ++ case is_list(Ehd) of
    true -> Ehd;
    false -> format_sexp(Expr)
end))
                                            end
                                        end
                                    end
                                end
                            end
                        end;
                        false -> case (Hd =:= "set!") of
                            true -> Nm = xa_air_ident_str(al_nth(1, Form)),
                            xa_air_rt_step([expr, al_nth(2, Form)], al_cons(['k-set', Nm], Kstk), St);
                            false -> case (Hd =:= "if") of
                                true -> N = xa_list_len(Form),
                                CondE = al_nth(1, Form),
                                ThenS = al_nth(2, Form),
                                HasElse = (N >= 4),
                                ElseS = case al_truthy(HasElse) of
                                    true -> al_nth(3, Form);
                                    false -> nil
                                end,
                                PreSids = xa_air_rt_st_asids(St),
                                PreVals = xa_air_rt_st_svals(St),
                                Brt = xa_air_rt_fresh_blk("ift_", St),
                                ThenB = al_car(Brt),
                                Bre = xa_air_rt_fresh_blk("ife_", al_cdr(Brt)),
                                ElseB = al_car(Bre),
                                xa_air_rt_step_cond(
                                    CondE,
                                    ThenB,
                                    nil,
                                    ElseB,
                                    nil,
                                    al_cons(['k-if-enter', ThenS, ElseS, HasElse, PreSids, PreVals, ThenB, ElseB], Kstk),
                                    al_cdr(Bre)
                                );
                                false -> case (Hd =:= "when") of
                                    true -> xa_air_rt_step_stmt(['if', al_nth(1, Form), al_cons(progn, al_cdr(al_cdr(Form)))], Kstk, St);
                                    false -> case (Hd =:= "unless") of
                                        true -> xa_air_rt_step_stmt(
                                            ['if', ['not', al_nth(1, Form)], al_cons(progn, al_cdr(al_cdr(Form)))],
                                            Kstk,
                                            St
                                        );
                                        false -> case (Hd =:= "while") of
                                            true -> CondE_1 = al_nth(1, Form),
                                            Body_2 = al_cdr(al_cdr(Form)),
                                            Env = xa_air_rt_st_env(St),
                                            MutSids = xa_air_rt_scan_mut_loop(xa_air_rt_push_forms(Body_2, Env, nil), nil, nil),
                                            PreVals_1 = xa_air_rt_st_svals(St),
                                            Stys = xa_air_rt_st_stys(St),
                                            InitArgs = xa_air_rt_sids_ops(MutSids, PreVals_1, nil),
                                            IsInf = xa_air_rt_const_true_p(CondE_1),
                                            HasBrk = case al_truthy(IsInf) of
                                                true -> xa_air_rt_scan_break_loop(Body_2, xa_air_rt_st_target(St));
                                                false -> true
                                            end,
                                            Brh = xa_air_rt_fresh_blk("wh_", St),
                                            HdrB = al_car(Brh),
                                            Brb = case al_truthy(IsInf) of
                                                true -> al_cons(HdrB, al_cdr(Brh));
                                                false -> xa_air_rt_fresh_blk("wb_", al_cdr(Brh))
                                            end,
                                            BodyB = al_car(Brb),
                                            Bra = xa_air_rt_fresh_blk("wa_", al_cdr(Brb)),
                                            AfterB = al_car(Bra),
                                            St1 = xa_air_rt_close_with_jump(HdrB, InitArgs, al_cdr(Bra)),
                                            Hpr = xa_air_rt_mk_blk_params(MutSids, "whp_", Stys, St1, nil, PreVals_1),
                                            HdrParams = al_nth(0, Hpr),
                                            HdrSvals = al_nth(1, Hpr),
                                            HdrOps = xa_air_rt_sids_ops(MutSids, HdrSvals, nil),
                                            Apr = xa_air_rt_mk_blk_params(MutSids, "wap_", Stys, al_nth(2, Hpr), nil, PreVals_1),
                                            AfterParams = al_nth(0, Apr),
                                            AfterSvals = al_nth(1, Apr),
                                            St2 = xa_air_rt_open_blk(
                                                HdrB,
                                                HdrParams,
                                                ["loop-header"],
                                                xa_air_rt_st_set_svals(al_nth(2, Apr), HdrSvals)
                                            ),
                                            SavedLoops = xa_air_rt_st_loops(St2),
                                            case al_truthy(IsInf) of
                                                true ->
                                                    LoopRec = [HdrB, AfterB, MutSids],
                                                    St3 = xa_air_rt_st_set_loops(St2, al_cons(LoopRec, SavedLoops)),
                                                    xa_air_rt_step(
                                                        [stmt, al_cons(progn, Body_2)],
                                                        al_cons(['k-while-body-end', HdrB, AfterB, MutSids, AfterParams, AfterSvals, SavedLoops, HasBrk], Kstk),
                                                        St3
                                                    );
                                                false ->
                                                    xa_air_rt_step_cond(
                                                        CondE_1,
                                                        BodyB,
                                                        nil,
                                                        AfterB,
                                                        HdrOps,
                                                        al_cons(['k-while-enter', HdrB, BodyB, AfterB, MutSids, AfterParams, AfterSvals, SavedLoops, Body_2, true], Kstk),
                                                        St2
                                                    )
                                            end;
                                            false -> case (Hd =:= "break") of
                                                true -> Loops = xa_air_rt_st_loops(St),
                                                case (Loops =:= nil orelse Loops =:= []) of
                                                    true -> error("xa-air-rt: break outside while");
                                                    false ->
                                                        Lp = al_car(Loops),
                                                        AfterB_1 = al_nth(1, Lp),
                                                        MutSids_1 = al_nth(2, Lp),
                                                        Args = xa_air_rt_sids_ops(MutSids_1, xa_air_rt_st_svals(St), nil),
                                                        xa_air_rt_apply_k_unit(Kstk, xa_air_rt_close_with_jump(AfterB_1, Args, St))
                                                end;
                                                false -> case (Hd =:= "continue") of
                                                    true -> Loops_1 = xa_air_rt_st_loops(St),
                                                    case (Loops_1 =:= nil orelse Loops_1 =:= []) of
                                                        true -> error("xa-air-rt: continue outside while");
                                                        false ->
                                                            Lp_1 = al_car(Loops_1),
                                                            HdrB_1 = al_nth(0, Lp_1),
                                                            MutSids_2 = al_nth(2, Lp_1),
                                                            Args_1 = xa_air_rt_sids_ops(MutSids_2, xa_air_rt_st_svals(St), nil),
                                                            xa_air_rt_apply_k_unit(Kstk, xa_air_rt_close_with_jump(HdrB_1, Args_1, St))
                                                    end;
                                                    false -> case (Hd =:= "ret") of
                                                        true -> xa_air_rt_eval_args(ret, nil, al_cdr(Form), true, Kstk, St);
                                                        false -> case ((Hd =:= "call") orelse (Hd =:= "call-void")) of
                                                            true -> xa_air_rt_eval_args(
                                                                'call-void',
                                                                xa_air_rt_lbl_str(al_nth(1, Form)),
                                                                al_cdr(al_cdr(Form)),
                                                                true,
                                                                Kstk,
                                                                St
                                                            );
                                                            false -> case ((Hd =:= "call-ext") orelse (Hd =:= "call-ext-void")) of
                                                                true -> xa_air_rt_eval_args(
                                                                    'call-ext-void',
                                                                    [xa_air_rt_lbl_str(al_nth(1, Form)), al_nth(2, Form)],
                                                                    al_cdr(al_cdr(al_cdr(Form))),
                                                                    true,
                                                                    Kstk,
                                                                    St
                                                                );
                                                                false -> case ((Hd =:= "call-ext-raw") orelse (Hd =:= "call-ext-raw-void")) of
                                                                    true -> xa_air_rt_eval_args(
                                                                        'call-ext-raw-void',
                                                                        [xa_air_rt_lbl_str(al_nth(1, Form)), al_nth(2, Form)],
                                                                        al_cdr(al_cdr(al_cdr(Form))),
                                                                        true,
                                                                        Kstk,
                                                                        St
                                                                    );
                                                                    false -> case (Hd =:= "call-clo") of
                                                                        true -> xa_air_rt_eval_args('call-clo-void', nil, al_cdr(Form), true, Kstk, St);
                                                                        false -> case (Hd =:= "tailcall") of
                                                                            true -> xa_air_rt_eval_args(
                                                                                tailcall,
                                                                                xa_air_rt_lbl_str(al_nth(1, Form)),
                                                                                al_cdr(al_cdr(Form)),
                                                                                true,
                                                                                Kstk,
                                                                                St
                                                                            );
                                                                            false -> case (Hd =:= "tailcall-clo") of
                                                                                true -> xa_air_rt_eval_args('tailcall-clo', nil, al_cdr(Form), true, Kstk, St);
                                                                                false -> case (Hd =:= "xa-s-byte-put") of
                                                                                    true -> xa_air_rt_eval_args(
                                                                                        's-byte-put',
                                                                                        xa_air_rt_kw_str(al_nth(1, Form)),
                                                                                        al_cdr(al_cdr(Form)),
                                                                                        true,
                                                                                        Kstk,
                                                                                        St
                                                                                    );
                                                                                    false -> case (Hd =:= "store") of
                                                                                        true -> Mty_1 = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                        Fm = xa_air_rt_fold_mem(Mty_1, al_nth(2, Form), al_nth(3, Form)),
                                                                                        case (al_car(Fm) =:= loadx) of
                                                                                            true ->
                                                                                                xa_air_rt_eval_args(
                                                                                                    storex,
                                                                                                    [Mty_1, al_nth(3, Fm), al_nth(4, Fm)],
                                                                                                    [al_nth(1, Fm), al_nth(2, Fm), al_nth(4, Form)],
                                                                                                    true,
                                                                                                    Kstk,
                                                                                                    St
                                                                                                );
                                                                                            false -> xa_air_rt_eval_args(store, Mty_1, [al_nth(1, Fm), al_nth(2, Fm), al_nth(4, Form)], true, Kstk, St)
                                                                                        end;
                                                                                        false -> case (Hd =:= "store-rel") of
                                                                                            true -> Mty_2 = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                            xa_air_rt_eval_args(
                                                                                                'store-rel',
                                                                                                Mty_2,
                                                                                                [al_nth(2, Form), al_nth(3, Form), al_nth(4, Form)],
                                                                                                true,
                                                                                                Kstk,
                                                                                                St
                                                                                            );
                                                                                            false -> case (Hd =:= "xadd") of
                                                                                                true -> Mty_3 = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                xa_air_rt_eval_args(
                                                                                                    'xadd-void',
                                                                                                    Mty_3,
                                                                                                    [al_nth(2, Form), al_nth(3, Form), al_nth(4, Form)],
                                                                                                    true,
                                                                                                    Kstk,
                                                                                                    St
                                                                                                );
                                                                                                false -> case (Hd =:= "xchg") of
                                                                                                    true -> Mty_4 = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                    xa_air_rt_eval_args(
                                                                                                        'xchg-void',
                                                                                                        Mty_4,
                                                                                                        [al_nth(2, Form), al_nth(3, Form), al_nth(4, Form)],
                                                                                                        true,
                                                                                                        Kstk,
                                                                                                        St
                                                                                                    );
                                                                                                    false -> case (Hd =:= "fence") of
                                                                                                        true -> Ord = case al_pairp(al_cdr(Form)) of
                                                                                                            true -> xa_air_rt_kw_str(al_nth(1, Form));
                                                                                                            false -> "sc"
                                                                                                        end,
                                                                                                        xa_air_rt_apply_k_unit(Kstk, xa_air_rt_emit0_attrs("l.fence", nil, [["ord", Ord]], St));
                                                                                                        false -> case (Hd =:= "spin-hint") of
                                                                                                            true -> xa_air_rt_apply_k_unit(Kstk, xa_air_rt_emit0("l.spin-hint", nil, St));
                                                                                                            false -> case (Hd =:= "storex") of
                                                                                                                true -> Mty_5 = xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                                Sc = al_nth(4, Form),
                                                                                                                Disp = al_nth(5, Form),
                                                                                                                xa_air_rt_eval_args(
                                                                                                                    storex,
                                                                                                                    [Mty_5, Sc, Disp],
                                                                                                                    [al_nth(2, Form), al_nth(3, Form), al_nth(6, Form)],
                                                                                                                    true,
                                                                                                                    Kstk,
                                                                                                                    St
                                                                                                                );
                                                                                                                false -> case (Hd =:= "tc-store") of
                                                                                                                    true -> xa_air_rt_eval_args(
                                                                                                                        'tc-store',
                                                                                                                        xa_air_rt_kw_str(al_nth(1, Form)),
                                                                                                                        al_cdr(al_cdr(Form)),
                                                                                                                        true,
                                                                                                                        Kstk,
                                                                                                                        St
                                                                                                                    );
                                                                                                                    false -> case (Hd =:= "hp-set") of
                                                                                                                        true -> xa_air_rt_eval_args('hp-set', nil, [al_nth(1, Form)], true, Kstk, St);
                                                                                                                        false -> case (Hd =:= "hl-set") of
                                                                                                                            true -> xa_air_rt_eval_args('hl-set', nil, [al_nth(1, Form)], true, Kstk, St);
                                                                                                                            false -> case (Hd =:= "memcpy") of
                                                                                                                                true -> xa_air_rt_eval_args(
                                                                                                                                    memcpy,
                                                                                                                                    nil,
                                                                                                                                    [al_nth(1, Form), al_nth(2, Form), al_nth(3, Form)],
                                                                                                                                    true,
                                                                                                                                    Kstk,
                                                                                                                                    St
                                                                                                                                );
                                                                                                                                false -> case (Hd =:= "memset") of
                                                                                                                                    true -> xa_air_rt_eval_args(
                                                                                                                                        memset,
                                                                                                                                        nil,
                                                                                                                                        [al_nth(1, Form), al_nth(2, Form), al_nth(3, Form)],
                                                                                                                                        true,
                                                                                                                                        Kstk,
                                                                                                                                        St
                                                                                                                                    );
                                                                                                                                    false -> case (Hd =:= "icache-flush") of
                                                                                                                                        true -> xa_air_rt_eval_args('icache-flush', nil, [al_nth(1, Form), al_nth(2, Form)], true, Kstk, St);
                                                                                                                                        false -> case (Hd =:= "sys-void") of
                                                                                                                                            true -> xa_air_rt_eval_args(
                                                                                                                                                'sys-void',
                                                                                                                                                xa_air_rt_lbl_str(al_nth(1, Form)),
                                                                                                                                                al_cdr(al_cdr(Form)),
                                                                                                                                                true,
                                                                                                                                                Kstk,
                                                                                                                                                St
                                                                                                                                            );
                                                                                                                                            false -> case (Hd =:= "trap") of
                                                                                                                                                true -> Tk = xa_air_rt_kw_str(al_nth(1, Form)),
                                                                                                                                                xa_air_rt_apply_k_unit(
                                                                                                                                                    Kstk,
                                                                                                                                                    xa_air_rt_close_blk(xa_air_mk_term("trap", [['imm-sym', Tk]], nil, nil), St)
                                                                                                                                                );
                                                                                                                                                false -> case (Hd =:= "impl") of
                                                                                                                                                    true -> Branch = xa_air_rt_pick_impl(al_cdr(Form), xa_air_rt_st_target(St)),
                                                                                                                                                    case (Branch =:= nil orelse Branch =:= []) of
                                                                                                                                                        true -> xa_air_rt_apply_k_unit(Kstk, St);
                                                                                                                                                        false -> xa_air_rt_step([stmt, al_cons(progn, Branch)], Kstk, St)
                                                                                                                                                    end;
                                                                                                                                                    false -> case (Hd =:= "vstore") of
                                                                                                                                                        true -> xa_air_rt_eval_args(
                                                                                                                                                            vstore,
                                                                                                                                                            xa_air_rt_parse_ty(al_nth(1, Form)),
                                                                                                                                                            [al_nth(2, Form), al_nth(3, Form), al_nth(4, Form)],
                                                                                                                                                            true,
                                                                                                                                                            Kstk,
                                                                                                                                                            St
                                                                                                                                                        );
                                                                                                                                                        false -> case (Hd =:= "vzeroupper") of
                                                                                                                                                            true -> xa_air_rt_apply_k_unit(Kstk, xa_air_rt_emit0("v.zeroupper", nil, St));
                                                                                                                                                            false -> error(("xa-air-rt: unsupported stmt op " ++ Hd))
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

%% Reserves routine parameter names in the used-name map and binds their initial SSA slots before lowering the body.
xa_air_rt_seed_params(Params, St) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> St;
        false ->
            P = al_car(Params),
            Nm = al_nth(0, P),
            Ty = al_nth(1, P),
            _Th1 = St,
            _Th2 = xa_air_rt_st_used(_Th1),
            _Th3 = xa_sb_put(Nm, true, _Th2),
            _Th4 = xa_air_rt_st_set_ids(St, xa_air_rt_st_vid(St), xa_air_rt_st_bid(St), _Th3),
            _Th5 = xa_air_rt_bind_slot(Nm, Ty, [var, Nm], _Th4),
            xa_air_rt_seed_params(al_cdr(Params), _Th5)
    end.

%% Lowers one Alien-S v2 (routine ...) form into a verified AIR-L function record using the module signature map.
xa_air_rt_lower_routine_sigs(Form, Target, SigMap) ->
    Hdr = xa_air_rt_parse_routine_hdr(Form),
    Fname = al_nth(0, Hdr),
    Params = al_nth(1, Hdr),
    Rets = al_nth(2, Hdr),
    Attrs = al_nth(3, Hdr),
    Body = al_nth(4, Hdr),
    St0 = xa_air_rt_seed_params(Params, xa_air_rt_mk_st(Target, SigMap, Rets)),
    St1 = xa_air_rt_open_blk("entry", Params, nil, St0),
    St2 = xa_air_rt_step([stmt, al_cons(progn, Body)], nil, St1),
    St3 = case al_truthy(xa_air_rt_st_open_p(St2)) of
        true ->
            case (Rets =:= nil orelse Rets =:= []) of
                true -> xa_air_rt_close_blk(xa_air_mk_term("ret", nil, nil, nil), St2);
                false -> error(("xa-air-rt: missing ret in non-void routine " ++ Fname))
            end;
        false -> St2
    end,
    RawBlks = lists:reverse(xa_air_rt_st_fblks(St3)),
    Bi = xa_air_l_build_blks_loop(RawBlks, 0, nil, nil, nil, #{}, nil, 0, #{}),
    xa_air_mk_fn(
        Fname,
        Params,
        Rets,
        0,
        0,
        xa_air_list_to_vec(al_nth(0, Bi)),
        al_nth(1, Bi),
        al_nth(2, Bi),
        al_nth(3, Bi),
        Attrs
    ).

%% Standalone entry point lowering a single Alien-S v2 routine with default trampoline signatures.
xa_air_rt_lower_routine(Form, Target) ->
    Hdr = xa_air_rt_parse_routine_hdr(Form),
    Sigs = xa_sb_put(al_nth(0, Hdr), al_nth(2, Hdr), xa_air_rt_default_sigs()),
    xa_air_rt_lower_routine_sigs(Form, Target, Sigs).

%% Partitions module forms into parsed static (data ...) records and raw (routine ...) forms.
xa_air_rt_split_mod_items(Forms, DataRev, RformsRev) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(lists:reverse(DataRev), lists:reverse(RformsRev));
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (xa_air_rt_kw_str(al_car(F)) =:= "data")) of
                true -> Dr = xa_air_parse_data(F),
                case al_truthy(xa_air_err_p(Dr)) of
                    true -> error(al_cdr(Dr));
                    false -> xa_air_rt_split_mod_items(al_cdr(Forms), al_cons(al_cdr(Dr), DataRev), RformsRev)
                end;
                false -> case ((is_list(F) andalso F =/= []) andalso (xa_air_rt_kw_str(al_car(F)) =:= "routine")) of
                    true -> xa_air_rt_split_mod_items(al_cdr(Forms), DataRev, al_cons(F, RformsRev));
                    false -> error("xa-air-rt: unknown module form")
                end
            end
    end.

%% Tail-recursively lowers a list of Alien-S v2 routine forms into AIR-L functions.
xa_air_rt_lower_routines_seq(Rforms, Target, Sigs, Acc) ->
    case (Rforms =:= nil orelse Rforms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = xa_air_rt_lower_routine_sigs(al_car(Rforms), Target, Sigs),
            xa_air_rt_lower_routines_seq(al_cdr(Rforms), Target, Sigs, al_cons(Fn, Acc))
    end.

%% Lowers a list of Alien-S v2 routines under shared module signatures.
xa_air_rt_lower_routines(Rforms, Target, Sigs) ->
    xa_air_rt_lower_routines_seq(Rforms, Target, Sigs, nil).

%% Splits and lowers a module's static data and routines into a (data . funcs) pair.
xa_air_rt_lower_mod_items(Forms, Target, Sigs, DataRev, FnsRev) ->
    Dr = xa_air_rt_split_mod_items(Forms, DataRev, nil),
    Data = al_car(Dr),
    Fns = xa_air_rt_lower_routines(al_cdr(Dr), Target, Sigs),
    al_cons(Data, case (FnsRev =:= nil orelse FnsRev =:= []) of
    true -> Fns;
    false -> xa_append_fast(lists:reverse(FnsRev), Fns)
end).

%% Lowers an Alien-S v2 module into a privileged AIR-L module, optionally running fixed-point effect inference.
xa_air_rt_lower_mod_opts(Name, Forms, Target, FixEffP) ->
    Mn = xa_air_rt_lbl_str(Name),
    Sigs = xa_air_rt_scan_mod_sigs(Forms, xa_air_rt_default_sigs()),
    Df = xa_air_rt_lower_mod_items(Forms, Target, Sigs, nil, nil),
    Fns = case al_truthy(FixEffP) of
        true -> xa_air_l_fix_effects_opts(al_cdr(Df), true);
        false -> al_cdr(Df)
    end,
    xa_air_mk_mod(Mn, al_car(Df), Fns, ["privileged"]).

%% Public entry lowering an Alien-S v2 module with full effect inference enabled.
xa_air_rt_lower_mod(Name, Forms, Target) ->
    xa_air_rt_lower_mod_opts(Name, Forms, Target, true).

%% Extracts the string name of a raw (routine ...) form, or nil for non-routine forms.
xa_air_rt_routine_name(F) ->
    case ((is_list(F) andalso F =/= []) andalso
        (xa_air_rt_kw_str(al_car(F)) =:= "routine") andalso
        al_pairp(al_cdr(F))) of
        true -> xa_air_rt_lbl_str(al_nth(1, F));
        false -> nil
    end.

%% Indexes an override routine list by routine name so later waves replace M4a core stubs in place.
xa_air_rt_build_ov_map(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false ->
            F = al_car(Xs),
            Nm = xa_air_rt_routine_name(F),
            case is_list(Nm) of
                true -> xa_air_rt_build_ov_map(al_cdr(Xs), xa_sb_put(Nm, F, M));
                false -> xa_air_rt_build_ov_map(al_cdr(Xs), M)
            end
    end.

%% Replaces matching base routines with their override definitions while preserving base declaration order.
xa_air_rt_merge_base_loop(Base, OvMap, Seen, Acc) ->
    case (Base =:= nil orelse Base =:= []) of
        true -> al_cons(Seen, Acc);
        false ->
            F = al_car(Base),
            Nm = xa_air_rt_routine_name(F),
            H = case is_list(Nm) of
                true -> xa_sb_get(Nm, OvMap);
                false -> nil
            end,
            case (not (H =:= nil orelse H =:= [])) of
                true -> xa_air_rt_merge_base_loop(al_cdr(Base), OvMap, xa_sb_put(Nm, true, Seen), al_cons(al_cdr(H), Acc));
                false -> xa_air_rt_merge_base_loop(al_cdr(Base), OvMap, Seen, al_cons(F, Acc))
            end
    end.

%% Appends newly introduced override routines that did not replace an existing base routine.
xa_air_rt_merge_ov_loop(Ovs, OvMap, Seen, Acc) ->
    case (Ovs =:= nil orelse Ovs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Ovs),
            Nm = xa_air_rt_routine_name(F),
            case (not is_list(Nm)) of
                true -> xa_air_rt_merge_ov_loop(al_cdr(Ovs), OvMap, Seen, al_cons(F, Acc));
                false -> case (not al_null(xa_sb_get(Nm, Seen))) of
                    true -> xa_air_rt_merge_ov_loop(al_cdr(Ovs), OvMap, Seen, Acc);
                    false -> H = xa_sb_get(Nm, OvMap),
                    xa_air_rt_merge_ov_loop(
                        al_cdr(Ovs),
                        OvMap,
                        xa_sb_put(Nm, true, Seen),
                        al_cons(case (H =:= nil orelse H =:= []) of
                            true -> F;
                            false -> al_cdr(H)
                        end, Acc)
                    )
                end
            end
    end.

%% Merges two routine lists by name so later runtime waves cleanly override earlier core stubs.
xa_air_rt_merge_routines(BaseRoutines, OverrideRoutines) ->
    case (OverrideRoutines =:= nil orelse OverrideRoutines =:= []) of
        true -> BaseRoutines;
        false ->
            OvMap = xa_air_rt_build_ov_map(OverrideRoutines, #{}),
            R0 = xa_air_rt_merge_base_loop(BaseRoutines, OvMap, #{}, nil),
            xa_air_rt_merge_ov_loop(OverrideRoutines, OvMap, al_car(R0), al_cdr(R0))
    end.

%% Merges raw routine layers, keeping the pairwise semantics for an explicitly supplied base list.
xa_air_rt_merge_routine_groups(RoutineLists, Acc) ->
    case (RoutineLists =:= nil orelse RoutineLists =:= []) of
        true -> Acc;
        false -> case (Acc =:= nil orelse Acc =:= []) of
            true -> xa_air_rt_merge_routine_groups_indexed(RoutineLists);
            false -> xa_air_rt_merge_routine_groups(
                al_cdr(RoutineLists),
                xa_air_rt_merge_routines(Acc, al_car(RoutineLists))
            )
        end
    end.

%% Flattens nested lists of static (data ...) forms from all runtime waves into a single list.
xa_air_rt_flatten_data(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            case (X =:= nil orelse X =:= []) of
                true -> xa_air_rt_flatten_data(al_cdr(Xs), Acc);
                false -> case ((is_list(X) andalso X =/= []) andalso (xa_air_rt_kw_str(al_car(X)) =:= "data")) of
                    true -> xa_air_rt_flatten_data(al_cdr(Xs), al_cons(X, Acc));
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> xa_air_rt_flatten_data(al_cdr(Xs), xa_rev_prepend(X, Acc));
                        false -> error("xa-air-rt: invalid data-list item")
                    end
                end
            end
    end.

%% Flattens wave data, merges layered routine groups by name, and lowers them as one privileged AIR-L module.
xa_air_rt_lower_mod_groups(ModName, Target, DataList, RoutineLists) ->
    Dlist = xa_air_rt_flatten_data(DataList, nil),
    Routines = xa_air_rt_merge_routine_groups(RoutineLists, nil),
    Forms = xa_append_fast(Dlist, Routines),
    xa_air_rt_lower_mod(ModName, Forms, Target).

%% Returns M4a core portable runtime static (data ...) forms: formatting tokens, type names, and error messages.
xa_air_rt_core_data() ->
    [
        [data, "rt_d_err_pfx", "string", "LispError: "],
        [data, "rt_d_bt_hdr", "string", "Backtrace:\n"],
        [data, "rt_d_bt_at", "string", "  at "],
        [data, "rt_d_nl", "string", "\n"],
        [data, "rt_d_sp", "string", " "],
        [data, "rt_d_dot", "string", " . "],
        [data, "rt_d_lparen", "string", "("],
        [data, "rt_d_rparen", "string", ")"],
        [data, "rt_d_vec_open", "string", "#("],
        [data, "rt_d_nil", "string", "nil"],
        [data, "rt_d_t", "string", "t"],
        [data, "rt_d_empty", "string", ""],
        [data, "rt_d_quote", "string", "\""],
        [data, "rt_d_esc_q", "string", "\\\""],
        [data, "rt_d_esc_bs", "string", "\\\\"],
        [data, "rt_d_clo_str", "string", "#<fn>"],
        [data, "rt_d_f64_str", "string", "#<f64>"],
        [data, "rt_d_big_str", "string", "#<bigint>"],
        [data, "rt_d_obj_str", "string", "#<obj>"],
        [data, "rt_d_msg_pair", "string", "Expected pair\n"],
        [data, "rt_d_msg_not_num", "string", "Expected integer\n"],
        [data, "rt_d_msg_not_str", "string", "Expected string\n"],
        [data, "rt_d_msg_not_vec", "string", "Expected vector\n"],
        [data, "rt_d_msg_div_zero", "string", "Division by zero\n"],
        [data, "rt_d_msg_oob", "string", "Index out of bounds\n"],
        [data, "rt_d_msg_str_big", "string", "String length limit exceeded (limit 67108864 bytes)\n"],
        [data, "rt_d_msg_arity", "string", "Arity mismatch\n"],
        [data, "rt_d_msg_notfn", "string", "Not callable\n"],
        [
            data,
            "rt_d_msg_gc_oom",
            "string",
            "Out of memory: heap size limit exceeded or cannot map more heap\n"
        ],
        [data, "rt_d_msg_stk_ovf", "string", "Stack overflow\n"],
        [data, "rt_d_msg_append_arg", "string", "append expects lists, got "],
        [data, "rt_d_type_nil", "string", "nil"],
        [data, "rt_d_type_int", "string", "integer"],
        [data, "rt_d_type_pair", "string", "pair"],
        [data, "rt_d_type_str", "string", "string"],
        [data, "rt_d_type_sym", "string", "symbol"],
        [data, "rt_d_type_fn", "string", "function"],
        [data, "rt_d_type_obj", "string", "object"],
        [data, "rt_d_type_vec", "string", "vec"],
        [data, "rt_d_type_f32v", "string", "f32-vec"],
        [data, "rt_d_type_i64v", "string", "i64-vec"],
        [data, "rt_d_type_map", "string", "map"],
        [data, "rt_d_type_i32v", "string", "i32-vec"],
        [data, "rt_d_type_slice", "string", "slice"],
        [data, "rt_d_type_strbuf", "string", "strbuf"],
        [data, "rt_d_type_f64", "string", "f64"],
        [data, "rt_d_type_u8v", "string", "u8-vec"],
        [data, "rt_d_type_f64v", "string", "f64-vec"],
        [data, "rt_d_type_pid", "string", "pid"],
        [data, "rt_d_type_struct", "string", "struct"],
        [data, "rt_d_msg_user", "string", "Runtime error"],
        [data, "rt_d_msg_error", "string", "error"],
        [data, "rt_d_msg_type", "string", "Runtime type error\n"],
        [
            data,
            "rt_d_msg_i64raw_ovf",
            "string",
            "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\n"
        ],
        [
            data,
            "rt_d_msg_i64ovf",
            "string",
            "i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\n"
        ],
        [data, "rt_d_msg_i64ty_pair", "string", "Type error: expected i64, got pair\n"],
        [data, "rt_d_msg_i64ty_str", "string", "Type error: expected i64, got string\n"],
        [data, "rt_d_msg_i64ty_sym", "string", "Type error: expected i64, got symbol\n"],
        [data, "rt_d_msg_i64ty_fn", "string", "Type error: expected i64, got function\n"],
        [data, "rt_d_msg_i64ty_vec", "string", "Type error: expected i64, got vec\n"],
        [data, "rt_d_msg_i64ty_f32v", "string", "Type error: expected i64, got f32-vec\n"],
        [data, "rt_d_msg_i64ty_i64v", "string", "Type error: expected i64, got i64-vec\n"],
        [data, "rt_d_msg_i64ty_map", "string", "Type error: expected i64, got map\n"],
        [data, "rt_d_msg_i64ty_i32v", "string", "Type error: expected i64, got i32-vec\n"],
        [data, "rt_d_msg_i64ty_slice", "string", "Type error: expected i64, got slice\n"],
        [data, "rt_d_msg_i64ty_f64", "string", "Type error: expected i64, got f64\n"],
        [data, "rt_d_msg_i64ty_u8v", "string", "Type error: expected i64, got u8-vec\n"],
        [data, "rt_d_msg_i64ty_f64v", "string", "Type error: expected i64, got f64-vec\n"],
        [data, "rt_d_msg_i64ty_pid", "string", "Type error: expected i64, got pid\n"],
        [data, "rt_d_msg_i64ty_struct", "string", "Type error: expected i64, got struct\n"],
        [data, "rt_d_msg_i64ty_obj", "string", "Type error: expected i64, got object\n"],
        [data, "rt_d_msg_i64ty_nil", "string", "Type error: expected i64, got nil\n"],
        [data, "rt_d_msg_i64ty_int", "string", "Type error: expected i64, got integer\n"],
        [data, "rt_d_ar_pfx", "string", "Arity mismatch: "],
        [data, "rt_d_ar_expects", "string", " expects "],
        [data, "rt_d_ar_arg", "string", " argument"],
        [data, "rt_d_ar_s", "string", "s"],
        [data, "rt_d_ar_got", "string", ", got "],
        [data, "rt_d_msg_sb_cap", "string", "Capability violation"],
        [data, "rt_d_msg_fuel", "string", "Sandbox fuel exhausted"],
        [data, "rt_d_msg_catch_depth", "string", "Catch-return nesting depth exceeded"],
        [data, "rt_d_efs_sapp", "string", "string-append expects strings, got "],
        [data, "rt_d_ef_len", "string", "len expects str, vec, map, slice, or list, got "],
        [data, "rt_d_ef_at", "string", "at expects str, list, vec, typed vec, or slice, got "],
        [data, "rt_d_ef_put", "string", "put expects vec, typed vec, f64-vec, or map, got "],
        [data, "rt_d_ef_int", "string", "int expects integer, str, or f64, got "],
        [data, "rt_d_ef_sym", "string", "sym expects str, sym, or slice, got "],
        [data, "rt_d_ef_vref", "string", "vec-ref expects vec, got "],
        [data, "rt_d_ef_vset", "string", "vec-set expects vec, got "],
        [data, "rt_d_ef_f64", "string", "expected an f64 value, got "],
        [data, "rt_d_ef_f64v", "string", "f64-vec operation expects an f64-vec, got "],
        [data, "rt_d_ef_f32v", "string", "f32-vec operation expects an f32-vec, got "],
        [data, "rt_d_ef_i32v", "string", "i32-vec operation expects an i32-vec, got "],
        [data, "rt_d_ef_u8v", "string", "u8-vec operation expects a u8-vec, got "],
        [data, "rt_d_ef_i64v", "string", "i64-vec operation expects an i64-vec, got "],
        [data, "rt_d_ef_aplist", "string", "apply expects a proper list as its last argument, got "],
        [data, "rt_d_ef_vsz1", "string", "Vector size out of range (valid sizes are 0 to "],
        [data, "rt_d_ef_vsz2", "string", " elements)\n"],
        [data, "rt_d_prof_hdr", "string", "PROFILE_TOP:\n"],
        [data, "rt_d_prof_at", "string", "  at "],
        [data, "rt_d_prof_calls", "string", " calls="],
        [data, "rt_d_prof_cyc", "string", " cycles="],
        [data, "rt_d_profj_hdr", "string", "{\"profile\":["],
        [data, "rt_d_profj_fn", "string", "{\"fn\":\""],
        [data, "rt_d_profj_calls", "string", "\",\"calls\":"],
        [data, "rt_d_profj_cyc", "string", ",\"cycles\":"],
        [data, "rt_d_profj_rbrace", "string", "}"],
        [data, "rt_d_profj_comma", "string", ","],
        [data, "rt_d_profj_end", "string", "]}\n"],
        [data, "rt_d_profj_esc_q", "string", "\\\""],
        [data, "rt_d_profj_esc_bs", "string", "\\\\"],
        [data, "rt_d_profj_ufffd", "string", "\\ufffd"],
        [data, "rt_d_env_profjson", "string", "ALIEN_PROFILE_JSON="],
        [data, "rt_d_env_gcstats", "string", "ALIEN_GC_STATS="]
    ].

%% Returns M4a core low-level write helpers, fatal/type/arity/OOB error traps, and stub GC/arena/i64 helpers.
xa_air_rt_core_io_err_routines() ->
    [
        [
            routine,
            "rt_write_all",
            [[fd, i64], [buf, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[off, i64, 0]],
                [
                    while,
                    ['<', off, n],
                    [
                        'let',
                        [[rc, i64, [sys, write, fd, ['+', buf, off], ['-', n, off]]]],
                        ['if', ['==', rc, -4], [continue], ['if', ['<=', rc, 0], [break], ['set!', off, ['+', off, rc]]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_write_cstr",
            [[fd, i64], [s, val]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [obj, i64, ['-', ['val->i64', s], 2]],
                    [slen, i64, [load, i64, ['i64->ptr', obj], 8]],
                    [buf, i64, ['+', obj, 16]]
                ],
                ['call-void', "rt_write_all", fd, buf, slen]
            ]
        ],
        [
            routine,
            "rt_write_raw_cstr",
            [[fd, i64], [p, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[n, i64, 0]],
                [while, ['!=', [zext, i64, [load, i8, ['i64->ptr', p], n]], 0], ['set!', n, ['+', n, 1]]],
                ['call-void', "rt_write_all", fd, p, n]
            ]
        ],
        [
            routine,
            "rt_bt_scan_tbl",
            [[ret_addr, i64], [tbl, i64], [end_addr, i64], [best, ptr]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['or', ['==', tbl, 0], ['u>=', ret_addr, end_addr]], [ret]],
            [
                'let',
                [[best_start, i64, [load, i64, best, 0]], [best_name, i64, [load, i64, best, 8]], [cur, i64, tbl]],
                [
                    while,
                    ['!=', [load, i64, ['i64->ptr', cur], 0], 0],
                    [
                        'let',
                        [[name, i64, [load, i64, ['i64->ptr', cur], 0]], [clo, i64, [load, i64, ['i64->ptr', cur], 8]]],
                        [
                            'if',
                            ['!=', clo, 0],
                            [
                                'let',
                                [[fn_start, i64, [load, i64, ['i64->ptr', clo], 8]]],
                                [
                                    'if',
                                    ['and', ['u<', fn_start, ret_addr], ['u>', fn_start, best_start]],
                                    [progn, ['set!', best_start, fn_start], ['set!', best_name, name]]
                                ]
                            ],
                            [
                                'let',
                                [[bar_va, i64, [load, i64, ['i64->ptr', cur], 16]]],
                                [
                                    'if',
                                    ['and', ['!=', bar_va, 0], ['u<', bar_va, ret_addr], ['u>', bar_va, best_start]],
                                    [progn, ['set!', best_start, bar_va], ['set!', best_name, 0]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', cur, ['+', cur, 24]]
                ],
                [store, i64, best, 0, best_start],
                [store, i64, best, 8, best_name]
            ]
        ],
        [
            routine,
            "rt_bt_scan_any",
            [[ret_addr, i64], [tbl, i64], [end_addr, i64], [best, ptr]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['or', ['==', tbl, 0], ['u>=', ret_addr, end_addr]], [ret]],
            [
                'let',
                [[cur, i64, tbl]],
                [while, ['!=', [load, i64, ['i64->ptr', cur], 0], 0], ['set!', cur, ['+', cur, 24]]],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', cur], 8], 1112817986],
                    [tailcall, "rt_bt_scan_tbl", ret_addr, ['+', cur, 24], end_addr, best],
                    [tailcall, "rt_bt_scan_tbl", ret_addr, tbl, end_addr, best]
                ]
            ]
        ],
        [
            routine,
            "rt_print_backtrace",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [fp, i64, ['fp-get']],
                    [depth, i64, 0],
                    [printed, i64, 0],
                    [steps, i64, 0],
                    [tc, i64, ['tc-load', base]],
                    [aot_exp, i64, ['sym-addr', "xa_exports_table"]],
                    [aot_end, i64, ['sym-addr', "xa_init_program"]],
                    [best, ptr, [alloca, 16]]
                ],
                [
                    while,
                    ['and', ['u>=', fp, 4096], ['==', ['and', fp, 7], 0], ['<', depth, 24], ['<', steps, 4096]],
                    [
                        'let',
                        [[ret_addr, i64, [load, i64, ['i64->ptr', fp], 8]]],
                        [store, i64, best, 0, 0],
                        [store, i64, best, 8, 0],
                        ['call-void', "rt_bt_scan_any", ret_addr, aot_exp, aot_end, best],
                        [
                            'if',
                            ['!=', tc, 0],
                            [
                                'let',
                                [
                                    [jit_exp, i64, [load, i64, ['i64->ptr', ['+', tc, 296]], 0]],
                                    [jit_end, i64, [load, i64, ['i64->ptr', ['+', tc, 304]], 0]]
                                ],
                                ['if', ['!=', jit_exp, 0], ['call-void', "rt_bt_scan_any", ret_addr, jit_exp, jit_end, best]]
                            ]
                        ],
                        [
                            'let',
                            [[name, i64, [load, i64, best, 8]]],
                            [
                                'if',
                                ['!=', name, 0],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['==', printed, 0],
                                        [progn, ['set!', printed, 1], ['call-void', "rt_write_cstr", 2, [data, "rt_d_bt_hdr"]]]
                                    ],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_bt_at"]],
                                    ['call-void', "rt_write_raw_cstr", 2, name],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]],
                                    ['set!', depth, ['+', depth, 1]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[prev_fp, i64, [load, i64, ['i64->ptr', fp], 0]]],
                            [
                                'if',
                                ['or', ['u<=', prev_fp, fp], ['u>', ['-', prev_fp, fp], 16777216], ['!=', ['and', prev_fp, 7], 0]],
                                [break]
                            ],
                            ['set!', fp, prev_fp],
                            ['set!', steps, ['+', steps, 1]]
                        ]
                    ]
                ],
                [ret, printed]
            ]
        ],
        [
            routine,
            "rt_fatal_nl",
            [[msg, val]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[obj, i64, ['-', ['val->i64', msg], 2]], [n, i64, [load, i64, ['i64->ptr', obj], 8]]],
                [
                    'if',
                    ['>', n, 0],
                    ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', obj], ['+', 15, n]]], 10], [ret]]
                ],
                ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]]
            ]
        ],
        [
            routine,
            "rt_fatal_str",
            [[msg, val]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['call-void', "rt_write_cstr", 2, [data, "rt_d_err_pfx"]],
            ['call-void', "rt_write_cstr", 2, msg],
            ['call-void', "rt_fatal_nl", msg],
            ['call-void', "rt_print_backtrace"],
            ['sys-void', exit_group, 1],
            [ret]
        ],
        [
            routine,
            "rt_type_name",
            [[v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[word, i64, ['val->i64', v]], [tag, i64, ['and', word, 7]]],
                ['if', ['or', ['==', tag, 0], ['==', tag, 6]], [ret, [data, "rt_d_type_int"]]],
                ['if', ['==', tag, 1], [ret, [data, "rt_d_type_pair"]]],
                ['if', ['==', tag, 2], [ret, [data, "rt_d_type_str"]]],
                ['if', ['==', tag, 3], [ret, [data, "rt_d_type_sym"]]],
                ['if', ['==', tag, 4], [ret, [data, "rt_d_type_fn"]]],
                [
                    'if',
                    ['==', tag, 5],
                    [
                        'let',
                        [[kind, i64, ['and', [load, i64, ['i64->ptr', ['-', word, 5]], 0], 248]]],
                        ['if', ['==', kind, 104], [ret, [data, "rt_d_type_vec"]]],
                        ['if', ['==', kind, 88], [ret, [data, "rt_d_type_f32v"]]],
                        ['if', ['==', kind, 136], [ret, [data, "rt_d_type_i64v"]]],
                        ['if', ['==', kind, 168], [ret, [data, "rt_d_type_map"]]],
                        ['if', ['==', kind, 184], [ret, [data, "rt_d_type_i32v"]]],
                        ['if', ['==', kind, 200], [ret, [data, "rt_d_type_slice"]]],
                        ['if', ['==', kind, 208], [ret, [data, "rt_d_type_strbuf"]]],
                        ['if', ['==', kind, 216], [ret, [data, "rt_d_type_f64"]]],
                        ['if', ['==', kind, 248], [ret, [data, "rt_d_type_u8v"]]],
                        ['if', ['==', kind, 56], [ret, [data, "rt_d_type_f64v"]]],
                        ['if', ['==', kind, 72], [ret, [data, "rt_d_type_pid"]]],
                        ['if', ['or', ['==', kind, 120], ['==', kind, 152]], [ret, [data, "rt_d_type_struct"]]],
                        [ret, [data, "rt_d_type_obj"]]
                    ]
                ],
                [ret, [data, "rt_d_type_nil"]]
            ]
        ],
        [
            routine,
            "rt_err_pair",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_pair"]]
        ],
        [
            routine,
            "rt_err_pair_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_pair"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_err_not_num",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_not_num"]]
        ],
        [
            routine,
            "rt_err_not_str",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_not_str"]]
        ],
        [
            routine,
            "rt_err_not_vec",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_not_vec"]]
        ],
        [
            routine,
            "rt_div_zero",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_div_zero"]]
        ],
        [
            routine,
            "rt_prim_oob",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_oob"]]
        ],
        [
            routine,
            "rt_prim_oob_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_prim_oob"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_err_str_big",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_str_big"]]
        ],
        [
            routine,
            "rt_err_str_big_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_str_big"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_err_arity",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_arity"]]
        ],
        [
            routine,
            "rt_err_notfn",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_notfn"]]
        ],
        [
            routine,
            "rt_gc_oom",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_gc_oom"]]
        ],
        [
            routine,
            "rt_sb_stack_err",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_stk_ovf"]]
        ],
        [
            routine,
            "rt_err_user",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_user"]]
        ],
        [
            routine,
            "rt_err_type",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_type"]]
        ],
        [
            routine,
            "rt_err_type_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_type"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_err_not_str_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_not_str"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_err_not_num_val",
            nil,
            '->',
            [val],
            [attrs, noguard, noreturn],
            ['call-void', "rt_err_not_num"],
            [ret, [nil]]
        ],
        [
            routine,
            "rt_err_i64raw_ovf",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_i64raw_ovf"]]
        ],
        [
            routine,
            "rt_err_i64_msg",
            [[w, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 6], [ret, [data, "rt_d_msg_i64ovf"]]],
                ['if', ['==', tg, 0], [ret, [data, "rt_d_msg_i64ty_int"]]],
                ['if', ['==', tg, 1], [ret, [data, "rt_d_msg_i64ty_pair"]]],
                ['if', ['==', tg, 2], [ret, [data, "rt_d_msg_i64ty_str"]]],
                ['if', ['==', tg, 3], [ret, [data, "rt_d_msg_i64ty_sym"]]],
                ['if', ['==', tg, 4], [ret, [data, "rt_d_msg_i64ty_fn"]]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        ['if', ['==', sub, 104], [ret, [data, "rt_d_msg_i64ty_vec"]]],
                        ['if', ['==', sub, 88], [ret, [data, "rt_d_msg_i64ty_f32v"]]],
                        ['if', ['==', sub, 136], [ret, [data, "rt_d_msg_i64ty_i64v"]]],
                        ['if', ['==', sub, 168], [ret, [data, "rt_d_msg_i64ty_map"]]],
                        ['if', ['==', sub, 184], [ret, [data, "rt_d_msg_i64ty_i32v"]]],
                        ['if', ['==', sub, 200], [ret, [data, "rt_d_msg_i64ty_slice"]]],
                        ['if', ['==', sub, 216], [ret, [data, "rt_d_msg_i64ty_f64"]]],
                        ['if', ['==', sub, 248], [ret, [data, "rt_d_msg_i64ty_u8v"]]],
                        ['if', ['==', sub, 56], [ret, [data, "rt_d_msg_i64ty_f64v"]]],
                        ['if', ['==', sub, 72], [ret, [data, "rt_d_msg_i64ty_pid"]]],
                        ['if', ['or', ['==', sub, 120], ['==', sub, 152]], [ret, [data, "rt_d_msg_i64ty_struct"]]],
                        [ret, [data, "rt_d_msg_i64ty_obj"]]
                    ]
                ],
                [ret, [data, "rt_d_msg_i64ty_nil"]]
            ]
        ],
        [
            routine,
            "rt_err_i64_val",
            [[w, i64]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [call, "rt_err_i64_msg", w]]
        ],
        [
            routine,
            "rt_sb_cap_err",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_sb_cap"]]
        ],
        [
            routine,
            "rt_sandbox_fuel_err",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_fuel"]]
        ],
        [
            routine,
            "rt_sb_charge",
            [[cost, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                    [
                        'let',
                        [[cur, i64, [load, i64, ['i64->ptr', ['+', tc, 328]], 0]]],
                        [
                            'if',
                            ['<', cur, cost],
                            [
                                progn,
                                [store, i64, ['i64->ptr', ['+', tc, 328]], 0, -1],
                                ['call-void', "rt_sandbox_fuel_err"],
                                [ret]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 328]], 0, ['-', cur, cost]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_err_catch_depth",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_msg_catch_depth"]]
        ],
        [routine, "rt_rem_slot", [[slot_addr, i64], [vw, i64]], '->', nil, [attrs, noguard], [ret]],
        [routine, "rt_arena_unwind_to", [[fp, i64], [cb, i64]], '->', nil, [attrs, noguard], [ret]],
        [
            routine,
            "rt_val_to_i64",
            [[x, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['if', ['!=', ['and', w, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, 0]]],
                [ret, [sar, w, 3]]
            ]
        ],
        [
            routine,
            "rt_val_to_raw_i64",
            [[x, val]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_val_to_i64", x]
        ],
        [
            routine,
            "rt_i64_to_val",
            [[x, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[s, i64, [shl, x, 3]]],
                ['if', ['!=', [sar, s, 3], x], [progn, ['call-void', "rt_err_i64raw_ovf"], [ret, [nil]]]],
                [ret, ['i64->val', s]]
            ]
        ],
        [
            routine,
            "rt_err_expects",
            [[pfx, val], [w, i64]],
            '->',
            nil,
            [attrs, noreturn],
            [
                'let*',
                [
                    [ty, val, [call, "rt_type_name", ['i64->val', w]]],
                    [m1, val, [call, "rt_str_append2", pfx, ty]],
                    [m2, val, [call, "rt_str_append2", m1, [data, "rt_d_nl"]]]
                ],
                [tailcall, "rt_fatal_str", m2]
            ]
        ],
        [
            routine,
            "rt_clo_name_in_table",
            [[w, i64], [tbl, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, tbl]],
                ['if', ['==', cur, 0], [ret, 0]],
                [
                    while,
                    ['!=', [load, i64, ['i64->ptr', cur], 0], 0],
                    [
                        'if',
                        ['==', ['+', [load, i64, ['i64->ptr', cur], 8], 4], w],
                        [ret, [load, i64, ['i64->ptr', cur], 0]]
                    ],
                    ['set!', cur, ['+', cur, 24]]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_clo_name",
            [[clo, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [w, i64, ['val->i64', clo]],
                    [name, i64, [call, "rt_clo_name_in_table", w, ['sym-addr', "xa_exports_table"]]],
                    [tc, i64, ['tc-load', base]]
                ],
                [
                    'if',
                    ['and', ['==', name, 0], ['!=', tc, 0]],
                    [
                        progn,
                        ['set!', name, [call, "rt_clo_name_in_table", w, [load, i64, ['i64->ptr', ['+', tc, 296]], 0]]],
                        [
                            'let',
                            [[node, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]]],
                            [
                                while,
                                ['and', ['==', name, 0], ['!=', node, 0]],
                                [
                                    'set!',
                                    name,
                                    [call, "rt_clo_name_in_table", w, [load, i64, ['i64->ptr', ['+', node, 33554376]], 0]]
                                ],
                                ['set!', node, [load, i64, ['i64->ptr', ['+', node, 33554424]], 0]]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [[nm, val, [data, "rt_d_type_fn"]]],
                    [
                        'if',
                        ['!=', name, 0],
                        [
                            'let',
                            [[n, i64, 0]],
                            [while, ['!=', [zext, i64, [load, i8, ['i64->ptr', name], n]], 0], ['set!', n, ['+', n, 1]]],
                            [
                                'if',
                                ['>', n, 0],
                                [
                                    progn,
                                    ['set!', nm, [call, "rt_str_alloc", n]],
                                    [memcpy, ['i64->ptr', ['+', ['-', ['val->i64', nm], 2], 16]], ['i64->ptr', name], n]
                                ]
                            ]
                        ]
                    ],
                    [ret, nm]
                ]
            ]
        ],
        [
            routine,
            "rt_err_arity_clo",
            [[clo, val], [got, i64]],
            '->',
            nil,
            [attrs, noreturn],
            [
                'let*',
                [[w, i64, ['val->i64', clo]], [ar, i64, [load, i64, ['i64->ptr', ['+', w, 12]], 0]]],
                [
                    'let',
                    [[nm, val, [call, "rt_clo_name", clo]]],
                    [
                        'let*',
                        [
                            [m1, val, [call, "rt_str_append2", [data, "rt_d_ar_pfx"], nm]],
                            [m2, val, [call, "rt_str_append2", m1, [data, "rt_d_ar_expects"]]],
                            [m3, val, [call, "rt_str_append2", m2, [call, "rt_b_number_to_string", ['fix-word', [shl, ar, 3]]]]],
                            [m4, val, [call, "rt_str_append2", m3, [data, "rt_d_ar_arg"]]],
                            [m5, val, ['if', ['==', ar, 1], m4, [call, "rt_str_append2", m4, [data, "rt_d_ar_s"]]]],
                            [m6, val, [call, "rt_str_append2", m5, [data, "rt_d_ar_got"]]],
                            [
                                m7,
                                val,
                                [call, "rt_str_append2", m6, [call, "rt_b_number_to_string", ['fix-word', [shl, got, 3]]]]
                            ],
                            [m8, val, [call, "rt_str_append2", m7, [data, "rt_d_nl"]]]
                        ],
                        [tailcall, "rt_fatal_str", m8]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_err_len_type",
            [[x, val]],
            '->',
            nil,
            [attrs, noreturn],
            [tailcall, "rt_err_expects", [data, "rt_d_ef_len"], ['val->i64', x]]
        ]
    ].

%% Returns M4a core noguard copying-GC routines (rt_alloc, rt_alloc_slow, copy, scan, sweep, run, grow_for).
xa_air_rt_core_gc_routines() ->
    [
        [
            routine,
            "rt_alloc",
            [[nbytes, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>', ['-', nbytes, 1], 536870911], [tailcall, "rt_alloc_slow", nbytes]],
            [
                'let*',
                [[sz, i64, ['and', ['+', nbytes, 7], -8]], [cur, i64, ['hp-get']], [nxt, i64, ['+', cur, sz]]],
                [
                    'if',
                    ['u<=', nxt, ['hl-get']],
                    [progn, ['hp-set', nxt], [ret, cur]],
                    [tailcall, "rt_alloc_slow", sz]
                ]
            ]
        ],
        [
            routine,
            "rt_alloc_slow",
            [[nbytes, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>', nbytes, 536870912], [progn, ['call-void', "rt_prim_oob"], [ret, 0]]],
            [
                'let*',
                [
                    [sz, i64, ['if', ['==', nbytes, 0], 8, ['and', ['+', nbytes, 7], -8]]],
                    [p, i64, ['hp-get']],
                    [np, i64, ['+', p, sz]]
                ],
                [
                    'if',
                    ['not', ['and', ['u>=', np, p], ['u<=', np, ['hl-get']]]],
                    [
                        progn,
                        ['call-void', "rt_gc_entry"],
                        ['set!', p, ['hp-get']],
                        ['set!', np, ['+', p, sz]],
                        [
                            'if',
                            ['not', ['and', ['u>=', np, p], ['u<=', np, ['hl-get']]]],
                            [
                                progn,
                                ['call-void', "rt_gc_grow_for", sz],
                                ['set!', p, ['hp-get']],
                                ['set!', np, ['+', p, sz]],
                                [
                                    'if',
                                    ['not', ['and', ['u>=', np, p], ['u<=', np, ['hl-get']]]],
                                    [progn, ['call-void', "rt_gc_oom"], [ret, 0]]
                                ]
                            ]
                        ]
                    ]
                ],
                ['hp-set', np],
                [ret, p]
            ]
        ],
        [
            routine,
            "rt_gc_copy",
            [[v, i64], [from_s, i64], [from_e, i64], [to_ptr_slot, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', v, 7]]],
                ['if', ['or', ['==', tg, 0], ['==', v, 7]], [ret, v]],
                [
                    'let',
                    [[obj, i64, ['and', v, -8]]],
                    ['if', ['or', ['u<', obj, from_s], ['u>=', obj, from_e]], [ret, v]],
                    [
                        'let*',
                        [[op, ptr, ['i64->ptr', obj]], [hdr, i64, [load, i64, op, 0]]],
                        ['if', ['!=', ['and', hdr, 1], 0], [ret, ['or', ['-', hdr, 1], tg]]],
                        [
                            'let*',
                            [
                                [totb, i64, [shr, hdr, 8]],
                                [tp, ptr, ['i64->ptr', to_ptr_slot]],
                                [dst, i64, [load, i64, tp, 0]],
                                [dp, ptr, ['i64->ptr', dst]]
                            ],
                            [store, i64, tp, 0, ['+', dst, totb]],
                            [
                                'if',
                                ['==', totb, 24],
                                [
                                    progn,
                                    [store, i64, dp, 0, hdr],
                                    [store, i64, dp, 8, [load, i64, op, 8]],
                                    [store, i64, dp, 16, [load, i64, op, 16]]
                                ],
                                [memcpy, dp, op, totb]
                            ],
                            [store, i64, op, 0, ['or', dst, 1]],
                            [ret, ['or', dst, tg]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_gc_scan_range",
            [[start_i, i64], [end_i, i64], [from_s, i64], [from_e, i64], [to_ptr_slot, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[cur, i64, start_i]],
                [
                    while,
                    ['u<', cur, end_i],
                    [
                        'let',
                        [[old_v, i64, [load, i64, ['i64->ptr', cur], 0]]],
                        [
                            'if',
                            ['and', ['!=', ['and', old_v, 7], 0], ['!=', old_v, 7]],
                            [
                                'let',
                                [[new_v, i64, [call, "rt_gc_copy", old_v, from_s, from_e, to_ptr_slot]]],
                                ['if', ['!=', new_v, old_v], [store, i64, ['i64->ptr', cur], 0, new_v]]
                            ]
                        ]
                    ],
                    ['set!', cur, ['+', cur, 8]]
                ]
            ]
        ],
        [
            routine,
            "rt_gc_scan_obj",
            [[p, i64], [from_s, i64], [from_e, i64], [to_ptr_slot, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [pp, ptr, ['i64->ptr', p]],
                    [hdr, i64, [load, i64, pp, 0]],
                    [sub, i64, ['and', hdr, 248]],
                    [totb, i64, [shr, hdr, 8]]
                ],
                [
                    'if',
                    ['==', sub, 8],
                    [
                        'let',
                        [[a, i64, [load, i64, pp, 8]], [b, i64, [load, i64, pp, 16]]],
                        [
                            'if',
                            ['and', ['!=', ['and', a, 7], 0], ['!=', a, 7]],
                            [
                                'let',
                                [[na, i64, [call, "rt_gc_copy", a, from_s, from_e, to_ptr_slot]]],
                                ['if', ['!=', na, a], [store, i64, pp, 8, na]]
                            ]
                        ],
                        [
                            'if',
                            ['and', ['!=', ['and', b, 7], 0], ['!=', b, 7]],
                            [
                                'let',
                                [[nb, i64, [call, "rt_gc_copy", b, from_s, from_e, to_ptr_slot]]],
                                ['if', ['!=', nb, b], [store, i64, pp, 16, nb]]
                            ]
                        ],
                        [ret, ['+', p, 24]]
                    ]
                ],
                [
                    'let',
                    [[next, i64, ['+', p, totb]]],
                    ['if', ['==', sub, 16], [ret, next]],
                    [
                        'if',
                        ['==', sub, 104],
                        [
                            'let',
                            [[n, i64, [load, i64, pp, 8]]],
                            [
                                'call-void',
                                "rt_gc_scan_range",
                                ['+', p, 16],
                                ['+', p, ['+', 16, [shl, n, 3]]],
                                from_s,
                                from_e,
                                to_ptr_slot
                            ],
                            [ret, next]
                        ]
                    ],
                    [
                        'if',
                        ['==', sub, 32],
                        [
                            progn,
                            ['call-void', "rt_gc_scan_range", ['+', p, 32], next, from_s, from_e, to_ptr_slot],
                            [ret, next]
                        ]
                    ],
                    [
                        'if',
                        ['!=', ['and', [shr, 38305832, [shr, sub, 3]], 1], 0],
                        ['call-void', "rt_gc_scan_range", ['+', p, 8], ['+', p, 16], from_s, from_e, to_ptr_slot],
                        [
                            'if',
                            ['==', sub, 168],
                            ['call-void', "rt_gc_scan_range", ['+', p, 16], ['+', p, 24], from_s, from_e, to_ptr_slot],
                            [
                                'if',
                                ['==', sub, 232],
                                ['call-void', "rt_gc_scan_range", ['+', p, 16], next, from_s, from_e, to_ptr_slot]
                            ]
                        ]
                    ],
                    [ret, next]
                ]
            ]
        ],
        [
            routine,
            "rt_gc_sweep_syms",
            [[tc, i64], [from_s, i64], [from_e, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[prev_addr, i64, ['+', tc, 104]], [cur, i64, ['tc-load', 'weak-sym-head']]],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[nxt, i64, [load, i64, ['i64->ptr', ['+', cur, 24]], 0]]],
                        [
                            'if',
                            ['and', ['u>=', cur, from_s], ['u<', cur, from_e]],
                            [
                                'let',
                                [[hdr, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                [
                                    'if',
                                    ['!=', ['and', hdr, 1], 0],
                                    [
                                        'let',
                                        [[moved, i64, ['-', hdr, 1]]],
                                        [store, i64, ['i64->ptr', prev_addr], 0, moved],
                                        [store, i64, ['i64->ptr', ['+', moved, 24]], 0, nxt],
                                        ['set!', prev_addr, ['+', moved, 24]]
                                    ],
                                    [store, i64, ['i64->ptr', prev_addr], 0, nxt]
                                ]
                            ],
                            ['set!', prev_addr, ['+', cur, 24]]
                        ],
                        ['set!', cur, nxt]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_gc_run",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [tc, i64, ['tc-load', base]],
                    [from_s, i64, ['tc-load', 'nursery-start']],
                    [from_e, i64, ['tc-load', 'nursery-end']],
                    [sz0, i64, ['tc-load', 'nursery-size']],
                    [sz, i64, ['if', ['==', sz0, 0], ['if', ['u>', from_e, from_s], ['-', from_e, from_s], 65536], sz0]],
                    [to_s, i64, ['tc-load', 'old-alt-start']],
                    [to_e, i64, ['tc-load', 'old-alt-end']]
                ],
                [
                    'if',
                    ['or', ['==', to_s, 0], ['u<', ['-', to_e, to_s], sz]],
                    [
                        progn,
                        ['if', ['and', ['!=', to_s, 0], ['u>', to_e, to_s]], ['sys-void', munmap, to_s, ['-', to_e, to_s]]],
                        [
                            'let',
                            [[m, i64, [sys, mmap, 0, sz, 3, 34, -1, 0]]],
                            ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret]]],
                            ['set!', to_s, m],
                            ['set!', to_e, ['+', m, sz]]
                        ]
                    ]
                ],
                [
                    'let',
                    [[to_slot, i64, ['+', tc, 56]]],
                    [store, i64, ['i64->ptr', to_slot], 0, to_s],
                    [
                        'if',
                        ['!=', from_s, 0],
                        [
                            progn,
                            [
                                'let',
                                [[cur_fp, i64, ['fp-get']]],
                                [
                                    while,
                                    ['and', ['!=', cur_fp, 0], ['==', ['and', cur_fp, 7], 0]],
                                    [
                                        'let',
                                        [[nslots, i64, [load, i64, ['i64->ptr', ['-', cur_fp, 8]], 0]]],
                                        [
                                            'if',
                                            ['and', ['>', nslots, 0], ['<', nslots, 65536]],
                                            [
                                                'let',
                                                [[s_beg, i64, ['-', cur_fp, ['*', ['+', nslots, 1], 8]]], [s_end, i64, ['-', cur_fp, 8]]],
                                                ['call-void', "rt_gc_scan_range", s_beg, s_end, from_s, from_e, to_slot]
                                            ]
                                        ]
                                    ],
                                    ['set!', cur_fp, [load, i64, ['i64->ptr', cur_fp], 0]]
                                ]
                            ],
                            [
                                'let',
                                [[seg, i64, ['tc-load', 'ffi-saved-fp']]],
                                [
                                    while,
                                    ['and', ['!=', seg, 0], ['==', ['and', seg, 7], 0]],
                                    [
                                        'let',
                                        [[sfp, i64, [load, i64, ['i64->ptr', seg], 8]]],
                                        [
                                            while,
                                            ['and', ['!=', sfp, 0], ['==', ['and', sfp, 7], 0]],
                                            [
                                                'let',
                                                [[nslots, i64, [load, i64, ['i64->ptr', ['-', sfp, 8]], 0]]],
                                                [
                                                    'if',
                                                    ['and', ['>', nslots, 0], ['<', nslots, 65536]],
                                                    [
                                                        'let',
                                                        [[s_beg, i64, ['-', sfp, ['*', ['+', nslots, 1], 8]]], [s_end, i64, ['-', sfp, 8]]],
                                                        ['call-void', "rt_gc_scan_range", s_beg, s_end, from_s, from_e, to_slot]
                                                    ]
                                                ]
                                            ],
                                            ['set!', sfp, [load, i64, ['i64->ptr', sfp], 0]]
                                        ]
                                    ],
                                    ['set!', seg, [load, i64, ['i64->ptr', seg], 0]]
                                ]
                            ],
                            ['call-void', "rt_gc_scan_range", ['+', tc, 232], ['+', tc, 264], from_s, from_e, to_slot],
                            ['call-void', "rt_gc_scan_range", ['+', tc, 65480], ['+', tc, 65488], from_s, from_e, to_slot],
                            [
                                'let',
                                [
                                    [jrs, i64, [load, i64, ['i64->ptr', ['+', tc, 280]], 0]],
                                    [jre, i64, [load, i64, ['i64->ptr', ['+', tc, 288]], 0]]
                                ],
                                [
                                    'if',
                                    ['and', ['!=', jrs, 0], ['u<', jrs, jre]],
                                    ['call-void', "rt_gc_scan_range", jrs, jre, from_s, from_e, to_slot]
                                ]
                            ],
                            [
                                'let',
                                [[eargc, i64, ['tc-load', 'extra-argc']]],
                                [
                                    'if',
                                    ['>', eargc, 0],
                                    [
                                        'call-void',
                                        "rt_gc_scan_range",
                                        ['+', tc, 512],
                                        ['+', tc, ['+', 512, ['*', eargc, 8]]],
                                        from_s,
                                        from_e,
                                        to_slot
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[scan, i64, to_s]],
                                [
                                    while,
                                    ['u<', scan, [load, i64, ['i64->ptr', to_slot], 0]],
                                    ['set!', scan, [call, "rt_gc_scan_obj", scan, from_s, from_e, to_slot]]
                                ]
                            ],
                            ['call-void', "rt_gc_sweep_syms", tc, from_s, from_e]
                        ]
                    ],
                    [
                        'let',
                        [[new_hp, i64, [load, i64, ['i64->ptr', to_slot], 0]]],
                        ['tc-store', 'nursery-start', to_s],
                        ['tc-store', 'nursery-end', to_e],
                        ['tc-store', 'nursery-size', ['-', to_e, to_s]],
                        ['tc-store', 'old-alt-start', from_s],
                        ['tc-store', 'old-alt-end', from_e],
                        ['tc-store', 'gc-minor-cnt', ['+', ['tc-load', 'gc-minor-cnt'], 1]],
                        ['tc-store', 'gc-bytes-live', ['-', new_hp, to_s]],
                        ['hp-set', new_hp],
                        ['hl-set', to_e]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_gc_grow_for",
            [[nbytes, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [cur_s, i64, ['tc-load', 'nursery-start']],
                    [cur_e, i64, ['tc-load', 'nursery-end']],
                    [cur_hp, i64, ['hp-get']],
                    [live, i64, ['if', ['and', ['!=', cur_s, 0], ['u>=', cur_hp, cur_s]], ['-', cur_hp, cur_s], 0]],
                    [need, i64, ['+', live, nbytes]],
                    [cur_sz, i64, ['if', ['and', ['!=', cur_s, 0], ['u>', cur_e, cur_s]], ['-', cur_e, cur_s], 65536]],
                    [new_sz, i64, ['if', ['u<', cur_sz, 65536], 65536, cur_sz]]
                ],
                [
                    while,
                    ['u<', new_sz, need],
                    ['if', ['u>=', new_sz, 2147483648], [progn, ['call-void', "rt_gc_oom"], [ret]]],
                    ['set!', new_sz, [shl, new_sz, 1]]
                ],
                [
                    'let',
                    [[alt_s, i64, ['tc-load', 'old-alt-start']], [alt_e, i64, ['tc-load', 'old-alt-end']]],
                    [
                        'if',
                        ['and', ['!=', alt_s, 0], ['u>', alt_e, alt_s]],
                        [
                            progn,
                            ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]],
                            ['tc-store', 'old-alt-start', 0],
                            ['tc-store', 'old-alt-end', 0]
                        ]
                    ]
                ],
                [
                    'let',
                    [[m, i64, [sys, mmap, 0, new_sz, 3, 34, -1, 0]]],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret]]],
                    [
                        'if',
                        ['==', cur_s, 0],
                        [
                            progn,
                            ['tc-store', 'nursery-start', m],
                            ['tc-store', 'nursery-end', ['+', m, new_sz]],
                            ['tc-store', 'nursery-size', new_sz],
                            ['hp-set', m],
                            ['hl-set', ['+', m, new_sz]]
                        ],
                        [
                            progn,
                            ['tc-store', 'old-alt-start', m],
                            ['tc-store', 'old-alt-end', ['+', m, new_sz]],
                            ['call-void', "rt_gc_entry"]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Returns M4a core fixnum/variadic arithmetic, bitwise fx* ops, comparisons, eq, and type predicate routines.
xa_air_rt_core_num_routines() ->
    [
        [
            routine,
            "rt_add2",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['!=', ['and', ['or', wa, wb], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [ret, ['i64->val', ['+', wa, wb]]]
            ]
        ],
        [
            routine,
            "rt_sub2",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['!=', ['and', ['or', wa, wb], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [ret, ['i64->val', ['-', wa, wb]]]
            ]
        ],
        [
            routine,
            "rt_mul2",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['!=', ['and', ['or', wa, wb], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [ret, ['i64->val', ['*', [sar, wa, 3], wb]]]
            ]
        ],
        [
            routine,
            "rt_div2",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['!=', ['and', ['or', wa, wb], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                ['if', ['==', wb, 0], [progn, ['call-void', "rt_div_zero"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [ax, i64, [sar, wa, 3]],
                        [bx, i64, [sar, wb, 3]],
                        [q, i64, [sdiv, ax, bx]],
                        [r, i64, [srem, ax, bx]]
                    ],
                    ['if', ['and', ['!=', r, 0], ['<', ['xor', r, bx], 0]], ['set!', q, ['-', q, 1]]],
                    [ret, ['i64->val', [shl, q, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_mod2",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['!=', ['and', ['or', wa, wb], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                ['if', ['==', wb, 0], [progn, ['call-void', "rt_div_zero"], [ret, [nil]]]],
                [
                    'let*',
                    [[ax, i64, [sar, wa, 3]], [bx, i64, [sar, wb, 3]], [r, i64, [srem, ax, bx]]],
                    ['if', ['and', ['!=', r, 0], ['<', ['xor', r, bx], 0]], ['set!', r, ['+', r, bx]]],
                    [ret, ['i64->val', [shl, r, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_lt",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['!=', ['and', ['or', wa, wb], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [ret, ['if', ['<', wa, wb], [true], [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_gt",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['!=', ['and', ['or', wa, wb], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [ret, ['if', ['>', wa, wb], [true], [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_le",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['!=', ['and', ['or', wa, wb], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [ret, ['if', ['<=', wa, wb], [true], [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_ge",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['!=', ['and', ['or', wa, wb], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [ret, ['if', ['>=', wa, wb], [true], [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_num_eq",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['!=', ['and', ['or', wa, wb], 7], 0],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [ret, ['if', ['==', wa, wb], [true], [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_fx_add",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_add2", a, b]
        ],
        [
            routine,
            "rt_b_fx_sub",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_sub2", a, b]
        ],
        [
            routine,
            "rt_b_fx_mul",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_mul2", a, b]
        ],
        [
            routine,
            "rt_b_fx_div",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_div2", a, b]
        ],
        [
            routine,
            "rt_b_fx_mod",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_mod2", a, b]
        ],
        [
            routine,
            "rt_b_fx_lt",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_b_lt", a, b]
        ],
        [
            routine,
            "rt_b_fx_gt",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_b_gt", a, b]
        ],
        [
            routine,
            "rt_b_fx_le",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_b_le", a, b]
        ],
        [
            routine,
            "rt_b_fx_ge",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_b_ge", a, b]
        ],
        [
            routine,
            "rt_b_fx_eq",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_b_num_eq", a, b]
        ],
        [
            routine,
            "rt_b_fxand",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_err_not_num_val"]],
                [ret, ['i64->val', ['and', wa, wb]]]
            ]
        ],
        [
            routine,
            "rt_b_fxor",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_err_not_num_val"]],
                [ret, ['i64->val', ['or', wa, wb]]]
            ]
        ],
        [
            routine,
            "rt_b_fxxor",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_err_not_num_val"]],
                [ret, ['i64->val', ['xor', wa, wb]]]
            ]
        ],
        [
            routine,
            "rt_b_fxshl",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_err_not_num_val"]],
                [ret, ['i64->val', [shl, wa, [sar, wb, 3]]]]
            ]
        ],
        [
            routine,
            "rt_b_fxshr",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                ['if', ['!=', ['and', ['or', wa, wb], 7], 0], [tailcall, "rt_err_not_num_val"]],
                [ret, ['i64->val', [shl, [sar, [sar, wa, 3], [sar, wb, 3]], 3]]]
            ]
        ],
        [
            routine,
            "rt_b_numberp",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', ['val->i64', x], 7]]],
                [ret, ['if', ['or', ['==', tg, 0], ['==', tg, 6]], [true], [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_null",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard, [entry, "rt_b_not"]],
            [ret, ['if', ['==', ['val->i64', x], 7], [true], [nil]]]
        ],
        [
            routine,
            "rt_b_pairp",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [ret, ['if', ['==', ['and', ['val->i64', x], 7], 1], [true], [nil]]]
        ],
        [
            routine,
            "rt_b_symbolp",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [ret, ['if', ['==', ['and', ['val->i64', x], 7], 3], [true], [nil]]]
        ],
        [
            routine,
            "rt_b_stringp",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [ret, ['if', ['==', ['and', ['val->i64', x], 7], 2], [true], [nil]]]
        ],
        [
            routine,
            "rt_b_functionp",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [ret, ['if', ['==', ['and', ['val->i64', x], 7], 4], [true], [nil]]]
        ],
        [
            routine,
            "rt_b_vecp",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['if', ['!=', ['and', w, 7], 5], [ret, [nil]]],
                [
                    'let',
                    [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                    [ret, ['if', ['or', ['==', sub, 104], ['==', sub, 120], ['==', sub, 152]], [true], [nil]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_eq",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [ret, ['if', ['==', ['val->i64', a], ['val->i64', b]], [true], [nil]]]
        ],
        [
            routine,
            "rt_variadic_arg",
            [[args, val], [argv, i64], [i, i64]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['val->i64', args], 7], [ret, [loadx, val, ['i64->ptr', argv], i, 8, 0]]],
            [ret, [loadx, val, ['i64->ptr', ['-', ['val->i64', args], 5]], i, 8, 16]]
        ],
        [
            routine,
            "rt_variadic_f64p",
            [[x, val]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', x]]],
                ['if', ['!=', ['and', w, 7], 5], [ret, 0]],
                [ret, ['if', ['==', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 216], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_b_add",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[acc, i64, 0], [i, i64, 0]],
                [
                    while,
                    ['<', i, argc],
                    [
                        'let',
                        [[w, i64, ['val->i64', [loadx, val, argv, i, 8, 0]]]],
                        ['if', ['!=', ['and', w, 7], 0], [tailcall, "rt_variadic_add", [nil], argc, ['ptr->i64', argv]]],
                        [
                            'let',
                            [[s, i64, ['+', acc, w]]],
                            [
                                'if',
                                ['<', ['and', ['xor', s, acc], ['xor', s, w]], 0],
                                [tailcall, "rt_variadic_add", [nil], argc, ['ptr->i64', argv]]
                            ],
                            ['set!', acc, s],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ]
                ],
                [ret, ['i64->val', acc]]
            ]
        ],
        [
            routine,
            "rt_variadic_add",
            [[args, val], [argc, i64], [argv, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[av, i64, argv], [acc, val, ['i64->val', 0]], [i, i64, 0]],
                [
                    'if',
                    ['>=', argc, 2],
                    [
                        'let',
                        [
                            [a0, val, [call, "rt_variadic_arg", args, av, 0]],
                            [a1, val, [call, "rt_variadic_arg", args, av, 1]]
                        ],
                        [
                            'if',
                            ['and', ['!=', [call, "rt_variadic_f64p", a0], 0], ['!=', [call, "rt_variadic_f64p", a1], 0]],
                            [
                                'let',
                                [[facc, val, [call, "rt_add2", a0, a1]], [j, i64, 2]],
                                [
                                    while,
                                    ['<', j, argc],
                                    [
                                        'let',
                                        [[fe, val, [call, "rt_variadic_arg", args, av, j]]],
                                        [
                                            'if',
                                            ['==', [call, "rt_variadic_f64p", fe], 0],
                                            [progn, ['call-void', "rt_err_expects", [data, "rt_d_ef_f64"], ['val->i64', fe]], [ret, [nil]]]
                                        ],
                                        ['set!', facc, [call, "rt_add2", facc, fe]],
                                        ['set!', j, ['+', j, 1]]
                                    ]
                                ],
                                [ret, facc]
                            ]
                        ]
                    ]
                ],
                [
                    while,
                    ['<', i, argc],
                    [
                        'let',
                        [[elem, val, [call, "rt_variadic_arg", args, av, i]]],
                        ['set!', acc, [call, "rt_add2", acc, elem]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, acc]
            ]
        ],
        [
            routine,
            "rt_b_mul",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_variadic_mul", [nil], argc, ['ptr->i64', argv]]
        ],
        [
            routine,
            "rt_variadic_mul",
            [[args, val], [argc, i64], [argv, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[av, i64, argv], [acc, val, ['i64->val', 8]], [i, i64, 0]],
                [
                    'if',
                    ['>=', argc, 2],
                    [
                        'let',
                        [
                            [a0, val, [call, "rt_variadic_arg", args, av, 0]],
                            [a1, val, [call, "rt_variadic_arg", args, av, 1]]
                        ],
                        [
                            'if',
                            ['and', ['!=', [call, "rt_variadic_f64p", a0], 0], ['!=', [call, "rt_variadic_f64p", a1], 0]],
                            [
                                'let',
                                [[facc, val, [call, "rt_mul2", a0, a1]], [j, i64, 2]],
                                [
                                    while,
                                    ['<', j, argc],
                                    [
                                        'let',
                                        [[fe, val, [call, "rt_variadic_arg", args, av, j]]],
                                        [
                                            'if',
                                            ['==', [call, "rt_variadic_f64p", fe], 0],
                                            [progn, ['call-void', "rt_err_expects", [data, "rt_d_ef_f64"], ['val->i64', fe]], [ret, [nil]]]
                                        ],
                                        ['set!', facc, [call, "rt_mul2", facc, fe]],
                                        ['set!', j, ['+', j, 1]]
                                    ]
                                ],
                                [ret, facc]
                            ]
                        ]
                    ]
                ],
                [
                    while,
                    ['<', i, argc],
                    [
                        'let',
                        [[elem, val, [call, "rt_variadic_arg", args, av, i]]],
                        ['set!', acc, [call, "rt_mul2", acc, elem]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, acc]
            ]
        ],
        [
            routine,
            "rt_b_sub",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['<', argc, 1], [progn, ['call-void', "rt_err_arity"], [ret, [nil]]]],
            [
                'let*',
                [[av, i64, ['ptr->i64', argv]], [first, val, [loadx, val, ['i64->ptr', av], 0, 8, 0]]],
                ['if', ['==', argc, 1], [tailcall, "rt_sub2", ['i64->val', 0], first]],
                [
                    'let',
                    [[acc, val, first], [f64_fold, i64, 0], [i, i64, 1]],
                    [
                        'if',
                        ['and', ['>=', argc, 3], ['!=', [call, "rt_variadic_f64p", first], 0]],
                        ['set!', f64_fold, [call, "rt_variadic_f64p", [loadx, val, ['i64->ptr', av], 1, 8, 0]]]
                    ],
                    [
                        while,
                        ['<', i, argc],
                        [
                            'let',
                            [[elem, val, [loadx, val, ['i64->ptr', av], i, 8, 0]]],
                            [
                                'if',
                                ['and', ['!=', f64_fold, 0], ['==', [call, "rt_variadic_f64p", elem], 0]],
                                [progn, ['call-void', "rt_err_expects", [data, "rt_d_ef_f64"], ['val->i64', elem]], [ret, [nil]]]
                            ],
                            ['set!', acc, [call, "rt_sub2", acc, elem]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret, acc]
                ]
            ]
        ],
        [
            routine,
            "rt_add2_fold",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['and', ['!=', [call, "rt_variadic_f64p", a], 0], ['==', [call, "rt_variadic_f64p", b], 0]],
                [progn, ['call-void', "rt_err_expects", [data, "rt_d_ef_f64"], ['val->i64', b]], [ret, [nil]]]
            ],
            [tailcall, "rt_add2", a, b]
        ],
        [
            routine,
            "rt_sub2_fold",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['and', ['!=', [call, "rt_variadic_f64p", a], 0], ['==', [call, "rt_variadic_f64p", b], 0]],
                [progn, ['call-void', "rt_err_expects", [data, "rt_d_ef_f64"], ['val->i64', b]], [ret, [nil]]]
            ],
            [tailcall, "rt_sub2", a, b]
        ],
        [
            routine,
            "rt_mul2_fold",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['and', ['!=', [call, "rt_variadic_f64p", a], 0], ['==', [call, "rt_variadic_f64p", b], 0]],
                [progn, ['call-void', "rt_err_expects", [data, "rt_d_ef_f64"], ['val->i64', b]], [ret, [nil]]]
            ],
            [tailcall, "rt_mul2", a, b]
        ]
    ].

%% Returns M4a core pair/list routines (cons, car, cdr, length, nth, elt, reverse, list, append, equal).
xa_air_rt_core_list_routines() ->
    [
        [
            routine,
            "rt_cons_slow",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[p, i64, [call, "rt_alloc", 24]], [pp, ptr, ['i64->ptr', p]]],
                [store, i64, pp, 0, 6152],
                [store, val, pp, 8, a],
                [store, val, pp, 16, b],
                [ret, ['i64->val', ['or', p, 1]]]
            ]
        ],
        [
            routine,
            "rt_b_cons",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[cur, i64, ['hp-get']], [nxt, i64, ['+', cur, 24]]],
                [
                    'if',
                    ['u<=', nxt, ['hl-get']],
                    [
                        progn,
                        ['hp-set', nxt],
                        [
                            'let',
                            [[pp, ptr, ['i64->ptr', cur]]],
                            [store, i64, pp, 0, 6152],
                            [store, val, pp, 8, a],
                            [store, val, pp, 16, b],
                            [ret, ['i64->val', ['or', cur, 1]]]
                        ]
                    ],
                    [tailcall, "rt_cons_slow", a, b]
                ]
            ]
        ],
        [
            routine,
            "rt_b_car",
            [[p, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', p]]],
                ['if', ['==', w, 7], [ret, [nil]]],
                ['if', ['!=', ['and', w, 7], 1], [tailcall, "rt_err_pair_val"]],
                [ret, [load, val, ['i64->ptr', ['-', w, 1]], 8]]
            ]
        ],
        [
            routine,
            "rt_b_cdr",
            [[p, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', p]]],
                ['if', ['==', w, 7], [ret, [nil]]],
                ['if', ['!=', ['and', w, 7], 1], [tailcall, "rt_err_pair_val"]],
                [ret, [load, val, ['i64->ptr', ['-', w, 1]], 16]]
            ]
        ],
        [
            routine,
            "rt_b_length",
            [[v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 2], [ret, ['fix-word', [shl, [load, i64, ['i64->ptr', ['-', w, 2]], 8], 3]]]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let*',
                        [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]], [sub, i64, ['and', hdr, 248]]],
                        ['if', ['==', sub, 104], [ret, ['fix-word', [shl, [load, i64, ['i64->ptr', ['-', w, 5]], 8], 3]]]],
                        ['if', ['or', ['==', sub, 120], ['==', sub, 152]], [ret, ['fix-word', ['-', [shr, hdr, 8], 8]]]]
                    ]
                ],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_length_slow", v]],
                [
                    'let',
                    [[cur, i64, w], [cnt, i64, 0]],
                    [
                        while,
                        ['==', ['and', cur, 7], 1],
                        ['set!', cnt, ['+', cnt, 1]],
                        ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]]
                    ],
                    [ret, ['fix-word', [shl, cnt, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_length_slow",
            [[v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[cur, i64, ['val->i64', v]], [cnt, i64, 0]],
                [
                    while,
                    ['==', ['and', cur, 7], 1],
                    ['set!', cnt, ['+', cnt, 1]],
                    ['if', ['==', ['and', cnt, 63], 0], ['call-void', "rt_sb_charge", 1]],
                    ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]]
                ],
                [ret, ['fix-word', [shl, cnt, 3]]]
            ]
        ],
        [
            routine,
            "rt_b_nth",
            [[idx, val], [lst, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wi, i64, ['val->i64', idx]]],
                [
                    'if',
                    ['or', ['!=', ['and', wi, 7], 0], ['==', ['tc-load', sandbox], 2]],
                    [tailcall, "rt_nth_slow", idx, lst]
                ],
                [
                    'let',
                    [[i, i64, [sar, wi, 3]], [cur, i64, ['val->i64', lst]]],
                    ['if', ['<', i, 0], [ret, [nil]]],
                    [
                        while,
                        ['>', i, 0],
                        ['if', ['!=', ['and', cur, 7], 1], [ret, [nil]]],
                        ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                        ['set!', i, ['-', i, 1]]
                    ],
                    ['if', ['==', ['and', cur, 7], 1], [ret, [load, val, ['i64->ptr', ['-', cur, 1]], 8]]],
                    [ret, [nil]]
                ]
            ]
        ],
        [
            routine,
            "rt_nth_slow",
            [[idx, val], [lst, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wi, i64, ['val->i64', idx]]],
                ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[i, i64, [sar, wi, 3]], [cur, i64, ['val->i64', lst]]],
                    ['if', ['<', i, 0], [ret, [nil]]],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        [
                            while,
                            ['and', ['>', i, 0], ['==', ['and', cur, 7], 1]],
                            ['if', ['==', ['and', i, 63], 0], ['call-void', "rt_sb_charge", 1]],
                            ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                            ['set!', i, ['-', i, 1]]
                        ],
                        [
                            while,
                            ['and', ['>', i, 0], ['==', ['and', cur, 7], 1]],
                            ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]],
                            ['set!', i, ['-', i, 1]]
                        ]
                    ],
                    ['if', ['==', ['and', cur, 7], 1], [ret, [load, val, ['i64->ptr', ['-', cur, 1]], 8]], [ret, [nil]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_elt",
            [[col, val], [idx, val]],
            '->',
            [val],
            [
                'if',
                ['!=', ['and', ['val->i64', idx], 7], 0],
                [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
            ],
            [
                'let*',
                [[w, i64, ['val->i64', col]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_string_ref", col, idx]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]]],
                        ['if', ['==', ['and', hdr, 248], 104], [tailcall, "rt_b_vec_ref", col, idx]]
                    ]
                ],
                [tailcall, "rt_b_nth", idx, col]
            ]
        ],
        [
            routine,
            "rt_reverse_slow",
            [[lst, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_reverse_onto", lst, [nil]]
        ],
        [
            routine,
            "rt_reverse_onto",
            [[lst, val], [acc, val]],
            '->',
            [val],
            [
                'let',
                [[cur, val, lst], [out, val, acc], [sb, i64, ['tc-load', sandbox]]],
                ['if', ['==', sb, 2], ['call-void', "rt_sandbox_tick"]],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    ['if', ['==', sb, 2], ['call-void', "rt_sandbox_tick"]],
                    [
                        'let',
                        [
                            [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]],
                            [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                        ],
                        ['set!', out, [call, "rt_b_cons", hd, out]],
                        ['set!', cur, tl]
                    ]
                ],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_b_reverse",
            [[lst, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_reverse_onto", lst, [nil]]],
            [
                'let',
                [[c, i64, ['val->i64', lst]]],
                ['if', ['!=', ['and', ['-', c, 1], 7], 0], [ret, [nil]]],
                [
                    'let*',
                    [[cur0, i64, ['hp-get']], [nxt0, i64, ['+', cur0, 24]]],
                    ['if', ['u>', nxt0, ['hl-get']], [tailcall, "rt_reverse_onto", lst, [nil]]],
                    ['hp-set', nxt0],
                    [store, i64, ['i64->ptr', cur0], 0, 6152],
                    [store, val, ['i64->ptr', cur0], 8, [load, val, ['i64->ptr', c], 7]],
                    [store, i64, ['i64->ptr', cur0], 16, 7]
                ],
                ['set!', c, ['val->i64', [load, val, ['i64->ptr', c], 15]]],
                [
                    while,
                    ['==', ['and', ['-', c, 1], 7], 0],
                    [
                        'let*',
                        [[cur, i64, ['hp-get']], [nxt, i64, ['+', cur, 24]]],
                        [
                            'if',
                            ['u>', nxt, ['hl-get']],
                            [tailcall, "rt_reverse_onto", ['i64->val', c], ['i64->val', ['-', cur, 23]]]
                        ],
                        ['hp-set', nxt],
                        [store, i64, ['i64->ptr', cur], 0, 6152],
                        [store, val, ['i64->ptr', cur], 8, [load, val, ['i64->ptr', c], 7]],
                        [store, i64, ['i64->ptr', cur], 16, ['-', cur, 23]],
                        ['set!', c, ['val->i64', [load, val, ['i64->ptr', c], 15]]]
                    ]
                ],
                [ret, ['i64->val', ['-', ['hp-get'], 23]]]
            ]
        ],
        [
            routine,
            "rt_b_list",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['<=', argc, 0], [ret, [nil]]],
            [
                'if',
                ['<=', argc, 33554432],
                [
                    'let*',
                    [[totb, i64, ['*', argc, 24]], [hp0, i64, ['hp-get']], [nxt, i64, ['+', hp0, totb]]],
                    [
                        'if',
                        ['u<=', nxt, ['hl-get']],
                        [
                            progn,
                            ['hp-set', nxt],
                            [
                                'let',
                                [[wp, i64, hp0], [av, i64, ['ptr->i64', argv]], [last, i64, ['-', argc, 1]], [i, i64, 0]],
                                [
                                    while,
                                    ['<', i, last],
                                    [
                                        'let',
                                        [[nwp, i64, ['+', wp, 24]]],
                                        [store, i64, ['i64->ptr', wp], 0, 6152],
                                        [store, val, ['i64->ptr', wp], 8, [loadx, val, ['i64->ptr', av], i, 8, 0]],
                                        [store, i64, ['i64->ptr', wp], 16, ['or', nwp, 1]],
                                        ['set!', wp, nwp],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', wp], 0, 6152],
                                [store, val, ['i64->ptr', wp], 8, [loadx, val, ['i64->ptr', av], last, 8, 0]],
                                [store, i64, ['i64->ptr', wp], 16, 7],
                                [ret, ['i64->val', ['or', hp0, 1]]]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_variadic_list", [nil], argc, ['ptr->i64', argv]]
        ],
        [
            routine,
            "rt_variadic_list",
            [[args, val], [argc, i64], [argv, i64]],
            '->',
            [val],
            [
                'let',
                [[av, i64, argv], [acc, val, [nil]], [i, i64, ['-', argc, 1]]],
                [
                    while,
                    ['>=', i, 0],
                    [
                        'let',
                        [[elem, val, [call, "rt_variadic_arg", args, av, i]]],
                        ['set!', acc, [call, "rt_b_cons", elem, acc]],
                        ['set!', i, ['-', i, 1]]
                    ]
                ],
                [ret, acc]
            ]
        ],
        [
            routine,
            "rt_b_append",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [tailcall, "rt_variadic_append", [nil], argc, ['ptr->i64', argv]]
        ],
        [
            routine,
            "rt_variadic_append",
            [[args, val], [argc, i64], [argv, i64]],
            '->',
            [val],
            ['if', ['<=', argc, 0], [ret, [nil]]],
            ['if', ['==', argc, 1], [ret, [call, "rt_variadic_arg", args, argv, 0]]],
            [
                'let',
                [[av, i64, argv], [lim, i64, ['-', argc, 1]]],
                [
                    'if',
                    ['and', ['==', ['val->i64', args], 7], ['!=', ['tc-load', sandbox], 2]],
                    [
                        'let',
                        [[n, i64, 0], [i0, i64, 0]],
                        [
                            while,
                            ['and', ['<', i0, lim], ['<=', n, 33554432]],
                            [
                                'let',
                                [[c0, i64, ['val->i64', [loadx, val, ['i64->ptr', av], i0, 8, 0]]]],
                                [
                                    while,
                                    ['and', ['==', ['and', c0, 7], 1], ['<=', n, 33554432]],
                                    ['set!', n, ['+', n, 1]],
                                    ['set!', c0, ['val->i64', [load, val, ['i64->ptr', ['-', c0, 1]], 16]]]
                                ]
                            ],
                            ['set!', i0, ['+', i0, 1]]
                        ],
                        ['if', ['==', n, 0], [ret, [loadx, val, ['i64->ptr', av], lim, 8, 0]]],
                        [
                            'if',
                            ['<=', n, 33554432],
                            [
                                'let*',
                                [
                                    [totb, i64, ['*', n, 24]],
                                    [hp0, i64, ['hp-get']],
                                    [hlim, i64, ['hl-get']],
                                    [nxt, i64, ['+', hp0, totb]]
                                ],
                                [
                                    'if',
                                    ['and', ['u>=', nxt, hp0], ['u<=', nxt, hlim]],
                                    [
                                        progn,
                                        ['hp-set', nxt],
                                        [
                                            'let',
                                            [[wp, i64, hp0], [i1, i64, 0]],
                                            [
                                                while,
                                                ['<', i1, lim],
                                                [
                                                    'let',
                                                    [[c1, i64, ['val->i64', [loadx, val, ['i64->ptr', av], i1, 8, 0]]]],
                                                    [
                                                        while,
                                                        ['==', ['and', c1, 7], 1],
                                                        [
                                                            'let*',
                                                            [
                                                                [cp, ptr, ['i64->ptr', ['-', c1, 1]]],
                                                                [hd, val, [load, val, cp, 8]],
                                                                [tl, i64, ['val->i64', [load, val, cp, 16]]],
                                                                [wpp, ptr, ['i64->ptr', wp]],
                                                                [nwp, i64, ['+', wp, 24]]
                                                            ],
                                                            [store, i64, wpp, 0, 6152],
                                                            [store, val, wpp, 8, hd],
                                                            [store, val, wpp, 16, ['i64->val', ['or', nwp, 1]]],
                                                            ['set!', wp, nwp],
                                                            ['set!', c1, tl]
                                                        ]
                                                    ]
                                                ],
                                                ['set!', i1, ['+', i1, 1]]
                                            ],
                                            [store, val, ['i64->ptr', ['-', wp, 24]], 16, [loadx, val, ['i64->ptr', av], lim, 8, 0]],
                                            [ret, ['i64->val', ['or', hp0, 1]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [[head, val, [nil]], [tail, val, [nil]], [i, i64, 0]],
                    [
                        'if',
                        ['!=', ['val->i64', args], 7],
                        [
                            'let',
                            [[j, i64, ['-', lim, 1]]],
                            [
                                while,
                                ['>=', j, 0],
                                [
                                    'let',
                                    [[arg, val, [call, "rt_variadic_arg", args, av, j]]],
                                    [
                                        'if',
                                        ['and', ['!=', ['val->i64', arg], 7], ['!=', ['and', ['val->i64', arg], 7], 1]],
                                        [
                                            progn,
                                            [
                                                'call-void',
                                                "rt_fatal_str",
                                                [
                                                    call,
                                                    "rt_str_append2",
                                                    [call, "rt_str_append2", [data, "rt_d_msg_append_arg"], [call, "rt_type_name", arg]],
                                                    [data, "rt_d_nl"]
                                                ]
                                            ],
                                            [ret, [nil]]
                                        ]
                                    ]
                                ],
                                ['set!', j, ['-', j, 1]]
                            ]
                        ]
                    ],
                    [
                        while,
                        ['<', i, lim],
                        [
                            'let',
                            [[cur, val, [call, "rt_variadic_arg", args, av, i]]],
                            [
                                while,
                                ['==', ['and', ['val->i64', cur], 7], 1],
                                [
                                    'let*',
                                    [
                                        [cp, i64, ['-', ['val->i64', cur], 1]],
                                        [hd, val, [load, val, ['i64->ptr', cp], 8]],
                                        [nxt, val, [load, val, ['i64->ptr', cp], 16]],
                                        [node, val, [call, "rt_b_cons", hd, [nil]]]
                                    ],
                                    [
                                        'if',
                                        ['==', ['val->i64', tail], 7],
                                        [progn, ['set!', head, node], ['set!', tail, node]],
                                        [
                                            'let',
                                            [[slot, i64, ['+', ['-', ['val->i64', tail], 1], 16]]],
                                            [store, val, ['i64->ptr', slot], 0, node],
                                            ['call-void', "rt_rem_slot", slot, ['val->i64', node]],
                                            ['set!', tail, node]
                                        ]
                                    ],
                                    ['set!', cur, nxt]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [
                        'let',
                        [[last, val, [call, "rt_variadic_arg", args, av, lim]]],
                        [
                            'if',
                            ['==', ['val->i64', tail], 7],
                            [ret, last],
                            [
                                'let',
                                [[slot, i64, ['+', ['-', ['val->i64', tail], 1], 16]]],
                                [store, val, ['i64->ptr', slot], 0, last],
                                ['call-void', "rt_rem_slot", slot, ['val->i64', last]],
                                [ret, head]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_core_eq_self_kind",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 1], [ret, 2]],
                ['if', ['!=', tg, 5], [ret, 0]],
                [
                    'let',
                    [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                    ['if', ['or', ['==', sub, 216], ['==', sub, 56], ['==', sub, 88], ['==', sub, 120]], [ret, 1]],
                    ['if', ['==', sub, 104], [ret, 2]],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_core_nan_cand",
            [[w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 1], [ret, 1]],
                ['if', ['!=', tg, 5], [ret, 0]],
                [
                    'let*',
                    [[op, ptr, ['i64->ptr', ['-', w, 5]]], [sub, i64, ['and', [load, i64, op, 0], 248]]],
                    [
                        'if',
                        ['==', sub, 216],
                        ['let', [[fv, f64, [load, f64, op, 8]]], [ret, ['if', ['f-ord', fv, fv], 0, 2]]]
                    ],
                    ['if', ['or', ['==', sub, 56], ['==', sub, 88], ['==', sub, 104], ['==', sub, 120]], [ret, 1]],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_core_has_nan",
            [[root_w, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [v_ptr, i64, ['ptr->i64', [alloca, 512]]],
                    [s_ptr, i64, ['ptr->i64', [alloca, 512]]],
                    [v_cap, i64, 64],
                    [v_len, i64, 0],
                    [s_cap, i64, 64],
                    [s_len, i64, 0],
                    [cur, i64, root_w],
                    [res, i64, 0],
                    [zi, i64, 0]
                ],
                [while, ['<', zi, 64], [storex, i64, ['i64->ptr', v_ptr], zi, 8, 0, 0], ['set!', zi, ['+', zi, 1]]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'if',
                        ['==', cur, 0],
                        [
                            progn,
                            ['if', ['==', s_len, 0], [break]],
                            ['set!', s_len, ['-', s_len, 1]],
                            ['set!', cur, [loadx, i64, ['i64->ptr', s_ptr], s_len, 8, 0]]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [mask, i64, ['-', v_cap, 1]],
                            [hk, i64, [shr, cur, 3]],
                            [idx, i64, ['and', ['*', ['xor', hk, [shr, hk, 30]], -7046029254386353131], mask]],
                            [seen, i64, 0]
                        ],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let',
                                [[ek, i64, [loadx, i64, ['i64->ptr', v_ptr], idx, 8, 0]]],
                                ['if', ['==', ek, cur], [progn, ['set!', seen, 1], [break]]],
                                ['if', ['==', ek, 0], [break]],
                                ['set!', idx, ['and', ['+', idx, 1], mask]]
                            ]
                        ],
                        ['if', ['!=', seen, 0], [progn, ['set!', cur, 0], [continue]]],
                        [
                            'if',
                            ['>=', [shl, v_len, 1], v_cap],
                            [
                                'let*',
                                [
                                    [ncap, i64, ['if', ['==', v_cap, 64], 512, [shl, v_cap, 1]]],
                                    [nbytes, i64, [shl, ncap, 3]],
                                    [nv, i64, [sys, mmap, 0, nbytes, 3, 34, -1, 0]]
                                ],
                                ['if', ['or', ['<=', nv, 0], ['u>', nv, -4096]], [progn, ['set!', res, 4], [break]]],
                                [
                                    'let',
                                    [[nmask, i64, ['-', ncap, 1]], [ri, i64, 0]],
                                    [
                                        while,
                                        ['<', ri, v_cap],
                                        [
                                            'let',
                                            [[ek, i64, [loadx, i64, ['i64->ptr', v_ptr], ri, 8, 0]]],
                                            [
                                                'if',
                                                ['!=', ek, 0],
                                                [
                                                    'let*',
                                                    [
                                                        [rk, i64, [shr, ek, 3]],
                                                        [rj, i64, ['and', ['*', ['xor', rk, [shr, rk, 30]], -7046029254386353131], nmask]]
                                                    ],
                                                    [
                                                        while,
                                                        ['!=', [loadx, i64, ['i64->ptr', nv], rj, 8, 0], 0],
                                                        ['set!', rj, ['and', ['+', rj, 1], nmask]]
                                                    ],
                                                    [storex, i64, ['i64->ptr', nv], rj, 8, 0, ek]
                                                ]
                                            ]
                                        ],
                                        ['set!', ri, ['+', ri, 1]]
                                    ],
                                    ['if', ['!=', v_cap, 64], ['sys-void', munmap, v_ptr, [shl, v_cap, 3]]],
                                    ['set!', v_ptr, nv],
                                    ['set!', v_cap, ncap],
                                    ['set!', idx, ['and', ['*', ['xor', hk, [shr, hk, 30]], -7046029254386353131], nmask]],
                                    [
                                        while,
                                        ['!=', [loadx, i64, ['i64->ptr', v_ptr], idx, 8, 0], 0],
                                        ['set!', idx, ['and', ['+', idx, 1], nmask]]
                                    ]
                                ]
                            ]
                        ],
                        [storex, i64, ['i64->ptr', v_ptr], idx, 8, 0, cur],
                        ['set!', v_len, ['+', v_len, 1]]
                    ],
                    [
                        'let',
                        [[tg, i64, ['and', cur, 7]]],
                        [
                            'if',
                            ['==', tg, 1],
                            [
                                'let*',
                                [
                                    [op, ptr, ['i64->ptr', ['-', cur, 1]]],
                                    [hd, i64, [load, i64, op, 8]],
                                    [tl, i64, [load, i64, op, 16]],
                                    [hc, i64, [call, "rt_core_nan_cand", hd]]
                                ],
                                ['if', ['==', hc, 2], [progn, ['set!', res, 1], [break]]],
                                [
                                    'if',
                                    ['==', hc, 1],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['>=', s_len, s_cap],
                                            [
                                                'let*',
                                                [
                                                    [ncap, i64, ['if', ['==', s_cap, 64], 512, [shl, s_cap, 1]]],
                                                    [ns, i64, [sys, mmap, 0, [shl, ncap, 3], 3, 34, -1, 0]]
                                                ],
                                                ['if', ['or', ['<=', ns, 0], ['u>', ns, -4096]], [progn, ['set!', res, 4], [break]]],
                                                [memcpy, ['i64->ptr', ns], ['i64->ptr', s_ptr], [shl, s_len, 3]],
                                                ['if', ['!=', s_cap, 64], ['sys-void', munmap, s_ptr, [shl, s_cap, 3]]],
                                                ['set!', s_ptr, ns],
                                                ['set!', s_cap, ncap]
                                            ]
                                        ],
                                        [storex, i64, ['i64->ptr', s_ptr], s_len, 8, 0, hd],
                                        ['set!', s_len, ['+', s_len, 1]]
                                    ]
                                ],
                                [
                                    'let',
                                    [[tc_c, i64, [call, "rt_core_nan_cand", tl]]],
                                    ['if', ['==', tc_c, 2], [progn, ['set!', res, 1], [break]]],
                                    ['if', ['==', tc_c, 1], [progn, ['set!', cur, tl], [continue]]]
                                ],
                                ['set!', cur, 0],
                                [continue]
                            ]
                        ],
                        [
                            'if',
                            ['==', tg, 5],
                            [
                                'let*',
                                [
                                    [op, ptr, ['i64->ptr', ['-', cur, 5]]],
                                    [hdr, i64, [load, i64, op, 0]],
                                    [sub, i64, ['and', hdr, 248]]
                                ],
                                [
                                    'if',
                                    ['==', sub, 216],
                                    [
                                        'let',
                                        [[fv, f64, [load, f64, op, 8]]],
                                        ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]],
                                        ['set!', cur, 0],
                                        [continue]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', sub, 56],
                                    [
                                        'let',
                                        [[n, i64, [load, i64, op, 8]], [k, i64, 0]],
                                        [
                                            while,
                                            ['<', k, n],
                                            [
                                                'let',
                                                [[fv, f64, [loadx, f64, op, k, 8, 16]]],
                                                ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]]
                                            ],
                                            ['set!', k, ['+', k, 1]]
                                        ],
                                        ['if', ['!=', res, 0], [break]],
                                        ['set!', cur, 0],
                                        [continue]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', sub, 88],
                                    [
                                        'let',
                                        [[n, i64, [load, i64, op, 8]], [k, i64, 0]],
                                        [
                                            while,
                                            ['<', k, n],
                                            [
                                                'let',
                                                [[fv, f64, ['f32->f64', [loadx, f32, op, k, 4, 16]]]],
                                                ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]]
                                            ],
                                            ['set!', k, ['+', k, 1]]
                                        ],
                                        ['if', ['!=', res, 0], [break]],
                                        ['set!', cur, 0],
                                        [continue]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', sub, 120],
                                    [
                                        'let',
                                        [[n, i64, [shr, ['-', [shr, hdr, 8], 16], 3]], [k, i64, 0]],
                                        [
                                            while,
                                            ['<', k, n],
                                            [
                                                'let',
                                                [[fv, f64, [loadx, f64, op, k, 8, 16]]],
                                                ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]]
                                            ],
                                            ['set!', k, ['+', k, 1]]
                                        ],
                                        ['if', ['!=', res, 0], [break]],
                                        ['set!', cur, 0],
                                        [continue]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', sub, 104],
                                    [
                                        'let',
                                        [[n, i64, [load, i64, op, 8]], [k, i64, 0]],
                                        [
                                            while,
                                            ['<', k, n],
                                            [
                                                'let*',
                                                [[el, i64, [loadx, i64, op, k, 8, 16]], [ec, i64, [call, "rt_core_nan_cand", el]]],
                                                ['if', ['==', ec, 2], [progn, ['set!', res, 1], [break]]],
                                                [
                                                    'if',
                                                    ['==', ec, 1],
                                                    [
                                                        progn,
                                                        [
                                                            'if',
                                                            ['>=', s_len, s_cap],
                                                            [
                                                                'let*',
                                                                [
                                                                    [ncap, i64, ['if', ['==', s_cap, 64], 512, [shl, s_cap, 1]]],
                                                                    [ns, i64, [sys, mmap, 0, [shl, ncap, 3], 3, 34, -1, 0]]
                                                                ],
                                                                ['if', ['or', ['<=', ns, 0], ['u>', ns, -4096]], [progn, ['set!', res, 4], [break]]],
                                                                [memcpy, ['i64->ptr', ns], ['i64->ptr', s_ptr], [shl, s_len, 3]],
                                                                ['if', ['!=', s_cap, 64], ['sys-void', munmap, s_ptr, [shl, s_cap, 3]]],
                                                                ['set!', s_ptr, ns],
                                                                ['set!', s_cap, ncap]
                                                            ]
                                                        ],
                                                        [storex, i64, ['i64->ptr', s_ptr], s_len, 8, 0, el],
                                                        ['set!', s_len, ['+', s_len, 1]]
                                                    ]
                                                ]
                                            ],
                                            ['set!', k, ['+', k, 1]]
                                        ],
                                        ['if', ['!=', res, 0], [break]],
                                        ['set!', cur, 0],
                                        [continue]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', cur, 0]
                    ]
                ],
                ['if', ['!=', v_cap, 64], ['sys-void', munmap, v_ptr, [shl, v_cap, 3]]],
                ['if', ['!=', s_cap, 64], ['sys-void', munmap, s_ptr, [shl, s_cap, 3]]],
                ['if', ['==', res, 4], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]],
                [ret, res]
            ]
        ],
        [
            routine,
            "rt_equal_bool",
            [[a, val], [b, val]],
            '->',
            [i64],
            [
                'let',
                [[ca, val, a], [cb, val, b]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[wa, i64, ['val->i64', ca]], [wb, i64, ['val->i64', cb]]],
                        [
                            'if',
                            ['==', wa, wb],
                            [
                                'let',
                                [[t0, i64, ['and', wa, 7]]],
                                ['if', ['and', ['!=', t0, 1], ['!=', t0, 5]], [ret, 1]],
                                [
                                    'let',
                                    [[sk, i64, [call, "rt_core_eq_self_kind", wa]]],
                                    ['if', ['==', sk, 0], [ret, 1]],
                                    ['if', ['==', sk, 2], [ret, ['if', ['==', [call, "rt_core_has_nan", wa], 0], 1, 0]]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[ta, i64, ['and', wa, 7]], [tb, i64, ['and', wb, 7]]],
                            ['if', ['!=', ta, tb], [ret, 0]],
                            [
                                'if',
                                ['==', ta, 2],
                                [
                                    'let*',
                                    [
                                        [oa, i64, ['-', wa, 2]],
                                        [ob, i64, ['-', wb, 2]],
                                        [la, i64, [load, i64, ['i64->ptr', oa], 8]],
                                        [lb, i64, [load, i64, ['i64->ptr', ob], 8]]
                                    ],
                                    ['if', ['!=', la, lb], [ret, 0]],
                                    [
                                        'let',
                                        [[pa, i64, ['+', oa, 16]], [pb, i64, ['+', ob, 16]], [k, i64, 0]],
                                        [
                                            'if',
                                            ['>=', la, 8],
                                            [
                                                progn,
                                                [
                                                    while,
                                                    ['<=', ['+', k, 8], la],
                                                    [
                                                        'if',
                                                        ['!=', [load, i64, ['i64->ptr', ['+', pa, k]], 0], [load, i64, ['i64->ptr', ['+', pb, k]], 0]],
                                                        [ret, 0]
                                                    ],
                                                    ['set!', k, ['+', k, 8]]
                                                ],
                                                [
                                                    'if',
                                                    [
                                                        '!=',
                                                        [load, i64, ['i64->ptr', ['+', pa, ['-', la, 8]]], 0],
                                                        [load, i64, ['i64->ptr', ['+', pb, ['-', la, 8]]], 0]
                                                    ],
                                                    [ret, 0]
                                                ],
                                                [ret, 1]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['>=', la, 4],
                                            [
                                                progn,
                                                [
                                                    'if',
                                                    ['!=', [zext, i64, [load, i32, ['i64->ptr', pa], 0]], [zext, i64, [load, i32, ['i64->ptr', pb], 0]]],
                                                    [ret, 0]
                                                ],
                                                [
                                                    'if',
                                                    [
                                                        '!=',
                                                        [zext, i64, [load, i32, ['i64->ptr', ['+', pa, ['-', la, 4]]], 0]],
                                                        [zext, i64, [load, i32, ['i64->ptr', ['+', pb, ['-', la, 4]]], 0]]
                                                    ],
                                                    [ret, 0]
                                                ],
                                                [ret, 1]
                                            ]
                                        ],
                                        [
                                            while,
                                            ['<', k, la],
                                            [
                                                'let',
                                                [[ba, i8, [load, i8, ['i64->ptr', pa], k]], [bb, i8, [load, i8, ['i64->ptr', pb], k]]],
                                                ['if', ['!=', [zext, i64, ba], [zext, i64, bb]], [ret, 0]],
                                                ['set!', k, ['+', k, 1]]
                                            ]
                                        ]
                                    ],
                                    [ret, 1]
                                ]
                            ],
                            [
                                'if',
                                ['==', ta, 3],
                                [
                                    'let',
                                    [[sa, val, [call, "rt_b_symbol_to_string", ca]], [sb, val, [call, "rt_b_symbol_to_string", cb]]],
                                    [tailcall, "rt_equal_bool", sa, sb]
                                ]
                            ],
                            [
                                'if',
                                ['==', ta, 1],
                                [
                                    'let*',
                                    [
                                        [ha, val, [load, val, ['i64->ptr', ['-', wa, 1]], 8]],
                                        [hb, val, [load, val, ['i64->ptr', ['-', wb, 1]], 8]]
                                    ],
                                    ['if', ['==', [call, "rt_equal_bool", ha, hb], 0], [ret, 0]],
                                    ['set!', ca, [load, val, ['i64->ptr', ['-', ['val->i64', ca], 1]], 16]],
                                    ['set!', cb, [load, val, ['i64->ptr', ['-', ['val->i64', cb], 1]], 16]],
                                    [continue]
                                ]
                            ],
                            [
                                'if',
                                ['==', ta, 5],
                                [
                                    'let*',
                                    [
                                        [pa_i, i64, ['-', wa, 5]],
                                        [pb_i, i64, ['-', wb, 5]],
                                        [ha, i64, [load, i64, ['i64->ptr', pa_i], 0]],
                                        [hb, i64, [load, i64, ['i64->ptr', pb_i], 0]],
                                        [suba, i64, ['and', ha, 248]],
                                        [subb, i64, ['and', hb, 248]]
                                    ],
                                    ['if', ['!=', suba, subb], [ret, 0]],
                                    [
                                        'if',
                                        ['==', suba, 216],
                                        [ret, ['if', ['f==', [load, f64, ['i64->ptr', pa_i], 8], [load, f64, ['i64->ptr', pb_i], 8]], 1, 0]]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 56],
                                        [
                                            'let',
                                            [[la, i64, [load, i64, ['i64->ptr', pa_i], 8]], [lb, i64, [load, i64, ['i64->ptr', pb_i], 8]]],
                                            ['if', ['!=', la, lb], [ret, 0]],
                                            [
                                                'let',
                                                [[k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, la],
                                                    [
                                                        'if',
                                                        [
                                                            'not',
                                                            ['f==', [loadx, f64, ['i64->ptr', pa_i], k, 8, 16], [loadx, f64, ['i64->ptr', pb_i], k, 8, 16]]
                                                        ],
                                                        [ret, 0]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ],
                                                [ret, 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 88],
                                        [
                                            'let',
                                            [[la, i64, [load, i64, ['i64->ptr', pa_i], 8]], [lb, i64, [load, i64, ['i64->ptr', pb_i], 8]]],
                                            ['if', ['!=', la, lb], [ret, 0]],
                                            [
                                                'let',
                                                [[k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, la],
                                                    [
                                                        'if',
                                                        [
                                                            'not',
                                                            [
                                                                'f==',
                                                                ['f32->f64', [loadx, f32, ['i64->ptr', pa_i], k, 4, 16]],
                                                                ['f32->f64', [loadx, f32, ['i64->ptr', pb_i], k, 4, 16]]
                                                            ]
                                                        ],
                                                        [ret, 0]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ],
                                                [ret, 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', suba, 120],
                                        [
                                            progn,
                                            ['if', ['!=', ha, hb], [ret, 0]],
                                            [
                                                'let',
                                                [[s0a, val, [load, val, ['i64->ptr', pa_i], 8]], [s0b, val, [load, val, ['i64->ptr', pb_i], 8]]],
                                                [
                                                    'if',
                                                    ['!=', ['val->i64', s0a], ['val->i64', s0b]],
                                                    ['if', ['==', [call, "rt_equal_bool", s0a, s0b], 0], [ret, 0]]
                                                ]
                                            ],
                                            [
                                                'let',
                                                [[n, i64, [shr, ['-', [shr, ha, 8], 16], 3]], [k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, n],
                                                    [
                                                        'let',
                                                        [[pa_c, i64, ['-', ['val->i64', ca], 5]], [pb_c, i64, ['-', ['val->i64', cb], 5]]],
                                                        [
                                                            'if',
                                                            [
                                                                'not',
                                                                ['f==', [loadx, f64, ['i64->ptr', pa_c], k, 8, 16], [loadx, f64, ['i64->ptr', pb_c], k, 8, 16]]
                                                            ],
                                                            [ret, 0]
                                                        ]
                                                    ],
                                                    ['set!', k, ['+', k, 1]]
                                                ],
                                                [ret, 1]
                                            ]
                                        ]
                                    ],
                                    ['if', ['!=', suba, 104], [ret, 0]],
                                    [
                                        'let',
                                        [[la, i64, [load, i64, ['i64->ptr', pa_i], 8]], [lb, i64, [load, i64, ['i64->ptr', pb_i], 8]]],
                                        ['if', ['!=', la, lb], [ret, 0]],
                                        [
                                            'let',
                                            [[k, i64, 0]],
                                            [
                                                while,
                                                ['<', k, la],
                                                [
                                                    'let',
                                                    [
                                                        [ea, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', ca], 5]], k, 8, 16]],
                                                        [eb, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', cb], 5]], k, 8, 16]]
                                                    ],
                                                    ['if', ['==', [call, "rt_equal_bool", ea, eb], 0], [ret, 0]],
                                                    ['set!', k, ['+', k, 1]]
                                                ]
                                            ]
                                        ],
                                        [ret, 1]
                                    ]
                                ]
                            ],
                            [ret, 0]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_equal_slow",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [ret, ['if', ['!=', [call, "rt_equal_bool", a, b], 0], [true], [nil]]]
        ],
        [
            routine,
            "rt_b_equal",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['==', wa, wb],
                    [progn, ['if', ['!=', ['and', wa, 3], 1], [ret, [true]]], [tailcall, "rt_equal_slow", a, b]]
                ],
                ['if', ['!=', ['and', ['xor', wa, wb], 7], 0], [ret, [nil]]],
                [
                    'let',
                    [[ta, i64, ['and', wa, 7]]],
                    [
                        'if',
                        ['==', ta, 2],
                        [
                            progn,
                            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_equal_slow", a, b]],
                            [
                                'let',
                                [[la, i64, [load, i64, ['i64->ptr', wa], 6]]],
                                ['if', ['!=', la, [load, i64, ['i64->ptr', wb], 6]], [ret, [nil]]],
                                ['if', ['==', la, 0], [ret, [true]]],
                                [
                                    'if',
                                    ['u<=', la, 8],
                                    [
                                        'let',
                                        [
                                            [diff, i64, ['xor', [load, i64, ['i64->ptr', wa], 14], [load, i64, ['i64->ptr', wb], 14]]],
                                            [mask, i64, [shr, -1, [shl, ['-', 8, la], 3]]]
                                        ],
                                        [ret, ['if', ['==', ['and', diff, mask], 0], [true], [nil]]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['u<=', la, 16],
                                    [
                                        'let',
                                        [
                                            [d0, i64, ['xor', [load, i64, ['i64->ptr', wa], 14], [load, i64, ['i64->ptr', wb], 14]]],
                                            [
                                                d1,
                                                i64,
                                                ['xor', [load, i64, ['i64->ptr', ['+', wa, la]], 6], [load, i64, ['i64->ptr', ['+', wb, la]], 6]]
                                            ]
                                        ],
                                        [ret, ['if', ['==', ['or', d0, d1], 0], [true], [nil]]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['u<=', la, 32],
                                    [
                                        ret,
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', [load, i64, ['i64->ptr', wa], 14], [load, i64, ['i64->ptr', wb], 14]],
                                                ['==', [load, i64, ['i64->ptr', wa], 22], [load, i64, ['i64->ptr', wb], 22]],
                                                ['==', [load, i64, ['i64->ptr', ['+', wa, la]], -2], [load, i64, ['i64->ptr', ['+', wb, la]], -2]],
                                                ['==', [load, i64, ['i64->ptr', ['+', wa, la]], 6], [load, i64, ['i64->ptr', ['+', wb, la]], 6]]
                                            ],
                                            [true],
                                            [nil]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[k, i64, 0], [lim, i64, ['-', la, 8]]],
                                    [
                                        while,
                                        ['u<', k, lim],
                                        [
                                            'if',
                                            ['!=', [load, i64, ['i64->ptr', ['+', wa, k]], 14], [load, i64, ['i64->ptr', ['+', wb, k]], 14]],
                                            [ret, [nil]]
                                        ],
                                        ['set!', k, ['+', k, 8]]
                                    ],
                                    [
                                        ret,
                                        [
                                            'if',
                                            ['==', [load, i64, ['i64->ptr', ['+', wa, lim]], 14], [load, i64, ['i64->ptr', ['+', wb, lim]], 14]],
                                            [true],
                                            [nil]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['if', ['==', ['and', [shr, 98, ta], 1], 0], [ret, [nil]]],
                    [tailcall, "rt_equal_slow", a, b]
                ]
            ]
        ]
    ].

%% Returns M4a core string allocation, indexing, concatenation, downcasing, symbol interning, and number/string conversions.
xa_air_rt_core_str_routines() ->
    [
        [
            routine,
            "rt_str_alloc_slow",
            [[nbytes, i64], [totb, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[p, i64, [call, "rt_alloc", totb]], [pp, ptr, ['i64->ptr', p]]],
                [store, i64, pp, 0, ['or', [shl, totb, 8], 16]],
                [store, i64, pp, 8, nbytes],
                [store, i64, pp, ['-', totb, 8], 0],
                [ret, ['i64->val', ['or', p, 2]]]
            ]
        ],
        [
            routine,
            "rt_str_alloc",
            [[nbytes, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['u>', ['-', nbytes, 1], 67108863],
                [
                    'if',
                    ['==', nbytes, 0],
                    [ret, [data, "rt_d_empty"]],
                    ['if', ['<', nbytes, 0], [tailcall, "rt_prim_oob_val"], [tailcall, "rt_err_str_big_val"]]
                ]
            ],
            [
                'let*',
                [[totb, i64, ['and', ['+', nbytes, 24], -8]], [cur, i64, ['hp-get']], [nxt, i64, ['+', cur, totb]]],
                ['if', ['u>', nxt, ['hl-get']], [tailcall, "rt_str_alloc_slow", nbytes, totb]],
                ['hp-set', nxt],
                [
                    'let',
                    [[pp, ptr, ['i64->ptr', cur]]],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 16]],
                    [store, i64, pp, 8, nbytes],
                    [store, i64, ['i64->ptr', nxt], -8, 0],
                    [ret, ['i64->val', ['or', cur, 2]]]
                ]
            ]
        ],
        [
            routine,
            "rt_str_alloc_any",
            [[nbytes, i64]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['u<=', nbytes, 67108864], [tailcall, "rt_str_alloc", nbytes]],
            ['if', ['u>', nbytes, 536870888], [tailcall, "rt_prim_oob_val"]],
            [tailcall, "rt_str_alloc_slow", nbytes, ['and', ['+', nbytes, 24], -8]]
        ],
        [
            routine,
            "rt_b_string_length",
            [[s, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', w, 7], 2], [tailcall, "rt_err_not_str_val"]],
                [ret, ['fix-word', [shl, [load, i64, ['i64->ptr', w], 6], 3]]]
            ]
        ],
        [
            routine,
            "rt_b_char_code_at",
            [[s, val], [idx, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wi, i64, ['val->i64', idx]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]], [i, i64, [sar, wi, 3]]],
                    ['if', ['<', i, 0], ['set!', i, ['+', i, slen]]],
                    ['if', ['or', ['<', i, 0], ['>=', i, slen]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        'let',
                        [[b, i8, [load, i8, ['i64->ptr', ['-', ws, 2]], ['+', 16, i]]]],
                        [ret, ['fix-word', [shl, [zext, i64, b], 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_str_append2",
            [[a, val], [b, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                [
                    'or',
                    ['!=', ['and', ['or', ['xor', ['val->i64', a], 2], ['xor', ['val->i64', b], 2]], 7], 0],
                    ['==', ['tc-load', sandbox], 2]
                ],
                [tailcall, "rt_str_append2_slow", a, b]
            ],
            [
                'let',
                [
                    [la, i64, [load, i64, ['i64->ptr', ['val->i64', a]], 6]],
                    [lb, i64, [load, i64, ['i64->ptr', ['val->i64', b]], 6]]
                ],
                ['if', ['==', la, 0], [ret, b]],
                ['if', ['==', lb, 0], [ret, a]],
                [
                    'let*',
                    [[n, i64, ['+', la, lb]], [cur, i64, ['hp-get']], [nxt, i64, ['+', cur, ['and', ['+', n, 24], -8]]]],
                    [
                        'if',
                        ['or', ['u>', n, 67108864], ['u>', nxt, ['hl-get']]],
                        [tailcall, "rt_str_append2_slow", a, b]
                    ],
                    ['hp-set', nxt],
                    [store, i64, ['i64->ptr', nxt], -8, 0],
                    [store, i64, ['i64->ptr', cur], 0, ['or', [shl, ['-', nxt, cur], 8], 16]],
                    [store, i64, ['i64->ptr', cur], 8, n],
                    [
                        'if',
                        ['u<=', la, 16],
                        [
                            progn,
                            [
                                'if',
                                ['u<', la, 8],
                                [
                                    'if',
                                    ['u<', la, 4],
                                    [
                                        'if',
                                        ['u<', la, 2],
                                        [store, i8, ['i64->ptr', cur], 16, [load, i8, ['i64->ptr', ['val->i64', a]], 14]],
                                        [
                                            progn,
                                            [store, i16, ['i64->ptr', cur], 16, [load, i16, ['i64->ptr', ['val->i64', a]], 14]],
                                            [
                                                store,
                                                i16,
                                                ['i64->ptr', ['+', cur, la]],
                                                14,
                                                [load, i16, ['i64->ptr', ['+', ['val->i64', a], la]], 12]
                                            ]
                                        ]
                                    ],
                                    [
                                        progn,
                                        [store, i32, ['i64->ptr', cur], 16, [load, i32, ['i64->ptr', ['val->i64', a]], 14]],
                                        [
                                            store,
                                            i32,
                                            ['i64->ptr', ['+', cur, la]],
                                            12,
                                            [load, i32, ['i64->ptr', ['+', ['val->i64', a], la]], 10]
                                        ]
                                    ]
                                ],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', cur], 16, [load, i64, ['i64->ptr', ['val->i64', a]], 14]],
                                    [
                                        store,
                                        i64,
                                        ['i64->ptr', ['+', cur, la]],
                                        8,
                                        [load, i64, ['i64->ptr', ['+', ['val->i64', a], la]], 6]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[db, i64, ['+', cur, la]]],
                                [
                                    'if',
                                    ['u<=', lb, 16],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['u<', lb, 8],
                                            [
                                                'if',
                                                ['u<', lb, 4],
                                                [
                                                    'if',
                                                    ['u<', lb, 2],
                                                    [store, i8, ['i64->ptr', db], 16, [load, i8, ['i64->ptr', ['val->i64', b]], 14]],
                                                    [
                                                        progn,
                                                        [store, i16, ['i64->ptr', db], 16, [load, i16, ['i64->ptr', ['val->i64', b]], 14]],
                                                        [
                                                            store,
                                                            i16,
                                                            ['i64->ptr', ['+', db, lb]],
                                                            14,
                                                            [load, i16, ['i64->ptr', ['+', ['val->i64', b], lb]], 12]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    progn,
                                                    [store, i32, ['i64->ptr', db], 16, [load, i32, ['i64->ptr', ['val->i64', b]], 14]],
                                                    [
                                                        store,
                                                        i32,
                                                        ['i64->ptr', ['+', db, lb]],
                                                        12,
                                                        [load, i32, ['i64->ptr', ['+', ['val->i64', b], lb]], 10]
                                                    ]
                                                ]
                                            ],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', db], 16, [load, i64, ['i64->ptr', ['val->i64', b]], 14]],
                                                [
                                                    store,
                                                    i64,
                                                    ['i64->ptr', ['+', db, lb]],
                                                    8,
                                                    [load, i64, ['i64->ptr', ['+', ['val->i64', b], lb]], 6]
                                                ]
                                            ]
                                        ],
                                        [ret, ['i64->val', ['or', cur, 2]]]
                                    ]
                                ],
                                [tailcall, "rt_str_fill_at", cur, db, ['val->i64', b], lb]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['u<=', lb, 16],
                        [
                            'let',
                            [[db, i64, ['+', cur, la]]],
                            [
                                'if',
                                ['u<', lb, 8],
                                [
                                    'if',
                                    ['u<', lb, 4],
                                    [
                                        'if',
                                        ['u<', lb, 2],
                                        [store, i8, ['i64->ptr', db], 16, [load, i8, ['i64->ptr', ['val->i64', b]], 14]],
                                        [
                                            progn,
                                            [store, i16, ['i64->ptr', db], 16, [load, i16, ['i64->ptr', ['val->i64', b]], 14]],
                                            [
                                                store,
                                                i16,
                                                ['i64->ptr', ['+', db, lb]],
                                                14,
                                                [load, i16, ['i64->ptr', ['+', ['val->i64', b], lb]], 12]
                                            ]
                                        ]
                                    ],
                                    [
                                        progn,
                                        [store, i32, ['i64->ptr', db], 16, [load, i32, ['i64->ptr', ['val->i64', b]], 14]],
                                        [
                                            store,
                                            i32,
                                            ['i64->ptr', ['+', db, lb]],
                                            12,
                                            [load, i32, ['i64->ptr', ['+', ['val->i64', b], lb]], 10]
                                        ]
                                    ]
                                ],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', db], 16, [load, i64, ['i64->ptr', ['val->i64', b]], 14]],
                                    [
                                        store,
                                        i64,
                                        ['i64->ptr', ['+', db, lb]],
                                        8,
                                        [load, i64, ['i64->ptr', ['+', ['val->i64', b], lb]], 6]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_str_fill_at", cur, cur, ['val->i64', a], la]
                        ]
                    ],
                    [tailcall, "rt_str_fill2", cur, ['val->i64', a], la, ['val->i64', b], lb]
                ]
            ]
        ],
        [
            routine,
            "rt_str_fill2",
            [[dst, i64], [wa, i64], [la, i64], [wb, i64], [lb, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['u>=', la, 64],
                [memcpy, ['i64->ptr', ['+', dst, 16]], ['i64->ptr', ['+', wa, 14]], la],
                [
                    'let',
                    [[off, i64, 8], [lim, i64, ['-', la, 8]]],
                    [store, i64, ['i64->ptr', dst], 16, [load, i64, ['i64->ptr', wa], 14]],
                    [store, i64, ['i64->ptr', ['+', dst, la]], 8, [load, i64, ['i64->ptr', ['+', wa, la]], 6]],
                    [
                        while,
                        ['u<', off, lim],
                        [store, i64, ['i64->ptr', ['+', dst, off]], 16, [load, i64, ['i64->ptr', ['+', wa, off]], 14]],
                        ['set!', off, ['+', off, 8]]
                    ]
                ]
            ],
            [tailcall, "rt_str_fill_at", dst, ['+', dst, la], wb, lb]
        ],
        [
            routine,
            "rt_str_append2_slow",
            [[a, val], [b, val]],
            '->',
            [val],
            [
                'let',
                [[wa, i64, ['val->i64', a]], [wb, i64, ['val->i64', b]]],
                [
                    'if',
                    ['or', ['!=', ['and', wa, 7], 2], ['!=', ['and', wb, 7], 2]],
                    [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                ],
                [
                    'let',
                    [
                        [la, i64, [load, i64, ['i64->ptr', ['-', wa, 2]], 8]],
                        [lb, i64, [load, i64, ['i64->ptr', ['-', wb, 2]], 8]]
                    ],
                    ['if', ['==', la, 0], [progn, ['call-void', "rt_sb_charge", 1], [ret, b]]],
                    ['if', ['==', lb, 0], [progn, ['call-void', "rt_sb_charge", 1], [ret, a]]],
                    ['call-void', "rt_sb_charge", ['+', 1, [shr, ['+', la, lb], 6]]],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", ['+', la, lb]]],
                            [oo, i64, ['-', ['val->i64', out], 2]],
                            [oa, i64, ['-', ['val->i64', a], 2]],
                            [ob, i64, ['-', ['val->i64', b], 2]]
                        ],
                        [
                            'if',
                            ['<', la, 64],
                            [
                                'let',
                                [[da, ptr, ['i64->ptr', ['+', oo, 16]]], [sa, ptr, ['i64->ptr', ['+', oa, 16]]], [k, i64, 0]],
                                [while, ['<=', ['+', k, 8], la], [store, i64, da, k, [load, i64, sa, k]], ['set!', k, ['+', k, 8]]],
                                [while, ['<', k, la], [store, i8, da, k, [load, i8, sa, k]], ['set!', k, ['+', k, 1]]]
                            ],
                            [memcpy, ['i64->ptr', ['+', oo, 16]], ['i64->ptr', ['+', oa, 16]], la]
                        ],
                        [
                            'if',
                            ['<', lb, 64],
                            [
                                'let',
                                [
                                    [db, ptr, ['i64->ptr', ['+', ['+', oo, 16], la]]],
                                    [sb, ptr, ['i64->ptr', ['+', ob, 16]]],
                                    [k, i64, 0]
                                ],
                                [while, ['<=', ['+', k, 8], lb], [store, i64, db, k, [load, i64, sb, k]], ['set!', k, ['+', k, 8]]],
                                [while, ['<', k, lb], [store, i8, db, k, [load, i8, sb, k]], ['set!', k, ['+', k, 1]]]
                            ],
                            [memcpy, ['i64->ptr', ['+', ['+', oo, 16], la]], ['i64->ptr', ['+', ob, 16]], lb]
                        ],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_append",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [tailcall, "rt_variadic_string_append", [nil], argc, ['ptr->i64', argv]]
            ],
            [
                'let',
                [[tot, i64, 0], [i, i64, 0]],
                [
                    while,
                    ['<', i, argc],
                    [
                        'let',
                        [[ws, i64, ['val->i64', [loadx, val, argv, i, 8, 0]]]],
                        [
                            'if',
                            ['!=', ['and', ws, 7], 2],
                            [tailcall, "rt_variadic_string_append", [nil], argc, ['ptr->i64', argv]]
                        ],
                        ['set!', tot, ['+', tot, [load, i64, ['i64->ptr', ws], 6]]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['if', ['==', tot, 0], [ret, [data, "rt_d_empty"]]],
                [
                    'let*',
                    [[cur, i64, ['hp-get']], [nxt, i64, ['+', cur, ['and', ['+', tot, 24], -8]]]],
                    [
                        'if',
                        ['or', ['u>', tot, 67108864], ['u>', nxt, ['hl-get']]],
                        [tailcall, "rt_variadic_string_append", [nil], argc, ['ptr->i64', argv]]
                    ],
                    ['hp-set', nxt],
                    [store, i64, ['i64->ptr', nxt], -8, 0],
                    [store, i64, ['i64->ptr', cur], 0, ['or', [shl, ['-', nxt, cur], 8], 16]],
                    [store, i64, ['i64->ptr', cur], 8, tot],
                    [tailcall, "rt_str_append_fill", cur, argc, ['ptr->i64', argv]]
                ]
            ]
        ],
        [
            routine,
            "rt_str_append_fill",
            [[dst, i64], [argc, i64], [argv, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[dw, i64, dst], [i, i64, 0]],
                [
                    while,
                    ['<', i, argc],
                    [
                        'let*',
                        [
                            [ws, i64, ['val->i64', [loadx, val, ['i64->ptr', argv], i, 8, 0]]],
                            [n, i64, [load, i64, ['i64->ptr', ws], 6]]
                        ],
                        [
                            'if',
                            ['!=', n, 0],
                            [
                                'if',
                                ['u<=', n, 16],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['u<', n, 8],
                                        [
                                            'if',
                                            ['u<', n, 4],
                                            [
                                                'if',
                                                ['u<', n, 2],
                                                [store, i8, ['i64->ptr', dw], 16, [load, i8, ['i64->ptr', ws], 14]],
                                                [
                                                    progn,
                                                    [store, i16, ['i64->ptr', dw], 16, [load, i16, ['i64->ptr', ws], 14]],
                                                    [store, i16, ['i64->ptr', ['+', dw, n]], 14, [load, i16, ['i64->ptr', ['+', ws, n]], 12]]
                                                ]
                                            ],
                                            [
                                                progn,
                                                [store, i32, ['i64->ptr', dw], 16, [load, i32, ['i64->ptr', ws], 14]],
                                                [store, i32, ['i64->ptr', ['+', dw, n]], 12, [load, i32, ['i64->ptr', ['+', ws, n]], 10]]
                                            ]
                                        ],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', dw], 16, [load, i64, ['i64->ptr', ws], 14]],
                                            [store, i64, ['i64->ptr', ['+', dw, n]], 8, [load, i64, ['i64->ptr', ['+', ws, n]], 6]]
                                        ]
                                    ],
                                    ['set!', dw, ['+', dw, n]]
                                ],
                                [
                                    'let',
                                    [[off, i64, 8], [lim, i64, ['-', n, 8]]],
                                    [store, i64, ['i64->ptr', dw], 16, [load, i64, ['i64->ptr', ws], 14]],
                                    [store, i64, ['i64->ptr', ['+', dw, n]], 8, [load, i64, ['i64->ptr', ['+', ws, n]], 6]],
                                    [
                                        while,
                                        ['u<', off, lim],
                                        [store, i64, ['i64->ptr', ['+', dw, off]], 16, [load, i64, ['i64->ptr', ['+', ws, off]], 14]],
                                        ['set!', off, ['+', off, 8]]
                                    ],
                                    ['set!', dw, ['+', dw, ['+', lim, 8]]]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, ['i64->val', ['or', dst, 2]]]
            ]
        ],
        [
            routine,
            "rt_variadic_string_append",
            [[args, val], [argc, i64], [argv, i64]],
            '->',
            [val],
            ['call-void', "rt_sb_charge", ['+', 1, argc]],
            [
                'let',
                [[av, i64, argv], [tot, i64, 0], [i, i64, 0]],
                [
                    while,
                    ['<', i, argc],
                    [
                        'let*',
                        [[s, val, [call, "rt_variadic_arg", args, av, i]], [ws, i64, ['val->i64', s]]],
                        [
                            'if',
                            ['!=', ['and', ws, 7], 2],
                            [
                                progn,
                                [
                                    'if',
                                    ['>', argc, 1030],
                                    ['call-void', "rt_err_expects", [data, "rt_d_efs_sapp"], ws],
                                    ['call-void', "rt_err_not_str"]
                                ],
                                [ret, [nil]]
                            ]
                        ],
                        ['set!', tot, ['+', tot, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['if', ['==', tot, 0], [ret, [data, "rt_d_empty"]]],
                ['call-void', "rt_sb_charge", [shr, ['if', ['u>', tot, 67108864], 67108864, tot], 6]],
                [
                    'let*',
                    [[out, val, [call, "rt_str_alloc", tot]], [dst_off, i64, 0], [j, i64, 0]],
                    [
                        while,
                        ['<', j, argc],
                        [
                            'let*',
                            [
                                [s, val, [call, "rt_variadic_arg", args, av, j]],
                                [os, i64, ['-', ['val->i64', s], 2]],
                                [slen, i64, [load, i64, ['i64->ptr', os], 8]],
                                [oo, i64, ['-', ['val->i64', out], 2]]
                            ],
                            [
                                'if',
                                ['>', slen, 0],
                                [
                                    'if',
                                    ['<', slen, 64],
                                    [
                                        'let',
                                        [
                                            [da, ptr, ['i64->ptr', ['+', ['+', oo, 16], dst_off]]],
                                            [sa, ptr, ['i64->ptr', ['+', os, 16]]],
                                            [k, i64, 0]
                                        ],
                                        [
                                            while,
                                            ['<=', ['+', k, 8], slen],
                                            [store, i64, da, k, [load, i64, sa, k]],
                                            ['set!', k, ['+', k, 8]]
                                        ],
                                        [while, ['<', k, slen], [store, i8, da, k, [load, i8, sa, k]], ['set!', k, ['+', k, 1]]]
                                    ],
                                    [memcpy, ['i64->ptr', ['+', ['+', oo, 16], dst_off]], ['i64->ptr', ['+', os, 16]], slen]
                                ]
                            ],
                            ['set!', dst_off, ['+', dst_off, slen]],
                            ['set!', j, ['+', j, 1]]
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_join",
            [[lst, val], [sep, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['or', ['!=', ['and', ['val->i64', sep], 7], 2], ['==', ['tc-load', sandbox], 2]],
                [tailcall, "rt_string_join_slow", lst, sep]
            ],
            [
                'let',
                [[c, i64, ['val->i64', lst]], [cnt, i64, 0], [sum, i64, 0]],
                [
                    while,
                    ['==', ['and', c, 7], 1],
                    [
                        'let',
                        [[we, i64, ['val->i64', [load, val, ['i64->ptr', c], 7]]]],
                        ['if', ['!=', ['and', we, 7], 2], [tailcall, "rt_string_join_slow", lst, sep]],
                        ['set!', sum, ['+', sum, [load, i64, ['i64->ptr', we], 6]]],
                        ['set!', cnt, ['+', cnt, 1]],
                        ['set!', c, ['val->i64', [load, val, ['i64->ptr', c], 15]]]
                    ]
                ],
                ['if', ['!=', c, 7], [tailcall, "rt_string_join_slow", lst, sep]],
                ['if', ['==', cnt, 0], [ret, [data, "rt_d_empty"]]],
                ['if', ['==', cnt, 1], [ret, [load, val, ['i64->ptr', ['val->i64', lst]], 7]]],
                [
                    'let',
                    [[tot, i64, ['+', sum, ['*', ['-', cnt, 1], [load, i64, ['i64->ptr', ['val->i64', sep]], 6]]]]],
                    ['if', ['==', tot, 0], [ret, [data, "rt_d_empty"]]],
                    [
                        'let*',
                        [[cur, i64, ['hp-get']], [nxt, i64, ['+', cur, ['and', ['+', tot, 24], -8]]]],
                        [
                            'if',
                            ['or', ['u>', tot, 67108864], ['u>', nxt, ['hl-get']]],
                            [tailcall, "rt_string_join_slow", lst, sep]
                        ],
                        ['hp-set', nxt],
                        [store, i64, ['i64->ptr', nxt], -8, 0],
                        [store, i64, ['i64->ptr', cur], 0, ['or', [shl, ['-', nxt, cur], 8], 16]],
                        [store, i64, ['i64->ptr', cur], 8, tot],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', ['val->i64', sep]], 6], 0],
                            [tailcall, "rt_str_join_fill0", cur, ['val->i64', lst]]
                        ],
                        [tailcall, "rt_str_join_fill", cur, ['val->i64', lst], ['val->i64', sep]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_str_join_fill0",
            [[dst, i64], [c, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[dp, ptr, ['i64->ptr', dst]], [cv, val, ['i64->val', c]]],
                [
                    while,
                    ['!=', ['val->i64', cv], 7],
                    [
                        'let',
                        [[wv, val, [load, val, cv, 7]]],
                        [
                            'if',
                            ['u<=', [load, i64, wv, 6], 16],
                            [
                                'let',
                                [[n, i64, [load, i64, wv, 6]]],
                                [
                                    'if',
                                    ['!=', n, 0],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['u<', n, 8],
                                            [
                                                'if',
                                                ['u<', n, 4],
                                                [
                                                    'if',
                                                    ['u<', n, 2],
                                                    [store, i8, dp, 16, [load, i8, wv, 14]],
                                                    [
                                                        progn,
                                                        [store, i16, dp, 16, [load, i16, wv, 14]],
                                                        [store, i16, ['ptr+', dp, n], 14, [load, i16, ['i64->ptr', ['+', ['val->i64', wv], n]], 12]]
                                                    ]
                                                ],
                                                [
                                                    progn,
                                                    [store, i32, dp, 16, [load, i32, wv, 14]],
                                                    [store, i32, ['ptr+', dp, n], 12, [load, i32, ['i64->ptr', ['+', ['val->i64', wv], n]], 10]]
                                                ]
                                            ],
                                            [
                                                progn,
                                                [store, i64, dp, 16, [load, i64, wv, 14]],
                                                [store, i64, ['ptr+', dp, n], 8, [load, i64, ['i64->ptr', ['+', ['val->i64', wv], n]], 6]]
                                            ]
                                        ],
                                        ['set!', dp, ['ptr+', dp, n]]
                                    ]
                                ]
                            ],
                            [
                                'let*',
                                [[n, i64, [load, i64, wv, 6]], [off, i64, 8], [lim, i64, ['-', n, 8]]],
                                [store, i64, dp, 16, [load, i64, wv, 14]],
                                [store, i64, ['ptr+', dp, n], 8, [load, i64, ['i64->ptr', ['+', ['val->i64', wv], n]], 6]],
                                [
                                    while,
                                    ['u<', off, lim],
                                    [store, i64, ['ptr+', dp, off], 16, [load, i64, ['i64->ptr', ['+', ['val->i64', wv], off]], 14]],
                                    ['set!', off, ['+', off, 8]]
                                ],
                                ['set!', dp, ['ptr+', dp, ['+', lim, 8]]]
                            ]
                        ]
                    ],
                    ['set!', cv, [load, val, cv, 15]]
                ],
                [ret, ['i64->val', ['or', dst, 2]]]
            ]
        ],
        [
            routine,
            "rt_str_join_fill",
            [[dst, i64], [c, i64], [wsep, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[dw, i64, dst]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let*',
                        [
                            [we, i64, ['val->i64', [load, val, ['i64->ptr', c], 7]]],
                            [n, i64, [load, i64, ['i64->ptr', we], 6]]
                        ],
                        [
                            'if',
                            ['!=', n, 0],
                            [
                                'if',
                                ['u<=', n, 16],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['u<', n, 8],
                                        [
                                            'if',
                                            ['u<', n, 4],
                                            [
                                                'if',
                                                ['u<', n, 2],
                                                [store, i8, ['i64->ptr', dw], 16, [load, i8, ['i64->ptr', we], 14]],
                                                [
                                                    progn,
                                                    [store, i16, ['i64->ptr', dw], 16, [load, i16, ['i64->ptr', we], 14]],
                                                    [store, i16, ['i64->ptr', ['+', dw, n]], 14, [load, i16, ['i64->ptr', ['+', we, n]], 12]]
                                                ]
                                            ],
                                            [
                                                progn,
                                                [store, i32, ['i64->ptr', dw], 16, [load, i32, ['i64->ptr', we], 14]],
                                                [store, i32, ['i64->ptr', ['+', dw, n]], 12, [load, i32, ['i64->ptr', ['+', we, n]], 10]]
                                            ]
                                        ],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', dw], 16, [load, i64, ['i64->ptr', we], 14]],
                                            [store, i64, ['i64->ptr', ['+', dw, n]], 8, [load, i64, ['i64->ptr', ['+', we, n]], 6]]
                                        ]
                                    ],
                                    ['set!', dw, ['+', dw, n]]
                                ],
                                [
                                    'let',
                                    [[off, i64, 8], [lim, i64, ['-', n, 8]]],
                                    [store, i64, ['i64->ptr', dw], 16, [load, i64, ['i64->ptr', we], 14]],
                                    [store, i64, ['i64->ptr', ['+', dw, n]], 8, [load, i64, ['i64->ptr', ['+', we, n]], 6]],
                                    [
                                        while,
                                        ['u<', off, lim],
                                        [store, i64, ['i64->ptr', ['+', dw, off]], 16, [load, i64, ['i64->ptr', ['+', we, off]], 14]],
                                        ['set!', off, ['+', off, 8]]
                                    ],
                                    ['set!', dw, ['+', dw, ['+', lim, 8]]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', c, ['val->i64', [load, val, ['i64->ptr', c], 15]]],
                    ['if', ['==', c, 7], [break]],
                    [
                        'let',
                        [[sl, i64, [load, i64, ['i64->ptr', wsep], 6]]],
                        [
                            'if',
                            ['u<=', sl, 16],
                            [
                                progn,
                                [
                                    'if',
                                    ['u<', sl, 8],
                                    [
                                        'if',
                                        ['u<', sl, 4],
                                        [
                                            'if',
                                            ['u<', sl, 2],
                                            [store, i8, ['i64->ptr', dw], 16, [load, i8, ['i64->ptr', wsep], 14]],
                                            [
                                                progn,
                                                [store, i16, ['i64->ptr', dw], 16, [load, i16, ['i64->ptr', wsep], 14]],
                                                [store, i16, ['i64->ptr', ['+', dw, sl]], 14, [load, i16, ['i64->ptr', ['+', wsep, sl]], 12]]
                                            ]
                                        ],
                                        [
                                            progn,
                                            [store, i32, ['i64->ptr', dw], 16, [load, i32, ['i64->ptr', wsep], 14]],
                                            [store, i32, ['i64->ptr', ['+', dw, sl]], 12, [load, i32, ['i64->ptr', ['+', wsep, sl]], 10]]
                                        ]
                                    ],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', dw], 16, [load, i64, ['i64->ptr', wsep], 14]],
                                        [store, i64, ['i64->ptr', ['+', dw, sl]], 8, [load, i64, ['i64->ptr', ['+', wsep, sl]], 6]]
                                    ]
                                ],
                                ['set!', dw, ['+', dw, sl]]
                            ],
                            [
                                'let',
                                [[off, i64, 8], [lim, i64, ['-', sl, 8]]],
                                [store, i64, ['i64->ptr', dw], 16, [load, i64, ['i64->ptr', wsep], 14]],
                                [store, i64, ['i64->ptr', ['+', dw, sl]], 8, [load, i64, ['i64->ptr', ['+', wsep, sl]], 6]],
                                [
                                    while,
                                    ['u<', off, lim],
                                    [store, i64, ['i64->ptr', ['+', dw, off]], 16, [load, i64, ['i64->ptr', ['+', wsep, off]], 14]],
                                    ['set!', off, ['+', off, 8]]
                                ],
                                ['set!', dw, ['+', dw, ['+', lim, 8]]]
                            ]
                        ]
                    ]
                ],
                [ret, ['i64->val', ['or', dst, 2]]]
            ]
        ],
        [
            routine,
            "rt_string_join_slow",
            [[lst, val], [sep, val]],
            '->',
            [val],
            [
                'let',
                [[wsep, i64, ['val->i64', sep]]],
                ['if', ['!=', ['and', wsep, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['call-void', "rt_sb_charge", 1],
                [
                    'let',
                    [[cur, val, lst], [sb, i64, ['tc-load', sandbox]], [cnt, i64, 0], [sum, i64, 0]],
                    [
                        while,
                        ['==', ['and', ['val->i64', cur], 7], 1],
                        ['if', ['==', sb, 2], ['call-void', "rt_sb_charge", 1]],
                        [
                            'let*',
                            [
                                [cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 1]]],
                                [el, val, [load, val, cp, 8]],
                                [we, i64, ['val->i64', el]]
                            ],
                            ['if', ['!=', ['and', we, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                            [
                                'let',
                                [[elen, i64, [load, i64, ['i64->ptr', ['-', we, 2]], 8]]],
                                ['set!', sum, ['+', sum, elen]],
                                ['set!', cnt, ['+', cnt, 1]],
                                ['set!', cur, [load, val, cp, 16]]
                            ]
                        ]
                    ],
                    ['if', ['!=', ['val->i64', cur], 7], [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]],
                    ['if', ['==', cnt, 0], [ret, [data, "rt_d_empty"]]],
                    ['if', ['==', cnt, 1], [ret, [load, val, ['i64->ptr', ['-', ['val->i64', lst], 1]], 8]]],
                    [
                        'let*',
                        [
                            [seplen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', sep], 2]], 8]],
                            [tot, i64, ['+', sum, ['*', ['-', cnt, 1], seplen]]]
                        ],
                        ['if', ['==', tot, 0], [ret, [data, "rt_d_empty"]]],
                        [
                            'if',
                            ['==', sb, 2],
                            ['call-void', "rt_sb_charge", [shr, ['if', ['u>', tot, 67108864], 67108864, tot], 6]]
                        ],
                        [
                            'let',
                            [[out, val, [call, "rt_str_alloc", tot]], [dst_off, i64, 0], [c2, val, lst], [fst, i64, 1]],
                            [
                                while,
                                ['==', ['and', ['val->i64', c2], 7], 1],
                                [
                                    'if',
                                    ['==', fst, 0],
                                    [
                                        'let*',
                                        [
                                            [os, i64, ['-', ['val->i64', sep], 2]],
                                            [sl, i64, [load, i64, ['i64->ptr', os], 8]],
                                            [oo, i64, ['-', ['val->i64', out], 2]]
                                        ],
                                        [
                                            'if',
                                            ['>', sl, 0],
                                            [memcpy, ['i64->ptr', ['+', ['+', oo, 16], dst_off]], ['i64->ptr', ['+', os, 16]], sl]
                                        ],
                                        ['set!', dst_off, ['+', dst_off, sl]]
                                    ]
                                ],
                                ['set!', fst, 0],
                                [
                                    'let*',
                                    [
                                        [cp, ptr, ['i64->ptr', ['-', ['val->i64', c2], 1]]],
                                        [el, val, [load, val, cp, 8]],
                                        [tl, val, [load, val, cp, 16]],
                                        [oe, i64, ['-', ['val->i64', el], 2]],
                                        [el_len, i64, [load, i64, ['i64->ptr', oe], 8]],
                                        [oo, i64, ['-', ['val->i64', out], 2]]
                                    ],
                                    [
                                        'if',
                                        ['>', el_len, 0],
                                        [memcpy, ['i64->ptr', ['+', ['+', oo, 16], dst_off]], ['i64->ptr', ['+', oe, 16]], el_len]
                                    ],
                                    ['set!', dst_off, ['+', dst_off, el_len]],
                                    ['set!', c2, tl]
                                ]
                            ],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_substring",
            [[s, val], [start, val], ['end', val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                [
                    'or',
                    [
                        '!=',
                        ['and', ['or', ['xor', ['val->i64', s], 2], ['or', ['val->i64', start], ['val->i64', 'end']]], 7],
                        0
                    ],
                    ['==', ['tc-load', sandbox], 2]
                ],
                [tailcall, "rt_substring_slow", s, start, 'end']
            ],
            [
                'let*',
                [
                    [slen, i64, [load, i64, ['i64->ptr', ['val->i64', s]], 6]],
                    [si, i64, [sar, ['val->i64', start], 3]],
                    [ei, i64, [sar, ['val->i64', 'end'], 3]]
                ],
                [
                    'if',
                    ['u>', si, slen],
                    [
                        'if',
                        ['<', si, 0],
                        [progn, ['set!', si, ['+', si, slen]], ['if', ['<', si, 0], ['set!', si, 0]]],
                        ['set!', si, slen]
                    ]
                ],
                [
                    'if',
                    ['u>', ei, slen],
                    [
                        'if',
                        ['<', ei, 0],
                        [progn, ['set!', ei, ['+', ei, slen]], ['if', ['<', ei, 0], ['set!', ei, 0]]],
                        ['set!', ei, slen]
                    ]
                ],
                [
                    'let',
                    [[n, i64, ['-', ei, si]]],
                    ['if', ['<=', n, 0], [ret, [data, "rt_d_empty"]]],
                    ['if', ['==', n, slen], [ret, s]],
                    [
                        'let*',
                        [
                            [cur, i64, ['hp-get']],
                            [nxt, i64, ['+', cur, ['and', ['+', n, 24], -8]]],
                            [w, i64, ['+', ['val->i64', s], si]]
                        ],
                        [
                            'if',
                            ['or', ['u>', n, 67108864], ['u>', nxt, ['hl-get']]],
                            [tailcall, "rt_substring_slow", s, start, 'end']
                        ],
                        ['hp-set', nxt],
                        [store, i64, ['i64->ptr', nxt], -8, 0],
                        [store, i64, ['i64->ptr', cur], 0, ['or', [shl, ['-', nxt, cur], 8], 16]],
                        [store, i64, ['i64->ptr', cur], 8, n],
                        [
                            'if',
                            ['u<=', n, 16],
                            [
                                'if',
                                ['u<', n, 8],
                                [
                                    'if',
                                    ['u<', n, 4],
                                    [
                                        'if',
                                        ['u<', n, 2],
                                        [
                                            progn,
                                            [store, i8, ['i64->ptr', cur], 16, [load, i8, ['i64->ptr', w], 14]],
                                            [ret, ['i64->val', ['or', cur, 2]]]
                                        ],
                                        [
                                            progn,
                                            [store, i16, ['i64->ptr', cur], 16, [load, i16, ['i64->ptr', w], 14]],
                                            [store, i16, ['i64->ptr', ['+', cur, n]], 14, [load, i16, ['i64->ptr', ['+', w, n]], 12]],
                                            [ret, ['i64->val', ['or', cur, 2]]]
                                        ]
                                    ],
                                    [
                                        progn,
                                        [store, i32, ['i64->ptr', cur], 16, [load, i32, ['i64->ptr', w], 14]],
                                        [store, i32, ['i64->ptr', ['+', cur, n]], 12, [load, i32, ['i64->ptr', ['+', w, n]], 10]],
                                        [ret, ['i64->val', ['or', cur, 2]]]
                                    ]
                                ],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', cur], 16, [load, i64, ['i64->ptr', w], 14]],
                                    [store, i64, ['i64->ptr', ['+', cur, n]], 8, [load, i64, ['i64->ptr', ['+', w, n]], 6]],
                                    [ret, ['i64->val', ['or', cur, 2]]]
                                ]
                            ]
                        ],
                        [tailcall, "rt_str_fill_long", cur, w, n]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_str_fill_long",
            [[dst, i64], [w, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['u>=', n, 64],
                [memcpy, ['i64->ptr', ['+', dst, 16]], ['i64->ptr', ['+', w, 14]], n],
                [
                    'let',
                    [[off, i64, 8], [lim, i64, ['-', n, 8]]],
                    [store, i64, ['i64->ptr', dst], 16, [load, i64, ['i64->ptr', w], 14]],
                    [store, i64, ['i64->ptr', ['+', dst, n]], 8, [load, i64, ['i64->ptr', ['+', w, n]], 6]],
                    [
                        while,
                        ['u<', off, lim],
                        [store, i64, ['i64->ptr', ['+', dst, off]], 16, [load, i64, ['i64->ptr', ['+', w, off]], 14]],
                        ['set!', off, ['+', off, 8]]
                    ]
                ]
            ],
            [ret, ['i64->val', ['or', dst, 2]]]
        ],
        [
            routine,
            "rt_str_fill_at",
            [[dst, i64], [d, i64], [w, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['u<=', n, 16],
                [
                    'if',
                    ['u<', n, 8],
                    [
                        'if',
                        ['u<', n, 4],
                        [
                            'if',
                            ['u<', n, 2],
                            [store, i8, ['i64->ptr', d], 16, [load, i8, ['i64->ptr', w], 14]],
                            [
                                progn,
                                [store, i16, ['i64->ptr', d], 16, [load, i16, ['i64->ptr', w], 14]],
                                [store, i16, ['i64->ptr', ['+', d, n]], 14, [load, i16, ['i64->ptr', ['+', w, n]], 12]]
                            ]
                        ],
                        [
                            progn,
                            [store, i32, ['i64->ptr', d], 16, [load, i32, ['i64->ptr', w], 14]],
                            [store, i32, ['i64->ptr', ['+', d, n]], 12, [load, i32, ['i64->ptr', ['+', w, n]], 10]]
                        ]
                    ],
                    [
                        progn,
                        [store, i64, ['i64->ptr', d], 16, [load, i64, ['i64->ptr', w], 14]],
                        [store, i64, ['i64->ptr', ['+', d, n]], 8, [load, i64, ['i64->ptr', ['+', w, n]], 6]]
                    ]
                ],
                [
                    'if',
                    ['u>=', n, 64],
                    [memcpy, ['i64->ptr', ['+', d, 16]], ['i64->ptr', ['+', w, 14]], n],
                    [
                        'let',
                        [[off, i64, 8], [lim, i64, ['-', n, 8]]],
                        [store, i64, ['i64->ptr', d], 16, [load, i64, ['i64->ptr', w], 14]],
                        [store, i64, ['i64->ptr', ['+', d, n]], 8, [load, i64, ['i64->ptr', ['+', w, n]], 6]],
                        [
                            while,
                            ['u<', off, lim],
                            [store, i64, ['i64->ptr', ['+', d, off]], 16, [load, i64, ['i64->ptr', ['+', w, off]], 14]],
                            ['set!', off, ['+', off, 8]]
                        ]
                    ]
                ]
            ],
            [ret, ['i64->val', ['or', dst, 2]]]
        ],
        [
            routine,
            "rt_substring_slow",
            [[s, val], [start, val], ['end', val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [w1, i64, ['val->i64', start]], [w2, i64, ['val->i64', 'end']]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'if',
                    ['or', ['!=', ['and', w1, 7], 0], ['!=', ['and', w2, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [si, i64, [sar, w1, 3]],
                        [ei, i64, [sar, w2, 3]]
                    ],
                    ['if', ['<', si, 0], ['set!', si, ['+', si, slen]]],
                    ['if', ['<', si, 0], ['set!', si, 0]],
                    ['if', ['>', si, slen], ['set!', si, slen]],
                    ['if', ['<', ei, 0], ['set!', ei, ['+', ei, slen]]],
                    ['if', ['<', ei, 0], ['set!', ei, 0]],
                    ['if', ['>', ei, slen], ['set!', ei, slen]],
                    [
                        'let',
                        [[sub_len, i64, ['-', ei, si]]],
                        ['if', ['<=', sub_len, 0], [progn, ['call-void', "rt_sb_charge", 1], [ret, [data, "rt_d_empty"]]]],
                        ['call-void', "rt_sb_charge", ['+', 1, [shr, sub_len, 6]]],
                        ['if', ['==', sub_len, slen], [ret, s]],
                        [
                            'let*',
                            [
                                [out, val, [call, "rt_str_alloc_any", sub_len]],
                                [oo, i64, ['-', ['val->i64', out], 2]],
                                [os, i64, ['-', ['val->i64', s], 2]]
                            ],
                            [memcpy, ['i64->ptr', ['+', oo, 16]], ['i64->ptr', ['+', ['+', os, 16], si]], sub_len],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_string_downcase_slow",
            [[s, val]],
            '->',
            [val],
            [
                'let*',
                [[ws, i64, ['val->i64', s]], [slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                ['call-void', "rt_sb_charge", ['+', 1, [shr, slen, 6]]],
                ['if', ['==', slen, 0], [ret, [data, "rt_d_empty"]]],
                [
                    'let',
                    [
                        [sp, ptr, ['i64->ptr', ['+', ['-', ws, 2], 16]]],
                        [m80, i64, -9187201950435737472],
                        [c3f, i64, 4557430888798830399],
                        [c25, i64, 2676586395008836901],
                        [has_up, i64, 0],
                        [si, i64, 0]
                    ],
                    [
                        while,
                        ['<=', ['+', si, 8], slen],
                        [
                            'let',
                            [[w, i64, [load, i64, sp, si]]],
                            [
                                'if',
                                ['==', ['and', w, m80], 0],
                                [
                                    'if',
                                    ['!=', ['and', ['xor', ['+', w, c3f], ['+', w, c25]], m80], 0],
                                    [progn, ['set!', has_up, 1], [break]]
                                ],
                                [
                                    'let',
                                    [[e8, i64, ['+', si, 8]], [j, i64, si]],
                                    [
                                        while,
                                        ['<', j, e8],
                                        [
                                            'let',
                                            [[c, i64, [zext, i64, [load, i8, sp, j]]]],
                                            ['if', ['u<', ['-', c, 65], 26], [progn, ['set!', has_up, 1], [break]]]
                                        ],
                                        ['set!', j, ['+', j, 1]]
                                    ],
                                    ['if', ['!=', has_up, 0], [break]]
                                ]
                            ]
                        ],
                        ['set!', si, ['+', si, 8]]
                    ],
                    [
                        'if',
                        ['==', has_up, 0],
                        [
                            while,
                            ['<', si, slen],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, sp, si]]]],
                                ['if', ['u<', ['-', c, 65], 26], [progn, ['set!', has_up, 1], [break]]]
                            ],
                            ['set!', si, ['+', si, 1]]
                        ]
                    ],
                    ['if', ['==', has_up, 0], [ret, s]]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc_any", slen]],
                        [oo, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                        [os, i64, ['+', ['-', ['val->i64', s], 2], 16]],
                        [m80, i64, -9187201950435737472],
                        [c3f, i64, 4557430888798830399],
                        [c25, i64, 2676586395008836901],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<=', ['+', i, 8], slen],
                        [
                            'let',
                            [[w, i64, [load, i64, ['i64->ptr', ['+', os, i]], 0]]],
                            [
                                'if',
                                ['==', ['and', w, m80], 0],
                                [
                                    'let',
                                    [[up, i64, ['and', ['xor', ['+', w, c3f], ['+', w, c25]], m80]]],
                                    [store, i64, ['i64->ptr', ['+', oo, i]], 0, ['or', w, [shr, up, 2]]]
                                ],
                                [
                                    'let',
                                    [[e8, i64, ['+', i, 8]], [j, i64, i]],
                                    [
                                        while,
                                        ['<', j, e8],
                                        [
                                            'let',
                                            [[c, i64, [zext, i64, [load, i8, ['i64->ptr', os], j]]]],
                                            ['if', ['u<', ['-', c, 65], 26], ['set!', c, ['+', c, 32]]],
                                            [store, i8, ['i64->ptr', oo], j, [trunc, i8, c]],
                                            ['set!', j, ['+', j, 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 8]]
                    ],
                    [
                        while,
                        ['<', i, slen],
                        [
                            'let',
                            [[c, i64, [zext, i64, [load, i8, ['i64->ptr', os], i]]]],
                            ['if', ['u<', ['-', c, 65], 26], ['set!', c, ['+', c, 32]]],
                            [store, i8, ['i64->ptr', oo], i, [trunc, i8, c]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_downcase",
            [[s, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [tailcall, "rt_err_not_str_val"]],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_string_downcase_slow", s]],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ws], 6]]],
                    ['if', ['==', slen, 0], [ret, [data, "rt_d_empty"]]],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ws, 14]]], [w, i64, 0]],
                        [
                            'if',
                            ['u<=', slen, 8],
                            ['set!', w, ['and', [load, i64, sp, 0], [shr, -1, [shl, ['-', 8, slen], 3]]]],
                            [
                                'let',
                                [[si, i64, 0], [lim, i64, ['-', slen, 8]]],
                                [
                                    while,
                                    ['u<', si, lim],
                                    [
                                        'let*',
                                        [[cw, i64, [load, i64, sp, si]], [lo, i64, ['and', cw, 9187201950435737471]]],
                                        [
                                            'if',
                                            [
                                                '!=',
                                                [
                                                    'and',
                                                    ['and', ['xor', ['+', lo, 4557430888798830399], ['+', lo, 2676586395008836901]], ['xor', cw, -1]],
                                                    -9187201950435737472
                                                ],
                                                0
                                            ],
                                            [tailcall, "rt_string_downcase_slow", s]
                                        ]
                                    ],
                                    ['set!', si, ['+', si, 8]]
                                ],
                                ['set!', w, [load, i64, sp, lim]]
                            ]
                        ],
                        [
                            'let',
                            [[lo, i64, ['and', w, 9187201950435737471]]],
                            [
                                'if',
                                [
                                    '!=',
                                    [
                                        'and',
                                        ['and', ['xor', ['+', lo, 4557430888798830399], ['+', lo, 2676586395008836901]], ['xor', w, -1]],
                                        -9187201950435737472
                                    ],
                                    0
                                ],
                                [tailcall, "rt_string_downcase_slow", s]
                            ]
                        ],
                        [ret, s]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_ref",
            [[s, val], [idx, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]], [wi, i64, ['val->i64', idx]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]], [i, i64, [sar, wi, 3]]],
                    ['if', ['<', i, 0], ['set!', i, ['+', i, slen]]],
                    ['if', ['or', ['<', i, 0], ['>=', i, slen]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        'let*',
                        [
                            [out, val, [call, "rt_str_alloc", 1]],
                            [os, i64, ['-', ['val->i64', s], 2]],
                            [oo, i64, ['-', ['val->i64', out], 2]],
                            [b, i8, [load, i8, ['i64->ptr', ['+', os, 16]], i]]
                        ],
                        [store, i8, ['i64->ptr', ['+', oo, 16]], 0, b],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_char_code",
            [[s, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', w, 7], 2], [tailcall, "rt_err_not_str_val"]],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', w], 6]]],
                    ['if', ['<=', slen, 0], [ret, ['i64->val', 0]]],
                    ['let', [[b, i8, [load, i8, ['i64->ptr', w], 14]]], [ret, ['fix-word', [shl, [zext, i64, b], 3]]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_symbol_to_string",
            [[sym, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', sym]]],
                ['if', ['==', ['and', ['-', w, 3], 7], 0], [ret, [load, val, ['i64->ptr', w], 5]]],
                ['if', ['==', w, 7], [ret, [data, "rt_d_nil"]]],
                ['if', ['==', w, ['val->i64', [true]]], [ret, [data, "rt_d_t"]]],
                [tailcall, "rt_err_type_val"]
            ]
        ],
        [
            routine,
            "rt_b_string_to_symbol",
            [[s, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let*',
                    [[os, i64, ['-', ws, 2]], [slen, i64, [load, i64, ['i64->ptr', os], 8]]],
                    [
                        'if',
                        ['==', slen, 1],
                        [
                            'let',
                            [[c0, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', os, 16]], 0]]]],
                            [
                                'if',
                                ['or', ['==', c0, 116], ['==', c0, 84]],
                                ['let', [[tv, i64, ['val->i64', [true]]]], ['if', ['!=', tv, 7], [ret, ['i64->val', tv]]]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[h, i64, -3750763034362895579], [i, i64, 0]],
                        [
                            while,
                            ['<', i, slen],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', os, 16]], i]]]],
                                ['if', ['and', ['>=', c, 65], ['<=', c, 90]], ['set!', c, ['+', c, 32]]],
                                ['set!', h, ['*', ['xor', h, c], 1099511628211]],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [
                            'let',
                            [[cur, i64, ['tc-load', 'weak-sym-head']]],
                            [
                                while,
                                ['!=', cur, 0],
                                [
                                    'if',
                                    ['==', [load, i64, ['i64->ptr', cur], 16], h],
                                    [
                                        'let*',
                                        [
                                            [nv, val, [load, val, ['i64->ptr', cur], 8]],
                                            [no, i64, ['-', ['val->i64', nv], 2]],
                                            [nl, i64, [load, i64, ['i64->ptr', no], 8]]
                                        ],
                                        [
                                            'if',
                                            ['==', nl, slen],
                                            [
                                                'let',
                                                [[eq_p, i64, 1], [k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, slen],
                                                    [
                                                        'let',
                                                        [
                                                            [c1, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', os, 16]], k]]],
                                                            [c2, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', no, 16]], k]]]
                                                        ],
                                                        ['if', ['and', ['>=', c1, 65], ['<=', c1, 90]], ['set!', c1, ['+', c1, 32]]],
                                                        ['if', ['!=', c1, c2], [progn, ['set!', eq_p, 0], [break]]],
                                                        ['set!', k, ['+', k, 1]]
                                                    ]
                                                ],
                                                ['if', ['!=', eq_p, 0], [ret, ['i64->val', ['or', cur, 3]]]]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', cur, [load, i64, ['i64->ptr', cur], 24]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [nm, val, [call, "rt_b_string_downcase", s]],
                                [p, i64, [call, "rt_alloc", 32]],
                                [pp, ptr, ['i64->ptr', p]],
                                [head, i64, ['tc-load', 'weak-sym-head']]
                            ],
                            [store, i64, pp, 0, 8216],
                            [store, val, pp, 8, nm],
                            [store, i64, pp, 16, h],
                            [store, i64, pp, 24, head],
                            ['tc-store', 'weak-sym-head', p],
                            [ret, ['i64->val', ['or', p, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_intern_buf",
            [[buf, i64], [n, i64]],
            '->',
            [val],
            [
                'let',
                [[s, val, [call, "rt_str_alloc", n]]],
                [
                    'if',
                    ['>', n, 0],
                    [
                        'let',
                        [[os, i64, ['-', ['val->i64', s], 2]]],
                        [memcpy, ['i64->ptr', ['+', os, 16]], ['i64->ptr', buf], n]
                    ]
                ],
                [tailcall, "rt_b_string_to_symbol", s]
            ]
        ],
        [
            routine,
            "rt_b_sym",
            [[x, val]],
            '->',
            [val],
            [
                'let',
                [[tg, i64, ['and', ['val->i64', x], 7]]],
                ['if', ['==', tg, 3], [ret, x]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_string_to_symbol", x]],
                ['call-void', "rt_err_user"],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_b_str",
            [[x, val]],
            '->',
            [val],
            [
                'let*',
                [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 2], [ret, x]],
                ['if', ['==', tg, 0], [tailcall, "rt_b_number_to_string", x]],
                ['if', ['or', ['==', tg, 3], ['==', w, 7]], [tailcall, "rt_b_symbol_to_string", x]],
                [tailcall, "rt_b_format_sexp", x]
            ]
        ],
        [
            routine,
            "rt_b_number_to_string",
            [[n, val]],
            '->',
            [val],
            [
                'let',
                [[w, i64, ['val->i64', n]]],
                ['if', ['!=', ['and', w, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [x, i64, [sar, w, 3]],
                        [neg, i64, ['if', ['<', x, 0], 1, 0]],
                        [u, i64, ['if', ['<', x, 0], ['-', 0, x], x]],
                        [tmp, i64, u],
                        [nd, i64, 1]
                    ],
                    [while, ['u>=', tmp, 10], ['set!', nd, ['+', nd, 1]], ['set!', tmp, [udiv, tmp, 10]]],
                    [
                        'let*',
                        [
                            [tot, i64, ['+', nd, neg]],
                            [out, val, [call, "rt_str_alloc", tot]],
                            [oo, i64, ['-', ['val->i64', out], 2]],
                            [idx, i64, ['-', tot, 1]]
                        ],
                        [
                            while,
                            ['u>=', u, 10],
                            [
                                'let',
                                [[d, i64, ['+', [urem, u, 10], 48]]],
                                [store, i8, ['i64->ptr', ['+', oo, 16]], idx, [trunc, i8, d]],
                                ['set!', u, [udiv, u, 10]],
                                ['set!', idx, ['-', idx, 1]]
                            ]
                        ],
                        [store, i8, ['i64->ptr', ['+', oo, 16]], idx, [trunc, i8, ['+', u, 48]]],
                        ['if', ['!=', neg, 0], [store, i8, ['i64->ptr', ['+', oo, 16]], 0, [trunc, i8, 45]]],
                        [ret, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_string_to_number",
            [[s, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [os, i64, ['-', ws, 2]],
                        [slen, i64, [load, i64, ['i64->ptr', os], 8]],
                        [i, i64, 0],
                        [sign, i64, 1]
                    ],
                    [
                        while,
                        ['<', i, slen],
                        [
                            'let',
                            [[c, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', os, 16]], i]]]],
                            [
                                'if',
                                ['or', ['==', c, 32], ['==', c, 10], ['==', c, 9], ['==', c, 13]],
                                ['set!', i, ['+', i, 1]],
                                [break]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['<', i, slen],
                        [
                            'let',
                            [[c, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', os, 16]], i]]]],
                            [
                                'if',
                                ['==', c, 45],
                                [progn, ['set!', sign, -1], ['set!', i, ['+', i, 1]]],
                                ['if', ['==', c, 43], ['set!', i, ['+', i, 1]]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[acc, i64, 0]],
                        [
                            while,
                            ['<', i, slen],
                            [
                                'let',
                                [[d, i64, ['-', [zext, i64, [load, i8, ['i64->ptr', ['+', os, 16]], i]], 48]]],
                                ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                                ['set!', acc, ['+', ['*', acc, 10], d]],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [ret, ['fix-word', [shl, ['*', acc, sign], 3]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_int",
            [[x, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', ['val->i64', x], 7]]],
                ['if', ['==', tg, 0], [ret, x]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_string_to_number", x]],
                ['call-void', "rt_err_not_num"],
                [ret, [nil]]
            ]
        ]
    ].

%% Returns M4a core vector ops, f64 boxing, polymorphic len/at/put stubs, S-exp formatter, print, and error routines.
xa_air_rt_core_vec_io_routines() ->
    [
        [
            routine,
            "rt_vec_slow",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['u>', argc, 33554432], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
            [
                'let*',
                [
                    [av, i64, ['ptr->i64', argv]],
                    [totb, i64, ['+', 16, [shl, argc, 3]]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]]
                ],
                [store, i64, pp, 0, ['or', [shl, totb, 8], 104]],
                [store, i64, pp, 8, argc],
                ['if', ['>', argc, 0], [memcpy, ['i64->ptr', ['+', p, 16]], ['i64->ptr', av], [shl, argc, 3]]],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_b_vec",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['u>', argc, 33554432], [tailcall, "rt_vec_slow", argc, argv]],
            [
                'let*',
                [
                    [bytes, i64, [shl, argc, 3]],
                    [totb, i64, ['+', 16, bytes]],
                    [cur, i64, ['hp-get']],
                    [nxt, i64, ['+', cur, totb]]
                ],
                ['if', ['u>', nxt, ['hl-get']], [tailcall, "rt_vec_slow", argc, argv]],
                ['hp-set', nxt],
                [
                    'let',
                    [[pp, ptr, ['i64->ptr', cur]]],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 104]],
                    [store, i64, pp, 8, argc],
                    [
                        'if',
                        ['u>=', bytes, 32],
                        [
                            'let',
                            [[dp, ptr, ['ptr+', pp, 16]], [sp, ptr, argv], [end32, i64, ['-', nxt, 32]]],
                            [
                                while,
                                ['u<', ['ptr->i64', dp], end32],
                                [store, val, dp, 0, [load, val, sp, 0]],
                                [store, val, dp, 8, [load, val, sp, 8]],
                                [store, val, dp, 16, [load, val, sp, 16]],
                                [store, val, dp, 24, [load, val, sp, 24]],
                                ['set!', dp, ['ptr+', dp, 32]],
                                ['set!', sp, ['ptr+', sp, 32]]
                            ],
                            [
                                'let',
                                [[ts, ptr, ['ptr+', argv, ['-', bytes, 32]]], [td, ptr, ['i64->ptr', end32]]],
                                [store, val, td, 0, [load, val, ts, 0]],
                                [store, val, td, 8, [load, val, ts, 8]],
                                [store, val, td, 16, [load, val, ts, 16]],
                                [store, val, td, 24, [load, val, ts, 24]]
                            ]
                        ],
                        [
                            'if',
                            ['>', bytes, 0],
                            [
                                progn,
                                [store, val, pp, 16, [load, val, argv, 0]],
                                [
                                    'if',
                                    ['u>=', bytes, 16],
                                    [
                                        progn,
                                        [store, val, pp, 24, [load, val, argv, 8]],
                                        ['if', ['==', bytes, 24], [store, val, pp, 32, [load, val, argv, 16]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [ret, ['i64->val', ['or', cur, 5]]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_vec_len",
            [[v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', v]]],
                ['if', ['!=', ['and', w, 7], 5], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'let*',
                    [[hdr, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 0]], [sub, i64, ['and', hdr, 248]]],
                    ['if', ['or', ['==', sub, 120], ['==', sub, 152]], [ret, ['fix-word', ['-', [shr, hdr, 8], 8]]]],
                    ['if', ['!=', sub, 104], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [ret, ['fix-word', [shl, [load, i64, ['i64->ptr', ['-', w, 5]], 8], 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_f64_box",
            [[x, f64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[cur, i64, ['hp-get']], [nxt, i64, ['+', cur, 16]]],
                [
                    'if',
                    ['u<=', nxt, ['hl-get']],
                    [
                        progn,
                        ['hp-set', nxt],
                        [
                            'let',
                            [[pp, ptr, ['i64->ptr', cur]]],
                            [store, i64, pp, 0, 4312],
                            [store, f64, pp, 8, x],
                            [ret, ['i64->val', ['or', cur, 5]]]
                        ]
                    ],
                    [tailcall, "rt_f64_box_slow", x]
                ]
            ]
        ],
        [
            routine,
            "rt_f64_box_slow",
            [[x, f64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[bits, i64, ['f64->bits', x]], [p, i64, [call, "rt_alloc", 16]], [pp, ptr, ['i64->ptr', p]]],
                [store, i64, pp, 0, 4312],
                [store, i64, pp, 8, bits],
                [ret, ['i64->val', ['or', p, 5]]]
            ]
        ],
        [
            routine,
            "rt_b_vec_ref",
            [[v, val], [idx, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[wv, i64, ['val->i64', v]], [wi, i64, ['val->i64', idx]]],
                [
                    'if',
                    ['!=', ['and', wv, 7], 5],
                    [progn, ['call-void', "rt_err_expects", [data, "rt_d_ef_vref"], wv], [ret, [nil]]]
                ],
                [
                    'let',
                    [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', wv, 5]], 0], 248]]],
                    ['if', ['==', sub, 120], [tailcall, "rt_vec_ref_raw", v, idx, 0]],
                    ['if', ['==', sub, 152], [tailcall, "rt_vec_ref_raw", v, idx, 1]],
                    [
                        'if',
                        ['!=', sub, 104],
                        [progn, ['call-void', "rt_err_expects", [data, "rt_d_ef_vref"], wv], [ret, [nil]]]
                    ],
                    ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        'let*',
                        [[n, i64, [load, i64, ['i64->ptr', ['-', wv, 5]], 8]], [i, i64, [sar, wi, 3]]],
                        ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                        ['if', ['or', ['<', i, 0], ['>=', i, n]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                        [ret, [loadx, val, ['i64->ptr', ['-', wv, 5]], i, 8, 16]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_vec_ref_raw",
            [[col, val], [idx, val], [is_i64, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [oc, i64, ['-', ['val->i64', col], 5]],
                    [hdr, i64, [load, i64, ['i64->ptr', oc], 0]],
                    [n, i64, [shr, ['-', [shr, hdr, 8], 8], 3]],
                    [wi, i64, ['val->i64', idx]],
                    [i, i64, [sar, wi, 3]]
                ],
                ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                ['if', ['or', ['<', i, 0], ['>=', i, n]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['==', i, 0], [ret, [load, val, ['i64->ptr', oc], 8]]],
                [
                    'if',
                    ['!=', is_i64, 0],
                    [tailcall, "rt_i64_to_val", [loadx, i64, ['i64->ptr', oc], i, 8, 8]],
                    [tailcall, "rt_f64_box", [loadx, f64, ['i64->ptr', oc], i, 8, 8]]
                ]
            ]
        ],
        [
            routine,
            "rt_try_unbox_i64",
            [[x, val]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let*',
                [[w, i64, ['val->i64', x]], [tag, i64, ['and', w, 7]]],
                ['if', ['==', tag, 0], [ret, [sar, w, 3], 1]],
                ['if', ['!=', tag, 6], [ret, 0, 0]],
                [
                    'let*',
                    [[p, ptr, ['i64->ptr', ['-', w, 6]]], [n, i64, [load, i64, p, 16]]],
                    ['if', ['u>', n, 2], [ret, 0, 0]],
                    [
                        'let',
                        [[mag, i64, ['if', ['>', n, 0], [zext, i64, [load, i32, p, 24]], 0]]],
                        ['if', ['==', n, 2], ['set!', mag, ['or', mag, [shl, [zext, i64, [load, i32, p, 28]], 32]]]],
                        [
                            'if',
                            ['<', [load, i64, p, 8], 0],
                            [progn, ['if', ['u>', mag, -9223372036854775808], [ret, 0, 0]], [ret, ['-', 0, mag], 1]]
                        ],
                        ['if', ['<', mag, 0], [ret, 0, 0]],
                        [ret, mag, 1]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_vec_set_raw",
            [[v, val], [idx, val], [replacement, val], [sub, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [totb, i64, [shr, [load, i64, ['i64->ptr', ['-', ['val->i64', v], 5]], 0], 8]],
                    [n, i64, [shr, ['-', totb, 8], 3]],
                    [wi, i64, ['val->i64', idx]],
                    [i, i64, [sar, wi, 3]],
                    [raw_bits, i64, 0],
                    [raw_ok, i64, 0]
                ],
                ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                ['if', ['or', ['<', i, 0], ['>=', i, n]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'if',
                    ['>', i, 0],
                    [
                        'if',
                        ['==', sub, 152],
                        [
                            'let-mv',
                            [[bits, i64], [ok, i64]],
                            [call, "rt_try_unbox_i64", replacement],
                            ['set!', raw_bits, bits],
                            ['set!', raw_ok, ok]
                        ],
                        [
                            'let',
                            [[w, i64, ['val->i64', replacement]]],
                            [
                                'if',
                                ['==', ['and', w, 7], 5],
                                [
                                    'let',
                                    [[p, ptr, ['i64->ptr', ['-', w, 5]]]],
                                    [
                                        'if',
                                        ['==', ['and', [load, i64, p, 0], 248], 216],
                                        [progn, ['set!', raw_bits, [load, i64, p, 8]], ['set!', raw_ok, 1]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['!=', raw_ok, 0],
                    [
                        'let*',
                        [[p, i64, [call, "rt_alloc", totb]], [src, ptr, ['i64->ptr', ['-', ['val->i64', v], 5]]]],
                        [memcpy, ['i64->ptr', p], src, totb],
                        [store, i64, ['i64->ptr', p], 0, ['or', [shl, totb, 8], sub]],
                        [storex, i64, ['i64->ptr', p], i, 8, 8, raw_bits],
                        [ret, ['i64->val', ['or', p, 5]]]
                    ]
                ],
                [
                    'let',
                    [[rev, val, [nil]], [j, i64, 0]],
                    [
                        while,
                        ['<', j, n],
                        [
                            'let',
                            [
                                [
                                    el,
                                    val,
                                    [
                                        'if',
                                        ['==', j, i],
                                        replacement,
                                        [call, "rt_vec_ref_raw", v, ['fix-word', [shl, j, 3]], ['if', ['==', sub, 152], 1, 0]]
                                    ]
                                ]
                            ],
                            ['set!', rev, [call, "rt_b_cons", el, rev]]
                        ],
                        ['set!', j, ['+', j, 1]]
                    ],
                    [
                        'let*',
                        [
                            [size, i64, ['+', 16, ['*', n, 8]]],
                            [p, i64, [call, "rt_alloc", size]],
                            [cur, val, rev],
                            [j2, i64, ['-', n, 1]]
                        ],
                        [store, i64, ['i64->ptr', p], 0, ['or', [shl, size, 8], 104]],
                        [store, i64, ['i64->ptr', p], 8, n],
                        [
                            while,
                            ['>=', j2, 0],
                            [
                                'let',
                                [[cp, ptr, ['i64->ptr', ['-', ['val->i64', cur], 1]]]],
                                [storex, val, ['i64->ptr', p], j2, 8, 16, [load, val, cp, 8]],
                                ['set!', cur, [load, val, cp, 16]]
                            ],
                            ['set!', j2, ['-', j2, 1]]
                        ],
                        [ret, ['i64->val', ['or', p, 5]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_vec_set",
            [[v, val], [idx, val], [val_v, val]],
            '->',
            [val],
            [
                'let',
                [[wv, i64, ['val->i64', v]], [wi, i64, ['val->i64', idx]]],
                [
                    'if',
                    ['!=', ['and', wv, 7], 5],
                    [progn, ['call-void', "rt_err_expects", [data, "rt_d_ef_vset"], wv], [ret, [nil]]]
                ],
                [
                    'let',
                    [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', wv, 5]], 0], 248]]],
                    ['if', ['or', ['==', sub, 120], ['==', sub, 152]], [tailcall, "rt_vec_set_raw", v, idx, val_v, sub]],
                    [
                        'if',
                        ['!=', sub, 104],
                        [progn, ['call-void', "rt_err_expects", [data, "rt_d_ef_vset"], wv], [ret, [nil]]]
                    ]
                ],
                ['if', ['!=', ['and', wi, 7], 0], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'let*',
                    [[n, i64, [load, i64, ['i64->ptr', ['-', wv, 5]], 8]], [i, i64, [sar, wi, 3]]],
                    ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                    ['if', ['or', ['<', i, 0], ['>=', i, n]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        'let*',
                        [
                            [totb, i64, ['+', 16, ['*', n, 8]]],
                            [p, i64, [call, "rt_alloc", totb]],
                            [ov, i64, ['-', ['val->i64', v], 5]]
                        ],
                        [memcpy, ['i64->ptr', p], ['i64->ptr', ov], totb],
                        [storex, val, ['i64->ptr', p], i, 8, 16, val_v],
                        [ret, ['i64->val', ['or', p, 5]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_len",
            [[v, val]],
            '->',
            [val],
            [
                'let*',
                [[w, i64, ['val->i64', v]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', w, 7], [ret, ['i64->val', 0]]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_string_length", v]],
                ['if', ['==', tg, 1], [tailcall, "rt_b_length", v]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        ['if', ['or', ['==', sub, 104], ['==', sub, 120], ['==', sub, 152]], [tailcall, "rt_b_vec_len", v]]
                    ]
                ],
                ['call-void', "rt_err_len_type", v],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_b_at",
            [[col, val], [idx, val]],
            '->',
            [val],
            [
                'let*',
                [[w, i64, ['val->i64', col]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', tg, 2], [tailcall, "rt_b_char_code_at", col, idx]],
                ['if', ['or', ['==', tg, 1], ['==', w, 7]], [tailcall, "rt_b_nth", idx, col]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        [
                            'if',
                            ['or', ['==', sub, 104], ['==', sub, 120], ['==', sub, 152]],
                            [tailcall, "rt_b_vec_ref", col, idx]
                        ]
                    ]
                ],
                ['call-void', "rt_err_user"],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_b_put",
            [[col, val], [k, val], [v, val]],
            '->',
            [val],
            [
                'let*',
                [[w, i64, ['val->i64', col]], [tg, i64, ['and', w, 7]]],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        [
                            'if',
                            ['or', ['==', sub, 104], ['==', sub, 120], ['==', sub, 152]],
                            [tailcall, "rt_b_vec_set", col, k, v]
                        ]
                    ]
                ],
                ['call-void', "rt_err_not_vec"],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_quote_str",
            [[s, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [os0, i64, ['-', ['val->i64', s], 2]],
                    [slen, i64, [load, i64, ['i64->ptr', os0], 8]],
                    [extra, i64, 2],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, slen],
                    [
                        'let',
                        [[c, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', os0, 16]], i]]]],
                        ['if', ['or', ['==', c, 34], ['==', c, 92]], ['set!', extra, ['+', extra, 1]]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [
                    'let*',
                    [
                        [out, val, [call, "rt_str_alloc", ['+', slen, extra]]],
                        [oo, i64, ['-', ['val->i64', out], 2]],
                        [os, i64, ['-', ['val->i64', s], 2]],
                        [wp, i64, 1],
                        [j, i64, 0]
                    ],
                    [store, i8, ['i64->ptr', ['+', oo, 16]], 0, [trunc, i8, 34]],
                    [
                        while,
                        ['<', j, slen],
                        [
                            'let',
                            [[c, i64, [zext, i64, [load, i8, ['i64->ptr', ['+', os, 16]], j]]]],
                            [
                                'if',
                                ['or', ['==', c, 34], ['==', c, 92]],
                                [progn, [store, i8, ['i64->ptr', ['+', oo, 16]], wp, [trunc, i8, 92]], ['set!', wp, ['+', wp, 1]]]
                            ],
                            [store, i8, ['i64->ptr', ['+', oo, 16]], wp, [trunc, i8, c]],
                            ['set!', wp, ['+', wp, 1]],
                            ['set!', j, ['+', j, 1]]
                        ]
                    ],
                    [store, i8, ['i64->ptr', ['+', oo, 16]], wp, [trunc, i8, 34]],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_format_sexp",
            [[x, val]],
            '->',
            [val],
            [
                'let*',
                [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
                ['if', ['==', w, 7], [ret, [data, "rt_d_nil"]]],
                ['if', ['==', w, ['val->i64', [true]]], [ret, [data, "rt_d_t"]]],
                ['if', ['==', tg, 0], [tailcall, "rt_b_number_to_string", x]],
                ['if', ['==', tg, 2], [tailcall, "rt_quote_str", x]],
                ['if', ['==', tg, 3], [tailcall, "rt_b_symbol_to_string", x]],
                ['if', ['==', tg, 4], [ret, [data, "rt_d_clo_str"]]],
                ['if', ['==', tg, 6], [ret, [data, "rt_d_big_str"]]],
                [
                    'if',
                    ['==', tg, 1],
                    [
                        'let*',
                        [
                            [hd, val, [call, "rt_b_car", x]],
                            [hs, val, [call, "rt_b_format_sexp", hd]],
                            [acc, val, [call, "rt_str_append2", [data, "rt_d_lparen"], hs]],
                            [cur, val, [call, "rt_b_cdr", x]]
                        ],
                        [
                            while,
                            ['==', ['and', ['val->i64', cur], 7], 1],
                            [
                                'let*',
                                [
                                    [eh, val, [call, "rt_b_car", cur]],
                                    [es, val, [call, "rt_b_format_sexp", eh]],
                                    [sp, val, [call, "rt_str_append2", acc, [data, "rt_d_sp"]]]
                                ],
                                ['set!', acc, [call, "rt_str_append2", sp, es]],
                                ['set!', cur, [call, "rt_b_cdr", cur]]
                            ]
                        ],
                        [
                            'if',
                            ['!=', ['val->i64', cur], 7],
                            [
                                'let*',
                                [
                                    [ds, val, [call, "rt_str_append2", acc, [data, "rt_d_dot"]]],
                                    [ts, val, [call, "rt_b_format_sexp", cur]]
                                ],
                                ['set!', acc, [call, "rt_str_append2", ds, ts]]
                            ]
                        ],
                        [tailcall, "rt_str_append2", acc, [data, "rt_d_rparen"]]
                    ]
                ],
                [
                    'if',
                    ['==', tg, 5],
                    [
                        'let',
                        [[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]],
                        ['if', ['==', sub, 216], [ret, [data, "rt_d_f64_str"]]],
                        [
                            'if',
                            ['==', sub, 104],
                            [
                                'let',
                                [
                                    [n, i64, [load, i64, ['i64->ptr', ['-', w, 5]], 8]],
                                    [acc, val, [data, "rt_d_vec_open"]],
                                    [i, i64, 0]
                                ],
                                [
                                    while,
                                    ['<', i, n],
                                    ['if', ['>', i, 0], ['set!', acc, [call, "rt_str_append2", acc, [data, "rt_d_sp"]]]],
                                    [
                                        'let*',
                                        [
                                            [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', x], 5]], i, 8, 16]],
                                            [es, val, [call, "rt_b_format_sexp", el]]
                                        ],
                                        ['set!', acc, [call, "rt_str_append2", acc, es]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ],
                                [tailcall, "rt_str_append2", acc, [data, "rt_d_rparen"]]
                            ]
                        ]
                    ]
                ],
                [ret, [data, "rt_d_obj_str"]]
            ]
        ],
        [
            routine,
            "rt_print_fd",
            [[fd, i64], [argc, i64], [argv, ptr]],
            '->',
            [val],
            [
                'let',
                [[av, i64, ['ptr->i64', argv]], [last, val, [nil]], [i, i64, 0]],
                [
                    'if',
                    ['and', ['==', ['tc-load', sandbox], 2], ['==', ['and', ['tc-load', 'caps-mask'], 1], 0]],
                    ['call-void', "rt_sb_cap_err"]
                ],
                [
                    while,
                    ['<', i, argc],
                    ['if', ['>', i, 0], ['call-void', "rt_write_cstr", fd, [data, "rt_d_sp"]]],
                    [
                        'let',
                        [[arg, val, [loadx, val, ['i64->ptr', av], i, 8, 0]]],
                        ['set!', last, arg],
                        [
                            'if',
                            ['==', ['and', ['val->i64', arg], 7], 2],
                            ['call-void', "rt_write_cstr", fd, arg],
                            ['let', [[s, val, [call, "rt_b_format_sexp", arg]]], ['call-void', "rt_write_cstr", fd, s]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['call-void', "rt_write_cstr", fd, [data, "rt_d_nl"]],
                [ret, last]
            ]
        ],
        [
            routine,
            "rt_b_print",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [tailcall, "rt_print_fd", 1, argc, argv]
        ],
        [
            routine,
            "rt_b_print_err",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [tailcall, "rt_print_fd", 2, argc, argv]
        ],
        [
            routine,
            "rt_b_error",
            [[argc, i64], [argv, ptr]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                'let',
                [[av, i64, ['ptr->i64', argv]], [i, i64, 0]],
                ['call-void', "rt_write_cstr", 2, [data, "rt_d_err_pfx"]],
                ['if', ['<=', argc, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_msg_error"]]],
                [
                    while,
                    ['<', i, argc],
                    ['if', ['>', i, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_sp"]]],
                    [
                        'let',
                        [[arg, val, [loadx, val, ['i64->ptr', av], i, 8, 0]]],
                        [
                            'if',
                            ['==', ['and', ['val->i64', arg], 7], 2],
                            ['call-void', "rt_write_cstr", 2, arg],
                            ['let', [[s, val, [call, "rt_b_format_sexp", arg]]], ['call-void', "rt_write_cstr", 2, s]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]],
                ['call-void', "rt_print_backtrace"],
                ['sys-void', exit_group, 1],
                [ret]
            ]
        ],
        [
            routine,
            "rt_b_sys_time_ns",
            nil,
            '->',
            [val],
            [
                'let',
                [[ts, ptr, [alloca, 16]]],
                [store, i64, ts, 0, 0],
                [store, i64, ts, 8, 0],
                [
                    'let*',
                    [
                        ['_rc', i64, [sys, clock_gettime, 1, ['ptr->i64', ts]]],
                        [sec, i64, [load, i64, ts, 0]],
                        [nsec, i64, [load, i64, ts, 8]],
                        [tot, i64, ['+', ['*', sec, 1000000000], nsec]]
                    ],
                    [ret, ['fix-word', [shl, tot, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_prof_write_u64",
            [[fd, i64], [v, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[buf, ptr, [alloca, 24]], [pos, i64, 24], [u, i64, v]],
                [
                    'if',
                    ['==', u, 0],
                    [progn, ['set!', pos, 23], [store, i8, buf, 23, [trunc, i8, 48]]],
                    [
                        while,
                        ['!=', u, 0],
                        ['set!', pos, ['-', pos, 1]],
                        [store, i8, buf, pos, [trunc, i8, ['+', [urem, u, 10], 48]]],
                        ['set!', u, [udiv, u, 10]]
                    ]
                ],
                ['call-void', "rt_write_all", fd, ['+', ['ptr->i64', buf], pos], ['-', 24, pos]]
            ]
        ],
        [
            routine,
            "rt_prof_write_cstr_raw",
            [[fd, i64], [cstr, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', cstr, 0], [ret]],
            [
                'let',
                [[p, ptr, ['i64->ptr', cstr]], [n, i64, 0]],
                [while, ['!=', [zext, i64, [load, i8, p, n]], 0], ['set!', n, ['+', n, 1]]],
                ['if', ['>', n, 0], ['call-void', "rt_write_all", fd, cstr, n]]
            ]
        ],
        [
            routine,
            "rt_prof_utf8_len",
            [[p, ptr], [i, i64], [b, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['and', ['>=', b, 194], ['<=', b, 223]],
                [
                    'let',
                    [[b1, i64, [zext, i64, [load, i8, p, ['+', i, 1]]]]],
                    ['if', ['and', ['>=', b1, 128], ['<=', b1, 191]], [ret, 2], [ret, 0]]
                ]
            ],
            [
                'if',
                ['and', ['>=', b, 224], ['<=', b, 239]],
                [
                    'let',
                    [[b1, i64, [zext, i64, [load, i8, p, ['+', i, 1]]]]],
                    ['if', ['==', b1, 0], [ret, 0]],
                    [
                        'let',
                        [[b2, i64, [zext, i64, [load, i8, p, ['+', i, 2]]]]],
                        ['if', ['or', ['<', b2, 128], ['>', b2, 191]], [ret, 0]],
                        [
                            'if',
                            ['==', b, 224],
                            ['if', ['and', ['>=', b1, 160], ['<=', b1, 191]], [ret, 3], [ret, 0]],
                            [
                                'if',
                                ['==', b, 237],
                                ['if', ['and', ['>=', b1, 128], ['<=', b1, 159]], [ret, 3], [ret, 0]],
                                ['if', ['and', ['>=', b1, 128], ['<=', b1, 191]], [ret, 3], [ret, 0]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['and', ['>=', b, 240], ['<=', b, 244]],
                [
                    'let',
                    [[b1, i64, [zext, i64, [load, i8, p, ['+', i, 1]]]]],
                    ['if', ['==', b1, 0], [ret, 0]],
                    [
                        'let',
                        [[b2, i64, [zext, i64, [load, i8, p, ['+', i, 2]]]]],
                        ['if', ['or', ['<', b2, 128], ['>', b2, 191]], [ret, 0]],
                        [
                            'let',
                            [[b3, i64, [zext, i64, [load, i8, p, ['+', i, 3]]]]],
                            ['if', ['or', ['<', b3, 128], ['>', b3, 191]], [ret, 0]],
                            [
                                'if',
                                ['==', b, 240],
                                ['if', ['and', ['>=', b1, 144], ['<=', b1, 191]], [ret, 4], [ret, 0]],
                                [
                                    'if',
                                    ['==', b, 244],
                                    ['if', ['and', ['>=', b1, 128], ['<=', b1, 143]], [ret, 4], [ret, 0]],
                                    ['if', ['and', ['>=', b1, 128], ['<=', b1, 191]], [ret, 4], [ret, 0]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_prof_write_u00xx",
            [[fd, i64], [b, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [buf, ptr, [alloca, 8]],
                    [hi, i64, ['and', [shr, b, 4], 15]],
                    [lo, i64, ['and', b, 15]],
                    [hc, i64, ['if', ['<', hi, 10], ['+', hi, 48], ['+', hi, 87]]],
                    [lc, i64, ['if', ['<', lo, 10], ['+', lo, 48], ['+', lo, 87]]]
                ],
                [store, i8, buf, 0, [trunc, i8, 92]],
                [store, i8, buf, 1, [trunc, i8, 117]],
                [store, i8, buf, 2, [trunc, i8, 48]],
                [store, i8, buf, 3, [trunc, i8, 48]],
                [store, i8, buf, 4, [trunc, i8, hc]],
                [store, i8, buf, 5, [trunc, i8, lc]],
                ['call-void', "rt_write_all", fd, ['ptr->i64', buf], 6]
            ]
        ],
        [
            routine,
            "rt_prof_write_json_cstr",
            [[fd, i64], [cstr, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', cstr, 0], [ret]],
            [
                'let',
                [[p, ptr, ['i64->ptr', cstr]], [start, i64, 0], [i, i64, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[b, i64, [zext, i64, [load, i8, p, i]]]],
                        ['if', ['==', b, 0], [break]],
                        [
                            'if',
                            ['>=', b, 128],
                            [
                                'let',
                                [[k, i64, [call, "rt_prof_utf8_len", p, i, b]]],
                                [
                                    'if',
                                    ['>', k, 0],
                                    ['set!', i, ['+', i, k]],
                                    [
                                        progn,
                                        ['if', ['>', i, start], ['call-void', "rt_write_all", fd, ['+', cstr, start], ['-', i, start]]],
                                        ['call-void', "rt_write_cstr", fd, [data, "rt_d_profj_ufffd"]],
                                        ['set!', i, ['+', i, 1]],
                                        ['set!', start, i]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['or', ['==', b, 34], ['==', b, 92], ['<', b, 32], ['==', b, 127]],
                                [
                                    progn,
                                    ['if', ['>', i, start], ['call-void', "rt_write_all", fd, ['+', cstr, start], ['-', i, start]]],
                                    [
                                        'if',
                                        ['==', b, 34],
                                        ['call-void', "rt_write_cstr", fd, [data, "rt_d_profj_esc_q"]],
                                        [
                                            'if',
                                            ['==', b, 92],
                                            ['call-void', "rt_write_cstr", fd, [data, "rt_d_profj_esc_bs"]],
                                            ['call-void', "rt_prof_write_u00xx", fd, b]
                                        ]
                                    ],
                                    ['set!', i, ['+', i, 1]],
                                    ['set!', start, i]
                                ],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ]
                    ]
                ],
                ['if', ['>', i, start], ['call-void', "rt_write_all", fd, ['+', cstr, start], ['-', i, start]]]
            ]
        ],
        [
            routine,
            "rt_print_profile",
            [[json_flag, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tab, i64, ['sym-addr', "xa_prof_table"]], [emitted, i64, 0], [top, i64, 0]],
                [
                    'if',
                    ['==', json_flag, 0],
                    [
                        progn,
                        ['if', ['==', [load, i64, ['i64->ptr', tab], 0], 0], [ret]],
                        ['call-void', "rt_write_cstr", 2, [data, "rt_d_prof_hdr"]]
                    ],
                    [
                        progn,
                        ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_hdr"]],
                        [
                            'if',
                            ['==', [load, i64, ['i64->ptr', tab], 0], 0],
                            [progn, ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_end"]], [ret]]
                        ]
                    ]
                ],
                [
                    while,
                    ['<', top, 25],
                    [
                        'let',
                        [[cur, i64, tab], [best_p, i64, 0], [best_cyc, i64, 0]],
                        [
                            while,
                            ['!=', [load, i64, ['i64->ptr', cur], 0], 0],
                            [
                                'let',
                                [[calls, i64, [load, i64, ['i64->ptr', cur], 8]], [cyc, i64, [load, i64, ['i64->ptr', cur], 16]]],
                                [
                                    'if',
                                    ['and', ['u>', calls, 0], ['or', ['==', best_p, 0], ['u>', cyc, best_cyc]]],
                                    [progn, ['set!', best_p, cur], ['set!', best_cyc, cyc]]
                                ]
                            ],
                            ['set!', cur, ['+', cur, 24]]
                        ],
                        ['if', ['==', best_p, 0], [break]],
                        [
                            'let',
                            [
                                [nm, i64, [load, i64, ['i64->ptr', best_p], 0]],
                                [calls, i64, [load, i64, ['i64->ptr', best_p], 8]],
                                [cyc, i64, [load, i64, ['i64->ptr', best_p], 16]]
                            ],
                            [
                                'if',
                                ['==', json_flag, 0],
                                [
                                    progn,
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_prof_at"]],
                                    ['call-void', "rt_prof_write_cstr_raw", 2, nm],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_prof_calls"]],
                                    ['call-void', "rt_prof_write_u64", 2, calls],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_prof_cyc"]],
                                    ['call-void', "rt_prof_write_u64", 2, cyc],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]]
                                ],
                                [
                                    progn,
                                    ['if', ['>', emitted, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_comma"]]],
                                    ['set!', emitted, ['+', emitted, 1]],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_fn"]],
                                    ['call-void', "rt_prof_write_json_cstr", 2, nm],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_calls"]],
                                    ['call-void', "rt_prof_write_u64", 2, calls],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_cyc"]],
                                    ['call-void', "rt_prof_write_u64", 2, cyc],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_rbrace"]]
                                ]
                            ],
                            [store, i64, ['i64->ptr', best_p], 8, 0],
                            ['set!', top, ['+', top, 1]]
                        ]
                    ]
                ],
                ['if', ['!=', json_flag, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_profj_end"]]]
            ]
        ],
        [
            routine,
            "rt_cli_env_prefix_eq1",
            [[ent, i64], [pfx_s, val], [plen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [ep, ptr, ['i64->ptr', ent]],
                    [pp, ptr, ['i64->ptr', ['+', ['-', ['val->i64', pfx_s], 2], 16]]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, plen],
                    ['if', ['!=', [zext, i64, [load, i8, ep, i]], [zext, i64, [load, i8, pp, i]]], [ret, 0]],
                    ['set!', i, ['+', i, 1]]
                ],
                [
                    'if',
                    [
                        'and',
                        ['==', [zext, i64, [load, i8, ep, plen]], 49],
                        ['==', [zext, i64, [load, i8, ep, ['+', plen, 1]]], 0]
                    ],
                    [ret, 1],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_cli_env_telemetry",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [envp, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]],
                    [flags, i64, 0],
                    [idx, i64, 0]
                ],
                ['if', ['==', envp, 0], [ret, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[ent, i64, [loadx, i64, ['i64->ptr', envp], idx, 8, 0]]],
                        ['if', ['==', ent, 0], [break]],
                        [
                            'if',
                            ['==', [zext, i64, [load, i8, ['i64->ptr', ent], 0]], 65],
                            [
                                progn,
                                [
                                    'if',
                                    ['!=', [call, "rt_cli_env_prefix_eq1", ent, [data, "rt_d_env_gcstats"], 15], 0],
                                    ['set!', flags, ['or', flags, 1]]
                                ],
                                [
                                    'if',
                                    ['!=', [call, "rt_cli_env_prefix_eq1", ent, [data, "rt_d_env_profjson"], 19], 0],
                                    ['set!', flags, ['or', flags, 2]]
                                ]
                            ]
                        ],
                        ['set!', idx, ['+', idx, 1]]
                    ]
                ],
                [ret, flags]
            ]
        ]
    ].

%% Concatenates all six M4a core portable runtime routine groups in canonical order.
xa_air_rt_core_routines() ->
    _Th1 = xa_air_rt_core_vec_io_routines(),
    _Th2 = xa_append_fast(xa_air_rt_core_str_routines(), _Th1),
    _Th3 = xa_append_fast(xa_air_rt_core_list_routines(), _Th2),
    _Th4 = xa_append_fast(xa_air_rt_core_num_routines(), _Th3),
    _Th5 = xa_append_fast(xa_air_rt_core_gc_routines(), _Th4),
    xa_append_fast(xa_air_rt_core_io_err_routines(), _Th5).

%% Lowers the standalone M4a core runtime module (xa_rt_core) for a given target architecture.
xa_air_rt_core_mod(Target) ->
    Forms = xa_append_fast(xa_air_rt_core_data(), xa_air_rt_core_routines()),
    xa_air_rt_lower_mod("xa_rt_core", Forms, Target).

%% Identifies runtime builtins using the variadic ABI (arity = -1) in the function-label table.
xa_air_rt_variadic_rt_p(Nm) ->
    ((Nm =:= "rt_b_vec") orelse
        (Nm =:= "rt_b_list") orelse
        (Nm =:= "rt_b_append") orelse
        (Nm =:= "rt_b_string_append") orelse
        (Nm =:= "rt_b_print") orelse
        (Nm =:= "rt_b_print_err") orelse
        (Nm =:= "rt_b_error") orelse
        (Nm =:= "rt_b_add") orelse
        (Nm =:= "rt_b_sub") orelse
        (Nm =:= "rt_b_mul") orelse
        (Nm =:= "rt_b_funcall") orelse
        (Nm =:= "rt_b_apply") orelse
        (Nm =:= "rt_b_fx_sub_v") orelse
        (Nm =:= "rt_b_map_new") orelse
        (Nm =:= "rt_b_xa_jit_sandbox") orelse
        (Nm =:= "rt_b_xa_jit_sandbox_stats") orelse
        (Nm =:= "rt_b_xa_jit_sandbox_isolated")).

%% Registers any extra (entry alias ...) labels from a routine's attributes into the label map.
xa_air_rt_reg_entry_aliases(Aliases, Arity, Acc) ->
    case (Aliases =:= nil orelse Aliases =:= []) of
        true -> Acc;
        false ->
            It = al_car(Aliases),
            case ((is_list(It) andalso It =/= []) andalso (al_str(al_car(It)) =:= "entry")) of
                true ->
                    xa_air_rt_reg_entry_aliases(
                        al_cdr(Aliases),
                        Arity,
                        xa_air_rt_reg_entry_names(al_cdr(It), Arity, Acc)
                    );
                false -> xa_air_rt_reg_entry_aliases(al_cdr(Aliases), Arity, Acc)
            end
    end.

%% Inserts each entry-alias symbol into the (label nil arity) dispatch map.
xa_air_rt_reg_entry_names(Names, Arity, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            S = al_str(al_car(Names)),
            xa_air_rt_reg_entry_names(al_cdr(Names), Arity, xa_sb_put(S, [S, nil, Arity], Acc))
    end.

%% Builds the runtime function-label map (name -> (label nil arity)) from lowered AIR-L functions.
xa_air_rt_build_fn_lbl_loop(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Fns),
            Nm = xa_air_fn_name(Fn),
            Arity = case al_truthy(xa_air_rt_variadic_rt_p(Nm)) of
                true -> -1;
                false -> xa_list_len(xa_air_fn_params(Fn))
            end,
            _Th1 = Acc,
            _Th2 = xa_sb_put(Nm, [Nm, nil, Arity], _Th1),
            _Th3 = xa_air_rt_reg_entry_aliases(xa_air_fn_attrs(Fn), Arity, _Th2),
            xa_air_rt_build_fn_lbl_loop(al_cdr(Fns), _Th3)
    end.

%% Returns the function-label map for the M4a core runtime plus the hand-assembled rt_gc_entry trampoline.
xa_air_rt_core_fn_lbl_map() ->
    M0 = xa_air_rt_build_fn_lbl_loop(xa_air_mod_funcs(xa_air_rt_core_mod("x86-64")), #{}),
    xa_sb_put("rt_gc_entry", ["rt_gc_entry", nil, 0], M0).

%% Flattens the static (data ...) forms of core, W1 (num/data/sys), W2 (sb/par), and PAL in merge order: the data
%% prefix of `xa-air-rt-full-merged-forms`, built without touching any routine form.
xa_air_rt_full_data_forms() ->
    xa_air_rt_full_data_forms_pal(xa_air_rt_pal_data()).

%% `xa-air-rt-full-data-forms` over an already computed PAL data list (callers that also index the PAL labels).
xa_air_rt_full_data_forms_pal(Pal) ->
    xa_air_rt_flatten_data(
        [
            xa_air_rt_core_data(),
            xa_air_rt_w1n_data(),
            xa_air_rt_w1d_data(),
            xa_air_rt_w1s_data(),
            xa_air_rt_w2s_data(),
            xa_air_rt_w2p_data(),
            Pal
        ],
        nil
    ).

%% Assembles and merges all static data and layered routines across core, W1 (num/data/sys), W2 (sb/par), and PAL.
xa_air_rt_full_merged_forms() ->
    Dlist = xa_air_rt_full_data_forms(),
    RoutineLists = [
        xa_air_rt_core_routines(),
        xa_air_rt_w1n_routines(),
        xa_air_rt_w1d_routines(),
        xa_air_rt_w1s_routines(),
        xa_air_rt_w2s_routines(),
        xa_air_rt_w2p_routines(),
        xa_air_rt_pal_routines()
    ],
    Routines = xa_air_rt_merge_routine_groups(RoutineLists, nil),
    xa_append_fast(Dlist, Routines).

%% Adds the arch-specific hand-assembled trampolines (GC, closure call, try/unwind, clone, JIT, longjmp) to a label map.
xa_air_rt_add_tramp_lbls(M) ->
    _Th1 = M,
    _Th2 = xa_sb_put("rt_gc_entry", ["rt_gc_entry", nil, 0], _Th1),
    _Th3 = xa_sb_put("rt_call_clo", ["rt_call_clo", nil, 3], _Th2),
    _Th4 = xa_sb_put("rt_call_clo_vec", ["rt_call_clo_vec", nil, 2], _Th3),
    _Th5 = xa_sb_put("rt_b_xa_try", ["rt_b_xa_try", nil, 1], _Th4),
    _Th6 = xa_sb_put("rt_unwind_return", ["rt_unwind_return", nil, 1], _Th5),
    _Th7 = xa_sb_put("rt_clone_thread", ["rt_clone_thread", nil, 4], _Th6),
    _Th8 = xa_sb_put("rt_jit_invoke_tramp", ["rt_jit_invoke_tramp", nil, 7], _Th7),
    _Th9 = xa_sb_put("rt_sb_longjmp", ["rt_sb_longjmp", nil, 1], _Th8),
    _Th10 = xa_sb_put("rt_lib_run_init_on_tc", ["rt_lib_run_init_on_tc", nil, 1], _Th9),
    _Th11 = xa_sb_put("xa_init_program", ["xa_init_program", nil, 0], _Th10),
    xa_sb_put("rt_sha256_blocks_shani", ["rt_sha256_blocks_shani", nil, 3], _Th11).

%% Assembles merged runtime forms for a specific target, layering Win32 PAL overrides only on Windows targets.
xa_air_rt_full_merged_forms_for(Target) ->
    case al_truthy(xa_air_rt_target_windows_p(Target)) of
        true ->
            DataList = [
                xa_air_rt_core_data(),
                xa_air_rt_w1n_data(),
                xa_air_rt_w1d_data(),
                xa_air_rt_w1s_data(),
                xa_air_rt_w2s_data(),
                xa_air_rt_w2p_data(),
                xa_air_rt_pal_data(),
                xa_air_rt_pal_win_data()
            ],
            RoutineLists = [
                xa_air_rt_core_routines(),
                xa_air_rt_w1n_routines(),
                xa_air_rt_w1d_routines(),
                xa_air_rt_w1s_routines(),
                xa_air_rt_w2s_routines(),
                xa_air_rt_w2p_routines(),
                xa_air_rt_pal_routines(),
                xa_air_rt_pal_win_routines()
            ],
            Dlist = xa_air_rt_flatten_data(DataList, nil),
            Routines = xa_air_rt_merge_routine_groups(RoutineLists, nil),
            xa_append_fast(Dlist, Routines);
        false -> xa_air_rt_full_merged_forms()
    end.

%% Lowers the complete merged portable runtime (xa_rt_full) with effect inference for the requested target.
xa_air_rt_full_mod(Target) ->
    xa_air_rt_lower_mod("xa_rt_full", xa_air_rt_full_merged_forms_for(Target), Target).

%% Lowers the full runtime without effect fixup and pairs it with its complete function-label map.
xa_air_rt_full_mod_and_lbl_map(Target) ->
    RtMod = xa_air_rt_lower_mod_opts("xa_rt_full", xa_air_rt_full_merged_forms_for(Target), Target, nil),
    LblMap = xa_air_rt_add_tramp_lbls(xa_air_rt_build_fn_lbl_loop(xa_air_mod_funcs(RtMod), #{})),
    al_cons(RtMod, LblMap).

%% Builds the function-label map directly from raw routine headers without paying full lowering cost.
xa_air_rt_hdr_lbl_loop(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (xa_air_rt_kw_str(al_car(F)) =:= "routine")) of
                true ->
                    Hdr = xa_air_rt_parse_routine_hdr(F),
                    Nm = al_nth(0, Hdr),
                    Params = al_nth(1, Hdr),
                    Attrs = al_nth(3, Hdr),
                    Arity = case al_truthy(xa_air_rt_variadic_rt_p(Nm)) of
                        true -> -1;
                        false -> xa_list_len(Params)
                    end,
                    _Th1 = Acc,
                    _Th2 = xa_sb_put(Nm, [Nm, nil, Arity], _Th1),
                    _Th3 = xa_air_rt_reg_entry_aliases(Attrs, Arity, _Th2),
                    xa_air_rt_hdr_lbl_loop(al_cdr(Forms), _Th3);
                false -> xa_air_rt_hdr_lbl_loop(al_cdr(Forms), Acc)
            end
    end.

%% Returns the complete runtime + trampoline function-label map parsed directly from merged routine headers.
xa_air_rt_full_fn_lbl_map() ->
    xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(xa_air_rt_full_merged_forms(), #{})).

%% Populates the builtin-closure table mapping rt_clo_* labels to (target-fn-label arity) descriptors.
xa_air_rt_bclo_add_specs(Specs, M) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> M;
        false ->
            Sp = al_car(Specs),
            Sfx = al_nth(0, Sp),
            Arity = al_nth(1, Sp),
            Flbl = case al_null(al_cdr(al_cdr(Sp))) of
                true -> ("rt_b_" ++ Sfx);
                false -> al_nth(2, Sp)
            end,
            Clbl = ("rt_clo_" ++ Sfx),
            xa_air_rt_bclo_add_specs(al_cdr(Specs), xa_sb_put(Clbl, [Flbl, Arity], M))
    end.

%% Returns the complete map of first-class builtin closure descriptors (rt_clo_*) emitted on demand.
xa_air_rt_bclo_table() ->
    M0 = xa_air_rt_bclo_add_specs(
        [
            ["cons", 2],
            ["car", 1],
            ["cdr", 1],
            ["cadr", 1],
            ["cddr", 1],
            ["caar", 1],
            ["cdar", 1],
            ["list", -1],
            ["null", 1],
            ["not", 1],
            ["pairp", 1],
            ["symbolp", 1],
            ["stringp", 1],
            ["numberp", 1],
            ["functionp", 1],
            ["eq", 2],
            ["equal", 2],
            ["append", -1],
            ["reverse", 1],
            ["length", 1],
            ["nth", 2],
            ["elt", 2],
            ["assoc", 2],
            ["member", 2],
            ["add", -1],
            ["sub", -1],
            ["mul", -1],
            ["div", 2, "rt_div2"],
            ["mod", 2, "rt_mod2"],
            ["lt", 2],
            ["gt", 2],
            ["le", 2],
            ["ge", 2],
            ["num_eq", 2],
            ["string_length", 1],
            ["string_ref", 2],
            ["substring", 3],
            ["string_append", -1],
            ["string_downcase", 1],
            ["char_code", 1],
            ["string_to_symbol", 1],
            ["symbol_to_string", 1],
            ["string_to_number", 1],
            ["number_to_string", 1],
            ["funcall", -1],
            ["apply", -1],
            ["read_file", 1],
            ["write_file", 2],
            ["write_stdout", 1],
            ["read_line", 0],
            ["cli_args", 0],
            ["format_sexp", 1],
            ["format_program", 1],
            ["parse_lisp", 1],
            ["print", -1],
            ["print_err", -1],
            ["xa_try", 1],
            ["error", -1],
            ["vec", -1],
            ["vec_ref", 2],
            ["vec_set", 3],
            ["vec_len", 1],
            ["vecp", 1],
            ["make_map", 0],
            ["map", -1, "rt_b_map_new"],
            ["map_get", 2],
            ["map_put", 3],
            ["map_has", 2],
            ["map_del", 2],
            ["map_len", 1],
            ["map_keys", 1],
            ["mapp", 1],
            ["bytes_byte", 1],
            ["bytes_u32", 1],
            ["bytes_u64", 1],
            ["bytes_concat", 1],
            ["bytes_patch_u32", 3],
            ["bytes_write_file", 3],
            ["spawn", 2],
            ["self", 0],
            ["pidp", 1],
            ["send", 2],
            ["recv", 0],
            ["recv_timeout", 1],
            ["recv_mbox_raw", 1],
            ["recv_deadline", 1],
            ["recv_stash_put", 1],
            ["recv_stash_take", 0],
            ["monitor", 1],
            ["node_listen", 2],
            ["node_connect", 3],
            ["make_pid", 2],
            ["char_code_at", 2],
            ["string_eq_at", 3],
            ["string_find", 3],
            ["string_join", 2],
            ["xa_jit_call", 3],
            ["xa_jit_sandbox", -1],
            ["fx_add", 2],
            ["fx_sub", -1, "rt_b_fx_sub_v"],
            ["fx_mul", 2],
            ["fx_div", 2],
            ["fx_mod", 2],
            ["fx_lt", 2],
            ["fx_gt", 2],
            ["fx_le", 2],
            ["fx_ge", 2],
            ["fx_eq", 2],
            ["fxand", 2],
            ["fxor", 2],
            ["fxxor", 2],
            ["fxshl", 2],
            ["fxshr", 2],
            ["sys_argv", 0],
            ["sys_stat", 1],
            ["sys_lstat", 1],
            ["sys_readlink", 1],
            ["sys_getcwd", 0],
            ["append_file", 2],
            ["sys_mkdir", 1],
            ["sys_rename", 2],
            ["sys_unlink", 1],
            ["sys_time_ns", 0],
            ["sys_readdir", 1],
            ["sys_exec", 2],
            ["proc_spawn", 1],
            ["proc_write", 2],
            ["proc_read_line", 1],
            ["proc_wait", 1],
            ["bytes_u32_at", 2],
            ["bytes_u64_at", 2],
            ["mmap_file", 1],
            ["f64_vec_axpy", 3],
            ["xa_jit_sandbox_stats", -1],
            ["unix_listen", 1],
            ["unix_accept", 1],
            ["unix_connect", 1],
            ["unix_read_line_bounded", 3],
            ["unix_read_line", 1],
            ["unix_write_bounded", 3],
            ["unix_write", 2],
            ["unix_close", 1],
            ["write_elf_raw", 2],
            ["shm_ring_attach", 1],
            ["shm_ring_call", 3],
            ["shm_ring_close", 1]
        ],
        #{}
    ),
    M1 = xa_air_rt_bclo_add_specs(
        [
            ["bytes_skip_ws", 2],
            ["bytes_scan_atom", 2],
            ["bytes_find_byte", 3],
            ["bytes_find_non_ascii", 2],
            ["bytes_find_byte_in", 4],
            ["bytes_find_json_special", 3],
            ["bytes_skip_json_ws", 3],
            ["strbuf_new", 1],
            ["strbufp", 1],
            ["strbuf_len", 1],
            ["strbuf_to_str", 1],
            ["strbuf_clear", 1],
            ["strbuf_push_byte", 2],
            ["strbuf_push_str", 2],
            ["strbuf_push_i64", 2],
            ["strbuf_push_slice", 4],
            ["bytes_i64_at", 2],
            ["slice", 3],
            ["slicep", 1],
            ["slice_len", 1],
            ["slice_ref", 2],
            ["slice_to_string", 1],
            ["slice_to_symbol", 1],
            ["slice_eq", 2],
            ["map_from_pairs", 1],
            ["map_merge", 2],
            ["f64_vec_from_list", 1],
            ["f64_vec_len", 1],
            ["f64_vec_ref", 2],
            ["f64_vec_dot", 2],
            ["f64", 1],
            ["f64_to_int", 1],
            ["f64_to_str", 1],
            ["f64p", 1],
            ["f64_add", 2],
            ["f64_sub", 2],
            ["f64_mul", 2],
            ["f64_div", 2],
            ["f64_sqrt", 1],
            ["f64_lt", 2],
            ["f64_gt", 2],
            ["f64_eq", 2],
            ["pmap", 2],
            ["len", 1],
            ["at", 2],
            ["put", 3],
            ["str", 1],
            ["sym", 1],
            ["int", 1],
            ["i64_vecp", 1],
            ["i64_vec_len", 1],
            ["i64_vec_make", 2],
            ["i64_vec_from_list", 1],
            ["i64_vec_ref", 2],
            ["i64_vec_set", 3],
            ["i64_vec_sum", 1],
            ["f64_vec_add", 2],
            ["f64_vec_mul", 2],
            ["f64_vec_scale", 2],
            ["f64_vec_sum", 1],
            ["f64_vec_set", 3],
            ["f32_vec_make", 2],
            ["f32_vec_from_list", 1],
            ["f32_vecp", 1],
            ["f64_vecp", 1],
            ["f32_vec_len", 1],
            ["f32_vec_ref", 2],
            ["f32_vec_set", 3],
            ["f32_vec_dot", 2],
            ["f32_vec_add", 2],
            ["f32_vec_scale", 2],
            ["f32_vec_sum", 1],
            ["i32_vec_make", 2],
            ["i32_vec_from_list", 1],
            ["i32_vecp", 1],
            ["i32_vec_len", 1],
            ["i32_vec_ref", 2],
            ["i32_vec_set", 3],
            ["i32_vec_add", 2],
            ["i32_vec_dot", 2],
            ["i32_vec_sum", 1],
            ["u8_vec_make", 2],
            ["u8_vec_from_list", 1],
            ["u8_vecp", 1],
            ["u8_vec_len", 1],
            ["u8_vec_ref", 2],
            ["u8_vec_set", 3],
            ["u8_vec_find", 3],
            ["u8_vec_copy_str", 3],
            ["u8_vec_sum", 1],
            ["pmap_vec", 2],
            ["pfold", 4],
            ["par_run", 1],
            ["future", 1],
            ["force", 1],
            ["futurep", 1],
            ["sha256", 1],
            ["hmac_sha256", 2],
            ["xa_jit_sandbox_isolated", -1]
        ],
        M0
    ),
    M2 = xa_air_rt_bclo_add_specs(
        [
            ["ffi_ptr_add", 2, "rt_ffi_ptr_add"],
            ["ffi_read_bytes", 2, "rt_ffi_read_bytes"],
            ["ffi_write_bytes", 3, "rt_ffi_write_bytes"],
            ["ffi_read_str", 2, "rt_ffi_read_str"],
            ["ffi_read_cstr", 2, "rt_ffi_read_cstr"],
            ["ffi_read_i64", 2, "rt_ffi_read_i64"],
            ["ffi_write_i64", 3, "rt_ffi_write_i64"],
            ["ffi_read_f64", 2, "rt_ffi_read_f64"],
            ["ffi_write_f64", 3, "rt_ffi_write_f64"],
            ["ffi_read_u8", 2, "rt_ffi_read_u8"],
            ["ffi_write_u8", 3, "rt_ffi_write_u8"],
            ["ffi_memcpy", 3, "rt_ffi_memcpy"],
            ["ffi_memset", 3, "rt_ffi_memset"],
            ["ffi_read_f64_vec", 2, "rt_ffi_read_f64_vec"],
            ["ffi_read_f64_vec_into", 3, "rt_ffi_read_f64_vec_into"],
            ["ffi_write_f64_vec", 3, "rt_ffi_write_f64_vec"],
            ["ffi_read_i64_vec", 2, "rt_ffi_read_i64_vec"],
            ["ffi_write_i64_vec", 3, "rt_ffi_write_i64_vec"],
            ["ffi_f64_dot_ptr", 3, "rt_ffi_f64_dot_ptr"],
            ["ffi_f64_dot_norm_ptr", 3, "rt_ffi_f64_dot_norm_ptr"],
            ["ffi_alloc_buf", 1, "rt_ffi_alloc_buf"],
            ["ffi_free_buf", 2, "rt_ffi_free_buf"],
            ["sys_fd_read_ptr", 3],
            ["sys_fd_read_exact_ptr", 3],
            ["sys_fd_write_ptr", 3],
            ["sys_fd_read_bytes", 2],
            ["sys_fd_write_bytes", 4]
        ],
        M1
    ),
    M2.

%% Checks whether a string label is a fresh rt_clo_* entry in tbl (rejecting non-'r' prefixes before hashing).
xa_air_rt_new_bclo_p(Lbl, Tbl, Seen) ->
    case (al_len(Lbl) >= 7) of
        true ->
            case (al_at(Lbl, 0) =:= 114) of
                true ->
                    case al_truthy(string_eq_at(Lbl, 0, "rt_clo_")) of
                        true ->
                            case al_truthy(xa_sb_has_p(Lbl, Tbl)) of
                                true ->
                                    (not al_truthy(xa_sb_has_p(Lbl, Seen)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Records a referenced builtin closure label once if present in the builtin-closure table. Every table key
%% starts with "rt_clo_", so a non-allocating prefix test rejects all other strings before any hashing.
xa_air_rt_add_bclo(Lbl, Tbl, Seen, Acc) ->
    case (is_list(Lbl) andalso al_truthy(xa_air_rt_new_bclo_p(Lbl, Tbl, Seen))) of
        true -> [xa_sb_put(Lbl, true, Seen) | al_cons(Lbl, Acc)];
        false -> al_cons(Seen, Acc)
    end.

%% Resolves a __xa_b_* or builtin name from h.clo.new to its canonical rt_clo_* label.
xa_air_rt_resolve_clo_lbl(Cname) ->
    Subnm = case ((al_len(Cname) >= 7) andalso (al_sub(Cname, 0, 7) =:= "__xa_b_")) of
        true -> al_sub(Cname, 7, al_len(Cname));
        false -> Cname
    end,
    Bi = xa_builtin_info(Subnm),
    case (not (Bi =:= nil orelse Bi =:= [])) of
        true -> al_nth(2, Bi);
        false -> Cname
    end.

%% Pushes vector elements onto an iterative scan stack for S-expression builtin-closure discovery.
xa_air_rt_push_vec_elems(V, I, N, Stk) ->
    case (I >= N) of
        true -> Stk;
        false -> xa_air_rt_push_vec_elems(V, al_wrap((I + 1)), N, al_cons(al_at(V, I), Stk))
    end.

%% Fast-rejects the common AIR operand tag symbols so symbol-to-string is never called on them during scanning.
xa_air_rt_air_tag_sym_p(X) ->
    ((X =:= var) orelse
        (X =:= 'imm-i') orelse
        (X =:= 'imm-sym') orelse
        (X =:= 'imm-f') orelse
        (X =:= 'imm-b') orelse
        (X =:= type) orelse
        (X =:= blk)).

%% Walks a list spine and deferred work stack without allocating cons cells for list traversal or 2-element AIR
%% operands, preserving exact left-to-right pair order and right-to-left vector element order with compact code.
xa_air_rt_scan_list_bclos(Xs, Stk, Tbl, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> case (Stk =:= nil orelse Stk =:= []) of
            true -> al_cons(Seen, Acc);
            false -> xa_air_rt_scan_list_bclos(al_car(Stk), al_cdr(Stk), Tbl, Seen, Acc)
        end;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> Hd = al_car(Xs),
            Tl = al_cdr(Xs),
            case (is_list(Hd) andalso Hd =/= []) of
                true -> H1 = al_car(Hd),
                H2 = al_cdr(Hd),
                case ((is_list(H2) andalso H2 =/= []) andalso
                    al_null(al_cdr(H2)) andalso
                    is_atom(H1) andalso
                    al_truthy(xa_air_rt_air_tag_sym_p(H1))) of
                    true ->
                        V = al_car(H2),
                        case is_list(V) of
                            true -> case al_truthy(xa_air_rt_new_bclo_p(V, Tbl, Seen)) of
                                true -> xa_air_rt_scan_list_bclos(Tl, Stk, Tbl, xa_sb_put(V, true, Seen), al_cons(V, Acc));
                                false -> xa_air_rt_scan_list_bclos(Tl, Stk, Tbl, Seen, Acc)
                            end;
                            false -> case (is_number(V) orelse (V =:= nil orelse V =:= []) orelse is_float(V)) of
                                true -> xa_air_rt_scan_list_bclos(Tl, Stk, Tbl, Seen, Acc);
                                false -> xa_air_rt_scan_list_bclos(
                                    H2,
                                    case (Tl =:= nil orelse Tl =:= []) of
                                        true -> Stk;
                                        false -> al_cons(Tl, Stk)
                                    end,
                                    Tbl,
                                    Seen,
                                    Acc
                                )
                            end
                        end;
                    false ->
                        xa_air_rt_scan_list_bclos(
                            Hd,
                            case (Tl =:= nil orelse Tl =:= []) of
                                true -> Stk;
                                false -> al_cons(Tl, Stk)
                            end,
                            Tbl,
                            Seen,
                            Acc
                        )
                end;
                false -> case is_list(Hd) of
                    true -> case al_truthy(xa_air_rt_new_bclo_p(Hd, Tbl, Seen)) of
                        true -> xa_air_rt_scan_list_bclos(Tl, Stk, Tbl, xa_sb_put(Hd, true, Seen), al_cons(Hd, Acc));
                        false -> xa_air_rt_scan_list_bclos(Tl, Stk, Tbl, Seen, Acc)
                    end;
                    false -> case is_atom(Hd) of
                        true -> case al_truthy(xa_air_rt_air_tag_sym_p(Hd)) of
                            true -> xa_air_rt_scan_list_bclos(Tl, Stk, Tbl, Seen, Acc);
                            false ->
                                S = symbol_to_string(Hd),
                                case al_truthy(xa_air_rt_new_bclo_p(S, Tbl, Seen)) of
                                    true -> xa_air_rt_scan_list_bclos(Tl, Stk, Tbl, xa_sb_put(S, true, Seen), al_cons(S, Acc));
                                    false -> xa_air_rt_scan_list_bclos(Tl, Stk, Tbl, Seen, Acc)
                                end
                        end;
                        false -> case (is_tuple(Hd) andalso element(1, Hd) =:= al_vec) of
                            true -> xa_air_rt_scan_list_bclos(
                                xa_air_rt_push_vec_elems(Hd, 0, al_len(Hd), nil),
                                case (Tl =:= nil orelse Tl =:= []) of
                                    true -> Stk;
                                    false -> al_cons(Tl, Stk)
                                end,
                                Tbl,
                                Seen,
                                Acc
                            );
                            false -> xa_air_rt_scan_list_bclos(Tl, Stk, Tbl, Seen, Acc)
                        end
                    end
                end
            end;
            false -> case (is_list(Xs) orelse is_atom(Xs) orelse (is_tuple(Xs) andalso element(1, Xs) =:= al_vec)) of
                true -> xa_air_rt_scan_list_bclos([Xs], Stk, Tbl, Seen, Acc);
                false -> xa_air_rt_scan_list_bclos(nil, Stk, Tbl, Seen, Acc)
            end
        end
    end.

%% Iteratively walks AIR/compiler data structures to find all referenced rt_clo_* builtin closure labels.
xa_air_rt_scan_sexp_bclos(Stk, Tbl, Seen, Acc) ->
    xa_air_rt_scan_list_bclos(Stk, nil, Tbl, Seen, Acc).

%% Scans one block's instructions (including h.clo.new callees) for referenced builtin closure labels.
xa_air_rt_collect_insts_bclos(Insts, I, N, Tbl, Seen, Acc) ->
    case (I >= N) of
        true -> al_cons(Seen, Acc);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            Args = xa_air_inst_args(Ins),
            case ((al_len(Op) =:= 9) andalso (Op =:= "h.clo.new")) of
                true ->
                    Lbl = xa_air_rt_resolve_clo_lbl(xa_air_v_callee_name(Args)),
                    Res1 = case (is_list(Lbl) andalso al_truthy(xa_air_rt_new_bclo_p(Lbl, Tbl, Seen))) of
                        true -> xa_air_rt_scan_list_bclos(Args, nil, Tbl, xa_sb_put(Lbl, true, Seen), al_cons(Lbl, Acc));
                        false -> xa_air_rt_scan_list_bclos(Args, nil, Tbl, Seen, Acc)
                    end,
                    xa_air_rt_collect_insts_bclos(Insts, al_wrap((I + 1)), N, Tbl, al_car(Res1), al_cdr(Res1));
                false ->
                    Res1_1 = xa_air_rt_scan_list_bclos(Args, nil, Tbl, Seen, Acc),
                    xa_air_rt_collect_insts_bclos(Insts, al_wrap((I + 1)), N, Tbl, al_car(Res1_1), al_cdr(Res1_1))
            end
    end.

%% Scans all basic blocks and terminators of a function for referenced builtin closure labels.
xa_air_rt_collect_blks_bclos(Blks, B, Nb, Tbl, Seen, Acc) ->
    case (B >= Nb) of
        true -> al_cons(Seen, Acc);
        false ->
            Blk = xa_air_v_blk_at(Blks, B),
            Insts = xa_air_blk_insts(Blk),
            R0 = xa_air_rt_collect_insts_bclos(Insts, 0, xa_air_v_ninsts(Insts), Tbl, Seen, Acc),
            Tm = xa_air_blk_term(Blk),
            R1 = case (Tm =:= nil orelse Tm =:= []) of
                true -> R0;
                false -> xa_air_rt_scan_sexp_bclos(xa_air_term_args(Tm), Tbl, al_car(R0), al_cdr(R0))
            end,
            xa_air_rt_collect_blks_bclos(Blks, al_wrap((B + 1)), Nb, Tbl, al_car(R1), al_cdr(R1))
    end.

%% Scans all functions in a lowered module for referenced builtin closure labels.
xa_air_rt_collect_fns_bclos(Fns, Tbl, Seen, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(Seen, Acc);
        false ->
            Blks = xa_air_fn_blocks(al_car(Fns)),
            R = xa_air_rt_collect_blks_bclos(Blks, 0, xa_air_v_nblks(Blks), Tbl, Seen, Acc),
            xa_air_rt_collect_fns_bclos(al_cdr(Fns), Tbl, al_car(R), al_cdr(R))
    end.

%% Collects the deduplicated list of rt_clo_* builtin closures needed across lowered AIR and compiler data/quotes.
xa_air_rt_collect_bclo_refs(Lmod, Cmod) ->
    Tbl = xa_air_rt_bclo_table(),
    R0 = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> [#{}];
        false -> xa_air_rt_collect_fns_bclos(xa_air_mod_funcs(Lmod), Tbl, #{}, nil)
    end,
    R1 = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> R0;
        false -> xa_air_rt_scan_sexp_bclos(xa_air_mod_data(Lmod), Tbl, al_car(R0), al_cdr(R0))
    end,
    R2 = case (Cmod =:= nil orelse Cmod =:= []) of
        true -> R1;
        false -> xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(Cmod), Tbl, al_car(R1), al_cdr(R1))
    end,
    R3 = case (Cmod =:= nil orelse Cmod =:= []) of
        true -> R2;
        false -> xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(Cmod), Tbl, al_car(R2), al_cdr(R2))
    end,
    lists:reverse(al_cdr(R3)).

%% Maps an AIR trap kind string (type, bounds, div0, fuel, stack, etc.) to its runtime trap routine label.
xa_air_rt_trap_label(Kind) ->
    case (Kind =:= "type") of
        true -> "rt_err_type";
        false -> case (Kind =:= "pair") of
            true -> "rt_err_pair";
            false -> case (Kind =:= "int") of
                true -> "rt_err_not_num";
                false -> case (Kind =:= "i64") of
                    true -> "rt_err_i64_val";
                    false -> case (Kind =:= "bounds") of
                        true -> "rt_prim_oob";
                        false -> case (Kind =:= "div0") of
                            true -> "rt_div_zero";
                            false -> case (Kind =:= "arity") of
                                true -> "rt_err_arity";
                                false -> case (Kind =:= "overflow") of
                                    true -> "rt_err_i64raw_ovf";
                                    false -> case (Kind =:= "cap") of
                                        true -> "rt_sb_cap_err";
                                        false -> case (Kind =:= "stack") of
                                            true -> "rt_sb_stack_err";
                                            false -> case (Kind =:= "fuel") of
                                                true -> "rt_sandbox_fuel_err";
                                                false -> case (Kind =:= "oom") of
                                                    true -> "rt_gc_oom";
                                                    false -> "rt_err_type"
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

%% Adds both the underlying builtin function and rt_clo_* label referenced by an h.clo.new callee.
xa_air_rt_shake_add_clo_ref(Cname, Acc) ->
    Subnm = case ((al_len(Cname) >= 7) andalso (al_sub(Cname, 0, 7) =:= "__xa_b_")) of
        true -> al_sub(Cname, 7, al_len(Cname));
        false -> Cname
    end,
    Bi = xa_builtin_info(Subnm),
    case (Bi =:= nil orelse Bi =:= []) of
        true -> al_cons(Cname, Acc);
        false -> [al_nth(1, Bi) | al_cons(al_nth(2, Bi), Acc)]
    end.

%% Extracts all direct and implicit runtime routine dependencies from one lowered AIR instruction for tree shaking.
xa_air_rt_shake_fn_refs_inst(Ins, Acc) ->
    Op0 = xa_air_inst_op(Ins),
    Op = case is_list(Op0) of
        true -> Op0;
        false -> al_str(Op0)
    end,
    Args = xa_air_inst_args(Ins),
    case ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.rt")) of
        true -> al_cons(xa_air_v_callee_name(Args), Acc);
        false -> case (Op =:= "l.sym.addr") of
            true -> al_cons(begin
    A0 = xa_air_v_op_arg1(al_nth(0, Args)),
    case is_list(A0) of
        true -> A0;
        false -> al_str(A0)
    end
end, Acc);
            false -> case (Op =:= "h.clo.new") of
                true -> Acc1 = case (xa_list_len(Args) > 1) of
                    true -> al_cons("rt_alloc_clo", Acc);
                    false -> Acc
                end,
                xa_air_rt_shake_add_clo_ref(xa_air_v_callee_name(Args), Acc1);
                false -> case (Op =:= "h.const") of
                    true -> case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                        true ->
                            al_cons(begin
    A0_1 = xa_air_v_op_arg1(al_car(Args)),
    case is_list(A0_1) of
        true -> A0_1;
        false -> al_str(A0_1)
    end
end, Acc);
                        false -> Acc
                    end;
                    false -> case (Op =:= "h.arena.enter") of
                        true -> al_cons("rt_arena_enter", Acc);
                        false -> case (Op =:= "h.arena.exit") of
                            true -> ["rt_arena_exit" | al_cons("rt_arena_exit_mv", Acc)];
                            false -> case (Op =:= "h.catch.enter") of
                                true -> al_cons("rt_err_catch_depth", Acc);
                                false -> case ((Op =:= "call.clo") orelse (Op =:= "h.mv.call")) of
                                    true -> al_cons("rt_call_clo", Acc);
                                    false -> case ((Op =:= "l.alloc") orelse (Op =:= "l.alloc.fill")) of
                                        true -> ["rt_alloc" | ["rt_alloc_slow" | al_cons("rt_rem_slot", Acc)]];
                                        false -> case (Op =:= "l.store.wb") of
                                            true -> al_cons("rt_rem_slot", Acc);
                                            false -> case ((Op =:= "l.sdiv") orelse (Op =:= "l.udiv") orelse (Op =:= "l.srem") orelse (Op =:= "l.urem")) of
                                                true -> al_cons("rt_div_zero", Acc);
                                                false -> Acc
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

%% Extracts direct and implicit runtime routine dependencies from a block terminator (tailcalls, catch-ret, traps).
xa_air_rt_shake_fn_refs_term(Tm, Acc) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> Acc;
        false ->
            Op0 = xa_air_term_op(Tm),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            Args = xa_air_term_args(Tm),
            case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u") orelse (Op =:= "tailcall.rt")) of
                true -> al_cons(xa_air_v_callee_name(Args), Acc);
                false -> case (Op =:= "tailcall.clo") of
                    true -> al_cons("rt_call_clo", Acc);
                    false -> case (Op =:= "h.catch-ret") of
                        true -> ["rt_arena_unwind_to" | al_cons("rt_unwind_return", Acc)];
                        false -> case (Op =:= "trap") of
                            true -> case (is_list(Args) andalso Args =/= []) of
                                true ->
                                    K0 = xa_air_v_op_arg1(al_car(Args)),
                                    Kind = case is_list(K0) of
                                        true -> K0;
                                        false -> al_str(K0)
                                    end,
                                    al_cons(case (Kind =:= "user") of
    true -> "rt_b_error";
    false -> xa_air_rt_trap_label(Kind)
end, Acc);
                                false -> Acc
                            end;
                            false -> case (Op =:= "unreachable") of
                                true -> al_cons("rt_err_type", Acc);
                                false -> Acc
                            end
                        end
                    end
                end
            end
    end.

%% Collects runtime routine references across all instructions in a basic block.
xa_air_rt_shake_scan_insts(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_rt_shake_scan_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                xa_air_rt_shake_fn_refs_inst(xa_air_v_inst_at(Insts, I), Acc)
            )
    end.

%% Collects runtime routine references across all blocks and terminators of an AIR function.
xa_air_rt_shake_scan_blks(Blks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            _Th1 = Acc,
            _Th2 = xa_air_rt_shake_scan_insts(Insts, 0, xa_air_v_ninsts(Insts), _Th1),
            _Th3 = xa_air_rt_shake_fn_refs_term(xa_air_blk_term(Blk), _Th2),
            xa_air_rt_shake_scan_blks(Blks, al_wrap((I + 1)), N, _Th3)
    end.

%% Scans every function in a user AIR module to seed the runtime tree-shaker root set.
xa_air_rt_shake_scan_mod_fns(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false ->
            Blks = xa_air_fn_blocks(al_car(Fns)),
            xa_air_rt_shake_scan_mod_fns(
                al_cdr(Fns),
                xa_air_rt_shake_scan_blks(Blks, 0, xa_air_v_nblks(Blks), Acc)
            )
    end.

%% Maps each (entry ...) alias label back to its canonical defining routine name.
xa_air_rt_shake_collect_entry_names(Names, Canon, AliasM) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> AliasM;
        false ->
            xa_air_rt_shake_collect_entry_names(
                al_cdr(Names),
                Canon,
                xa_sb_put(al_str(al_car(Names)), Canon, AliasM)
            )
    end.

%% Extracts (entry ...) aliases from a routine's attribute list into the canonical-name alias map.
xa_air_rt_shake_reg_attr_aliases(Attrs, Canon, AliasM) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> AliasM;
        false ->
            It = al_car(Attrs),
            case ((is_list(It) andalso It =/= []) andalso (al_str(al_car(It)) =:= "entry")) of
                true ->
                    xa_air_rt_shake_reg_attr_aliases(
                        al_cdr(Attrs),
                        Canon,
                        xa_air_rt_shake_collect_entry_names(al_cdr(It), Canon, AliasM)
                    );
                false -> xa_air_rt_shake_reg_attr_aliases(al_cdr(Attrs), Canon, AliasM)
            end
    end.

%% Builds function-lookup, alias-to-canonical, and always-kept rt_err_* maps for lowered runtime tree shaking.
xa_air_rt_shake_build_rt_maps(Fns, FnM, AliasM, AlwaysAcc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> [FnM, AliasM, AlwaysAcc];
        false ->
            Fn = al_car(Fns),
            Nm = xa_air_fn_name(Fn),
            FnM1 = xa_sb_put(Nm, Fn, FnM),
            AliasM1 = xa_air_rt_shake_reg_attr_aliases(xa_air_fn_attrs(Fn), Nm, xa_sb_put(Nm, Nm, AliasM)),
            Alw1 = case ((al_len(Nm) >= 7) andalso (al_sub(Nm, 0, 7) =:= "rt_err_")) of
                true -> al_cons(Nm, AlwaysAcc);
                false -> AlwaysAcc
            end,
            xa_air_rt_shake_build_rt_maps(al_cdr(Fns), FnM1, AliasM1, Alw1)
    end.

%% Computes transitive reachability over lowered AIR runtime functions from the root worklist.
xa_air_rt_shake_worklist(Wl, Visited, AliasM, FnM) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Visited;
        false ->
            Sym = al_car(Wl),
            Rest = al_cdr(Wl),
            Ch = case is_list(Sym) of
                true -> xa_sb_get(Sym, AliasM);
                false -> nil
            end,
            case (Ch =:= nil orelse Ch =:= []) of
                true -> xa_air_rt_shake_worklist(Rest, Visited, AliasM, FnM);
                false ->
                    Cname = al_cdr(Ch),
                    case (not al_null(xa_sb_get(Cname, Visited))) of
                        true -> xa_air_rt_shake_worklist(Rest, Visited, AliasM, FnM);
                        false ->
                            Visited1 = xa_sb_put(Cname, true, Visited),
                            Fh = xa_sb_get(Cname, FnM),
                            Blks = case (Fh =:= nil orelse Fh =:= []) of
                                true -> nil;
                                false -> xa_air_fn_blocks(al_cdr(Fh))
                            end,
                            Refs = case (Blks =:= nil orelse Blks =:= []) of
                                true -> nil;
                                false -> xa_air_rt_shake_scan_blks(Blks, 0, xa_air_v_nblks(Blks), nil)
                            end,
                            xa_air_rt_shake_worklist(xa_rev_prepend(Refs, Rest), Visited1, AliasM, FnM)
                    end
            end
    end.

%% Filters a runtime function list down to routines reached by the tree-shaker.
xa_air_rt_shake_filter_fns(Fns, Visited, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Fns),
            xa_air_rt_shake_filter_fns(
                al_cdr(Fns),
                Visited,
                case al_null(xa_sb_get(xa_air_fn_name(Fn), Visited)) of
                    true -> Acc;
                    false -> al_cons(Fn, Acc)
                end
            )
    end.

%% Tree-shakes an already-lowered AIR runtime module against user-module references, core GC/error roots, and extra roots.
xa_air_rt_shake_mod(UserMod, RtMod, ExtraRoots) ->
    RtFns = xa_air_mod_funcs(RtMod),
    Maps = xa_air_rt_shake_build_rt_maps(RtFns, #{}, #{}, nil),
    FnM = al_nth(0, Maps),
    AliasM = al_nth(1, Maps),
    ErrRoots = al_nth(2, Maps),
    CoreRoots = [
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_gc_run",
        "rt_gc_copy",
        "rt_gc_scan_obj",
        "rt_gc_scan_range",
        "rt_gc_sweep_syms",
        "rt_gc_grow_for",
        "rt_intern_buf",
        "rt_b_string_to_symbol",
        "rt_str_alloc",
        "rt_sb_stack_err",
        "rt_div_zero",
        "rt_prim_oob",
        "rt_b_error",
        "rt_fatal_str",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_arity_clo",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth",
        "rt_arena_enter",
        "rt_arena_exit",
        "rt_arena_exit_mv",
        "rt_arena_unwind_to",
        "rt_alloc_clo"
    ],
    URefs = case (UserMod =:= nil orelse UserMod =:= []) of
        true -> nil;
        false -> xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(UserMod), nil)
    end,
    Wl0 = xa_rev_prepend(ErrRoots, xa_rev_prepend(CoreRoots, xa_rev_prepend(ExtraRoots, URefs))),
    Visited = xa_air_rt_shake_worklist(Wl0, #{}, AliasM, FnM),
    KeptFns = xa_air_rt_shake_filter_fns(RtFns, Visited, nil),
    xa_air_mk_mod(xa_air_mod_name(RtMod), xa_air_mod_data(RtMod), KeptFns, xa_air_mod_attrs(RtMod)).

%% Pushes a list of raw Alien-S v2 AST subforms onto the pre-lowering reachability scan stack.
xa_air_rt_raw_push_list(Xs, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_air_rt_raw_push_list(al_cdr(Xs), al_cons(al_car(Xs), Stk))
    end.

%% Enqueues only initializer expressions from let/let* bindings during raw AST dependency scanning.
xa_air_rt_raw_push_let_inits(Bs, Stk) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Stk;
        false ->
            B = al_car(Bs),
            case ((is_list(B) andalso B =/= []) andalso (xa_list_len(B) >= 3)) of
                true -> xa_air_rt_raw_push_let_inits(al_cdr(Bs), al_cons(al_nth(2, B), Stk));
                false -> xa_air_rt_raw_push_let_inits(al_cdr(Bs), Stk)
            end
    end.

%% Scans an unlowered Alien-S v2 routine body for callee, data, closure, div-zero, and trap dependencies.
xa_air_rt_raw_scan_body(Stk, Target, BcloTbl, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            Form = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_list(Form) of
                true -> case ((al_len(Form) >= 7) andalso (al_sub(Form, 0, 7) =:= "rt_clo_")) of
                    true ->
                        H = xa_sb_get(Form, BcloTbl),
                        xa_air_rt_raw_scan_body(
                            Rem,
                            Target,
                            BcloTbl,
                            case (H =:= nil orelse H =:= []) of
                                true -> al_cons(Form, Acc);
                                false -> [al_car(al_cdr(H)) | al_cons(Form, Acc)]
                            end
                        );
                    false -> xa_air_rt_raw_scan_body(Rem, Target, BcloTbl, Acc)
                end;
                false -> case (not (is_list(Form) andalso Form =/= [])) of
                    true -> xa_air_rt_raw_scan_body(Rem, Target, BcloTbl, Acc);
                    false -> case (not al_truthy(xa_air_proper_list_p(Form))) of
                        true -> xa_air_rt_raw_scan_body([al_car(Form) | al_cons(al_cdr(Form), Rem)], Target, BcloTbl, Acc);
                        false -> Hd = xa_air_rt_kw_str(al_car(Form)),
                        case (Hd =:= "impl") of
                            true -> Branch = xa_air_rt_pick_impl(al_cdr(Form), Target),
                            xa_air_rt_raw_scan_body(
                                case (Branch =:= nil orelse Branch =:= []) of
                                    true -> Rem;
                                    false -> xa_air_rt_raw_push_list(Branch, Rem)
                                end,
                                Target,
                                BcloTbl,
                                Acc
                            );
                            false -> case ((Hd =:= "let") orelse (Hd =:= "let*")) of
                                true -> Stk1 = xa_air_rt_raw_push_list(al_cdr(al_cdr(Form)), Rem),
                                Stk2 = xa_air_rt_raw_push_let_inits(al_nth(1, Form), Stk1),
                                xa_air_rt_raw_scan_body(Stk2, Target, BcloTbl, Acc);
                                false -> case (Hd =:= "let-mv") of
                                    true -> Stk1_1 = xa_air_rt_raw_push_list(al_cdr(al_cdr(al_cdr(Form))), Rem),
                                    Stk2_1 = al_cons(al_nth(2, Form), Stk1_1),
                                    xa_air_rt_raw_scan_body(Stk2_1, Target, BcloTbl, Acc);
                                    false -> case ((Hd =:= "call") orelse
                                        (Hd =:= "call-void") orelse
                                        (Hd =:= "call-rt") orelse
                                        (Hd =:= "tailcall")) of
                                        true -> Nm = xa_air_rt_lbl_str(al_nth(1, Form)),
                                        Stk1_2 = xa_air_rt_raw_push_list(al_cdr(al_cdr(Form)), Rem),
                                        xa_air_rt_raw_scan_body(
                                            Stk1_2,
                                            Target,
                                            BcloTbl,
                                            case is_list(Nm) of
                                                true -> al_cons(Nm, Acc);
                                                false -> Acc
                                            end
                                        );
                                        false -> case ((Hd =:= "call-ext") orelse
                                            (Hd =:= "call-ext-raw") orelse
                                            (Hd =:= "call-ext-void") orelse
                                            (Hd =:= "call-ext-raw-void")) of
                                            true -> xa_air_rt_raw_scan_body(
                                                xa_air_rt_raw_push_list(al_cdr(al_cdr(al_cdr(Form))), Rem),
                                                Target,
                                                BcloTbl,
                                                Acc
                                            );
                                            false -> case ((Hd =:= "call-ext-ty") orelse (Hd =:= "call-ext-raw-ty")) of
                                                true -> xa_air_rt_raw_scan_body(
                                                    xa_air_rt_raw_push_list(al_cdr(al_cdr(al_cdr(al_cdr(Form)))), Rem),
                                                    Target,
                                                    BcloTbl,
                                                    Acc
                                                );
                                                false -> case ((Hd =:= "sys") orelse (Hd =:= "sys-void")) of
                                                    true -> Stk1_3 = xa_air_rt_raw_push_list(al_cdr(al_cdr(Form)), Rem),
                                                    case al_truthy(xa_air_rt_target_pal_sys_p(Target)) of
                                                        true ->
                                                            xa_air_rt_raw_scan_body(
                                                                Stk1_3,
                                                                Target,
                                                                BcloTbl,
                                                                al_cons(xa_air_rt_sys_pal_name(xa_air_rt_lbl_str(al_nth(1, Form))), Acc)
                                                            );
                                                        false -> xa_air_rt_raw_scan_body(Stk1_3, Target, BcloTbl, Acc)
                                                    end;
                                                    false -> case ((Hd =:= "sym-addr") orelse (Hd =:= "data") orelse (Hd =:= "sym")) of
                                                        true -> Nm_1 = xa_air_rt_lbl_str(al_nth(1, Form)),
                                                        xa_air_rt_raw_scan_body(
                                                            Rem,
                                                            Target,
                                                            BcloTbl,
                                                            case is_list(Nm_1) of
                                                                true -> al_cons(Nm_1, Acc);
                                                                false -> Acc
                                                            end
                                                        );
                                                        false -> case ((Hd =:= "call-clo") orelse (Hd =:= "tailcall-clo")) of
                                                            true -> xa_air_rt_raw_scan_body(
                                                                xa_air_rt_raw_push_list(al_cdr(Form), Rem),
                                                                Target,
                                                                BcloTbl,
                                                                al_cons("rt_call_clo", Acc)
                                                            );
                                                            false -> case ((Hd =:= "sdiv") orelse (Hd =:= "udiv") orelse (Hd =:= "srem") orelse (Hd =:= "urem")) of
                                                                true -> xa_air_rt_raw_scan_body(
                                                                    xa_air_rt_raw_push_list(al_cdr(Form), Rem),
                                                                    Target,
                                                                    BcloTbl,
                                                                    al_cons("rt_div_zero", Acc)
                                                                );
                                                                false -> case ((Hd =:= "xa-s-byte-at") orelse (Hd =:= "xa-s-load-u64") orelse (Hd =:= "xa-s-byte-put")) of
                                                                    true -> xa_air_rt_raw_scan_body(
                                                                        xa_air_rt_raw_push_list(al_cdr(al_cdr(Form)), Rem),
                                                                        Target,
                                                                        BcloTbl,
                                                                        al_cons("rt_prim_oob", Acc)
                                                                    );
                                                                    false -> case (Hd =:= "trap") of
                                                                        true -> Kind = xa_air_rt_kw_str(al_nth(1, Form)),
                                                                        xa_air_rt_raw_scan_body(
                                                                            Rem,
                                                                            Target,
                                                                            BcloTbl,
                                                                            al_cons(case (Kind =:= "user") of
                                                                                true -> "rt_b_error";
                                                                                false -> xa_air_rt_trap_label(Kind)
                                                                            end, Acc)
                                                                        );
                                                                        false -> xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(al_cdr(Form), Rem), Target, BcloTbl, Acc)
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

%% Indexes raw merged runtime routines into body, alias, signature, error-root, and label maps in one pass.
xa_air_rt_raw_build_maps_and_lbls(Forms, BodyM, AliasM, Sigs, ErrAcc, LblM) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [BodyM, AliasM, Sigs, ErrAcc, LblM];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (xa_air_rt_kw_str(al_car(F)) =:= "routine")) of
                true ->
                    Hdr = xa_air_rt_parse_routine_hdr(F),
                    Nm = al_nth(0, Hdr),
                    Params = al_nth(1, Hdr),
                    Rets = al_nth(2, Hdr),
                    Attrs = al_nth(3, Hdr),
                    Body = al_nth(4, Hdr),
                    Arity = case al_truthy(xa_air_rt_variadic_rt_p(Nm)) of
                        true -> -1;
                        false -> xa_list_len(Params)
                    end,
                    BodyM1 = xa_sb_put(Nm, Body, BodyM),
                    AliasM1 = xa_air_rt_shake_reg_attr_aliases(Attrs, Nm, xa_sb_put(Nm, Nm, AliasM)),
                    Sigs1 = xa_sb_put(Nm, Rets, Sigs),
                    Err1 = case ((al_len(Nm) >= 7) andalso (al_sub(Nm, 0, 7) =:= "rt_err_")) of
                        true -> al_cons(Nm, ErrAcc);
                        false -> ErrAcc
                    end,
                    LblM1 = xa_air_rt_reg_entry_aliases(Attrs, Arity, xa_sb_put(Nm, [Nm, nil, Arity], LblM)),
                    xa_air_rt_raw_build_maps_and_lbls(al_cdr(Forms), BodyM1, AliasM1, Sigs1, Err1, LblM1);
                false -> xa_air_rt_raw_build_maps_and_lbls(al_cdr(Forms), BodyM, AliasM, Sigs, ErrAcc, LblM)
            end
    end.

%% Convenience wrapper returning the body, alias, signature, and error-root maps for raw pre-lowering shaking.
xa_air_rt_raw_build_maps(Forms, BodyM, AliasM, Sigs, ErrAcc) ->
    R = xa_air_rt_raw_build_maps_and_lbls(Forms, BodyM, AliasM, Sigs, ErrAcc, #{}),
    [al_nth(0, R), al_nth(1, R), al_nth(2, R), al_nth(3, R)].

%% Computes transitive reachability directly on raw Alien-S v2 routine bodies before lowering.
xa_air_rt_raw_worklist(Wl, Visited, AliasM, BodyM, Target, BcloTbl) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Visited;
        false ->
            Sym = al_car(Wl),
            Rest = al_cdr(Wl),
            Ch = case is_list(Sym) of
                true -> xa_sb_get(Sym, AliasM);
                false -> nil
            end,
            case (Ch =:= nil orelse Ch =:= []) of
                true -> xa_air_rt_raw_worklist(Rest, Visited, AliasM, BodyM, Target, BcloTbl);
                false ->
                    Cname = al_cdr(Ch),
                    case (not al_null(xa_sb_get(Cname, Visited))) of
                        true -> xa_air_rt_raw_worklist(Rest, Visited, AliasM, BodyM, Target, BcloTbl);
                        false ->
                            Visited1 = xa_sb_put(Cname, true, Visited),
                            Bh = xa_sb_get(Cname, BodyM),
                            Refs = case (Bh =:= nil orelse Bh =:= []) of
                                true -> nil;
                                false -> xa_air_rt_raw_scan_body(al_cdr(Bh), Target, BcloTbl, nil)
                            end,
                            xa_air_rt_raw_worklist(xa_rev_prepend(Refs, Rest), Visited1, AliasM, BodyM, Target, BcloTbl)
                    end
            end
    end.

%% Keeps all static data forms and only the reachable raw routine forms selected by pre-lowering tree shaking.
xa_air_rt_raw_filter_forms(Forms, Visited, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (xa_air_rt_kw_str(al_car(F)) =:= "routine")) of
                true ->
                    Nm = xa_air_rt_routine_name(F),
                    xa_air_rt_raw_filter_forms(
                        al_cdr(Forms),
                        Visited,
                        case al_null(xa_sb_get(Nm, Visited)) of
                            true -> Acc;
                            false -> al_cons(F, Acc)
                        end
                    );
                false -> xa_air_rt_raw_filter_forms(al_cdr(Forms), Visited, al_cons(F, Acc))
            end
    end.

%% Reports whether target lowers runtime impl arms through the static zero-libc chain (legacy static ELF builds).
xa_air_rt_static_target_p(Target) ->
    (not al_null(xa_air_rt_in_list_p("static", xa_air_rt_target_chain(Target)))).

%% Maps every label declared by a PAL data form list to t.
xa_air_rt_pal_data_label_set(Ds, M) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> M;
        false -> xa_air_rt_pal_data_label_set(al_cdr(Ds), xa_sb_put(al_nth(1, al_car(Ds)), true, M))
    end.

%% Returns true when a PAL data label is an FFI diagnostic string (`rt_d_ffi_*`) needed by zero-libc raw-buffer builtins.
xa_air_rt_pal_ffi_str_p(Nm) ->
    ((al_len(Nm) >= 9) andalso (al_sub(Nm, 0, 9) =:= "rt_d_ffi_")).

%% Maps PAL data labels that static x86-64 ELFs drop unconditionally (excluding `rt_d_ffi_*`, gated by `rt_ffi_trap_msg`).
xa_air_rt_pal_nonffi_label_set(Ds, M) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> M;
        false ->
            Nm = al_nth(1, al_car(Ds)),
            xa_air_rt_pal_nonffi_label_set(
                al_cdr(Ds),
                case al_truthy(xa_air_rt_pal_ffi_str_p(Nm)) of
                    true -> M;
                    false -> xa_sb_put(Nm, true, M)
                end
            )
    end.

%% Drops PAL-only data forms (--lib lifecycle, thread state, Darwin futex table, and unused FFI strings) on static
%% targets; retains `rt_d_ffi_*` error strings when `keep-ffi` is non-nil (static binary uses `ffi-*`/`sys-fd-*-ptr`).
xa_air_rt_drop_pal_data(Forms, PalM, KeepFfi, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            xa_air_rt_drop_pal_data(
                al_cdr(Forms),
                PalM,
                KeepFfi,
                case ((is_list(F) andalso F =/= []) andalso
                    (xa_air_rt_kw_str(al_car(F)) =:= "data") andalso
                    al_pairp(al_cdr(F)) andalso
                    is_list(al_nth(1, F)) andalso
                    al_truthy(xa_sb_has_p(al_nth(1, F), PalM)) andalso
                    (not (al_truthy(KeepFfi) andalso al_truthy(xa_air_rt_pal_ffi_str_p(al_nth(1, F)))))) of
                    true -> Acc;
                    false -> al_cons(F, Acc)
                end
            )
    end.

%% Returns the GC, allocation, symbol, arena and error routines every shaken raw runtime keeps, whatever the program.
xa_air_rt_shake_core_roots() ->
    [
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_gc_run",
        "rt_gc_copy",
        "rt_gc_scan_obj",
        "rt_gc_scan_range",
        "rt_gc_sweep_syms",
        "rt_gc_grow_for",
        "rt_intern_buf",
        "rt_b_string_to_symbol",
        "rt_str_alloc",
        "rt_sb_stack_err",
        "rt_div_zero",
        "rt_prim_oob",
        "rt_b_error",
        "rt_fatal_str",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_arity_clo",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth",
        "rt_arena_enter",
        "rt_arena_exit",
        "rt_arena_exit_mv",
        "rt_arena_unwind_to",
        "rt_alloc_clo"
    ].

%% Select reachable raw routines and, for static x86 ELFs only, their portable data pre-interns (also dropping PAL-only
%% data on static targets), keeping complete signatures and function label map for lowering and lookup.
xa_air_rt_shaken_raw_from_refs_opts(Target, URefs, ExtraRoots, TrimData, Index) ->
    Forms = xa_air_rt_full_merged_forms_for(Target),
    Maps = xa_air_rt_raw_build_maps_and_lbls(Forms, #{}, #{}, xa_air_rt_default_sigs(), nil, #{}),
    BodyM = al_nth(0, Maps),
    AliasM = al_nth(1, Maps),
    Sigs = al_nth(2, Maps),
    ErrRoots = al_nth(3, Maps),
    LblMap = xa_air_rt_add_tramp_lbls(al_nth(4, Maps)),
    Wl0 = xa_rev_prepend(
        ErrRoots,
        xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_rev_prepend(ExtraRoots, URefs))
    ),
    BcloTbl = xa_air_rt_bclo_table(),
    Visited = case al_truthy(TrimData) of
        true -> xa_air_rt_raw_worklist_indexed(Wl0, #{}, AliasM, BodyM, Target, BcloTbl, Index);
        false -> xa_air_rt_raw_worklist(Wl0, #{}, AliasM, BodyM, Target, BcloTbl)
    end,
    KeptForms0 = xa_air_rt_raw_filter_forms(Forms, Visited, nil),
    KeptForms = case al_truthy(xa_air_rt_static_target_p(Target)) of
        true ->
            xa_air_rt_drop_pal_data(
                KeptForms0,
                xa_air_rt_pal_data_label_set(xa_air_rt_pal_data(), #{}),
                (not al_null(xa_sb_get("rt_ffi_trap_msg", Visited))),
                nil
            );
        false -> KeptForms0
    end,
    Dr = xa_air_rt_split_mod_items(KeptForms, nil, nil),
    [
        case al_truthy(TrimData) of
            true -> xa_air_rt_raw_live_data(al_car(Dr), Visited, nil);
            false -> al_car(Dr)
        end,
        al_cdr(Dr),
        Sigs,
        LblMap
    ].

%% Pre-shakes raw merged runtime routines before lowering to skip dead routines, returning (rt-mod . full-lbl-map).
xa_air_rt_shaken_mod_from_refs_opts(Target, URefs, ExtraRoots, FixEffP) ->
    Raw = xa_air_rt_shaken_raw_from_refs(Target, URefs, ExtraRoots),
    Fns0 = xa_air_rt_lower_routines(al_nth(1, Raw), Target, al_nth(2, Raw)),
    Fns = case al_truthy(FixEffP) of
        true -> xa_air_l_fix_effects_opts(Fns0, true);
        false -> Fns0
    end,
    al_cons(xa_air_mk_mod("xa_rt_full", al_nth(0, Raw), Fns, ["privileged"]), al_nth(3, Raw)).

%% Splits the complete merged runtime WITHOUT lowering its routines, returning (data rforms sigs full-lbl-map);
%% lowering each rform with `xa-air-rt-lower-routine-sigs` reproduces `xa-air-rt-full-mod-and-lbl-map` exactly.
xa_air_rt_full_raw_and_lbl_map() ->
    Forms = xa_air_rt_full_merged_forms(),
    Sigs = xa_air_rt_scan_mod_sigs(Forms, xa_air_rt_default_sigs()),
    Dr = xa_air_rt_split_mod_items(Forms, nil, nil),
    [al_car(Dr), al_cdr(Dr), Sigs, xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(Forms, #{}))].

%% Builds a name -> t membership map over raw (routine ...) forms (stands in for lowered-function lookups).
xa_air_rt_rform_names_map(Rforms, M) ->
    case (Rforms =:= nil orelse Rforms =:= []) of
        true -> M;
        false ->
            Nm = xa_air_rt_routine_name(al_car(Rforms)),
            xa_air_rt_rform_names_map(
                al_cdr(Rforms),
                case is_list(Nm) of
                    true -> xa_sb_put(Nm, true, M);
                    false -> M
                end
            )
    end.

%% Returns one lowered function's distinct builtin-closure labels in first-occurrence order (per-function slice
%% of `xa-air-rt-collect-fns-bclos`, so parallel workers can scan their own functions).
xa_air_rt_fn_bclo_list(Fn, Tbl) ->
    Blks = xa_air_fn_blocks(Fn),
    lists:reverse(al_cdr(xa_air_rt_collect_blks_bclos(Blks, 0, xa_air_v_nblks(Blks), Tbl, #{}, nil))).

%% Per-function builtin-closure label lists for a lowered function list (module order).
xa_air_rt_fns_bclo_lists(Fns, Tbl, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_rt_fns_bclo_lists(al_cdr(Fns), Tbl, al_cons(xa_air_rt_fn_bclo_list(al_car(Fns), Tbl), Acc))
    end.

%% Appends the not-yet-seen labels of one ordered label list onto a (seen . acc-rev) accumulator pair.
xa_air_rt_merge_bclo_list(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Seen, Acc);
        false -> case al_truthy(xa_sb_has_p(al_car(Xs), Seen)) of
            true -> xa_air_rt_merge_bclo_list(al_cdr(Xs), Seen, Acc);
            false -> xa_air_rt_merge_bclo_list(al_cdr(Xs), xa_sb_put(al_car(Xs), true, Seen), al_cons(al_car(Xs), Acc))
        end
    end.

%% Folds per-function builtin-closure lists (in module function order) into a global (seen . acc-rev) pair,
%% matching a sequential `xa-air-rt-collect-fns-bclos` scan of the same functions.
xa_air_rt_merge_fn_bclo_lists(Lists, Seen, Acc) ->
    case (Lists =:= nil orelse Lists =:= []) of
        true -> al_cons(Seen, Acc);
        false ->
            M = xa_air_rt_merge_bclo_list(al_car(Lists), Seen, Acc),
            xa_air_rt_merge_fn_bclo_lists(al_cdr(Lists), al_car(M), al_cdr(M))
    end.

%% Same result as `xa-air-rt-collect-bclo-refs` for a runtime module whose functions were scanned per function
%% (`fn-lists`, module order) instead of materialized: then data, `cmod` data and `cmod` quotes are scanned.
xa_air_rt_bclo_refs_from_fn_lists(FnLists, Data, Cmod, Tbl) ->
    R0 = xa_air_rt_merge_fn_bclo_lists(FnLists, #{}, nil),
    R1 = xa_air_rt_scan_sexp_bclos(Data, Tbl, al_car(R0), al_cdr(R0)),
    R2 = case (Cmod =:= nil orelse Cmod =:= []) of
        true -> R1;
        false -> xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(Cmod), Tbl, al_car(R1), al_cdr(R1))
    end,
    R3 = case (Cmod =:= nil orelse Cmod =:= []) of
        true -> R2;
        false -> xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(Cmod), Tbl, al_car(R2), al_cdr(R2))
    end,
    lists:reverse(al_cdr(R3)).

%% Pre-shakes and lowers the portable runtime from a user AIR module's references with optional effect fixup.
xa_air_rt_shaken_mod_and_lbl_map_opts(Target, UserLmod, ExtraRoots, FixEffP) ->
    URefs = case (UserLmod =:= nil orelse UserLmod =:= []) of
        true -> nil;
        false -> xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(UserLmod), nil)
    end,
    xa_air_rt_shaken_mod_from_refs_opts(Target, URefs, ExtraRoots, FixEffP).

%% Pre-shakes and lowers the portable runtime (without effect fixup) together with its full label map.
xa_air_rt_shaken_mod_and_lbl_map(Target, UserLmod, ExtraRoots) ->
    xa_air_rt_shaken_mod_and_lbl_map_opts(Target, UserLmod, ExtraRoots, nil).

%% Returns only the pre-shaken lowered AIR runtime module for a user program and extra roots.
xa_air_rt_shaken_mod(Target, UserLmod, ExtraRoots) ->
    al_car(xa_air_rt_shaken_mod_and_lbl_map_opts(Target, UserLmod, ExtraRoots, nil)).

%% Deduplicates runtime symbol names while preserving stable export order for the JIT symbol table.
xa_air_rt_jit_syms_dedup(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Xs),
            case (is_list(S) andalso al_null(xa_sb_get(S, Seen))) of
                true -> xa_air_rt_jit_syms_dedup(al_cdr(Xs), xa_sb_put(S, true, Seen), al_cons(S, Acc));
                false -> xa_air_rt_jit_syms_dedup(al_cdr(Xs), Seen, Acc)
            end
    end.

%% Emits the x86-64 O(1)-stack return-guard and MV-truncation trampoline (`rt_tail_guard`, `rt_tail_guard_ret`,
%% `rt_tail_guard_chk`) onto an xa-asm accumulator.
%% Entry (via jmp after caller epilogue): rdi..r9 = args 0..5, r10 = clo, r11 = target code addr,
%% rax = guard code (0 = MV truncation only, 1..21 = primitive type guard + MV truncation).
%% Pushes at most one 0-GC-slot frame ([rbp-8] = 0, [rbp-16] = 45-bit exact-order guard state):
%%   bits  2..21: mask_B  (non-fix guards inner to the most recent fix guard)
%%   bit   22   : has_fix (whether code 1 / i64 guard is active)
%%   bits 23..44: mask_A  (non-fix guards outer to the most recent fix guard, shifted by 23)
xa_air_rt_emit_tail_guard_x64_onto(Acc) ->
    xa_asm(
        Acc,
        label("rt_tail_guard"),
        push(0),
        push(1),
        push(7),
        lea_rip(7, "rt_tail_guard_ret"),
        mov_rm(1, 4, 24),
        cmp_rr(1, 7),
        jcc("ne", ".Lrt_tg_push_new"),
        cmp_ri(0, 0),
        jcc("e", ".Lrt_tg_go"),
        cmp_ri(0, 1),
        jcc("ne", ".Lrt_tg_upd_b"),
        mov_rm(1, 4, 32),
        mov_rr(7, 1),
        and_ri(7, 4194300),
        shl_ri(7, 23),
        and_ri(1, -4194304),
        or_rr(1, 7),
        or_ri(1, 4194304),
        mov_mr(4, 32, 1),
        jmp(".Lrt_tg_go"),
        label(".Lrt_tg_upd_b"),
        mov_rr(1, 0),
        mov_ri(7, 1),
        shl_rcl(7),
        mov_rm(1, 4, 32),
        or_rr(1, 7),
        mov_mr(4, 32, 1),
        label(".Lrt_tg_go"),
        pop(7),
        pop(1),
        pop(0),
        jmp_r(11),
        label(".Lrt_tg_push_new"),
        cmp_ri(0, 0),
        jcc("e", ".Lrt_tg_push"),
        cmp_ri(0, 1),
        jcc("ne", ".Lrt_tg_init_b"),
        mov_ri(0, 4194304),
        jmp(".Lrt_tg_push"),
        label(".Lrt_tg_init_b"),
        mov_rr(1, 0),
        mov_ri(0, 1),
        shl_rcl(0),
        label(".Lrt_tg_push"),
        pop(7),
        pop(1),
        add_ri(4, 8),
        push(5),
        mov_rr(5, 4),
        push_i(0),
        push(0),
        call_r(11),
        label("rt_tail_guard_ret"),
        mov_rm(11, 5, -16),
        and_ri(11, 4194300),
        call(".Lrt_tg_chk_mask"),
        mov_rm(11, 5, -16),
        test_ri(11, 4194304),
        jcc("e", ".Lrt_tg_p3"),
        mov_ri(11, 1),
        call("rt_tail_guard_chk"),
        label(".Lrt_tg_p3"),
        mov_rm(11, 5, -16),
        shr_ri(11, 23),
        call(".Lrt_tg_chk_mask"),
        mov_gsi64(224, 0),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label(".Lrt_tg_chk_mask"),
        cmp_ri(11, 0),
        jcc("e", ".Lrt_tg_cm_done"),
        push(11),
        bsf_rr(11, 11),
        call("rt_tail_guard_chk"),
        pop(11),
        lea_rm(10, 11, -1),
        and_rr(11, 10),
        jmp(".Lrt_tg_chk_mask"),
        label(".Lrt_tg_cm_done"),
        ret(),
        label("rt_tail_guard_chk"),
        mov_gsi64(224, 0),
        cmp_ri(11, 0),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(11, 1),
        jcc("ne", ".Lrt_tg_c6"),
        test_ri(0, 7),
        jcc("e", ".Lrt_tg_ok"),
        mov_rr(7, 0),
        mov_rr(6, 0),
        jmp("rt_err_i64_val"),
        label(".Lrt_tg_c6"),
        cmp_ri(11, 6),
        jcc("ne", ".Lrt_tg_c17"),
        cmp_ri(0, 7),
        jcc("e", ".Lrt_tg_ok"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(10, 1),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_c17"),
        cmp_ri(11, 17),
        jcc("ne", ".Lrt_tg_c7"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(10, 0),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 6),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(10, 0, -5),
        and_ri(10, 248),
        cmp_ri(10, 216),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_c7"),
        cmp_ri(11, 7),
        jcc("ne", ".Lrt_tg_tags"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(10, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(10, 0, -5),
        and_ri(10, 248),
        cmp_ri(10, 104),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 120),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 152),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_tags"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(11, 3),
        jcc("ne", ".Lrt_tg_t4"),
        cmp_ri(10, 2),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t4"),
        cmp_ri(11, 4),
        jcc("ne", ".Lrt_tg_t5"),
        cmp_ri(10, 3),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t5"),
        cmp_ri(11, 5),
        jcc("ne", ".Lrt_tg_t9"),
        cmp_ri(10, 1),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t9"),
        cmp_ri(11, 9),
        jcc("ne", ".Lrt_tg_t18"),
        cmp_ri(10, 4),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t18"),
        cmp_ri(11, 18),
        jcc("ne", ".Lrt_tg_sub"),
        cmp_ri(10, 6),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_sub"),
        cmp_ri(10, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(10, 0, -5),
        and_ri(10, 248),
        cmp_ri(11, 2),
        jcc("ne", ".Lrt_tg_s8"),
        cmp_ri(10, 216),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s8"),
        cmp_ri(11, 8),
        jcc("ne", ".Lrt_tg_s10"),
        cmp_ri(10, 168),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s10"),
        cmp_ri(11, 10),
        jcc("ne", ".Lrt_tg_s11"),
        cmp_ri(10, 200),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s11"),
        cmp_ri(11, 11),
        jcc("ne", ".Lrt_tg_s12"),
        cmp_ri(10, 72),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s12"),
        cmp_ri(11, 12),
        jcc("ne", ".Lrt_tg_s13"),
        cmp_ri(10, 136),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s13"),
        cmp_ri(11, 13),
        jcc("ne", ".Lrt_tg_s14"),
        cmp_ri(10, 56),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s14"),
        cmp_ri(11, 14),
        jcc("ne", ".Lrt_tg_s15"),
        cmp_ri(10, 88),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s15"),
        cmp_ri(11, 15),
        jcc("ne", ".Lrt_tg_s16"),
        cmp_ri(10, 184),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s16"),
        cmp_ri(11, 16),
        jcc("ne", ".Lrt_tg_s19"),
        cmp_ri(10, 248),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s19"),
        cmp_ri(11, 19),
        jcc("ne", ".Lrt_tg_s20"),
        cmp_ri(10, 176),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s20"),
        cmp_ri(11, 20),
        jcc("ne", ".Lrt_tg_s21"),
        cmp_ri(10, 120),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s21"),
        cmp_ri(11, 21),
        jcc("ne", "rt_err_type"),
        cmp_ri(10, 152),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_ok"),
        ret()
    ).

%% Raw-pointer FD builtins (`sys-fd-read-ptr`, `sys-fd-read-exact-ptr`, `sys-fd-write-ptr`, which need `io` + `ffi`):
%% their entry routines and builtin closures.
xa_air_rt_raw_fd_ptr_sym_p(S) ->
    ((S =:= "rt_b_sys_fd_read_ptr") orelse
        (S =:= "rt_b_sys_fd_read_exact_ptr") orelse
        (S =:= "rt_b_sys_fd_write_ptr") orelse
        (S =:= "rt_clo_sys_fd_read_ptr") orelse
        (S =:= "rt_clo_sys_fd_read_exact_ptr") orelse
        (S =:= "rt_clo_sys_fd_write_ptr")).

%% Predicate excluding --lib/PAL/FFI routines from the static zero-libc ELF64 JIT symbol table. JIT units, Tier-1
%% sandboxes included, are never granted `ffi`, so nothing that touches raw memory is linkable from one: `rt_ffi_*`,
%% the in-place `rt_fbip_ffi_*`, the `rt_clo_ffi_*` builtin closures and the raw-pointer `sys-fd-*-ptr` symbols.
xa_air_rt_jit_skip_key_p(S) ->
    case is_list(S) of
        true ->
            case ((al_len(S) >= 7) andalso (al_sub(S, 0, 7) =:= "rt_lib_")) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case ((al_len(S) >= 7) andalso (al_sub(S, 0, 7) =:= "rt_pal_")) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case ((al_len(S) >= 7) andalso (al_sub(S, 0, 7) =:= "rt_ffi_")) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case ((al_len(S) >= 12) andalso (al_sub(S, 0, 12) =:= "rt_fbip_ffi_")) of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case ((al_len(S) >= 11) andalso (al_sub(S, 0, 11) =:= "rt_clo_ffi_")) of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case xa_air_rt_raw_fd_ptr_sym_p(S) of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            (S =:= "rt_init_main_tc")
                                                    end
                                            end
                                    end
                            end
                    end
            end;
        false -> nil
    end.

%% Tail-recursively filters out --lib/PAL/FFI symbols from the static JIT symbol list.
xa_air_rt_jit_filter_keys(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            xa_air_rt_jit_filter_keys(
                al_cdr(Xs),
                case al_truthy(xa_air_rt_jit_skip_key_p(X)) of
                    true -> Acc;
                    false -> al_cons(X, Acc)
                end
            )
    end.

%% Builds the complete exported JIT symbol list (runtime functions, trampolines, BSS globals, and rt_clo_* closures).
xa_air_rt_jit_syms_from(Lmap) ->
    Bclo = xa_air_rt_bclo_table(),
    Tramps = [
        "_start",
        "rt_gc_entry",
        "rt_call_clo",
        "rt_call_clo_vec",
        "rt_tail_guard",
        "rt_tail_guard_chk",
        "rt_b_xa_try",
        "rt_unwind_return",
        "rt_bad_ret",
        "rt_try_catch",
        "rt_clone_thread",
        "rt_jit_invoke_tramp",
        "rt_sb_longjmp",
        "rt_sha256_blocks_shani",
        "rt_cons_slow",
        "rt_f64_xmm0_to_int",
        "rt_bytes_notstr",
        "rt_err_i64_r0",
        "rt_err_i64_r1",
        "rt_err_i64_r2",
        "rt_err_i64_r3",
        "rt_err_i64_r4",
        "rt_err_i64_r5",
        "rt_err_i64_r6",
        "rt_err_i64_r7",
        "rt_err_i64_r8",
        "rt_err_i64_r9",
        "rt_err_i64_r10",
        "rt_err_i64_r11",
        "rt_err_i64_r12",
        "rt_err_i64_r13",
        "rt_err_i64_r14",
        "rt_err_i64_r15"
    ],
    Globals = [
        "xa_bss_base",
        "rt_static_roots_start",
        "rt_val_t",
        "rt_val_empty_str",
        "rt_user_cli_list",
        "rt_cli_call_args",
        "rt_static_roots_end",
        "rt_str_empty",
        "rt_jit_symtab",
        "rt_opt_sbworker",
        "rt_dyn_roots_head",
        "rt_mut_roots_head",
        "rt_const_roots_head",
        "rt_arena_stack",
        "rt_rem_head",
        "rt_cli_argc",
        "rt_cli_argv",
        "rt_cli_envp",
        "rt_main_stk_limit",
        "rt_const_frozen",
        "rt_perm_lock",
        "rt_perm_ptr",
        "rt_perm_end",
        "rt_sym_lock",
        "rt_sym_buckets",
        "rt_hash_seed",
        "rt_semi_size",
        "rt_multicore_active",
        "rt_weak_swept",
        "rt_node_id",
        "rt_next_local_id",
        "rt_actor_lock",
        "rt_actor_buckets",
        "rt_mon_fl_lock",
        "rt_mon_freelist",
        "rt_msg_slab_lock",
        "rt_msg_slab_head",
        "rt_msg_slab_cnt",
        "rt_xf_blk_lock",
        "rt_xf_blk_head",
        "rt_xf_blk_cnt",
        "rt_dead_thr_lock",
        "rt_dead_thr_head",
        "rt_pool_lock",
        "rt_pool_inited",
        "rt_pool_nworkers",
        "rt_pool_wake_seq",
        "rt_pool_l0_lock",
        "rt_pool_l0_job",
        "rt_pool_l0_gen",
        "rt_pool_l0_done",
        "rt_pool_l0_scratch",
        "rt_pool_l0_inline_job",
        "rt_pool_l1_lock",
        "rt_pool_l1_job",
        "rt_pool_l1_done",
        "rt_pool_l1_helpers",
        "rt_pool_l1_inline_job",
        "rt_pool_fut_lock",
        "rt_pool_fut_ring",
        "rt_pool_fut_head",
        "rt_pool_fut_tail",
        "rt_peer_lock",
        "rt_peer_buckets",
        "rt_listen_fd",
        "rt_listen_port",
        "rt_tcp_conn_cnt",
        "rt_remote_pend",
        "rt_cpend_next",
        "rt_conn_pend",
        "rt_hs_next",
        "rt_hs_slots",
        "rt_ux_fd_lock",
        "rt_ux_fd_generation",
        "rt_unix_fd_tab",
        "rt_shm_generation",
        "rt_shm_tab",
        "rt_proc_lock",
        "rt_proc_generation",
        "rt_rl_stdin_poison",
        "rt_proc_tab",
        "rt_has_avx2_fma",
        "rt_has_sha_ni"
    ],
    All = xa_append_fast(
        xa_air_rt_jit_filter_keys(maps:keys(Lmap), nil),
        xa_append_fast(Tramps, xa_append_fast(Globals, xa_air_rt_jit_filter_keys(maps:keys(Bclo), nil)))
    ),
    xa_air_rt_jit_syms_dedup(All, #{}, nil).

%% Returns the full deduplicated JIT runtime symbol table derived from the full merged label map.
xa_air_rt_jit_syms() ->
    xa_air_rt_jit_syms_from(xa_air_rt_full_fn_lbl_map()).

%% Tests whether a symbol references any JIT or sandbox runtime entry point or closure.
xa_air_rt_jit_ref_p(Sym) ->
    ((Sym =:= "rt_b_xa_jit_call") orelse
        (Sym =:= "rt_b_xa_jit_sandbox") orelse
        (Sym =:= "rt_b_xa_jit_sandbox_stats") orelse
        (Sym =:= "rt_b_xa_jit_sandbox_isolated") orelse
        (Sym =:= "rt_build_jit_symalist") orelse
        (Sym =:= "rt_clo_xa_jit_call") orelse
        (Sym =:= "rt_clo_xa_jit_sandbox") orelse
        (Sym =:= "rt_clo_xa_jit_sandbox_stats") orelse
        (Sym =:= "rt_clo_xa_jit_sandbox_isolated")).

%% Reports whether any symbol in a reference list invokes JIT or sandbox runtime support.
xa_air_rt_any_jit_ref_p(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_rt_jit_ref_p(al_car(Refs))) of
            true -> true;
            false -> xa_air_rt_any_jit_ref_p(al_cdr(Refs))
        end
    end.

%% Tests whether a compiled module defines a JIT compiler entry function (xa-jit-compile*).
xa_air_rt_jit_fn_name_p(Nm) ->
    ((Nm =:= "xa-jit-compile") orelse
        (Nm =:= "xa-jit-compile-sandbox") orelse
        (Nm =:= "xa_jit_compile") orelse
        (Nm =:= "xa_jit_compile_sandbox")).

%% Reports whether any function in a module is a JIT compiler entry point.
xa_air_rt_any_jit_fn_p(Fns) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_rt_jit_fn_name_p(xa_air_fn_name(al_car(Fns)))) of
            true -> true;
            false -> xa_air_rt_any_jit_fn_p(al_cdr(Fns))
        end
    end.

%% Determines whether a lowered module requires the full JIT symbol table and unshaken runtime exports.
xa_air_rt_mod_uses_jit_p(Lmod) ->
    case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false ->
            case xa_air_rt_any_jit_fn_p(xa_air_mod_funcs(Lmod)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_air_rt_any_jit_ref_p(xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(Lmod), nil)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xa_air_rt_any_jit_ref_p(xa_air_rt_collect_bclo_refs(Lmod, nil))
                    end
            end
    end.

%% Filters candidate JIT symbol names to those actually defined in the linked symbol map.
xa_air_rt_filter_defined_syms(Syms, DefMap, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Syms),
            xa_air_rt_filter_defined_syms(
                al_cdr(Syms),
                DefMap,
                case al_null(xa_sb_get(S, DefMap)) of
                    true -> Acc;
                    false -> al_cons(S, Acc)
                end
            )
    end.

%% Builds a name-presence map from a list of AIR functions for subset parity assertions.
xa_air_rt_fn_names_map(Fns, M) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> M;
        false -> xa_air_rt_fn_names_map(al_cdr(Fns), xa_sb_put(xa_air_fn_name(al_car(Fns)), true, M))
    end.

%% Checks that every function in a list is present in a target name map.
xa_air_rt_fn_subset_p(Fns, TargetM) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> true;
        false -> case al_null(xa_sb_get(xa_air_fn_name(al_car(Fns)), TargetM)) of
            true -> nil;
            false -> xa_air_rt_fn_subset_p(al_cdr(Fns), TargetM)
        end
    end.

%% True when IR instructions a, b are `(15 r lbl)` (lea-rip) then `(71 360 r)`: lbl becomes the gs:[360] landing pad
%% that rt_sb_longjmp jumps to.
xa_air_rt_m4b_pad_pair_p(A, B) ->
    ((is_list(A) andalso A =/= []) andalso
        (is_list(B) andalso B =/= []) andalso
        (al_car(A) =:= 15) andalso
        (al_car(B) =:= 71) andalso
        (al_nth(1, B) =:= 360) andalso
        (al_nth(2, B) =:= al_nth(1, A))).

%% Collects, in order, every rt_sb_longjmp landing-pad label the M4b x86-64 trampoline IR xs publishes in gs:[360].
xa_air_rt_m4b_unwind_pads(Xs, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_air_rt_m4b_pad_pair_p(al_car(Xs), al_car(al_cdr(Xs)))) of
            true -> xa_air_rt_m4b_unwind_pads(al_cdr(al_cdr(Xs)), al_cons(al_nth(2, al_car(Xs)), Acc));
            false -> xa_air_rt_m4b_unwind_pads(al_cdr(Xs), Acc)
        end
    end.

%% Returns the IR instructions after the label `(0 lbl)` in xs, or nil when xs never defines lbl.
xa_air_rt_m4b_after_label(Xs, Lbl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Xs)) andalso
            (al_car(al_car(Xs)) =:= 0) andalso
            (al_nth(1, al_car(Xs)) =:= Lbl)) of
            true -> al_cdr(Xs);
            false -> xa_air_rt_m4b_after_label(al_cdr(Xs), Lbl)
        end
    end.

%% True when the straight-line prefix xs of a landing pad (up to its first label, branch, call, ret or jmp-r) reloads
%% each GC-root callee-saved register rbx/r14/r15 from an rbp frame slot (`(2 reg 5 off)`) and keeps it; flags r3/r14/r15
%% record the reloads seen so far, and a later mov-rr / mov-ri / gs load into that register clears its flag.
xa_air_rt_m4b_pad_reloads_p(Xs, R3, R14, R15) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> -1
            end,
            Stop = ((Op =:= 0) orelse
                (Op =:= 5) orelse
                (Op =:= 7) orelse
                (Op =:= 9) orelse
                (Op =:= 21) orelse
                (Op =:= 60)),
            Ld = ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5)),
            Wr = ((Op =:= 1) orelse (Op =:= 4) orelse (Op =:= 70)),
            Dst = case (al_truthy(Ld) orelse al_truthy(Wr)) of
                true -> al_nth(1, Ins);
                false -> -1
            end,
            case al_truthy(Stop) of
                true ->
                    case al_truthy(R3) of
                        true ->
                            case al_truthy(R14) of true -> R15; false -> nil end;
                        false -> nil
                    end;
                false ->
                    xa_air_rt_m4b_pad_reloads_p(
                        al_cdr(Xs),
                        case (Dst =:= 3) of
                            true -> Ld;
                            false -> R3
                        end,
                        case (Dst =:= 14) of
                            true -> Ld;
                            false -> R14
                        end,
                        case (Dst =:= 15) of
                            true -> Ld;
                            false -> R15
                        end
                    )
            end
    end.

%% Returns the landing pads in lbls whose straight-line prefix in the trampoline IR ir reaches a call (or any branch)
%% before reloading rbx/r14/r15 from the counted frame. rt_sb_longjmp restores the entry-time TC+376..392 copies,
%% which no GC updates, and rt_gc_entry pushes those registers as roots.
xa_air_rt_m4b_stale_pads(Ir, Lbls, Acc) ->
    case (Lbls =:= nil orelse Lbls =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_rt_m4b_stale_pads(
                Ir,
                al_cdr(Lbls),
                case al_truthy(xa_air_rt_m4b_pad_reloads_p(xa_air_rt_m4b_after_label(Ir, al_car(Lbls)), nil, nil, nil)) of
                    true -> Acc;
                    false -> al_cons(al_car(Lbls), Acc)
                end
            )
    end.

%% True when the string s is an element of the list xs.
xa_air_rt_m4b_str_in_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= S) of
            true -> true;
            false -> xa_air_rt_m4b_str_in_p(S, al_cdr(Xs))
        end
    end.

%% Verifies the full M4b merged runtime on x86-64 and aarch64, label-map parity, pre-shaken vs post-shaken soundness,
%% and that every x86-64 rt_sb_longjmp landing pad reloads its GC-updated rbx/r14/r15 before any call.
xa_air_rt_m4b_selftest() ->
    MX64 = xa_air_rt_full_mod("x86-64"),
    MA64 = xa_air_rt_full_mod("aarch64"),
    Vx64 = xa_air_verify_mod_opts(MX64, true),
    Va64 = xa_air_verify_mod_opts(MA64, true),
    E0 = case al_truthy(al_car(Vx64)) of
        true -> nil;
        false -> [("x64 full verify failed: " ++ al_str(al_nth(1, Vx64)))]
    end,
    E1 = case al_truthy(al_car(Va64)) of
        true -> E0;
        false -> al_cons(("a64 full verify failed: " ++ al_str(al_nth(1, Va64))), E0)
    end,
    Lmap = xa_air_rt_full_fn_lbl_map(),
    LoweredLmap = begin
        _Th1 = xa_air_rt_build_fn_lbl_loop(xa_air_mod_funcs(MX64), #{}),
        _Th2 = xa_sb_put("rt_gc_entry", ["rt_gc_entry", nil, 0], _Th1),
        _Th3 = xa_sb_put("rt_call_clo", ["rt_call_clo", nil, 3], _Th2),
        _Th4 = xa_sb_put("rt_call_clo_vec", ["rt_call_clo_vec", nil, 2], _Th3),
        _Th5 = xa_sb_put("rt_b_xa_try", ["rt_b_xa_try", nil, 1], _Th4),
        _Th6 = xa_sb_put("rt_unwind_return", ["rt_unwind_return", nil, 1], _Th5),
        _Th7 = xa_sb_put("rt_clone_thread", ["rt_clone_thread", nil, 4], _Th6),
        _Th8 = xa_sb_put("rt_jit_invoke_tramp", ["rt_jit_invoke_tramp", nil, 7], _Th7),
        _Th9 = xa_sb_put("rt_sb_longjmp", ["rt_sb_longjmp", nil, 1], _Th8),
        _Th10 = xa_sb_put("rt_lib_run_init_on_tc", ["rt_lib_run_init_on_tc", nil, 1], _Th9),
        _Th11 = xa_sb_put("xa_init_program", ["xa_init_program", nil, 0], _Th10),
        xa_sb_put("rt_sha256_blocks_shani", ["rt_sha256_blocks_shani", nil, 3], _Th11)
    end,
    E2 = case ((Lmap =:= LoweredLmap) andalso
        (al_cdr(xa_sb_get("rt_b_sha256", Lmap)) =:= ["rt_b_sha256", nil, 1]) andalso
        (al_cdr(xa_sb_get("rt_b_hmac_sha256", Lmap)) =:= ["rt_b_hmac_sha256", nil, 2]) andalso
        (al_cdr(xa_sb_get("rt_b_funcall", Lmap)) =:= ["rt_b_funcall", nil, -1]) andalso
        (al_cdr(xa_sb_get("rt_b_apply", Lmap)) =:= ["rt_b_apply", nil, -1]) andalso
        (al_cdr(xa_sb_get("rt_b_xa_jit_sandbox", Lmap)) =:= ["rt_b_xa_jit_sandbox", nil, -1]) andalso
        (al_cdr(xa_sb_get("rt_clone_thread", Lmap)) =:= ["rt_clone_thread", nil, 4]) andalso
        (al_cdr(xa_sb_get("rt_jit_invoke_tramp", Lmap)) =:= ["rt_jit_invoke_tramp", nil, 7]) andalso
        (al_cdr(xa_sb_get("rt_call_clo_vec", Lmap)) =:= ["rt_call_clo_vec", nil, 2]) andalso
        (al_cdr(xa_sb_get("rt_lib_run_init_on_tc", Lmap)) =:= ["rt_lib_run_init_on_tc", nil, 1]) andalso
        (al_cdr(xa_sb_get("xa_init_program", Lmap)) =:= ["xa_init_program", nil, 0])) of
        true -> E1;
        false -> al_cons("full fn-lbl-map check failed", E1)
    end,
    ShkX64 = xa_air_rt_shake_mod(nil, MX64, nil),
    ShkPrX64 = xa_air_rt_shaken_mod_and_lbl_map_opts("x86-64", nil, nil, true),
    ShknX64 = al_car(ShkPrX64),
    ShkA64 = xa_air_rt_shake_mod(nil, MA64, nil),
    ShknA64 = al_car(xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", nil, nil, true)),
    VshkX64 = xa_air_verify_mod_opts(ShknX64, true),
    VshkA64 = xa_air_verify_mod_opts(ShknA64, true),
    E3 = case (al_truthy(al_car(VshkX64)) andalso
        al_truthy(al_car(VshkA64)) andalso
        (al_cdr(ShkPrX64) =:= Lmap) andalso
        al_truthy(xa_air_rt_fn_subset_p(
            xa_air_mod_funcs(ShkX64),
            xa_air_rt_fn_names_map(xa_air_mod_funcs(ShknX64), #{})
        )) andalso
        al_truthy(xa_air_rt_fn_subset_p(
            xa_air_mod_funcs(ShkA64),
            xa_air_rt_fn_names_map(xa_air_mod_funcs(ShknA64), #{})
        ))) of
        true -> E2;
        false -> al_cons("shaken-mod parity/verify failed", E2)
    end,
    TrampIr = xa_air_m4b_trampoline_ir(),
    Pads = xa_air_rt_m4b_unwind_pads(TrampIr, nil),
    Stale = xa_air_rt_m4b_stale_pads(TrampIr, Pads, nil),
    E4 = case (not (al_truthy(xa_air_rt_m4b_str_in_p("rt_sb_catch", Pads)) andalso
        al_truthy(xa_air_rt_m4b_str_in_p("rt_try_catch", Pads)))) of
        true -> al_cons(("m4b unwind landing pads not found: " ++ al_str(Pads)), E3);
        false -> case (Stale =:= nil orelse Stale =:= []) of
            true -> E3;
            false -> al_cons(("m4b unwind landing pads use stale TC+376..392 rbx/r14/r15: " ++ al_str(Stale)), E3)
        end
    end,
    case (E4 =:= nil orelse E4 =:= []) of
        true -> [true, "xa-air-rt-m4b-selftest", xa_list_len(xa_air_mod_funcs(MX64))];
        false -> [nil, "xa-air-rt-m4b-selftest", lists:reverse(E4)]
    end.

%% Asserts that every GC/allocator routine carries noguard and never declares a GC-traced val SSA slot.
xa_air_rt_check_gc_nogc_slots(Fns, Names, Errs) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Errs;
        false ->
            Nm = al_car(Names),
            Fn = xa_air_rt_find_fn(Fns, Nm),
            case (Fn =:= nil orelse Fn =:= []) of
                true -> xa_air_rt_check_gc_nogc_slots(Fns, al_cdr(Names), al_cons(("missing GC fn: " ++ Nm), Errs));
                false ->
                    HasVal = xa_air_rt_valtbl_has_val_p(xa_air_fn_valord(Fn), xa_air_fn_valtbl(Fn)),
                    HasNg = xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "noguard"),
                    E1 = case al_truthy(HasVal) of
                        true -> al_cons(("GC fn uses val type (N>0): " ++ Nm), Errs);
                        false -> Errs
                    end,
                    E2 = case al_truthy(HasNg) of
                        true -> E1;
                        false -> al_cons(("GC fn missing noguard: " ++ Nm), E1)
                    end,
                    xa_air_rt_check_gc_nogc_slots(Fns, al_cdr(Names), E2)
            end
    end.

%% Finds a lowered AIR function by exact string name in a module's function list.
xa_air_rt_find_fn(Fns, Nm) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> nil;
        false -> case (xa_air_fn_name(al_car(Fns)) =:= Nm) of
            true -> al_car(Fns);
            false -> xa_air_rt_find_fn(al_cdr(Fns), Nm)
        end
    end.

%% Checks whether a lowered function's SSA value table contains any GC-traced "val"-typed slot.
xa_air_rt_valtbl_has_val_p(Vord, Valtbl) ->
    case (Vord =:= nil orelse Vord =:= []) of
        true -> nil;
        false ->
            E = xa_sb_get(al_car(Vord), Valtbl),
            Ty = case (E =:= nil orelse E =:= []) of
                true -> nil;
                false -> al_nth(1, al_cdr(E))
            end,
            case (is_list(Ty) andalso (Ty =:= "val")) of
                true -> true;
                false -> xa_air_rt_valtbl_has_val_p(al_cdr(Vord), Valtbl)
            end
    end.

%% Checks whether any instruction in a block issues a direct call to a named target routine.
xa_air_rt_insts_call_p(Insts, I, N, Target) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            Args = xa_air_inst_args(Ins),
            case ((Op =:= "call") andalso
                (is_list(Args) andalso Args =/= []) andalso
                (al_car(Args) =:= ['imm-sym', Target])) of
                true -> true;
                false -> xa_air_rt_insts_call_p(Insts, al_wrap((I + 1)), N, Target)
            end
    end.

%% Checks whether any block in a function calls or tailcalls a named target routine.
xa_air_rt_blks_call_p(Blocks, B, Nb, Target) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            Targs = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm)
            end,
            case (al_truthy(xa_air_rt_insts_call_p(Insts, 0, xa_air_v_ninsts(Insts), Target)) orelse
                ((not (Tm =:= nil orelse Tm =:= [])) andalso
                    (xa_air_term_op(Tm) =:= "tailcall") andalso
                    (is_list(Targs) andalso Targs =/= []) andalso
                    (al_car(Targs) =:= ['imm-sym', Target]))) of
                true -> true;
                false -> xa_air_rt_blks_call_p(Blocks, al_wrap((B + 1)), Nb, Target)
            end
    end.

%% Reports whether a lowered AIR function directly calls or tailcalls a given target symbol.
xa_air_rt_fn_calls_p(Fn, Target) ->
    Blocks = xa_air_fn_blocks(Fn),
    xa_air_rt_blks_call_p(Blocks, 0, xa_air_v_nblks(Blocks), Target).

%% Returns the first non-void return operand found across a function's basic blocks.
xa_air_rt_blks_ret_op(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Tm = xa_air_blk_term(Blk),
            Targs = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm)
            end,
            case ((not (Tm =:= nil orelse Tm =:= [])) andalso
                (xa_air_term_op(Tm) =:= "ret") andalso
                (is_list(Targs) andalso Targs =/= [])) of
                true -> al_car(Targs);
                false -> xa_air_rt_blks_ret_op(Blocks, al_wrap((B + 1)), Nb)
            end
    end.

%% Extracts the return operand of a single-return test function for selftest assertions.
xa_air_rt_fn_ret_op(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    xa_air_rt_blks_ret_op(Blocks, 0, xa_air_v_nblks(Blocks)).

%% Selftest probe: lowers a one-routine module returning (arch-id) for the named target descriptor and reports
%% whether it folded to the constant want (1 for AArch64 targets, 0 for x86-64).
xa_air_rt_selftest_arch_td_p(Tname, Want) ->
    M = xa_air_rt_lower_mod_groups(
        "m4b_arch_td",
        xa_tgt_lookup(Tname),
        nil,
        [[[routine, "f_arch_td", nil, '->', [i64], [ret, ['arch-id']]]]]
    ),
    F = xa_air_rt_find_fn(xa_air_mod_funcs(M), "f_arch_td"),
    ((not (F =:= nil orelse F =:= [])) andalso (xa_air_rt_fn_ret_op(F) =:= ['imm-i', Want])).

%% Self-test suite verifying M4a core and M4b Alien-S v2 lowering, print/parse roundtrip, noguard GC invariants, and regressions.
xa_air_rt_selftest() ->
    MX64 = xa_air_rt_core_mod("x86-64"),
    MA64 = xa_air_rt_core_mod("aarch64"),
    Vx64 = xa_air_verify_mod_opts(MX64, true),
    Va64 = xa_air_verify_mod_opts(MA64, true),
    E0 = case al_truthy(al_car(Vx64)) of
        true -> nil;
        false -> [("x64 verify failed: " ++ al_str(al_nth(1, Vx64)))]
    end,
    E1 = case al_truthy(al_car(Va64)) of
        true -> E0;
        false -> al_cons(("a64 verify failed: " ++ al_str(al_nth(1, Va64))), E0)
    end,
    Px64 = xa_air_parse_str(xa_air_print_mod(MX64)),
    E2 = case al_truthy(al_car(Px64)) of
        true -> E1;
        false -> al_cons(("x64 print/parse failed: " ++ al_str(al_cdr(Px64))), E1)
    end,
    E3 = xa_air_rt_check_gc_nogc_slots(
        xa_air_mod_funcs(MX64),
        [
            "rt_alloc",
            "rt_alloc_slow",
            "rt_gc_copy",
            "rt_gc_scan_range",
            "rt_gc_scan_obj",
            "rt_gc_sweep_syms",
            "rt_gc_run",
            "rt_gc_grow_for"
        ],
        E2
    ),
    Lmap = xa_air_rt_core_fn_lbl_map(),
    E4 = case ((al_cdr(xa_sb_get("rt_b_cons", Lmap)) =:= ["rt_b_cons", nil, 2]) andalso
        (al_cdr(xa_sb_get("rt_b_vec", Lmap)) =:= ["rt_b_vec", nil, -1]) andalso
        (al_cdr(xa_sb_get("rt_b_not", Lmap)) =:= ["rt_b_not", nil, 1]) andalso
        (al_cdr(xa_sb_get("rt_intern_buf", Lmap)) =:= ["rt_intern_buf", nil, 2]) andalso
        (al_cdr(xa_sb_get("rt_err_type", Lmap)) =:= ["rt_err_type", nil, 0])) of
        true -> E3;
        false -> al_cons("fn-lbl-map check failed", E3)
    end,
    Tmod = xa_air_rt_lower_mod(
        "t_impl",
        [
            [
                routine,
                "f_impl",
                [[n, i64]],
                '->',
                [i64],
                [attrs, noguard],
                [
                    'let',
                    [[sum, i64, 0], [i, i64, 0]],
                    [
                        while,
                        ['<', i, n],
                        ['set!', i, ['+', i, 1]],
                        ['let', [[i, i64, 99]], ['set!', i, ['+', i, 1]]],
                        ['if', ['==', i, 2], [continue]],
                        ['if', ['>', i, 5], [break]],
                        [
                            impl,
                            ['x86-64', ['set!', sum, ['+', sum, i]]],
                            [aarch64, ['set!', sum, ['+', sum, ['*', i, 2]]]],
                            [portable, ['set!', sum, ['+', sum, i]]]
                        ]
                    ],
                    [ret, sum]
                ]
            ]
        ],
        "aarch64"
    ),
    Vt = xa_air_verify_mod_opts(Tmod, true),
    E5 = case al_truthy(al_car(Vt)) of
        true -> E4;
        false -> al_cons(("t_impl verify failed: " ++ al_str(al_nth(1, Vt))), E4)
    end,
    GrowX64 = xa_air_rt_find_fn(xa_air_mod_funcs(MX64), "rt_gc_grow_for"),
    GrowA64 = xa_air_rt_find_fn(xa_air_mod_funcs(MA64), "rt_gc_grow_for"),
    E6 = case ((not (GrowX64 =:= nil orelse GrowX64 =:= [])) andalso
        (not (GrowA64 =:= nil orelse GrowA64 =:= [])) andalso
        al_truthy(xa_air_rt_fn_calls_p(GrowX64, "rt_gc_entry")) andalso
        (not al_truthy(xa_air_rt_fn_calls_p(GrowX64, "rt_gc_run"))) andalso
        al_truthy(xa_air_rt_fn_calls_p(GrowA64, "rt_gc_entry")) andalso
        (not al_truthy(xa_air_rt_fn_calls_p(GrowA64, "rt_gc_run")))) of
        true -> E5;
        false -> al_cons("rt_gc_grow_for gc_entry check failed", E5)
    end,
    EqsetMod = xa_air_rt_lower_mod(
        "t_eq_set",
        [
            [
                routine,
                "f_eq_set",
                [[c, i64], [y, i64]],
                '->',
                [i64],
                ['let', [[x, i64, 10]], ['if', ['!=', c, 0], ['set!', x, y], ['set!', x, y]], [ret, x]]
            ]
        ],
        "x86-64"
    ),
    Veq = xa_air_verify_mod_opts(EqsetMod, true),
    EqsetFn = xa_air_rt_find_fn(xa_air_mod_funcs(EqsetMod), "f_eq_set"),
    E7 = case (al_truthy(al_car(Veq)) andalso
        (not (EqsetFn =:= nil orelse EqsetFn =:= [])) andalso
        (xa_air_rt_fn_ret_op(EqsetFn) =:= [var, "y"])) of
        true -> E6;
        false -> al_cons("t_eq_set check failed", E6)
    end,
    M4bFormsA = [
        [data, "d_m4b", "string", "m4b"],
        [routine, "f_arch", nil, '->', [i64], [ret, 999]],
        [
            routine,
            "f_mem_jit",
            nil,
            '->',
            [i64],
            ['let', [[p, ptr, [alloca, 64]]], ['icache-flush', ['ptr->i64', p], 64], [ret, ['ptr->i64', p]]]
        ],
        [
            routine,
            "f_float",
            [[x, i64], [a, f64], [b, f64]],
            '->',
            [i64],
            [
                'let*',
                [
                    [c, f64, [fadd, [fsub, [fmul, a, b], [fdiv, a, [f, 2.0]]], [fsqrt, [f, 9.0]]]],
                    [cf, f64, [fma, a, b, c]],
                    [d, f64, [fadd, cf, ['i64->f64', x]]],
                    [f32a, f32, ['f64->f32', a]],
                    [f32b, f32, ['f64->f32', b]],
                    [
                        f32c,
                        f32,
                        [
                            'f32-fma',
                            f32a,
                            f32b,
                            ['f32-add', ['f32-sub', f32a, f32b], ['f32-mul', f32a, ['f32-div', f32b, ['f64->f32', [f, 2.0]]]]]
                        ]
                    ],
                    [d2, f64, [fadd, d, ['f32->f64', f32c]]],
                    [
                        ok,
                        b1,
                        [
                            'and',
                            ['f==', d2, d2],
                            ['f!=', d2, [f, 0.0]],
                            ['f<', [f, 1.0], [f, 2.0]],
                            ['f<=', [f, 1.0], [f, 1.0]],
                            ['f>', [f, 2.0], [f, 1.0]],
                            ['f>=', [f, 2.0], [f, 2.0]],
                            ['f-ord', d2, d2]
                        ]
                    ],
                    [b64, i64, ['f64->bits', ['bits->f64', ['f64->bits', d2]]]],
                    [b32, i32, ['f32->bits', ['bits->f32', ['f32->bits', f32c]]]]
                ],
                [ret, ['+', ['f64->i64', d2], b64, [zext, i64, b32], ['if', ok, 1, 0]]]
            ]
        ],
        [
            routine,
            "f_bits",
            [[x, i64], [y, i64]],
            '->',
            [i64],
            [
                'let*',
                [
                    [p, i64, [popcnt, x]],
                    [l, i64, [clz, x]],
                    [tz, i64, [ctz, x]],
                    [sw, i32, [bswap32, [trunc, i32, x]]],
                    [r1, i64, [rotr32, x, 7]],
                    [r2, i32, [rotr32, sw, 5]],
                    [mh, i64, [mulh, x, y]],
                    [umh, i64, [umulh, x, y]],
                    [cy, i64, [cycles]]
                ],
                [ret, ['+', p, l, tz, [zext, i64, sw], r1, [zext, i64, r2], mh, umh, cy]]
            ]
        ],
        [
            routine,
            "f_atomics",
            [[x, i64], [y, i64]],
            '->',
            [i64],
            [
                'let',
                [[p, ptr, [alloca, 64]], [acc, i64, 0], [i, i64, 0]],
                ['store-rel', i64, p, 0, 10],
                [
                    'let',
                    [
                        [la, i64, ['load-acq', i64, p, 0]],
                        [lv, i64, ['load-vol', i64, p, 0]],
                        [xa, i64, [xadd, i64, p, 0, 5]],
                        [xx, i64, [xchg, i64, p, 0, 20]]
                    ],
                    [fence],
                    ['spin-hint'],
                    [
                        while,
                        ['<', i, 2],
                        ['set!', i, ['+', i, 1]],
                        [
                            'let-mv',
                            [[s, i64], [ov1, b1]],
                            ['add-ovf', x, y],
                            [
                                'let-mv',
                                [[d, i64], [ov2, b1]],
                                ['sub-ovf', s, y],
                                [
                                    'let-mv',
                                    [[m, i64], [ov3, b1]],
                                    ['mul-ovf', d, y],
                                    [
                                        'let-mv',
                                        [[old, i64], [ok, b1]],
                                        [cas, i64, p, 0, 20, 30],
                                        ['set!', acc, ['+', acc, m, old, ['if', ['and', ov1, ov2, ov3, ok], 1, 0]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [ret, ['+', acc, la, lv, xa, xx]]
                ]
            ]
        ],
        [
            routine,
            "f_clo",
            [[c, val], [a, val]],
            '->',
            [val],
            ['let*', [[self, val, ['clo-self']], [r, val, ['call-clo', c, self, a]]], ['tailcall-clo', c, r]]
        ]
    ],
    M4bData = [al_car(M4bFormsA)],
    M4bR1 = al_cdr(M4bFormsA),
    M4bR2 = [
        [routine, "f_arch", nil, '->', [i64], [ret, ['arch-id']]],
        [routine, "f_merged_new", nil, '->', [i64], [ret, 77]]
    ],
    M4bX64 = xa_air_rt_lower_mod_groups("m4b_test", "x86-64", M4bData, [M4bR1, M4bR2]),
    M4bA64 = xa_air_rt_lower_mod_groups("m4b_test", "aarch64", M4bData, [M4bR1, M4bR2]),
    Vm4bX64 = xa_air_verify_mod_opts(M4bX64, true),
    Vm4bA64 = xa_air_verify_mod_opts(M4bA64, true),
    E8 = case al_truthy(al_car(Vm4bX64)) of
        true -> E7;
        false -> al_cons(("m4b x64 verify failed: " ++ al_str(al_nth(1, Vm4bX64))), E7)
    end,
    E9 = case al_truthy(al_car(Vm4bA64)) of
        true -> E8;
        false -> al_cons(("m4b a64 verify failed: " ++ al_str(al_nth(1, Vm4bA64))), E8)
    end,
    ArchX64 = xa_air_rt_find_fn(xa_air_mod_funcs(M4bX64), "f_arch"),
    ArchA64 = xa_air_rt_find_fn(xa_air_mod_funcs(M4bA64), "f_arch"),
    NewX64 = xa_air_rt_find_fn(xa_air_mod_funcs(M4bX64), "f_merged_new"),
    E10 = case ((xa_list_len(xa_air_mod_funcs(M4bX64)) =:= 7) andalso
        (not (ArchX64 =:= nil orelse ArchX64 =:= [])) andalso
        (not (ArchA64 =:= nil orelse ArchA64 =:= [])) andalso
        (not (NewX64 =:= nil orelse NewX64 =:= [])) andalso
        (xa_air_rt_fn_ret_op(ArchX64) =:= ['imm-i', 0]) andalso
        (xa_air_rt_fn_ret_op(ArchA64) =:= ['imm-i', 1]) andalso
        (xa_air_rt_fn_ret_op(NewX64) =:= ['imm-i', 77])) of
        true -> E9;
        false -> al_cons("m4b merge/arch-id check failed", E9)
    end,
    BadSelMod = xa_air_rt_lower_mod(
        "t_bad_sel",
        [[routine, "f_bad_sel", [[x, i64]], '->', [i64], [ret, [select, x, 1, 0]]]],
        "x86-64"
    ),
    VbadSel = xa_air_verify_mod_opts(BadSelMod, true),
    E11 = case al_null(al_car(VbadSel)) of
        true -> E10;
        false -> al_cons("non-b1 (select x 1 0) unexpectedly passed verification", E10)
    end,
    Merged = xa_air_rt_merge_routine_groups(
        [
            nil,
            [[routine, "b", 1], [routine, a, 2], "b", nil, [routine, "b", 3]],
            [[routine, "c", 4], [routine, b, 5], [extra, form], [routine, "c", 6]]
        ],
        nil
    ),
    E12 = case (Merged =:= [[routine, b, 5], [routine, a, 2], "b", nil, [routine, "c", 6], [extra, form]]) of
        true -> E11;
        false -> al_cons("indexed runtime merge changed declaration order or override semantics", E11)
    end,
    E13 = case (al_truthy(xa_air_rt_selftest_arch_td_p("aarch64-apple-darwin", 1)) andalso
        al_truthy(xa_air_rt_selftest_arch_td_p("aarch64-apple-ios", 1)) andalso
        al_truthy(xa_air_rt_selftest_arch_td_p("aarch64-linux-android", 1)) andalso
        al_truthy(xa_air_rt_selftest_arch_td_p("aarch64-linux", 1)) andalso
        al_truthy(xa_air_rt_selftest_arch_td_p("x86-64-linux-android", 0)) andalso
        al_truthy(xa_air_rt_selftest_arch_td_p("x86-64-linux", 0))) of
        true -> E12;
        false -> al_cons("(arch-id) ignored the ISA of a target descriptor", E12)
    end,
    case (E13 =:= nil orelse E13 =:= []) of
        true -> [true, "xa-air-rt-selftest", xa_list_len(xa_air_mod_funcs(MX64))];
        false -> [nil, "xa-air-rt-selftest", lists:reverse(E13)]
    end.

%% Index each named routine once: keep its first position and last definition, and retain unnamed forms in place.
xa_air_rt_index_routine_groups(Groups, Forms, ByName, Order) ->
    case (not (Forms =:= nil orelse Forms =:= [])) of
        true -> F = al_car(Forms),
        Nm = xa_air_rt_routine_name(F),
        case is_list(Nm) of
            true ->
                Order1 = case maps:is_key(Nm, ByName) of
                    true -> Order;
                    false -> al_cons(Nm, Order)
                end,
                xa_air_rt_index_routine_groups(Groups, al_cdr(Forms), al_put(ByName, Nm, F), Order1);
            false -> xa_air_rt_index_routine_groups(Groups, al_cdr(Forms), ByName, al_cons(al_cons(nil, F), Order))
        end;
        false -> case (Groups =:= nil orelse Groups =:= []) of
            true -> al_cons(ByName, Order);
            false -> xa_air_rt_index_routine_groups(al_cdr(Groups), al_car(Groups), ByName, Order)
        end
    end.

%% Resolve names in declaration order without rescanning earlier waves; boxed unnamed forms bypass lookup.
xa_air_rt_emit_routine_groups(Order, ByName, Acc) ->
    case (Order =:= nil orelse Order =:= []) of
        true -> Acc;
        false ->
            Item = al_car(Order),
            Form = case is_list(Item) of
                true -> maps:get(Item, ByName, nil);
                false -> al_cdr(Item)
            end,
            xa_air_rt_emit_routine_groups(al_cdr(Order), ByName, al_cons(Form, Acc))
    end.

%% Merge raw runtime waves from an empty base in one index pass and one emission pass.
xa_air_rt_merge_routine_groups_indexed(Groups) ->
    Indexed = xa_air_rt_index_routine_groups(Groups, nil, #{}, nil),
    xa_air_rt_emit_routine_groups(al_cdr(Indexed), al_car(Indexed), nil).

%% Pre-shake raw merged runtime routines for backends that need all portable data records.
xa_air_rt_shaken_raw_from_refs(Target, URefs, ExtraRoots) ->
    xa_air_rt_shaken_raw_from_refs_opts(Target, URefs, ExtraRoots, nil, nil).

%% Compute raw runtime reachability, also recording references to non-routine labels for static-data liveness.
xa_air_rt_raw_worklist_indexed(Wl, Visited, AliasM, BodyM, Target, BcloTbl, Index) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Visited;
        false ->
            Sym = al_car(Wl),
            Rest = al_cdr(Wl),
            Canon = case is_list(Sym) of
                true -> xa_sb_get_val(Sym, AliasM);
                false -> nil
            end,
            Key = case (Canon =:= nil orelse Canon =:= []) of
                true -> Sym;
                false -> Canon
            end,
            case ((not is_list(Key)) orelse al_truthy(xa_sb_has_p(Key, Visited))) of
                true -> xa_air_rt_raw_worklist_indexed(Rest, Visited, AliasM, BodyM, Target, BcloTbl, Index);
                false ->
                    Visited1 = xa_sb_put(Key, true, Visited),
                    Deps = case (Canon =:= nil orelse Canon =:= []) of
                        true -> nil;
                        false -> xa_air_m4b_tmpl_deps(Index, Canon, Rest)
                    end,
                    Next = case (Canon =:= nil orelse Canon =:= []) of
                        true -> Clo = case ((al_len(Key) >= 7) andalso (al_sub(Key, 0, 7) =:= "rt_clo_")) of
                            true -> xa_sb_get_val(Key, BcloTbl);
                            false -> nil
                        end,
                        case (Clo =:= nil orelse Clo =:= []) of
                            true -> Rest;
                            false -> al_cons(al_car(Clo), Rest)
                        end;
                        false -> case al_truthy(Deps) of
                            true -> al_cdr(Deps);
                            false -> xa_air_rt_raw_scan_body(xa_sb_get_val(Canon, BodyM), Target, BcloTbl, Rest)
                        end
                    end,
                    xa_air_rt_raw_worklist_indexed(Next, Visited1, AliasM, BodyM, Target, BcloTbl, Index)
            end
    end.

%% Filter portable data by label; only data referenced by a kept routine needs eager interning in a static ELF.
xa_air_rt_raw_live_data(Data, Visited, Acc) ->
    case (Data =:= nil orelse Data =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Item = al_car(Data),
            xa_air_rt_raw_live_data(
                al_cdr(Data),
                Visited,
                case al_truthy(xa_sb_has_p(al_car(Item), Visited)) of
                    true -> al_cons(Item, Acc);
                    false -> Acc
                end
            )
    end.

%% Parse only the portable data a static ELF interns eagerly, straight from the flattened data forms: PAL-only labels
%% (pal-m) and labels the reachability walk never recorded are dropped before parsing, keeping the merged order.
%% Keep live data forms in `visited` while skipping unconditionally dropped PAL labels (`pal-m`) and
%% gating `rt_d_ffi_*` diagnostic strings on `rt_ffi_trap_msg` reachability (matching `xa-air-rt-drop-pal-data`).
xa_air_rt_live_data_forms(Forms, PalM, Visited, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            Lbl = case ((is_list(F) andalso F =/= []) andalso al_pairp(al_cdr(F))) of
                true -> al_car(al_cdr(F));
                false -> nil
            end,
            case (is_list(Lbl) andalso
                (al_truthy(xa_sb_has_p(Lbl, PalM)) orelse
                    (not al_truthy(xa_sb_has_p(Lbl, Visited))) orelse
                    (al_truthy(xa_air_rt_pal_ffi_str_p(Lbl)) andalso
                        (not al_truthy(xa_sb_has_p("rt_ffi_trap_msg", Visited)))))) of
                true -> xa_air_rt_live_data_forms(al_cdr(Forms), PalM, Visited, Acc);
                false ->
                    Dr = xa_air_parse_data(F),
                    case al_truthy(xa_air_err_p(Dr)) of
                        true -> error(al_cdr(Dr));
                        false -> case (al_truthy(xa_sb_has_p(al_car(al_cdr(Dr)), Visited)) andalso
                            ((not al_truthy(xa_air_rt_pal_ffi_str_p(al_car(al_cdr(Dr))))) orelse
                                al_truthy(xa_sb_has_p("rt_ffi_trap_msg", Visited)))) of
                            true -> xa_air_rt_live_data_forms(al_cdr(Forms), PalM, Visited, al_cons(al_cdr(Dr), Acc));
                            false -> xa_air_rt_live_data_forms(al_cdr(Forms), PalM, Visited, Acc)
                        end
                    end
            end
    end.

%% The program-independent half of `xa-air-rt-live-data-forms` (a fused wave computes it on a worker): every portable
%% data form but the PAL-only ones (pal-m), parsed, each paired with the builtin-closure labels a scan of the record
%% finds, in scan order. Returns ((label kind payload) . closures) pairs in merged order.
xa_air_rt_static_data_items(Forms, PalM, Tbl, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            Lbl = case ((is_list(F) andalso F =/= []) andalso al_pairp(al_cdr(F))) of
                true -> al_car(al_cdr(F));
                false -> nil
            end,
            case (is_list(Lbl) andalso al_truthy(xa_sb_has_p(Lbl, PalM))) of
                true -> xa_air_rt_static_data_items(al_cdr(Forms), PalM, Tbl, Acc);
                false ->
                    Dr = xa_air_parse_data(F),
                    case al_truthy(xa_air_err_p(Dr)) of
                        true -> error(al_cdr(Dr));
                        false ->
                            xa_air_rt_static_data_items(
                                al_cdr(Forms),
                                PalM,
                                Tbl,
                                al_cons(al_cons(al_cdr(Dr), lists:reverse(al_cdr(xa_air_rt_scan_sexp_bclos([al_cdr(Dr)], Tbl, #{}, nil)))), Acc)
                            )
                    end
            end
    end.

%% Keep the `xa-air-rt-static-data-items` records whose label the reachability walk recorded (gating `rt_d_ffi_*`
%% strings on `rt_ffi_trap_msg` reachability), in order. Returns (records . per-record-closure-lists).
xa_air_rt_live_data_items(Items, Visited, Acc, Bacc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> al_cons(lists:reverse(Acc), lists:reverse(Bacc));
        false ->
            It = al_car(Items),
            Lbl = al_car(al_car(It)),
            case (al_truthy(xa_sb_has_p(Lbl, Visited)) andalso
                ((not al_truthy(xa_air_rt_pal_ffi_str_p(Lbl))) orelse
                    al_truthy(xa_sb_has_p("rt_ffi_trap_msg", Visited)))) of
                true ->
                    xa_air_rt_live_data_items(
                        al_cdr(Items),
                        Visited,
                        al_cons(al_car(It), Acc),
                        al_cons(al_cdr(It), Bacc)
                    );
                false -> xa_air_rt_live_data_items(al_cdr(Items), Visited, Acc, Bacc)
            end
    end.

%% `xa-air-rt-bclo-refs-from-fn-lists` without a module, for data records whose closures were scanned per record
%% (`data-lists`, in record order): the same first-occurrence merge without walking the payloads again.
xa_air_rt_bclo_refs_from_lists(FnLists, DataLists) ->
    R0 = xa_air_rt_merge_fn_bclo_lists(FnLists, #{}, nil),
    R1 = xa_air_rt_merge_fn_bclo_lists(DataLists, al_car(R0), al_cdr(R0)),
    lists:reverse(al_cdr(R1)).

%% Map routine names (a template-selected runtime carries names) back to their merged raw forms; forms pass through.
xa_air_rt_named_forms(Rforms) ->
    case ((Rforms =:= nil orelse Rforms =:= []) orelse (not is_list(al_car(Rforms)))) of
        true -> Rforms;
        false ->
            xa_air_rt_names_to_forms(
                Rforms,
                xa_air_rt_index_forms_by_name(xa_air_rt_full_merged_forms(), #{}),
                nil
            )
    end.

%% Index the merged raw routine forms by routine name.
xa_air_rt_index_forms_by_name(Forms, M) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> M;
        false ->
            Nm = xa_air_rt_routine_name(al_car(Forms)),
            xa_air_rt_index_forms_by_name(
                al_cdr(Forms),
                case is_list(Nm) of
                    true -> xa_sb_put(Nm, al_car(Forms), M);
                    false -> M
                end
            )
    end.

%% Look every name up in the form index, raising on a name that is not a runtime routine.
xa_air_rt_names_to_forms(Names, M, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = xa_sb_get_val(al_car(Names), M),
            case (F =:= nil orelse F =:= []) of
                true -> error(("xa-air-rt: unknown runtime routine " ++ al_car(Names)));
                false -> xa_air_rt_names_to_forms(al_cdr(Names), M, al_cons(F, Acc))
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


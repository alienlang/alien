% [Alien pure view (erlang) | 546 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_ok/1, xa_air_err/1, xa_air_err_p/1, xa_air_list_to_vec/1, xa_air_list_to_vec_long/2, xa_air_map_list_loop/3, xa_air_proper_list_p/1, xa_air_ident_str/1, xa_air_val_ident_str/1, xa_air_sym_repr/1, xa_air_hex_char_p/1, xa_air_hex_digits_loop/3, xa_air_hex_imm_p/1, xa_air_join_sp_loop/2, xa_air_join_sp/1, xa_air_mk_mod/4, xa_air_mod_name/1, xa_air_mod_data/1, xa_air_mod_funcs/1, xa_air_mod_attrs/1, xa_air_mk_fn/10, xa_air_fn_name/1, xa_air_fn_params/1, xa_air_fn_rets/1, xa_air_fn_effects/1, xa_air_fn_caps/1, xa_air_fn_blocks/1, xa_air_fn_valtbl/1, xa_air_fn_valord/1, xa_air_fn_blkidx/1, xa_air_fn_attrs/1, xa_air_mk_blk/6, xa_air_blk_id/1, xa_air_blk_name/1, xa_air_blk_params/1, xa_air_blk_insts/1, xa_air_blk_term/1, xa_air_blk_attrs/1, xa_air_mk_inst/6, xa_air_inst_dsts/1, xa_air_inst_op/1, xa_air_inst_args/1, xa_air_inst_facts/1, xa_air_inst_src/1, xa_air_inst_attrs/1, xa_air_mk_term/4, xa_air_term_op/1, xa_air_term_args/1, xa_air_term_src/1, xa_air_term_attrs/1, xa_air_young_max/0, xa_air_scalar_type_bytes/1, xa_air_vec_elem_type_p/1, xa_air_type_valid_p/1, xa_air_type_eq_p/2, xa_air_type_bytes/1, xa_air_eff_bit/1, xa_air_eff_names/1, xa_air_cap_bit/1, xa_air_cap_names/1, xa_air_cap_allowed_p/2, xa_tgt_cap_deny_ios/0, xa_tgt_cap_deny_win64/0, xa_tgt_cap_deny_android/0, xa_tgt_cap_deny_wasm_unknown/0, xa_tgt_cap_deny_wasm_wasi/0, xa_tgt_lookup/1, xa_tgt_name/1, xa_tgt_isa/1, xa_tgt_os/1, xa_tgt_obj_fmt/1, xa_tgt_sym_pfx/1, xa_tgt_macho_plat/1, xa_tgt_caps_deny/1, xa_tgt_impl_chain/1, xa_tgt_apple_p/1, xa_tgt_darwin_p/1, xa_tgt_ios_p/1, xa_tgt_linux_p/1, xa_tgt_android_p/1, xa_tgt_linux_kernel_p/1, xa_tgt_windows_p/1, xa_tgt_win64_abi_p/1, xa_tgt_tc_r15_p/1, xa_tgt_wasm_p/1, xa_tgt_wasi_p/1, xa_tgt_elf_p/1, xa_tgt_coff_p/1, xa_tgt_x64_p/1, xa_tgt_a64_p/1, xa_air_trap_valid_p/1, xa_air_ord_valid_p/1, xa_air_kind_info_lo/1, xa_air_kind_info_hi/1, xa_air_kind_info/1, xa_air_tc_slot_info_lo/1, xa_air_tc_slot_info_mid/1, xa_air_tc_slot_info_hi/1, xa_air_tc_slot_info/1, xa_air_tc_slot_public_p/1, xa_air_tc_slot_qwords/1, xa_air_fact_valid_p/1, xa_air_fact_dyn_p/1, xa_air_op_info_h_fx/1, xa_air_op_info_h_c/1, xa_air_op_info_h_am/1, xa_air_op_info_h_nz/1, xa_air_op_info_h/1, xa_air_op_info_l_ae/1, xa_air_op_info_l_fl/1, xa_air_op_info_l_mp/1, xa_air_op_info_l_rs/1, xa_air_op_info_l_tz/1, xa_air_op_info_l/1, xa_air_op_info_v/1, xa_air_op_info_call/1, xa_air_op_info_term/1, xa_air_op_info/1, xa_air_parse_type/1, xa_air_parse_fact/1, xa_air_parse_facts_loop/2, xa_air_parse_param/1, xa_air_parse_params_loop/2, xa_air_check_dup_params_loop/2, xa_air_parse_rets_loop/2, xa_air_parse_effs_loop/2, xa_air_parse_caps_loop/2, xa_air_special_float_str/1, xa_air_parse_operand_f/1, xa_air_parse_simple_operand/1, xa_air_parse_blk_ref_args/2, xa_air_parse_blk_ref/1, xa_air_parse_operand/1, xa_air_clause_head_p/1, xa_air_reserved_attr_key_p/1, xa_air_attr_has_key_p/2, xa_air_split_tail_clauses_loop/2, xa_air_parse_clauses_loop/4, xa_air_parse_op_list_loop/2, xa_air_op_takes_type0_p/1, xa_air_op_takes_sym0_p/1, xa_air_op_takes_kind0_p/1, xa_air_type_form_p/1, xa_air_parse_type_arg0/1, xa_air_parse_sym_arg0/1, xa_air_guard_kind_p/1, xa_air_parse_kind_arg0/1, xa_air_parse_fact_arg/1, xa_air_parse_sw_key/1, xa_air_parse_sw_arm/1, xa_air_parse_sw_arms_loop/2, xa_air_grouped_sw_arm_elem_p/1, xa_air_all_sw_arms_p/1, xa_air_grouped_sw_arms_p/1, xa_air_default_clause_p/1, xa_air_operand_tag_hd_p/1, xa_air_parse_hcase_flat_loop/2, xa_air_parse_hcase_tail/1, xa_air_parse_typed0_and_rest/2, xa_air_parse_sym0_and_rest/2, xa_air_parse_tc_args/4, xa_air_parse_opt_width_op_p/1, xa_air_parse_op_args/2, xa_air_parse_dst_spec/1, xa_air_parse_dsts_loop/2, xa_air_single_typed_dst_p/1, xa_air_parse_dsts/1, xa_air_parse_inst/1, xa_air_parse_jump_term/1, xa_air_parse_br_term/1, xa_air_split_switch_flat/2, xa_air_parse_switch_term/1, xa_air_finish_term/3, xa_air_parse_term/1, xa_air_term_op_p/1, xa_air_parse_str_attrs_loop/2, xa_air_parse_blk_insts_loop/2, xa_air_parse_block/2, xa_air_reg_params_valtbl/5, xa_air_reg_dsts_valtbl/8, xa_air_reg_insts_valtbl/7, xa_air_parse_blocks_loop/7, xa_air_entry_attr_valid_p/1, xa_air_entry_aliases_ok_p/1, xa_air_parse_fn_attrs_loop/4, xa_air_parse_func/1, xa_air_v_byte_int_p/1, xa_air_v_byte_list_ok_p/1, xa_air_v_byte_vec_ok_loop/3, xa_air_v_byte_vec_ok_p/1, xa_air_v_data_payload_ok_p/2, xa_air_data_kind_valid_p/1, xa_air_parse_data/1, xa_air_parse_mod_items/4, xa_air_parse_mod/1, xa_air_parse_str/1, xa_air_fmt_type/1, xa_air_fmt_fact/1, xa_air_fmt_facts_loop/2, xa_air_fmt_param/1, xa_air_fmt_params_loop/2, xa_air_fmt_rets_loop/2, xa_air_fmt_imm_f/1, xa_air_fmt_simple_operand/1, xa_air_fmt_simple_op_list_loop/2, xa_air_fmt_blk_ref_list/1, xa_air_fmt_blk_ref_br/1, xa_air_fmt_sw_key/1, xa_air_fmt_sw_arm/1, xa_air_fmt_operand/1, xa_air_fmt_op_list_loop/2, xa_air_fmt_attr/1, xa_air_fmt_attrs_clauses/2, xa_air_fmt_tail_clauses/3, xa_air_fmt_dst/1, xa_air_fmt_dsts_loop/2, xa_air_fmt_dsts/1, xa_air_split_hcase_args/4, xa_air_fmt_hcase_parts/1, xa_air_fmt_call_str/2, xa_air_fmt_inst/1, xa_air_fmt_switch_arms/2, xa_air_fmt_term/1, xa_air_fmt_sym_list/2, xa_air_fmt_blk_insts/4, xa_air_fmt_block/2, xa_air_fmt_fn_blocks/4, xa_air_fmt_fn_extra_attrs/2, xa_air_fmt_fn_attrs/1, xa_air_fmt_fn_into/2, xa_air_print_fn/1, xa_air_fmt_mod_data/2, xa_air_fmt_mod_funcs/2, xa_air_print_mod/1, xa_air_v_err_fmt/4, xa_air_v_push_err/5, xa_air_v_nblks/1, xa_air_v_blk_at/2, xa_air_v_ninsts/1, xa_air_v_inst_at/2, xa_air_v_param_name/1, xa_air_v_param_type/1, xa_air_v_param_facts/1, xa_air_v_dst_name/1, xa_air_v_dst_type/1, xa_air_v_op_tag/1, xa_air_v_op_arg1/1, xa_air_v_op_arg2/1, xa_air_v_in_list_p/2, xa_air_v_dedup_ints_loop/3, xa_air_v_dedup_ints/1, xa_air_v_has_tag_p/2, xa_air_v_get_tag_val/2, xa_air_v_count_tag/3, xa_air_v_has_attr_p/2, xa_air_v_get_attr/2, xa_air_v_has_fact_p/2, xa_air_v_get_fact/2, xa_air_v_set_del/2, xa_air_v_set_del_params/2, xa_air_v_set_del_dsts/2, xa_air_v_set_union_loop/3, xa_air_v_set_union_missing_loop/3, xa_air_v_set_union/3, xa_air_v_set_inter_loop/4, xa_air_v_set_inter/3, xa_air_v_set_subset_loop/3, xa_air_v_set_eq_p/3, xa_air_v_set_grew_p/2, xa_air_v_wl_push/3, xa_air_v_wl_push_list/3, xa_air_v_wl_init_loop/3, xa_air_v_collect_all_vars_dsts/3, xa_air_v_collect_all_vars_params/3, xa_air_v_collect_all_vars_insts/5, xa_air_v_collect_all_vars_blks/5, xa_air_v_ordered_vars/1, xa_air_v_val_entry/2, xa_air_v_val_type/2, xa_air_v_val_facts/2, xa_air_v_op_type/2, xa_air_v_type_is_p/2, xa_air_v_data_kind_val_p/1, xa_air_v_op_is_val_p/3, xa_air_v_raw_int_type_p/1, xa_air_v_float_type_p/1, xa_air_v_vec_type_p/1, xa_air_v_extract_part_bytes_ok_p/1, xa_air_v_fp_type_p/1, xa_air_v_check_mv_counts/7, xa_air_v_count_mv_types/3, xa_air_v_count_mv_ops/4, xa_air_v_count_mv_dsts/3, xa_air_v_extra_qwords_params/4, xa_air_v_extra_qwords_ops/5, xa_air_v_check_extra_args/6, xa_air_v_collect_vars_wl/2, xa_air_v_inst_vars/1, xa_air_v_term_vars/1, xa_air_v_op_flags/1, xa_air_v_op_eff/1, xa_air_v_op_extra_cap/1, xa_air_v_callee_name/1, xa_air_v_call_op_p/1, xa_air_v_any_call_op_p/1, xa_air_v_tailcall_op_p/1, xa_air_v_attr_eff_mask/3, xa_air_v_safepoint_op_p/5, xa_air_v_is_safepoint_p/3, xa_air_v_consuming_op_p/3, xa_air_v_is_consuming_p/1, xa_air_v_refine_info/3, xa_air_v_chain_get_fact_loop/6, xa_air_v_chain_has_fact_loop/6, xa_air_v_val_const_origin_loop/5, xa_air_v_val_immutable_p/3, xa_air_v_refine_root/5, xa_air_v_has_imm_data_arg_p/1, xa_air_v_check_facts_list/6, xa_air_v_check_fn_params/4, xa_air_v_check_fn_rets/4, xa_air_v_fact_set_eq_loop/2, xa_air_v_facts_eq_p/2, xa_air_v_check_entry_params_loop/6, xa_air_v_check_valtbl_entries/5, xa_air_v_check_edge_args/11, xa_air_v_all_val_params_p/1, xa_air_v_check_blkref/10, xa_air_v_check_op_list/10, xa_air_v_unique_alloc_op_p/1, xa_air_v_unique_alloc_rt_p/1, xa_air_v_fbip_rt_p/1, xa_air_v_reuse_attr_p/1, xa_air_v_unique_alloc_inst_p/3, xa_air_v_unique_def_ok_p/2, xa_air_v_check_unique_const_valtbl_blks/5, xa_air_v_check_unique_const_valtbl/4, xa_air_v_mem_op_p/1, xa_air_v_mem_operands/1, xa_air_v_offset_window/3, xa_air_v_check_const_offset/8, xa_air_v_tc_slot_name/1, xa_air_v_check_tc_idx/10, xa_air_v_ptr_mem_load_op_p/1, xa_air_v_ptr_mem_store_op_p/1, xa_air_v_last_arg/1, xa_air_v_any_ptr_dst_p/1, xa_air_v_check_ptr_mem/9, xa_air_v_check_tc_op/9, xa_air_v_atomic_ord_bad_p/2, xa_air_v_atomic_off_op/2, xa_air_v_atomic_needs_ord_p/1, xa_air_v_val_tag_num/3, xa_air_v_check_atomic/10, xa_air_v_check_all_args_type/8, xa_air_v_check_all_args_raw_int/7, xa_air_v_check_all_args_int_or_ptr/7, xa_air_v_check_call_sig_args/10, xa_air_v_check_call_sig_rets/9, xa_air_v_check_type_lists_match/9, xa_air_v_check_all_args_i64_or_ptr/7, xa_air_v_known_sys_p/1, xa_air_v_op_immutable_p/3, xa_air_v_check_inst_typing/9, xa_air_v_check_ext_args/9, xa_air_v_check_ext_call/8, xa_air_v_check_inst_types_call_ext_hook/8, xa_air_v_check_ret_types/9, xa_air_v_check_trap_term/5, xa_air_v_check_switch_arms/6, xa_air_v_params_feat_mask/3, xa_air_v_reg_check_blk_params/8, xa_air_v_reg_check_dsts/10, xa_air_v_check_unique_const_dsts/6, xa_air_v_check_unique_nonalloc_dsts/7, xa_air_v_check_insts_struct/16, xa_air_v_all_val_types_p/1, xa_air_v_ret_guard_kind_valid_p/1, xa_air_v_rt_returns_val_p/2, xa_air_v_check_term_struct/10, xa_air_v_check_blks_struct/13, xa_air_v_term_edges_loop/3, xa_air_v_inst_handler_edges_args/3, xa_air_v_catch_edges_insts/6, xa_air_v_edges_to_succs/2, xa_air_v_add_preds/3, xa_air_v_add_in_edges/3, xa_air_v_rev_map_lists/3, xa_air_v_build_cfg_loop/9, xa_air_v_build_cfg_opts/10, xa_air_v_dfs_rpo_loop/4, xa_air_v_build_rpo_num/3, xa_air_v_chk_up/4, xa_air_v_chk_intersect/4, xa_air_v_chk_first_pred/2, xa_air_v_chk_merge_preds/4, xa_air_v_chk_pass/5, xa_air_v_compute_idom_loop/4, xa_air_v_dom_p/3, xa_air_v_check_var_dom/10, xa_air_v_check_dom_insts/10, xa_air_v_check_dom_blks/9, xa_air_v_check_unique_edge_params/9, xa_air_v_check_unique_edges_loop/8, xa_air_v_check_unique_blks_uses/8, xa_air_v_check_unique_blks/7, xa_air_v_stack_arena_depth/2, xa_air_v_stack_catch_frame/1, xa_air_v_stack_catch_arena_depth/1, xa_air_v_check_late_catch_vars/8, xa_air_v_check_late_handler_blk/6, xa_air_v_check_late_handler_insts/9, xa_air_v_push_unvisited/3, xa_air_v_check_late_handler_wl/9, xa_air_v_check_late_handler_reach/8, xa_air_v_step_region_insts/13, xa_air_v_prop_rstack_targets/9, xa_air_v_prop_rstack_handlers/7, xa_air_v_region_depth_loop/9, xa_air_v_kill_arena_above/4, xa_air_v_add_arena_dsts/4, xa_air_v_check_killed_vars/7, xa_air_v_step_arena_insts/13, xa_air_v_merge_arena_vals_loop/4, xa_air_v_arena_vals_eq_loop/3, xa_air_v_arena_vals_eq_p/3, xa_air_v_arena_edge_params/7, xa_air_v_prop_arena_edges/10, xa_air_v_prop_arena_handlers/8, xa_air_v_arena_df_loop/8, xa_air_v_arena_emit_blks/10, xa_air_v_check_unreach_regions/9, xa_air_v_check_regions_cfg/5, xa_air_v_check_regions_ext/4, xa_air_v_check_regions/3, xa_air_v_args_any_in_map_p/2, xa_air_v_inst_defines_heap_ptr_p/2, xa_air_v_heap_ptr_insts/5, xa_air_v_heap_ptr_edge_params/4, xa_air_v_heap_ptr_prop_edges/4, xa_air_v_heap_ptr_fixpoint/6, xa_air_v_compute_heap_ptrs/2, xa_air_v_wb_op_p/1, xa_air_v_wb_val_ops/2, xa_air_v_any_op_is_val_p/2, xa_air_v_check_wb_inst/8, xa_air_v_args_have_young_fact_p/1, xa_air_v_check_young_dsts/11, xa_air_v_step_young_insts/12, xa_air_v_young_edge_params/4, xa_air_v_young_meet_in/6, xa_air_v_blk_has_catch_call_p/3, xa_air_v_young_df_loop/12, xa_air_v_check_young_blk_params/6, xa_air_v_young_emit_blks/11, xa_air_v_check_young_and_wb/10, xa_air_v_check_p1_vars/7, xa_air_v_check_p1_call_ptrs/8, xa_air_v_poison_all/3, xa_air_v_add_ptr_dsts/2, xa_air_v_poison_ptr_dsts/2, xa_air_v_p1_mem_key/0, xa_air_v_p1_stores_ptr_p/3, xa_air_v_step_p1_insts/15, xa_air_v_p1_edge_params/6, xa_air_v_p1_prop_edges/9, xa_air_v_p1_prop_handlers/8, xa_air_v_p1_df_loop/10, xa_air_v_tailcall_safepoint_p/3, xa_air_v_p1_emit_blks/13, xa_air_v_hdr_kind_tag/1, xa_air_v_hdr_kind_valid_p/1, xa_air_v_hdr_kind_has_val_p/1, xa_air_v_hdr_kind_size_ok_p/2, xa_air_v_hdr_kind_priv_alloc_p/1, xa_air_v_hdr_kind_no_fill_p/1, xa_air_v_hdr_range_hits_val_p/4, xa_air_v_write_base_op/2, xa_air_v_seq_offs/3, xa_air_v_req_init_offsets/1, xa_air_v_check_req_offs/8, xa_air_v_emit_untagged_errs/7, xa_air_v_check_alloc_imm_args/9, xa_air_v_check_untagged_store/11, xa_air_v_step_alloc_insts/14, xa_air_v_alloc_merge_wmap_loop/4, xa_air_v_alloc_wmap_eq_p/2, xa_air_v_alloc_merge_one/2, xa_air_v_alloc_merge_loop/4, xa_air_v_alloc_eq_loop/3, xa_air_v_alloc_eq_p/3, xa_air_v_alloc_edge_params/4, xa_air_v_alloc_prop_edges/7, xa_air_v_alloc_df_loop/11, xa_air_v_alloc_exit_term_p/1, xa_air_v_alloc_emit_blks/13, xa_air_v_seed_ptr_params/3, xa_air_v_check_p1_and_alloc_ext/10, xa_air_v_check_p1_and_alloc/7, xa_air_v_var_consumed_p/4, xa_air_v_check_consumed_vars/9, xa_air_v_inc_use_vars/4, xa_air_v_count_uses_insts/6, xa_air_v_count_fn_uses/5, xa_air_v_step_consume_insts/14, xa_air_v_consume_edge_params/6, xa_air_v_consume_prop/8, xa_air_v_consume_prop_handlers/7, xa_air_v_consume_df_loop/8, xa_air_v_consume_emit_blks/11, xa_air_v_check_consume_uses/6, xa_air_v_check_consume/5, xa_air_v_caps_to_mask/6, xa_air_v_check_req_cap_list/7, xa_air_v_check_cap_allowed/7, xa_air_v_check_attr_caps/8, xa_air_v_check_op_caps_eff/11, xa_air_v_caps_eff_insts/10, xa_air_v_caps_eff_blks/9, xa_air_v_has_back_edge_succs/3, xa_air_v_has_back_edge_p/3, xa_air_v_check_caps_and_effects/8, xa_air_v_verify_fn_opts/5, xa_air_verify_fn/3, xa_air_v_build_data_map_opts/4, xa_air_v_build_data_map/3, xa_air_v_build_fn_map/3, xa_air_v_reserved_entry_lbl_p/1, xa_air_v_check_entry_names_loop/5, xa_air_v_check_fn_entry_aliases/5, xa_air_v_check_all_entry_aliases/4, xa_air_v_verify_funcs_loop/6, xa_air_verify_mod_opts/2, xa_air_verify_mod/1, xa_air_verify_str/1, xa_air_verify_str_priv/1, xa_air_m4a_check_tc_slots/2, xa_air_m4a_check_reject_all/3, xa_air_m4a_check_pass_all/3, xa_air_m4a_check_parse_reject/2, xa_air_m4a_errs_have_p/2, xa_air_m4a_check_reject_msg/3, xa_air_m4a_ptr_mem_errs/1, xa_air_m4a_selftest/0]).
-export_type([xa_air_str_list/0, xa_air_int_list/0, xa_air_str_map/0, xa_air_id_map/0, xa_air_set/0, xa_air_int_set/0, xa_air_int_pair/0, xa_air_res/0, xa_air_mapper/2]).

%% List of AIR identifiers, names, tokens, or verifier diagnostic messages.
-type xa_air_str_list() :: list(string()).

%% List of AIR integer block IDs or indices.
-type xa_air_int_list() :: list(integer()).

%% String-to-string AIR lookup map alias.
-type xa_air_str_map() :: #{string() => string()}.

%% String-to-integer AIR index map alias (e.g., block-name to block-ID maps).
-type xa_air_id_map() :: #{string() => integer()}.

%% String membership set alias for AIR passes.
-type xa_air_set() :: #{string() => boolean()}.

%% Integer membership set alias for AIR CFG and verifier passes.
-type xa_air_int_set() :: #{integer() => boolean()}.

%% Pair of fixnum integers for AIR bounds and counts.
-type xa_air_int_pair() :: {integer(), integer()}.

%% Tagged AIR parse/verify result pair: `(t . val)` on success, `(nil . msg)` on error.
-type xa_air_res() :: {any(), any()}.

%% Checked unary mapping function type for AIR list transformers.
-type xa_air_mapper(A, B) :: fun((A) -> B).

%% Wraps a successful AIR parse or verification result in a (t . value) pair.
% -spec xa_air_ok(any()) -> xa_air_res().
xa_air_ok(V) ->
    al_cons(true, V).

%% Constructs a tagged AIR error result (nil . msg) for uniform failure propagation.
% -spec xa_air_err(any()) -> xa_air_res().
xa_air_err(Msg) ->
    al_cons(nil, Msg).

%% Tests whether an AIR result pair represents an error (car is nil).
% -spec xa_air_err_p(xa_air_res()) -> boolean().
xa_air_err_p(Res) ->
    al_null(al_car(Res)).

%% Converts a Lisp list into a fixed-length vector, handling the empty-list case. Lists of up to 16 elements build the
%% vector with one direct `vec` call: `apply` on the variadic `vec` walks the list twice and allocates twice.
% -spec xa_air_list_to_vec(list()) -> list().
xa_air_list_to_vec(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_vec([]);
        false ->
            T1 = al_cdr(Xs),
            case (T1 =:= nil orelse T1 =:= []) of
                true -> al_vec([al_car(Xs)]);
                false ->
                    T2 = al_cdr(T1),
                    case (T2 =:= nil orelse T2 =:= []) of
                        true -> al_vec([al_car(Xs), al_car(T1)]);
                        false ->
                            T3 = al_cdr(T2),
                            case (T3 =:= nil orelse T3 =:= []) of
                                true -> al_vec([al_car(Xs), al_car(T1), al_car(T2)]);
                                false ->
                                    T4 = al_cdr(T3),
                                    case (T4 =:= nil orelse T4 =:= []) of
                                        true -> al_vec([al_car(Xs), al_car(T1), al_car(T2), al_car(T3)]);
                                        false ->
                                            T5 = al_cdr(T4),
                                            case (T5 =:= nil orelse T5 =:= []) of
                                                true -> al_vec([al_car(Xs), al_car(T1), al_car(T2), al_car(T3), al_car(T4)]);
                                                false ->
                                                    T6 = al_cdr(T5),
                                                    case (T6 =:= nil orelse T6 =:= []) of
                                                        true -> al_vec([al_car(Xs), al_car(T1), al_car(T2), al_car(T3), al_car(T4), al_car(T5)]);
                                                        false ->
                                                            T7 = al_cdr(T6),
                                                            case (T7 =:= nil orelse T7 =:= []) of
                                                                true -> al_vec([al_car(Xs), al_car(T1), al_car(T2), al_car(T3), al_car(T4), al_car(T5), al_car(T6)]);
                                                                false -> case al_null(al_cdr(T7)) of
                                                                    true -> al_vec([
                                                                        al_car(Xs),
                                                                        al_car(T1),
                                                                        al_car(T2),
                                                                        al_car(T3),
                                                                        al_car(T4),
                                                                        al_car(T5),
                                                                        al_car(T6),
                                                                        al_car(T7)
                                                                    ]);
                                                                    false -> xa_air_list_to_vec_long(Xs, al_cdr(T7))
                                                                end
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% xa-air-list-to-vec for a list of more than 8 elements (`t8`: the cell of its ninth): one direct `vec` call up to 16
%% elements, `apply` beyond.
% -spec xa_air_list_to_vec_long(list(), any()) -> list().
xa_air_list_to_vec_long(Xs, T8) ->
    C1 = al_cdr(Xs),
    C2 = al_cdr(C1),
    C3 = al_cdr(C2),
    C4 = al_cdr(C3),
    C5 = al_cdr(C4),
    C6 = al_cdr(C5),
    C7 = al_cdr(C6),
    T9 = al_cdr(T8),
    case (T9 =:= nil orelse T9 =:= []) of
        true ->
            al_vec([
                al_car(Xs),
                al_car(C1),
                al_car(C2),
                al_car(C3),
                al_car(C4),
                al_car(C5),
                al_car(C6),
                al_car(C7),
                al_car(T8)
            ]);
        false ->
            T10 = al_cdr(T9),
            case (T10 =:= nil orelse T10 =:= []) of
                true ->
                    al_vec([
                        al_car(Xs),
                        al_car(C1),
                        al_car(C2),
                        al_car(C3),
                        al_car(C4),
                        al_car(C5),
                        al_car(C6),
                        al_car(C7),
                        al_car(T8),
                        al_car(T9)
                    ]);
                false ->
                    T11 = al_cdr(T10),
                    case (T11 =:= nil orelse T11 =:= []) of
                        true ->
                            al_vec([
                                al_car(Xs),
                                al_car(C1),
                                al_car(C2),
                                al_car(C3),
                                al_car(C4),
                                al_car(C5),
                                al_car(C6),
                                al_car(C7),
                                al_car(T8),
                                al_car(T9),
                                al_car(T10)
                            ]);
                        false ->
                            T12 = al_cdr(T11),
                            case (T12 =:= nil orelse T12 =:= []) of
                                true ->
                                    al_vec([
                                        al_car(Xs),
                                        al_car(C1),
                                        al_car(C2),
                                        al_car(C3),
                                        al_car(C4),
                                        al_car(C5),
                                        al_car(C6),
                                        al_car(C7),
                                        al_car(T8),
                                        al_car(T9),
                                        al_car(T10),
                                        al_car(T11)
                                    ]);
                                false ->
                                    T13 = al_cdr(T12),
                                    case (T13 =:= nil orelse T13 =:= []) of
                                        true ->
                                            al_vec([
                                                al_car(Xs),
                                                al_car(C1),
                                                al_car(C2),
                                                al_car(C3),
                                                al_car(C4),
                                                al_car(C5),
                                                al_car(C6),
                                                al_car(C7),
                                                al_car(T8),
                                                al_car(T9),
                                                al_car(T10),
                                                al_car(T11),
                                                al_car(T12)
                                            ]);
                                        false ->
                                            T14 = al_cdr(T13),
                                            case (T14 =:= nil orelse T14 =:= []) of
                                                true ->
                                                    al_vec([
                                                        al_car(Xs),
                                                        al_car(C1),
                                                        al_car(C2),
                                                        al_car(C3),
                                                        al_car(C4),
                                                        al_car(C5),
                                                        al_car(C6),
                                                        al_car(C7),
                                                        al_car(T8),
                                                        al_car(T9),
                                                        al_car(T10),
                                                        al_car(T11),
                                                        al_car(T12),
                                                        al_car(T13)
                                                    ]);
                                                false ->
                                                    T15 = al_cdr(T14),
                                                    case (T15 =:= nil orelse T15 =:= []) of
                                                        true -> al_vec([
                                                            al_car(Xs),
                                                            al_car(C1),
                                                            al_car(C2),
                                                            al_car(C3),
                                                            al_car(C4),
                                                            al_car(C5),
                                                            al_car(C6),
                                                            al_car(C7),
                                                            al_car(T8),
                                                            al_car(T9),
                                                            al_car(T10),
                                                            al_car(T11),
                                                            al_car(T12),
                                                            al_car(T13),
                                                            al_car(T14)
                                                        ]);
                                                        false -> case al_null(al_cdr(T15)) of
                                                            true -> al_vec([
                                                                al_car(Xs),
                                                                al_car(C1),
                                                                al_car(C2),
                                                                al_car(C3),
                                                                al_car(C4),
                                                                al_car(C5),
                                                                al_car(C6),
                                                                al_car(C7),
                                                                al_car(T8),
                                                                al_car(T9),
                                                                al_car(T10),
                                                                al_car(T11),
                                                                al_car(T12),
                                                                al_car(T13),
                                                                al_car(T14),
                                                                al_car(T15)
                                                            ]);
                                                            false -> al_apply(vec, Xs)
                                                        end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Tail-recursively maps a unary function over a list into an accumulator, preserving order.
% -spec xa_air_map_list_loop(xa_air_mapper(A, B), list(A), list(B)) -> list(B).
xa_air_map_list_loop(F, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_map_list_loop(F, al_cdr(Xs), al_cons(F(al_car(Xs)), Acc))
    end.

%% Validates that an S-expression is nil-terminated rather than an improper dotted pair.
% -spec xa_air_proper_list_p(any()) -> boolean().
xa_air_proper_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_air_proper_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Normalizes a non-empty symbol or string into an AIR identifier string (downcasing strings).
xa_air_ident_str(X) ->
    case is_atom(X) of
        true -> S = symbol_to_string(X),
        case (al_len(S) > 0) of
            true -> S;
            false -> nil
        end;
        false -> case is_list(X) of
            true -> case (al_len(X) > 0) of
                true -> string:lowercase(X);
                false -> nil
            end;
            false -> nil
        end
    end.

%% Extracts a valid SSA value identifier, rejecting empty names and the reserved boolean t.
xa_air_val_ident_str(X) ->
    S = xa_air_ident_str(X),
    case ((S =:= nil orelse S =:= []) orelse (S =:= "t")) of
        true -> nil;
        false -> S
    end.

%% Formats a symbol name for canonical AIR printing, bar-escaping nil and t so they round-trip.
% -spec xa_air_sym_repr(any()) -> string().
xa_air_sym_repr(S) ->
    case (not is_list(S)) of
        true -> xa_std_format_sexp(S);
        false ->
            Low = string:lowercase(S),
            case ((Low =:= "nil") orelse (Low =:= "t")) of
                true -> xa_std_sym_bar_esc(S, 0, al_len(S), ["|"]);
                false -> xa_std_sym_repr(S)
            end
    end.

%% Tests whether an ASCII byte code is a valid hexadecimal digit (0-9, a-f, A-F).
% -spec xa_air_hex_char_p(integer()) -> boolean().
xa_air_hex_char_p(C) ->
    (((C >= 48) andalso (C =< 57)) orelse
        ((C >= 97) andalso (C =< 102)) orelse
        ((C >= 65) andalso (C =< 70))).

%% Tail-recursively checks that all remaining characters from the given index are hex digits.
% -spec xa_air_hex_digits_loop(string(), integer(), integer()) -> boolean().
xa_air_hex_digits_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(xa_air_hex_char_p(al_at(S, I))) of
            true -> xa_air_hex_digits_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Recognizes #x... / #X... hexadecimal float bit-pattern immediates of 1 to 16 digits.
% -spec xa_air_hex_imm_p(string()) -> boolean().
xa_air_hex_imm_p(S) ->
    N = al_len(S),
    case ((N < 3) orelse (N > 18)) of
        true -> nil;
        false ->
            C0 = al_at(S, 0),
            C1 = al_at(S, 1),
            case ((C0 =:= 35) andalso ((C1 =:= 120) orelse (C1 =:= 88))) of
                true -> xa_air_hex_digits_loop(S, 2, N);
                false -> nil
            end
    end.

%% Tail-recursively accumulates string tokens separated by single spaces in reverse order.
% -spec xa_air_join_sp_loop(xa_air_str_list(), xa_air_str_list()) -> string().
xa_air_join_sp_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_join_rev(Acc);
        false ->
            Nxt = al_cdr(Xs),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> xa_join_rev(al_cons(al_car(Xs), Acc));
                false -> xa_air_join_sp_loop(Nxt, [" " | al_cons(al_car(Xs), Acc)])
            end
    end.

%% Joins a list of string tokens with single spaces for canonical AIR rendering.
% -spec xa_air_join_sp(xa_air_str_list()) -> string().
xa_air_join_sp(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> "";
        false -> xa_air_join_sp_loop(Xs, nil)
    end.

%% Module: (list 'air-mod name data funcs attrs)
xa_air_mk_mod(Name, Data, Funcs, Attrs) ->
    ['air-mod', Name, Data, Funcs, Attrs].

%% Extracts the module name string from an air-mod record.
xa_air_mod_name(M) ->
    al_nth(1, M).

%% Extracts the list of static data definitions from an air-mod record.
xa_air_mod_data(M) ->
    al_nth(2, M).

%% Extracts the list of air-fn function records from an air-mod record.
xa_air_mod_funcs(M) ->
    al_nth(3, M).

%% Extracts the module-level attribute list from an air-mod record.
xa_air_mod_attrs(M) ->
    al_nth(3, case (is_list(M) andalso M =/= []) of
    true -> al_cdr(M);
    false -> nil
end).

%% Function: (list 'air-fn name params rets effects caps blocks valtbl valord blkidx attrs)
xa_air_mk_fn(Name, Params, Rets, Effects, Caps, Blocks, Valtbl, Valord, Blkidx, Attrs) ->
    ['air-fn', Name, Params, Rets, Effects, Caps, Blocks, Valtbl, Valord, Blkidx, Attrs].

%% Extracts the function symbol name from an air-fn record.
xa_air_fn_name(F) ->
    al_nth(1, F).

%% Extracts the parameter specification list from an air-fn record.
xa_air_fn_params(F) ->
    al_nth(2, F).

%% Extracts the declared return type list from an air-fn record.
xa_air_fn_rets(F) ->
    al_nth(3, F).

%% Extracts the declared effect bitmask from an air-fn record.
xa_air_fn_effects(F) ->
    al_nth(3, case (is_list(F) andalso F =/= []) of
    true -> al_cdr(F);
    false -> nil
end).

%% Extracts the declared capability bitmask from an air-fn record.
xa_air_fn_caps(F) ->
    T1 = case (is_list(F) andalso F =/= []) of
        true -> al_cdr(F);
        false -> nil
    end,
    T2 = case (is_list(T1) andalso T1 =/= []) of
        true -> al_cdr(T1);
        false -> nil
    end,
    al_nth(3, T2).

%% Extracts the ordered list of air-blk basic blocks from an air-fn record.
xa_air_fn_blocks(F) ->
    T1 = case (is_list(F) andalso F =/= []) of
        true -> al_cdr(F);
        false -> nil
    end,
    T2 = case (is_list(T1) andalso T1 =/= []) of
        true -> al_cdr(T1);
        false -> nil
    end,
    T3 = case (is_list(T2) andalso T2 =/= []) of
        true -> al_cdr(T2);
        false -> nil
    end,
    al_nth(3, T3).

%% Extracts the SSA value table mapping names to type and definition metadata.
xa_air_fn_valtbl(F) ->
    T1 = case (is_list(F) andalso F =/= []) of
        true -> al_cdr(F);
        false -> nil
    end,
    T2 = case (is_list(T1) andalso T1 =/= []) of
        true -> al_cdr(T1);
        false -> nil
    end,
    T3 = case (is_list(T2) andalso T2 =/= []) of
        true -> al_cdr(T2);
        false -> nil
    end,
    T4 = case (is_list(T3) andalso T3 =/= []) of
        true -> al_cdr(T3);
        false -> nil
    end,
    al_nth(3, T4).

%% Extracts the canonical definition-order list of SSA value names in a function.
xa_air_fn_valord(F) ->
    T1 = case (is_list(F) andalso F =/= []) of
        true -> al_cdr(F);
        false -> nil
    end,
    T2 = case (is_list(T1) andalso T1 =/= []) of
        true -> al_cdr(T1);
        false -> nil
    end,
    T3 = case (is_list(T2) andalso T2 =/= []) of
        true -> al_cdr(T2);
        false -> nil
    end,
    T4 = case (is_list(T3) andalso T3 =/= []) of
        true -> al_cdr(T3);
        false -> nil
    end,
    T5 = case (is_list(T4) andalso T4 =/= []) of
        true -> al_cdr(T4);
        false -> nil
    end,
    al_nth(3, T5).

%% Extracts the block-name-to-index map used for fast CFG target lookups.
xa_air_fn_blkidx(F) ->
    T1 = case (is_list(F) andalso F =/= []) of
        true -> al_cdr(F);
        false -> nil
    end,
    T2 = case (is_list(T1) andalso T1 =/= []) of
        true -> al_cdr(T1);
        false -> nil
    end,
    T3 = case (is_list(T2) andalso T2 =/= []) of
        true -> al_cdr(T2);
        false -> nil
    end,
    T4 = case (is_list(T3) andalso T3 =/= []) of
        true -> al_cdr(T3);
        false -> nil
    end,
    T5 = case (is_list(T4) andalso T4 =/= []) of
        true -> al_cdr(T4);
        false -> nil
    end,
    T6 = case (is_list(T5) andalso T5 =/= []) of
        true -> al_cdr(T5);
        false -> nil
    end,
    al_nth(3, T6).

%% Extracts the function-level attribute list from an air-fn record.
xa_air_fn_attrs(F) ->
    T1 = case (is_list(F) andalso F =/= []) of
        true -> al_cdr(F);
        false -> nil
    end,
    T2 = case (is_list(T1) andalso T1 =/= []) of
        true -> al_cdr(T1);
        false -> nil
    end,
    T3 = case (is_list(T2) andalso T2 =/= []) of
        true -> al_cdr(T2);
        false -> nil
    end,
    T4 = case (is_list(T3) andalso T3 =/= []) of
        true -> al_cdr(T3);
        false -> nil
    end,
    T5 = case (is_list(T4) andalso T4 =/= []) of
        true -> al_cdr(T4);
        false -> nil
    end,
    T6 = case (is_list(T5) andalso T5 =/= []) of
        true -> al_cdr(T5);
        false -> nil
    end,
    T7 = case (is_list(T6) andalso T6 =/= []) of
        true -> al_cdr(T6);
        false -> nil
    end,
    al_nth(3, T7).

%% Block: (list 'air-blk id name params insts term attrs). Share the immutable empty attribute tail.
xa_air_mk_blk(Id, Name, Params, Insts, Term, Attrs) ->
    ['air-blk' | [Id | [Name | [Params | [Insts | al_cons(Term, case (Attrs =:= nil orelse Attrs =:= []) of
    true -> [nil];
    false -> [Attrs]
end)]]]]].

%% Extracts the numeric block index from an air-blk record.
xa_air_blk_id(B) ->
    al_nth(1, B).

%% Extracts the label string from an air-blk record.
xa_air_blk_name(B) ->
    al_nth(2, B).

%% Extracts the block-argument (SSA phi) parameter list from an air-blk record.
xa_air_blk_params(B) ->
    al_nth(3, B).

%% Extracts the sequential air-inst instruction list from an air-blk record.
xa_air_blk_insts(B) ->
    al_nth(3, case (is_list(B) andalso B =/= []) of
    true -> al_cdr(B);
    false -> nil
end).

%% Extracts the terminating air-term record that ends a basic block.
xa_air_blk_term(B) ->
    T1 = case (is_list(B) andalso B =/= []) of
        true -> al_cdr(B);
        false -> nil
    end,
    T2 = case (is_list(T1) andalso T1 =/= []) of
        true -> al_cdr(T1);
        false -> nil
    end,
    al_nth(3, T2).

%% Extracts the block-level attribute list from an air-blk record.
xa_air_blk_attrs(B) ->
    T1 = case (is_list(B) andalso B =/= []) of
        true -> al_cdr(B);
        false -> nil
    end,
    T2 = case (is_list(T1) andalso T1 =/= []) of
        true -> al_cdr(T1);
        false -> nil
    end,
    T3 = case (is_list(T2) andalso T2 =/= []) of
        true -> al_cdr(T2);
        false -> nil
    end,
    al_nth(3, T3).

%% Inst: (list 'air-inst dsts op args facts src attrs). Reuse absent metadata tails.
xa_air_mk_inst(Dsts, Op, Args, Facts, Src, Attrs) ->
    Tail = case (not (Attrs =:= nil orelse Attrs =:= [])) of
        true -> [Facts, Src, Attrs];
        false -> case (not (Src =:= nil orelse Src =:= [])) of
            true -> [Facts | al_cons(Src, [nil])];
            false -> case (not (Facts =:= nil orelse Facts =:= [])) of
                true -> al_cons(Facts, [nil, nil]);
                false -> [nil, nil, nil]
            end
        end
    end,
    ['air-inst' | [Dsts | [Op | al_cons(Args, Tail)]]].

%% Extracts the list of (name type) SSA destinations defined by an instruction.
xa_air_inst_dsts(Ins) ->
    al_nth(1, Ins).

%% Extracts the operation mnemonic string from an air-inst record.
xa_air_inst_op(Ins) ->
    al_nth(2, Ins).

%% Extracts the parsed operand list from an air-inst record.
xa_air_inst_args(Ins) ->
    al_nth(3, Ins).

%% Extracts the refinement facts attached to an instruction's result.
xa_air_inst_facts(Ins) ->
    al_nth(3, case (is_list(Ins) andalso Ins =/= []) of
    true -> al_cdr(Ins);
    false -> nil
end).

%% Extracts the optional source-location span tag from an air-inst record.
xa_air_inst_src(Ins) ->
    T1 = case (is_list(Ins) andalso Ins =/= []) of
        true -> al_cdr(Ins);
        false -> nil
    end,
    T2 = case (is_list(T1) andalso T1 =/= []) of
        true -> al_cdr(T1);
        false -> nil
    end,
    al_nth(3, T2).

%% Extracts the trailing (key value) attribute alist from an air-inst record.
xa_air_inst_attrs(Ins) ->
    T1 = case (is_list(Ins) andalso Ins =/= []) of
        true -> al_cdr(Ins);
        false -> nil
    end,
    T2 = case (is_list(T1) andalso T1 =/= []) of
        true -> al_cdr(T1);
        false -> nil
    end,
    T3 = case (is_list(T2) andalso T2 =/= []) of
        true -> al_cdr(T2);
        false -> nil
    end,
    al_nth(3, T3).

%% Term: (list 'air-term op args src attrs). Reuse absent metadata tails.
xa_air_mk_term(Op, Args, Src, Attrs) ->
    Tail = case (not (Attrs =:= nil orelse Attrs =:= [])) of
        true -> [Src, Attrs];
        false -> case (not (Src =:= nil orelse Src =:= [])) of
            true -> al_cons(Src, [nil]);
            false -> [nil, nil]
        end
    end,
    ['air-term' | [Op | al_cons(Args, Tail)]].

%% Extracts the terminator mnemonic string from an air-term record.
xa_air_term_op(Tm) ->
    al_nth(1, Tm).

%% Extracts the parsed operand and branch-target list from an air-term record.
xa_air_term_args(Tm) ->
    al_nth(2, Tm).

%% Extracts the optional source-location span tag from an air-term record.
xa_air_term_src(Tm) ->
    al_nth(3, Tm).

%% Extracts the trailing (key value) attribute alist from an air-term record.
xa_air_term_attrs(Tm) ->
    al_nth(3, case (is_list(Tm) andalso Tm =/= []) of
    true -> al_cdr(Tm);
    false -> nil
end).

%% Maximum object byte size (32 KiB) eligible for young-generation nursery allocation.
% -spec xa_air_young_max() -> integer().
xa_air_young_max() ->
    32768.

%% Maps each AIR scalar type name to its byte width (0 for b1, -1 if unknown).
% -spec xa_air_scalar_type_bytes(string()) -> integer().
xa_air_scalar_type_bytes(Ty) ->
    case (Ty =:= "val") of
        true -> 8;
        false -> case (Ty =:= "i64") of
            true -> 8;
            false -> case (Ty =:= "f64") of
                true -> 8;
                false -> case (Ty =:= "ptr") of
                    true -> 8;
                    false -> case (Ty =:= "i32") of
                        true -> 4;
                        false -> case (Ty =:= "f32") of
                            true -> 4;
                            false -> case (Ty =:= "i16") of
                                true -> 2;
                                false -> case (Ty =:= "i8") of
                                    true -> 1;
                                    false -> case (Ty =:= "b1") of
                                        true -> 0;
                                        false -> -1
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Tests whether a scalar type is a valid SIMD vector lane element (i8..i64, f32, f64).
% -spec xa_air_vec_elem_type_p(string()) -> boolean().
xa_air_vec_elem_type_p(Ty) ->
    ((Ty =:= "i64") orelse
        (Ty =:= "i32") orelse
        (Ty =:= "i16") orelse
        (Ty =:= "i8") orelse
        (Ty =:= "f64") orelse
        (Ty =:= "f32")).

%% Validates that an AIR type is a known scalar or a (vec elem lanes) with 1..65536 lanes.
% -spec xa_air_type_valid_p(any()) -> boolean().
xa_air_type_valid_p(Ty) ->
    case is_list(Ty) of
        true -> (xa_air_scalar_type_bytes(Ty) >= 0);
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso
            (al_car(Ty) =:= vec) andalso
            al_pairp(al_cdr(Ty)) andalso
            al_pairp(al_cdr(al_cdr(Ty))) andalso
            al_null(al_cdr(al_cdr(al_cdr(Ty))))) of
            true -> Elem = al_nth(1, Ty),
            Lanes = al_nth(2, Ty),
            case is_list(Elem) of
                true ->
                    case al_truthy(xa_air_vec_elem_type_p(Elem)) of
                        true ->
                            (is_number(Lanes) andalso (Lanes >= 1) andalso (Lanes =< 65536));
                        false -> nil
                    end;
                false -> nil
            end;
            false -> nil
        end
    end.

%% Checks structural equality between two normalized AIR scalar or vector types.
% -spec xa_air_type_eq_p(any(), any()) -> boolean().
xa_air_type_eq_p(T1, T2) ->
    case (is_list(T1) andalso is_list(T2)) of
        true -> (T1 =:= T2);
        false -> case ((is_list(T1) andalso T1 =/= []) andalso
            (is_list(T2) andalso T2 =/= []) andalso
            (al_car(T1) =:= vec) andalso
            (al_car(T2) =:= vec)) of
            true -> ((al_nth(1, T1) =:= al_nth(1, T2)) andalso (al_nth(2, T1) =:= al_nth(2, T2)));
            false -> nil
        end
    end.

%% Computes the total storage size in bytes for a scalar or SIMD vector AIR type.
% -spec xa_air_type_bytes(any()) -> integer().
xa_air_type_bytes(Ty) ->
    case is_list(Ty) of
        true -> B = xa_air_scalar_type_bytes(Ty),
        case (B >= 0) of
            true -> B;
            false -> 0
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso
            (al_car(Ty) =:= vec) andalso
            al_pairp(al_cdr(Ty)) andalso
            al_pairp(al_cdr(al_cdr(Ty))) andalso
            al_null(al_cdr(al_cdr(al_cdr(Ty))))) of
            true -> Eb = case is_list(al_nth(1, Ty)) of
                true -> xa_air_scalar_type_bytes(al_nth(1, Ty));
                false -> -1
            end,
            Lanes = al_nth(2, Ty),
            case ((Eb > 0) andalso is_number(Lanes) andalso (Lanes >= 1) andalso (Lanes =< 65536)) of
                true -> (Eb * Lanes);
                false -> 0
            end;
            false -> 0
        end
    end.

%% Maps a canonical AIR effect name (read..noreturn) to its single-bit mask value.
% -spec xa_air_eff_bit(string()) -> integer().
xa_air_eff_bit(Name) ->
    case (Name =:= "read") of
        true -> 1;
        false -> case (Name =:= "write") of
            true -> 2;
            false -> case (Name =:= "alloc") of
                true -> 4;
                false -> case (Name =:= "move") of
                    true -> 8;
                    false -> case (Name =:= "hp") of
                        true -> 16;
                        false -> case (Name =:= "trap") of
                            true -> 32;
                            false -> case (Name =:= "div") of
                                true -> 64;
                                false -> case (Name =:= "sync") of
                                    true -> 128;
                                    false -> case (Name =:= "noreturn") of
                                        true -> 256;
                                        false -> 0
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Decodes a 9-bit effect bitmask into its canonical ordered list of effect names.
% -spec xa_air_eff_names(any()) -> xa_air_str_list().
xa_air_eff_names(Mask) ->
    case ((not is_number(Mask)) orelse (Mask < 0) orelse (Mask > 511)) of
        true -> nil;
        false ->
            E8 = case (not ((Mask band 256) =:= 0)) of
                true -> ["noreturn"];
                false -> nil
            end,
            E7 = case (not ((Mask band 128) =:= 0)) of
                true -> al_cons("sync", E8);
                false -> E8
            end,
            E6 = case (not ((Mask band 64) =:= 0)) of
                true -> al_cons("div", E7);
                false -> E7
            end,
            E5 = case (not ((Mask band 32) =:= 0)) of
                true -> al_cons("trap", E6);
                false -> E6
            end,
            E4 = case (not ((Mask band 16) =:= 0)) of
                true -> al_cons("hp", E5);
                false -> E5
            end,
            E3 = case (not ((Mask band 8) =:= 0)) of
                true -> al_cons("move", E4);
                false -> E4
            end,
            E2 = case (not ((Mask band 4) =:= 0)) of
                true -> al_cons("alloc", E3);
                false -> E3
            end,
            E1 = case (not ((Mask band 2) =:= 0)) of
                true -> al_cons("write", E2);
                false -> E2
            end,
            case (not ((Mask band 1) =:= 0)) of
                true -> al_cons("read", E1);
                false -> E1
            end
    end.

%% Maps a capability name (io, fs-ro, fs-rw, fs, net, ..., ffi) to its bitmask value.
% -spec xa_air_cap_bit(string()) -> integer().
xa_air_cap_bit(Name) ->
    case (Name =:= "io") of
        true -> 1;
        false -> case (Name =:= "fs-ro") of
            true -> 2;
            false -> case (Name =:= "fs-rw") of
                true -> 4;
                false -> case (Name =:= "fs") of
                    true -> 6;
                    false -> case (Name =:= "net") of
                        true -> 8;
                        false -> case (Name =:= "exec") of
                            true -> 16;
                            false -> case (Name =:= "actors") of
                                true -> 32;
                                false -> case (Name =:= "jit") of
                                    true -> 64;
                                    false -> case (Name =:= "try") of
                                        true -> 128;
                                        false -> case (Name =:= "dyn") of
                                            true -> 256;
                                            false -> case (Name =:= "ffi") of
                                                true -> 512;
                                                false -> case (Name =:= "io+ffi") of
                                                    true -> 513;
                                                    false -> case (Name =:= "io+fs-ro") of
                                                        true -> 3;
                                                        false -> case (Name =:= "io+fs-rw") of
                                                            true -> 5;
                                                            false -> 0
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

%% Decodes a 10-bit capability bitmask (0..1023) into its canonical ordered list of capability names.
% -spec xa_air_cap_names(any()) -> xa_air_str_list().
xa_air_cap_names(Mask) ->
    case ((not is_number(Mask)) orelse (Mask < 0) orelse (Mask > 1023)) of
        true -> nil;
        false ->
            C9 = case (not ((Mask band 512) =:= 0)) of
                true -> ["ffi"];
                false -> nil
            end,
            C8 = case (not ((Mask band 256) =:= 0)) of
                true -> al_cons("dyn", C9);
                false -> C9
            end,
            C7 = case (not ((Mask band 128) =:= 0)) of
                true -> al_cons("try", C8);
                false -> C8
            end,
            C6 = case (not ((Mask band 64) =:= 0)) of
                true -> al_cons("jit", C7);
                false -> C7
            end,
            C5 = case (not ((Mask band 32) =:= 0)) of
                true -> al_cons("actors", C6);
                false -> C6
            end,
            C4 = case (not ((Mask band 16) =:= 0)) of
                true -> al_cons("exec", C5);
                false -> C5
            end,
            C3 = case (not ((Mask band 8) =:= 0)) of
                true -> al_cons("net", C4);
                false -> C4
            end,
            C2 = case (not ((Mask band 4) =:= 0)) of
                true -> al_cons("fs-rw", C3);
                false -> C3
            end,
            C1 = case (not ((Mask band 2) =:= 0)) of
                true -> al_cons("fs-ro", C2);
                false -> C2
            end,
            case (not ((Mask band 1) =:= 0)) of
                true -> al_cons("io", C1);
                false -> C1
            end
    end.

%% Checks whether required capabilities are permitted, treating fs-rw as implying fs-ro.
% -spec xa_air_cap_allowed_p(any(), any()) -> boolean().
xa_air_cap_allowed_p(Req, Allowed) ->
    case ((not is_number(Req)) orelse
        (not is_number(Allowed)) orelse
        (Req < 0) orelse
        (Req > 1023) orelse
        (Allowed < 0) orelse
        (Allowed > 1023)) of
        true -> nil;
        false ->
            Eff = case (not ((Allowed band 4) =:= 0)) of
                true -> (Allowed bor 2);
                false -> Allowed
            end,
            ((Req band Eff) =:= Req)
    end.

%% Named target capability-deny bitmasks derived directly from canonical capability bits (io=1..ffi=512).
% -spec xa_tgt_cap_deny_ios() -> integer().
xa_tgt_cap_deny_ios() ->
    (xa_air_cap_bit("exec") bor xa_air_cap_bit("jit")).

%% Return the Windows x64 denied capability bitmask (!jit until W^X JIT support is added).
% -spec xa_tgt_cap_deny_win64() -> integer().
xa_tgt_cap_deny_win64() ->
    xa_air_cap_bit("jit").

%% Return the Android NDK denied capability bitmask (!exec | !jit): app sandboxes forbid exec and W^X JIT pages, while
%% actors run on Bionic pthreads (stock OS-thread actors and the --acr epoll green-actor runtime).
% -spec xa_tgt_cap_deny_android() -> integer().
xa_tgt_cap_deny_android() ->
    (xa_air_cap_bit("exec") bor xa_air_cap_bit("jit")).

%% Reject capabilities without a runtime implementation on browser wasm32.
% -spec xa_tgt_cap_deny_wasm_unknown() -> integer().
xa_tgt_cap_deny_wasm_unknown() ->
    (xa_air_cap_bit("try") bor (xa_air_cap_bit("fs-ro") bor (xa_air_cap_bit("fs-rw") bor (xa_air_cap_bit("net") bor (xa_air_cap_bit("exec") bor (xa_air_cap_bit("actors") bor xa_air_cap_bit("jit"))))))).

%% WASI implements stdio and clocks but not filesystem access or xa-try, so use the same deny mask.
% -spec xa_tgt_cap_deny_wasm_wasi() -> integer().
xa_tgt_cap_deny_wasm_wasi() ->
    xa_tgt_cap_deny_wasm_unknown().

%% Lookup canonical target descriptor (name isa os obj-fmt sym-pfx macho-plat caps-deny impl-chain) or nil.
xa_tgt_lookup(RawName) ->
    case (not is_list(RawName)) of
        true -> nil;
        false ->
            S = string:lowercase(RawName),
            case ((S =:= "x86-64-linux") orelse (S =:= "x86_64-linux") orelse (S =:= "x86-64")) of
                true -> [
                    "x86-64-linux",
                    "x86-64",
                    "linux",
                    "elf64",
                    "",
                    0,
                    0,
                    ["x86-64-linux", "linux-glibc", "linux", "linux-kernel", "x86-64", "portable"]
                ];
                false -> case ((S =:= "aarch64-linux") orelse (S =:= "arm64-linux") orelse (S =:= "aarch64")) of
                    true -> [
                        "aarch64-linux",
                        "aarch64",
                        "linux",
                        "elf64",
                        "",
                        0,
                        0,
                        ["aarch64-linux", "linux-glibc", "linux", "linux-kernel", "aarch64", "portable"]
                    ];
                    false -> case ((S =:= "aarch64-apple-darwin") orelse
                        (S =:= "arm64-apple-darwin") orelse
                        (S =:= "arm64-macos")) of
                        true -> [
                            "aarch64-apple-darwin",
                            "aarch64",
                            "darwin",
                            "macho64",
                            "_",
                            1,
                            0,
                            ["aarch64-apple-darwin", "darwin", "apple", "aarch64", "portable"]
                        ];
                        false -> case ((S =:= "aarch64-apple-ios") orelse (S =:= "arm64-ios")) of
                            true -> [
                                "aarch64-apple-ios",
                                "aarch64",
                                "ios",
                                "macho64",
                                "_",
                                2,
                                xa_tgt_cap_deny_ios(),
                                ["aarch64-apple-ios", "ios", "apple", "aarch64", "portable"]
                            ];
                            false -> case ((S =:= "aarch64-apple-ios-sim") orelse (S =:= "arm64-ios-sim")) of
                                true -> [
                                    "aarch64-apple-ios-sim",
                                    "aarch64",
                                    "ios-sim",
                                    "macho64",
                                    "_",
                                    7,
                                    xa_tgt_cap_deny_ios(),
                                    ["aarch64-apple-ios-sim", "ios-sim", "ios", "apple", "aarch64", "portable"]
                                ];
                                false -> case ((S =:= "aarch64-linux-android") orelse (S =:= "arm64-android") orelse (S =:= "android-arm64")) of
                                    true -> [
                                        "aarch64-linux-android",
                                        "aarch64",
                                        "android",
                                        "elf64",
                                        "",
                                        0,
                                        xa_tgt_cap_deny_android(),
                                        ["aarch64-linux-android", "android", "linux-kernel", "aarch64", "portable"]
                                    ];
                                    false -> case ((S =:= "x86-64-linux-android") orelse
                                        (S =:= "x86_64-linux-android") orelse
                                        (S =:= "android-x64")) of
                                        true -> [
                                            "x86-64-linux-android",
                                            "x86-64",
                                            "android",
                                            "elf64",
                                            "",
                                            0,
                                            xa_tgt_cap_deny_android(),
                                            ["x86-64-linux-android", "android", "linux-kernel", "x86-64", "portable"]
                                        ];
                                        false -> case ((S =:= "x86-64-pc-windows-msvc") orelse
                                            (S =:= "x86_64-pc-windows-msvc") orelse
                                            (S =:= "x86-64-windows") orelse
                                            (S =:= "win64")) of
                                            true -> [
                                                "x86-64-pc-windows-msvc",
                                                "x86-64",
                                                "windows",
                                                "coff64",
                                                "",
                                                0,
                                                xa_tgt_cap_deny_win64(),
                                                ["x86-64-pc-windows-msvc", "windows", "x86-64", "portable"]
                                            ];
                                            false -> case ((S =:= "wasm32-unknown-unknown") orelse (S =:= "wasm32") orelse (S =:= "wasm32-web")) of
                                                true -> [
                                                    "wasm32-unknown-unknown",
                                                    "wasm32",
                                                    "wasm",
                                                    "wasm32",
                                                    "",
                                                    0,
                                                    xa_tgt_cap_deny_wasm_unknown(),
                                                    ["wasm32-unknown-unknown", "wasm32", "portable"]
                                                ];
                                                false -> case ((S =:= "wasm32-wasi") orelse (S =:= "wasm32-wasip1")) of
                                                    true -> [
                                                        "wasm32-wasi",
                                                        "wasm32",
                                                        "wasi",
                                                        "wasm32",
                                                        "",
                                                        0,
                                                        xa_tgt_cap_deny_wasm_wasi(),
                                                        ["wasm32-wasi", "wasi", "wasm32", "portable"]
                                                    ];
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

%% Return the canonical triple name string of a target descriptor.
xa_tgt_name(Td) ->
    al_nth(0, Td).

%% Return the ISA string ("x86-64", "aarch64", or "wasm32") of a target descriptor.
xa_tgt_isa(Td) ->
    al_nth(1, Td).

%% Return the OS string ("linux", "darwin", "ios", "ios-sim", "android", "windows", "wasm", or "wasi").
xa_tgt_os(Td) ->
    al_nth(2, Td).

%% Return the object format string ("elf64", "macho64", "coff64", or "wasm32") of a target descriptor.
xa_tgt_obj_fmt(Td) ->
    al_nth(3, Td).

%% Return the C symbol prefix string ("" on Linux/Android/Win64/Wasm32, "_" on Apple).
xa_tgt_sym_pfx(Td) ->
    al_nth(4, Td).

%% Return the Mach-O LC_BUILD_VERSION platform ID (0 non-Apple, 1 macOS, 2 iOS, 7 iOS-sim).
xa_tgt_macho_plat(Td) ->
    al_nth(5, Td).

%% Return the bitmask of capabilities denied at compile time on this target.
xa_tgt_caps_deny(Td) ->
    al_nth(6, Td).

%% Return the ordered (impl ...) fallback key chain for this target descriptor.
xa_tgt_impl_chain(Td) ->
    al_nth(7, Td).

%% Return true when target descriptor represents any Apple OS (macOS, iOS, or iOS Simulator).
xa_tgt_apple_p(Td) ->
    (al_nth(3, Td) =:= "macho64").

%% Return true when target descriptor represents macOS (aarch64-apple-darwin).
xa_tgt_darwin_p(Td) ->
    (al_nth(2, Td) =:= "darwin").

%% Return true when target descriptor represents iOS device or iOS Simulator.
xa_tgt_ios_p(Td) ->
    ((al_nth(2, Td) =:= "ios") orelse (al_nth(2, Td) =:= "ios-sim")).

%% Return true when target descriptor represents pure GNU/static Linux (x86-64 or AArch64).
xa_tgt_linux_p(Td) ->
    (al_nth(2, Td) =:= "linux").

%% Return true when target descriptor represents Android NDK (aarch64 or x86-64).
xa_tgt_android_p(Td) ->
    (al_nth(2, Td) =:= "android").

%% Return true when target descriptor uses the Linux kernel ABI (Linux or Android).
xa_tgt_linux_kernel_p(Td) ->
    case xa_tgt_linux_p(Td) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_tgt_android_p(Td)
    end.

%% Return true when target descriptor represents Windows x64.
xa_tgt_windows_p(Td) ->
    (al_nth(2, Td) =:= "windows").

%% Return true when target descriptor uses the Windows x64 ABI.
xa_tgt_win64_abi_p(Td) ->
    case al_truthy(xa_tgt_x64_p(Td)) of true -> xa_tgt_windows_p(Td); false -> nil end.

%% Return true when x86-64 target pins r15 as TC instead of gs: (Windows x64 and x86-64 Android).
xa_tgt_tc_r15_p(Td) ->
    case xa_tgt_win64_abi_p(Td) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(xa_tgt_x64_p(Td)) of true -> xa_tgt_android_p(Td); false -> nil end
    end.

%% Return true when target descriptor uses the WebAssembly 32-bit ISA.
xa_tgt_wasm_p(Td) ->
    (al_nth(1, Td) =:= "wasm32").

%% Return true when target descriptor represents WASI Preview 1 (wasm32-wasi).
xa_tgt_wasi_p(Td) ->
    (al_nth(2, Td) =:= "wasi").

%% Return true when target descriptor emits ELF64 relocatable objects.
xa_tgt_elf_p(Td) ->
    (al_nth(3, Td) =:= "elf64").

%% Return true when target descriptor emits PE/COFF x86-64 relocatable objects.
xa_tgt_coff_p(Td) ->
    (al_nth(3, Td) =:= "coff64").

%% Return true when target descriptor uses the x86-64 ISA.
xa_tgt_x64_p(Td) ->
    (al_nth(1, Td) =:= "x86-64").

%% Return true when target descriptor uses the AArch64 ISA.
xa_tgt_a64_p(Td) ->
    (al_nth(1, Td) =:= "aarch64").

%% Validates that a trap reason name belongs to the fixed set of AIR runtime traps.
% -spec xa_air_trap_valid_p(string()) -> boolean().
xa_air_trap_valid_p(Name) ->
    ((Name =:= "type") orelse
        (Name =:= "pair") orelse
        (Name =:= "int") orelse
        (Name =:= "i64") orelse
        (Name =:= "bounds") orelse
        (Name =:= "div0") orelse
        (Name =:= "arity") orelse
        (Name =:= "overflow") orelse
        (Name =:= "cap") orelse
        (Name =:= "stack") orelse
        (Name =:= "fuel") orelse
        (Name =:= "oom") orelse
        (Name =:= "user")).

%% Validates that an atomic memory ordering is one of rlx, acq, rel, acqrel, or sc.
% -spec xa_air_ord_valid_p(any()) -> boolean().
xa_air_ord_valid_p(Name) ->
    ((Name =:= "rlx") orelse
        (Name =:= "acq") orelse
        (Name =:= "rel") orelse
        (Name =:= "acqrel") orelse
        (Name =:= "sc")).

%% Returns (list kind-num tag min-off max-off var-size-p) or nil
xa_air_kind_info_lo(Name) ->
    case (Name =:= "bigint") of
        true -> [48, 6, -6, -1, true];
        false -> case (Name =:= "cell") of
            true -> [40, 5, -5, 3, nil];
            false -> case (Name =:= "closure") of
                true -> [32, 4, -4, -1, true];
                false -> case (Name =:= "f32-vec") of
                    true -> [88, 5, -5, -1, true];
                    false -> case (Name =:= "f64") of
                        true -> [216, 5, -5, 3, nil];
                        false -> case (Name =:= "f64-vec") of
                            true -> [56, 5, -5, -1, true];
                            false -> case (Name =:= "future") of
                                true -> [176, 5, -5, 11, nil];
                                false -> case (Name =:= "hnode") of
                                    true -> [232, 5, -5, -1, true];
                                    false -> case (Name =:= "i32-vec") of
                                        true -> [184, 5, -5, -1, true];
                                        false -> case (Name =:= "i64-vec") of
                                            true -> [136, 5, -5, -1, true];
                                            false -> case (Name =:= "map") of
                                                true -> [168, 5, -5, 11, nil];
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

%% Upper lookup partition (pair..vec) mapping heap header kinds to (kind-num tag min-off max-off var-size-p).
xa_air_kind_info_hi(Name) ->
    case (Name =:= "pair") of
        true -> [8, 1, -1, 15, nil];
        false -> case (Name =:= "pid") of
            true -> [72, 5, -5, 3, nil];
            false -> case (Name =:= "raw-f64-struct") of
                true -> [120, 5, -5, -1, true];
                false -> case (Name =:= "raw-i64-struct") of
                    true -> [152, 5, -5, -1, true];
                    false -> case (Name =:= "slice") of
                        true -> [200, 5, -5, 19, nil];
                        false -> case (Name =:= "strbuf") of
                            true -> [208, 5, -5, -1, true];
                            false -> case (Name =:= "string") of
                                true -> [16, 2, -2, -1, true];
                                false -> case (Name =:= "symbol") of
                                    true -> [24, 3, -3, 21, nil];
                                    false -> case (Name =:= "u8-vec") of
                                        true -> [248, 5, -5, -1, true];
                                        false -> case (Name =:= "vec") of
                                            true -> [104, 5, -5, -1, true];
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

%% Dispatches heap object header kind metadata lookup across the split alphabetical tables.
xa_air_kind_info(Name) ->
    case ((not is_list(Name)) orelse (al_len(Name) =:= 0)) of
        true -> nil;
        false -> case (al_at(Name, 0) < 112) of
            true -> xa_air_kind_info_lo(Name);
            false -> xa_air_kind_info_hi(Name)
        end
    end.

%% Returns (list off scanned-p) or nil
xa_air_tc_slot_info_lo(Name) ->
    case (Name =:= "arena-base") of
        true -> [65488, nil];
        false -> case (Name =:= "arena-depth") of
            true -> [65496, nil];
            false -> case (Name =:= "arena-stack") of
                true -> [63424, nil];
                false -> case (Name =:= "base") of
                    true -> [0, nil];
                    false -> case (Name =:= "caps-mask") of
                        true -> [496, nil];
                        false -> case (Name =:= "catch-records") of
                            true -> [8704, nil];
                            false -> case (Name =:= "catch-top") of
                                true -> [208, nil];
                                false -> case (Name =:= "efw") of
                                    true -> [66560, nil];
                                    false -> case (Name =:= "equal-depth") of
                                        true -> [440, nil];
                                        false -> case (Name =:= "errbuf") of
                                            true -> [65536, nil];
                                            false -> case (Name =:= "extra-argc") of
                                                true -> [200, nil];
                                                false -> case (Name =:= "extra-args") of
                                                    true -> [512, true];
                                                    false -> case (Name =:= "ffi-cleanup-top") of
                                                        true -> [70064, nil];
                                                        false -> case (Name =:= "ffi-depth") of
                                                            true -> [70040, nil];
                                                            false -> case (Name =:= "ffi-host-gs") of
                                                                true -> [70032, nil];
                                                                false -> case (Name =:= "ffi-last-err") of
                                                                    true -> [70048, nil];
                                                                    false -> case (Name =:= "ffi-saved-fp") of
                                                                        true -> [70056, nil];
                                                                        false -> case (Name =:= "ffi-saved-hl") of
                                                                            true -> [70024, nil];
                                                                            false -> case (Name =:= "ffi-saved-hp") of
                                                                                true -> [70016, nil];
                                                                                false -> case (Name =:= "ffi-tramp-prev") of
                                                                                    true -> [70072, nil];
                                                                                    false -> case (Name =:= "fmt-depth") of
                                                                                        true -> [448, nil];
                                                                                        false -> case (Name =:= "gc-bytes-alloc") of
                                                                                            true -> [160, nil];
                                                                                            false -> case (Name =:= "gc-bytes-live") of
                                                                                                true -> [168, nil];
                                                                                                false -> case (Name =:= "gc-major-cnt") of
                                                                                                    true -> [152, nil];
                                                                                                    false -> case (Name =:= "gc-minor-cnt") of
                                                                                                        true -> [144, nil];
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

%% Middle lookup partition (is-major..old-start) mapping TC slot names to (offset scanned-p).
xa_air_tc_slot_info_mid(Name) ->
    case (Name =:= "is-major") of
        true -> [96, nil];
        false -> case (Name =:= "jit-chain") of
            true -> [400, true];
            false -> case (Name =:= "jit-roots") of
                true -> [280, true];
                false -> case (Name =:= "mv-count") of
                    true -> [216, nil];
                    false -> case (Name =:= "mv-marker") of
                        true -> [224, nil];
                        false -> case (Name =:= "mv-roots") of
                            true -> [232, true];
                            false -> case (Name =:= "non-main") of
                                true -> [272, nil];
                                false -> case (Name =:= "nursery-end") of
                                    true -> [24, nil];
                                    false -> case (Name =:= "nursery-size") of
                                        true -> [32, nil];
                                        false -> case (Name =:= "nursery-start") of
                                            true -> [16, nil];
                                            false -> case (Name =:= "old-alt-end") of
                                                true -> [72, nil];
                                                false -> case (Name =:= "old-alt-start") of
                                                    true -> [64, nil];
                                                    false -> case (Name =:= "old-bump") of
                                                        true -> [56, nil];
                                                        false -> case (Name =:= "old-end") of
                                                            true -> [48, nil];
                                                            false -> case (Name =:= "old-start") of
                                                                true -> [40, nil];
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
            end
        end
    end.

%% Upper lookup partition (remset-buf..weak-sym-head) mapping TC slot names to (offset scanned-p).
xa_air_tc_slot_info_hi(Name) ->
    case (Name =:= "remset-buf") of
        true -> [120, nil];
        false -> case (Name =:= "remset-cap") of
            true -> [136, nil];
            false -> case (Name =:= "remset-count") of
                true -> [128, nil];
                false -> case (Name =:= "root-stash") of
                    true -> [65480, true];
                    false -> case (Name =:= "sandbox") of
                        true -> [320, nil];
                        false -> case (Name =:= "sb-stack-limit") of
                            true -> [65472, nil];
                            false -> case (Name =:= "semi-size") of
                                true -> [80, nil];
                                false -> case (Name =:= "stack-limit") of
                                    true -> [504, nil];
                                    false -> case (Name =:= "thread-kind") of
                                        true -> [8, nil];
                                        false -> case (Name =:= "weak-sym-dirty") of
                                            true -> [112, nil];
                                            false -> case (Name =:= "weak-sym-head") of
                                                true -> [104, nil];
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

%% Dispatches thread-context (TC) slot metadata lookup by first character across three partitions.
xa_air_tc_slot_info(Name) ->
    case ((not is_list(Name)) orelse (al_len(Name) =:= 0)) of
        true -> nil;
        false ->
            C0 = al_at(Name, 0),
            case (C0 < 105) of
                true -> xa_air_tc_slot_info_lo(Name);
                false -> case (C0 < 114) of
                    true -> xa_air_tc_slot_info_mid(Name);
                    false -> xa_air_tc_slot_info_hi(Name)
                end
            end
    end.

%% Identifies the small set of TC slots accessible to non-privileged AIR code (extra-args and mv slots).
xa_air_tc_slot_public_p(Slot) ->
    ((Slot =:= "extra-args") orelse
        (Slot =:= "mv-roots") orelse
        (Slot =:= "extra-argc") orelse
        (Slot =:= "mv-count") orelse
        (Slot =:= "mv-marker")).

%% Returns the 64-bit word count of a named TC slot for bounds-checking indexed TC accesses.
xa_air_tc_slot_qwords(Slot) ->
    case (Slot =:= "mv-roots") of
        true -> 4;
        false -> case (Slot =:= "extra-args") of
            true -> 1024;
            false -> case (Slot =:= "jit-roots") of
                true -> 2;
                false -> case (Slot =:= "sandbox") of
                    true -> 10;
                    false -> case (Slot =:= "catch-records") of
                        true -> 6836;
                        false -> case (Slot =:= "arena-stack") of
                            true -> 256;
                            false -> case (Slot =:= "errbuf") of
                                true -> 128;
                                false -> case (Slot =:= "efw") of
                                    true -> 8;
                                    false -> case (not al_null(xa_air_tc_slot_info(Slot))) of
                                        true -> 1;
                                        false -> 0
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Validates an atomic or structured AIR refinement fact (fix, kind, tag, range, len-of, etc.).
xa_air_fact_valid_p(F) ->
    case is_list(F) of
        true -> ((F =:= "fix") orelse
            (F =:= "nonzero") orelse
            (F =:= "immutable") orelse
            (F =:= "unique") orelse
            (F =:= "young") orelse
            (F =:= "noescape"));
        false -> case ((is_list(F) andalso F =/= []) andalso al_truthy(xa_air_proper_list_p(F))) of
            true -> Hd = al_car(F),
            N = xa_list_len(F),
            case ((Hd =:= "kind") andalso (N =:= 2)) of
                true -> (is_list(al_nth(1, F)) andalso (not al_null(xa_air_kind_info(al_nth(1, F)))));
                false -> case ((Hd =:= "tag") andalso (N =:= 2)) of
                    true -> Tg = al_nth(1, F),
                    (is_number(Tg) andalso (Tg >= 0) andalso (Tg =< 7));
                    false -> case ((Hd =:= "range") andalso (N =:= 3)) of
                        true -> Lo = al_nth(1, F),
                        Hi = al_nth(2, F),
                        (is_number(Lo) andalso is_number(Hi) andalso (Lo =< Hi));
                        false -> case ((Hd =:= "len-of") andalso (N =:= 2)) of
                            true -> (is_list(al_nth(1, F)) andalso (al_len(al_nth(1, F)) > 0));
                            false -> nil
                        end
                    end
                end
            end;
            false -> nil
        end
    end.

%% Tests whether a valid AIR fact is dynamically checkable at runtime vs. static ownership metadata.
xa_air_fact_dyn_p(F) ->
    case (not al_truthy(xa_air_fact_valid_p(F))) of
        true -> nil;
        false -> case is_list(F) of
            true -> ((F =:= "fix") orelse (F =:= "nonzero"));
            false -> true
        end
    end.

%% Operation metadata table for AIR-H fixnum arithmetic, bitwise, and comparison ops (h.fx.*).
xa_air_op_info_h_fx(Op) ->
    case (Op =:= "h.fx.add") of
        true -> ["h", "op", 2, 2, 32, 0];
        false -> case (Op =:= "h.fx.sub") of
            true -> ["h", "op", 2, 2, 32, 0];
            false -> case (Op =:= "h.fx.mul") of
                true -> ["h", "op", 2, 2, 32, 0];
                false -> case (Op =:= "h.fx.div") of
                    true -> ["h", "op", 2, 2, 32, 0];
                    false -> case (Op =:= "h.fx.mod") of
                        true -> ["h", "op", 2, 2, 32, 0];
                        false -> case (Op =:= "h.fx.and") of
                            true -> ["h", "op", 2, 2, 32, 0];
                            false -> case (Op =:= "h.fx.or") of
                                true -> ["h", "op", 2, 2, 32, 0];
                                false -> case (Op =:= "h.fx.xor") of
                                    true -> ["h", "op", 2, 2, 32, 0];
                                    false -> case (Op =:= "h.fx.shl") of
                                        true -> ["h", "op", 2, 2, 32, 0];
                                        false -> case (Op =:= "h.fx.shr") of
                                            true -> ["h", "op", 2, 2, 32, 0];
                                            false -> case (Op =:= "h.fx.eq") of
                                                true -> ["h", "op", 2, 2, 32, 0];
                                                false -> case (Op =:= "h.fx.lt") of
                                                    true -> ["h", "op", 2, 2, 32, 0];
                                                    false -> case (Op =:= "h.fx.le") of
                                                        true -> ["h", "op", 2, 2, 32, 0];
                                                        false -> case (Op =:= "h.fx.gt") of
                                                            true -> ["h", "op", 2, 2, 32, 0];
                                                            false -> case (Op =:= "h.fx.ge") of
                                                                true -> ["h", "op", 2, 2, 32, 0];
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
            end
        end
    end.

%% Operation metadata table for AIR-H h.c* ops (constants, checks, pairs, closures, catches, cases).
xa_air_op_info_h_c(Op) ->
    case (Op =:= "h.const") of
        true -> ["h", "op", 1, 1, 0, 0];
        false -> case (Op =:= "h.check") of
            true -> ["h", "op", 2, 2, 32, 0];
            false -> case (Op =:= "h.cons") of
                true -> ["h", "op", 2, 2, 28, 17];
                false -> case (Op =:= "h.car") of
                    true -> ["h", "op", 1, 1, 33, 16];
                    false -> case (Op =:= "h.cdr") of
                        true -> ["h", "op", 1, 1, 33, 16];
                        false -> case (Op =:= "h.clo.new") of
                            true -> ["h", "op", 1, -1, 28, 17];
                            false -> case (Op =:= "h.catch.enter") of
                                true -> ["h", "op", 1, 1, 56, 128];
                                false -> case (Op =:= "h.catch.exit") of
                                    true -> ["h", "op", 0, -1, 24, 273];
                                    false -> case (Op =:= "h.catch-ret") of
                                        true -> ["h", "term", 0, -1, 280, 17];
                                        false -> case (Op =:= "h.case") of
                                            true -> ["h", "op", 2, -1, 32, 0];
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

%% Operation metadata table for AIR-H h.a*..h.m* ops (generic arithmetic, arenas, f64 box, maps, mv-call).
xa_air_op_info_h_am(Op) ->
    case (Op =:= "h.add") of
        true -> ["h", "op", 2, 2, 60, 17];
        false -> case (Op =:= "h.arena.enter") of
            true -> ["h", "op", 0, 0, 48, 32];
            false -> case (Op =:= "h.arena.exit") of
                true -> ["h", "op", 1, -1, 60, 65];
                false -> case (Op =:= "h.div") of
                    true -> ["h", "op", 2, 2, 60, 17];
                    false -> case (Op =:= "h.eq") of
                        true -> ["h", "op", 2, 2, 0, 0];
                        false -> case (Op =:= "h.equal") of
                            true -> ["h", "op", 2, 2, 1, 16];
                            false -> case (Op =:= "h.f64.box") of
                                true -> ["h", "op", 1, 1, 28, 17];
                                false -> case (Op =:= "h.f64.unbox") of
                                    true -> ["h", "op", 1, 1, 32, 0];
                                    false -> case (Op =:= "h.fuel") of
                                        true -> ["h", "op", 0, 1, 32, 16];
                                        false -> case (Op =:= "h.ge") of
                                            true -> ["h", "op", 2, 2, 32, 0];
                                            false -> case (Op =:= "h.gt") of
                                                true -> ["h", "op", 2, 2, 32, 0];
                                                false -> case (Op =:= "h.is") of
                                                    true -> ["h", "op", 2, 2, 0, 0];
                                                    false -> case (Op =:= "h.le") of
                                                        true -> ["h", "op", 2, 2, 32, 0];
                                                        false -> case (Op =:= "h.lt") of
                                                            true -> ["h", "op", 2, 2, 32, 0];
                                                            false -> case (Op =:= "h.mul") of
                                                                true -> ["h", "op", 2, 2, 60, 17];
                                                                false -> case (Op =:= "h.mod") of
                                                                    true -> ["h", "op", 2, 2, 60, 17];
                                                                    false -> case (Op =:= "h.map.get") of
                                                                        true -> ["h", "op", 2, 2, 33, 16];
                                                                        false -> case (Op =:= "h.map.put") of
                                                                            true -> ["h", "op", 3, 3, 60, 17];
                                                                            false -> case (Op =:= "h.map.put.reuse") of
                                                                                true -> ["h", "op", 3, 3, 62, 19];
                                                                                false -> case (Op =:= "h.mv.call") of
                                                                                    true -> ["h", "op", 1, -1, 127, 17];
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
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Operation metadata table for AIR-H h.n*..h.z* ops (predicates, refinement, strings, structs, vectors).
xa_air_op_info_h_nz(Op) ->
    case (Op =:= "h.null?") of
        true -> ["h", "op", 1, 1, 0, 0];
        false -> case (Op =:= "h.num.eq") of
            true -> ["h", "op", 2, 2, 32, 0];
            false -> case (Op =:= "h.ne") of
                true -> ["h", "op", 2, 2, 0, 0];
                false -> case (Op =:= "h.refine") of
                    true -> ["h", "op", 2, 2, 0, 4];
                    false -> case (Op =:= "h.rev.reuse") of
                        true -> ["h", "op", 1, 2, 62, 19];
                        false -> case (Op =:= "h.sub") of
                            true -> ["h", "op", 2, 2, 60, 17];
                            false -> case (Op =:= "h.str.len") of
                                true -> ["h", "op", 1, 1, 32, 0];
                                false -> case (Op =:= "h.str.byte") of
                                    true -> ["h", "op", 2, 2, 32, 0];
                                    false -> case (Op =:= "h.str.cat") of
                                        true -> ["h", "op", 2, -1, 60, 17];
                                        false -> case (Op =:= "h.struct.new") of
                                            true -> ["h", "op", 1, -1, 60, 17];
                                            false -> case (Op =:= "h.struct.get") of
                                                true -> ["h", "op", 2, 3, 32, 0];
                                                false -> case (Op =:= "h.vec.new") of
                                                    true -> ["h", "op", 0, -1, 60, 17];
                                                    false -> case (Op =:= "h.vec.ref") of
                                                        true -> ["h", "op", 2, 2, 33, 16];
                                                        false -> case (Op =:= "h.vec.len") of
                                                            true -> ["h", "op", 1, 1, 32, 0];
                                                            false -> case (Op =:= "h.vec.set") of
                                                                true -> ["h", "op", 3, 3, 60, 17];
                                                                false -> case (Op =:= "h.vec.set.reuse") of
                                                                    true -> ["h", "op", 3, 3, 62, 19];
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
                end
            end
        end
    end.

%% Dispatches AIR-H operation descriptor lookup by prefix character to keep Stage-0 cond chains shallow.
xa_air_op_info_h(Op) ->
    case ((al_len(Op) < 3) orelse (not (al_at(Op, 1) =:= 46))) of
        true -> nil;
        false ->
            C2 = al_at(Op, 2),
            case (C2 =:= 99) of
                true -> xa_air_op_info_h_c(Op);
                false -> case (C2 =:= 102) of
                    true -> case ((al_len(Op) >= 4) andalso (al_at(Op, 3) =:= 120)) of
                        true -> xa_air_op_info_h_fx(Op);
                        false -> xa_air_op_info_h_am(Op)
                    end;
                    false -> case (C2 =< 109) of
                        true -> xa_air_op_info_h_am(Op);
                        false -> xa_air_op_info_h_nz(Op)
                    end
                end
            end
    end.

%% Operation metadata table for AIR-L l.a*..l.e* ops (integer arithmetic, alloc, bitcasts, CAS, casts).
xa_air_op_info_l_ae(Op) ->
    case (Op =:= "l.add") of
        true -> ["l", "op", 2, 2, 0, 0];
        false -> case (Op =:= "l.add.ovf") of
            true -> ["l", "op", 2, 2, 0, 0];
            false -> case (Op =:= "l.add.c") of
                true -> ["l", "op", 2, 2, 0, 0];
                false -> case (Op =:= "l.and") of
                    true -> ["l", "op", 2, 2, 0, 0];
                    false -> case (Op =:= "l.alloc") of
                        true -> ["l", "op", 2, 2, 28, 17];
                        false -> case (Op =:= "l.alloc.fill") of
                            true -> ["l", "op", 3, 3, 28, 17];
                            false -> case (Op =:= "l.addr") of
                                true -> ["l", "op", 1, 1, 0, 0];
                                false -> case (Op =:= "l.alloca") of
                                    true -> ["l", "op", 1, 1, 0, 1024];
                                    false -> case (Op =:= "l.bitcast") of
                                        true -> ["l", "op", 1, 2, 0, 0];
                                        false -> case (Op =:= "l.bswap") of
                                            true -> ["l", "op", 1, 1, 0, 0];
                                            false -> case (Op =:= "l.cas") of
                                                true -> ["l", "op", 5, 5, 131, 24];
                                                false -> case (Op =:= "l.clz") of
                                                    true -> ["l", "op", 1, 1, 0, 0];
                                                    false -> case (Op =:= "l.ctz") of
                                                        true -> ["l", "op", 1, 1, 0, 0];
                                                        false -> case (Op =:= "l.cycles") of
                                                            true -> ["l", "op", 0, 0, 129, 528];
                                                            false -> case (Op =:= "l.clo.self") of
                                                                true -> ["l", "op", 0, 0, 0, 0];
                                                                false -> case (Op =:= "l.cpu.has") of
                                                                    true -> ["l", "op", 1, 1, 0, 0];
                                                                    false -> case (Op =:= "l.cvt.i64.f64") of
                                                                        true -> ["l", "op", 1, 1, 0, 0];
                                                                        false -> case (Op =:= "l.cvt.f64.i64") of
                                                                            true -> ["l", "op", 1, 1, 0, 0];
                                                                            false -> case (Op =:= "l.cvt.f32.f64") of
                                                                                true -> ["l", "op", 1, 1, 0, 0];
                                                                                false -> case (Op =:= "l.cvt.f64.f32") of
                                                                                    true -> ["l", "op", 1, 1, 0, 0];
                                                                                    false -> case (Op =:= "l.eq") of
                                                                                        true -> ["l", "op", 2, 2, 0, 0];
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
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Operation metadata table for AIR-L l.f*..l.l* ops (floats, fences, heap/frame pointers, loads).
xa_air_op_info_l_fl(Op) ->
    case (Op =:= "l.fadd") of
        true -> ["l", "op", 2, 2, 0, 0];
        false -> case (Op =:= "l.fsub") of
            true -> ["l", "op", 2, 2, 0, 0];
            false -> case (Op =:= "l.fmul") of
                true -> ["l", "op", 2, 2, 0, 0];
                false -> case (Op =:= "l.fdiv") of
                    true -> ["l", "op", 2, 2, 0, 0];
                    false -> case (Op =:= "l.fsqrt") of
                        true -> ["l", "op", 1, 1, 0, 0];
                        false -> case (Op =:= "l.fma") of
                            true -> ["l", "op", 3, 3, 0, 0];
                            false -> case (Op =:= "l.fcmp") of
                                true -> ["l", "op", 2, 3, 0, 0];
                                false -> case (Op =:= "l.fence") of
                                    true -> ["l", "op", 0, 1, 128, 24];
                                    false -> case (Op =:= "l.fp.get") of
                                        true -> ["l", "op", 0, 0, 1, 1040];
                                        false -> case (Op =:= "l.fix.word") of
                                            true -> ["l", "op", 1, 1, 0, 0];
                                            false -> case (Op =:= "l.ge") of
                                                true -> ["l", "op", 2, 2, 0, 0];
                                                false -> case (Op =:= "l.gt") of
                                                    true -> ["l", "op", 2, 2, 0, 0];
                                                    false -> case (Op =:= "l.hp.get") of
                                                        true -> ["l", "op", 0, 0, 1, 1040];
                                                        false -> case (Op =:= "l.hp.set") of
                                                            true -> ["l", "op", 1, 1, 16, 1040];
                                                            false -> case (Op =:= "l.hl.get") of
                                                                true -> ["l", "op", 0, 0, 1, 1040];
                                                                false -> case (Op =:= "l.hl.set") of
                                                                    true -> ["l", "op", 1, 1, 16, 1040];
                                                                    false -> case (Op =:= "l.i64.to.ptr") of
                                                                        true -> ["l", "op", 1, 1, 0, 1024];
                                                                        false -> case (Op =:= "l.icache.flush") of
                                                                            true -> ["l", "op", 2, 2, 128, 1024];
                                                                            false -> case (Op =:= "l.le") of
                                                                                true -> ["l", "op", 2, 2, 0, 0];
                                                                                false -> case (Op =:= "l.lt") of
                                                                                    true -> ["l", "op", 2, 2, 0, 0];
                                                                                    false -> case (Op =:= "l.load") of
                                                                                        true -> ["l", "op", 3, 3, 1, 16];
                                                                                        false -> case (Op =:= "l.load.imm") of
                                                                                            true -> ["l", "op", 3, 3, 0, 0];
                                                                                            false -> case (Op =:= "l.load.vol") of
                                                                                                true -> ["l", "op", 3, 3, 129, 528];
                                                                                                false -> case (Op =:= "l.loadx") of
                                                                                                    true -> ["l", "op", 4, 5, 1, 16];
                                                                                                    false -> case (Op =:= "l.load.acq") of
                                                                                                        true -> ["l", "op", 3, 3, 129, 24];
                                                                                                        false -> case (Op =:= "l.load.sc") of
                                                                                                            true -> ["l", "op", 3, 3, 129, 24];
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

%% Operation metadata table for AIR-L l.m*..l.p* ops (memcpy/memset, multiply, bitwise, raw pointer math).
xa_air_op_info_l_mp(Op) ->
    case (Op =:= "l.memcpy") of
        true -> ["l", "op", 3, 3, 3, 16];
        false -> case (Op =:= "l.memset") of
            true -> ["l", "op", 3, 3, 2, 16];
            false -> case (Op =:= "l.mul") of
                true -> ["l", "op", 2, 2, 0, 0];
                false -> case (Op =:= "l.mul.ovf") of
                    true -> ["l", "op", 2, 2, 0, 0];
                    false -> case (Op =:= "l.mulh") of
                        true -> ["l", "op", 2, 2, 0, 0];
                        false -> case (Op =:= "l.ne") of
                            true -> ["l", "op", 2, 2, 0, 0];
                            false -> case (Op =:= "l.neg") of
                                true -> ["l", "op", 1, 1, 0, 0];
                                false -> case (Op =:= "l.not") of
                                    true -> ["l", "op", 1, 1, 0, 0];
                                    false -> case (Op =:= "l.or") of
                                        true -> ["l", "op", 2, 2, 0, 0];
                                        false -> case (Op =:= "l.popcnt") of
                                            true -> ["l", "op", 1, 1, 0, 0];
                                            false -> case (Op =:= "l.ptr.to.i64") of
                                                true -> ["l", "op", 1, 1, 0, 1024];
                                                false -> case (Op =:= "l.ptr.add") of
                                                    true -> ["l", "op", 2, 2, 0, 1024];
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
    end.

%% Operation metadata table for AIR-L l.r*..l.s* ops (shifts, signed div/rem, select, stores, syscalls).
xa_air_op_info_l_rs(Op) ->
    case (Op =:= "l.rotr32") of
        true -> ["l", "op", 2, 2, 0, 0];
        false -> case (Op =:= "l.sar") of
            true -> ["l", "op", 2, 2, 0, 0];
            false -> case (Op =:= "l.sdiv") of
                true -> ["l", "op", 2, 2, 32, 0];
                false -> case (Op =:= "l.select") of
                    true -> ["l", "op", 3, 3, 0, 0];
                    false -> case (Op =:= "l.sext") of
                        true -> ["l", "op", 1, 2, 0, 0];
                        false -> case (Op =:= "l.shl") of
                            true -> ["l", "op", 2, 2, 0, 0];
                            false -> case (Op =:= "l.shr") of
                                true -> ["l", "op", 2, 2, 0, 0];
                                false -> case (Op =:= "l.spin-hint") of
                                    true -> ["l", "op", 0, 0, 128, 24];
                                    false -> case (Op =:= "l.srem") of
                                        true -> ["l", "op", 2, 2, 32, 0];
                                        false -> case (Op =:= "l.store") of
                                            true -> ["l", "op", 4, 4, 2, 16];
                                            false -> case (Op =:= "l.storex") of
                                                true -> ["l", "op", 5, 6, 2, 16];
                                                false -> case (Op =:= "l.store.wb") of
                                                    true -> ["l", "op", 3, 4, 2, 16];
                                                    false -> case (Op =:= "l.store.rel") of
                                                        true -> ["l", "op", 4, 4, 130, 24];
                                                        false -> case (Op =:= "l.store.sc") of
                                                            true -> ["l", "op", 4, 4, 130, 24];
                                                            false -> case (Op =:= "l.sub") of
                                                                true -> ["l", "op", 2, 2, 0, 0];
                                                                false -> case (Op =:= "l.sub.ovf") of
                                                                    true -> ["l", "op", 2, 2, 0, 0];
                                                                    false -> case (Op =:= "l.sub.c") of
                                                                        true -> ["l", "op", 2, 2, 0, 0];
                                                                        false -> case (Op =:= "l.sym.addr") of
                                                                            true -> ["l", "op", 1, 1, 0, 1024];
                                                                            false -> case (Op =:= "l.sys") of
                                                                                true -> ["l", "op", 1, 7, 227, 16];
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
                            end
                        end
                    end
                end
            end
        end
    end.

%% Operation metadata table for AIR-L l.t*..l.z* ops (tagging, TC access, unsigned div/rem, atomics, casts).
xa_air_op_info_l_tz(Op) ->
    case (Op =:= "l.tag") of
        true -> ["l", "op", 2, 2, 0, 0];
        false -> case (Op =:= "l.tc.load") of
            true -> ["l", "op", 1, 3, 1, 16];
            false -> case (Op =:= "l.tc.store") of
                true -> ["l", "op", 2, 4, 2, 16];
                false -> case (Op =:= "l.trunc") of
                    true -> ["l", "op", 1, 2, 0, 0];
                    false -> case (Op =:= "l.udiv") of
                        true -> ["l", "op", 2, 2, 32, 0];
                        false -> case (Op =:= "l.uge") of
                            true -> ["l", "op", 2, 2, 0, 0];
                            false -> case (Op =:= "l.ugt") of
                                true -> ["l", "op", 2, 2, 0, 0];
                                false -> case (Op =:= "l.ule") of
                                    true -> ["l", "op", 2, 2, 0, 0];
                                    false -> case (Op =:= "l.ult") of
                                        true -> ["l", "op", 2, 2, 0, 0];
                                        false -> case (Op =:= "l.umulh") of
                                            true -> ["l", "op", 2, 2, 0, 0];
                                            false -> case (Op =:= "l.urem") of
                                                true -> ["l", "op", 2, 2, 32, 0];
                                                false -> case (Op =:= "l.val.bits") of
                                                    true -> ["l", "op", 1, 1, 0, 0];
                                                    false -> case (Op =:= "l.val.from.i64") of
                                                        true -> ["l", "op", 1, 1, 0, 1024];
                                                        false -> case (Op =:= "l.xadd") of
                                                            true -> ["l", "op", 4, 4, 131, 24];
                                                            false -> case (Op =:= "l.xchg") of
                                                                true -> ["l", "op", 4, 4, 131, 24];
                                                                false -> case (Op =:= "l.xor") of
                                                                    true -> ["l", "op", 2, 2, 0, 0];
                                                                    false -> case (Op =:= "l.zext") of
                                                                        true -> ["l", "op", 1, 2, 0, 0];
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
                    end
                end
            end
        end
    end.

%% Dispatches AIR-L operation descriptor lookup across the five alphabetical sub-tables.
xa_air_op_info_l(Op) ->
    case ((al_len(Op) < 3) orelse (not (al_at(Op, 1) =:= 46))) of
        true -> nil;
        false ->
            C2 = al_at(Op, 2),
            case (C2 =< 101) of
                true -> xa_air_op_info_l_ae(Op);
                false -> case (C2 =< 108) of
                    true -> xa_air_op_info_l_fl(Op);
                    false -> case (C2 =< 112) of
                        true -> xa_air_op_info_l_mp(Op);
                        false -> case (C2 =< 115) of
                            true -> xa_air_op_info_l_rs(Op);
                            false -> xa_air_op_info_l_tz(Op)
                        end
                    end
                end
            end
    end.

%% Operation metadata table for AIR-L SIMD vector ops (v.*). `v.widen` widens the low lanes of a vector to
%% double-width lanes (f32 -> f64 exactly, i32 -> i64 sign-extended); `v.or` is the lane-wise bitwise OR; `v.extract` reads lane k (scalar type) or the k-th narrower sub-vector (vector type);
%% `v.zeroupper` marks the end of a 256-bit region (x86-64 `vzeroupper`, a no-op elsewhere).
xa_air_op_info_v(Op) ->
    case (Op =:= "v.load") of
        true -> ["l", "op", 3, 3, 1, 16];
        false -> case (Op =:= "v.store") of
            true -> ["l", "op", 4, 4, 2, 16];
            false -> case (Op =:= "v.add") of
                true -> ["l", "op", 2, 2, 0, 0];
                false -> case (Op =:= "v.mul") of
                    true -> ["l", "op", 2, 2, 0, 0];
                    false -> case (Op =:= "v.or") of
                        true -> ["l", "op", 2, 2, 0, 0];
                        false -> case (Op =:= "v.fma") of
                            true -> ["l", "op", 3, 3, 0, 0];
                            false -> case (Op =:= "v.broadcast") of
                                true -> ["l", "op", 1, 2, 0, 0];
                                false -> case (Op =:= "v.cmpeq") of
                                    true -> ["l", "op", 2, 2, 0, 0];
                                    false -> case (Op =:= "v.movemask") of
                                        true -> ["l", "op", 1, 2, 0, 0];
                                        false -> case (Op =:= "v.reduce") of
                                            true -> ["l", "op", 1, 3, 0, 0];
                                            false -> case (Op =:= "v.widen") of
                                                true -> ["l", "op", 1, 2, 0, 0];
                                                false -> case (Op =:= "v.extract") of
                                                    true -> ["l", "op", 3, 3, 0, 0];
                                                    false -> case (Op =:= "v.zeroupper") of
                                                        true -> ["l", "op", 0, 0, 128, 0];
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

%% Operation metadata table for direct, unboxed, closure, runtime, and external C call instructions.
xa_air_op_info_call(Op) ->
    case (Op =:= "call") of
        true -> ["both", "op", 1, -1, 127, 17];
        false -> case (Op =:= "call.u") of
            true -> ["both", "op", 1, -1, 127, 17];
            false -> case (Op =:= "call.clo") of
                true -> ["both", "op", 1, -1, 127, 17];
                false -> case (Op =:= "call.rt") of
                    true -> ["both", "op", 1, -1, 127, 17];
                    false -> case (Op =:= "call.ext") of
                        true -> ["l", "op", 2, -1, 127, 1041];
                        false -> case (Op =:= "call.ext.raw") of
                            true -> ["l", "op", 2, -1, 35, 1040];
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Operation metadata table for all AIR block terminators (jump, br, switch, ret, tailcalls, trap, etc.).
xa_air_op_info_term(Op) ->
    case (Op =:= "jump") of
        true -> ["both", "term", 1, -1, 0, 0];
        false -> case (Op =:= "br") of
            true -> ["both", "term", 3, 3, 0, 0];
            false -> case (Op =:= "switch") of
                true -> ["both", "term", 2, -1, 0, 0];
                false -> case (Op =:= "ret") of
                    true -> ["both", "term", 0, -1, 0, 0];
                    false -> case (Op =:= "tailcall") of
                        true -> ["both", "term", 1, -1, 127, 16];
                        false -> case (Op =:= "tailcall.u") of
                            true -> ["both", "term", 1, -1, 127, 16];
                            false -> case (Op =:= "tailcall.clo") of
                                true -> ["both", "term", 1, -1, 127, 16];
                                false -> case (Op =:= "tailcall.rt") of
                                    true -> ["both", "term", 1, -1, 127, 16];
                                    false -> case (Op =:= "h.catch-ret") of
                                        true -> ["h", "term", 0, -1, 280, 17];
                                        false -> case (Op =:= "trap") of
                                            true -> ["both", "term", 1, -1, 288, 16];
                                            false -> case (Op =:= "unreachable") of
                                                true -> ["both", "term", 0, 0, 256, 0];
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

%% Top-level operation table lookup returning (level cat min-args max-args eff-mask flags) for any opcode.
xa_air_op_info(Op) ->
    case ((not is_list(Op)) orelse (al_len(Op) =:= 0)) of
        true -> nil;
        false ->
            C0 = al_at(Op, 0),
            case (C0 =:= 104) of
                true -> xa_air_op_info_h(Op);
                false -> case (C0 =:= 108) of
                    true -> xa_air_op_info_l(Op);
                    false -> case (C0 =:= 118) of
                        true -> xa_air_op_info_v(Op);
                        false -> case (C0 =:= 99) of
                            true -> xa_air_op_info_call(Op);
                            false -> xa_air_op_info_term(Op)
                        end
                    end
                end
            end
    end.

%% Parses an S-expression scalar or (v/vec elem lanes) vector type into canonical AIR representation.
xa_air_parse_type(Form) ->
    case is_atom(Form) of
        true -> S = symbol_to_string(Form),
        case al_truthy(xa_air_type_valid_p(S)) of
            true -> xa_air_ok(S);
            false -> xa_air_err(("air-parse: invalid type " ++ S))
        end;
        false -> case is_list(Form) of
            true -> case al_truthy(xa_air_type_valid_p(Form)) of
                true -> xa_air_ok(Form);
                false -> xa_air_err(("air-parse: invalid type " ++ Form))
            end;
            false -> case ((is_list(Form) andalso Form =/= []) andalso
                al_truthy(xa_air_proper_list_p(Form)) andalso
                (xa_list_len(Form) =:= 3)) of
                true -> Hd = xa_air_ident_str(al_car(Form)),
                El = xa_air_ident_str(al_nth(1, Form)),
                Lanes = al_nth(2, Form),
                case (((Hd =:= "v") orelse (Hd =:= "vec")) andalso is_list(El)) of
                    true ->
                        Vty = [vec, El, Lanes],
                        case al_truthy(xa_air_type_valid_p(Vty)) of
                            true -> xa_air_ok(Vty);
                            false -> xa_air_err("air-parse: invalid vector type")
                        end;
                    false -> xa_air_err("air-parse: invalid type form")
                end;
                false -> xa_air_err("air-parse: invalid type form")
            end
        end
    end.

%% Parses an S-expression refinement fact (fix, kind, tag, range, len-of, etc.) with domain validation.
xa_air_parse_fact(Form) ->
    case is_atom(Form) of
        true -> S = symbol_to_string(Form),
        case al_truthy(xa_air_fact_valid_p(S)) of
            true -> xa_air_ok(S);
            false -> xa_air_err(("air-parse: invalid fact " ++ S))
        end;
        false -> case is_list(Form) of
            true -> case al_truthy(xa_air_fact_valid_p(Form)) of
                true -> xa_air_ok(Form);
                false -> xa_air_err(("air-parse: invalid fact " ++ Form))
            end;
            false -> case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form))) of
                true -> Hd = xa_air_ident_str(al_car(Form)),
                N = xa_list_len(Form),
                case ((Hd =:= "kind") andalso (N =:= 2)) of
                    true -> K = xa_air_ident_str(al_nth(1, Form)),
                    case (is_list(K) andalso (not al_null(xa_air_kind_info(K)))) of
                        true -> xa_air_ok(["kind", K]);
                        false -> xa_air_err("air-parse: invalid kind in fact")
                    end;
                    false -> case ((Hd =:= "tag") andalso (N =:= 2)) of
                        true -> Tg = al_nth(1, Form),
                        case (is_number(Tg) andalso (Tg >= 0) andalso (Tg =< 7)) of
                            true -> xa_air_ok(["tag", Tg]);
                            false -> xa_air_err("air-parse: invalid tag in fact")
                        end;
                        false -> case ((Hd =:= "range") andalso (N =:= 3)) of
                            true -> Lo = al_nth(1, Form),
                            Hi = al_nth(2, Form),
                            case (is_number(Lo) andalso is_number(Hi) andalso (Lo =< Hi)) of
                                true -> xa_air_ok(["range", Lo, Hi]);
                                false -> xa_air_err("air-parse: invalid range in fact")
                            end;
                            false -> case ((Hd =:= "len-of") andalso (N =:= 2)) of
                                true -> Vn = xa_air_val_ident_str(al_nth(1, Form)),
                                case is_list(Vn) of
                                    true -> xa_air_ok(["len-of", Vn]);
                                    false -> xa_air_err("air-parse: invalid len-of in fact")
                                end;
                                false -> xa_air_err("air-parse: invalid fact form")
                            end
                        end
                    end
                end;
                false -> xa_air_err("air-parse: invalid fact form")
            end
        end
    end.

%% Tail-recursively parses a list of refinement facts, short-circuiting on the first error.
xa_air_parse_facts_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Fr = xa_air_parse_fact(al_car(Xs)),
            case al_truthy(xa_air_err_p(Fr)) of
                true -> Fr;
                false -> xa_air_parse_facts_loop(al_cdr(Xs), al_cons(al_cdr(Fr), Acc))
            end
    end.

%% Parses a function or block parameter (bare name defaulting to val, or typed with optional facts).
xa_air_parse_param(Form) ->
    case is_atom(Form) of
        true -> Nm = xa_air_val_ident_str(Form),
        case (Nm =:= nil orelse Nm =:= []) of
            true -> xa_air_err("air-parse: invalid param name");
            false -> xa_air_ok([Nm, "val", nil])
        end;
        false -> case ((is_list(Form) andalso Form =/= []) andalso
            al_truthy(xa_air_proper_list_p(Form)) andalso
            (xa_list_len(Form) >= 2)) of
            true -> Nm_1 = xa_air_val_ident_str(al_car(Form)),
            case (Nm_1 =:= nil orelse Nm_1 =:= []) of
                true -> xa_air_err("air-parse: param name must be non-empty symbol or string (not t)");
                false ->
                    Tr = xa_air_parse_type(al_nth(1, Form)),
                    case al_truthy(xa_air_err_p(Tr)) of
                        true -> Tr;
                        false ->
                            Rest = al_cdr(al_cdr(Form)),
                            case (Rest =:= nil orelse Rest =:= []) of
                                true -> xa_air_ok([Nm_1, al_cdr(Tr), nil]);
                                false -> case al_null(al_cdr(Rest)) of
                                    true -> F1 = al_car(Rest),
                                    case (F1 =:= nil orelse F1 =:= []) of
                                        true -> xa_air_ok([Nm_1, al_cdr(Tr), nil]);
                                        false ->
                                            Sfr = xa_air_parse_fact(F1),
                                            case (not al_truthy(xa_air_err_p(Sfr))) of
                                                true -> xa_air_ok([Nm_1, al_cdr(Tr), [al_cdr(Sfr)]]);
                                                false -> case ((is_list(F1) andalso F1 =/= []) andalso al_truthy(xa_air_proper_list_p(F1))) of
                                                    true -> Lfr = xa_air_parse_facts_loop(F1, nil),
                                                    case al_truthy(xa_air_err_p(Lfr)) of
                                                        true -> Lfr;
                                                        false -> xa_air_ok([Nm_1, al_cdr(Tr), al_cdr(Lfr)])
                                                    end;
                                                    false -> Sfr
                                                end
                                            end
                                    end;
                                    false -> Fr = xa_air_parse_facts_loop(Rest, nil),
                                    case al_truthy(xa_air_err_p(Fr)) of
                                        true -> Fr;
                                        false -> xa_air_ok([Nm_1, al_cdr(Tr), al_cdr(Fr)])
                                    end
                                end
                            end
                    end
            end;
            false -> xa_air_err("air-parse: malformed parameter")
        end
    end.

%% Tail-recursively parses a parameter list into canonical (name type facts) entries.
xa_air_parse_params_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Pr = xa_air_parse_param(al_car(Xs)),
            case al_truthy(xa_air_err_p(Pr)) of
                true -> Pr;
                false -> xa_air_parse_params_loop(al_cdr(Xs), al_cons(al_cdr(Pr), Acc))
            end
    end.

%% Rejects duplicate SSA value names within a parameter list using a balanced string map.
xa_air_check_dup_params_loop(Ps, Seen) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> xa_air_ok(true);
        false ->
            Nm = al_nth(0, al_car(Ps)),
            case al_truthy(xa_sb_has_p(Nm, Seen)) of
                true -> xa_air_err(("air-parse: duplicate SSA value " ++ Nm));
                false -> xa_air_check_dup_params_loop(al_cdr(Ps), xa_sb_put(Nm, true, Seen))
            end
    end.

%% Tail-recursively parses a function's return type signature list.
xa_air_parse_rets_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Tr = xa_air_parse_type(al_car(Xs)),
            case al_truthy(xa_air_err_p(Tr)) of
                true -> Tr;
                false -> xa_air_parse_rets_loop(al_cdr(Xs), al_cons(al_cdr(Tr), Acc))
            end
    end.

%% Folds a list of effect names or integer masks into a validated 9-bit effect bitmask.
xa_air_parse_effs_loop(Xs, Mask) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(Mask);
        false ->
            X = al_car(Xs),
            case is_number(X) of
                true ->
                    case ((X >= 0) andalso (X =< 511)) of
                        true -> xa_air_parse_effs_loop(al_cdr(Xs), (Mask bor X));
                        false -> xa_air_err("air-parse: effect mask out of range 0..511")
                    end;
                false ->
                    S = xa_air_ident_str(X),
                    case (S =:= nil orelse S =:= []) of
                        true -> xa_air_err("air-parse: invalid effect entry");
                        false ->
                            B = xa_air_eff_bit(S),
                            case (B =:= 0) of
                                true -> xa_air_err(("air-parse: unknown effect " ++ S));
                                false -> xa_air_parse_effs_loop(al_cdr(Xs), (Mask bor B))
                            end
                    end
            end
    end.

%% Folds a list of capability names or integer masks into a validated 10-bit capability bitmask (0..1023).
xa_air_parse_caps_loop(Xs, Mask) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(Mask);
        false ->
            X = al_car(Xs),
            case is_number(X) of
                true ->
                    case ((X >= 0) andalso (X =< 1023)) of
                        true -> xa_air_parse_caps_loop(al_cdr(Xs), (Mask bor X));
                        false -> xa_air_err("air-parse: cap mask out of range 0..1023")
                    end;
                false ->
                    S = xa_air_ident_str(X),
                    case (S =:= nil orelse S =:= []) of
                        true -> xa_air_err("air-parse: invalid cap entry");
                        false ->
                            B = xa_air_cap_bit(S),
                            case (B =:= 0) of
                                true -> xa_air_err(("air-parse: unknown cap " ++ S));
                                false -> xa_air_parse_caps_loop(al_cdr(Xs), (Mask bor B))
                            end
                    end
            end
    end.

%% Canonicalizes textual special floating-point literals (inf, +inf, -inf, nan).
xa_air_special_float_str(S) ->
    Low = string:lowercase(S),
    case ((Low =:= "inf") orelse (Low =:= "+inf")) of
        true -> "inf";
        false -> case (Low =:= "-inf") of
            true -> "-inf";
            false -> case (Low =:= "nan") of
                true -> "nan";
                false -> nil
            end
        end
    end.

%% Parses an (f ...) float immediate payload, accepting numbers, hex bit patterns, and special floats.
xa_air_parse_operand_f(V) ->
    case is_float(V) of
        true -> xa_air_ok(['imm-f', al_str(V)]);
        false -> case is_number(V) of
            true -> xa_air_ok(['imm-f', al_str(al_f64(V))]);
            false -> case is_atom(V) of
                true -> S = symbol_to_string(V),
                case al_truthy(xa_air_hex_imm_p(S)) of
                    true -> xa_air_ok(['imm-f', S]);
                    false ->
                        Sp = xa_air_special_float_str(S),
                        case is_list(Sp) of
                            true -> xa_air_ok(['imm-f', Sp]);
                            false -> xa_air_err(("air-parse: invalid (f ...) float literal " ++ S))
                        end
                end;
                false -> case is_list(V) of
                    true -> case al_truthy(xa_air_hex_imm_p(V)) of
                        true -> xa_air_ok(['imm-f', V]);
                        false -> case al_truthy(xa_std_fl_lit_p(V)) of
                            true -> xa_air_ok(['imm-f', al_str(al_f64(V))]);
                            false -> Sp_1 = xa_air_special_float_str(V),
                            case is_list(Sp_1) of
                                true -> xa_air_ok(['imm-f', Sp_1]);
                                false -> xa_air_err(("air-parse: invalid (f ...) float literal " ++ V))
                            end
                        end
                    end;
                    false -> xa_air_err("air-parse: invalid (f ...) operand")
                end
            end
        end
    end.

%% Parses a non-block-ref AIR operand (literals, SSA vars, and tagged immediate forms).
xa_air_parse_simple_operand(Form) ->
    case (Form =:= nil orelse Form =:= []) of
        true -> xa_air_ok(['imm-nil']);
        false -> case (Form =:= true) of
            true -> xa_air_ok(['imm-t']);
            false -> case is_atom(Form) of
                true -> S = symbol_to_string(Form),
                case (al_len(S) > 0) of
                    true -> xa_air_ok([var, S]);
                    false -> xa_air_err("air-parse: empty var name")
                end;
                false -> case is_number(Form) of
                    true -> xa_air_ok(['imm-i', Form]);
                    false -> case is_float(Form) of
                        true -> xa_air_ok(['imm-f', al_str(Form)]);
                        false -> case is_list(Form) of
                            true -> xa_air_ok(['imm-str', Form]);
                            false -> case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form))) of
                                true -> Hd = xa_air_ident_str(al_car(Form)),
                                N = xa_list_len(Form),
                                case ((Hd =:= "i") andalso (N =:= 2) andalso is_number(al_nth(1, Form))) of
                                    true -> xa_air_ok(['imm-i', al_nth(1, Form)]);
                                    false -> case ((Hd =:= "f") andalso (N =:= 2)) of
                                        true -> xa_air_parse_operand_f(al_nth(1, Form));
                                        false -> case ((Hd =:= "sym") andalso (N =:= 2)) of
                                            true -> V = al_nth(1, Form),
                                            case is_atom(V) of
                                                true -> xa_air_ok(['imm-sym', symbol_to_string(V)]);
                                                false -> case is_list(V) of
                                                    true -> xa_air_ok(['imm-sym', string:lowercase(V)]);
                                                    false -> xa_air_err("air-parse: invalid (sym ...) operand")
                                                end
                                            end;
                                            false -> case ((Hd =:= "str") andalso (N =:= 2) andalso is_list(al_nth(1, Form))) of
                                                true -> xa_air_ok(['imm-str', al_nth(1, Form)]);
                                                false -> case ((Hd =:= "data") andalso (N =:= 2)) of
                                                    true -> Lbl = xa_air_ident_str(al_nth(1, Form)),
                                                    case (Lbl =:= nil orelse Lbl =:= []) of
                                                        true -> xa_air_err("air-parse: invalid (data ...) operand");
                                                        false -> xa_air_ok(['imm-data', Lbl])
                                                    end;
                                                    false -> case ((Hd =:= "type") andalso (N =:= 2)) of
                                                        true -> Tr = xa_air_parse_type(al_nth(1, Form)),
                                                        case al_truthy(xa_air_err_p(Tr)) of
                                                            true -> Tr;
                                                            false -> xa_air_ok(['imm-type', al_cdr(Tr)])
                                                        end;
                                                        false -> case ((Hd =:= "kind") andalso (N =:= 2)) of
                                                            true -> K = xa_air_ident_str(al_nth(1, Form)),
                                                            case al_truthy(xa_air_guard_kind_p(K)) of
                                                                true -> xa_air_ok(['imm-kind', K]);
                                                                false -> xa_air_err("air-parse: unknown kind in (kind ...)")
                                                            end;
                                                            false -> case ((Hd =:= "fact") andalso (N =:= 2)) of
                                                                true -> Fr = xa_air_parse_fact(al_nth(1, Form)),
                                                                case al_truthy(xa_air_err_p(Fr)) of
                                                                    true -> Fr;
                                                                    false -> xa_air_ok(['imm-fact', al_cdr(Fr)])
                                                                end;
                                                                false -> case (Hd =:= "blk") of
                                                                    true -> xa_air_err("air-parse: nested (blk ...) not allowed inside block-ref args");
                                                                    false -> case ((Hd =:= "v") orelse (Hd =:= "vec")) of
                                                                        true -> Tr_1 = xa_air_parse_type(Form),
                                                                        case al_truthy(xa_air_err_p(Tr_1)) of
                                                                            true -> Tr_1;
                                                                            false -> xa_air_ok(['imm-type', al_cdr(Tr_1)])
                                                                        end;
                                                                        false -> xa_air_err("air-parse: malformed operand form")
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
                                false -> xa_air_err("air-parse: malformed operand")
                            end
                        end
                    end
                end
            end
        end
    end.

%% Tail-recursively parses the argument operands passed to a block target reference.
xa_air_parse_blk_ref_args(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Or1 = xa_air_parse_simple_operand(al_car(Xs)),
            case al_truthy(xa_air_err_p(Or1)) of
                true -> Or1;
                false -> xa_air_parse_blk_ref_args(al_cdr(Xs), al_cons(al_cdr(Or1), Acc))
            end
    end.

%% Parses a block jump target as either a bare label or (label arg...) carrying block arguments.
xa_air_parse_blk_ref(Form) ->
    case (is_atom(Form) orelse is_list(Form)) of
        true -> Bn = xa_air_ident_str(Form),
        case (Bn =:= nil orelse Bn =:= []) of
            true -> xa_air_err("air-parse: block ref name must be non-empty symbol or string");
            false -> xa_air_ok(['blk-ref', Bn, nil])
        end;
        false -> case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form))) of
            true -> Bn_1 = xa_air_ident_str(al_car(Form)),
            case (Bn_1 =:= nil orelse Bn_1 =:= []) of
                true -> xa_air_err("air-parse: block ref name must be non-empty symbol or string");
                false ->
                    Ar = xa_air_parse_blk_ref_args(al_cdr(Form), nil),
                    case al_truthy(xa_air_err_p(Ar)) of
                        true -> Ar;
                        false -> xa_air_ok(['blk-ref', Bn_1, al_cdr(Ar)])
                    end
            end;
            false -> xa_air_err("air-parse: malformed block ref")
        end
    end.

%% Parses any instruction operand, routing (blk ...) forms to block-ref parsing and others to simple operands.
xa_air_parse_operand(Form) ->
    case ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) >= 2) andalso
        (xa_air_ident_str(al_car(Form)) =:= "blk")) of
        true -> xa_air_parse_blk_ref(al_cdr(Form));
        false -> xa_air_parse_simple_operand(Form)
    end.

%% Tests whether an S-expression is a trailing metadata clause (facts, src, ord, reuse, cap, eff, attr).
xa_air_clause_head_p(X) ->
    case ((is_list(X) andalso X =/= []) andalso al_truthy(xa_air_proper_list_p(X))) of
        true ->
            Hd = xa_air_ident_str(al_car(X)),
            ((Hd =:= "facts") orelse
                (Hd =:= "src") orelse
                (Hd =:= "ord") orelse
                (Hd =:= "reuse") orelse
                (Hd =:= "cap") orelse
                (Hd =:= "eff") orelse
                (Hd =:= "attr"));
        false -> nil
    end.

%% Rejects (attr k v) keys that have dedicated first-class clause syntax.
xa_air_reserved_attr_key_p(K) ->
    ((K =:= "ord") orelse
        (K =:= "reuse") orelse
        (K =:= "cap") orelse
        (K =:= "eff") orelse
        (K =:= "facts") orelse
        (K =:= "src")).

%% Checks whether an attribute alist already contains a key to detect duplicate clauses.
xa_air_attr_has_key_p(Attrs, K) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Attrs)) =:= K) of
            true -> true;
            false -> xa_air_attr_has_key_p(al_cdr(Attrs), K)
        end
    end.

%% Strips trailing metadata clauses off a reversed raw argument list, separating operands from clauses.
xa_air_split_tail_clauses_loop(RevXs, Clauses) ->
    case ((is_list(RevXs) andalso RevXs =/= []) andalso al_truthy(xa_air_clause_head_p(al_car(RevXs)))) of
        true -> xa_air_split_tail_clauses_loop(al_cdr(RevXs), al_cons(al_car(RevXs), Clauses));
        false -> al_cons(lists:reverse(RevXs), Clauses)
    end.

%% Parses trailing instruction/terminator clauses into (facts src attrs), enforcing uniqueness and domains.
xa_air_parse_clauses_loop(Xs, Facts, Src, Attrs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok([Facts, Src, lists:reverse(Attrs)]);
        false ->
            Cl = al_car(Xs),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl)))) of
                true -> xa_air_err("air-parse: malformed trailing clause");
                false ->
                    Hd = xa_air_ident_str(al_car(Cl)),
                    N = xa_list_len(Cl),
                    case (Hd =:= "facts") of
                        true -> Fr = xa_air_parse_facts_loop(al_cdr(Cl), nil),
                        case al_truthy(xa_air_err_p(Fr)) of
                            true -> Fr;
                            false -> xa_air_parse_clauses_loop(al_cdr(Xs), xa_append_fast(Facts, al_cdr(Fr)), Src, Attrs)
                        end;
                        false -> case ((Hd =:= "src") andalso (N =:= 2)) of
                            true -> V = al_nth(1, Cl),
                            case ((V =:= nil orelse V =:= []) orelse
                                (is_number(V) andalso (V >= 0) andalso (V =< 2305843009213693951))) of
                                true -> xa_air_parse_clauses_loop(al_cdr(Xs), Facts, V, Attrs);
                                false -> xa_air_err("air-parse: (src ...) expects non-negative fixnum or nil")
                            end;
                            false -> case ((Hd =:= "ord") andalso (N =:= 2)) of
                                true -> O = xa_air_ident_str(al_nth(1, Cl)),
                                case ((not is_list(O)) orelse (not al_truthy(xa_air_ord_valid_p(O)))) of
                                    true -> xa_air_err("air-parse: invalid (ord ...) clause");
                                    false -> case al_truthy(xa_air_attr_has_key_p(Attrs, "ord")) of
                                        true -> xa_air_err("air-parse: duplicate (ord ...) clause");
                                        false -> xa_air_parse_clauses_loop(al_cdr(Xs), Facts, Src, al_cons(["ord", O], Attrs))
                                    end
                                end;
                                false -> case ((Hd =:= "reuse") andalso (N =< 2)) of
                                    true -> Rv = case (N =:= 2) of
                                        true -> al_nth(1, Cl);
                                        false -> true
                                    end,
                                    case ((not (Rv =:= nil orelse Rv =:= [])) andalso (not (Rv =:= true))) of
                                        true -> xa_air_err("air-parse: (reuse ...) expects boolean or no args");
                                        false -> case al_truthy(xa_air_attr_has_key_p(Attrs, "reuse")) of
                                            true -> xa_air_err("air-parse: duplicate (reuse ...) clause");
                                            false -> xa_air_parse_clauses_loop(
                                                al_cdr(Xs),
                                                Facts,
                                                Src,
                                                al_cons([
                                                    "reuse",
                                                    case (Rv =:= nil orelse Rv =:= []) of
                                                        true -> nil;
                                                        false -> true
                                                    end
                                                ], Attrs)
                                            )
                                        end
                                    end;
                                    false -> case ((Hd =:= "cap") andalso (N =:= 2)) of
                                        true -> Cp = xa_air_ident_str(al_nth(1, Cl)),
                                        case ((not is_list(Cp)) orelse (xa_air_cap_bit(Cp) =:= 0)) of
                                            true -> xa_air_err(
                                                ("air-parse: invalid (cap ...) clause " ++ case is_list(Cp) of
                                                    true -> Cp;
                                                    false -> ""
                                                end)
                                            );
                                            false -> case al_truthy(xa_air_attr_has_key_p(Attrs, "cap")) of
                                                true -> xa_air_err("air-parse: duplicate (cap ...) clause");
                                                false -> xa_air_parse_clauses_loop(al_cdr(Xs), Facts, Src, al_cons(["cap", Cp], Attrs))
                                            end
                                        end;
                                        false -> case ((Hd =:= "eff") andalso (N >= 2)) of
                                            true -> case al_truthy(xa_air_attr_has_key_p(Attrs, "eff")) of
                                                true -> xa_air_err("air-parse: duplicate (eff ...) clause");
                                                false ->
                                                    Er = xa_air_parse_effs_loop(al_cdr(Cl), 0),
                                                    case al_truthy(xa_air_err_p(Er)) of
                                                        true -> Er;
                                                        false -> xa_air_parse_clauses_loop(al_cdr(Xs), Facts, Src, al_cons(["eff", al_cdr(Er)], Attrs))
                                                    end
                                            end;
                                            false -> case ((Hd =:= "attr") andalso (N =:= 3)) of
                                                true -> Ak = xa_air_ident_str(al_nth(1, Cl)),
                                                case (not is_list(Ak)) of
                                                    true -> xa_air_err("air-parse: invalid (attr ...) key");
                                                    false -> case al_truthy(xa_air_reserved_attr_key_p(Ak)) of
                                                        true -> xa_air_err(("air-parse: reserved attr key " ++ Ak));
                                                        false -> xa_air_parse_clauses_loop(al_cdr(Xs), Facts, Src, al_cons([Ak, al_nth(2, Cl)], Attrs))
                                                    end
                                                end;
                                                false -> xa_air_err(
                                                    ("air-parse: invalid or unknown clause " ++ case is_list(Hd) of
                                                        true -> Hd;
                                                        false -> ""
                                                    end)
                                                )
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Tail-recursively parses a homogeneous list of general AIR operands.
xa_air_parse_op_list_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Or1 = xa_air_parse_operand(al_car(Xs)),
            case al_truthy(xa_air_err_p(Or1)) of
                true -> Or1;
                false -> xa_air_parse_op_list_loop(al_cdr(Xs), al_cons(al_cdr(Or1), Acc))
            end
    end.

%% Identifies memory and atomic ops whose first argument is a type token rather than a regular operand.
xa_air_op_takes_type0_p(Op) ->
    ((Op =:= "l.load") orelse
        (Op =:= "l.load.imm") orelse
        (Op =:= "l.load.vol") orelse
        (Op =:= "l.store") orelse
        (Op =:= "l.loadx") orelse
        (Op =:= "l.storex") orelse
        (Op =:= "l.load.acq") orelse
        (Op =:= "l.load.sc") orelse
        (Op =:= "l.store.rel") orelse
        (Op =:= "l.store.sc") orelse
        (Op =:= "l.cas") orelse
        (Op =:= "l.xchg") orelse
        (Op =:= "l.xadd") orelse
        (Op =:= "v.load") orelse
        (Op =:= "v.store")).

%% Identifies call, trap, syscall, and symbol ops whose first argument is a bare symbol name.
xa_air_op_takes_sym0_p(Op) ->
    ((Op =:= "call") orelse
        (Op =:= "call.u") orelse
        (Op =:= "call.rt") orelse
        (Op =:= "call.ext") orelse
        (Op =:= "call.ext.raw") orelse
        (Op =:= "tailcall") orelse
        (Op =:= "tailcall.u") orelse
        (Op =:= "tailcall.rt") orelse
        (Op =:= "h.clo.new") orelse
        (Op =:= "l.cpu.has") orelse
        (Op =:= "l.sys") orelse
        (Op =:= "l.sym.addr") orelse
        (Op =:= "trap")).

%% Identifies guard ops (h.is, h.check) whose first argument is a runtime kind tag.
xa_air_op_takes_kind0_p(Op) ->
    ((Op =:= "h.is") orelse (Op =:= "h.check")).

%% Tests whether a raw argument parses as an explicit (type ...) form or a bare AIR type name.
xa_air_type_form_p(X) ->
    case case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xa_air_proper_list_p(X)) of
                true ->
                    (xa_air_ident_str(al_car(X)) =:= "type");
                false -> nil
            end;
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_truthy(xa_air_err_p(xa_air_parse_type(X))))
    end.

%% Parses a leading type argument, accepting either bare type syntax or explicit (type ...).
xa_air_parse_type_arg0(A0) ->
    case ((is_list(A0) andalso A0 =/= []) andalso
        al_truthy(xa_air_proper_list_p(A0)) andalso
        (xa_air_ident_str(al_car(A0)) =:= "type")) of
        true -> xa_air_parse_simple_operand(A0);
        false ->
            Tr = xa_air_parse_type(A0),
            case al_truthy(xa_air_err_p(Tr)) of
                true -> Tr;
                false -> xa_air_ok(['imm-type', al_cdr(Tr)])
            end
    end.

%% Parses a leading symbol argument, promoting bare symbols or strings to (imm-sym ...) immediates.
xa_air_parse_sym_arg0(A0) ->
    case (is_atom(A0) andalso (not (A0 =:= true))) of
        true -> S = symbol_to_string(A0),
        case (al_len(S) > 0) of
            true -> xa_air_ok(['imm-sym', S]);
            false -> xa_air_err("air-parse: empty symbol arg")
        end;
        false -> case is_list(A0) of
            true -> case (al_len(A0) > 0) of
                true -> xa_air_ok(['imm-sym', A0]);
                false -> xa_air_err("air-parse: empty string arg")
            end;
            false -> xa_air_parse_operand(A0)
        end
    end.

%% Checks whether a string is a valid runtime guard kind (header kinds plus fix, nil, number, and list).
xa_air_guard_kind_p(K) ->
    (is_list(K) andalso
        (not (K =:= "t")) andalso
        ((K =:= "fix") orelse
            (K =:= "nil") orelse
            (K =:= "number") orelse
            (K =:= "list") orelse
            (not al_null(xa_air_kind_info(K))))).

%% Parses a leading kind argument for h.is/h.check, accepting bare names or (kind ...).
xa_air_parse_kind_arg0(A0) ->
    case ((is_list(A0) andalso A0 =/= []) andalso
        al_truthy(xa_air_proper_list_p(A0)) andalso
        (xa_air_ident_str(al_car(A0)) =:= "kind")) of
        true -> xa_air_parse_simple_operand(A0);
        false ->
            K = xa_air_ident_str(A0),
            case al_truthy(xa_air_guard_kind_p(K)) of
                true -> xa_air_ok(['imm-kind', K]);
                false ->
                    xa_air_err(
                        ("air-parse: unknown kind " ++ case is_list(K) of
                            true -> K;
                            false -> ""
                        end)
                    )
            end
    end.

%% Parses the refinement fact argument of h.refine, accepting bare fact syntax or (fact ...).
xa_air_parse_fact_arg(A1) ->
    case ((is_list(A1) andalso A1 =/= []) andalso
        al_truthy(xa_air_proper_list_p(A1)) andalso
        (xa_air_ident_str(al_car(A1)) =:= "fact")) of
        true -> xa_air_parse_simple_operand(A1);
        false ->
            Fr = xa_air_parse_fact(A1),
            case al_truthy(xa_air_err_p(Fr)) of
                true -> Fr;
                false -> xa_air_ok(['imm-fact', al_cdr(Fr)])
            end
    end.

%% Parses a switch or h.case arm key (integer, symbol, string, (i ...), or (sym ...)).
xa_air_parse_sw_key(K) ->
    case is_number(K) of
        true -> xa_air_ok(K);
        false -> case is_atom(K) of
            true -> S = symbol_to_string(K),
            case (al_len(S) > 0) of
                true -> xa_air_ok(S);
                false -> xa_air_err("air-parse: empty switch key")
            end;
            false -> case is_list(K) of
                true -> case (al_len(K) > 0) of
                    true -> xa_air_ok(K);
                    false -> xa_air_err("air-parse: empty switch key")
                end;
                false -> case ((is_list(K) andalso K =/= []) andalso
                    al_truthy(xa_air_proper_list_p(K)) andalso
                    (xa_air_ident_str(al_car(K)) =:= "sym") andalso
                    (xa_list_len(K) =:= 2)) of
                    true -> S_1 = xa_air_ident_str(al_nth(1, K)),
                    case is_list(S_1) of
                        true -> xa_air_ok(S_1);
                        false -> xa_air_err("air-parse: invalid switch key")
                    end;
                    false -> case ((is_list(K) andalso K =/= []) andalso
                        al_truthy(xa_air_proper_list_p(K)) andalso
                        (xa_air_ident_str(al_car(K)) =:= "i") andalso
                        (xa_list_len(K) =:= 2) andalso
                        is_number(al_nth(1, K))) of
                        true -> xa_air_ok(al_nth(1, K));
                        false -> xa_air_err("air-parse: invalid switch key")
                    end
                end
            end
        end
    end.

%% Parses a single (key target) branch arm into a (sw-arm key blk-ref) record.
xa_air_parse_sw_arm(Arm) ->
    case (not ((is_list(Arm) andalso Arm =/= []) andalso
        al_truthy(xa_air_proper_list_p(Arm)) andalso
        (xa_list_len(Arm) =:= 2))) of
        true -> xa_air_err("air-parse: malformed switch arm");
        false ->
            Kr = xa_air_parse_sw_key(al_car(Arm)),
            case al_truthy(xa_air_err_p(Kr)) of
                true -> Kr;
                false ->
                    Br1 = xa_air_parse_blk_ref(al_nth(1, Arm)),
                    case al_truthy(xa_air_err_p(Br1)) of
                        true -> Br1;
                        false -> xa_air_ok(['sw-arm', al_cdr(Kr), al_cdr(Br1)])
                    end
            end
    end.

%% Tail-recursively parses a list of switch arms into sw-arm records.
xa_air_parse_sw_arms_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Ar = xa_air_parse_sw_arm(al_car(Xs)),
            case al_truthy(xa_air_err_p(Ar)) of
                true -> Ar;
                false -> xa_air_parse_sw_arms_loop(al_cdr(Xs), al_cons(al_cdr(Ar), Acc))
            end
    end.

%% Checks whether an element has the 2-item proper-list shape of a grouped switch arm.
xa_air_grouped_sw_arm_elem_p(A) ->
    case (is_list(A) andalso A =/= []) of
        true ->
            case al_truthy(xa_air_proper_list_p(A)) of true -> (xa_list_len(A) =:= 2); false -> nil end;
        false -> nil
    end.

%% Verifies that every entry in a candidate grouped switch-arm list has valid 2-item arm shape.
xa_air_all_sw_arms_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_grouped_sw_arm_elem_p(al_car(Xs))) of
            true -> xa_air_all_sw_arms_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Distinguishes grouped ((k blk) ...) switch syntax from flat arm lists or tagged (i/sym ...) operands.
xa_air_grouped_sw_arms_p(R1) ->
    case (R1 =:= nil orelse R1 =:= []) of
        true -> true;
        false -> case ((is_list(R1) andalso R1 =/= []) andalso
            al_truthy(xa_air_proper_list_p(R1)) andalso
            al_truthy(xa_air_all_sw_arms_p(R1))) of
            true -> A0 = al_car(R1),
            Hd = xa_air_ident_str(al_car(A0)),
            (((not (Hd =:= "i")) andalso (not (Hd =:= "sym"))) orelse al_pairp(al_nth(1, A0)));
            false -> nil
        end
    end.

%% Recognizes a (default target) clause in switch and h.case forms.
xa_air_default_clause_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xa_air_proper_list_p(X)) of
                true ->
                    ((xa_list_len(X) =:= 2) andalso (xa_air_ident_str(al_car(X)) =:= "default"));
                false -> nil
            end;
        false -> nil
    end.

%% Identifies S-expression heads that denote tagged AIR operands rather than h.case dispatch arms.
xa_air_operand_tag_hd_p(Hd) ->
    ((Hd =:= "i") orelse
        (Hd =:= "f") orelse
        (Hd =:= "sym") orelse
        (Hd =:= "str") orelse
        (Hd =:= "data") orelse
        (Hd =:= "type") orelse
        (Hd =:= "kind") orelse
        (Hd =:= "fact") orelse
        (Hd =:= "blk")).

%% Parses flat h.case arguments, disambiguating (default ...), tagged operands, and (key target) arms.
xa_air_parse_hcase_flat_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            X = al_car(Xs),
            case ((is_list(X) andalso X =/= []) andalso
                al_truthy(xa_air_proper_list_p(X)) andalso
                (xa_list_len(X) =:= 2)) of
                true ->
                    Hd = xa_air_ident_str(al_car(X)),
                    X1 = al_nth(1, X),
                    case (Hd =:= "default") of
                        true -> Dr = xa_air_parse_blk_ref(X1),
                        case al_truthy(xa_air_err_p(Dr)) of
                            true -> Dr;
                            false -> xa_air_parse_hcase_flat_loop(al_cdr(Xs), al_cons(al_cdr(Dr), Acc))
                        end;
                        false -> case (al_truthy(xa_air_operand_tag_hd_p(Hd)) andalso (not (is_list(X1) andalso X1 =/= []))) of
                            true -> Or1 = xa_air_parse_operand(X),
                            case al_truthy(xa_air_err_p(Or1)) of
                                true -> Or1;
                                false -> xa_air_parse_hcase_flat_loop(al_cdr(Xs), al_cons(al_cdr(Or1), Acc))
                            end;
                            false -> Ar = xa_air_parse_sw_arm(X),
                            case al_truthy(xa_air_err_p(Ar)) of
                                true -> Ar;
                                false -> xa_air_parse_hcase_flat_loop(al_cdr(Xs), al_cons(al_cdr(Ar), Acc))
                            end
                        end
                    end;
                false ->
                    Or1_1 = xa_air_parse_operand(X),
                    case al_truthy(xa_air_err_p(Or1_1)) of
                        true -> Or1_1;
                        false -> xa_air_parse_hcase_flat_loop(al_cdr(Xs), al_cons(al_cdr(Or1_1), Acc))
                    end
            end
    end.

%% Parses h.case arms and optional default target in either grouped or flat textual syntax.
xa_air_parse_hcase_tail(Rest) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> xa_air_ok(nil);
        false ->
            R1 = al_car(Rest),
            Tail = al_cdr(Rest),
            case (al_truthy(xa_air_grouped_sw_arms_p(R1)) andalso
                ((Tail =:= nil orelse Tail =:= []) orelse al_truthy(xa_air_default_clause_p(al_car(Tail))))) of
                true ->
                    Ar = xa_air_parse_sw_arms_loop(R1, nil),
                    case al_truthy(xa_air_err_p(Ar)) of
                        true -> Ar;
                        false -> case (Tail =:= nil orelse Tail =:= []) of
                            true -> xa_air_ok(al_cdr(Ar));
                            false -> Dr = xa_air_parse_blk_ref(al_nth(1, al_car(Tail))),
                            Rr = xa_air_parse_op_list_loop(al_cdr(Tail), nil),
                            case al_truthy(xa_air_err_p(Dr)) of
                                true -> Dr;
                                false -> case al_truthy(xa_air_err_p(Rr)) of
                                    true -> Rr;
                                    false -> xa_air_ok(xa_append_fast(al_cdr(Ar), al_cons(al_cdr(Dr), al_cdr(Rr))))
                                end
                            end
                        end
                    end;
                false -> xa_air_parse_hcase_flat_loop(Rest, nil)
            end
    end.

%% Parses a leading type argument followed by standard operands for typed memory and cast ops.
xa_air_parse_typed0_and_rest(A0, Rest) ->
    R0 = xa_air_parse_type_arg0(A0),
    case al_truthy(xa_air_err_p(R0)) of
        true -> R0;
        false ->
            Rr = xa_air_parse_op_list_loop(Rest, nil),
            case al_truthy(xa_air_err_p(Rr)) of
                true -> Rr;
                false -> xa_air_ok(al_cons(al_cdr(R0), al_cdr(Rr)))
            end
    end.

%% Parses a leading symbol argument followed by standard operands for calls, traps, and intrinsics.
xa_air_parse_sym0_and_rest(A0, Rest) ->
    R0 = xa_air_parse_sym_arg0(A0),
    case al_truthy(xa_air_err_p(R0)) of
        true -> R0;
        false ->
            Rr = xa_air_parse_op_list_loop(Rest, nil),
            case al_truthy(xa_air_err_p(Rr)) of
                true -> Rr;
                false -> xa_air_ok(al_cons(al_cdr(R0), al_cdr(Rr)))
            end
    end.

%% Parses l.tc.load/l.tc.store arguments, handling the optional leading type before the TC slot name.
xa_air_parse_tc_args(Op, A0, Rest, N) ->
    case (((Op =:= "l.tc.load") andalso ((N =:= 2) orelse (N =:= 3))) orelse
        ((Op =:= "l.tc.store") andalso ((N =:= 3) orelse (N =:= 4)))) of
        true ->
            case al_truthy(xa_air_type_form_p(A0)) of
                true ->
                    R0 = xa_air_parse_type_arg0(A0),
                    R1 = xa_air_parse_sym_arg0(al_car(Rest)),
                    Rr = xa_air_parse_op_list_loop(al_cdr(Rest), nil),
                    case al_truthy(xa_air_err_p(R0)) of
                        true -> R0;
                        false -> case al_truthy(xa_air_err_p(R1)) of
                            true -> R1;
                            false -> case al_truthy(xa_air_err_p(Rr)) of
                                true -> Rr;
                                false -> xa_air_ok([al_cdr(R0) | al_cons(al_cdr(R1), al_cdr(Rr))])
                            end
                        end
                    end;
                false -> xa_air_parse_sym0_and_rest(A0, Rest)
            end;
        false -> xa_air_parse_sym0_and_rest(A0, Rest)
    end.

%% Identifies conversion and broadcast ops that accept an optional leading target-type argument.
xa_air_parse_opt_width_op_p(Op) ->
    ((Op =:= "l.zext") orelse
        (Op =:= "l.sext") orelse
        (Op =:= "l.trunc") orelse
        (Op =:= "l.bitcast") orelse
        (Op =:= "v.broadcast") orelse
        (Op =:= "v.movemask") orelse
        (Op =:= "v.widen") orelse
        (Op =:= "v.extract")).

%% Dispatches op-specific argument parsing so bare types, symbols, kinds, facts, and h.case arms normalize cleanly.
xa_air_parse_op_args(Op, RawArgs) ->
    case (RawArgs =:= nil orelse RawArgs =:= []) of
        true -> xa_air_ok(nil);
        false ->
            A0 = al_car(RawArgs),
            Rest = al_cdr(RawArgs),
            N = xa_list_len(RawArgs),
            case al_truthy(xa_air_op_takes_type0_p(Op)) of
                true -> xa_air_parse_typed0_and_rest(A0, Rest);
                false -> case ((Op =:= "l.tc.load") orelse (Op =:= "l.tc.store")) of
                    true -> xa_air_parse_tc_args(Op, A0, Rest, N);
                    false -> case ((Op =:= "l.store.wb") andalso (N =:= 4) andalso al_truthy(xa_air_type_form_p(A0))) of
                        true -> xa_air_parse_typed0_and_rest(A0, Rest);
                        false -> case (al_truthy(xa_air_parse_opt_width_op_p(Op)) andalso
                            (N =:= 2) andalso
                            al_truthy(xa_air_type_form_p(A0))) of
                            true -> xa_air_parse_typed0_and_rest(A0, Rest);
                            false -> case al_truthy(xa_air_op_takes_sym0_p(Op)) of
                                true -> xa_air_parse_sym0_and_rest(A0, Rest);
                                false -> case al_truthy(xa_air_op_takes_kind0_p(Op)) of
                                    true -> R0 = xa_air_parse_kind_arg0(A0),
                                    case al_truthy(xa_air_err_p(R0)) of
                                        true -> R0;
                                        false ->
                                            Rr = xa_air_parse_op_list_loop(Rest, nil),
                                            case al_truthy(xa_air_err_p(Rr)) of
                                                true -> Rr;
                                                false -> xa_air_ok(al_cons(al_cdr(R0), al_cdr(Rr)))
                                            end
                                    end;
                                    false -> case ((Op =:= "h.refine") andalso (N =:= 2)) of
                                        true -> R0_1 = xa_air_parse_operand(A0),
                                        case al_truthy(xa_air_err_p(R0_1)) of
                                            true -> R0_1;
                                            false ->
                                                R1 = xa_air_parse_fact_arg(al_nth(1, RawArgs)),
                                                case al_truthy(xa_air_err_p(R1)) of
                                                    true -> R1;
                                                    false -> xa_air_ok([al_cdr(R0_1), al_cdr(R1)])
                                                end
                                        end;
                                        false -> case ((Op =:= "h.catch.enter") andalso (N =:= 1)) of
                                            true -> Br1 = case ((is_list(A0) andalso A0 =/= []) andalso
                                                al_truthy(xa_air_proper_list_p(A0)) andalso
                                                (xa_air_ident_str(al_car(A0)) =:= "blk")) of
                                                true -> xa_air_parse_blk_ref(al_cdr(A0));
                                                false -> xa_air_parse_blk_ref(A0)
                                            end,
                                            case al_truthy(xa_air_err_p(Br1)) of
                                                true -> Br1;
                                                false -> xa_air_ok([al_cdr(Br1)])
                                            end;
                                            false -> case ((Op =:= "l.fcmp") andalso
                                                (N =:= 3) andalso
                                                (is_atom(A0) orelse
                                                    is_list(A0) orelse
                                                    ((is_list(A0) andalso A0 =/= []) andalso
                                                        al_truthy(xa_air_proper_list_p(A0)) andalso
                                                        (xa_air_ident_str(al_car(A0)) =:= "sym")))) of
                                                true -> xa_air_parse_sym0_and_rest(A0, Rest);
                                                false -> case ((Op =:= "v.reduce") andalso
                                                    ((N =:= 2) orelse (N =:= 3)) andalso
                                                    (is_atom(A0) orelse
                                                        is_list(A0) orelse
                                                        ((is_list(A0) andalso A0 =/= []) andalso
                                                            al_truthy(xa_air_proper_list_p(A0)) andalso
                                                            (xa_air_ident_str(al_car(A0)) =:= "sym")))) of
                                                    true -> xa_air_parse_sym0_and_rest(A0, Rest);
                                                    false -> case ((Op =:= "l.fence") andalso (N =:= 1) andalso is_atom(A0)) of
                                                        true -> S = xa_air_ident_str(A0),
                                                        case (S =:= nil orelse S =:= []) of
                                                            true -> xa_air_err("air-parse: empty fence ordering");
                                                            false -> xa_air_ok([['imm-sym', S]])
                                                        end;
                                                        false -> case (Op =:= "h.struct.new") of
                                                            true -> K0 = xa_air_ident_str(A0),
                                                            case (is_list(K0) andalso (not al_null(xa_air_kind_info(K0)))) of
                                                                true ->
                                                                    Rr_1 = xa_air_parse_op_list_loop(Rest, nil),
                                                                    case al_truthy(xa_air_err_p(Rr_1)) of
                                                                        true -> Rr_1;
                                                                        false -> xa_air_ok(al_cons(['imm-kind', K0], al_cdr(Rr_1)))
                                                                    end;
                                                                false -> xa_air_parse_op_list_loop(RawArgs, nil)
                                                            end;
                                                            false -> case ((Op =:= "h.struct.get") andalso (N =:= 3)) of
                                                                true -> K0_1 = xa_air_ident_str(A0),
                                                                case (is_list(K0_1) andalso (not al_null(xa_air_kind_info(K0_1)))) of
                                                                    true ->
                                                                        Rr_2 = xa_air_parse_op_list_loop(Rest, nil),
                                                                        case al_truthy(xa_air_err_p(Rr_2)) of
                                                                            true -> Rr_2;
                                                                            false -> xa_air_ok(al_cons(['imm-kind', K0_1], al_cdr(Rr_2)))
                                                                        end;
                                                                    false -> xa_air_parse_op_list_loop(RawArgs, nil)
                                                                end;
                                                                false -> case (Op =:= "h.case") of
                                                                    true -> R0_2 = xa_air_parse_operand(A0),
                                                                    case al_truthy(xa_air_err_p(R0_2)) of
                                                                        true -> R0_2;
                                                                        false ->
                                                                            Rr_3 = xa_air_parse_hcase_tail(Rest),
                                                                            case al_truthy(xa_air_err_p(Rr_3)) of
                                                                                true -> Rr_3;
                                                                                false -> xa_air_ok(al_cons(al_cdr(R0_2), al_cdr(Rr_3)))
                                                                            end
                                                                    end;
                                                                    false -> xa_air_parse_op_list_loop(RawArgs, nil)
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

%% Parses a single SSA destination as either a bare name (defaulting to val) or (name type).
xa_air_parse_dst_spec(Spec) ->
    case is_atom(Spec) of
        true -> Nm = xa_air_val_ident_str(Spec),
        case (Nm =:= nil orelse Nm =:= []) of
            true -> xa_air_err("air-parse: invalid dst name");
            false -> xa_air_ok([Nm, "val"])
        end;
        false -> case is_list(Spec) of
            true -> Nm_1 = xa_air_val_ident_str(Spec),
            case (Nm_1 =:= nil orelse Nm_1 =:= []) of
                true -> xa_air_err("air-parse: invalid dst name");
                false -> xa_air_ok([Nm_1, "val"])
            end;
            false -> case ((is_list(Spec) andalso Spec =/= []) andalso
                al_truthy(xa_air_proper_list_p(Spec)) andalso
                (xa_list_len(Spec) =:= 2)) of
                true -> Nm_2 = xa_air_val_ident_str(al_car(Spec)),
                case (Nm_2 =:= nil orelse Nm_2 =:= []) of
                    true -> xa_air_err("air-parse: dst name must be non-empty symbol or string (not t)");
                    false ->
                        Tr = xa_air_parse_type(al_nth(1, Spec)),
                        case al_truthy(xa_air_err_p(Tr)) of
                            true -> Tr;
                            false -> xa_air_ok([Nm_2, al_cdr(Tr)])
                        end
                end;
                false -> xa_air_err("air-parse: malformed dst spec")
            end
        end
    end.

%% Tail-recursively parses a multi-destination list for instructions returning multiple SSA values.
xa_air_parse_dsts_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Dr = xa_air_parse_dst_spec(al_car(Xs)),
            case al_truthy(xa_air_err_p(Dr)) of
                true -> Dr;
                false -> xa_air_parse_dsts_loop(al_cdr(Xs), al_cons(al_cdr(Dr), Acc))
            end
    end.

%% Disambiguates a single typed destination (v i64) from a 2-element list of untyped destinations.
xa_air_single_typed_dst_p(DstForm) ->
    case ((is_list(DstForm) andalso DstForm =/= []) andalso
        al_truthy(xa_air_proper_list_p(DstForm)) andalso
        (xa_list_len(DstForm) =:= 2)) of
        true ->
            Nm = al_car(DstForm),
            Ty = al_nth(1, DstForm),
            ((not al_null(xa_air_val_ident_str(Nm))) andalso
                (not al_truthy(xa_air_err_p(xa_air_parse_type(Ty)))));
        false -> nil
    end.

%% Parses the destination clause of (= dst ...) for bare, single-typed, or multi-value bindings.
xa_air_parse_dsts(DstForm) ->
    case (DstForm =:= nil orelse DstForm =:= []) of
        true -> xa_air_ok(nil);
        false -> case is_atom(DstForm) of
            true -> Nm = xa_air_val_ident_str(DstForm),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xa_air_err("air-parse: invalid dst name");
                false -> xa_air_ok([[Nm, "val"]])
            end;
            false -> case al_truthy(xa_air_single_typed_dst_p(DstForm)) of
                true -> Tr = xa_air_parse_type(al_nth(1, DstForm)),
                xa_air_ok([[xa_air_val_ident_str(al_car(DstForm)), al_cdr(Tr)]]);
                false -> case ((is_list(DstForm) andalso DstForm =/= []) andalso al_truthy(xa_air_proper_list_p(DstForm))) of
                    true -> xa_air_parse_dsts_loop(DstForm, nil);
                    false -> xa_air_err("air-parse: malformed dst list")
                end
            end
        end
    end.

%% Parses a single AIR instruction in either (= dst (op ...)) or void (op ...) form with trailing clauses.
xa_air_parse_inst(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form)))) of
        true -> xa_air_err("air-parse: malformed instruction");
        false ->
            Hd = xa_air_ident_str(al_car(Form)),
            case (Hd =:= "=") of
                true ->
                    case (xa_list_len(Form) < 3) of
                        true -> xa_air_err("air-parse: (= dst (op ...)) requires dst and op form");
                        false ->
                            Dr = xa_air_parse_dsts(al_nth(1, Form)),
                            Opform = al_nth(2, Form),
                            Clauses = al_cdr(al_cdr(al_cdr(Form))),
                            case al_truthy(xa_air_err_p(Dr)) of
                                true -> Dr;
                                false -> case al_null(al_cdr(Dr)) of
                                    true -> xa_air_err("air-parse: = requires at least one destination");
                                    false -> case (not ((is_list(Opform) andalso Opform =/= []) andalso al_truthy(xa_air_proper_list_p(Opform)))) of
                                        true -> xa_air_err("air-parse: expected (op args...) in =");
                                        false -> Op = xa_air_ident_str(al_car(Opform)),
                                        case (Op =:= nil orelse Op =:= []) of
                                            true -> xa_air_err("air-parse: op must be non-empty symbol or string");
                                            false ->
                                                Ar = xa_air_parse_op_args(Op, al_cdr(Opform)),
                                                Cr = xa_air_parse_clauses_loop(Clauses, nil, nil, nil),
                                                case al_truthy(xa_air_err_p(Ar)) of
                                                    true -> Ar;
                                                    false -> case al_truthy(xa_air_err_p(Cr)) of
                                                        true -> Cr;
                                                        false -> Cinfo = al_cdr(Cr),
                                                        xa_air_ok(xa_air_mk_inst(al_cdr(Dr), Op, al_cdr(Ar), al_nth(0, Cinfo), al_nth(1, Cinfo), al_nth(2, Cinfo)))
                                                    end
                                                end
                                        end
                                    end
                                end
                            end
                    end;
                false ->
                    Split = xa_air_split_tail_clauses_loop(lists:reverse(al_cdr(Form)), nil),
                    RawArgs = al_car(Split),
                    Clauses_1 = al_cdr(Split),
                    case (Hd =:= nil orelse Hd =:= []) of
                        true -> xa_air_err("air-parse: op must be non-empty symbol or string");
                        false ->
                            Ar_1 = xa_air_parse_op_args(Hd, RawArgs),
                            Cr_1 = xa_air_parse_clauses_loop(Clauses_1, nil, nil, nil),
                            case al_truthy(xa_air_err_p(Ar_1)) of
                                true -> Ar_1;
                                false -> case al_truthy(xa_air_err_p(Cr_1)) of
                                    true -> Cr_1;
                                    false -> Cinfo_1 = al_cdr(Cr_1),
                                    xa_air_ok(xa_air_mk_inst(nil, Hd, al_cdr(Ar_1), al_nth(0, Cinfo_1), al_nth(1, Cinfo_1), al_nth(2, Cinfo_1)))
                                end
                            end
                    end
            end
    end.

%% Parses a jump terminator supporting both (jump (blk args...)) and shorthand (jump blk args...).
xa_air_parse_jump_term(RawArgs) ->
    case (RawArgs =:= nil orelse RawArgs =:= []) of
        true -> xa_air_err("air-parse: jump requires target block");
        false -> case ((xa_list_len(RawArgs) =:= 1) andalso al_pairp(al_car(RawArgs))) of
            true -> Br1 = xa_air_parse_blk_ref(al_car(RawArgs)),
            case al_truthy(xa_air_err_p(Br1)) of
                true -> Br1;
                false -> xa_air_ok([al_cdr(Br1)])
            end;
            false -> Bn = xa_air_ident_str(al_car(RawArgs)),
            case (Bn =:= nil orelse Bn =:= []) of
                true -> xa_air_err("air-parse: jump target must be block name");
                false ->
                    Ar = xa_air_parse_blk_ref_args(al_cdr(RawArgs), nil),
                    case al_truthy(xa_air_err_p(Ar)) of
                        true -> Ar;
                        false -> xa_air_ok([['blk-ref', Bn, al_cdr(Ar)]])
                    end
            end
        end
    end.

%% Parses a conditional br terminator's condition operand and true/false block references.
xa_air_parse_br_term(RawArgs) ->
    case (not (xa_list_len(RawArgs) =:= 3)) of
        true -> xa_air_err("air-parse: br requires cond and 2 branch targets");
        false ->
            Cnd = xa_air_parse_operand(al_nth(0, RawArgs)),
            B1 = xa_air_parse_blk_ref(al_nth(1, RawArgs)),
            B2 = xa_air_parse_blk_ref(al_nth(2, RawArgs)),
            case al_truthy(xa_air_err_p(Cnd)) of
                true -> Cnd;
                false -> case al_truthy(xa_air_err_p(B1)) of
                    true -> B1;
                    false -> case al_truthy(xa_air_err_p(B2)) of
                        true -> B2;
                        false -> xa_air_ok([al_cdr(Cnd), al_cdr(B1), al_cdr(B2)])
                    end
                end
            end
    end.

%% Splits flat switch arguments at the (default ...) clause into arms, default, and trailing clauses.
xa_air_split_switch_flat(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_err("air-parse: switch missing (default ...) clause");
        false -> case al_truthy(xa_air_default_clause_p(al_car(Xs))) of
            true -> xa_air_ok([lists:reverse(Acc), al_car(Xs), al_cdr(Xs)]);
            false -> xa_air_split_switch_flat(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Parses a switch terminator in grouped or flat arm syntax along with its default target and clauses.
xa_air_parse_switch_term(RawArgs) ->
    case (xa_list_len(RawArgs) < 2) of
        true -> xa_air_err("air-parse: switch requires value, arms, and default");
        false ->
            Vr = xa_air_parse_operand(al_car(RawArgs)),
            Rest = al_cdr(RawArgs),
            case al_truthy(xa_air_err_p(Vr)) of
                true -> Vr;
                false ->
                    R1 = al_car(Rest),
                    case (al_truthy(xa_air_grouped_sw_arms_p(R1)) andalso
                        (xa_list_len(Rest) >= 2) andalso
                        al_truthy(xa_air_default_clause_p(al_nth(1, Rest)))) of
                        true ->
                            Ar = xa_air_parse_sw_arms_loop(R1, nil),
                            Dr = xa_air_parse_blk_ref(al_nth(1, al_nth(1, Rest))),
                            Cr = xa_air_parse_clauses_loop(al_cdr(al_cdr(Rest)), nil, nil, nil),
                            case al_truthy(xa_air_err_p(Ar)) of
                                true -> Ar;
                                false -> case al_truthy(xa_air_err_p(Dr)) of
                                    true -> Dr;
                                    false -> case al_truthy(xa_air_err_p(Cr)) of
                                        true -> Cr;
                                        false -> xa_air_ok([al_cons(al_cdr(Vr), xa_append_fast(al_cdr(Ar), [al_cdr(Dr)])), al_cdr(Cr)])
                                    end
                                end
                            end;
                        false ->
                            Sr = xa_air_split_switch_flat(Rest, nil),
                            case al_truthy(xa_air_err_p(Sr)) of
                                true -> Sr;
                                false ->
                                    Sinfo = al_cdr(Sr),
                                    Ar_1 = xa_air_parse_sw_arms_loop(al_nth(0, Sinfo), nil),
                                    Dr_1 = xa_air_parse_blk_ref(al_nth(1, al_nth(1, Sinfo))),
                                    Cr_1 = xa_air_parse_clauses_loop(al_nth(2, Sinfo), nil, nil, nil),
                                    case al_truthy(xa_air_err_p(Ar_1)) of
                                        true -> Ar_1;
                                        false -> case al_truthy(xa_air_err_p(Dr_1)) of
                                            true -> Dr_1;
                                            false -> case al_truthy(xa_air_err_p(Cr_1)) of
                                                true -> Cr_1;
                                                false -> xa_air_ok([al_cons(al_cdr(Vr), xa_append_fast(al_cdr(Ar_1), [al_cdr(Dr_1)])), al_cdr(Cr_1)])
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Validates that a parsed terminator carries no (facts ...) clause and constructs the air-term record.
xa_air_finish_term(Op, Args, Ci) ->
    case (not al_null(al_nth(0, Ci))) of
        true -> xa_air_err("air-parse: terminators cannot have (facts ...) clause");
        false -> xa_air_ok(xa_air_mk_term(Op, Args, al_nth(1, Ci), al_nth(2, Ci)))
    end.

%% Parses a basic block's final terminator form (br, switch, jump, ret, tailcall, trap, unreachable, h.catch-ret).
xa_air_parse_term(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form)))) of
        true -> xa_air_err("air-parse: malformed terminator");
        false ->
            Op = xa_air_ident_str(al_car(Form)),
            case (Op =:= nil orelse Op =:= []) of
                true -> xa_air_err("air-parse: terminator op must be symbol or string");
                false -> case (Op =:= "=") of
                    true -> xa_air_err("air-parse: block cannot end with = instruction");
                    false -> case (Op =:= "br") of
                        true -> Raw = al_cdr(Form),
                        case (xa_list_len(Raw) < 3) of
                            true -> xa_air_err("air-parse: br requires cond and 2 targets");
                            false ->
                                Fixed = [al_nth(0, Raw), al_nth(1, Raw), al_nth(2, Raw)],
                                Clauses = al_cdr(al_cdr(al_cdr(Raw))),
                                Brr = xa_air_parse_br_term(Fixed),
                                Cr = xa_air_parse_clauses_loop(Clauses, nil, nil, nil),
                                case al_truthy(xa_air_err_p(Brr)) of
                                    true -> Brr;
                                    false -> case al_truthy(xa_air_err_p(Cr)) of
                                        true -> Cr;
                                        false -> xa_air_finish_term(Op, al_cdr(Brr), al_cdr(Cr))
                                    end
                                end
                        end;
                        false -> case (Op =:= "switch") of
                            true -> Swr = xa_air_parse_switch_term(al_cdr(Form)),
                            case al_truthy(xa_air_err_p(Swr)) of
                                true -> Swr;
                                false ->
                                    Swi = al_cdr(Swr),
                                    xa_air_finish_term(Op, al_nth(0, Swi), al_nth(1, Swi))
                            end;
                            false -> case (Op =:= "jump") of
                                true -> Raw_1 = al_cdr(Form),
                                case (Raw_1 =:= nil orelse Raw_1 =:= []) of
                                    true -> xa_air_err("air-parse: jump requires target block");
                                    false ->
                                        Split = xa_air_split_tail_clauses_loop(lists:reverse(al_cdr(Raw_1)), nil),
                                        RawArgs = al_cons(al_car(Raw_1), al_car(Split)),
                                        Clauses_1 = al_cdr(Split),
                                        Ar = xa_air_parse_jump_term(RawArgs),
                                        Cr_1 = xa_air_parse_clauses_loop(Clauses_1, nil, nil, nil),
                                        case al_truthy(xa_air_err_p(Ar)) of
                                            true -> Ar;
                                            false -> case al_truthy(xa_air_err_p(Cr_1)) of
                                                true -> Cr_1;
                                                false -> xa_air_finish_term(Op, al_cdr(Ar), al_cdr(Cr_1))
                                            end
                                        end
                                end;
                                false -> Split_1 = xa_air_split_tail_clauses_loop(lists:reverse(al_cdr(Form)), nil),
                                RawArgs_1 = al_car(Split_1),
                                Clauses_2 = al_cdr(Split_1),
                                Ar_1 = xa_air_parse_op_args(Op, RawArgs_1),
                                Cr_2 = xa_air_parse_clauses_loop(Clauses_2, nil, nil, nil),
                                case al_truthy(xa_air_err_p(Ar_1)) of
                                    true -> Ar_1;
                                    false -> case al_truthy(xa_air_err_p(Cr_2)) of
                                        true -> Cr_2;
                                        false -> xa_air_finish_term(Op, al_cdr(Ar_1), al_cdr(Cr_2))
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Tests whether an opcode mnemonic names a block terminator rather than an ordinary instruction.
xa_air_term_op_p(Op) ->
    Info = xa_air_op_info_term(Op),
    (not (Info =:= nil orelse Info =:= [])).

%% Tail-recursively parses a list of non-empty symbol or string attribute tags.
xa_air_parse_str_attrs_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            S = xa_air_ident_str(al_car(Xs)),
            case is_list(S) of
                true -> xa_air_parse_str_attrs_loop(al_cdr(Xs), al_cons(S, Acc));
                false -> xa_air_err("air-parse: attr must be non-empty symbol or string")
            end
    end.

%% Parses a block's body forms into sequential instructions and requires the final form to be a terminator.
xa_air_parse_blk_insts_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_err("air-parse: block missing terminator");
        false -> case al_null(al_cdr(Xs)) of
            true -> Lastf = al_car(Xs),
            case (not ((is_list(Lastf) andalso Lastf =/= []) andalso al_truthy(xa_air_proper_list_p(Lastf)))) of
                true -> xa_air_err("air-parse: malformed block terminator");
                false ->
                    Hd = xa_air_ident_str(al_car(Lastf)),
                    case (Hd =:= "=") of
                        true -> xa_air_err("air-parse: block cannot end with = instruction");
                        false -> case (is_list(Hd) andalso
                            (not al_truthy(xa_air_term_op_p(Hd))) andalso
                            (not al_null(xa_air_op_info(Hd)))) of
                            true -> xa_air_err(("air-parse: block missing terminator after " ++ Hd));
                            false -> Tr = xa_air_parse_term(Lastf),
                            case al_truthy(xa_air_err_p(Tr)) of
                                true -> Tr;
                                false -> xa_air_ok(al_cons(lists:reverse(Acc), al_cdr(Tr)))
                            end
                        end
                    end
            end;
            false -> Ir = xa_air_parse_inst(al_car(Xs)),
            case al_truthy(xa_air_err_p(Ir)) of
                true -> Ir;
                false -> xa_air_parse_blk_insts_loop(al_cdr(Xs), al_cons(al_cdr(Ir), Acc))
            end
        end
    end.

%% Parses a (block name (params...) [(attrs ...)] insts... term) form into an air-blk record.
xa_air_parse_block(Form, BlkId) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) >= 4))) of
        true -> xa_air_err("air-parse: malformed block form");
        false ->
            Hd = xa_air_ident_str(al_car(Form)),
            Bname = xa_air_ident_str(al_nth(1, Form)),
            Pforms = al_nth(2, Form),
            Rest = al_cdr(al_cdr(al_cdr(Form))),
            case (not (Hd =:= "block")) of
                true -> xa_air_err("air-parse: expected (block ...)");
                false -> case (Bname =:= nil orelse Bname =:= []) of
                    true -> xa_air_err("air-parse: block name must be non-empty symbol or string");
                    false -> case (not al_truthy(xa_air_proper_list_p(Pforms))) of
                        true -> xa_air_err("air-parse: block params must be a proper list");
                        false -> Pr = xa_air_parse_params_loop(Pforms, nil),
                        case al_truthy(xa_air_err_p(Pr)) of
                            true -> Pr;
                            false ->
                                HasAttrs = case (is_list(Rest) andalso Rest =/= []) of
                                    true ->
                                        case al_pairp(al_car(Rest)) of
                                            true ->
                                                case al_truthy(xa_air_proper_list_p(al_car(Rest))) of
                                                    true ->
                                                        (xa_air_ident_str(al_car(al_car(Rest))) =:= "attrs");
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end,
                                Ar = case al_truthy(HasAttrs) of
                                    true -> xa_air_parse_str_attrs_loop(al_cdr(al_car(Rest)), nil);
                                    false -> xa_air_ok(nil)
                                end,
                                Body = case al_truthy(HasAttrs) of
                                    true -> al_cdr(Rest);
                                    false -> Rest
                                end,
                                case al_truthy(xa_air_err_p(Ar)) of
                                    true -> Ar;
                                    false ->
                                        Br1 = xa_air_parse_blk_insts_loop(Body, nil),
                                        case al_truthy(xa_air_err_p(Br1)) of
                                            true -> Br1;
                                            false ->
                                                Ilist = al_car(al_cdr(Br1)),
                                                Term = al_cdr(al_cdr(Br1)),
                                                xa_air_ok(xa_air_mk_blk(BlkId, Bname, al_cdr(Pr), xa_air_list_to_vec(Ilist), Term, al_cdr(Ar)))
                                        end
                                end
                        end
                    end
                end
            end
    end.

%% Registers block parameter SSA bindings into the function value table, rejecting duplicate names.
xa_air_reg_params_valtbl(Params, BlkId, Valtbl, ValordRev, Vid) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> xa_air_ok([Valtbl, ValordRev, Vid]);
        false ->
            P = al_car(Params),
            Pname = al_nth(0, P),
            Pty = al_nth(1, P),
            Pfacts = al_nth(2, P),
            case al_truthy(xa_sb_has_p(Pname, Valtbl)) of
                true -> xa_air_err(("air-parse: duplicate SSA value " ++ Pname));
                false ->
                    xa_air_reg_params_valtbl(
                        al_cdr(Params),
                        BlkId,
                        xa_sb_put(Pname, [Vid, Pty, Pfacts, BlkId, -1, "param"], Valtbl),
                        al_cons(Pname, ValordRev),
                        al_wrap((Vid + 1))
                    )
            end
    end.

%% Registers an instruction's SSA destination bindings into the value table, rejecting duplicate names.
xa_air_reg_dsts_valtbl(Dsts, Op, Facts, BlkId, Idx, Valtbl, ValordRev, Vid) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> xa_air_ok([Valtbl, ValordRev, Vid]);
        false ->
            D = al_car(Dsts),
            Dname = al_nth(0, D),
            Dty = al_nth(1, D),
            case al_truthy(xa_sb_has_p(Dname, Valtbl)) of
                true -> xa_air_err(("air-parse: duplicate SSA value " ++ Dname));
                false ->
                    xa_air_reg_dsts_valtbl(
                        al_cdr(Dsts),
                        Op,
                        Facts,
                        BlkId,
                        Idx,
                        xa_sb_put(Dname, [Vid, Dty, Facts, BlkId, Idx, Op], Valtbl),
                        al_cons(Dname, ValordRev),
                        al_wrap((Vid + 1))
                    )
            end
    end.

%% Walks all instructions in a block to populate the function's SSA value table and definition order.
xa_air_reg_insts_valtbl(Insts, I, N, BlkId, Valtbl, ValordRev, Vid) ->
    case (I >= N) of
        true -> xa_air_ok([Valtbl, ValordRev, Vid]);
        false ->
            Ins = al_at(Insts, I),
            Dsts = xa_air_inst_dsts(Ins),
            Op = xa_air_inst_op(Ins),
            Facts = xa_air_inst_facts(Ins),
            Str = xa_air_reg_dsts_valtbl(Dsts, Op, Facts, BlkId, I, Valtbl, ValordRev, Vid),
            case al_truthy(xa_air_err_p(Str)) of
                true -> Str;
                false ->
                    St = al_cdr(Str),
                    xa_air_reg_insts_valtbl(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        BlkId,
                        al_nth(0, St),
                        al_nth(1, St),
                        al_nth(2, St)
                    )
            end
    end.

%% Parses all blocks in a function while building its value table, definition order, and block-name index.
xa_air_parse_blocks_loop(Bforms, BlkId, BlkAcc, Valtbl, ValordRev, Vid, Blkidx) ->
    case (Bforms =:= nil orelse Bforms =:= []) of
        true -> xa_air_ok([lists:reverse(BlkAcc), Valtbl, lists:reverse(ValordRev), Blkidx]);
        false ->
            Br1 = xa_air_parse_block(al_car(Bforms), BlkId),
            case al_truthy(xa_air_err_p(Br1)) of
                true -> Br1;
                false ->
                    Blk = al_cdr(Br1),
                    Bname = xa_air_blk_name(Blk),
                    Nblkidx = case (not al_truthy(xa_sb_has_p(Bname, Blkidx))) of
                        true -> xa_sb_put(Bname, BlkId, Blkidx);
                        false -> Blkidx
                    end,
                    Stpr = xa_air_reg_params_valtbl(xa_air_blk_params(Blk), BlkId, Valtbl, ValordRev, Vid),
                    case al_truthy(xa_air_err_p(Stpr)) of
                        true -> Stpr;
                        false ->
                            Stp = al_cdr(Stpr),
                            Insts = xa_air_blk_insts(Blk),
                            Stir = xa_air_reg_insts_valtbl(
                                Insts,
                                0,
                                al_len(Insts),
                                BlkId,
                                al_nth(0, Stp),
                                al_nth(1, Stp),
                                al_nth(2, Stp)
                            ),
                            case al_truthy(xa_air_err_p(Stir)) of
                                true -> Stir;
                                false ->
                                    Sti = al_cdr(Stir),
                                    xa_air_parse_blocks_loop(
                                        al_cdr(Bforms),
                                        al_wrap((BlkId + 1)),
                                        al_cons(Blk, BlkAcc),
                                        al_nth(0, Sti),
                                        al_nth(1, Sti),
                                        al_nth(2, Sti),
                                        Nblkidx
                                    )
                            end
                    end
            end
    end.

%% Validates that an (entry ...) function attribute lists at least one valid exported alias.
xa_air_entry_attr_valid_p(Xs) ->
    case (is_list(Xs) andalso Xs =/= []) of true -> xa_air_entry_aliases_ok_p(Xs); false -> nil end.

%% Checks that every entry-point alias in an (entry ...) attribute is a non-empty string or non-t symbol.
xa_air_entry_aliases_ok_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false ->
            A = al_car(Xs),
            case ((is_list(A) andalso (al_len(A) > 0)) orelse
                (is_atom(A) andalso (not (A =:= true)) andalso (al_len(symbol_to_string(A)) > 0))) of
                true -> xa_air_entry_aliases_ok_p(al_cdr(Xs));
                false -> nil
            end
    end.

%% Parses a function's (attrs ...) clause, folding effects/caps bitmasks and preserving extra attributes.
xa_air_parse_fn_attrs_loop(Xs, Effs, Caps, Attrs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok([Effs, Caps, lists:reverse(Attrs)]);
        false ->
            X = al_car(Xs),
            case ((is_list(X) andalso X =/= []) andalso
                al_truthy(xa_air_proper_list_p(X)) andalso
                (xa_air_ident_str(al_car(X)) =:= "effects")) of
                true -> Er = xa_air_parse_effs_loop(al_cdr(X), Effs),
                case al_truthy(xa_air_err_p(Er)) of
                    true -> Er;
                    false -> xa_air_parse_fn_attrs_loop(al_cdr(Xs), al_cdr(Er), Caps, Attrs)
                end;
                false -> case ((is_list(X) andalso X =/= []) andalso
                    al_truthy(xa_air_proper_list_p(X)) andalso
                    (xa_air_ident_str(al_car(X)) =:= "caps")) of
                    true -> Cr = xa_air_parse_caps_loop(al_cdr(X), Caps),
                    case al_truthy(xa_air_err_p(Cr)) of
                        true -> Cr;
                        false -> xa_air_parse_fn_attrs_loop(al_cdr(Xs), Effs, al_cdr(Cr), Attrs)
                    end;
                    false -> case ((is_list(X) andalso X =/= []) andalso
                        al_truthy(xa_air_proper_list_p(X)) andalso
                        (xa_air_ident_str(al_car(X)) =:= "entry")) of
                        true -> case al_truthy(xa_air_entry_attr_valid_p(al_cdr(X))) of
                            true -> xa_air_parse_fn_attrs_loop(al_cdr(Xs), Effs, Caps, al_cons(al_cons(entry, al_cdr(X)), Attrs));
                            false -> xa_air_err("air-parse: (entry ...) requires non-empty string or symbol aliases")
                        end;
                        false -> case (is_atom(X) orelse is_list(X)) of
                            true -> S = xa_air_ident_str(X),
                            case is_list(S) of
                                true -> xa_air_parse_fn_attrs_loop(al_cdr(Xs), Effs, Caps, al_cons(S, Attrs));
                                false -> xa_air_err("air-parse: empty function attr")
                            end;
                            false -> case ((is_list(X) andalso X =/= []) andalso al_truthy(xa_air_proper_list_p(X))) of
                                true -> xa_air_parse_fn_attrs_loop(al_cdr(Xs), Effs, Caps, al_cons(X, Attrs));
                                false -> xa_air_err("air-parse: invalid function attr")
                            end
                        end
                    end
                end
            end
    end.

%% Parses a (func name (params) [-> (rets)] [(attrs ...)] blocks...) form into an air-fn record.
xa_air_parse_func(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) >= 4))) of
        true -> xa_air_err("air-parse: malformed func form");
        false ->
            Hd = xa_air_ident_str(al_car(Form)),
            Fname = xa_air_ident_str(al_nth(1, Form)),
            Pforms = al_nth(2, Form),
            AfterP = al_cdr(al_cdr(al_cdr(Form))),
            case (not (Hd =:= "func")) of
                true -> xa_air_err("air-parse: expected (func ...)");
                false -> case (Fname =:= nil orelse Fname =:= []) of
                    true -> xa_air_err("air-parse: func name must be non-empty symbol or string");
                    false -> case (not al_truthy(xa_air_proper_list_p(Pforms))) of
                        true -> xa_air_err("air-parse: func params must be a proper list");
                        false -> Pr = xa_air_parse_params_loop(Pforms, nil),
                        case al_truthy(xa_air_err_p(Pr)) of
                            true -> Pr;
                            false ->
                                Dpr = xa_air_check_dup_params_loop(al_cdr(Pr), nil),
                                case al_truthy(xa_air_err_p(Dpr)) of
                                    true -> Dpr;
                                    false ->
                                        HasArrow = ((is_list(AfterP) andalso AfterP =/= []) andalso (xa_air_ident_str(al_car(AfterP)) =:= "->")),
                                        Rr = case al_truthy(HasArrow) of
                                            true ->
                                                case (al_pairp(al_cdr(AfterP)) andalso al_truthy(xa_air_proper_list_p(al_nth(1, AfterP)))) of
                                                    true -> xa_air_parse_rets_loop(al_nth(1, AfterP), nil);
                                                    false -> xa_air_err("air-parse: -> must be followed by proper return type list")
                                                end;
                                            false -> xa_air_ok(nil)
                                        end,
                                        Body0 = case al_truthy(HasArrow) of
                                            true -> al_cdr(al_cdr(AfterP));
                                            false -> AfterP
                                        end,
                                        case al_truthy(xa_air_err_p(Rr)) of
                                            true -> Rr;
                                            false ->
                                                HasAttrs = case (is_list(Body0) andalso Body0 =/= []) of
                                                    true ->
                                                        case al_pairp(al_car(Body0)) of
                                                            true ->
                                                                case al_truthy(xa_air_proper_list_p(al_car(Body0))) of
                                                                    true ->
                                                                        (xa_air_ident_str(al_car(al_car(Body0))) =:= "attrs");
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end,
                                                Ar = case al_truthy(HasAttrs) of
                                                    true -> xa_air_parse_fn_attrs_loop(al_cdr(al_car(Body0)), 0, 0, nil);
                                                    false -> xa_air_ok([0, 0, nil])
                                                end,
                                                Bforms = case al_truthy(HasAttrs) of
                                                    true -> al_cdr(Body0);
                                                    false -> Body0
                                                end,
                                                case al_truthy(xa_air_err_p(Ar)) of
                                                    true -> Ar;
                                                    false -> case (Bforms =:= nil orelse Bforms =:= []) of
                                                        true -> xa_air_err("air-parse: func requires at least one block");
                                                        false -> Br1 = xa_air_parse_blocks_loop(Bforms, 0, nil, nil, nil, 0, nil),
                                                        case al_truthy(xa_air_err_p(Br1)) of
                                                            true -> Br1;
                                                            false ->
                                                                Ai = al_cdr(Ar),
                                                                Bi = al_cdr(Br1),
                                                                xa_air_ok(
                                                                    xa_air_mk_fn(
                                                                        Fname,
                                                                        al_cdr(Pr),
                                                                        al_cdr(Rr),
                                                                        al_nth(0, Ai),
                                                                        al_nth(1, Ai),
                                                                        xa_air_list_to_vec(al_nth(0, Bi)),
                                                                        al_nth(1, Bi),
                                                                        al_nth(2, Bi),
                                                                        al_nth(3, Bi),
                                                                        al_nth(2, Ai)
                                                                    )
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
    end.

%% Tests whether a value is a non-float integer in the unsigned byte range 0..255.
xa_air_v_byte_int_p(X) ->
    (is_number(X) andalso (not is_float(X)) andalso (X >= 0) andalso (X =< 255)).

%% Validates that a proper list contains only unsigned byte integers (0..255) for static data payloads.
xa_air_v_byte_list_ok_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case al_truthy(xa_air_v_byte_int_p(al_car(Xs))) of
                true -> xa_air_v_byte_list_ok_p(al_cdr(Xs));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Tail-recursively verifies that every element of a vector is an unsigned byte (0..255).
xa_air_v_byte_vec_ok_loop(V, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(xa_air_v_byte_int_p(al_at(V, I))) of
            true -> xa_air_v_byte_vec_ok_loop(V, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Tests whether a value is a vector of valid unsigned bytes (0..255).
xa_air_v_byte_vec_ok_p(V) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true ->
            xa_air_v_byte_vec_ok_loop(V, 0, al_len(V));
        false -> nil
    end.

%% Validates static (data ...) payload shapes for bytes (string/byte-list/byte-vec) and raw (plus integers).
xa_air_v_data_payload_ok_p(Kind, Payload) ->
    case (Kind =:= "bytes") of
        true -> case is_list(Payload) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case xa_air_v_byte_list_ok_p(Payload) of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        xa_air_v_byte_vec_ok_p(Payload)
                end
        end;
        false -> case (Kind =:= "raw") of
            true -> case (is_number(Payload) andalso (not is_float(Payload))) of
                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                _ ->
                    case is_list(Payload) of
                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                        _ ->
                            case xa_air_v_byte_list_ok_p(Payload) of
                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                _ ->
                                    xa_air_v_byte_vec_ok_p(Payload)
                            end
                    end
            end;
            false -> true
        end
    end.

%% Checks whether a static data kind is a known heap header kind, bytes, or raw.
xa_air_data_kind_valid_p(K) ->
    ((not al_null(xa_air_kind_info(K))) orelse (K =:= "bytes") orelse (K =:= "raw")).

%% Parses a module-level (data label kind payload) declaration after validating its kind and payload.
xa_air_parse_data(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) =:= 4))) of
        true -> xa_air_err("air-parse: (data LABEL KIND PAYLOAD) expects 3 arguments");
        false ->
            Lbl = xa_air_ident_str(al_nth(1, Form)),
            Kind = xa_air_ident_str(al_nth(2, Form)),
            Payload = al_nth(3, Form),
            case ((not is_list(Lbl)) orelse (not is_list(Kind))) of
                true -> xa_air_err("air-parse: data label and kind must be non-empty symbols or strings");
                false -> case (not al_truthy(xa_air_data_kind_valid_p(Kind))) of
                    true -> xa_air_err(("air-parse: invalid data kind " ++ Kind));
                    false -> case (not al_truthy(xa_air_v_data_payload_ok_p(Kind, Payload))) of
                        true -> xa_air_err(xa_cat4("air-parse: invalid ", Kind, " data payload on ", Lbl));
                        false -> xa_air_ok([Lbl, Kind, Payload])
                    end
                end
            end
    end.

%% Partitions top-level module body forms into (attrs ...), (data ...), and (func ...) lists.
xa_air_parse_mod_items(Items, DataAcc, FnAcc, AttrAcc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> xa_air_ok([lists:reverse(DataAcc), lists:reverse(FnAcc), lists:reverse(AttrAcc)]);
        false ->
            It = al_car(Items),
            case (not ((is_list(It) andalso It =/= []) andalso al_truthy(xa_air_proper_list_p(It)))) of
                true -> xa_air_err("air-parse: malformed module item");
                false ->
                    Hd = xa_air_ident_str(al_car(It)),
                    case (Hd =:= "attrs") of
                        true -> Ar = xa_air_parse_str_attrs_loop(al_cdr(It), nil),
                        case al_truthy(xa_air_err_p(Ar)) of
                            true -> Ar;
                            false -> xa_air_parse_mod_items(al_cdr(Items), DataAcc, FnAcc, xa_rev_prepend(al_cdr(Ar), AttrAcc))
                        end;
                        false -> case (Hd =:= "data") of
                            true -> Dr = xa_air_parse_data(It),
                            case al_truthy(xa_air_err_p(Dr)) of
                                true -> Dr;
                                false -> xa_air_parse_mod_items(al_cdr(Items), al_cons(al_cdr(Dr), DataAcc), FnAcc, AttrAcc)
                            end;
                            false -> case (Hd =:= "func") of
                                true -> Fr = xa_air_parse_func(It),
                                case al_truthy(xa_air_err_p(Fr)) of
                                    true -> Fr;
                                    false -> xa_air_parse_mod_items(al_cdr(Items), DataAcc, al_cons(al_cdr(Fr), FnAcc), AttrAcc)
                                end;
                                false -> xa_air_err(
                                    ("air-parse: unknown module item " ++ case is_list(Hd) of
                                        true -> Hd;
                                        false -> ""
                                    end)
                                )
                            end
                        end
                    end
            end
    end.

%% Parses an (air-module name ...) S-expression into a complete air-mod record.
xa_air_parse_mod(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) >= 2))) of
        true -> xa_air_err("air-parse: expected (air-module NAME ...)");
        false ->
            Hd = xa_air_ident_str(al_car(Form)),
            Mname = xa_air_ident_str(al_nth(1, Form)),
            case (not (Hd =:= "air-module")) of
                true -> xa_air_err("air-parse: expected air-module");
                false -> case (Mname =:= nil orelse Mname =:= []) of
                    true -> xa_air_err("air-parse: module name must be non-empty symbol or string");
                    false -> Ir = xa_air_parse_mod_items(al_cdr(al_cdr(Form)), nil, nil, nil),
                    case al_truthy(xa_air_err_p(Ir)) of
                        true -> Ir;
                        false ->
                            Info = al_cdr(Ir),
                            xa_air_ok(xa_air_mk_mod(Mname, al_nth(0, Info), al_nth(1, Info), al_nth(2, Info)))
                    end
                end
            end
    end.

%% Reads textual AIR source via xa-std-parse-lisp and parses its single top-level air-module.
xa_air_parse_str(Src) ->
    case (not is_list(Src)) of
        true -> xa_air_err("air-parse: expected string source");
        false ->
            Forms = xa_std_parse_lisp(Src),
            case (Forms =:= nil orelse Forms =:= []) of
                true -> xa_air_err("air-parse: empty input");
                false -> case (not al_truthy(xa_air_proper_list_p(Forms))) of
                    true -> xa_air_err("air-parse: malformed top-level forms");
                    false -> case al_pairp(al_cdr(Forms)) of
                        true -> xa_air_err("air-parse: expected single air-module form");
                        false -> xa_air_parse_mod(al_car(Forms))
                    end
                end
            end
    end.

%% Renders a normalized scalar or SIMD vector AIR type to its canonical S-expression string.
% -spec xa_air_fmt_type(any()) -> string().
xa_air_fmt_type(Ty) ->
    case is_list(Ty) of
        true -> xa_air_sym_repr(Ty);
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso (al_car(Ty) =:= vec)) of
            true -> xa_cat5("(v ", xa_air_sym_repr(al_nth(1, Ty)), " ", number_to_string(al_nth(2, Ty)), ")");
            false -> "val"
        end
    end.

%% Renders an atomic or structured AIR refinement fact (kind, tag, range, len-of) to canonical text.
% -spec xa_air_fmt_fact(any()) -> string().
xa_air_fmt_fact(F) ->
    case is_list(F) of
        true -> xa_air_sym_repr(F);
        false -> case (is_list(F) andalso F =/= []) of
            true -> Hd = al_car(F),
            case (Hd =:= "kind") of
                true -> ("(kind " ++ (xa_air_sym_repr(al_nth(1, F)) ++ ")"));
                false -> case (Hd =:= "tag") of
                    true -> ("(tag " ++ (number_to_string(al_nth(1, F)) ++ ")"));
                    false -> case (Hd =:= "range") of
                        true -> xa_cat5("(range ", number_to_string(al_nth(1, F)), " ", number_to_string(al_nth(2, F)), ")");
                        false -> case (Hd =:= "len-of") of
                            true -> ("(len-of " ++ (xa_air_sym_repr(al_nth(1, F)) ++ ")"));
                            false -> xa_std_format_sexp(F)
                        end
                    end
                end
            end;
            false -> xa_std_format_sexp(F)
        end
    end.

%% Tail-recursively formats a list of refinement facts into printable strings.
% -spec xa_air_fmt_facts_loop(list(), xa_air_str_list()) -> xa_air_str_list().
xa_air_fmt_facts_loop(Fs, Acc) ->
    xa_air_map_list_loop(fun xa_air_fmt_fact/1, Fs, Acc).

%% Formats a function or block parameter as (name type) or (name type (facts...)).
% -spec xa_air_fmt_param(list()) -> string().
xa_air_fmt_param(P) ->
    Nm = xa_air_sym_repr(al_nth(0, P)),
    Ty = xa_air_fmt_type(al_nth(1, P)),
    Fs = al_nth(2, P),
    case (Fs =:= nil orelse Fs =:= []) of
        true -> xa_cat5("(", Nm, " ", Ty, ")");
        false -> xa_cat5("(", Nm, " ", Ty, xa_cat3(" (", xa_air_join_sp(xa_air_fmt_facts_loop(Fs, nil)), "))"))
    end.

%% Formats a parameter list as a parenthesized, space-separated sequence.
% -spec xa_air_fmt_params_loop(list(), xa_air_str_list()) -> string().
xa_air_fmt_params_loop(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> xa_cat3("(", xa_air_join_sp(lists:reverse(Acc)), ")");
        false -> xa_air_fmt_params_loop(al_cdr(Ps), al_cons(xa_air_fmt_param(al_car(Ps)), Acc))
    end.

%% Formats a function's return type list as a parenthesized, space-separated sequence.
% -spec xa_air_fmt_rets_loop(list(), xa_air_str_list()) -> string().
xa_air_fmt_rets_loop(Rs, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> xa_cat3("(", xa_air_join_sp(lists:reverse(Acc)), ")");
        false -> xa_air_fmt_rets_loop(al_cdr(Rs), al_cons(xa_air_fmt_type(al_car(Rs)), Acc))
    end.

%% Renders a float immediate as (f literal) for hex/numeric literals or (f "str") for special values.
% -spec xa_air_fmt_imm_f(string()) -> string().
xa_air_fmt_imm_f(S) ->
    case (al_truthy(xa_air_hex_imm_p(S)) orelse al_truthy(xa_std_fl_lit_p(S))) of
        true -> xa_cat3("(f ", S, ")");
        false -> xa_cat3("(f ", xa_std_escape_str(S), ")")
    end.

%% Renders a non-block-ref AIR operand (SSA var or tagged immediate) into canonical syntax.
% -spec xa_air_fmt_simple_operand(any()) -> string().
xa_air_fmt_simple_operand(Opnd) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> xa_std_format_sexp(Opnd);
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= var) of
                true -> xa_air_sym_repr(al_nth(1, Opnd));
                false -> case (Tag =:= 'imm-i') of
                    true -> xa_cat3("(i ", number_to_string(al_nth(1, Opnd)), ")");
                    false -> case (Tag =:= 'imm-f') of
                        true -> xa_air_fmt_imm_f(al_nth(1, Opnd));
                        false -> case (Tag =:= 'imm-nil') of
                            true -> "nil";
                            false -> case (Tag =:= 'imm-t') of
                                true -> "t";
                                false -> case (Tag =:= 'imm-sym') of
                                    true -> xa_cat3("(sym ", xa_air_sym_repr(al_nth(1, Opnd)), ")");
                                    false -> case (Tag =:= 'imm-str') of
                                        true -> xa_cat3("(str ", xa_std_escape_str(al_nth(1, Opnd)), ")");
                                        false -> case (Tag =:= 'imm-data') of
                                            true -> xa_cat3("(data ", xa_air_sym_repr(al_nth(1, Opnd)), ")");
                                            false -> case (Tag =:= 'imm-type') of
                                                true -> xa_cat3("(type ", xa_air_fmt_type(al_nth(1, Opnd)), ")");
                                                false -> case (Tag =:= 'imm-kind') of
                                                    true -> xa_cat3("(kind ", xa_air_sym_repr(al_nth(1, Opnd)), ")");
                                                    false -> case (Tag =:= 'imm-fact') of
                                                        true -> xa_cat3("(fact ", xa_air_fmt_fact(al_nth(1, Opnd)), ")");
                                                        false -> case (Tag =:= 'blk-ref') of
                                                            true -> error("air-print: nested blk-ref not allowed in block-ref args");
                                                            false -> xa_std_format_sexp(Opnd)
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

%% Tail-recursively formats a list of simple operands into canonical text fragments.
% -spec xa_air_fmt_simple_op_list_loop(list(), xa_air_str_list()) -> xa_air_str_list().
xa_air_fmt_simple_op_list_loop(Xs, Acc) ->
    xa_air_map_list_loop(fun xa_air_fmt_simple_operand/1, Xs, Acc).

%% Renders a block reference as a parenthesized (label args...) form (used in switch and h.case arms).
% -spec xa_air_fmt_blk_ref_list(list()) -> string().
xa_air_fmt_blk_ref_list(Br1) ->
    Bn = xa_air_sym_repr(al_nth(1, Br1)),
    Args = al_nth(2, Br1),
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_cat3("(", Bn, ")");
        false -> xa_cat4("(", Bn, " ", (xa_air_join_sp(xa_air_fmt_simple_op_list_loop(Args, nil)) ++ ")"))
    end.

%% Renders a br target as bare label when nullary or (label args...) when passing block arguments.
% -spec xa_air_fmt_blk_ref_br(list()) -> string().
xa_air_fmt_blk_ref_br(Br1) ->
    Bn = xa_air_sym_repr(al_nth(1, Br1)),
    Args = al_nth(2, Br1),
    case (Args =:= nil orelse Args =:= []) of
        true -> Bn;
        false -> xa_cat4("(", Bn, " ", (xa_air_join_sp(xa_air_fmt_simple_op_list_loop(Args, nil)) ++ ")"))
    end.

%% Renders a switch arm key as a decimal integer or canonical AIR symbol.
% -spec xa_air_fmt_sw_key(any()) -> string().
xa_air_fmt_sw_key(K) ->
    case is_number(K) of
        true -> number_to_string(K);
        false -> xa_air_sym_repr(K)
    end.

%% Renders a (sw-arm key blk-ref) entry as (key (label args...)).
% -spec xa_air_fmt_sw_arm(list()) -> string().
xa_air_fmt_sw_arm(Arm) ->
    K = xa_air_fmt_sw_key(al_nth(1, Arm)),
    Br1 = xa_air_fmt_blk_ref_list(al_nth(2, Arm)),
    xa_cat5("(", K, " ", Br1, ")").

%% Renders any instruction operand, including (blk label args...) references and sw-arm entries.
% -spec xa_air_fmt_operand(any()) -> string().
xa_air_fmt_operand(Opnd) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> xa_std_format_sexp(Opnd);
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'blk-ref') of
                true -> Bn = xa_air_sym_repr(al_nth(1, Opnd)),
                Args = al_nth(2, Opnd),
                case (Args =:= nil orelse Args =:= []) of
                    true -> xa_cat3("(blk ", Bn, ")");
                    false -> xa_cat3("(blk ", Bn, (" " ++ (xa_air_join_sp(xa_air_fmt_simple_op_list_loop(Args, nil)) ++ ")")))
                end;
                false -> case (Tag =:= 'sw-arm') of
                    true -> xa_air_fmt_sw_arm(Opnd);
                    false -> xa_air_fmt_simple_operand(Opnd)
                end
            end
    end.

%% Tail-recursively formats a list of general AIR operands into canonical strings.
% -spec xa_air_fmt_op_list_loop(list(), xa_air_str_list()) -> xa_air_str_list().
xa_air_fmt_op_list_loop(Xs, Acc) ->
    xa_air_map_list_loop(fun xa_air_fmt_operand/1, Xs, Acc).

%% Renders an attribute entry as its dedicated clause (ord/reuse/cap/eff) or generic (attr k v).
xa_air_fmt_attr(Kv) ->
    case (not ((is_list(Kv) andalso Kv =/= []) andalso al_pairp(al_cdr(Kv)))) of
        true -> xa_cat3("(attr unknown ", xa_std_format_sexp(Kv), ")");
        false ->
            K = al_nth(0, Kv),
            V = al_nth(1, Kv),
            case (K =:= "ord") of
                true -> xa_cat3(
                    "(ord ",
                    case is_list(V) of
                        true -> xa_air_sym_repr(V);
                        false -> xa_std_format_sexp(V)
                    end,
                    ")"
                );
                false -> case (K =:= "reuse") of
                    true -> case (V =:= nil orelse V =:= []) of
                        true -> "(reuse nil)";
                        false -> "(reuse t)"
                    end;
                    false -> case (K =:= "cap") of
                        true -> xa_cat3(
                            "(cap ",
                            case is_list(V) of
                                true -> xa_air_sym_repr(V);
                                false -> xa_std_format_sexp(V)
                            end,
                            ")"
                        );
                        false -> case (K =:= "eff") of
                            true -> case is_number(V) of
                                true ->
                                    Names = xa_air_eff_names(V),
                                    case (Names =:= nil orelse Names =:= []) of
                                        true -> "(eff 0)";
                                        false -> xa_cat3("(eff ", xa_air_join_sp(Names), ")")
                                    end;
                                false ->
                                    xa_cat3(
                                        "(eff ",
                                        case is_list(V) of
                                            true -> xa_air_sym_repr(V);
                                            false -> xa_std_format_sexp(V)
                                        end,
                                        ")"
                                    )
                            end;
                            false -> xa_cat5(
                                "(attr ",
                                case is_list(K) of
                                    true -> xa_air_sym_repr(K);
                                    false -> xa_std_format_sexp(K)
                                end,
                                " ",
                                xa_std_format_sexp(V),
                                ")"
                            )
                        end
                    end
                end
            end
    end.

%% Tail-recursively formats an instruction or terminator attribute list into trailing clause strings.
xa_air_fmt_attrs_clauses(Attrs, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_fmt_attrs_clauses(al_cdr(Attrs), al_cons(xa_air_fmt_attr(al_car(Attrs)), Acc))
    end.

%% Assembles trailing (facts ...), (src ...), and attribute clauses for canonical printing.
xa_air_fmt_tail_clauses(Facts, Src, Attrs) ->
    C1 = case (Facts =:= nil orelse Facts =:= []) of
        true -> nil;
        false -> [xa_cat3("(facts ", xa_air_join_sp(xa_air_fmt_facts_loop(Facts, nil)), ")")]
    end,
    C2 = case (Src =:= nil orelse Src =:= []) of
        true -> C1;
        false -> xa_append_fast(C1, [xa_cat3("(src ", number_to_string(Src), ")")])
    end,
    C3 = case (Attrs =:= nil orelse Attrs =:= []) of
        true -> C2;
        false -> xa_append_fast(C2, xa_air_fmt_attrs_clauses(Attrs, nil))
    end,
    C3.

%% Formats a single SSA destination binding as (name type).
xa_air_fmt_dst(D) ->
    xa_cat5("(", xa_air_sym_repr(al_nth(0, D)), " ", xa_air_fmt_type(al_nth(1, D)), ")").

%% Formats a multi-value SSA destination list as ((v1 t1) (v2 t2) ...).
xa_air_fmt_dsts_loop(Ds, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> xa_cat3("(", xa_air_join_sp(lists:reverse(Acc)), ")");
        false -> xa_air_fmt_dsts_loop(al_cdr(Ds), al_cons(xa_air_fmt_dst(al_car(Ds)), Acc))
    end.

%% Formats an instruction's destination list, omitting outer parens for single-result bindings.
xa_air_fmt_dsts(Ds) ->
    case al_null(al_cdr(Ds)) of
        true -> xa_air_fmt_dst(al_car(Ds));
        false -> xa_air_fmt_dsts_loop(Ds, nil)
    end.

%% Separates h.case arguments into formatted arms, the optional default block ref, and trailing operands.
xa_air_split_hcase_args(Xs, ArmsAcc, DefBlk, ExtraAcc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [lists:reverse(ArmsAcc), DefBlk, lists:reverse(ExtraAcc)];
        false ->
            X = al_car(Xs),
            case ((is_list(X) andalso X =/= []) andalso
                (al_car(X) =:= 'sw-arm') andalso
                (DefBlk =:= nil orelse DefBlk =:= []) andalso
                (ExtraAcc =:= nil orelse ExtraAcc =:= [])) of
                true -> xa_air_split_hcase_args(al_cdr(Xs), al_cons(xa_air_fmt_sw_arm(X), ArmsAcc), DefBlk, ExtraAcc);
                false -> case ((is_list(X) andalso X =/= []) andalso
                    (al_car(X) =:= 'blk-ref') andalso
                    (DefBlk =:= nil orelse DefBlk =:= []) andalso
                    (ExtraAcc =:= nil orelse ExtraAcc =:= [])) of
                    true -> xa_air_split_hcase_args(al_cdr(Xs), ArmsAcc, X, ExtraAcc);
                    false -> xa_air_split_hcase_args(al_cdr(Xs), ArmsAcc, DefBlk, al_cons(xa_air_fmt_operand(X), ExtraAcc))
                end
            end
    end.

%% Formats h.case into its canonical grouped-arms and (default ...) token sequence.
xa_air_fmt_hcase_parts(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> ["h.case"];
        false ->
            Vstr = xa_air_fmt_operand(al_car(Args)),
            Hc = xa_air_split_hcase_args(al_cdr(Args), nil, nil, nil),
            Arms = al_nth(0, Hc),
            DefBlk = al_nth(1, Hc),
            Extras = al_nth(2, Hc),
            ArmsStr = xa_cat3("(", xa_air_join_sp(Arms), ")"),
            P1 = ["h.case", Vstr, ArmsStr],
            P2 = case (DefBlk =:= nil orelse DefBlk =:= []) of
                true -> P1;
                false -> xa_append_fast(P1, [xa_cat3("(default ", xa_air_fmt_blk_ref_list(DefBlk), ")")])
            end,
            xa_append_fast(P2, Extras)
    end.

%% Renders the (op args...) RHS expression of an assignment instruction, special-casing h.case.
xa_air_fmt_call_str(Op, Args) ->
    case (Op =:= "h.case") of
        true -> xa_cat3("(", xa_air_join_sp(xa_air_fmt_hcase_parts(Args)), ")");
        false ->
            Sop = xa_air_sym_repr(Op),
            case (Args =:= nil orelse Args =:= []) of
                true -> xa_cat3("(", Sop, ")");
                false -> xa_cat5("(", Sop, " ", xa_air_join_sp(xa_air_fmt_op_list_loop(Args, nil)), ")")
            end
    end.

%% Renders a single AIR instruction line (assignment or void form) with 6-space indentation and clauses.
xa_air_fmt_inst(Ins) ->
    Dsts = xa_air_inst_dsts(Ins),
    Op = xa_air_inst_op(Ins),
    Args = xa_air_inst_args(Ins),
    Facts = xa_air_inst_facts(Ins),
    Src = xa_air_inst_src(Ins),
    Attrs = xa_air_inst_attrs(Ins),
    Clauses = xa_air_fmt_tail_clauses(Facts, Src, Attrs),
    case (Dsts =:= nil orelse Dsts =:= []) of
        true ->
            BaseParts = case (Op =:= "h.case") of
                true -> xa_air_fmt_hcase_parts(Args);
                false -> al_cons(xa_air_sym_repr(Op), xa_air_fmt_op_list_loop(Args, nil))
            end,
            Parts = xa_append_fast(BaseParts, Clauses),
            xa_cat3("      (", xa_air_join_sp(Parts), ")");
        false ->
            Dstr = xa_air_fmt_dsts(Dsts),
            Cstr = xa_air_fmt_call_str(Op, Args),
            case (Clauses =:= nil orelse Clauses =:= []) of
                true -> xa_cat5("      (= ", Dstr, " ", Cstr, ")");
                false -> xa_cat5("      (= ", Dstr, (" " ++ Cstr), (" " ++ xa_air_join_sp(Clauses)), ")")
            end
    end.

%% Splits a switch terminator's argument tail into formatted arms and the final default block ref.
xa_air_fmt_switch_arms(Xs, ArmsAcc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [lists:reverse(ArmsAcc)];
        false -> case al_null(al_cdr(Xs)) of
            true -> al_cons(lists:reverse(ArmsAcc), al_car(Xs));
            false -> xa_air_fmt_switch_arms(al_cdr(Xs), al_cons(xa_air_fmt_sw_arm(al_car(Xs)), ArmsAcc))
        end
    end.

%% Renders a block's terminator line with canonical syntax for jump, br, switch, and general terminators.
xa_air_fmt_term(Tm) ->
    Op = xa_air_term_op(Tm),
    Args = xa_air_term_args(Tm),
    Src = xa_air_term_src(Tm),
    Attrs = xa_air_term_attrs(Tm),
    Clauses = xa_air_fmt_tail_clauses(nil, Src, Attrs),
    Core = case ((Op =:= "jump") andalso
        (is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_car(Args)) andalso
        (al_car(al_car(Args)) =:= 'blk-ref')) of
        true -> Br1 = al_car(Args),
        Bn = xa_air_sym_repr(al_nth(1, Br1)),
        Bargs = al_nth(2, Br1),
        ["jump" | al_cons(Bn, xa_air_fmt_simple_op_list_loop(Bargs, nil))];
        false -> case ((Op =:= "br") andalso (xa_list_len(Args) =:= 3)) of
            true -> [
                "br",
                xa_air_fmt_operand(al_nth(0, Args)),
                xa_air_fmt_blk_ref_br(al_nth(1, Args)),
                xa_air_fmt_blk_ref_br(al_nth(2, Args))
            ];
            false -> case ((Op =:= "switch") andalso (xa_list_len(Args) >= 2)) of
                true -> Vstr = xa_air_fmt_operand(al_car(Args)),
                Sa = xa_air_fmt_switch_arms(al_cdr(Args), nil),
                ArmsStr = xa_cat3("(", xa_air_join_sp(al_car(Sa)), ")"),
                DefStr = xa_cat3("(default ", xa_air_fmt_blk_ref_list(al_cdr(Sa)), ")"),
                ["switch", Vstr, ArmsStr, DefStr];
                false -> al_cons(xa_air_sym_repr(Op), xa_air_fmt_op_list_loop(Args, nil))
            end
        end
    end,
    xa_cat3("      (", xa_air_join_sp(xa_append_fast(Core, Clauses)), ")").

%% Tail-recursively formats a list of attribute symbol names using canonical escaping.
xa_air_fmt_sym_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_fmt_sym_list(al_cdr(Xs), al_cons(xa_air_sym_repr(al_car(Xs)), Acc))
    end.

%% Appends all formatted instructions of a basic block onto a reversed string accumulator.
xa_air_fmt_blk_insts(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_fmt_blk_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                ["\n" | al_cons(xa_air_fmt_inst(al_at(Insts, I)), Acc)]
            )
    end.

%% Appends a formatted (block ...) form (header, attrs, instructions, terminator) onto a reversed accumulator.
xa_air_fmt_block(Blk, Acc) ->
    Bname = xa_air_sym_repr(xa_air_blk_name(Blk)),
    Pstr = xa_air_fmt_params_loop(xa_air_blk_params(Blk), nil),
    Attrs = xa_air_blk_attrs(Blk),
    Insts = xa_air_blk_insts(Blk),
    Term = xa_air_blk_term(Blk),
    Acc1 = ["\n" | al_cons(xa_cat4("    (block ", Bname, " ", Pstr), Acc)],
    Acc2 = case (Attrs =:= nil orelse Attrs =:= []) of
        true -> Acc1;
        false -> ["\n" | al_cons(xa_cat3("      (attrs ", xa_air_join_sp(xa_air_fmt_sym_list(Attrs, nil)), ")"), Acc1)]
    end,
    Acc3 = xa_air_fmt_blk_insts(Insts, 0, al_len(Insts), Acc2),
    Acc4 = [")" | al_cons(xa_air_fmt_term(Term), Acc3)],
    Acc4.

%% Appends all formatted basic blocks of a function onto a reversed string accumulator.
xa_air_fmt_fn_blocks(Blocks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_fmt_fn_blocks(
                Blocks,
                al_wrap((I + 1)),
                N,
                xa_air_fmt_block(al_at(Blocks, I), al_cons("\n", Acc))
            )
    end.

%% Formats non-effects/non-caps function attributes for inclusion in a function's (attrs ...) clause.
xa_air_fmt_fn_extra_attrs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            xa_air_fmt_fn_extra_attrs(
                al_cdr(Xs),
                al_cons(case is_list(X) of
                    true -> xa_air_sym_repr(X);
                    false -> xa_std_format_sexp(X)
                end, Acc)
            )
    end.

%% Collects formatted (effects ...), (caps ...), and extra attribute entries for a function header.
xa_air_fmt_fn_attrs(Fn) ->
    Effs = xa_air_fn_effects(Fn),
    Caps = xa_air_fn_caps(Fn),
    Extra = xa_air_fn_attrs(Fn),
    P1 = case (Effs =:= 0) of
        true -> nil;
        false -> [xa_cat3("(effects ", xa_air_join_sp(xa_air_eff_names(Effs)), ")")]
    end,
    P2 = case (Caps =:= 0) of
        true -> P1;
        false -> xa_append_fast(P1, [xa_cat3("(caps ", xa_air_join_sp(xa_air_cap_names(Caps)), ")")])
    end,
    P3 = case (Extra =:= nil orelse Extra =:= []) of
        true -> P2;
        false -> xa_append_fast(P2, xa_air_fmt_fn_extra_attrs(Extra, nil))
    end,
    P3.

%% Appends a complete formatted (func ...) definition onto a reversed string accumulator.
xa_air_fmt_fn_into(Fn, Acc) ->
    Fname = xa_air_sym_repr(xa_air_fn_name(Fn)),
    Pstr = xa_air_fmt_params_loop(xa_air_fn_params(Fn), nil),
    Rstr = xa_air_fmt_rets_loop(xa_air_fn_rets(Fn), nil),
    Fattrs = xa_air_fmt_fn_attrs(Fn),
    Blocks = xa_air_fn_blocks(Fn),
    Hdr = xa_cat5("  (func ", Fname, " ", Pstr, (" -> " ++ Rstr)),
    Acc1 = al_cons(Hdr, Acc),
    _Th1 = case (Fattrs =:= nil orelse Fattrs =:= []) of
        true -> Acc1;
        false -> [xa_cat3("    (attrs ", xa_air_join_sp(Fattrs), ")") | al_cons("\n", Acc1)]
    end,
    _Th2 = xa_air_fmt_fn_blocks(Blocks, 0, al_len(Blocks), _Th1),
    al_cons(")", _Th2).

%% Renders a single air-fn record to a canonical S-expression string.
xa_air_print_fn(Fn) ->
    xa_join_rev(xa_air_fmt_fn_into(Fn, nil)).

%% Appends all formatted (data ...) declarations of a module onto a reversed string accumulator.
xa_air_fmt_mod_data(Ds, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Acc;
        false ->
            D = al_car(Ds),
            Line = xa_cat5(
                "  (data ",
                xa_air_sym_repr(al_nth(0, D)),
                " ",
                xa_air_sym_repr(al_nth(1, D)),
                (" " ++ (xa_std_format_sexp(al_nth(2, D)) ++ ")"))
            ),
            xa_air_fmt_mod_data(al_cdr(Ds), [Line | al_cons("\n", Acc)])
    end.

%% Appends all formatted (func ...) definitions of a module onto a reversed string accumulator.
xa_air_fmt_mod_funcs(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false -> xa_air_fmt_mod_funcs(al_cdr(Fns), xa_air_fmt_fn_into(al_car(Fns), al_cons("\n", Acc)))
    end.

%% Renders a complete air-mod record to a canonical round-trippable S-expression string.
xa_air_print_mod(Mod) ->
    Mname = xa_air_sym_repr(xa_air_mod_name(Mod)),
    Attrs = xa_air_mod_attrs(Mod),
    Data = xa_air_mod_data(Mod),
    Funcs = xa_air_mod_funcs(Mod),
    Acc0 = [("(air-module " ++ Mname)],
    _Th1 = case (Attrs =:= nil orelse Attrs =:= []) of
        true -> Acc0;
        false -> [xa_cat3("  (attrs ", xa_air_join_sp(xa_air_fmt_sym_list(Attrs, nil)), ")") | al_cons("\n", Acc0)]
    end,
    _Th2 = xa_air_fmt_mod_data(Data, _Th1),
    _Th3 = xa_air_fmt_mod_funcs(Funcs, _Th2),
    _Th4 = al_cons(")", _Th3),
    xa_join_rev(_Th4).

%% Formats a verifier diagnostic prefixed with [AIR verify], function name, optional block, and src span.
% -spec xa_air_v_err_fmt(any(), any(), any(), string()) -> string().
xa_air_v_err_fmt(FnName, BlkName, Src, Msg) ->
    P0 = ("[AIR verify] " ++ al_str(FnName)),
    P1 = case (BlkName =:= nil orelse BlkName =:= []) of
        true -> P0;
        false -> xa_cat4(P0, " (", al_str(BlkName), ")")
    end,
    P2 = case (Src =:= nil orelse Src =:= []) of
        true -> P1;
        false -> xa_cat4(P1, " (src ", al_str(Src), ")")
    end,
    xa_cat3(P2, ": ", Msg).

%% Prepends a formatted AIR verifier diagnostic message to the accumulated error list.
% -spec xa_air_v_push_err(xa_air_str_list(), any(), any(), any(), string()) -> xa_air_str_list().
xa_air_v_push_err(Errs, FnName, BlkName, Src, Msg) ->
    al_cons(xa_air_v_err_fmt(FnName, BlkName, Src, Msg), Errs).

%% Returns the number of basic blocks whether stored as a vector or a plain list.
% -spec xa_air_v_nblks(any()) -> integer().
xa_air_v_nblks(Blocks) ->
    case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> xa_list_len(Blocks)
    end.

%% Indexes the i-th basic block in the compiler's vector representation or in a list fixture.
% -spec xa_air_v_blk_at(any(), integer()) -> any().
xa_air_v_blk_at(Blocks, I) ->
    case (is_list(Blocks) andalso Blocks =/= []) of
        true -> al_nth(I, Blocks);
        false -> case (Blocks =:= nil orelse Blocks =:= []) of
            true -> nil;
            false -> al_at(Blocks, I)
        end
    end.

%% Returns the instruction count of a block whether stored as a vector or a list.
% -spec xa_air_v_ninsts(any()) -> integer().
xa_air_v_ninsts(Insts) ->
    case (is_tuple(Insts) andalso element(1, Insts) =:= al_vec) of
        true -> al_len(Insts);
        false -> xa_list_len(Insts)
    end.

%% Indexes the i-th instruction in the compiler's vector representation or in a list fixture.
% -spec xa_air_v_inst_at(any(), integer()) -> any().
xa_air_v_inst_at(Insts, I) ->
    case (is_list(Insts) andalso Insts =/= []) of
        true -> al_nth(I, Insts);
        false -> case (Insts =:= nil orelse Insts =:= []) of
            true -> nil;
            false -> al_at(Insts, I)
        end
    end.

%% Safely extracts the SSA name from a (name type [facts]) parameter entry.
xa_air_v_param_name(P) ->
    case (is_list(P) andalso P =/= []) of
        true -> al_car(P);
        false -> nil
    end.

%% Safely extracts the AIR type from a parameter entry.
xa_air_v_param_type(P) ->
    case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P))) of
        true -> al_nth(1, P);
        false -> nil
    end.

%% Safely extracts the refinement fact list from a parameter entry.
xa_air_v_param_facts(P) ->
    case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
        true -> al_nth(2, P);
        false -> nil
    end.

%% Safely extracts the SSA variable name from a (name type) instruction destination.
xa_air_v_dst_name(D) ->
    case (is_list(D) andalso D =/= []) of
        true -> al_car(D);
        false -> nil
    end.

%% Safely extracts the AIR type from a (name type) instruction destination.
xa_air_v_dst_type(D) ->
    case ((is_list(D) andalso D =/= []) andalso al_pairp(al_cdr(D))) of
        true -> al_nth(1, D);
        false -> nil
    end.

%% Safely extracts the leading tag symbol (var, imm-i, blk-ref, etc.) from a parsed operand.
xa_air_v_op_tag(Op) ->
    case (is_list(Op) andalso Op =/= []) of
        true -> al_car(Op);
        false -> nil
    end.

%% Reads the first payload field, returning nil on a short or malformed operand.
xa_air_v_op_arg1(Op) ->
    al_nth(1, Op).

%% Reads the second payload field, returning nil on a short or malformed operand.
xa_air_v_op_arg2(Op) ->
    al_nth(2, Op).

%% Linearly tests whether a value is equal to any element of a list.
% -spec xa_air_v_in_list_p(A, list(A)) -> boolean().
xa_air_v_in_list_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xa_air_v_in_list_p(X, al_cdr(Xs))
        end
    end.

%% Tail-recursively deduplicates a list of integer block IDs while preserving first-seen order.
% -spec xa_air_v_dedup_ints_loop(xa_air_int_list(), any(), xa_air_int_list()) -> xa_air_int_list().
xa_air_v_dedup_ints_loop(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            case (not al_truthy(xa_sb_has_p(X, Seen))) of
                true -> xa_air_v_dedup_ints_loop(al_cdr(Xs), xa_sb_put(X, true, Seen), al_cons(X, Acc));
                false -> xa_air_v_dedup_ints_loop(al_cdr(Xs), Seen, Acc)
            end
    end.

%% Removes duplicate integer IDs from a list while preserving order.
% -spec xa_air_v_dedup_ints(xa_air_int_list()) -> xa_air_int_list().
xa_air_v_dedup_ints(Xs) ->
    xa_air_v_dedup_ints_loop(Xs, nil, nil).

%% Tests bare tags and pair heads without formatting the whole pair for a normal tag key.
% -spec xa_air_v_has_tag_p(list(), string()) -> boolean().
xa_air_v_has_tag_p(Items, Key) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false ->
            It = al_car(Items),
            case al_truthy(case (is_list(It) andalso It =/= []) of
                true ->
                    case (al_str(al_car(It)) =:= Key) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (al_truthy(string_eq_at(Key, 0, "(")) orelse al_truthy(string_eq_at(Key, 0, "'"))) of
                                true ->
                                    (al_str(It) =:= Key);
                                false -> nil
                            end
                    end;
                false -> (al_str(It) =:= Key)
            end) of
                true -> true;
                false -> xa_air_v_has_tag_p(al_cdr(Items), Key)
            end
    end.

%% Looks up a (key val) pair in an attribute or fact list, returning (t . val) or nil.
% -spec xa_air_v_get_tag_val(list(), string()) -> any().
xa_air_v_get_tag_val(Items, Key) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false ->
            It = al_car(Items),
            Tail = case (is_list(It) andalso It =/= []) of
                true -> al_cdr(It);
                false -> nil
            end,
            case ((is_list(Tail) andalso Tail =/= []) andalso (al_str(al_car(It)) =:= Key)) of
                true -> al_cons(true, al_car(Tail));
                false -> xa_air_v_get_tag_val(al_cdr(Items), Key)
            end
    end.

%% Counts how many (key ...) pair entries in a list match a given tag name.
% -spec xa_air_v_count_tag(list(), string(), integer()) -> integer().
xa_air_v_count_tag(Items, Key, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            It = al_car(Items),
            case ((is_list(It) andalso It =/= []) andalso (al_str(al_car(It)) =:= Key)) of
                true -> xa_air_v_count_tag(al_cdr(Items), Key, al_wrap((Acc + 1)));
                false -> xa_air_v_count_tag(al_cdr(Items), Key, Acc)
            end
    end.

%% Tests whether an attribute list contains a given attribute key.
% -spec xa_air_v_has_attr_p(list(), string()) -> boolean().
xa_air_v_has_attr_p(Attrs, Key) ->
    xa_air_v_has_tag_p(Attrs, Key).

%% Retrieves the value associated with a key in an attribute list as (t . val) or nil.
% -spec xa_air_v_get_attr(list(), string()) -> any().
xa_air_v_get_attr(Attrs, Key) ->
    xa_air_v_get_tag_val(Attrs, Key).

%% Tests whether a refinement fact list contains a given fact name.
% -spec xa_air_v_has_fact_p(list(), string()) -> boolean().
xa_air_v_has_fact_p(Facts, Fname) ->
    xa_air_v_has_tag_p(Facts, Fname).

%% Retrieves the payload of a structured refinement fact as (t . val) or nil.
% -spec xa_air_v_get_fact(list(), string()) -> any().
xa_air_v_get_fact(Facts, Fname) ->
    xa_air_v_get_tag_val(Facts, Fname).

%% Removes a key from a map-backed verifier set, treating nil as the empty set.
xa_air_v_set_del(K, M) ->
    case (M =:= nil orelse M =:= []) of
        true -> nil;
        false -> maps:remove(K, M)
    end.

%% Removes all block parameter SSA names from a map set (killing block-entry definitions).
xa_air_v_set_del_params(Params, M) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> M;
        false -> xa_air_v_set_del_params(al_cdr(Params), xa_air_v_set_del(xa_air_v_param_name(al_car(Params)), M))
    end.

%% Removes all instruction destination SSA names from a map set (killing instruction definitions).
xa_air_v_set_del_dsts(Dsts, M) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> M;
        false -> xa_air_v_set_del_dsts(al_cdr(Dsts), xa_air_v_set_del(xa_air_v_dst_name(al_car(Dsts)), M))
    end.

%% Merges keys from the first map into an accumulator map during verifier set union.
xa_air_v_set_union_loop(Keys, M1, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            H = xa_sb_get(K, M1),
            case (H =:= nil orelse H =:= []) of
                true -> xa_air_v_set_union_loop(al_cdr(Keys), M1, Acc);
                false -> xa_air_v_set_union_loop(al_cdr(Keys), M1, xa_sb_put(K, al_cdr(H), Acc))
            end
    end.

%% Inserts only keys absent from the accumulator map so first-map values win on union.
xa_air_v_set_union_missing_loop(Keys, M2, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            case al_truthy(xa_sb_has_p(K, Acc)) of
                true -> xa_air_v_set_union_missing_loop(al_cdr(Keys), M2, Acc);
                false ->
                    H = xa_sb_get(K, M2),
                    case (H =:= nil orelse H =:= []) of
                        true -> xa_air_v_set_union_missing_loop(al_cdr(Keys), M2, Acc);
                        false -> xa_air_v_set_union_missing_loop(al_cdr(Keys), M2, xa_sb_put(K, al_cdr(H), Acc))
                    end
            end
    end.

%% Computes the union of two map-backed verifier sets, scanning the smaller map for speed.
xa_air_v_set_union(M1, M2, OrderedKeys) ->
    case ((M1 =:= nil orelse M1 =:= []) orelse (al_len(M1) =:= 0)) of
        true -> case (M2 =:= nil orelse M2 =:= []) of
            true -> #{};
            false -> M2
        end;
        false -> case ((M2 =:= nil orelse M2 =:= []) orelse (al_len(M2) =:= 0)) of
            true -> M1;
            false -> case (al_len(M1) =< al_len(M2)) of
                true -> xa_air_v_set_union_loop(maps:keys(M1), M1, M2);
                false -> xa_air_v_set_union_missing_loop(maps:keys(M2), M2, M1)
            end
        end
    end.

%% Retains keys present in both maps while keeping values from the first map.
xa_air_v_set_inter_loop(Keys, M1, M2, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            H1 = xa_sb_get(K, M1),
            case ((not (H1 =:= nil orelse H1 =:= [])) andalso al_truthy(xa_sb_has_p(K, M2))) of
                true -> xa_air_v_set_inter_loop(al_cdr(Keys), M1, M2, xa_sb_put(K, al_cdr(H1), Acc));
                false -> xa_air_v_set_inter_loop(al_cdr(Keys), M1, M2, Acc)
            end
    end.

%% Computes the intersection of two map-backed verifier sets by scanning the smaller map.
xa_air_v_set_inter(M1, M2, OrderedKeys) ->
    case ((M1 =:= nil orelse M1 =:= []) orelse (al_len(M1) =:= 0)) of
        true -> #{};
        false -> case ((M2 =:= nil orelse M2 =:= []) orelse (al_len(M2) =:= 0)) of
            true -> #{};
            false -> case (al_len(M1) =< al_len(M2)) of
                true -> xa_air_v_set_inter_loop(maps:keys(M1), M1, M2, #{});
                false -> xa_air_v_set_inter_loop(maps:keys(M2), M1, M2, #{})
            end
        end
    end.

%% Checks whether every key present in the first map also exists in the second.
xa_air_v_set_subset_loop(Keys, M1, M2) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> true;
        false ->
            K = al_car(Keys),
            case (al_truthy(xa_sb_has_p(K, M1)) andalso (not al_truthy(xa_sb_has_p(K, M2)))) of
                true -> nil;
                false -> xa_air_v_set_subset_loop(al_cdr(Keys), M1, M2)
            end
    end.

%% Tests set equality between two map-backed sets via cardinality and key containment.
xa_air_v_set_eq_p(M1, M2, OrderedKeys) ->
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
            false -> xa_air_v_set_subset_loop(maps:keys(M1), M1, M2)
        end
    end.

%% True when `new`, the xa-air-v-set-union of the set `old` (nil for empty) with another set, has more members than
%% `old`: a union contains `old`, so equal sizes mean equal sets and no key scan is needed.
xa_air_v_set_grew_p(Old, New) ->
    (not (case (Old =:= nil orelse Old =:= []) of
    true -> 0;
    false -> al_len(Old)
end =:= case (New =:= nil orelse New =:= []) of
    true -> 0;
    false -> al_len(New)
end)).

%% Pushes a block ID onto a dataflow worklist if not already queued, updating the membership map.
xa_air_v_wl_push(B, Wl, InWl) ->
    case (not al_truthy(xa_sb_has_p(B, InWl))) of
        true -> al_cons(al_cons(B, Wl), xa_sb_put(B, true, InWl));
        false -> al_cons(Wl, InWl)
    end.

%% Enqueues a list of block IDs onto a deduplicated dataflow worklist.
xa_air_v_wl_push_list(Bs, Wl, InWl) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> al_cons(Wl, InWl);
        false ->
            P = xa_air_v_wl_push(al_car(Bs), Wl, InWl),
            xa_air_v_wl_push_list(al_cdr(Bs), al_car(P), al_cdr(P))
    end.

%% Initializes a deduplicated dataflow worklist and membership map from an ordered block list.
xa_air_v_wl_init_loop(Bs, Wl, InWl) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> al_cons(lists:reverse(Wl), InWl);
        false ->
            B = al_car(Bs),
            case (not al_truthy(xa_sb_has_p(B, InWl))) of
                true -> xa_air_v_wl_init_loop(al_cdr(Bs), al_cons(B, Wl), xa_sb_put(B, true, InWl));
                false -> xa_air_v_wl_init_loop(al_cdr(Bs), Wl, InWl)
            end
    end.

%% Records unique SSA destination names of an instruction into a seen-set and ordered list.
xa_air_v_collect_all_vars_dsts(Dsts, Seen, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> al_cons(Seen, Acc);
        false ->
            Nm = xa_air_v_dst_name(al_car(Dsts)),
            case (not al_truthy(xa_sb_has_p(Nm, Seen))) of
                true -> xa_air_v_collect_all_vars_dsts(al_cdr(Dsts), xa_sb_put(Nm, true, Seen), al_cons(Nm, Acc));
                false -> xa_air_v_collect_all_vars_dsts(al_cdr(Dsts), Seen, Acc)
            end
    end.

%% Records unique SSA parameter names into a seen-set and ordered list.
xa_air_v_collect_all_vars_params(Params, Seen, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> al_cons(Seen, Acc);
        false ->
            Nm = xa_air_v_param_name(al_car(Params)),
            case (not al_truthy(xa_sb_has_p(Nm, Seen))) of
                true -> xa_air_v_collect_all_vars_params(al_cdr(Params), xa_sb_put(Nm, true, Seen), al_cons(Nm, Acc));
                false -> xa_air_v_collect_all_vars_params(al_cdr(Params), Seen, Acc)
            end
    end.

%% Collects unique SSA variable names defined across a block's instruction array.
xa_air_v_collect_all_vars_insts(Insts, I, N, Seen, Acc) ->
    case (I >= N) of
        true -> al_cons(Seen, Acc);
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Res = xa_air_v_collect_all_vars_dsts(xa_air_inst_dsts(Inst), Seen, Acc),
            xa_air_v_collect_all_vars_insts(Insts, al_wrap((I + 1)), N, al_car(Res), al_cdr(Res))
    end.

%% Collects all SSA variable names defined across every block when valord is not pre-populated.
xa_air_v_collect_all_vars_blks(Blocks, B, Nb, Seen, Acc) ->
    case (B >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            R1 = xa_air_v_collect_all_vars_params(xa_air_blk_params(Blk), Seen, Acc),
            Insts = xa_air_blk_insts(Blk),
            R2 = xa_air_v_collect_all_vars_insts(Insts, 0, xa_air_v_ninsts(Insts), al_car(R1), al_cdr(R1)),
            xa_air_v_collect_all_vars_blks(Blocks, al_wrap((B + 1)), Nb, al_car(R2), al_cdr(R2))
    end.

%% Returns the function's canonical SSA variable order, scanning blocks if valord is absent.
xa_air_v_ordered_vars(Fn) ->
    Vo = xa_air_fn_valord(Fn),
    case (not (Vo =:= nil orelse Vo =:= [])) of
        true -> Vo;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            xa_air_v_collect_all_vars_blks(Blocks, 0, xa_air_v_nblks(Blocks), nil, nil)
    end.

%% Looks up an SSA variable's metadata tuple (vid ty facts blk idx op) in valtbl (nil when absent or without a table).
xa_air_v_val_entry(Vname, Valtbl) ->
    case (Valtbl =:= nil orelse Valtbl =:= []) of
        true -> nil;
        false -> maps:get(Vname, Valtbl, nil)
    end.

%% Looks up an SSA variable's declared AIR type from valtbl; nth already handles an absent entry.
xa_air_v_val_type(Vname, Valtbl) ->
    al_nth(1, case (Valtbl =:= nil orelse Valtbl =:= []) of
    true -> nil;
    false -> maps:get(Vname, Valtbl, nil)
end).

%% Looks up an SSA variable's declared refinement facts from valtbl.
xa_air_v_val_facts(Vname, Valtbl) ->
    al_nth(2, case (Valtbl =:= nil orelse Valtbl =:= []) of
    true -> nil;
    false -> maps:get(Vname, Valtbl, nil)
end).

%% Infers an operand's AIR type from valtbl for SSA vars or from immediate literal tags.
xa_air_v_op_type(Op, Valtbl) ->
    Tag = xa_air_v_op_tag(Op),
    case (Tag =:= var) of
        true -> xa_air_v_val_type(xa_air_v_op_arg1(Op), Valtbl);
        false -> case (Tag =:= 'imm-i') of
            true -> "i64";
            false -> case (Tag =:= 'imm-f') of
                true -> "f64";
                false -> case (Tag =:= 'imm-nil') of
                    true -> "val";
                    false -> case (Tag =:= 'imm-t') of
                        true -> "val";
                        false -> case (Tag =:= 'imm-sym') of
                            true -> "val";
                            false -> case (Tag =:= 'imm-str') of
                                true -> "val";
                                false -> case (Tag =:= 'imm-data') of
                                    true -> "val";
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Tests whether a non-nil AIR type equals a given scalar type name.
xa_air_v_type_is_p(Ty, Name) ->
    ((not (Ty =:= nil orelse Ty =:= [])) andalso (al_str(Ty) =:= Name)).

%% Checks whether a static data kind represents a tagged heap `val` constant.
xa_air_v_data_kind_val_p(Kind) ->
    ((Kind =:= "string") orelse
        (Kind =:= "bytes") orelse
        (Kind =:= "symbol") orelse
        (Kind =:= "bigint") orelse
        (Kind =:= "u8-vec") orelse
        (Kind =:= "i32-vec") orelse
        (Kind =:= "i64-vec") orelse
        (Kind =:= "pair") orelse
        (Kind =:= "vec") orelse
        (Kind =:= "map")).

%% Checks whether an operand evaluates to a tagged `val`, resolving `imm-data` via the module data-kind map.
xa_air_v_op_is_val_p(Op, Valtbl, DataMap) ->
    case (xa_air_v_op_tag(Op) =:= 'imm-data') of
        true ->
            Kind = xa_sb_get_val(xa_air_v_op_arg1(Op), DataMap),
            xa_air_v_data_kind_val_p(Kind);
        false -> xa_air_v_type_is_p(xa_air_v_op_type(Op, Valtbl), "val")
    end.

%% Tests whether a type is one of the unboxed raw integer types (i8, i16, i32, i64).
xa_air_v_raw_int_type_p(Ty) ->
    S = case is_list(Ty) of
        true -> Ty;
        false -> case is_atom(Ty) of
            true -> al_str(Ty);
            false -> ""
        end
    end,
    ((S =:= "i64") orelse (S =:= "i32") orelse (S =:= "i16") orelse (S =:= "i8")).

%% Tests whether a type is an unboxed scalar float type (f32 or f64).
xa_air_v_float_type_p(Ty) ->
    S = case is_list(Ty) of
        true -> Ty;
        false -> case is_atom(Ty) of
            true -> al_str(Ty);
            false -> ""
        end
    end,
    ((S =:= "f64") orelse (S =:= "f32")).

%% Tests whether a type is a structured (vec elem lanes) SIMD vector type.
xa_air_v_vec_type_p(Ty) ->
    ((is_list(Ty) andalso Ty =/= []) andalso
        (al_car(Ty) =:= vec) andalso
        al_pairp(al_cdr(Ty)) andalso
        al_pairp(al_cdr(al_cdr(Ty)))).

%% Whether a `v.extract` sub-vector result is 4, 8 or 16 bytes (the part sizes both backends move as one unit).
xa_air_v_extract_part_bytes_ok_p(Vty) ->
    Ety = al_str(al_nth(1, Vty)),
    Eb = case ((Ety =:= "i8") orelse (Ety =:= "u8")) of
        true -> 1;
        false -> case (Ety =:= "i16") of
            true -> 2;
            false -> case ((Ety =:= "i32") orelse (Ety =:= "f32")) of
                true -> 4;
                false -> 8
            end
        end
    end,
    Nb = (Eb * al_nth(2, Vty)),
    ((Nb == 4) orelse (Nb == 8) orelse (Nb == 16)).

%% Tests whether a type belongs to the FP/SIMD register class (scalar float or vector).
xa_air_v_fp_type_p(Ty) ->
    case xa_air_v_float_type_p(Ty) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_v_vec_type_p(Ty)
    end.

%% Enforces the ABI limit of at most 8 GPR-class and 8 FP-class multi-value returns.
xa_air_v_check_mv_counts(Gcnt, Fcnt, Ctx, FnName, BlkName, Src, Errs) ->
    E1 = case (Gcnt > 8) of
        true ->
            xa_air_v_push_err(
                Errs,
                FnName,
                BlkName,
                Src,
                xa_cat4(Ctx, " exceeds max 8 GPR-class return values (got ", al_str(Gcnt), ")")
            );
        false -> Errs
    end,
    case (Fcnt > 8) of
        true ->
            xa_air_v_push_err(
                E1,
                FnName,
                BlkName,
                Src,
                xa_cat4(Ctx, " exceeds max 8 FP-class return values (got ", al_str(Fcnt), ")")
            );
        false -> E1
    end.

%% Tallies GPR-class vs. FP-class return slots across a function's return type signature.
xa_air_v_count_mv_types(Tys, Gcnt, Fcnt) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> al_cons(Gcnt, Fcnt);
        false -> case al_truthy(xa_air_v_fp_type_p(al_car(Tys))) of
            true -> xa_air_v_count_mv_types(al_cdr(Tys), Gcnt, al_wrap((Fcnt + 1)));
            false -> xa_air_v_count_mv_types(al_cdr(Tys), al_wrap((Gcnt + 1)), Fcnt)
        end
    end.

%% Tallies GPR-class vs. FP-class return slots across the operands of a ret terminator.
xa_air_v_count_mv_ops(Ops, Valtbl, Gcnt, Fcnt) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> al_cons(Gcnt, Fcnt);
        false ->
            Ty = xa_air_v_op_type(al_car(Ops), Valtbl),
            case al_truthy(xa_air_v_fp_type_p(Ty)) of
                true -> xa_air_v_count_mv_ops(al_cdr(Ops), Valtbl, Gcnt, al_wrap((Fcnt + 1)));
                false -> xa_air_v_count_mv_ops(al_cdr(Ops), Valtbl, al_wrap((Gcnt + 1)), Fcnt)
            end
    end.

%% Tallies GPR-class vs. FP-class return slots across the destinations of a multi-value call.
xa_air_v_count_mv_dsts(Dsts, Gcnt, Fcnt) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> al_cons(Gcnt, Fcnt);
        false ->
            Ty = xa_air_v_dst_type(al_car(Dsts)),
            case al_truthy(xa_air_v_fp_type_p(Ty)) of
                true -> xa_air_v_count_mv_dsts(al_cdr(Dsts), Gcnt, al_wrap((Fcnt + 1)));
                false -> xa_air_v_count_mv_dsts(al_cdr(Dsts), al_wrap((Gcnt + 1)), Fcnt)
            end
    end.

%% Counts overflow qwords spilled into TC extra-args beyond 6 GPR and 8 XMM parameter registers.
xa_air_v_extra_qwords_params(Params, Gidx, Fidx, Eidx) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Eidx;
        false ->
            Ty = xa_air_v_param_type(al_car(Params)),
            case al_truthy(xa_air_v_vec_type_p(Ty)) of
                true -> case (Fidx < 8) of
                    true -> xa_air_v_extra_qwords_params(al_cdr(Params), Gidx, al_wrap((Fidx + 1)), Eidx);
                    false -> xa_air_v_extra_qwords_params(al_cdr(Params), Gidx, al_wrap((Fidx + 1)), al_wrap((Eidx + 2)))
                end;
                false -> case al_truthy(xa_air_v_float_type_p(Ty)) of
                    true -> case (Fidx < 8) of
                        true -> xa_air_v_extra_qwords_params(al_cdr(Params), Gidx, al_wrap((Fidx + 1)), Eidx);
                        false -> xa_air_v_extra_qwords_params(al_cdr(Params), Gidx, al_wrap((Fidx + 1)), al_wrap((Eidx + 1)))
                    end;
                    false -> case (Gidx < 6) of
                        true -> xa_air_v_extra_qwords_params(al_cdr(Params), al_wrap((Gidx + 1)), Fidx, Eidx);
                        false -> xa_air_v_extra_qwords_params(al_cdr(Params), al_wrap((Gidx + 1)), Fidx, al_wrap((Eidx + 1)))
                    end
                end
            end
    end.

%% Counts overflow qwords needed in TC extra-args for a call site's argument operands.
xa_air_v_extra_qwords_ops(Ops, Valtbl, Gidx, Fidx, Eidx) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Eidx;
        false ->
            Ty = xa_air_v_op_type(al_car(Ops), Valtbl),
            case al_truthy(xa_air_v_vec_type_p(Ty)) of
                true -> case (Fidx < 8) of
                    true -> xa_air_v_extra_qwords_ops(al_cdr(Ops), Valtbl, Gidx, al_wrap((Fidx + 1)), Eidx);
                    false -> xa_air_v_extra_qwords_ops(al_cdr(Ops), Valtbl, Gidx, al_wrap((Fidx + 1)), al_wrap((Eidx + 2)))
                end;
                false -> case al_truthy(xa_air_v_float_type_p(Ty)) of
                    true -> case (Fidx < 8) of
                        true -> xa_air_v_extra_qwords_ops(al_cdr(Ops), Valtbl, Gidx, al_wrap((Fidx + 1)), Eidx);
                        false -> xa_air_v_extra_qwords_ops(al_cdr(Ops), Valtbl, Gidx, al_wrap((Fidx + 1)), al_wrap((Eidx + 1)))
                    end;
                    false -> case (Gidx < 6) of
                        true -> xa_air_v_extra_qwords_ops(al_cdr(Ops), Valtbl, al_wrap((Gidx + 1)), Fidx, Eidx);
                        false -> xa_air_v_extra_qwords_ops(al_cdr(Ops), Valtbl, al_wrap((Gidx + 1)), Fidx, al_wrap((Eidx + 1)))
                    end
                end
            end
    end.

%% Verifies that overflow call arguments fit within the 1024-qword TC extra-args buffer.
xa_air_v_check_extra_args(Eidx, Ctx, FnName, BlkName, Src, Errs) ->
    case (Eidx > 1024) of
        true ->
            xa_air_v_push_err(
                Errs,
                FnName,
                BlkName,
                Src,
                (Ctx ++ ": Too many call arguments (max 1030; extra-args exceeds 1024 qwords)")
            );
        false -> Errs
    end.

%% Extracts all referenced SSA variable names from operands, descending into blk-ref and sw-arm args.
xa_air_v_collect_vars_wl(Wl, Acc) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Op = al_car(Wl),
            Rem = al_cdr(Wl),
            Tag = xa_air_v_op_tag(Op),
            case (Tag =:= var) of
                true -> xa_air_v_collect_vars_wl(Rem, al_cons(xa_air_v_op_arg1(Op), Acc));
                false -> case (Tag =:= 'blk-ref') of
                    true -> xa_air_v_collect_vars_wl(xa_append_fast(xa_air_v_op_arg2(Op), Rem), Acc);
                    false -> case (Tag =:= 'sw-arm') of
                        true -> Bref = xa_air_v_op_arg2(Op),
                        case (xa_air_v_op_tag(Bref) =:= 'blk-ref') of
                            true -> xa_air_v_collect_vars_wl(xa_append_fast(xa_air_v_op_arg2(Bref), Rem), Acc);
                            false -> xa_air_v_collect_vars_wl(Rem, Acc)
                        end;
                        false -> xa_air_v_collect_vars_wl(Rem, Acc)
                    end
                end
            end
    end.

%% Returns all SSA variable names read by an instruction's operands.
xa_air_v_inst_vars(Inst) ->
    xa_air_v_collect_vars_wl(xa_air_inst_args(Inst), nil).

%% Returns all SSA variable names read by a block terminator's operands and branch arguments.
xa_air_v_term_vars(Term) ->
    xa_air_v_collect_vars_wl(xa_air_term_args(Term), nil).

%% Extracts the flags bitmask (field 5) from an xa-air-op-info descriptor.
xa_air_v_op_flags(Info) ->
    case (is_list(Info) andalso Info =/= []) of
        true ->
            T5 = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Info))))),
            case (is_list(T5) andalso T5 =/= []) of
                true -> al_car(T5);
                false -> 0
            end;
        false -> 0
    end.

%% Extracts the default effect bitmask (field 4) from an xa-air-op-info descriptor.
xa_air_v_op_eff(Info) ->
    case (is_list(Info) andalso Info =/= []) of
        true ->
            T4 = al_cdr(al_cdr(al_cdr(al_cdr(Info)))),
            case (is_list(T4) andalso T4 =/= []) of
                true -> al_car(T4);
                false -> 0
            end;
        false -> 0
    end.

%% Extracts an optional extra capability tag (field 6) from an op descriptor if present.
xa_air_v_op_extra_cap(Info) ->
    case (is_list(Info) andalso Info =/= []) of
        true ->
            T5 = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Info))))),
            case ((is_list(T5) andalso T5 =/= []) andalso al_pairp(al_cdr(T5))) of
                true -> al_car(al_cdr(T5));
                false -> nil
            end;
        false -> nil
    end.

%% Extracts the target function or runtime symbol name from the leading argument of a call op.
xa_air_v_callee_name(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false ->
            A0 = al_car(Args),
            Tag = xa_air_v_op_tag(A0),
            case ((Tag =:= 'imm-sym') orelse (Tag =:= 'imm-str')) of
                true -> al_str(xa_air_v_op_arg1(A0));
                false -> case is_list(A0) of
                    true -> A0;
                    false -> case is_atom(A0) of
                        true -> al_str(A0);
                        false -> nil
                    end
                end
            end
    end.

%% Tests whether an opcode is a direct function call or tailcall (call, call.u, tailcall, tailcall.u).
xa_air_v_call_op_p(Opstr) ->
    ((Opstr =:= "call") orelse
        (Opstr =:= "call.u") orelse
        (Opstr =:= "tailcall") orelse
        (Opstr =:= "tailcall.u")).

%% Tests whether an instruction opcode is any non-tail call (call, call.u, call.clo, call.rt, call.ext, call.ext.raw, h.mv.call).
xa_air_v_any_call_op_p(Opstr) ->
    ((Opstr =:= "call") orelse
        (Opstr =:= "call.u") orelse
        (Opstr =:= "call.clo") orelse
        (Opstr =:= "call.rt") orelse
        (Opstr =:= "call.ext") orelse
        (Opstr =:= "call.ext.raw") orelse
        (Opstr =:= "h.mv.call")).

%% Tests whether a terminator opcode is any tailcall variant.
xa_air_v_tailcall_op_p(Opstr) ->
    ((Opstr =:= "tailcall") orelse
        (Opstr =:= "tailcall.u") orelse
        (Opstr =:= "tailcall.clo") orelse
        (Opstr =:= "tailcall.rt")).

%% Extracts and ORs numeric (eff ...)/(effects ...) override masks from an instruction's attributes.
xa_air_v_attr_eff_mask(Attrs, Acc, FoundP) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> al_cons(FoundP, Acc);
        false ->
            A = al_car(Attrs),
            case ((is_list(A) andalso A =/= []) andalso
                ((al_str(al_car(A)) =:= "eff") orelse (al_str(al_car(A)) =:= "effects")) andalso
                al_pairp(al_cdr(A))) of
                true ->
                    V = al_nth(1, A),
                    case is_number(V) of
                        true -> xa_air_v_attr_eff_mask(al_cdr(Attrs), (Acc bor V), true);
                        false -> xa_air_v_attr_eff_mask(al_cdr(Attrs), Acc, FoundP)
                    end;
                false -> xa_air_v_attr_eff_mask(al_cdr(Attrs), Acc, FoundP)
            end
    end.

%% Shares the safepoint rules with callers that have already decoded the opcode flags.
xa_air_v_safepoint_op_p(Inst, Opstr, Flags, FnMap, PrivP) ->
    case ((Opstr =:= "call") orelse (Opstr =:= "call.u")) of
        true -> Cname = xa_air_v_callee_name(xa_air_inst_args(Inst)),
        Callee = case (Cname =:= nil orelse Cname =:= []) of
            true -> nil;
            false -> xa_sb_get_val(Cname, FnMap)
        end,
        case (Callee =:= nil orelse Callee =:= []) of
            true -> true;
            false ->
                Ceff = xa_air_fn_effects(Callee),
                case (not (Ceff =:= nil orelse Ceff =:= [])) of
                    true ->
                        case (not ((Ceff band 28) =:= 0)) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                xa_air_v_has_attr_p(xa_air_inst_attrs(Inst), "safepoint")
                        end;
                    false -> nil
                end
        end;
        false -> case ((Opstr =:= "call.clo") orelse (Opstr =:= "h.mv.call")) of
            true -> true;
            false -> case (Opstr =:= "call.ext") of
                true -> true;
                false -> case (Opstr =:= "call.ext.raw") of
                    true -> nil;
                    false -> case (Opstr =:= "call.rt") of
                        true -> case (PrivP =:= nil orelse PrivP =:= []) of
                            true -> true;
                            false ->
                                Attrs = xa_air_inst_attrs(Inst),
                                Ng = xa_air_v_get_attr(Attrs, "nogc"),
                                (not ((not (Ng =:= nil orelse Ng =:= [])) andalso
    (not al_null(al_cdr(Ng))) andalso
    ((al_cdr(xa_air_v_attr_eff_mask(Attrs, 0, nil)) band 28) =:= 0) andalso
    al_null(xa_air_v_has_attr_p(Attrs, "safepoint"))))
                        end;
                        false -> case ((Opstr =:= "l.alloc") orelse (Opstr =:= "l.alloc.fill")) of
                            true -> true;
                            false -> ((not ((Flags band 65) =:= 0)) orelse (Opstr =:= "h.arena.exit"))
                        end
                    end
                end
            end
        end
    end.

%% Determines whether an instruction can trigger GC, honoring callee effects and privileged nogc attrs.
xa_air_v_is_safepoint_p(Inst, FnMap, PrivP) ->
    Op = xa_air_inst_op(Inst),
    xa_air_v_safepoint_op_p(Inst, al_str(Op), xa_air_v_op_flags(xa_air_op_info(Op)), FnMap, PrivP).

%% Determines whether the opcode or its attributes consume a unique operand in place.
xa_air_v_consuming_op_p(Opstr, Flags, Attrs) ->
    case (not ((Flags band 2) =:= 0)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Opstr =:= "h.vec.set.reuse") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Opstr =:= "h.map.put.reuse") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Opstr =:= "h.rev.reuse") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (not (Attrs =:= nil orelse Attrs =:= [])) of
                                        true ->
                                            begin
                                                Rattr = xa_air_v_get_attr(Attrs, "reuse"),
                                                case ((not (Rattr =:= nil orelse Rattr =:= [])) andalso (not al_null(al_cdr(Rattr)))) of
                                                    AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                    _ ->
                                                        case xa_air_v_in_list_p("reuse", Attrs) of
                                                            AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                            _ ->
                                                                xa_air_v_in_list_p(reuse, Attrs)
                                                        end
                                                end
                                            end;
                                        false -> nil
                                    end
                            end
                    end
            end
    end.

%% Determines whether an instruction consumes a unique operand in place (reuse flag, op, or attr).
xa_air_v_is_consuming_p(Inst) ->
    Op = xa_air_inst_op(Inst),
    xa_air_v_consuming_op_p(al_str(Op), xa_air_v_op_flags(xa_air_op_info(Op)), xa_air_inst_attrs(Inst)).

%% For an SSA value defined by h.refine, returns (parent-var . refined-fact) for refinement-chain walks.
xa_air_v_refine_info(Vname, Valtbl, Blocks) ->
    Ve = xa_air_v_val_entry(Vname, Valtbl),
    case (Ve =:= nil orelse Ve =:= []) of
        true -> nil;
        false ->
            DefOp = al_str(al_nth(5, Ve)),
            DefBlk = al_nth(3, Ve),
            DefIdx = al_nth(4, Ve),
            case ((DefOp =:= "h.refine") andalso (DefBlk >= 0) andalso (DefIdx >= 0)) of
                true ->
                    Blk = xa_air_v_blk_at(Blocks, DefBlk),
                    Inst = xa_air_v_inst_at(xa_air_blk_insts(Blk), DefIdx),
                    Args = xa_air_inst_args(Inst),
                    POp = case (is_list(Args) andalso Args =/= []) of
                        true -> al_car(Args);
                        false -> nil
                    end,
                    FOp = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                        true -> al_nth(1, Args);
                        false -> nil
                    end,
                    Pname = case (xa_air_v_op_tag(POp) =:= var) of
                        true -> xa_air_v_op_arg1(POp);
                        false -> nil
                    end,
                    Rfact = case (xa_air_v_op_tag(FOp) =:= 'imm-fact') of
                        true -> xa_air_v_op_arg1(FOp);
                        false -> nil
                    end,
                    al_cons(Pname, Rfact);
                false -> nil
            end
    end.

%% Walks an SSA value's h.refine chain (up to 64 steps, cycle-guarded) to fetch a structured fact by key.
xa_air_v_chain_get_fact_loop(Vname, Key, Valtbl, Blocks, Visited, Steps) ->
    case ((Vname =:= nil orelse Vname =:= []) orelse
        (Steps >= 64) orelse
        al_truthy(xa_sb_has_p(Vname, Visited))) of
        true -> nil;
        false ->
            Vf = xa_air_v_val_facts(Vname, Valtbl),
            H0 = xa_air_v_get_fact(Vf, Key),
            case (not (H0 =:= nil orelse H0 =:= [])) of
                true -> H0;
                false ->
                    Ri = xa_air_v_refine_info(Vname, Valtbl, Blocks),
                    case (Ri =:= nil orelse Ri =:= []) of
                        true -> nil;
                        false ->
                            Rf = al_cdr(Ri),
                            H1 = case (Rf =:= nil orelse Rf =:= []) of
                                true -> nil;
                                false -> xa_air_v_get_fact([Rf], Key)
                            end,
                            case (not (H1 =:= nil orelse H1 =:= [])) of
                                true -> H1;
                                false ->
                                    xa_air_v_chain_get_fact_loop(
                                        al_car(Ri),
                                        Key,
                                        Valtbl,
                                        Blocks,
                                        xa_sb_put(Vname, true, Visited),
                                        al_wrap((Steps + 1))
                                    )
                            end
                    end
            end
    end.

%% Walks an SSA value's h.refine chain to test whether a named refinement fact holds on it or an ancestor.
xa_air_v_chain_has_fact_loop(Vname, Key, Valtbl, Blocks, Visited, Steps) ->
    case ((Vname =:= nil orelse Vname =:= []) orelse
        (Steps >= 64) orelse
        al_truthy(xa_sb_has_p(Vname, Visited))) of
        true -> nil;
        false ->
            Vf = xa_air_v_val_facts(Vname, Valtbl),
            case al_truthy(xa_air_v_has_fact_p(Vf, Key)) of
                true -> true;
                false ->
                    Ri = xa_air_v_refine_info(Vname, Valtbl, Blocks),
                    case (Ri =:= nil orelse Ri =:= []) of
                        true -> nil;
                        false ->
                            Rf = al_cdr(Ri),
                            case ((not (Rf =:= nil orelse Rf =:= [])) andalso al_truthy(xa_air_v_has_fact_p([Rf], Key))) of
                                true -> true;
                                false ->
                                    xa_air_v_chain_has_fact_loop(
                                        al_car(Ri),
                                        Key,
                                        Valtbl,
                                        Blocks,
                                        xa_sb_put(Vname, true, Visited),
                                        al_wrap((Steps + 1))
                                    )
                            end
                    end
            end
    end.

%% Follows h.refine parents to test whether an SSA value originates from h.const or static imm-data.
xa_air_v_val_const_origin_loop(Vname, Valtbl, Blocks, Visited, Steps) ->
    case ((Vname =:= nil orelse Vname =:= []) orelse
        (Steps >= 64) orelse
        al_truthy(xa_sb_has_p(Vname, Visited))) of
        true -> nil;
        false ->
            Ve = xa_air_v_val_entry(Vname, Valtbl),
            case (Ve =:= nil orelse Ve =:= []) of
                true -> nil;
                false ->
                    DefOp = al_str(al_nth(5, Ve)),
                    case ((DefOp =:= "h.const") orelse (DefOp =:= "imm-data")) of
                        true -> true;
                        false -> case (DefOp =:= "h.refine") of
                            true -> Ri = xa_air_v_refine_info(Vname, Valtbl, Blocks),
                            case (Ri =:= nil orelse Ri =:= []) of
                                true -> nil;
                                false ->
                                    xa_air_v_val_const_origin_loop(
                                        al_car(Ri),
                                        Valtbl,
                                        Blocks,
                                        xa_sb_put(Vname, true, Visited),
                                        al_wrap((Steps + 1))
                                    )
                            end;
                            false -> nil
                        end
                    end
            end
    end.

%% Checks whether an SSA value is guaranteed immutable via an immutable fact or constant/static-data origin.
xa_air_v_val_immutable_p(Vname, Valtbl, Blocks) ->
    case xa_air_v_chain_has_fact_loop(Vname, "immutable", Valtbl, Blocks, #{}, 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_v_val_const_origin_loop(Vname, Valtbl, Blocks, #{}, 0)
    end.

%% Walks h.refine links back to the underlying root SSA value for aliasing and ownership tracking.
xa_air_v_refine_root(Vname, Valtbl, Blocks, Visited, Steps) ->
    case ((Vname =:= nil orelse Vname =:= []) orelse
        (Steps >= 64) orelse
        al_truthy(xa_sb_has_p(Vname, Visited))) of
        true -> Vname;
        false ->
            Ri = xa_air_v_refine_info(Vname, Valtbl, Blocks),
            case ((Ri =:= nil orelse Ri =:= []) orelse al_null(al_car(Ri))) of
                true -> Vname;
                false ->
                    xa_air_v_refine_root(
                        al_car(Ri),
                        Valtbl,
                        Blocks,
                        xa_sb_put(Vname, true, Visited),
                        al_wrap((Steps + 1))
                    )
            end
    end.

%% Tests whether an instruction's operand list contains any static imm-data reference.
xa_air_v_has_imm_data_arg_p(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false -> case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-data') of
            true -> true;
            false -> xa_air_v_has_imm_data_arg_p(al_cdr(Args))
        end
    end.

%% Validates every refinement fact in a list against xa-air-fact-valid-p, recording verifier errors.
xa_air_v_check_facts_list(Facts, FnName, BlkName, Src, Ctx, Errs) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> Errs;
        false ->
            F = al_car(Facts),
            case al_truthy(xa_air_fact_valid_p(F)) of
                true -> xa_air_v_check_facts_list(al_cdr(Facts), FnName, BlkName, Src, Ctx, Errs);
                false ->
                    xa_air_v_check_facts_list(
                        al_cdr(Facts),
                        FnName,
                        BlkName,
                        Src,
                        Ctx,
                        xa_air_v_push_err(Errs, FnName, BlkName, Src, xa_cat4("Invalid fact ", format_sexp(F), " on ", Ctx))
                    )
            end
    end.

%% Validates function parameter uniqueness, types, and facts, rejecting imported young or unique facts.
xa_air_v_check_fn_params(Params, Seen, FnName, Errs) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Errs;
        false ->
            P = al_car(Params),
            Nm = xa_air_v_param_name(P),
            Ty = xa_air_v_param_type(P),
            Facts = xa_air_v_param_facts(P),
            E0 = case (not al_truthy(xa_sb_has_p(Nm, Seen))) of
                true -> Errs;
                false -> xa_air_v_push_err(Errs, FnName, nil, nil, ("Duplicate function param " ++ al_str(Nm)))
            end,
            E1 = case al_truthy(xa_air_type_valid_p(Ty)) of
                true -> E0;
                false ->
                    xa_air_v_push_err(
                        E0,
                        FnName,
                        nil,
                        nil,
                        xa_cat4("Invalid type on function param ", al_str(Nm), ": ", format_sexp(Ty))
                    )
            end,
            E2 = xa_air_v_check_facts_list(Facts, FnName, nil, nil, ("function param " ++ al_str(Nm)), E1),
            E3 = case al_truthy(xa_air_v_has_fact_p(Facts, "young")) of
                true ->
                    xa_air_v_push_err(
                        E2,
                        FnName,
                        nil,
                        nil,
                        ("Function param " ++ (al_str(Nm) ++ " cannot carry imported young fact"))
                    );
                false -> E2
            end,
            E4 = case al_truthy(xa_air_v_has_fact_p(Facts, "unique")) of
                true ->
                    xa_air_v_push_err(
                        E3,
                        FnName,
                        nil,
                        nil,
                        ("Function param " ++ (al_str(Nm) ++ " cannot carry imported unique fact"))
                    );
                false -> E3
            end,
            xa_air_v_check_fn_params(al_cdr(Params), xa_sb_put(Nm, true, Seen), FnName, E4)
    end.

%% Validates that every declared return type in a function signature is a well-formed AIR type.
xa_air_v_check_fn_rets(Rets, Idx, FnName, Errs) ->
    case (Rets =:= nil orelse Rets =:= []) of
        true -> Errs;
        false ->
            Ty = al_car(Rets),
            E1 = case al_truthy(xa_air_type_valid_p(Ty)) of
                true -> Errs;
                false ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        nil,
                        nil,
                        xa_cat4("Invalid return type #", al_str(Idx), ": ", format_sexp(Ty))
                    )
            end,
            xa_air_v_check_fn_rets(al_cdr(Rets), al_wrap((Idx + 1)), FnName, E1)
    end.

%% Checks whether every refinement fact in the first list is structurally present in the second.
xa_air_v_fact_set_eq_loop(Fs, Other) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_v_in_list_p(al_car(Fs), Other)) of
            true -> xa_air_v_fact_set_eq_loop(al_cdr(Fs), Other);
            false -> nil
        end
    end.

%% Tests order-independent set equality between two refinement fact lists.
xa_air_v_facts_eq_p(F1, F2) ->
    case al_truthy(xa_air_v_fact_set_eq_loop(F1, F2)) of
        true ->
            xa_air_v_fact_set_eq_loop(F2, F1);
        false -> nil
    end.

%% Verifies that the entry block's parameters match the function signature in count, names, types, and facts.
xa_air_v_check_entry_params_loop(Fparams, Eparams, Idx, FnName, BlkName, Errs) ->
    case ((Fparams =:= nil orelse Fparams =:= []) andalso (Eparams =:= nil orelse Eparams =:= [])) of
        true -> Errs;
        false -> case ((Fparams =:= nil orelse Fparams =:= []) orelse (Eparams =:= nil orelse Eparams =:= [])) of
            true -> xa_air_v_push_err(
                Errs,
                FnName,
                BlkName,
                nil,
                "Entry block parameter count does not match function parameter count"
            );
            false -> Fp = al_car(Fparams),
            Ep = al_car(Eparams),
            Fnm = xa_air_v_param_name(Fp),
            Fty = xa_air_v_param_type(Fp),
            Ffacts = xa_air_v_param_facts(Fp),
            Enm = xa_air_v_param_name(Ep),
            Ety = xa_air_v_param_type(Ep),
            Efacts = xa_air_v_param_facts(Ep),
            E1 = case (Fnm =:= Enm) of
                true -> Errs;
                false ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        BlkName,
                        nil,
                        xa_cat4(
                            "Entry block param #",
                            al_str(Idx),
                            " name ",
                            xa_cat3(al_str(Enm), " does not match function param ", al_str(Fnm))
                        )
                    )
            end,
            E2 = case (al_truthy(xa_air_type_valid_p(Fty)) andalso
                al_truthy(xa_air_type_valid_p(Ety)) andalso
                al_truthy(xa_air_type_eq_p(Fty, Ety))) of
                true -> E1;
                false ->
                    xa_air_v_push_err(
                        E1,
                        FnName,
                        BlkName,
                        nil,
                        xa_cat4(
                            "Entry block param ",
                            al_str(Enm),
                            " type ",
                            xa_cat3(format_sexp(Ety), " does not match function param type ", format_sexp(Fty))
                        )
                    )
            end,
            E3 = case al_truthy(xa_air_v_facts_eq_p(Ffacts, Efacts)) of
                true -> E2;
                false ->
                    xa_air_v_push_err(
                        E2,
                        FnName,
                        BlkName,
                        nil,
                        ("Entry block param " ++ (al_str(Enm) ++ " facts do not match function param facts"))
                    )
            end,
            xa_air_v_check_entry_params_loop(
                al_cdr(Fparams),
                al_cdr(Eparams),
                al_wrap((Idx + 1)),
                FnName,
                BlkName,
                E3
            )
        end
    end.

%% Verifies that every valtbl entry has a valid type, valid facts, and a live defining site in the CFG.
xa_air_v_check_valtbl_entries(Vnames, Valtbl, SeenDefs, FnName, Errs) ->
    case (Vnames =:= nil orelse Vnames =:= []) of
        true -> Errs;
        false ->
            Vn = al_car(Vnames),
            E = xa_air_v_val_entry(Vn, Valtbl),
            case (E =:= nil orelse E =:= []) of
                true ->
                    xa_air_v_check_valtbl_entries(
                        al_cdr(Vnames),
                        Valtbl,
                        SeenDefs,
                        FnName,
                        xa_air_v_push_err(Errs, FnName, nil, nil, ("Missing valtbl entry for " ++ al_str(Vn)))
                    );
                false ->
                    Ty = al_nth(1, E),
                    Facts = al_nth(2, E),
                    E1 = case al_truthy(xa_air_type_valid_p(Ty)) of
                        true -> Errs;
                        false ->
                            xa_air_v_push_err(
                                Errs,
                                FnName,
                                nil,
                                nil,
                                xa_cat4("Invalid valtbl type for ", al_str(Vn), ": ", format_sexp(Ty))
                            )
                    end,
                    E2 = xa_air_v_check_facts_list(Facts, FnName, nil, nil, ("value " ++ al_str(Vn)), E1),
                    E3 = case (not al_truthy(xa_sb_has_p(Vn, SeenDefs))) of
                        true ->
                            xa_air_v_push_err(
                                E2,
                                FnName,
                                nil,
                                nil,
                                ("Orphan valtbl entry without defining site: " ++ al_str(Vn))
                            );
                        false -> E2
                    end,
                    xa_air_v_check_valtbl_entries(al_cdr(Vnames), Valtbl, SeenDefs, FnName, E3)
            end
    end.

%% Checks block-argument arity and type compatibility along a CFG edge into a target block.
xa_air_v_check_edge_args(ArgOps, Bparams, Idx, Bname, Blocks, Blkidx, Valtbl, FnName, BlkName, Src, Errs) ->
    case ((ArgOps =:= nil orelse ArgOps =:= []) andalso (Bparams =:= nil orelse Bparams =:= [])) of
        true -> Errs;
        false -> case ((ArgOps =:= nil orelse ArgOps =:= []) orelse (Bparams =:= nil orelse Bparams =:= [])) of
            true -> xa_air_v_push_err(
                Errs,
                FnName,
                BlkName,
                Src,
                xa_cat4(
                    "Block-param arity mismatch on edge to block ",
                    al_str(Bname),
                    xa_cat3(" (got ", al_str(al_wrap((Idx + xa_list_len(ArgOps)))), ", expected "),
                    (al_str(al_wrap((Idx + xa_list_len(Bparams)))) ++ ")")
                )
            );
            false -> Aop = al_car(ArgOps),
            Bp = al_car(Bparams),
            Pty = xa_air_v_param_type(Bp),
            Aty = xa_air_v_op_type(Aop, Valtbl),
            E1 = case ((Aty =:= nil orelse Aty =:= []) orelse
                (Pty =:= nil orelse Pty =:= []) orelse
                (not al_truthy(xa_air_type_valid_p(Pty))) orelse
                al_truthy(xa_air_type_eq_p(Aty, Pty))) of
                true ->
                    case ((Aty =:= nil orelse Aty =:= []) andalso (not (xa_air_v_op_tag(Aop) =:= var))) of
                        true ->
                            xa_air_v_push_err(
                                Errs,
                                FnName,
                                BlkName,
                                Src,
                                xa_cat4(
                                    "Invalid operand on edge to ",
                                    al_str(Bname),
                                    (" param " ++ al_str(xa_air_v_param_name(Bp))),
                                    (" for expected type " ++ format_sexp(Pty))
                                )
                            );
                        false -> Errs
                    end;
                false ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        BlkName,
                        Src,
                        xa_cat4(
                            "Block-param type mismatch on edge to ",
                            al_str(Bname),
                            xa_cat3(" param ", al_str(xa_air_v_param_name(Bp)), ": expected "),
                            xa_cat3(format_sexp(Pty), ", got ", format_sexp(Aty))
                        )
                    )
            end,
            xa_air_v_check_edge_args(
                al_cdr(ArgOps),
                al_cdr(Bparams),
                al_wrap((Idx + 1)),
                Bname,
                Blocks,
                Blkidx,
                Valtbl,
                FnName,
                BlkName,
                Src,
                E1
            )
        end
    end.

%% Tests whether every parameter of a block has type val (required for omitted-arg catch handlers).
xa_air_v_all_val_params_p(Bparams) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> true;
        false -> case (xa_air_v_param_type(al_car(Bparams)) =:= "val") of
            true -> xa_air_v_all_val_params_p(al_cdr(Bparams));
            false -> nil
        end
    end.

%% Verifies that a block reference names an existing block and satisfies handler or normal edge-arg rules.
xa_air_v_check_blkref(Bname, ArgOps, Blocks, Blkidx, Valtbl, FnName, BlkName, Src, AllowHandlerOmitP, Errs) ->
    Tid = xa_sb_get_val(Bname, Blkidx),
    case (Tid =:= nil orelse Tid =:= []) of
        true -> xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Unknown target block " ++ al_str(Bname)));
        false ->
            Tblk = xa_air_v_blk_at(Blocks, Tid),
            Bparams = xa_air_blk_params(Tblk),
            IsHnd = xa_air_v_has_attr_p(xa_air_blk_attrs(Tblk), "handler"),
            case al_truthy(AllowHandlerOmitP) of
                true ->
                    case (not al_truthy(IsHnd)) of
                        true -> xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            ("h.catch.enter target block must carry (attrs handler): " ++ al_str(Bname))
                        );
                        false -> case ((ArgOps =:= nil orelse ArgOps =:= []) andalso al_truthy(xa_air_v_all_val_params_p(Bparams))) of
                            true -> Errs;
                            false -> xa_air_v_check_edge_args(
                                ArgOps,
                                Bparams,
                                0,
                                Bname,
                                Blocks,
                                Blkidx,
                                Valtbl,
                                FnName,
                                BlkName,
                                Src,
                                Errs
                            )
                        end
                    end;
                false ->
                    xa_air_v_check_edge_args(
                        ArgOps,
                        Bparams,
                        0,
                        Bname,
                        Blocks,
                        Blkidx,
                        Valtbl,
                        FnName,
                        BlkName,
                        Src,
                        Errs
                    )
            end
    end.

%% Recursively validates all operands in an instruction or terminator (vars, types, facts, data, block refs).
xa_air_v_check_op_list(Ops, Blocks, Blkidx, Valtbl, DataMap, FnName, BlkName, Src, AllowHandlerOmitP, Errs) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Errs;
        false ->
            Op = al_car(Ops),
            Tag = xa_air_v_op_tag(Op),
            case (Tag =:= var) of
                true -> Vn = xa_air_v_op_arg1(Op),
                case (not al_truthy(xa_sb_has_p(Vn, Valtbl))) of
                    true ->
                        xa_air_v_check_op_list(
                            al_cdr(Ops),
                            Blocks,
                            Blkidx,
                            Valtbl,
                            DataMap,
                            FnName,
                            BlkName,
                            Src,
                            AllowHandlerOmitP,
                            xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Undefined variable " ++ al_str(Vn)))
                        );
                    false ->
                        xa_air_v_check_op_list(
                            al_cdr(Ops),
                            Blocks,
                            Blkidx,
                            Valtbl,
                            DataMap,
                            FnName,
                            BlkName,
                            Src,
                            AllowHandlerOmitP,
                            Errs
                        )
                end;
                false -> case (Tag =:= 'imm-type') of
                    true -> Ty = xa_air_v_op_arg1(Op),
                    case al_null(xa_air_type_valid_p(Ty)) of
                        true ->
                            xa_air_v_check_op_list(
                                al_cdr(Ops),
                                Blocks,
                                Blkidx,
                                Valtbl,
                                DataMap,
                                FnName,
                                BlkName,
                                Src,
                                AllowHandlerOmitP,
                                xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Invalid imm-type " ++ format_sexp(Ty)))
                            );
                        false ->
                            xa_air_v_check_op_list(
                                al_cdr(Ops),
                                Blocks,
                                Blkidx,
                                Valtbl,
                                DataMap,
                                FnName,
                                BlkName,
                                Src,
                                AllowHandlerOmitP,
                                Errs
                            )
                    end;
                    false -> case (Tag =:= 'imm-fact') of
                        true -> F = xa_air_v_op_arg1(Op),
                        case al_null(xa_air_fact_valid_p(F)) of
                            true ->
                                xa_air_v_check_op_list(
                                    al_cdr(Ops),
                                    Blocks,
                                    Blkidx,
                                    Valtbl,
                                    DataMap,
                                    FnName,
                                    BlkName,
                                    Src,
                                    AllowHandlerOmitP,
                                    xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Invalid imm-fact " ++ format_sexp(F)))
                                );
                            false ->
                                xa_air_v_check_op_list(
                                    al_cdr(Ops),
                                    Blocks,
                                    Blkidx,
                                    Valtbl,
                                    DataMap,
                                    FnName,
                                    BlkName,
                                    Src,
                                    AllowHandlerOmitP,
                                    Errs
                                )
                        end;
                        false -> case (Tag =:= 'imm-data') of
                            true -> Lbl = al_str(xa_air_v_op_arg1(Op)),
                            case (not al_truthy(xa_sb_has_p(Lbl, DataMap))) of
                                true ->
                                    xa_air_v_check_op_list(
                                        al_cdr(Ops),
                                        Blocks,
                                        Blkidx,
                                        Valtbl,
                                        DataMap,
                                        FnName,
                                        BlkName,
                                        Src,
                                        AllowHandlerOmitP,
                                        xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Unknown data label " ++ Lbl))
                                    );
                                false ->
                                    xa_air_v_check_op_list(
                                        al_cdr(Ops),
                                        Blocks,
                                        Blkidx,
                                        Valtbl,
                                        DataMap,
                                        FnName,
                                        BlkName,
                                        Src,
                                        AllowHandlerOmitP,
                                        Errs
                                    )
                            end;
                            false -> case (Tag =:= 'blk-ref') of
                                true -> Bname = xa_air_v_op_arg1(Op),
                                ArgOps = xa_air_v_op_arg2(Op),
                                E1 = xa_air_v_check_blkref(
                                    Bname,
                                    ArgOps,
                                    Blocks,
                                    Blkidx,
                                    Valtbl,
                                    FnName,
                                    BlkName,
                                    Src,
                                    AllowHandlerOmitP,
                                    Errs
                                ),
                                xa_air_v_check_op_list(
                                    xa_append_fast(ArgOps, al_cdr(Ops)),
                                    Blocks,
                                    Blkidx,
                                    Valtbl,
                                    DataMap,
                                    FnName,
                                    BlkName,
                                    Src,
                                    nil,
                                    E1
                                );
                                false -> case (Tag =:= 'sw-arm') of
                                    true -> Bref = xa_air_v_op_arg2(Op),
                                    case (xa_air_v_op_tag(Bref) =:= 'blk-ref') of
                                        true ->
                                            Bname_1 = xa_air_v_op_arg1(Bref),
                                            ArgOps_1 = xa_air_v_op_arg2(Bref),
                                            E1_1 = xa_air_v_check_blkref(Bname_1, ArgOps_1, Blocks, Blkidx, Valtbl, FnName, BlkName, Src, nil, Errs),
                                            xa_air_v_check_op_list(
                                                xa_append_fast(ArgOps_1, al_cdr(Ops)),
                                                Blocks,
                                                Blkidx,
                                                Valtbl,
                                                DataMap,
                                                FnName,
                                                BlkName,
                                                Src,
                                                nil,
                                                E1_1
                                            );
                                        false ->
                                            xa_air_v_check_op_list(
                                                al_cdr(Ops),
                                                Blocks,
                                                Blkidx,
                                                Valtbl,
                                                DataMap,
                                                FnName,
                                                BlkName,
                                                Src,
                                                nil,
                                                xa_air_v_push_err(Errs, FnName, BlkName, Src, "Invalid sw-arm target (expected blk-ref)")
                                            )
                                    end;
                                    false -> xa_air_v_check_op_list(
                                        al_cdr(Ops),
                                        Blocks,
                                        Blkidx,
                                        Valtbl,
                                        DataMap,
                                        FnName,
                                        BlkName,
                                        Src,
                                        AllowHandlerOmitP,
                                        Errs
                                    )
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Lists AIR opcodes that allocate or tag fresh storage eligible to introduce a unique fact.
xa_air_v_unique_alloc_op_p(Opstr) ->
    ((Opstr =:= "h.cons") orelse
        (Opstr =:= "h.vec.new") orelse
        (Opstr =:= "h.vec.set") orelse
        (Opstr =:= "h.vec.set.reuse") orelse
        (Opstr =:= "h.map.put") orelse
        (Opstr =:= "h.map.put.reuse") orelse
        (Opstr =:= "h.rev.reuse") orelse
        (Opstr =:= "h.str.cat") orelse
        (Opstr =:= "h.struct.new") orelse
        (Opstr =:= "h.clo.new") orelse
        (Opstr =:= "h.f64.box") orelse
        (Opstr =:= "l.alloc") orelse
        (Opstr =:= "l.alloc.fill") orelse
        (Opstr =:= "l.tag")).

%% Fresh-allocating runtime calls (results never alias an input)
xa_air_v_unique_alloc_rt_p(Cname) ->
    ((Cname =:= "rt_b_map_put") orelse
        (Cname =:= "rt_b_vec_set") orelse
        (Cname =:= "rt_b_vec") orelse
        (Cname =:= "rt_str_append2") orelse
        (Cname =:= "rt_b_string_append") orelse
        (Cname =:= "rt_f64_box")).

%% In-place FBIP runtime calls: may only produce unique when marked consuming (reuse)
xa_air_v_fbip_rt_p(Cname) ->
    ((Cname =:= "rt_fbip_map_put") orelse
        (Cname =:= "rt_fbip_vec_set") orelse
        (Cname =:= "rt_fbip_reverse")).

%% Tests whether an instruction's attributes mark it as in-place consuming via (reuse t) or reuse.
xa_air_v_reuse_attr_p(Attrs) ->
    Rattr = xa_air_v_get_attr(Attrs, "reuse"),
    case ((not (Rattr =:= nil orelse Rattr =:= [])) andalso (not al_null(al_cdr(Rattr)))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_air_v_in_list_p("reuse", Attrs) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_air_v_in_list_p(reuse, Attrs)
            end
    end.

%% Checks whether an instruction (AIR op or fresh/FBIP call.rt) may legally produce a unique result.
xa_air_v_unique_alloc_inst_p(Opstr, Args, Attrs) ->
    case xa_air_v_unique_alloc_op_p(Opstr) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Opstr =:= "call.rt") of
                true ->
                    begin
                        Cn = xa_air_v_callee_name(Args),
                        case is_list(Cn) of
                            true ->
                                case xa_air_v_unique_alloc_rt_p(Cn) of
                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                    _ ->
                                        case al_truthy(xa_air_v_fbip_rt_p(Cn)) of true -> xa_air_v_reuse_attr_p(Attrs); false -> nil end
                                end;
                            false -> nil
                        end
                    end;
                false -> nil
            end
    end.

%% Verifies that the defining site of a unique-annotated SSA value is a legal fresh or consuming allocation.
xa_air_v_unique_def_ok_p(E, Blocks) ->
    DefOp = al_str(al_nth(5, E)),
    case al_truthy(xa_air_v_unique_alloc_op_p(DefOp)) of
        true -> true;
        false -> case ((DefOp =:= "call.rt") andalso (not (Blocks =:= nil orelse Blocks =:= []))) of
            true -> B = al_nth(3, E),
            I = al_nth(4, E),
            case ((B >= 0) andalso (B < xa_air_v_nblks(Blocks))) of
                true ->
                    Insts = xa_air_blk_insts(xa_air_v_blk_at(Blocks, B)),
                    case ((I >= 0) andalso (I < xa_air_v_ninsts(Insts))) of
                        true ->
                            Ins = xa_air_v_inst_at(Insts, I),
                            xa_air_v_unique_alloc_inst_p(DefOp, xa_air_inst_args(Ins), xa_air_inst_attrs(Ins));
                        false -> nil
                    end;
                false -> nil
            end;
            false -> nil
        end
    end.

%% Audits valtbl entries to reject illegal unique facts on constants, entry params, h.refine, or non-alloc ops.
xa_air_v_check_unique_const_valtbl_blks(Vnames, Valtbl, Blocks, FnName, Errs) ->
    case (Vnames =:= nil orelse Vnames =:= []) of
        true -> Errs;
        false ->
            Vn = al_car(Vnames),
            E = xa_air_v_val_entry(Vn, Valtbl),
            case (E =:= nil orelse E =:= []) of
                true -> xa_air_v_check_unique_const_valtbl_blks(al_cdr(Vnames), Valtbl, Blocks, FnName, Errs);
                false ->
                    Facts = al_nth(2, E),
                    DefOp = al_str(al_nth(5, E)),
                    case al_truthy(xa_air_v_has_fact_p(Facts, "unique")) of
                        true ->
                            case ((DefOp =:= "h.const") orelse (DefOp =:= "imm-data") orelse (DefOp =:= "h.refine")) of
                                true -> xa_air_v_check_unique_const_valtbl_blks(
                                    al_cdr(Vnames),
                                    Valtbl,
                                    Blocks,
                                    FnName,
                                    xa_air_v_push_err(
                                        Errs,
                                        FnName,
                                        nil,
                                        nil,
                                        xa_cat3("Illegal unique fact on ", DefOp, (" value " ++ al_str(Vn)))
                                    )
                                );
                                false -> case (DefOp =:= "param") of
                                    true -> case (al_nth(3, E) =< 0) of
                                        true ->
                                            xa_air_v_check_unique_const_valtbl_blks(
                                                al_cdr(Vnames),
                                                Valtbl,
                                                Blocks,
                                                FnName,
                                                xa_air_v_push_err(Errs, FnName, nil, nil, ("Illegal unique fact on param value " ++ al_str(Vn)))
                                            );
                                        false -> xa_air_v_check_unique_const_valtbl_blks(al_cdr(Vnames), Valtbl, Blocks, FnName, Errs)
                                    end;
                                    false -> case (not al_truthy(xa_air_v_unique_def_ok_p(E, Blocks))) of
                                        true -> xa_air_v_check_unique_const_valtbl_blks(
                                            al_cdr(Vnames),
                                            Valtbl,
                                            Blocks,
                                            FnName,
                                            xa_air_v_push_err(
                                                Errs,
                                                FnName,
                                                nil,
                                                nil,
                                                xa_cat3("Illegal unique fact on non-allocating op ", DefOp, (" value " ++ al_str(Vn)))
                                            )
                                        );
                                        false -> xa_air_v_check_unique_const_valtbl_blks(al_cdr(Vnames), Valtbl, Blocks, FnName, Errs)
                                    end
                                end
                            end;
                        false -> xa_air_v_check_unique_const_valtbl_blks(al_cdr(Vnames), Valtbl, Blocks, FnName, Errs)
                    end
            end
    end.

%% Convenience wrapper invoking xa-air-v-check-unique-const-valtbl-blks without block lookup.
xa_air_v_check_unique_const_valtbl(Vnames, Valtbl, FnName, Errs) ->
    xa_air_v_check_unique_const_valtbl_blks(Vnames, Valtbl, nil, FnName, Errs).

%% Identifies fixed-offset AIR-L memory and atomic instructions subject to constant-offset bounds checking.
xa_air_v_mem_op_p(Opstr) ->
    ((Opstr =:= "l.load") orelse
        (Opstr =:= "l.load.imm") orelse
        (Opstr =:= "l.load.vol") orelse
        (Opstr =:= "l.store") orelse
        (Opstr =:= "l.store.wb") orelse
        (Opstr =:= "v.load") orelse
        (Opstr =:= "v.store") orelse
        (Opstr =:= "l.load.acq") orelse
        (Opstr =:= "l.load.sc") orelse
        (Opstr =:= "l.store.rel") orelse
        (Opstr =:= "l.store.sc") orelse
        (Opstr =:= "l.cas") orelse
        (Opstr =:= "l.xchg") orelse
        (Opstr =:= "l.xadd")).

%% Normalizes memory instruction operands into (imm-type base offset val) with or without a leading type.
xa_air_v_mem_operands(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [nil, nil, nil, nil];
        false -> case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type') of
            true -> [
                xa_air_v_op_arg1(al_car(Args)),
                case al_pairp(al_cdr(Args)) of
                    true -> al_nth(1, Args);
                    false -> nil
                end,
                case al_pairp(al_cdr(al_cdr(Args))) of
                    true -> al_nth(2, Args);
                    false -> nil
                end,
                case al_pairp(al_cdr(al_cdr(al_cdr(Args)))) of
                    true -> al_nth(3, Args);
                    false -> nil
                end
            ];
            false -> [
                nil,
                al_car(Args),
                case al_pairp(al_cdr(Args)) of
                    true -> al_nth(1, Args);
                    false -> nil
                end,
                case al_pairp(al_cdr(al_cdr(Args))) of
                    true -> al_nth(2, Args);
                    false -> nil
                end
            ]
        end
    end.

%% Resolves the heap-layout window governing a constant-offset access on a val base: the nearest `kind`
%% refinement, or only the header word of a tag-N object when a `tag` refinement contradicts that kind. Facts that
%% disagree describe a path no value takes, and the one access the compiler emits there is a union member guard
%% reading the header of a tag-5 object it statically knows as a string, so every other offset fails closed and a
%% contradicting non-pointer tag (0 or 7) admits none. Returns `(name tag min-off max-off var-size-p)`, or nil when
%% no layout is known.
xa_air_v_offset_window(Bname, Valtbl, Blocks) ->
    Kf = xa_air_v_chain_get_fact_loop(Bname, "kind", Valtbl, Blocks, #{}, 0),
    case (Kf =:= nil orelse Kf =:= []) of
        true -> nil;
        false ->
            Kname = al_cdr(Kf),
            Kinfo = xa_air_kind_info(Kname),
            case (Kinfo =:= nil orelse Kinfo =:= []) of
                true -> nil;
                false ->
                    Tf = xa_air_v_chain_get_fact_loop(Bname, "tag", Valtbl, Blocks, #{}, 0),
                    Tg = case (Tf =:= nil orelse Tf =:= []) of
                        true -> nil;
                        false -> al_cdr(Tf)
                    end,
                    case ((not is_number(Tg)) orelse (Tg == al_nth(1, Kinfo))) of
                        true -> [Kname, al_nth(1, Kinfo), al_nth(2, Kinfo), al_nth(3, Kinfo), al_nth(4, Kinfo)];
                        false -> case ((Tg >= 1) andalso (Tg =< 6)) of
                            true -> [(Kname ++ (" refined to tag " ++ al_str(Tg))), Tg, (0 - Tg), (0 - Tg), nil];
                            false -> [(Kname ++ (" refined to non-pointer tag " ++ al_str(Tg))), Tg, 0, -8, nil]
                        end
                    end
            end
    end.

%% Verifies constant byte offsets against known heap object kind bounds (min-off..max-off) and access width.
xa_air_v_check_const_offset(Opstr, Args, Valtbl, Blocks, FnName, BlkName, Src, Errs) ->
    case al_null(xa_air_v_mem_op_p(Opstr)) of
        true -> Errs;
        false ->
            Mops = xa_air_v_mem_operands(Args),
            Mty = al_nth(0, Mops),
            BaseOp = al_nth(1, Mops),
            OffOp = al_nth(2, Mops),
            case ((xa_air_v_op_tag(BaseOp) =:= var) andalso (xa_air_v_op_tag(OffOp) =:= 'imm-i')) of
                true ->
                    Bname = xa_air_v_op_arg1(BaseOp),
                    Bty = xa_air_v_val_type(Bname, Valtbl),
                    Off = xa_air_v_op_arg1(OffOp),
                    Win = xa_air_v_offset_window(Bname, Valtbl, Blocks),
                    case (Win =:= nil orelse Win =:= []) of
                        true -> Errs;
                        false ->
                            Kname = al_nth(0, Win),
                            Tag = al_nth(1, Win),
                            MinOff = al_nth(2, Win),
                            MaxOff = al_nth(3, Win),
                            VarP = al_nth(4, Win),
                            Tb = case (Mty =:= nil orelse Mty =:= []) of
                                true -> 8;
                                false -> xa_air_type_bytes(Mty)
                            end,
                            W = case (Tb > 0) of
                                true -> Tb;
                                false -> 8
                            end,
                            Lo = case al_truthy(xa_air_v_type_is_p(Bty, "ptr")) of
                                true -> (MinOff + Tag);
                                false -> MinOff
                            end,
                            HiEnd = case al_truthy(xa_air_v_type_is_p(Bty, "ptr")) of
                                true -> ((MaxOff + Tag) + 8);
                                false -> (MaxOff + 8)
                            end,
                            case ((Off < Lo) orelse ((VarP =:= nil orelse VarP =:= []) andalso ((Off + W) > HiEnd))) of
                                true ->
                                    xa_air_v_push_err(
                                        Errs,
                                        FnName,
                                        BlkName,
                                        Src,
                                        xa_cat5(
                                            "Constant offset ",
                                            al_str(Off),
                                            " (width ",
                                            al_str(W),
                                            xa_cat5(
                                                ") out of bounds for kind ",
                                                al_str(Kname),
                                                " [",
                                                al_str(Lo),
                                                (".." ++ (al_str((HiEnd - W)) ++ "]"))
                                            )
                                        )
                                    );
                                false -> Errs
                            end
                    end;
                false -> Errs
            end
    end.

%% Extracts the thread-context slot name string from a symbol, string, or kind immediate operand.
xa_air_v_tc_slot_name(SlotOp) ->
    Stag = xa_air_v_op_tag(SlotOp),
    case ((Stag =:= 'imm-sym') orelse (Stag =:= 'imm-str') orelse (Stag =:= 'imm-kind')) of
        true -> al_str(xa_air_v_op_arg1(SlotOp));
        false -> case (is_list(SlotOp) orelse is_atom(SlotOp)) of
            true -> al_str(SlotOp);
            false -> nil
        end
    end.

%% Validates an indexed TC slot access (i64 index, array-sized slot, bounds check, privileged dynamic index).
xa_air_v_check_tc_idx(IdxOp, Opstr, Sname, Qwords, PrivP, Valtbl, FnName, BlkName, Src, Errs) ->
    Ity = xa_air_v_op_type(IdxOp, Valtbl),
    E0 = case al_truthy(xa_air_v_type_is_p(Ity, "i64")) of
        true -> Errs;
        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " index must have type i64"))
    end,
    case (Qwords =:= 1) of
        true -> xa_air_v_push_err(
            E0,
            FnName,
            BlkName,
            Src,
            (Opstr ++ (" indexed form not allowed on scalar slot " ++ Sname))
        );
        false -> case (xa_air_v_op_tag(IdxOp) =:= 'imm-i') of
            true -> K = xa_air_v_op_arg1(IdxOp),
            case ((K < 0) orelse (K >= Qwords)) of
                true ->
                    xa_air_v_push_err(
                        E0,
                        FnName,
                        BlkName,
                        Src,
                        xa_cat4(Opstr, " index out of bounds for TC slot ", Sname, (": " ++ al_str(K)))
                    );
                false -> E0
            end;
            false -> case (PrivP =:= nil orelse PrivP =:= []) of
                true -> xa_air_v_push_err(
                    E0,
                    FnName,
                    BlkName,
                    Src,
                    (Opstr ++ " dynamic TC index requires privileged module")
                );
                false -> E0
            end
        end
    end.

%% Loads that copy a memory word into their destination (plain, indexed, ordered, TC, and atomic old-value reads).
xa_air_v_ptr_mem_load_op_p(Opstr) ->
    ((Opstr =:= "l.load") orelse
        (Opstr =:= "l.load.imm") orelse
        (Opstr =:= "l.load.vol") orelse
        (Opstr =:= "l.load.acq") orelse
        (Opstr =:= "l.load.sc") orelse
        (Opstr =:= "l.loadx") orelse
        (Opstr =:= "l.tc.load") orelse
        (Opstr =:= "l.cas") orelse
        (Opstr =:= "l.xchg") orelse
        (Opstr =:= "l.xadd")).

%% Stores and atomics whose last operand is the word written to memory (plain, indexed, ordered, and TC stores).
xa_air_v_ptr_mem_store_op_p(Opstr) ->
    ((Opstr =:= "l.store") orelse
        (Opstr =:= "l.storex") orelse
        (Opstr =:= "l.store.rel") orelse
        (Opstr =:= "l.store.sc") orelse
        (Opstr =:= "l.tc.store") orelse
        (Opstr =:= "l.cas") orelse
        (Opstr =:= "l.xchg") orelse
        (Opstr =:= "l.xadd")).

%% Returns the last operand of an operand list (the value a store or atomic writes), or nil when empty.
xa_air_v_last_arg(Args) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false -> case al_null(al_cdr(Args)) of
            true -> al_car(Args);
            false -> xa_air_v_last_arg(al_cdr(Args))
        end
    end.

%% True when any instruction destination is declared with type `ptr`.
xa_air_v_any_ptr_dst_p(Dsts) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(al_car(Dsts)), "ptr")) of
            true -> true;
            false -> xa_air_v_any_ptr_dst_p(al_cdr(Dsts))
        end
    end.

%% Rejects a raw `ptr` moved through memory (a `(type ptr)` access, a ptr loaded into a dst, or a ptr operand stored)
%% outside privileged modules: Rule P1 sees only SSA values there (mirrors alien-ir-verify; lowering never emits one).
xa_air_v_check_ptr_mem(Opstr, Args, Dsts, Valtbl, PrivP, FnName, BlkName, Src, Errs) ->
    case (al_truthy(PrivP) orelse
        (not (al_truthy(xa_air_v_ptr_mem_load_op_p(Opstr)) orelse
            al_truthy(xa_air_v_ptr_mem_store_op_p(Opstr))))) of
        true -> Errs;
        false ->
            Mty = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')) of
                true -> xa_air_v_op_arg1(al_car(Args));
                false -> nil
            end,
            LdPtr = case al_truthy(xa_air_v_ptr_mem_load_op_p(Opstr)) of
                true ->
                    xa_air_v_any_ptr_dst_p(Dsts);
                false -> nil
            end,
            StPtr = case al_truthy(xa_air_v_ptr_mem_store_op_p(Opstr)) of
                true ->
                    xa_air_v_type_is_p(xa_air_v_op_type(xa_air_v_last_arg(Args), Valtbl), "ptr");
                false -> nil
            end,
            case (al_truthy(xa_air_v_type_is_p(Mty, "ptr")) orelse al_truthy(LdPtr) orelse al_truthy(StPtr)) of
                true ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        BlkName,
                        Src,
                        (Opstr ++ " moves a raw ptr through memory, which requires a privileged module (Rule P1 cannot track it)")
                    );
                false -> Errs
            end
    end.

%% Verifies l.tc.load/l.tc.store slot existence, privilege level, GC-scanned val typing, and index bounds.
%% Sandboxed builtin fast paths may read the sandbox mode, but only privileged code can write it.
xa_air_v_check_tc_op(Opstr, Args, Dsts, Valtbl, PrivP, FnName, BlkName, Src, Errs) ->
    case (not ((Opstr =:= "l.tc.load") orelse (Opstr =:= "l.tc.store"))) of
        true -> Errs;
        false ->
            HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
            Mty = case al_truthy(HasTy) of
                true -> xa_air_v_op_arg1(al_car(Args));
                false -> nil
            end,
            Rem = case al_truthy(HasTy) of
                true -> al_cdr(Args);
                false -> Args
            end,
            SlotOp = case (is_list(Rem) andalso Rem =/= []) of
                true -> al_car(Rem);
                false -> nil
            end,
            Sname = xa_air_v_tc_slot_name(SlotOp),
            Sinfo = case (Sname =:= nil orelse Sname =:= []) of
                true -> nil;
                false -> xa_air_tc_slot_info(Sname)
            end,
            case (Sinfo =:= nil orelse Sinfo =:= []) of
                true ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        BlkName,
                        Src,
                        ("Unknown or invalid TC slot in " ++ (Opstr ++ (": " ++ format_sexp(SlotOp))))
                    );
                false ->
                    ScannedP = al_nth(1, Sinfo),
                    Qwords = xa_air_tc_slot_qwords(Sname),
                    Nrem = xa_list_len(Rem),
                    ReadSandboxP = case (Sname =:= "sandbox") of
                        true ->
                            case (Opstr =:= "l.tc.load") of
                                true ->
                                    case (Nrem =:= 1) of
                                        true ->
                                            case (is_list(Dsts) andalso Dsts =/= []) of
                                                true ->
                                                    xa_air_v_type_is_p(xa_air_v_dst_type(al_car(Dsts)), "i64");
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Ep = case ((PrivP =:= nil orelse PrivP =:= []) andalso
                        al_null(xa_air_tc_slot_public_p(Sname)) andalso
                        (ReadSandboxP =:= nil orelse ReadSandboxP =:= [])) of
                        true ->
                            xa_air_v_push_err(
                                Errs,
                                FnName,
                                BlkName,
                                Src,
                                ("l.tc.load/store on privileged TC slot requires privileged module: " ++ Sname)
                            );
                        false -> Errs
                    end,
                    case (Opstr =:= "l.tc.load") of
                        true ->
                            E1 = case (xa_list_len(Dsts) =:= 1) of
                                true -> Ep;
                                false -> xa_air_v_push_err(Ep, FnName, BlkName, Src, "l.tc.load must have 1 dst")
                            end,
                            E2 = case (is_list(Dsts) andalso Dsts =/= []) of
                                true ->
                                    Dty = xa_air_v_dst_type(al_car(Dsts)),
                                    Ea = case ((Mty =:= nil orelse Mty =:= []) orelse al_truthy(xa_air_type_eq_p(Dty, Mty))) of
                                        true -> E1;
                                        false -> xa_air_v_push_err(E1, FnName, BlkName, Src, "l.tc.load dst type mismatches imm-type")
                                    end,
                                    case (al_truthy(ScannedP) andalso al_null(xa_air_v_type_is_p(Dty, "val"))) of
                                        true ->
                                            xa_air_v_push_err(
                                                Ea,
                                                FnName,
                                                BlkName,
                                                Src,
                                                ("GC-scanned TC slot " ++ (Sname ++ " requires val dst"))
                                            );
                                        false -> Ea
                                    end;
                                false -> E1
                            end,
                            case (Nrem =:= 1) of
                                true -> E2;
                                false -> case (Nrem =:= 2) of
                                    true -> xa_air_v_check_tc_idx(al_nth(1, Rem), Opstr, Sname, Qwords, PrivP, Valtbl, FnName, BlkName, Src, E2);
                                    false -> xa_air_v_push_err(E2, FnName, BlkName, Src, "Malformed l.tc.load operands")
                                end
                            end;
                        false ->
                            E0 = case (Dsts =:= nil orelse Dsts =:= []) of
                                true -> Ep;
                                false -> xa_air_v_push_err(Ep, FnName, BlkName, Src, "l.tc.store cannot have dsts")
                            end,
                            case (Nrem =:= 2) of
                                true -> ValOp = al_nth(1, Rem),
                                Vty = xa_air_v_op_type(ValOp, Valtbl),
                                E1_1 = case ((Mty =:= nil orelse Mty =:= []) orelse
                                    ((not (Vty =:= nil orelse Vty =:= [])) andalso al_truthy(xa_air_type_eq_p(Vty, Mty)))) of
                                    true -> E0;
                                    false -> xa_air_v_push_err(E0, FnName, BlkName, Src, "l.tc.store value type mismatches imm-type")
                                end,
                                case (al_truthy(ScannedP) andalso
                                    ((Vty =:= nil orelse Vty =:= []) orelse al_null(xa_air_v_type_is_p(Vty, "val")))) of
                                    true ->
                                        xa_air_v_push_err(
                                            E1_1,
                                            FnName,
                                            BlkName,
                                            Src,
                                            xa_cat4("Cannot store non-val type ", format_sexp(Vty), " into GC-scanned TC slot ", Sname)
                                        );
                                    false -> E1_1
                                end;
                                false -> case (Nrem =:= 3) of
                                    true -> IdxOp = al_nth(1, Rem),
                                    ValOp_1 = al_nth(2, Rem),
                                    Vty_1 = xa_air_v_op_type(ValOp_1, Valtbl),
                                    E1_2 = xa_air_v_check_tc_idx(IdxOp, Opstr, Sname, Qwords, PrivP, Valtbl, FnName, BlkName, Src, E0),
                                    E2_1 = case ((Mty =:= nil orelse Mty =:= []) orelse
                                        ((not (Vty_1 =:= nil orelse Vty_1 =:= [])) andalso al_truthy(xa_air_type_eq_p(Vty_1, Mty)))) of
                                        true -> E1_2;
                                        false -> xa_air_v_push_err(E1_2, FnName, BlkName, Src, "l.tc.store value type mismatches imm-type")
                                    end,
                                    case (al_truthy(ScannedP) andalso
                                        ((Vty_1 =:= nil orelse Vty_1 =:= []) orelse al_null(xa_air_v_type_is_p(Vty_1, "val")))) of
                                        true ->
                                            xa_air_v_push_err(
                                                E2_1,
                                                FnName,
                                                BlkName,
                                                Src,
                                                xa_cat4("Cannot store non-val type ", format_sexp(Vty_1), " into GC-scanned TC slot ", Sname)
                                            );
                                        false -> E2_1
                                    end;
                                    false -> xa_air_v_push_err(E0, FnName, BlkName, Src, "Malformed l.tc.store operands")
                                end
                            end
                    end
            end
    end.

%% Rejects memory orderings that are semantically illegal for a specific atomic load, store, or fence op.
xa_air_v_atomic_ord_bad_p(Opstr, Ostr) ->
    case (Opstr =:= "l.load.acq") of
        true -> ((Ostr =:= "rel") orelse
            (Ostr =:= "release") orelse
            (Ostr =:= "acqrel") orelse
            (Ostr =:= "acq_rel") orelse
            (Ostr =:= "rlx") orelse
            (Ostr =:= "relaxed"));
        false -> case (Opstr =:= "l.load.sc") of
            true -> ((Ostr =:= "rel") orelse
                (Ostr =:= "release") orelse
                (Ostr =:= "acqrel") orelse
                (Ostr =:= "acq_rel") orelse
                (Ostr =:= "acq") orelse
                (Ostr =:= "acquire") orelse
                (Ostr =:= "rlx") orelse
                (Ostr =:= "relaxed"));
            false -> case (Opstr =:= "l.store.rel") of
                true -> ((Ostr =:= "acq") orelse
                    (Ostr =:= "acquire") orelse
                    (Ostr =:= "acqrel") orelse
                    (Ostr =:= "acq_rel") orelse
                    (Ostr =:= "rlx") orelse
                    (Ostr =:= "relaxed"));
                false -> case (Opstr =:= "l.store.sc") of
                    true -> ((Ostr =:= "acq") orelse
                        (Ostr =:= "acquire") orelse
                        (Ostr =:= "acqrel") orelse
                        (Ostr =:= "acq_rel") orelse
                        (Ostr =:= "rel") orelse
                        (Ostr =:= "release") orelse
                        (Ostr =:= "rlx") orelse
                        (Ostr =:= "relaxed"));
                    false -> case (Opstr =:= "l.fence") of
                        true -> ((Ostr =:= "rlx") orelse (Ostr =:= "relaxed"));
                        false -> nil
                    end
                end
            end
        end
    end.

%% Extracts the byte-offset operand from an atomic memory instruction's remaining arguments.
xa_air_v_atomic_off_op(Opstr, Rem) ->
    N = xa_list_len(Rem),
    case ((Opstr =:= "l.load.acq") orelse (Opstr =:= "l.load.sc")) of
        true -> case (N >= 2) of
            true -> al_nth(1, Rem);
            false -> nil
        end;
        false -> case ((Opstr =:= "l.store.rel") orelse
            (Opstr =:= "l.store.sc") orelse
            (Opstr =:= "l.xchg") orelse
            (Opstr =:= "l.xadd")) of
            true -> case (N >= 3) of
                true -> al_nth(1, Rem);
                false -> nil
            end;
            false -> case (Opstr =:= "l.cas") of
                true -> case (N >= 4) of
                    true -> al_nth(1, Rem);
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Identifies atomic RMW and fence ops (l.cas, l.xchg, l.xadd, l.fence) requiring an explicit (ord ...) clause.
xa_air_v_atomic_needs_ord_p(Opstr) ->
    ((Opstr =:= "l.cas") orelse
        (Opstr =:= "l.xchg") orelse
        (Opstr =:= "l.xadd") orelse
        (Opstr =:= "l.fence")).

%% Resolves the 3-bit runtime pointer tag for a val base from its tag or kind refinement chain.
xa_air_v_val_tag_num(Bname, Valtbl, Blocks) ->
    Th = xa_air_v_chain_get_fact_loop(Bname, "tag", Valtbl, Blocks, #{}, 0),
    case (not (Th =:= nil orelse Th =:= [])) of
        true -> al_cdr(Th);
        false ->
            Kh = xa_air_v_chain_get_fact_loop(Bname, "kind", Valtbl, Blocks, #{}, 0),
            case (Kh =:= nil orelse Kh =:= []) of
                true -> nil;
                false ->
                    Ki = xa_air_kind_info(al_cdr(Kh)),
                    case (Ki =:= nil orelse Ki =:= []) of
                        true -> nil;
                        false -> al_nth(1, Ki)
                    end
            end
    end.

%% Verifies atomic ordering clauses and natural alignment of constant offsets (accounting for tagged val pointers).
xa_air_v_check_atomic(Opstr, Flags, Args, Attrs, Valtbl, Blocks, FnName, BlkName, Src, Errs) ->
    case ((Flags band 8) =:= 0) of
        true -> Errs;
        false ->
            OrdCnt = al_wrap((xa_air_v_count_tag(Attrs, "ord", 0) + xa_air_v_count_tag(Attrs, "ordering", 0))),
            E0 = case (OrdCnt > 1) of
                true -> xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Duplicate ord attribute on atomic op " ++ Opstr));
                false -> Errs
            end,
            Oa1 = xa_air_v_get_attr(Attrs, "ord"),
            Oa2 = case (Oa1 =:= nil orelse Oa1 =:= []) of
                true -> xa_air_v_get_attr(Attrs, "ordering");
                false -> Oa1
            end,
            Oa = case ((Oa2 =:= nil orelse Oa2 =:= []) andalso
                (Opstr =:= "l.fence") andalso
                (is_list(Args) andalso Args =/= []) andalso
                ((xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') orelse
                    (xa_air_v_op_tag(al_car(Args)) =:= 'imm-str'))) of
                true -> al_cons(true, xa_air_v_op_arg1(al_car(Args)));
                false -> Oa2
            end,
            E1 = case (Oa =:= nil orelse Oa =:= []) of
                true -> case al_truthy(xa_air_v_atomic_needs_ord_p(Opstr)) of
                    true ->
                        xa_air_v_push_err(
                            E0,
                            FnName,
                            BlkName,
                            Src,
                            ("Atomic op " ++ (Opstr ++ " requires explicit ordering (ord ...)"))
                        );
                    false -> E0
                end;
                false -> Ord = al_cdr(Oa),
                case al_null(xa_air_ord_valid_p(Ord)) of
                    true -> xa_air_v_push_err(E0, FnName, BlkName, Src, ("Invalid atomic ordering " ++ format_sexp(Ord)));
                    false -> case al_truthy(xa_air_v_atomic_ord_bad_p(Opstr, al_str(Ord))) of
                        true -> xa_air_v_push_err(
                            E0,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat4("Illegal ordering ", al_str(Ord), " for atomic op ", Opstr)
                        );
                        false -> E0
                    end
                end
            end,
            HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
            Mty = case al_truthy(HasTy) of
                true -> xa_air_v_op_arg1(al_car(Args));
                false -> nil
            end,
            Tb = case (Mty =:= nil orelse Mty =:= []) of
                true -> 8;
                false -> xa_air_type_bytes(Mty)
            end,
            Align = case (Tb > 0) of
                true -> Tb;
                false -> 8
            end,
            Rem = case al_truthy(HasTy) of
                true -> al_cdr(Args);
                false -> Args
            end,
            BaseOp = case (is_list(Rem) andalso Rem =/= []) of
                true -> al_car(Rem);
                false -> nil
            end,
            OffOp = xa_air_v_atomic_off_op(Opstr, Rem),
            case ((xa_air_v_op_tag(BaseOp) =:= var) andalso (xa_air_v_op_tag(OffOp) =:= 'imm-i')) of
                true ->
                    Bname = xa_air_v_op_arg1(BaseOp),
                    Bty = xa_air_v_val_type(Bname, Valtbl),
                    Off = xa_air_v_op_arg1(OffOp),
                    case al_truthy(xa_air_v_type_is_p(Bty, "ptr")) of
                        true -> case (not (al_mod(Off, Align) == 0)) of
                            true ->
                                xa_air_v_push_err(
                                    E1,
                                    FnName,
                                    BlkName,
                                    Src,
                                    xa_cat5(
                                        "Misaligned atomic offset ",
                                        al_str(Off),
                                        " (align ",
                                        al_str(Align),
                                        (") on ptr in " ++ Opstr)
                                    )
                                );
                            false -> E1
                        end;
                        false -> case al_truthy(xa_air_v_type_is_p(Bty, "val")) of
                            true -> Tg = xa_air_v_val_tag_num(Bname, Valtbl, Blocks),
                            case (Tg =:= nil orelse Tg =:= []) of
                                true -> xa_air_v_push_err(
                                    E1,
                                    FnName,
                                    BlkName,
                                    Src,
                                    ("Atomic op on val base without known tag/kind in " ++ Opstr)
                                );
                                false -> case (not (al_mod((Off + Tg), Align) == 0)) of
                                    true -> xa_air_v_push_err(
                                        E1,
                                        FnName,
                                        BlkName,
                                        Src,
                                        xa_cat5(
                                            "Misaligned atomic offset ",
                                            al_str(Off),
                                            " (tag ",
                                            al_str(Tg),
                                            (", align " ++ (al_str(Align) ++ (") on val in " ++ Opstr)))
                                        )
                                    );
                                    false -> E1
                                end
                            end;
                            false -> E1
                        end
                    end;
                false -> E1
            end
    end.

%% Verifies that every operand in a list has the exact expected AIR type.
xa_air_v_check_all_args_type(Args, Expected, Valtbl, FnName, BlkName, Src, Opstr, Errs) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Errs;
        false ->
            Aty = xa_air_v_op_type(al_car(Args), Valtbl),
            case ((not (Aty =:= nil orelse Aty =:= [])) andalso al_truthy(xa_air_type_eq_p(Aty, Expected))) of
                true -> xa_air_v_check_all_args_type(al_cdr(Args), Expected, Valtbl, FnName, BlkName, Src, Opstr, Errs);
                false ->
                    xa_air_v_check_all_args_type(
                        al_cdr(Args),
                        Expected,
                        Valtbl,
                        FnName,
                        BlkName,
                        Src,
                        Opstr,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat5(Opstr, " expects arg of type ", format_sexp(Expected), ", got ", format_sexp(Aty))
                        )
                    )
            end
    end.

%% Verifies that every operand in a list has an unboxed raw integer type (i8..i64).
xa_air_v_check_all_args_raw_int(Args, Valtbl, FnName, BlkName, Src, Opstr, Errs) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Errs;
        false ->
            Aty = xa_air_v_op_type(al_car(Args), Valtbl),
            case ((not (Aty =:= nil orelse Aty =:= [])) andalso al_truthy(xa_air_v_raw_int_type_p(Aty))) of
                true -> xa_air_v_check_all_args_raw_int(al_cdr(Args), Valtbl, FnName, BlkName, Src, Opstr, Errs);
                false ->
                    xa_air_v_check_all_args_raw_int(
                        al_cdr(Args),
                        Valtbl,
                        FnName,
                        BlkName,
                        Src,
                        Opstr,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat4(Opstr, " expects raw integer arg, got ", format_sexp(Aty), "")
                        )
                    )
            end
    end.

%% Verifies that every operand in a list has a raw integer or ptr type for low-level comparisons.
xa_air_v_check_all_args_int_or_ptr(Args, Valtbl, FnName, BlkName, Src, Opstr, Errs) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Errs;
        false ->
            Aty = xa_air_v_op_type(al_car(Args), Valtbl),
            case ((not (Aty =:= nil orelse Aty =:= [])) andalso
                (al_truthy(xa_air_v_raw_int_type_p(Aty)) orelse al_truthy(xa_air_v_type_is_p(Aty, "ptr")))) of
                true -> xa_air_v_check_all_args_int_or_ptr(al_cdr(Args), Valtbl, FnName, BlkName, Src, Opstr, Errs);
                false ->
                    xa_air_v_check_all_args_int_or_ptr(
                        al_cdr(Args),
                        Valtbl,
                        FnName,
                        BlkName,
                        Src,
                        Opstr,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat4(Opstr, " expects raw integer or ptr arg, got ", format_sexp(Aty), "")
                        )
                    )
            end
    end.

%% Checks direct call argument count and types against the callee function's declared parameters.
xa_air_v_check_call_sig_args(Cargs, Fparams, Idx, Cname, Valtbl, FnName, BlkName, Src, Opstr, Errs) ->
    case ((Cargs =:= nil orelse Cargs =:= []) andalso (Fparams =:= nil orelse Fparams =:= [])) of
        true -> Errs;
        false -> case ((Cargs =:= nil orelse Cargs =:= []) orelse (Fparams =:= nil orelse Fparams =:= [])) of
            true -> xa_air_v_push_err(Errs, FnName, BlkName, Src, xa_cat4(Opstr, " to ", Cname, " arity mismatch"));
            false -> Aty = xa_air_v_op_type(al_car(Cargs), Valtbl),
            Pty = xa_air_v_param_type(al_car(Fparams)),
            E1 = case ((not (Aty =:= nil orelse Aty =:= [])) andalso
                (not (Pty =:= nil orelse Pty =:= [])) andalso
                al_truthy(xa_air_type_eq_p(Aty, Pty))) of
                true -> Errs;
                false ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        BlkName,
                        Src,
                        xa_cat5(
                            Opstr,
                            " to ",
                            Cname,
                            " arg #",
                            xa_cat3(al_str(Idx), " type mismatch: expected ", format_sexp(Pty))
                        )
                    )
            end,
            xa_air_v_check_call_sig_args(
                al_cdr(Cargs),
                al_cdr(Fparams),
                al_wrap((Idx + 1)),
                Cname,
                Valtbl,
                FnName,
                BlkName,
                Src,
                Opstr,
                E1
            )
        end
    end.

%% Checks direct call destination count and types against the callee function's declared return types.
xa_air_v_check_call_sig_rets(Dsts, Frets, Idx, Cname, FnName, BlkName, Src, Opstr, Errs) ->
    case ((Dsts =:= nil orelse Dsts =:= []) andalso (Frets =:= nil orelse Frets =:= [])) of
        true -> Errs;
        false -> case ((Dsts =:= nil orelse Dsts =:= []) orelse (Frets =:= nil orelse Frets =:= [])) of
            true -> xa_air_v_push_err(
                Errs,
                FnName,
                BlkName,
                Src,
                xa_cat4(Opstr, " to ", Cname, " return arity mismatch")
            );
            false -> Dty = xa_air_v_dst_type(al_car(Dsts)),
            Rty = al_car(Frets),
            E1 = case ((not (Dty =:= nil orelse Dty =:= [])) andalso
                (not (Rty =:= nil orelse Rty =:= [])) andalso
                al_truthy(xa_air_type_eq_p(Dty, Rty))) of
                true -> Errs;
                false ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        BlkName,
                        Src,
                        xa_cat5(
                            Opstr,
                            " to ",
                            Cname,
                            " ret #",
                            xa_cat3(al_str(Idx), " type mismatch: expected ", format_sexp(Rty))
                        )
                    )
            end,
            xa_air_v_check_call_sig_rets(
                al_cdr(Dsts),
                al_cdr(Frets),
                al_wrap((Idx + 1)),
                Cname,
                FnName,
                BlkName,
                Src,
                Opstr,
                E1
            )
        end
    end.

%% Verifies that a tail-callee's return type list matches the enclosing caller's return signature.
xa_air_v_check_type_lists_match(T1, T2, Idx, Cname, FnName, BlkName, Src, Opstr, Errs) ->
    case ((T1 =:= nil orelse T1 =:= []) andalso (T2 =:= nil orelse T2 =:= [])) of
        true -> Errs;
        false -> case ((T1 =:= nil orelse T1 =:= []) orelse (T2 =:= nil orelse T2 =:= [])) of
            true -> xa_air_v_push_err(
                Errs,
                FnName,
                BlkName,
                Src,
                xa_cat4(Opstr, " to ", Cname, " return arity does not match caller")
            );
            false -> E1 = case al_truthy(xa_air_type_eq_p(al_car(T1), al_car(T2))) of
                true -> Errs;
                false ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        BlkName,
                        Src,
                        xa_cat5(Opstr, " to ", Cname, " ret #", (al_str(Idx) ++ " does not match caller return type"))
                    )
            end,
            xa_air_v_check_type_lists_match(
                al_cdr(T1),
                al_cdr(T2),
                al_wrap((Idx + 1)),
                Cname,
                FnName,
                BlkName,
                Src,
                Opstr,
                E1
            )
        end
    end.

%% Verifies that syscall arguments passed to l.sys are all i64 or ptr.
xa_air_v_check_all_args_i64_or_ptr(Args, Valtbl, FnName, BlkName, Src, Opstr, Errs) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Errs;
        false ->
            Aty = xa_air_v_op_type(al_car(Args), Valtbl),
            case ((not (Aty =:= nil orelse Aty =:= [])) andalso
                (al_truthy(xa_air_v_type_is_p(Aty, "i64")) orelse al_truthy(xa_air_v_type_is_p(Aty, "ptr")))) of
                true -> xa_air_v_check_all_args_i64_or_ptr(al_cdr(Args), Valtbl, FnName, BlkName, Src, Opstr, Errs);
                false ->
                    xa_air_v_check_all_args_i64_or_ptr(
                        al_cdr(Args),
                        Valtbl,
                        FnName,
                        BlkName,
                        Src,
                        Opstr,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat4(Opstr, " expects i64 or ptr arg, got ", format_sexp(Aty), "")
                        )
                    )
            end
    end.

%% Whitelists the supported Linux x86-64 syscall names permitted in l.sys instructions.
xa_air_v_known_sys_p(Sname) ->
    ((Sname =:= "read") orelse
        (Sname =:= "write") orelse
        (Sname =:= "open") orelse
        (Sname =:= "close") orelse
        (Sname =:= "stat") orelse
        (Sname =:= "fstat") orelse
        (Sname =:= "lstat") orelse
        (Sname =:= "poll") orelse
        (Sname =:= "lseek") orelse
        (Sname =:= "mmap") orelse
        (Sname =:= "mprotect") orelse
        (Sname =:= "munmap") orelse
        (Sname =:= "madvise") orelse
        (Sname =:= "brk") orelse
        (Sname =:= "rt_sigaction") orelse
        (Sname =:= "ioctl") orelse
        (Sname =:= "pread64") orelse
        (Sname =:= "pwrite64") orelse
        (Sname =:= "pipe") orelse
        (Sname =:= "sched_yield") orelse
        (Sname =:= "dup") orelse
        (Sname =:= "dup2") orelse
        (Sname =:= "nanosleep") orelse
        (Sname =:= "getpid") orelse
        (Sname =:= "socket") orelse
        (Sname =:= "connect") orelse
        (Sname =:= "accept") orelse
        (Sname =:= "sendto") orelse
        (Sname =:= "recvfrom") orelse
        (Sname =:= "shutdown") orelse
        (Sname =:= "bind") orelse
        (Sname =:= "listen") orelse
        (Sname =:= "setsockopt") orelse
        (Sname =:= "getsockopt") orelse
        (Sname =:= "clone") orelse
        (Sname =:= "fork") orelse
        (Sname =:= "execve") orelse
        (Sname =:= "exit") orelse
        (Sname =:= "wait4") orelse
        (Sname =:= "waitid") orelse
        (Sname =:= "kill") orelse
        (Sname =:= "setpgid") orelse
        (Sname =:= "fcntl") orelse
        (Sname =:= "flock") orelse
        (Sname =:= "fsync") orelse
        (Sname =:= "fdatasync") orelse
        (Sname =:= "ftruncate") orelse
        (Sname =:= "getcwd") orelse
        (Sname =:= "chdir") orelse
        (Sname =:= "rename") orelse
        (Sname =:= "mkdir") orelse
        (Sname =:= "rmdir") orelse
        (Sname =:= "unlink") orelse
        (Sname =:= "readlink") orelse
        (Sname =:= "chmod") orelse
        (Sname =:= "umask") orelse
        (Sname =:= "getrlimit") orelse
        (Sname =:= "getuid") orelse
        (Sname =:= "getgid") orelse
        (Sname =:= "geteuid") orelse
        (Sname =:= "getegid") orelse
        (Sname =:= "getppid") orelse
        (Sname =:= "arch_prctl") orelse
        (Sname =:= "gettid") orelse
        (Sname =:= "futex") orelse
        (Sname =:= "getdents64") orelse
        (Sname =:= "clock_gettime") orelse
        (Sname =:= "exit_group") orelse
        (Sname =:= "openat") orelse
        (Sname =:= "mkdirat") orelse
        (Sname =:= "newfstatat") orelse
        (Sname =:= "unlinkat") orelse
        (Sname =:= "readlinkat") orelse
        (Sname =:= "renameat") orelse
        (Sname =:= "fchmodat") orelse
        (Sname =:= "ppoll") orelse
        (Sname =:= "dup3") orelse
        (Sname =:= "pipe2") orelse
        (Sname =:= "renameat2") orelse
        (Sname =:= "getrandom") orelse
        (Sname =:= "statx") orelse
        (Sname =:= "prctl") orelse
        (Sname =:= "accept4") orelse
        (Sname =:= "prlimit64") orelse
        (Sname =:= "seccomp") orelse
        (Sname =:= "close_range") orelse
        (Sname =:= "fchmod")).

%% Checks whether an operand refers to static imm-data or an immutable SSA value.
xa_air_v_op_immutable_p(Op, Valtbl, Blocks) ->
    case (xa_air_v_op_tag(Op) =:= 'imm-data') of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (xa_air_v_op_tag(Op) =:= var) of
                true ->
                    xa_air_v_val_immutable_p(xa_air_v_op_arg1(Op), Valtbl, Blocks);
                false -> nil
            end
    end.

%% Performs per-opcode operand, destination, immutability, and call-signature type checks across AIR instructions.
xa_air_v_check_inst_typing(Inst, Valtbl, Blocks, DataMap, FnMap, PrivP, FnName, BlkName, Errs) ->
    Opstr = al_str(xa_air_inst_op(Inst)),
    Args = xa_air_inst_args(Inst),
    Dsts = xa_air_inst_dsts(Inst),
    Src = xa_air_inst_src(Inst),
    Ndsts = xa_list_len(Dsts),
    D0ty = case (is_list(Dsts) andalso Dsts =/= []) of
        true -> xa_air_v_dst_type(al_car(Dsts));
        false -> nil
    end,
    case ((Opstr =:= "l.load") orelse
        (Opstr =:= "l.load.imm") orelse
        (Opstr =:= "l.load.vol") orelse
        (Opstr =:= "l.load.acq") orelse
        (Opstr =:= "l.load.sc")) of
        true -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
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
        OffOp = case ((is_list(Rem) andalso Rem =/= []) andalso al_pairp(al_cdr(Rem))) of
            true -> al_nth(1, Rem);
            false -> nil
        end,
        Bty = xa_air_v_op_type(BaseOp, Valtbl),
        Oty = xa_air_v_op_type(OffOp, Valtbl),
        E1 = case (Ndsts =:= 1) of
            true -> Errs;
            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " requires 1 dst"))
        end,
        E2 = case ((Mty =:= nil orelse Mty =:= []) orelse
            (D0ty =:= nil orelse D0ty =:= []) orelse
            al_truthy(xa_air_type_eq_p(D0ty, Mty))) of
            true -> E1;
            false -> xa_air_v_push_err(E1, FnName, BlkName, Src, (Opstr ++ " dst type mismatches imm-type"))
        end,
        E3 = case ((not (Bty =:= nil orelse Bty =:= [])) andalso
            (al_truthy(xa_air_v_type_is_p(Bty, "val")) orelse al_truthy(xa_air_v_type_is_p(Bty, "ptr")))) of
            true -> E2;
            false -> xa_air_v_push_err(E2, FnName, BlkName, Src, (Opstr ++ " base must be val or ptr"))
        end,
        E4 = case ((not (Oty =:= nil orelse Oty =:= [])) andalso al_truthy(xa_air_v_type_is_p(Oty, "i64"))) of
            true -> E3;
            false -> xa_air_v_push_err(E3, FnName, BlkName, Src, (Opstr ++ " offset must be i64"))
        end,
        case (Opstr =:= "l.load.imm") of
            true ->
                case ((xa_air_v_op_tag(BaseOp) =:= var) andalso
                    al_truthy(xa_air_v_val_immutable_p(xa_air_v_op_arg1(BaseOp), Valtbl, Blocks))) of
                    true -> E4;
                    false -> case (xa_air_v_op_tag(BaseOp) =:= 'imm-data') of
                        true -> E4;
                        false -> xa_air_v_push_err(E4, FnName, BlkName, Src, "l.load.imm requires immutable or constant base")
                    end
                end;
            false -> E4
        end;
        false -> case (Opstr =:= "l.loadx") of
            true -> HasTy_1 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
            Mty_1 = case al_truthy(HasTy_1) of
                true -> xa_air_v_op_arg1(al_car(Args));
                false -> nil
            end,
            Rem_1 = case al_truthy(HasTy_1) of
                true -> al_cdr(Args);
                false -> Args
            end,
            Bty_1 = case (is_list(Rem_1) andalso Rem_1 =/= []) of
                true -> xa_air_v_op_type(al_car(Rem_1), Valtbl);
                false -> nil
            end,
            Ity = case ((is_list(Rem_1) andalso Rem_1 =/= []) andalso al_pairp(al_cdr(Rem_1))) of
                true -> xa_air_v_op_type(al_nth(1, Rem_1), Valtbl);
                false -> nil
            end,
            E1_1 = case (Ndsts =:= 1) of
                true -> Errs;
                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.loadx requires 1 dst")
            end,
            E2_1 = case ((Mty_1 =:= nil orelse Mty_1 =:= []) orelse
                (D0ty =:= nil orelse D0ty =:= []) orelse
                al_truthy(xa_air_type_eq_p(D0ty, Mty_1))) of
                true -> E1_1;
                false -> xa_air_v_push_err(E1_1, FnName, BlkName, Src, "l.loadx dst type mismatches imm-type")
            end,
            E3_1 = case ((not (Bty_1 =:= nil orelse Bty_1 =:= [])) andalso
                (al_truthy(xa_air_v_type_is_p(Bty_1, "val")) orelse al_truthy(xa_air_v_type_is_p(Bty_1, "ptr")))) of
                true -> E2_1;
                false -> xa_air_v_push_err(E2_1, FnName, BlkName, Src, "l.loadx base must be val or ptr")
            end,
            case ((not (Ity =:= nil orelse Ity =:= [])) andalso al_truthy(xa_air_v_type_is_p(Ity, "i64"))) of
                true -> E3_1;
                false -> xa_air_v_push_err(E3_1, FnName, BlkName, Src, "l.loadx index must be i64")
            end;
            false -> case ((Opstr =:= "l.store") orelse (Opstr =:= "l.store.rel") orelse (Opstr =:= "l.store.sc")) of
                true -> HasTy_2 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                Mty_2 = case al_truthy(HasTy_2) of
                    true -> xa_air_v_op_arg1(al_car(Args));
                    false -> nil
                end,
                Rem_2 = case al_truthy(HasTy_2) of
                    true -> al_cdr(Args);
                    false -> Args
                end,
                Bty_2 = case (is_list(Rem_2) andalso Rem_2 =/= []) of
                    true -> xa_air_v_op_type(al_car(Rem_2), Valtbl);
                    false -> nil
                end,
                Oty_1 = case ((is_list(Rem_2) andalso Rem_2 =/= []) andalso al_pairp(al_cdr(Rem_2))) of
                    true -> xa_air_v_op_type(al_nth(1, Rem_2), Valtbl);
                    false -> nil
                end,
                Vop = case ((is_list(Rem_2) andalso Rem_2 =/= []) andalso al_pairp(al_cdr(al_cdr(Rem_2)))) of
                    true -> al_nth(2, Rem_2);
                    false -> nil
                end,
                Vty = xa_air_v_op_type(Vop, Valtbl),
                E1_2 = case (Ndsts =:= 0) of
                    true -> Errs;
                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " cannot have dsts"))
                end,
                E2_2 = case ((not (Bty_2 =:= nil orelse Bty_2 =:= [])) andalso
                    (al_truthy(xa_air_v_type_is_p(Bty_2, "val")) orelse al_truthy(xa_air_v_type_is_p(Bty_2, "ptr")))) of
                    true -> E1_2;
                    false -> xa_air_v_push_err(E1_2, FnName, BlkName, Src, (Opstr ++ " base must be val or ptr"))
                end,
                E3_2 = case ((not (Oty_1 =:= nil orelse Oty_1 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Oty_1, "i64"))) of
                    true -> E2_2;
                    false -> xa_air_v_push_err(E2_2, FnName, BlkName, Src, (Opstr ++ " offset must be i64"))
                end,
                E4_1 = case ((not (Vty =:= nil orelse Vty =:= [])) andalso
                    ((Mty_2 =:= nil orelse Mty_2 =:= []) orelse al_truthy(xa_air_type_eq_p(Vty, Mty_2)))) of
                    true -> E3_2;
                    false -> xa_air_v_push_err(E3_2, FnName, BlkName, Src, (Opstr ++ " stored value mismatches imm-type"))
                end,
                case (al_truthy(xa_air_v_type_is_p(Mty_2, "val")) andalso
                    (not al_truthy(xa_air_v_op_is_val_p(Vop, Valtbl, DataMap)))) of
                    true -> xa_air_v_push_err(E4_1, FnName, BlkName, Src, (Opstr ++ " val store requires tagged val operand"));
                    false -> E4_1
                end;
                false -> case (Opstr =:= "l.storex") of
                    true -> HasTy_3 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                    Mty_3 = case al_truthy(HasTy_3) of
                        true -> xa_air_v_op_arg1(al_car(Args));
                        false -> nil
                    end,
                    Rem_3 = case al_truthy(HasTy_3) of
                        true -> al_cdr(Args);
                        false -> Args
                    end,
                    Bty_3 = case (is_list(Rem_3) andalso Rem_3 =/= []) of
                        true -> xa_air_v_op_type(al_car(Rem_3), Valtbl);
                        false -> nil
                    end,
                    Ity_1 = case ((is_list(Rem_3) andalso Rem_3 =/= []) andalso al_pairp(al_cdr(Rem_3))) of
                        true -> xa_air_v_op_type(al_nth(1, Rem_3), Valtbl);
                        false -> nil
                    end,
                    Vop_1 = case (is_list(Rem_3) andalso Rem_3 =/= []) of
                        true -> al_car(lists:reverse(Rem_3));
                        false -> nil
                    end,
                    Vty_1 = xa_air_v_op_type(Vop_1, Valtbl),
                    E1_3 = case (Ndsts =:= 0) of
                        true -> Errs;
                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.storex cannot have dsts")
                    end,
                    E2_3 = case ((not (Bty_3 =:= nil orelse Bty_3 =:= [])) andalso
                        (al_truthy(xa_air_v_type_is_p(Bty_3, "val")) orelse al_truthy(xa_air_v_type_is_p(Bty_3, "ptr")))) of
                        true -> E1_3;
                        false -> xa_air_v_push_err(E1_3, FnName, BlkName, Src, "l.storex base must be val or ptr")
                    end,
                    E3_3 = case ((not (Ity_1 =:= nil orelse Ity_1 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Ity_1, "i64"))) of
                        true -> E2_3;
                        false -> xa_air_v_push_err(E2_3, FnName, BlkName, Src, "l.storex index must be i64")
                    end,
                    E4_2 = case ((not (Vty_1 =:= nil orelse Vty_1 =:= [])) andalso
                        ((Mty_3 =:= nil orelse Mty_3 =:= []) orelse al_truthy(xa_air_type_eq_p(Vty_1, Mty_3)))) of
                        true -> E3_3;
                        false -> xa_air_v_push_err(E3_3, FnName, BlkName, Src, "l.storex stored value mismatches imm-type")
                    end,
                    case (al_truthy(xa_air_v_type_is_p(Mty_3, "val")) andalso
                        (not al_truthy(xa_air_v_op_is_val_p(Vop_1, Valtbl, DataMap)))) of
                        true -> xa_air_v_push_err(E4_2, FnName, BlkName, Src, "l.storex val store requires tagged val operand");
                        false -> E4_2
                    end;
                    false -> case (Opstr =:= "l.store.wb") of
                        true -> Mops = xa_air_v_mem_operands(Args),
                        Mty_4 = al_nth(0, Mops),
                        BaseOp_1 = al_nth(1, Mops),
                        OffOp_1 = al_nth(2, Mops),
                        ValOp = al_nth(3, Mops),
                        Bty_4 = xa_air_v_op_type(BaseOp_1, Valtbl),
                        Oty_2 = xa_air_v_op_type(OffOp_1, Valtbl),
                        E1_4 = case (Ndsts =:= 0) of
                            true -> Errs;
                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.store.wb cannot have dsts")
                        end,
                        E2_4 = case ((Mty_4 =:= nil orelse Mty_4 =:= []) orelse al_truthy(xa_air_v_type_is_p(Mty_4, "val"))) of
                            true -> E1_4;
                            false -> xa_air_v_push_err(E1_4, FnName, BlkName, Src, "l.store.wb imm-type must be val")
                        end,
                        E3_4 = case ((not (Bty_4 =:= nil orelse Bty_4 =:= [])) andalso
                            (al_truthy(xa_air_v_type_is_p(Bty_4, "val")) orelse al_truthy(xa_air_v_type_is_p(Bty_4, "ptr")))) of
                            true -> E2_4;
                            false -> xa_air_v_push_err(E2_4, FnName, BlkName, Src, "l.store.wb base must be val or ptr")
                        end,
                        E4_3 = case ((not (Oty_2 =:= nil orelse Oty_2 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Oty_2, "i64"))) of
                            true -> E3_4;
                            false -> xa_air_v_push_err(E3_4, FnName, BlkName, Src, "l.store.wb offset must be i64")
                        end,
                        E5 = case al_truthy(xa_air_v_op_is_val_p(ValOp, Valtbl, DataMap)) of
                            true -> E4_3;
                            false -> xa_air_v_push_err(E4_3, FnName, BlkName, Src, "l.store.wb value must have tagged val type")
                        end,
                        case ((xa_air_v_op_tag(BaseOp_1) =:= 'imm-data') orelse
                            ((xa_air_v_op_tag(BaseOp_1) =:= var) andalso
                                al_truthy(xa_air_v_val_immutable_p(xa_air_v_op_arg1(BaseOp_1), Valtbl, Blocks)))) of
                            true -> xa_air_v_push_err(E5, FnName, BlkName, Src, "l.store.wb illegal on immutable or constant base");
                            false -> E5
                        end;
                        false -> case (Opstr =:= "l.bitcast") of
                            true -> HasTy_4 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                            Mty_5 = case al_truthy(HasTy_4) of
                                true -> xa_air_v_op_arg1(al_car(Args));
                                false -> nil
                            end,
                            SrcOp = case al_truthy(HasTy_4) of
                                true ->
                                    case al_pairp(al_cdr(Args)) of
                                        true -> al_nth(1, Args);
                                        false -> nil
                                    end;
                                false -> al_car(Args)
                            end,
                            Sty = xa_air_v_op_type(SrcOp, Valtbl),
                            E1_5 = case (Ndsts =:= 1) of
                                true -> Errs;
                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.bitcast requires 1 dst")
                            end,
                            E2_5 = case ((Mty_5 =:= nil orelse Mty_5 =:= []) orelse
                                (D0ty =:= nil orelse D0ty =:= []) orelse
                                al_truthy(xa_air_type_eq_p(D0ty, Mty_5))) of
                                true -> E1_5;
                                false -> xa_air_v_push_err(E1_5, FnName, BlkName, Src, "l.bitcast dst type mismatches imm-type")
                            end,
                            BadD = case (D0ty =:= nil orelse D0ty =:= []) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case xa_air_v_type_is_p(D0ty, "val") of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            case xa_air_v_type_is_p(D0ty, "ptr") of
                                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                _ ->
                                                    case xa_air_v_type_is_p(D0ty, "b1") of
                                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                        _ ->
                                                            xa_air_v_vec_type_p(D0ty)
                                                    end
                                            end
                                    end
                            end,
                            BadS = case (Sty =:= nil orelse Sty =:= []) of
                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                _ ->
                                    case xa_air_v_type_is_p(Sty, "val") of
                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                        _ ->
                                            case xa_air_v_type_is_p(Sty, "ptr") of
                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                _ ->
                                                    case xa_air_v_type_is_p(Sty, "b1") of
                                                        AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                        _ ->
                                                            xa_air_v_vec_type_p(Sty)
                                                    end
                                            end
                                    end
                            end,
                            case (al_truthy(BadD) orelse
                                al_truthy(BadS) orelse
                                (not (xa_air_type_bytes(D0ty) =:= xa_air_type_bytes(Sty)))) of
                                true ->
                                    xa_air_v_push_err(
                                        E2_5,
                                        FnName,
                                        BlkName,
                                        Src,
                                        xa_cat4("Illegal l.bitcast between ", format_sexp(Sty), " and ", format_sexp(D0ty))
                                    );
                                false -> E2_5
                            end;
                            false -> case (Opstr =:= "l.val.bits") of
                                true -> Vty_2 = case (is_list(Args) andalso Args =/= []) of
                                    true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                    false -> nil
                                end,
                                E1_6 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "i64"))) of
                                    true -> Errs;
                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.val.bits must produce 1 i64 dst")
                                end,
                                case ((not (Vty_2 =:= nil orelse Vty_2 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Vty_2, "val"))) of
                                    true -> E1_6;
                                    false -> xa_air_v_push_err(E1_6, FnName, BlkName, Src, "l.val.bits arg0 must have type val")
                                end;
                                false -> case (Opstr =:= "l.fix.word") of
                                    true -> Wty = case (is_list(Args) andalso Args =/= []) of
                                        true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                        false -> nil
                                    end,
                                    E1_7 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "val"))) of
                                        true -> Errs;
                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.fix.word must produce 1 val dst")
                                    end,
                                    case ((not (Wty =:= nil orelse Wty =:= [])) andalso al_truthy(xa_air_v_type_is_p(Wty, "i64"))) of
                                        true -> E1_7;
                                        false -> xa_air_v_push_err(E1_7, FnName, BlkName, Src, "l.fix.word arg0 must have type i64")
                                    end;
                                    false -> case ((Opstr =:= "l.alloc") orelse (Opstr =:= "l.alloc.fill")) of
                                        true -> Nty = case (is_list(Args) andalso Args =/= []) of
                                            true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                            false -> nil
                                        end,
                                        Hty = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                            true -> xa_air_v_op_type(al_nth(1, Args), Valtbl);
                                            false -> nil
                                        end,
                                        E1_8 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "ptr"))) of
                                            true -> Errs;
                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " must produce 1 ptr dst"))
                                        end,
                                        E2_6 = case ((not (Nty =:= nil orelse Nty =:= [])) andalso al_truthy(xa_air_v_type_is_p(Nty, "i64"))) of
                                            true -> E1_8;
                                            false -> xa_air_v_push_err(E1_8, FnName, BlkName, Src, (Opstr ++ " size must be i64"))
                                        end,
                                        E3_5 = case ((not (Hty =:= nil orelse Hty =:= [])) andalso al_truthy(xa_air_v_type_is_p(Hty, "i64"))) of
                                            true -> E2_6;
                                            false -> xa_air_v_push_err(E2_6, FnName, BlkName, Src, (Opstr ++ " header must be i64"))
                                        end,
                                        case (Opstr =:= "l.alloc.fill") of
                                            true ->
                                                Fty = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(al_cdr(Args)))) of
                                                    true -> xa_air_v_op_type(al_nth(2, Args), Valtbl);
                                                    false -> nil
                                                end,
                                                case ((Fty =:= nil orelse Fty =:= []) orelse
                                                    al_truthy(xa_air_v_vec_type_p(Fty)) orelse
                                                    al_truthy(xa_air_v_type_is_p(Fty, "ptr"))) of
                                                    true ->
                                                        xa_air_v_push_err(
                                                            E3_5,
                                                            FnName,
                                                            BlkName,
                                                            Src,
                                                            "l.alloc.fill fill operand must be a non-ptr scalar or val"
                                                        );
                                                    false -> E3_5
                                                end;
                                            false -> E3_5
                                        end;
                                        false -> case (Opstr =:= "l.tag") of
                                            true -> Pty = case (is_list(Args) andalso Args =/= []) of
                                                true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                                false -> nil
                                            end,
                                            TOp = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                true -> al_nth(1, Args);
                                                false -> nil
                                            end,
                                            E1_9 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "val"))) of
                                                true -> Errs;
                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.tag must produce 1 val dst")
                                            end,
                                            E2_7 = case ((not (Pty =:= nil orelse Pty =:= [])) andalso al_truthy(xa_air_v_type_is_p(Pty, "ptr"))) of
                                                true -> E1_9;
                                                false -> xa_air_v_push_err(E1_9, FnName, BlkName, Src, "l.tag arg0 must have type ptr")
                                            end,
                                            case (xa_air_v_op_tag(TOp) =:= 'imm-i') of
                                                true ->
                                                    Tg = xa_air_v_op_arg1(TOp),
                                                    case ((Tg >= 1) andalso (Tg =< 6)) of
                                                        true -> E2_7;
                                                        false ->
                                                            xa_air_v_push_err(
                                                                E2_7,
                                                                FnName,
                                                                BlkName,
                                                                Src,
                                                                ("l.tag immediate tag must be in 1..6, got " ++ al_str(Tg))
                                                            )
                                                    end;
                                                false -> xa_air_v_push_err(E2_7, FnName, BlkName, Src, "l.tag arg1 must be imm-i in 1..6")
                                            end;
                                            false -> case (Opstr =:= "l.addr") of
                                                true -> Vty_3 = case (is_list(Args) andalso Args =/= []) of
                                                    true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                                    false -> nil
                                                end,
                                                E1_10 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "ptr"))) of
                                                    true -> Errs;
                                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.addr must produce 1 ptr dst")
                                                end,
                                                case ((not (Vty_3 =:= nil orelse Vty_3 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Vty_3, "val"))) of
                                                    true -> E1_10;
                                                    false -> xa_air_v_push_err(E1_10, FnName, BlkName, Src, "l.addr arg0 must have type val")
                                                end;
                                                false -> case ((Opstr =:= "l.add") orelse
                                                    (Opstr =:= "l.sub") orelse
                                                    (Opstr =:= "l.mul") orelse
                                                    (Opstr =:= "l.and") orelse
                                                    (Opstr =:= "l.or") orelse
                                                    (Opstr =:= "l.xor") orelse
                                                    (Opstr =:= "l.shl") orelse
                                                    (Opstr =:= "l.shr") orelse
                                                    (Opstr =:= "l.sar") orelse
                                                    (Opstr =:= "l.sdiv") orelse
                                                    (Opstr =:= "l.udiv") orelse
                                                    (Opstr =:= "l.srem") orelse
                                                    (Opstr =:= "l.urem") orelse
                                                    (Opstr =:= "l.mulh") orelse
                                                    (Opstr =:= "l.umulh") orelse
                                                    (Opstr =:= "l.not") orelse
                                                    (Opstr =:= "l.neg") orelse
                                                    (Opstr =:= "l.popcnt") orelse
                                                    (Opstr =:= "l.clz") orelse
                                                    (Opstr =:= "l.ctz") orelse
                                                    (Opstr =:= "l.bswap") orelse
                                                    (Opstr =:= "l.rotr32")) of
                                                    true -> E1_11 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_raw_int_type_p(D0ty))) of
                                                        true -> Errs;
                                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " must produce 1 raw integer dst"))
                                                    end,
                                                    xa_air_v_check_all_args_raw_int(Args, Valtbl, FnName, BlkName, Src, Opstr, E1_11);
                                                    false -> case ((Opstr =:= "l.zext") orelse (Opstr =:= "l.sext") orelse (Opstr =:= "l.trunc")) of
                                                        true -> HasTy_5 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                        Mty_6 = case al_truthy(HasTy_5) of
                                                            true -> xa_air_v_op_arg1(al_car(Args));
                                                            false -> nil
                                                        end,
                                                        SrcOp_1 = case al_truthy(HasTy_5) of
                                                            true ->
                                                                case al_pairp(al_cdr(Args)) of
                                                                    true -> al_nth(1, Args);
                                                                    false -> nil
                                                                end;
                                                            false -> al_car(Args)
                                                        end,
                                                        Sty_1 = xa_air_v_op_type(SrcOp_1, Valtbl),
                                                        E1_12 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_raw_int_type_p(D0ty))) of
                                                            true -> Errs;
                                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " must produce 1 raw integer dst"))
                                                        end,
                                                        E2_8 = case ((Mty_6 =:= nil orelse Mty_6 =:= []) orelse
                                                            (D0ty =:= nil orelse D0ty =:= []) orelse
                                                            al_truthy(xa_air_type_eq_p(D0ty, Mty_6))) of
                                                            true -> E1_12;
                                                            false -> xa_air_v_push_err(E1_12, FnName, BlkName, Src, (Opstr ++ " dst type mismatches imm-type"))
                                                        end,
                                                        case ((not (Sty_1 =:= nil orelse Sty_1 =:= [])) andalso
                                                            (al_truthy(xa_air_v_raw_int_type_p(Sty_1)) orelse
                                                                ((Opstr =:= "l.zext") andalso al_truthy(xa_air_v_type_is_p(Sty_1, "b1"))))) of
                                                            true -> E2_8;
                                                            false ->
                                                                xa_air_v_push_err(
                                                                    E2_8,
                                                                    FnName,
                                                                    BlkName,
                                                                    Src,
                                                                    (Opstr ++ " invalid source type " ++ format_sexp(Sty_1))
                                                                )
                                                        end;
                                                        false -> case ((Opstr =:= "l.add.ovf") orelse
                                                            (Opstr =:= "l.sub.ovf") orelse
                                                            (Opstr =:= "l.mul.ovf") orelse
                                                            (Opstr =:= "l.add.c") orelse
                                                            (Opstr =:= "l.sub.c")) of
                                                            true -> E1_13 = case ((Ndsts =:= 2) andalso
                                                                al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(al_nth(0, Dsts)), "i64")) andalso
                                                                al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(al_nth(1, Dsts)), "b1"))) of
                                                                true -> Errs;
                                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " must have dsts (i64 b1)"))
                                                            end,
                                                            xa_air_v_check_all_args_type(Args, "i64", Valtbl, FnName, BlkName, Src, Opstr, E1_13);
                                                            false -> case ((Opstr =:= "l.eq") orelse
                                                                (Opstr =:= "l.ne") orelse
                                                                (Opstr =:= "l.lt") orelse
                                                                (Opstr =:= "l.le") orelse
                                                                (Opstr =:= "l.gt") orelse
                                                                (Opstr =:= "l.ge") orelse
                                                                (Opstr =:= "l.ult") orelse
                                                                (Opstr =:= "l.ule") orelse
                                                                (Opstr =:= "l.ugt") orelse
                                                                (Opstr =:= "l.uge")) of
                                                                true -> E1_14 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "b1"))) of
                                                                    true -> Errs;
                                                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " must produce 1 b1 dst"))
                                                                end,
                                                                xa_air_v_check_all_args_int_or_ptr(Args, Valtbl, FnName, BlkName, Src, Opstr, E1_14);
                                                                false -> case (Opstr =:= "l.fcmp") of
                                                                    true -> Rem_4 = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                                                                        true -> al_cdr(Args);
                                                                        false -> Args
                                                                    end,
                                                                    A0ty = case (is_list(Rem_4) andalso Rem_4 =/= []) of
                                                                        true -> xa_air_v_op_type(al_nth(0, Rem_4), Valtbl);
                                                                        false -> nil
                                                                    end,
                                                                    A1ty = case ((is_list(Rem_4) andalso Rem_4 =/= []) andalso al_pairp(al_cdr(Rem_4))) of
                                                                        true -> xa_air_v_op_type(al_nth(1, Rem_4), Valtbl);
                                                                        false -> nil
                                                                    end,
                                                                    E1_15 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "b1"))) of
                                                                        true -> Errs;
                                                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.fcmp must produce 1 b1 dst")
                                                                    end,
                                                                    case (al_truthy(xa_air_v_float_type_p(A0ty)) andalso
                                                                        al_truthy(xa_air_v_float_type_p(A1ty)) andalso
                                                                        al_truthy(xa_air_type_eq_p(A0ty, A1ty))) of
                                                                        true -> E1_15;
                                                                        false -> xa_air_v_push_err(E1_15, FnName, BlkName, Src, "l.fcmp expects matching float operands")
                                                                    end;
                                                                    false -> case (Opstr =:= "l.select") of
                                                                        true -> Cty = case (is_list(Args) andalso Args =/= []) of
                                                                            true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                                                            false -> nil
                                                                        end,
                                                                        T1 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                            true -> xa_air_v_op_type(al_nth(1, Args), Valtbl);
                                                                            false -> nil
                                                                        end,
                                                                        T2 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(al_cdr(Args)))) of
                                                                            true -> xa_air_v_op_type(al_nth(2, Args), Valtbl);
                                                                            false -> nil
                                                                        end,
                                                                        E1_16 = case (Ndsts =:= 1) of
                                                                            true -> Errs;
                                                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.select requires 1 dst")
                                                                        end,
                                                                        E2_9 = case ((not (Cty =:= nil orelse Cty =:= [])) andalso al_truthy(xa_air_v_type_is_p(Cty, "b1"))) of
                                                                            true -> E1_16;
                                                                            false -> xa_air_v_push_err(E1_16, FnName, BlkName, Src, "l.select cond must be b1")
                                                                        end,
                                                                        case ((not (D0ty =:= nil orelse D0ty =:= [])) andalso
                                                                            (not (T1 =:= nil orelse T1 =:= [])) andalso
                                                                            (not (T2 =:= nil orelse T2 =:= [])) andalso
                                                                            al_truthy(xa_air_type_eq_p(D0ty, T1)) andalso
                                                                            al_truthy(xa_air_type_eq_p(D0ty, T2))) of
                                                                            true -> E2_9;
                                                                            false -> xa_air_v_push_err(E2_9, FnName, BlkName, Src, "l.select arm types must match dst type")
                                                                        end;
                                                                        false -> case ((Opstr =:= "l.fadd") orelse
                                                                            (Opstr =:= "l.fsub") orelse
                                                                            (Opstr =:= "l.fmul") orelse
                                                                            (Opstr =:= "l.fdiv") orelse
                                                                            (Opstr =:= "l.fsqrt") orelse
                                                                            (Opstr =:= "l.fma")) of
                                                                            true -> E1_17 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_float_type_p(D0ty))) of
                                                                                true -> Errs;
                                                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " must produce 1 float dst"))
                                                                            end,
                                                                            xa_air_v_check_all_args_type(Args, D0ty, Valtbl, FnName, BlkName, Src, Opstr, E1_17);
                                                                            false -> case (Opstr =:= "l.cvt.i64.f64") of
                                                                                true -> E1_18 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "i64"))) of
                                                                                    true -> Errs;
                                                                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.cvt.i64.f64 must produce i64")
                                                                                end,
                                                                                xa_air_v_check_all_args_type(Args, "f64", Valtbl, FnName, BlkName, Src, Opstr, E1_18);
                                                                                false -> case (Opstr =:= "l.cvt.f64.i64") of
                                                                                    true -> E1_19 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "f64"))) of
                                                                                        true -> Errs;
                                                                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.cvt.f64.i64 must produce f64")
                                                                                    end,
                                                                                    xa_air_v_check_all_args_type(Args, "i64", Valtbl, FnName, BlkName, Src, Opstr, E1_19);
                                                                                    false -> case (Opstr =:= "l.cvt.f32.f64") of
                                                                                        true -> E1_20 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "f32"))) of
                                                                                            true -> Errs;
                                                                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.cvt.f32.f64 must produce f32")
                                                                                        end,
                                                                                        xa_air_v_check_all_args_type(Args, "f64", Valtbl, FnName, BlkName, Src, Opstr, E1_20);
                                                                                        false -> case (Opstr =:= "l.cvt.f64.f32") of
                                                                                            true -> E1_21 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "f64"))) of
                                                                                                true -> Errs;
                                                                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.cvt.f64.f32 must produce f64")
                                                                                            end,
                                                                                            xa_air_v_check_all_args_type(Args, "f32", Valtbl, FnName, BlkName, Src, Opstr, E1_21);
                                                                                            false -> case (Opstr =:= "l.cas") of
                                                                                                true -> HasTy_6 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                Mty_7 = case al_truthy(HasTy_6) of
                                                                                                    true -> xa_air_v_op_arg1(al_car(Args));
                                                                                                    false -> nil
                                                                                                end,
                                                                                                Rem_5 = case al_truthy(HasTy_6) of
                                                                                                    true -> al_cdr(Args);
                                                                                                    false -> Args
                                                                                                end,
                                                                                                Bty_5 = case (is_list(Rem_5) andalso Rem_5 =/= []) of
                                                                                                    true -> xa_air_v_op_type(al_nth(0, Rem_5), Valtbl);
                                                                                                    false -> nil
                                                                                                end,
                                                                                                Oty_3 = case ((is_list(Rem_5) andalso Rem_5 =/= []) andalso al_pairp(al_cdr(Rem_5))) of
                                                                                                    true -> xa_air_v_op_type(al_nth(1, Rem_5), Valtbl);
                                                                                                    false -> nil
                                                                                                end,
                                                                                                Oldty = case ((is_list(Rem_5) andalso Rem_5 =/= []) andalso al_pairp(al_cdr(al_cdr(Rem_5)))) of
                                                                                                    true -> xa_air_v_op_type(al_nth(2, Rem_5), Valtbl);
                                                                                                    false -> nil
                                                                                                end,
                                                                                                Newty = case ((is_list(Rem_5) andalso Rem_5 =/= []) andalso al_pairp(al_cdr(al_cdr(al_cdr(Rem_5))))) of
                                                                                                    true -> xa_air_v_op_type(al_nth(3, Rem_5), Valtbl);
                                                                                                    false -> nil
                                                                                                end,
                                                                                                E1_22 = case ((Ndsts =:= 1) orelse (Ndsts =:= 2)) of
                                                                                                    true -> Errs;
                                                                                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.cas must have 1 or 2 dsts")
                                                                                                end,
                                                                                                E2_10 = case ((not (Bty_5 =:= nil orelse Bty_5 =:= [])) andalso
                                                                                                    (al_truthy(xa_air_v_type_is_p(Bty_5, "val")) orelse al_truthy(xa_air_v_type_is_p(Bty_5, "ptr")))) of
                                                                                                    true -> E1_22;
                                                                                                    false -> xa_air_v_push_err(E1_22, FnName, BlkName, Src, "l.cas base must be val or ptr")
                                                                                                end,
                                                                                                E3_6 = case ((not (Oty_3 =:= nil orelse Oty_3 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Oty_3, "i64"))) of
                                                                                                    true -> E2_10;
                                                                                                    false -> xa_air_v_push_err(E2_10, FnName, BlkName, Src, "l.cas offset must be i64")
                                                                                                end,
                                                                                                case ((not (Mty_7 =:= nil orelse Mty_7 =:= [])) andalso
                                                                                                    (not (Oldty =:= nil orelse Oldty =:= [])) andalso
                                                                                                    (not (Newty =:= nil orelse Newty =:= [])) andalso
                                                                                                    al_truthy(xa_air_type_eq_p(Oldty, Mty_7)) andalso
                                                                                                    al_truthy(xa_air_type_eq_p(Newty, Mty_7))) of
                                                                                                    true -> E3_6;
                                                                                                    false -> xa_air_v_push_err(E3_6, FnName, BlkName, Src, "l.cas old/new types must match imm-type")
                                                                                                end;
                                                                                                false -> case ((Opstr =:= "l.xchg") orelse (Opstr =:= "l.xadd")) of
                                                                                                    true -> HasTy_7 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                    Mty_8 = case al_truthy(HasTy_7) of
                                                                                                        true -> xa_air_v_op_arg1(al_car(Args));
                                                                                                        false -> nil
                                                                                                    end,
                                                                                                    Rem_6 = case al_truthy(HasTy_7) of
                                                                                                        true -> al_cdr(Args);
                                                                                                        false -> Args
                                                                                                    end,
                                                                                                    Bty_6 = case (is_list(Rem_6) andalso Rem_6 =/= []) of
                                                                                                        true -> xa_air_v_op_type(al_nth(0, Rem_6), Valtbl);
                                                                                                        false -> nil
                                                                                                    end,
                                                                                                    Oty_4 = case ((is_list(Rem_6) andalso Rem_6 =/= []) andalso al_pairp(al_cdr(Rem_6))) of
                                                                                                        true -> xa_air_v_op_type(al_nth(1, Rem_6), Valtbl);
                                                                                                        false -> nil
                                                                                                    end,
                                                                                                    Vty_4 = case ((is_list(Rem_6) andalso Rem_6 =/= []) andalso al_pairp(al_cdr(al_cdr(Rem_6)))) of
                                                                                                        true -> xa_air_v_op_type(al_nth(2, Rem_6), Valtbl);
                                                                                                        false -> nil
                                                                                                    end,
                                                                                                    E1_23 = case ((Ndsts =:= 1) andalso
                                                                                                        ((Mty_8 =:= nil orelse Mty_8 =:= []) orelse al_truthy(xa_air_type_eq_p(D0ty, Mty_8)))) of
                                                                                                        true -> Errs;
                                                                                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " dst must match imm-type"))
                                                                                                    end,
                                                                                                    E2_11 = case ((not (Bty_6 =:= nil orelse Bty_6 =:= [])) andalso
                                                                                                        (al_truthy(xa_air_v_type_is_p(Bty_6, "val")) orelse al_truthy(xa_air_v_type_is_p(Bty_6, "ptr")))) of
                                                                                                        true -> E1_23;
                                                                                                        false -> xa_air_v_push_err(E1_23, FnName, BlkName, Src, (Opstr ++ " base must be val or ptr"))
                                                                                                    end,
                                                                                                    E3_7 = case ((not (Oty_4 =:= nil orelse Oty_4 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Oty_4, "i64"))) of
                                                                                                        true -> E2_11;
                                                                                                        false -> xa_air_v_push_err(E2_11, FnName, BlkName, Src, (Opstr ++ " offset must be i64"))
                                                                                                    end,
                                                                                                    case ((not (Vty_4 =:= nil orelse Vty_4 =:= [])) andalso
                                                                                                        ((Mty_8 =:= nil orelse Mty_8 =:= []) orelse al_truthy(xa_air_type_eq_p(Vty_4, Mty_8)))) of
                                                                                                        true -> E3_7;
                                                                                                        false -> xa_air_v_push_err(E3_7, FnName, BlkName, Src, (Opstr ++ " value must match imm-type"))
                                                                                                    end;
                                                                                                    false -> case (Opstr =:= "h.refine") of
                                                                                                        true -> A0 = case (is_list(Args) andalso Args =/= []) of
                                                                                                            true -> al_nth(0, Args);
                                                                                                            false -> nil
                                                                                                        end,
                                                                                                        A1 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                                                            true -> al_nth(1, Args);
                                                                                                            false -> nil
                                                                                                        end,
                                                                                                        A0ty_1 = xa_air_v_op_type(A0, Valtbl),
                                                                                                        E1_24 = case ((Ndsts =:= 1) andalso
                                                                                                            (not (A0ty_1 =:= nil orelse A0ty_1 =:= [])) andalso
                                                                                                            al_truthy(xa_air_type_eq_p(D0ty, A0ty_1))) of
                                                                                                            true -> Errs;
                                                                                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "h.refine dst type must match input type")
                                                                                                        end,
                                                                                                        case ((xa_air_v_op_tag(A1) =:= 'imm-fact') andalso
                                                                                                            al_truthy(xa_air_fact_dyn_p(xa_air_v_op_arg1(A1)))) of
                                                                                                            true -> E1_24;
                                                                                                            false ->
                                                                                                                xa_air_v_push_err(
                                                                                                                    E1_24,
                                                                                                                    FnName,
                                                                                                                    BlkName,
                                                                                                                    Src,
                                                                                                                    "h.refine fact must be dynamically checkable (unique/young/immutable/noescape forbidden)"
                                                                                                                )
                                                                                                        end;
                                                                                                        false -> case (Opstr =:= "h.f64.unbox") of
                                                                                                            true -> E1_25 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "f64"))) of
                                                                                                                true -> Errs;
                                                                                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "h.f64.unbox must produce f64")
                                                                                                            end,
                                                                                                            xa_air_v_check_all_args_type(Args, "val", Valtbl, FnName, BlkName, Src, Opstr, E1_25);
                                                                                                            false -> case (Opstr =:= "h.f64.box") of
                                                                                                                true -> E1_26 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "val"))) of
                                                                                                                    true -> Errs;
                                                                                                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "h.f64.box must produce val")
                                                                                                                end,
                                                                                                                xa_air_v_check_all_args_type(Args, "f64", Valtbl, FnName, BlkName, Src, Opstr, E1_26);
                                                                                                                false -> case ((Opstr =:= "h.is") orelse
                                                                                                                    (Opstr =:= "h.null?") orelse
                                                                                                                    (Opstr =:= "h.fx.eq") orelse
                                                                                                                    (Opstr =:= "h.fx.lt") orelse
                                                                                                                    (Opstr =:= "h.fx.le") orelse
                                                                                                                    (Opstr =:= "h.fx.gt") orelse
                                                                                                                    (Opstr =:= "h.fx.ge") orelse
                                                                                                                    (Opstr =:= "h.num.eq") orelse
                                                                                                                    (Opstr =:= "h.lt") orelse
                                                                                                                    (Opstr =:= "h.le") orelse
                                                                                                                    (Opstr =:= "h.gt") orelse
                                                                                                                    (Opstr =:= "h.ge") orelse
                                                                                                                    (Opstr =:= "h.eq") orelse
                                                                                                                    (Opstr =:= "h.ne") orelse
                                                                                                                    (Opstr =:= "h.equal")) of
                                                                                                                    true -> E1_27 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "b1"))) of
                                                                                                                        true -> Errs;
                                                                                                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " must produce b1"))
                                                                                                                    end,
                                                                                                                    Vargs = case ((Opstr =:= "h.is") andalso
                                                                                                                        (is_list(Args) andalso Args =/= []) andalso
                                                                                                                        (xa_air_v_op_tag(al_car(Args)) =:= 'imm-kind')) of
                                                                                                                        true -> al_cdr(Args);
                                                                                                                        false -> Args
                                                                                                                    end,
                                                                                                                    xa_air_v_check_all_args_type(Vargs, "val", Valtbl, FnName, BlkName, Src, Opstr, E1_27);
                                                                                                                    false -> case (Opstr =:= "h.const") of
                                                                                                                        true -> E1_28 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "val"))) of
                                                                                                                            true -> Errs;
                                                                                                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "h.const must produce 1 val dst")
                                                                                                                        end,
                                                                                                                        A0_1 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                            true -> al_car(Args);
                                                                                                                            false -> nil
                                                                                                                        end,
                                                                                                                        case ((PrivP =:= nil orelse PrivP =:= []) andalso (xa_air_v_op_tag(A0_1) =:= 'imm-data')) of
                                                                                                                            true ->
                                                                                                                                Dk = xa_sb_get_val(xa_air_v_op_arg1(A0_1), DataMap),
                                                                                                                                case (al_truthy(xa_air_v_data_kind_val_p(Dk)) orelse (Dk =:= "f64")) of
                                                                                                                                    true -> E1_28;
                                                                                                                                    false ->
                                                                                                                                        xa_air_v_push_err(
                                                                                                                                            E1_28,
                                                                                                                                            FnName,
                                                                                                                                            BlkName,
                                                                                                                                            Src,
                                                                                                                                            ("h.const cannot load non-val data kind " ++ al_str(Dk))
                                                                                                                                        )
                                                                                                                                end;
                                                                                                                            false -> E1_28
                                                                                                                        end;
                                                                                                                        false -> case ((Opstr =:= "h.check") orelse
                                                                                                                            (Opstr =:= "h.add") orelse
                                                                                                                            (Opstr =:= "h.sub") orelse
                                                                                                                            (Opstr =:= "h.mul") orelse
                                                                                                                            (Opstr =:= "h.div") orelse
                                                                                                                            (Opstr =:= "h.mod") orelse
                                                                                                                            (Opstr =:= "h.fx.add") orelse
                                                                                                                            (Opstr =:= "h.fx.sub") orelse
                                                                                                                            (Opstr =:= "h.fx.mul") orelse
                                                                                                                            (Opstr =:= "h.fx.div") orelse
                                                                                                                            (Opstr =:= "h.fx.mod") orelse
                                                                                                                            (Opstr =:= "h.fx.and") orelse
                                                                                                                            (Opstr =:= "h.fx.or") orelse
                                                                                                                            (Opstr =:= "h.fx.xor") orelse
                                                                                                                            (Opstr =:= "h.fx.shl") orelse
                                                                                                                            (Opstr =:= "h.fx.shr") orelse
                                                                                                                            (Opstr =:= "h.cons") orelse
                                                                                                                            (Opstr =:= "h.car") orelse
                                                                                                                            (Opstr =:= "h.cdr") orelse
                                                                                                                            (Opstr =:= "h.vec.new") orelse
                                                                                                                            (Opstr =:= "h.vec.len") orelse
                                                                                                                            (Opstr =:= "h.str.len") orelse
                                                                                                                            (Opstr =:= "h.str.cat") orelse
                                                                                                                            (Opstr =:= "h.map.get") orelse
                                                                                                                            (Opstr =:= "h.map.put") orelse
                                                                                                                            (Opstr =:= "h.map.put.reuse") orelse
                                                                                                                            (Opstr =:= "h.rev.reuse")) of
                                                                                                                            true -> E1_29 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "val"))) of
                                                                                                                                true -> Errs;
                                                                                                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " must produce 1 val dst"))
                                                                                                                            end,
                                                                                                                            Vargs_1 = case ((Opstr =:= "h.check") andalso
                                                                                                                                (is_list(Args) andalso Args =/= []) andalso
                                                                                                                                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-kind')) of
                                                                                                                                true -> al_cdr(Args);
                                                                                                                                false -> Args
                                                                                                                            end,
                                                                                                                            xa_air_v_check_all_args_type(Vargs_1, "val", Valtbl, FnName, BlkName, Src, Opstr, E1_29);
                                                                                                                            false -> case ((Opstr =:= "h.vec.ref") orelse
                                                                                                                                (Opstr =:= "h.vec.set") orelse
                                                                                                                                (Opstr =:= "h.vec.set.reuse") orelse
                                                                                                                                (Opstr =:= "h.str.byte")) of
                                                                                                                                true -> E1_30 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "val"))) of
                                                                                                                                    true -> Errs;
                                                                                                                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " must produce 1 val dst"))
                                                                                                                                end,
                                                                                                                                A0ty_2 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                    true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                                                                                                                    false -> nil
                                                                                                                                end,
                                                                                                                                A1ty_1 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                                                                                    true -> xa_air_v_op_type(al_nth(1, Args), Valtbl);
                                                                                                                                    false -> nil
                                                                                                                                end,
                                                                                                                                E2_12 = case ((not (A0ty_2 =:= nil orelse A0ty_2 =:= [])) andalso
                                                                                                                                    al_truthy(xa_air_v_type_is_p(A0ty_2, "val"))) of
                                                                                                                                    true -> E1_30;
                                                                                                                                    false -> xa_air_v_push_err(E1_30, FnName, BlkName, Src, (Opstr ++ " arg0 must be val"))
                                                                                                                                end,
                                                                                                                                E3_8 = case ((not (A1ty_1 =:= nil orelse A1ty_1 =:= [])) andalso
                                                                                                                                    (al_truthy(xa_air_v_type_is_p(A1ty_1, "val")) orelse
                                                                                                                                        al_truthy(xa_air_v_type_is_p(A1ty_1, "i64")))) of
                                                                                                                                    true -> E2_12;
                                                                                                                                    false -> xa_air_v_push_err(E2_12, FnName, BlkName, Src, (Opstr ++ " index must be val or i64"))
                                                                                                                                end,
                                                                                                                                case ((Opstr =:= "h.vec.set") orelse (Opstr =:= "h.vec.set.reuse")) of
                                                                                                                                    true ->
                                                                                                                                        A2ty = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(al_cdr(Args)))) of
                                                                                                                                            true -> xa_air_v_op_type(al_nth(2, Args), Valtbl);
                                                                                                                                            false -> nil
                                                                                                                                        end,
                                                                                                                                        case ((not (A2ty =:= nil orelse A2ty =:= [])) andalso al_truthy(xa_air_v_type_is_p(A2ty, "val"))) of
                                                                                                                                            true -> E3_8;
                                                                                                                                            false -> xa_air_v_push_err(E3_8, FnName, BlkName, Src, (Opstr ++ " elem must be val"))
                                                                                                                                        end;
                                                                                                                                    false -> E3_8
                                                                                                                                end;
                                                                                                                                false -> case (Opstr =:= "h.arena.exit") of
                                                                                                                                    true -> E1_31 = case (Ndsts =:= xa_list_len(Args)) of
                                                                                                                                        true -> Errs;
                                                                                                                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "h.arena.exit dst count must equal arg count")
                                                                                                                                    end,
                                                                                                                                    xa_air_v_check_all_args_type(Args, "val", Valtbl, FnName, BlkName, Src, Opstr, E1_31);
                                                                                                                                    false -> case (Opstr =:= "v.load") of
                                                                                                                                        true -> HasTy_8 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                        Mty_9 = case al_truthy(HasTy_8) of
                                                                                                                                            true -> xa_air_v_op_arg1(al_car(Args));
                                                                                                                                            false -> nil
                                                                                                                                        end,
                                                                                                                                        Rem_7 = case al_truthy(HasTy_8) of
                                                                                                                                            true -> al_cdr(Args);
                                                                                                                                            false -> Args
                                                                                                                                        end,
                                                                                                                                        Bty_7 = case (is_list(Rem_7) andalso Rem_7 =/= []) of
                                                                                                                                            true -> xa_air_v_op_type(al_nth(0, Rem_7), Valtbl);
                                                                                                                                            false -> nil
                                                                                                                                        end,
                                                                                                                                        Oty_5 = case ((is_list(Rem_7) andalso Rem_7 =/= []) andalso al_pairp(al_cdr(Rem_7))) of
                                                                                                                                            true -> xa_air_v_op_type(al_nth(1, Rem_7), Valtbl);
                                                                                                                                            false -> nil
                                                                                                                                        end,
                                                                                                                                        E1_32 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_vec_type_p(D0ty))) of
                                                                                                                                            true -> Errs;
                                                                                                                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "v.load must produce vec dst")
                                                                                                                                        end,
                                                                                                                                        E2_13 = case ((Mty_9 =:= nil orelse Mty_9 =:= []) orelse
                                                                                                                                            (D0ty =:= nil orelse D0ty =:= []) orelse
                                                                                                                                            al_truthy(xa_air_type_eq_p(D0ty, Mty_9))) of
                                                                                                                                            true -> E1_32;
                                                                                                                                            false -> xa_air_v_push_err(E1_32, FnName, BlkName, Src, "v.load dst mismatches imm-type")
                                                                                                                                        end,
                                                                                                                                        E3_9 = case ((not (Bty_7 =:= nil orelse Bty_7 =:= [])) andalso
                                                                                                                                            (al_truthy(xa_air_v_type_is_p(Bty_7, "val")) orelse al_truthy(xa_air_v_type_is_p(Bty_7, "ptr")))) of
                                                                                                                                            true -> E2_13;
                                                                                                                                            false -> xa_air_v_push_err(E2_13, FnName, BlkName, Src, "v.load base must be val or ptr")
                                                                                                                                        end,
                                                                                                                                        case ((not (Oty_5 =:= nil orelse Oty_5 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Oty_5, "i64"))) of
                                                                                                                                            true -> E3_9;
                                                                                                                                            false -> xa_air_v_push_err(E3_9, FnName, BlkName, Src, "v.load offset must be i64")
                                                                                                                                        end;
                                                                                                                                        false -> case (Opstr =:= "v.store") of
                                                                                                                                            true -> HasTy_9 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                            Mty_10 = case al_truthy(HasTy_9) of
                                                                                                                                                true -> xa_air_v_op_arg1(al_car(Args));
                                                                                                                                                false -> nil
                                                                                                                                            end,
                                                                                                                                            Rem_8 = case al_truthy(HasTy_9) of
                                                                                                                                                true -> al_cdr(Args);
                                                                                                                                                false -> Args
                                                                                                                                            end,
                                                                                                                                            Bty_8 = case (is_list(Rem_8) andalso Rem_8 =/= []) of
                                                                                                                                                true -> xa_air_v_op_type(al_nth(0, Rem_8), Valtbl);
                                                                                                                                                false -> nil
                                                                                                                                            end,
                                                                                                                                            Oty_6 = case ((is_list(Rem_8) andalso Rem_8 =/= []) andalso al_pairp(al_cdr(Rem_8))) of
                                                                                                                                                true -> xa_air_v_op_type(al_nth(1, Rem_8), Valtbl);
                                                                                                                                                false -> nil
                                                                                                                                            end,
                                                                                                                                            Vty_5 = case ((is_list(Rem_8) andalso Rem_8 =/= []) andalso al_pairp(al_cdr(al_cdr(Rem_8)))) of
                                                                                                                                                true -> xa_air_v_op_type(al_nth(2, Rem_8), Valtbl);
                                                                                                                                                false -> nil
                                                                                                                                            end,
                                                                                                                                            E1_33 = case (Ndsts =:= 0) of
                                                                                                                                                true -> Errs;
                                                                                                                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "v.store cannot have dsts")
                                                                                                                                            end,
                                                                                                                                            E2_14 = case ((not (Bty_8 =:= nil orelse Bty_8 =:= [])) andalso
                                                                                                                                                (al_truthy(xa_air_v_type_is_p(Bty_8, "val")) orelse al_truthy(xa_air_v_type_is_p(Bty_8, "ptr")))) of
                                                                                                                                                true -> E1_33;
                                                                                                                                                false -> xa_air_v_push_err(E1_33, FnName, BlkName, Src, "v.store base must be val or ptr")
                                                                                                                                            end,
                                                                                                                                            E3_10 = case ((not (Oty_6 =:= nil orelse Oty_6 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Oty_6, "i64"))) of
                                                                                                                                                true -> E2_14;
                                                                                                                                                false -> xa_air_v_push_err(E2_14, FnName, BlkName, Src, "v.store offset must be i64")
                                                                                                                                            end,
                                                                                                                                            case (al_truthy(xa_air_v_vec_type_p(Vty_5)) andalso
                                                                                                                                                ((Mty_10 =:= nil orelse Mty_10 =:= []) orelse al_truthy(xa_air_type_eq_p(Vty_5, Mty_10)))) of
                                                                                                                                                true -> E3_10;
                                                                                                                                                false -> xa_air_v_push_err(E3_10, FnName, BlkName, Src, "v.store value must be vec matching imm-type")
                                                                                                                                            end;
                                                                                                                                            false -> case ((Opstr =:= "v.add") orelse
                                                                                                                                                (Opstr =:= "v.mul") orelse
                                                                                                                                                (Opstr =:= "v.fma") orelse
                                                                                                                                                (Opstr =:= "v.cmpeq") orelse
                                                                                                                                                (Opstr =:= "v.or")) of
                                                                                                                                                true -> E1_34 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_vec_type_p(D0ty))) of
                                                                                                                                                    true -> Errs;
                                                                                                                                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " must produce vec dst"))
                                                                                                                                                end,
                                                                                                                                                xa_air_v_check_all_args_type(Args, D0ty, Valtbl, FnName, BlkName, Src, Opstr, E1_34);
                                                                                                                                                false -> case (Opstr =:= "v.broadcast") of
                                                                                                                                                    true -> HasTy_10 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                    SrcOp_2 = case al_truthy(HasTy_10) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_pairp(al_cdr(Args)) of
                                                                                                                                                                true -> al_nth(1, Args);
                                                                                                                                                                false -> nil
                                                                                                                                                            end;
                                                                                                                                                        false -> al_car(Args)
                                                                                                                                                    end,
                                                                                                                                                    Sty_2 = xa_air_v_op_type(SrcOp_2, Valtbl),
                                                                                                                                                    Ety = case al_truthy(xa_air_v_vec_type_p(D0ty)) of
                                                                                                                                                        true -> al_nth(1, D0ty);
                                                                                                                                                        false -> nil
                                                                                                                                                    end,
                                                                                                                                                    E1_35 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_vec_type_p(D0ty))) of
                                                                                                                                                        true -> Errs;
                                                                                                                                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "v.broadcast must produce vec dst")
                                                                                                                                                    end,
                                                                                                                                                    case ((not (Ety =:= nil orelse Ety =:= [])) andalso
                                                                                                                                                        (not (Sty_2 =:= nil orelse Sty_2 =:= [])) andalso
                                                                                                                                                        (al_truthy(xa_air_type_eq_p(Sty_2, Ety)) orelse
                                                                                                                                                            (al_truthy(xa_air_v_type_is_p(Sty_2, "i64")) andalso
                                                                                                                                                                ((Ety =:= "i8") orelse (Ety =:= "i16") orelse (Ety =:= "i32"))) orelse
                                                                                                                                                            ((Ety =:= "f32") andalso (xa_air_v_op_tag(SrcOp_2) =:= 'imm-f')))) of
                                                                                                                                                        true -> E1_35;
                                                                                                                                                        false -> xa_air_v_push_err(E1_35, FnName, BlkName, Src, "v.broadcast arg must match vec element type")
                                                                                                                                                    end;
                                                                                                                                                    false -> case (Opstr =:= "v.widen") of
                                                                                                                                                        true -> HasTy_11 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                        Mty_11 = case al_truthy(HasTy_11) of
                                                                                                                                                            true -> xa_air_v_op_arg1(al_car(Args));
                                                                                                                                                            false -> nil
                                                                                                                                                        end,
                                                                                                                                                        Rem_9 = case al_truthy(HasTy_11) of
                                                                                                                                                            true -> al_cdr(Args);
                                                                                                                                                            false -> Args
                                                                                                                                                        end,
                                                                                                                                                        SrcOp_3 = case (is_list(Rem_9) andalso Rem_9 =/= []) of
                                                                                                                                                            true -> al_car(Rem_9);
                                                                                                                                                            false -> nil
                                                                                                                                                        end,
                                                                                                                                                        Sty_3 = xa_air_v_op_type(SrcOp_3, Valtbl),
                                                                                                                                                        PairOk = case al_truthy(xa_air_v_vec_type_p(Sty_3)) of
                                                                                                                                                            true ->
                                                                                                                                                                case al_truthy(xa_air_v_vec_type_p(D0ty)) of
                                                                                                                                                                    true ->
                                                                                                                                                                        ((((al_nth(1, Sty_3) =:= "f32") andalso (al_nth(1, D0ty) =:= "f64")) orelse
                                                                                                                                                                                ((al_nth(1, Sty_3) =:= "i32") andalso (al_nth(1, D0ty) =:= "i64"))) andalso
                                                                                                                                                                            (al_nth(2, Sty_3) >= al_nth(2, D0ty)));
                                                                                                                                                                    false -> nil
                                                                                                                                                                end;
                                                                                                                                                            false -> nil
                                                                                                                                                        end,
                                                                                                                                                        E0 = case ((is_list(Rem_9) andalso Rem_9 =/= []) andalso al_null(al_cdr(Rem_9))) of
                                                                                                                                                            true -> Errs;
                                                                                                                                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "v.widen expects exactly 1 vector operand")
                                                                                                                                                        end,
                                                                                                                                                        E1_36 = case (Ndsts =:= 1) of
                                                                                                                                                            true -> E0;
                                                                                                                                                            false -> xa_air_v_push_err(E0, FnName, BlkName, Src, "v.widen must produce one vec dst")
                                                                                                                                                        end,
                                                                                                                                                        E2_15 = case ((Mty_11 =:= nil orelse Mty_11 =:= []) orelse
                                                                                                                                                            (D0ty =:= nil orelse D0ty =:= []) orelse
                                                                                                                                                            al_truthy(xa_air_type_eq_p(D0ty, Mty_11))) of
                                                                                                                                                            true -> E1_36;
                                                                                                                                                            false -> xa_air_v_push_err(E1_36, FnName, BlkName, Src, "v.widen dst mismatches imm-type")
                                                                                                                                                        end,
                                                                                                                                                        case al_truthy(PairOk) of
                                                                                                                                                            true -> E2_15;
                                                                                                                                                            false ->
                                                                                                                                                                xa_air_v_push_err(
                                                                                                                                                                    E2_15,
                                                                                                                                                                    FnName,
                                                                                                                                                                    BlkName,
                                                                                                                                                                    Src,
                                                                                                                                                                    "v.widen needs (vec f32 M)->(vec f64 N) or (vec i32 M)->(vec i64 N), M >= N"
                                                                                                                                                                )
                                                                                                                                                        end;
                                                                                                                                                        false -> case (Opstr =:= "v.extract") of
                                                                                                                                                            true -> HasTy_12 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                            Mty_12 = case al_truthy(HasTy_12) of
                                                                                                                                                                true -> xa_air_v_op_arg1(al_car(Args));
                                                                                                                                                                false -> nil
                                                                                                                                                            end,
                                                                                                                                                            Rem_10 = case al_truthy(HasTy_12) of
                                                                                                                                                                true -> al_cdr(Args);
                                                                                                                                                                false -> Args
                                                                                                                                                            end,
                                                                                                                                                            SrcOp_4 = case (is_list(Rem_10) andalso Rem_10 =/= []) of
                                                                                                                                                                true -> al_car(Rem_10);
                                                                                                                                                                false -> nil
                                                                                                                                                            end,
                                                                                                                                                            KOp = case ((is_list(Rem_10) andalso Rem_10 =/= []) andalso al_pairp(al_cdr(Rem_10))) of
                                                                                                                                                                true -> al_nth(1, Rem_10);
                                                                                                                                                                false -> nil
                                                                                                                                                            end,
                                                                                                                                                            Sty_4 = xa_air_v_op_type(SrcOp_4, Valtbl),
                                                                                                                                                            K = case ((not (KOp =:= nil orelse KOp =:= [])) andalso (xa_air_v_op_tag(KOp) =:= 'imm-i')) of
                                                                                                                                                                true -> xa_air_v_op_arg1(KOp);
                                                                                                                                                                false -> -1
                                                                                                                                                            end,
                                                                                                                                                            E0_1 = case (al_truthy(HasTy_12) andalso
                                                                                                                                                                (Ndsts =:= 1) andalso
                                                                                                                                                                (not (D0ty =:= nil orelse D0ty =:= [])) andalso
                                                                                                                                                                al_truthy(xa_air_type_eq_p(D0ty, Mty_12))) of
                                                                                                                                                                true -> Errs;
                                                                                                                                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "v.extract needs one dst of its imm-type")
                                                                                                                                                            end,
                                                                                                                                                            E1_37 = case ((is_list(Rem_10) andalso Rem_10 =/= []) andalso
                                                                                                                                                                al_pairp(al_cdr(Rem_10)) andalso
                                                                                                                                                                al_null(al_cdr(al_cdr(Rem_10))) andalso
                                                                                                                                                                (K >= 0)) of
                                                                                                                                                                true -> E0_1;
                                                                                                                                                                false -> xa_air_v_push_err(E0_1, FnName, BlkName, Src, "v.extract expects a vector and an immediate index")
                                                                                                                                                            end,
                                                                                                                                                            case (not al_truthy(xa_air_v_vec_type_p(Sty_4))) of
                                                                                                                                                                true -> xa_air_v_push_err(E1_37, FnName, BlkName, Src, "v.extract arg must be vec");
                                                                                                                                                                false -> case al_truthy(xa_air_v_vec_type_p(D0ty)) of
                                                                                                                                                                    true -> case ((al_nth(1, D0ty) =:= al_nth(1, Sty_4)) andalso
                                                                                                                                                                        (al_wrap((al_nth(2, D0ty) * al_wrap((K + 1)))) =< al_nth(2, Sty_4)) andalso
                                                                                                                                                                        al_truthy(xa_air_v_extract_part_bytes_ok_p(D0ty))) of
                                                                                                                                                                        true -> E1_37;
                                                                                                                                                                        false ->
                                                                                                                                                                            xa_air_v_push_err(
                                                                                                                                                                                E1_37,
                                                                                                                                                                                FnName,
                                                                                                                                                                                BlkName,
                                                                                                                                                                                Src,
                                                                                                                                                                                "v.extract sub-vector out of range, element mismatch, or not 4, 8 or 16 bytes"
                                                                                                                                                                            )
                                                                                                                                                                    end;
                                                                                                                                                                    false -> case ((not (D0ty =:= nil orelse D0ty =:= [])) andalso
                                                                                                                                                                        al_truthy(xa_air_type_eq_p(D0ty, al_nth(1, Sty_4))) andalso
                                                                                                                                                                        (K < al_nth(2, Sty_4))) of
                                                                                                                                                                        true -> E1_37;
                                                                                                                                                                        false -> xa_air_v_push_err(E1_37, FnName, BlkName, Src, "v.extract lane out of range or element mismatch")
                                                                                                                                                                    end
                                                                                                                                                                end
                                                                                                                                                            end;
                                                                                                                                                            false -> case (Opstr =:= "v.zeroupper") of
                                                                                                                                                                true -> case ((Ndsts =:= 0) andalso (Args =:= nil orelse Args =:= [])) of
                                                                                                                                                                    true -> Errs;
                                                                                                                                                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "v.zeroupper takes no operands and no dsts")
                                                                                                                                                                end;
                                                                                                                                                                false -> case (Opstr =:= "v.movemask") of
                                                                                                                                                                    true -> HasTy_13 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                                    Mty_13 = case al_truthy(HasTy_13) of
                                                                                                                                                                        true -> xa_air_v_op_arg1(al_car(Args));
                                                                                                                                                                        false -> nil
                                                                                                                                                                    end,
                                                                                                                                                                    Rem_11 = case al_truthy(HasTy_13) of
                                                                                                                                                                        true -> al_cdr(Args);
                                                                                                                                                                        false -> Args
                                                                                                                                                                    end,
                                                                                                                                                                    SrcOp_5 = case (is_list(Rem_11) andalso Rem_11 =/= []) of
                                                                                                                                                                        true -> al_car(Rem_11);
                                                                                                                                                                        false -> nil
                                                                                                                                                                    end,
                                                                                                                                                                    Sty_5 = xa_air_v_op_type(SrcOp_5, Valtbl),
                                                                                                                                                                    E0_2 = case ((is_list(Rem_11) andalso Rem_11 =/= []) andalso al_null(al_cdr(Rem_11))) of
                                                                                                                                                                        true -> Errs;
                                                                                                                                                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "v.movemask expects exactly 1 vector operand")
                                                                                                                                                                    end,
                                                                                                                                                                    E1_38 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "i64"))) of
                                                                                                                                                                        true -> E0_2;
                                                                                                                                                                        false -> xa_air_v_push_err(E0_2, FnName, BlkName, Src, "v.movemask must produce i64 dst")
                                                                                                                                                                    end,
                                                                                                                                                                    E2_16 = case ((Mty_13 =:= nil orelse Mty_13 =:= []) orelse
                                                                                                                                                                        (Sty_5 =:= nil orelse Sty_5 =:= []) orelse
                                                                                                                                                                        al_truthy(xa_air_type_eq_p(Sty_5, Mty_13))) of
                                                                                                                                                                        true -> E1_38;
                                                                                                                                                                        false -> xa_air_v_push_err(E1_38, FnName, BlkName, Src, "v.movemask arg mismatches imm-type")
                                                                                                                                                                    end,
                                                                                                                                                                    case al_truthy(xa_air_v_vec_type_p(Sty_5)) of
                                                                                                                                                                        true -> E2_16;
                                                                                                                                                                        false -> xa_air_v_push_err(E2_16, FnName, BlkName, Src, "v.movemask arg must be vec")
                                                                                                                                                                    end;
                                                                                                                                                                    false -> case (Opstr =:= "v.reduce") of
                                                                                                                                                                        true -> HasRop = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')),
                                                                                                                                                                        Rop = case al_truthy(HasRop) of
                                                                                                                                                                            true -> string:lowercase(xa_air_v_op_arg1(al_car(Args)));
                                                                                                                                                                            false -> "add"
                                                                                                                                                                        end,
                                                                                                                                                                        Rem0 = case al_truthy(HasRop) of
                                                                                                                                                                            true -> al_cdr(Args);
                                                                                                                                                                            false -> Args
                                                                                                                                                                        end,
                                                                                                                                                                        HasTy_14 = ((is_list(Rem0) andalso Rem0 =/= []) andalso (xa_air_v_op_tag(al_car(Rem0)) =:= 'imm-type')),
                                                                                                                                                                        Mty_14 = case al_truthy(HasTy_14) of
                                                                                                                                                                            true -> xa_air_v_op_arg1(al_car(Rem0));
                                                                                                                                                                            false -> nil
                                                                                                                                                                        end,
                                                                                                                                                                        Rem_12 = case al_truthy(HasTy_14) of
                                                                                                                                                                            true -> al_cdr(Rem0);
                                                                                                                                                                            false -> Rem0
                                                                                                                                                                        end,
                                                                                                                                                                        SrcOp_6 = case (is_list(Rem_12) andalso Rem_12 =/= []) of
                                                                                                                                                                            true -> al_car(Rem_12);
                                                                                                                                                                            false -> nil
                                                                                                                                                                        end,
                                                                                                                                                                        Sty_6 = xa_air_v_op_type(SrcOp_6, Valtbl),
                                                                                                                                                                        E0_3 = case ((is_list(Rem_12) andalso Rem_12 =/= []) andalso al_null(al_cdr(Rem_12))) of
                                                                                                                                                                            true -> Errs;
                                                                                                                                                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "v.reduce expects exactly 1 vector operand")
                                                                                                                                                                        end,
                                                                                                                                                                        E1_39 = case ((Mty_14 =:= nil orelse Mty_14 =:= []) orelse
                                                                                                                                                                            (Sty_6 =:= nil orelse Sty_6 =:= []) orelse
                                                                                                                                                                            al_truthy(xa_air_type_eq_p(Sty_6, Mty_14))) of
                                                                                                                                                                            true -> E0_3;
                                                                                                                                                                            false -> xa_air_v_push_err(E0_3, FnName, BlkName, Src, "v.reduce arg mismatches imm-type")
                                                                                                                                                                        end,
                                                                                                                                                                        Ety_1 = case al_truthy(xa_air_v_vec_type_p(Sty_6)) of
                                                                                                                                                                            true -> al_nth(1, Sty_6);
                                                                                                                                                                            false -> nil
                                                                                                                                                                        end,
                                                                                                                                                                        RopOk = case ((Rop =:= "add") orelse (Rop =:= "mul") orelse (Rop =:= "min") orelse (Rop =:= "max")) of
                                                                                                                                                                            true -> true;
                                                                                                                                                                            false -> case ((Rop =:= "and") orelse (Rop =:= "or") orelse (Rop =:= "xor")) of
                                                                                                                                                                                true -> (not al_truthy(xa_air_v_float_type_p(Ety_1)));
                                                                                                                                                                                false -> nil
                                                                                                                                                                            end
                                                                                                                                                                        end,
                                                                                                                                                                        E2_17 = case ((Ety_1 =:= nil orelse Ety_1 =:= []) orelse al_truthy(RopOk)) of
                                                                                                                                                                            true -> E1_39;
                                                                                                                                                                            false ->
                                                                                                                                                                                xa_air_v_push_err(
                                                                                                                                                                                    E1_39,
                                                                                                                                                                                    FnName,
                                                                                                                                                                                    BlkName,
                                                                                                                                                                                    Src,
                                                                                                                                                                                    xa_cat4("v.reduce invalid reduction op ", Rop, " for element type ", al_str(Ety_1))
                                                                                                                                                                                )
                                                                                                                                                                        end,
                                                                                                                                                                        case ((Ndsts =:= 1) andalso
                                                                                                                                                                            al_truthy(xa_air_v_vec_type_p(Sty_6)) andalso
                                                                                                                                                                            al_truthy(xa_air_type_eq_p(D0ty, Ety_1))) of
                                                                                                                                                                            true -> E2_17;
                                                                                                                                                                            false -> xa_air_v_push_err(E2_17, FnName, BlkName, Src, "v.reduce dst must match vec element type")
                                                                                                                                                                        end;
                                                                                                                                                                        false -> case (Opstr =:= "l.clo.self") of
                                                                                                                                                                            true -> case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "val"))) of
                                                                                                                                                                                true -> Errs;
                                                                                                                                                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.clo.self must produce 1 val dst")
                                                                                                                                                                            end;
                                                                                                                                                                            false -> case (Opstr =:= "l.ptr.to.i64") of
                                                                                                                                                                                true -> Pty_1 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                    true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                                                                                                                                                                    false -> nil
                                                                                                                                                                                end,
                                                                                                                                                                                E1_40 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "i64"))) of
                                                                                                                                                                                    true -> Errs;
                                                                                                                                                                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.ptr.to.i64 must produce 1 i64 dst")
                                                                                                                                                                                end,
                                                                                                                                                                                case ((not (Pty_1 =:= nil orelse Pty_1 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Pty_1, "ptr"))) of
                                                                                                                                                                                    true -> E1_40;
                                                                                                                                                                                    false -> xa_air_v_push_err(E1_40, FnName, BlkName, Src, "l.ptr.to.i64 arg0 must have type ptr")
                                                                                                                                                                                end;
                                                                                                                                                                                false -> case (Opstr =:= "l.i64.to.ptr") of
                                                                                                                                                                                    true -> Ity_2 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                        true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                                                                                                                                                                        false -> nil
                                                                                                                                                                                    end,
                                                                                                                                                                                    E1_41 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "ptr"))) of
                                                                                                                                                                                        true -> Errs;
                                                                                                                                                                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.i64.to.ptr must produce 1 ptr dst")
                                                                                                                                                                                    end,
                                                                                                                                                                                    case ((not (Ity_2 =:= nil orelse Ity_2 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Ity_2, "i64"))) of
                                                                                                                                                                                        true -> E1_41;
                                                                                                                                                                                        false -> xa_air_v_push_err(E1_41, FnName, BlkName, Src, "l.i64.to.ptr arg0 must have type i64")
                                                                                                                                                                                    end;
                                                                                                                                                                                    false -> case (Opstr =:= "l.ptr.add") of
                                                                                                                                                                                        true -> Pty_2 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                            true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                                                                                                                                                                            false -> nil
                                                                                                                                                                                        end,
                                                                                                                                                                                        Ity_3 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                                                                                                                                            true -> xa_air_v_op_type(al_nth(1, Args), Valtbl);
                                                                                                                                                                                            false -> nil
                                                                                                                                                                                        end,
                                                                                                                                                                                        E1_42 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "ptr"))) of
                                                                                                                                                                                            true -> Errs;
                                                                                                                                                                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.ptr.add must produce 1 ptr dst")
                                                                                                                                                                                        end,
                                                                                                                                                                                        E2_18 = case ((not (Pty_2 =:= nil orelse Pty_2 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Pty_2, "ptr"))) of
                                                                                                                                                                                            true -> E1_42;
                                                                                                                                                                                            false -> xa_air_v_push_err(E1_42, FnName, BlkName, Src, "l.ptr.add arg0 must have type ptr")
                                                                                                                                                                                        end,
                                                                                                                                                                                        case ((not (Ity_3 =:= nil orelse Ity_3 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Ity_3, "i64"))) of
                                                                                                                                                                                            true -> E2_18;
                                                                                                                                                                                            false -> xa_air_v_push_err(E2_18, FnName, BlkName, Src, "l.ptr.add arg1 must have type i64")
                                                                                                                                                                                        end;
                                                                                                                                                                                        false -> case (Opstr =:= "l.val.from.i64") of
                                                                                                                                                                                            true -> Wty_1 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                                                                                                                                                                                false -> nil
                                                                                                                                                                                            end,
                                                                                                                                                                                            E1_43 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "val"))) of
                                                                                                                                                                                                true -> Errs;
                                                                                                                                                                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.val.from.i64 must produce 1 val dst")
                                                                                                                                                                                            end,
                                                                                                                                                                                            case ((not (Wty_1 =:= nil orelse Wty_1 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Wty_1, "i64"))) of
                                                                                                                                                                                                true -> E1_43;
                                                                                                                                                                                                false -> xa_air_v_push_err(E1_43, FnName, BlkName, Src, "l.val.from.i64 arg0 must have type i64")
                                                                                                                                                                                            end;
                                                                                                                                                                                            false -> case ((Opstr =:= "l.hp.get") orelse (Opstr =:= "l.hl.get") orelse (Opstr =:= "l.fp.get")) of
                                                                                                                                                                                                true -> case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "i64"))) of
                                                                                                                                                                                                    true -> Errs;
                                                                                                                                                                                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " must produce 1 i64 dst"))
                                                                                                                                                                                                end;
                                                                                                                                                                                                false -> case ((Opstr =:= "l.hp.set") orelse (Opstr =:= "l.hl.set")) of
                                                                                                                                                                                                    true -> Ity_4 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                        true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                    end,
                                                                                                                                                                                                    E1_44 = case (Ndsts =:= 0) of
                                                                                                                                                                                                        true -> Errs;
                                                                                                                                                                                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " cannot have dsts"))
                                                                                                                                                                                                    end,
                                                                                                                                                                                                    case ((not (Ity_4 =:= nil orelse Ity_4 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Ity_4, "i64"))) of
                                                                                                                                                                                                        true -> E1_44;
                                                                                                                                                                                                        false -> xa_air_v_push_err(E1_44, FnName, BlkName, Src, (Opstr ++ " arg0 must have type i64"))
                                                                                                                                                                                                    end;
                                                                                                                                                                                                    false -> case (Opstr =:= "l.sym.addr") of
                                                                                                                                                                                                        true -> A0_2 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                            true -> al_nth(0, Args);
                                                                                                                                                                                                            false -> nil
                                                                                                                                                                                                        end,
                                                                                                                                                                                                        E1_45 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "i64"))) of
                                                                                                                                                                                                            true -> Errs;
                                                                                                                                                                                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.sym.addr must produce 1 i64 dst")
                                                                                                                                                                                                        end,
                                                                                                                                                                                                        case (xa_air_v_op_tag(A0_2) =:= 'imm-sym') of
                                                                                                                                                                                                            true -> E1_45;
                                                                                                                                                                                                            false -> xa_air_v_push_err(E1_45, FnName, BlkName, Src, "l.sym.addr arg0 must be (sym LABEL)")
                                                                                                                                                                                                        end;
                                                                                                                                                                                                        false -> case (Opstr =:= "l.alloca") of
                                                                                                                                                                                                            true -> A0_3 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                                true -> al_nth(0, Args);
                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                            end,
                                                                                                                                                                                                            E1_46 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "ptr"))) of
                                                                                                                                                                                                                true -> Errs;
                                                                                                                                                                                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.alloca must produce 1 ptr dst")
                                                                                                                                                                                                            end,
                                                                                                                                                                                                            case (xa_air_v_op_tag(A0_3) =:= 'imm-i') of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    N = xa_air_v_op_arg1(A0_3),
                                                                                                                                                                                                                    case (is_number(N) andalso (not is_float(N)) andalso (N >= 1) andalso (N =< 65536)) of
                                                                                                                                                                                                                        true -> E1_46;
                                                                                                                                                                                                                        false ->
                                                                                                                                                                                                                            xa_air_v_push_err(
                                                                                                                                                                                                                                E1_46,
                                                                                                                                                                                                                                FnName,
                                                                                                                                                                                                                                BlkName,
                                                                                                                                                                                                                                Src,
                                                                                                                                                                                                                                ("l.alloca size must be in 1..65536, got " ++ al_str(N))
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                false -> xa_air_v_push_err(E1_46, FnName, BlkName, Src, "l.alloca arg0 must be (i N) in 1..65536")
                                                                                                                                                                                                            end;
                                                                                                                                                                                                            false -> case (Opstr =:= "l.icache.flush") of
                                                                                                                                                                                                                true -> T0 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                                    true -> xa_air_v_op_type(al_nth(0, Args), Valtbl);
                                                                                                                                                                                                                    false -> nil
                                                                                                                                                                                                                end,
                                                                                                                                                                                                                T1_1 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                                                                                                                                                                    true -> xa_air_v_op_type(al_nth(1, Args), Valtbl);
                                                                                                                                                                                                                    false -> nil
                                                                                                                                                                                                                end,
                                                                                                                                                                                                                E1_47 = case (Ndsts =:= 0) of
                                                                                                                                                                                                                    true -> Errs;
                                                                                                                                                                                                                    false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.icache.flush cannot have dsts")
                                                                                                                                                                                                                end,
                                                                                                                                                                                                                E2_19 = case ((not (T0 =:= nil orelse T0 =:= [])) andalso al_truthy(xa_air_v_type_is_p(T0, "i64"))) of
                                                                                                                                                                                                                    true -> E1_47;
                                                                                                                                                                                                                    false -> xa_air_v_push_err(E1_47, FnName, BlkName, Src, "l.icache.flush arg0 must have type i64")
                                                                                                                                                                                                                end,
                                                                                                                                                                                                                case ((not (T1_1 =:= nil orelse T1_1 =:= [])) andalso al_truthy(xa_air_v_type_is_p(T1_1, "i64"))) of
                                                                                                                                                                                                                    true -> E2_19;
                                                                                                                                                                                                                    false -> xa_air_v_push_err(E2_19, FnName, BlkName, Src, "l.icache.flush arg1 must have type i64")
                                                                                                                                                                                                                end;
                                                                                                                                                                                                                false -> case (Opstr =:= "l.sys") of
                                                                                                                                                                                                                    true -> A0_4 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                                        true -> al_nth(0, Args);
                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                    E1_48 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "i64"))) of
                                                                                                                                                                                                                        true -> Errs;
                                                                                                                                                                                                                        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.sys must produce 1 i64 dst")
                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                    E2_20 = case (not (xa_air_v_op_tag(A0_4) =:= 'imm-sym')) of
                                                                                                                                                                                                                        true -> xa_air_v_push_err(E1_48, FnName, BlkName, Src, "l.sys arg0 must be syscall symbol");
                                                                                                                                                                                                                        false -> case (not al_truthy(xa_air_v_known_sys_p(al_str(xa_air_v_op_arg1(A0_4))))) of
                                                                                                                                                                                                                            true -> xa_air_v_push_err(
                                                                                                                                                                                                                                E1_48,
                                                                                                                                                                                                                                FnName,
                                                                                                                                                                                                                                BlkName,
                                                                                                                                                                                                                                Src,
                                                                                                                                                                                                                                ("Unknown syscall name in l.sys: " ++ al_str(xa_air_v_op_arg1(A0_4)))
                                                                                                                                                                                                                            );
                                                                                                                                                                                                                            false -> E1_48
                                                                                                                                                                                                                        end
                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                    case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                                        true -> xa_air_v_check_all_args_i64_or_ptr(al_cdr(Args), Valtbl, FnName, BlkName, Src, Opstr, E2_20);
                                                                                                                                                                                                                        false -> E2_20
                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                    false -> case (Opstr =:= "l.memcpy") of
                                                                                                                                                                                                                        true -> DstOp = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                                            true -> al_nth(0, Args);
                                                                                                                                                                                                                            false -> nil
                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                        SrcOp_7 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                                                                                                                                                                            true -> al_nth(1, Args);
                                                                                                                                                                                                                            false -> nil
                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                        Dty = xa_air_v_op_type(DstOp, Valtbl),
                                                                                                                                                                                                                        Sty_7 = xa_air_v_op_type(SrcOp_7, Valtbl),
                                                                                                                                                                                                                        Nty_1 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(al_cdr(Args)))) of
                                                                                                                                                                                                                            true -> xa_air_v_op_type(al_nth(2, Args), Valtbl);
                                                                                                                                                                                                                            false -> nil
                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                        E1_49 = case (Ndsts =:= 0) of
                                                                                                                                                                                                                            true -> Errs;
                                                                                                                                                                                                                            false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.memcpy cannot have dsts")
                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                        E2_21 = case ((not (Dty =:= nil orelse Dty =:= [])) andalso al_truthy(xa_air_v_type_is_p(Dty, "ptr"))) of
                                                                                                                                                                                                                            true -> E1_49;
                                                                                                                                                                                                                            false -> xa_air_v_push_err(E1_49, FnName, BlkName, Src, "l.memcpy dst must be ptr")
                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                        E2b = case al_truthy(xa_air_v_op_immutable_p(DstOp, Valtbl, Blocks)) of
                                                                                                                                                                                                                            true -> xa_air_v_push_err(E2_21, FnName, BlkName, Src, "l.memcpy dst cannot be immutable or constant");
                                                                                                                                                                                                                            false -> E2_21
                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                        E3_11 = case ((not (Sty_7 =:= nil orelse Sty_7 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Sty_7, "ptr"))) of
                                                                                                                                                                                                                            true -> E2b;
                                                                                                                                                                                                                            false -> xa_air_v_push_err(E2b, FnName, BlkName, Src, "l.memcpy src must be ptr")
                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                        case ((not (Nty_1 =:= nil orelse Nty_1 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Nty_1, "i64"))) of
                                                                                                                                                                                                                            true -> E3_11;
                                                                                                                                                                                                                            false -> xa_air_v_push_err(E3_11, FnName, BlkName, Src, "l.memcpy size must be i64")
                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                        false -> case (Opstr =:= "l.memset") of
                                                                                                                                                                                                                            true -> DstOp_1 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                                                true -> al_nth(0, Args);
                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                            Dty_1 = xa_air_v_op_type(DstOp_1, Valtbl),
                                                                                                                                                                                                                            Bty_9 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                                                                                                                                                                                true -> xa_air_v_op_type(al_nth(1, Args), Valtbl);
                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                            Nty_2 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(al_cdr(Args)))) of
                                                                                                                                                                                                                                true -> xa_air_v_op_type(al_nth(2, Args), Valtbl);
                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                            E1_50 = case (Ndsts =:= 0) of
                                                                                                                                                                                                                                true -> Errs;
                                                                                                                                                                                                                                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.memset cannot have dsts")
                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                            E2_22 = case ((not (Dty_1 =:= nil orelse Dty_1 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Dty_1, "ptr"))) of
                                                                                                                                                                                                                                true -> E1_50;
                                                                                                                                                                                                                                false -> xa_air_v_push_err(E1_50, FnName, BlkName, Src, "l.memset dst must be ptr")
                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                            E2b_1 = case al_truthy(xa_air_v_op_immutable_p(DstOp_1, Valtbl, Blocks)) of
                                                                                                                                                                                                                                true -> xa_air_v_push_err(E2_22, FnName, BlkName, Src, "l.memset dst cannot be immutable or constant");
                                                                                                                                                                                                                                false -> E2_22
                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                            E3_12 = case ((not (Bty_9 =:= nil orelse Bty_9 =:= [])) andalso
                                                                                                                                                                                                                                (al_truthy(xa_air_v_type_is_p(Bty_9, "i64")) orelse al_truthy(xa_air_v_type_is_p(Bty_9, "i8")))) of
                                                                                                                                                                                                                                true -> E2b_1;
                                                                                                                                                                                                                                false -> xa_air_v_push_err(E2b_1, FnName, BlkName, Src, "l.memset byte must be i64 or i8")
                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                            case ((not (Nty_2 =:= nil orelse Nty_2 =:= [])) andalso al_truthy(xa_air_v_type_is_p(Nty_2, "i64"))) of
                                                                                                                                                                                                                                true -> E3_12;
                                                                                                                                                                                                                                false -> xa_air_v_push_err(E3_12, FnName, BlkName, Src, "l.memset size must be i64")
                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                            false -> case al_truthy(xa_air_v_any_call_op_p(Opstr)) of
                                                                                                                                                                                                                                true -> case ((Opstr =:= "call.ext") orelse (Opstr =:= "call.ext.raw")) of
                                                                                                                                                                                                                                    true -> xa_air_v_check_inst_types_call_ext_hook(Opstr, Args, Dsts, Valtbl, FnName, BlkName, Src, Errs);
                                                                                                                                                                                                                                    false ->
                                                                                                                                                                                                                                        Mvc = xa_air_v_count_mv_dsts(Dsts, 0, 0),
                                                                                                                                                                                                                                        E0_4 = xa_air_v_check_mv_counts(al_car(Mvc), al_cdr(Mvc), (Opstr ++ " result"), FnName, BlkName, Src, Errs),
                                                                                                                                                                                                                                        Xargs = case (Opstr =:= "call.rt") of
                                                                                                                                                                                                                                            true -> case ((xa_air_v_callee_name(Args) =:= "rt_b_funcall") andalso
                                                                                                                                                                                                                                                (is_list(Args) andalso Args =/= []) andalso
                                                                                                                                                                                                                                                al_pairp(al_cdr(Args))) of
                                                                                                                                                                                                                                                true -> al_cdr(al_cdr(Args));
                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                            false -> case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                                                                true -> al_cdr(Args);
                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                        Exqw = case (Xargs =:= nil orelse Xargs =:= []) of
                                                                                                                                                                                                                                            true -> 0;
                                                                                                                                                                                                                                            false -> xa_air_v_extra_qwords_ops(Xargs, Valtbl, 0, 0, 0)
                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                        E1_51 = xa_air_v_check_extra_args(Exqw, Opstr, FnName, BlkName, Src, E0_4),
                                                                                                                                                                                                                                        case ((Opstr =:= "call") orelse (Opstr =:= "call.u")) of
                                                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                                                Cname = xa_air_v_callee_name(Args),
                                                                                                                                                                                                                                                Callee = case (Cname =:= nil orelse Cname =:= []) of
                                                                                                                                                                                                                                                    true -> nil;
                                                                                                                                                                                                                                                    false -> xa_sb_get_val(Cname, FnMap)
                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                case (Callee =:= nil orelse Callee =:= []) of
                                                                                                                                                                                                                                                    true -> E1_51;
                                                                                                                                                                                                                                                    false ->
                                                                                                                                                                                                                                                        E2_23 = xa_air_v_check_call_sig_args(
                                                                                                                                                                                                                                                            al_cdr(Args),
                                                                                                                                                                                                                                                            xa_air_fn_params(Callee),
                                                                                                                                                                                                                                                            0,
                                                                                                                                                                                                                                                            Cname,
                                                                                                                                                                                                                                                            Valtbl,
                                                                                                                                                                                                                                                            FnName,
                                                                                                                                                                                                                                                            BlkName,
                                                                                                                                                                                                                                                            Src,
                                                                                                                                                                                                                                                            Opstr,
                                                                                                                                                                                                                                                            E1_51
                                                                                                                                                                                                                                                        ),
                                                                                                                                                                                                                                                        xa_air_v_check_call_sig_rets(
                                                                                                                                                                                                                                                            Dsts,
                                                                                                                                                                                                                                                            xa_air_fn_rets(Callee),
                                                                                                                                                                                                                                                            0,
                                                                                                                                                                                                                                                            Cname,
                                                                                                                                                                                                                                                            FnName,
                                                                                                                                                                                                                                                            BlkName,
                                                                                                                                                                                                                                                            Src,
                                                                                                                                                                                                                                                            Opstr,
                                                                                                                                                                                                                                                            E2_23
                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                            false -> E1_51
                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                false -> Errs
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

%% Validate that every argument of call.ext/call.ext.raw is a raw machine scalar (never val), and variadic tail args are promoted (i64/ptr/f64).
xa_air_v_check_ext_args(Cargs, Idx, Nfixed, Valtbl, FnName, BlkName, Src, Opstr, Errs) ->
    case (Cargs =:= nil orelse Cargs =:= []) of
        true -> Errs;
        false ->
            A = al_car(Cargs),
            Aty = xa_air_v_op_type(A, Valtbl),
            RawOk = case (not (Aty =:= nil orelse Aty =:= [])) of
                true ->
                    case xa_air_v_type_is_p(Aty, "i64") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xa_air_v_type_is_p(Aty, "ptr") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case xa_air_v_type_is_p(Aty, "f64") of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            xa_air_v_type_is_p(Aty, "f32")
                                    end
                            end
                    end;
                false -> nil
            end,
            E1 = case al_truthy(RawOk) of
                true -> Errs;
                false ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        BlkName,
                        Src,
                        (Opstr ++ " arg must be raw i64/ptr/f64/f32 (never val)")
                    )
            end,
            E2 = case ((Nfixed > 0) andalso
                (Idx >= Nfixed) andalso
                (not (Aty =:= nil orelse Aty =:= [])) andalso
                al_truthy(xa_air_v_type_is_p(Aty, "f32"))) of
                true ->
                    xa_air_v_push_err(
                        E1,
                        FnName,
                        BlkName,
                        Src,
                        (Opstr ++ " variadic arg must be promoted (i64/ptr/f64, not f32)")
                    );
                false -> E1
            end,
            xa_air_v_check_ext_args(
                al_cdr(Cargs),
                al_wrap((Idx + 1)),
                Nfixed,
                Valtbl,
                FnName,
                BlkName,
                Src,
                Opstr,
                E2
            )
    end.

%% Validate call.ext / call.ext.raw metadata (sym name, non-negative i nfixed), raw args, and optional single raw return.
xa_air_v_check_ext_call(Args, Dsts, Valtbl, FnName, BlkName, Src, Opstr, Errs) ->
    A0 = case (is_list(Args) andalso Args =/= []) of
        true -> al_car(Args);
        false -> nil
    end,
    A1 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
        true -> al_nth(1, Args);
        false -> nil
    end,
    E0 = case ((not (A0 =:= nil orelse A0 =:= [])) andalso (xa_air_v_op_tag(A0) =:= 'imm-sym')) of
        true -> Errs;
        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " arg0 must be (sym C_NAME)"))
    end,
    NfOk = ((not (A1 =:= nil orelse A1 =:= [])) andalso
        (xa_air_v_op_tag(A1) =:= 'imm-i') andalso
        is_number(xa_air_v_op_arg1(A1)) andalso
        (xa_air_v_op_arg1(A1) >= 0)),
    Nfixed = case al_truthy(NfOk) of
        true -> xa_air_v_op_arg1(A1);
        false -> 0
    end,
    E1 = case al_truthy(NfOk) of
        true -> E0;
        false -> xa_air_v_push_err(E0, FnName, BlkName, Src, (Opstr ++ " arg1 must be non-negative (i nfixed)"))
    end,
    E2 = case ((is_list(Dsts) andalso Dsts =/= []) andalso al_pairp(al_cdr(Dsts))) of
        true -> xa_air_v_push_err(E1, FnName, BlkName, Src, (Opstr ++ " supports at most 1 return value"));
        false -> case (is_list(Dsts) andalso Dsts =/= []) of
            true -> Rty = xa_air_v_dst_type(al_car(Dsts)),
            case (al_truthy(xa_air_v_type_is_p(Rty, "i64")) orelse
                al_truthy(xa_air_v_type_is_p(Rty, "ptr")) orelse
                al_truthy(xa_air_v_type_is_p(Rty, "f64")) orelse
                al_truthy(xa_air_v_type_is_p(Rty, "f32"))) of
                true -> E1;
                false ->
                    xa_air_v_push_err(
                        E1,
                        FnName,
                        BlkName,
                        Src,
                        (Opstr ++ " return must be raw i64/ptr/f64/f32 (never val)")
                    )
            end;
            false -> E1
        end
    end,
    Cargs = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
        true -> al_cdr(al_cdr(Args));
        false -> nil
    end,
    xa_air_v_check_ext_args(Cargs, 0, Nfixed, Valtbl, FnName, BlkName, Src, Opstr, E2).

%% Verifies instruction operand/result types across arithmetic, memory, control, and call operations.
xa_air_v_check_inst_types_call_ext_hook(Opstr, Args, Dsts, Valtbl, FnName, BlkName, Src, Errs) ->
    case ((Opstr =:= "call.ext") orelse (Opstr =:= "call.ext.raw")) of
        true -> xa_air_v_check_ext_call(Args, Dsts, Valtbl, FnName, BlkName, Src, Opstr, Errs);
        false -> Errs
    end.

%% Verifies ret operand count and types against the function's return signature (honoring var-results).
xa_air_v_check_ret_types(Targs, Rets, VarResults, Idx, FnName, BlkName, Src, Valtbl, Errs) ->
    case ((Targs =:= nil orelse Targs =:= []) andalso
        (al_truthy(VarResults) orelse (Rets =:= nil orelse Rets =:= []))) of
        true -> Errs;
        false -> case ((Targs =:= nil orelse Targs =:= []) orelse (Rets =:= nil orelse Rets =:= [])) of
            true -> xa_air_v_push_err(
                Errs,
                FnName,
                BlkName,
                Src,
                "Return operand count does not match function signature"
            );
            false -> Aty = xa_air_v_op_type(al_car(Targs), Valtbl),
            Rty = al_car(Rets),
            E1 = case ((Aty =:= nil orelse Aty =:= []) orelse
                (Rty =:= nil orelse Rty =:= []) orelse
                (not al_truthy(xa_air_type_valid_p(Rty))) orelse
                al_truthy(xa_air_type_eq_p(Aty, Rty))) of
                true ->
                    case ((Aty =:= nil orelse Aty =:= []) andalso (not (xa_air_v_op_tag(al_car(Targs)) =:= var))) of
                        true ->
                            xa_air_v_push_err(
                                Errs,
                                FnName,
                                BlkName,
                                Src,
                                xa_cat4("Invalid ret operand #", al_str(Idx), " for expected type ", format_sexp(Rty))
                            );
                        false -> Errs
                    end;
                false ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        BlkName,
                        Src,
                        xa_cat4(
                            "Return type mismatch at #",
                            al_str(Idx),
                            ": expected ",
                            xa_cat3(format_sexp(Rty), ", got ", format_sexp(Aty))
                        )
                    )
            end,
            xa_air_v_check_ret_types(
                al_cdr(Targs),
                al_cdr(Rets),
                VarResults,
                al_wrap((Idx + 1)),
                FnName,
                BlkName,
                Src,
                Valtbl,
                E1
            )
        end
    end.

%% Verifies that a trap terminator supplies a recognized AIR runtime trap kind.
xa_air_v_check_trap_term(Targs, FnName, BlkName, Src, Errs) ->
    case (Targs =:= nil orelse Targs =:= []) of
        true -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "trap terminator missing kind operand");
        false ->
            A0 = al_car(Targs),
            Tag = xa_air_v_op_tag(A0),
            K = case ((Tag =:= 'imm-kind') orelse (Tag =:= 'imm-sym') orelse (Tag =:= 'imm-str')) of
                true -> xa_air_v_op_arg1(A0);
                false -> case (is_list(A0) orelse is_atom(A0)) of
                    true -> al_str(A0);
                    false -> nil
                end
            end,
            case ((K =:= nil orelse K =:= []) orelse al_null(xa_air_trap_valid_p(K))) of
                true -> xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Invalid trap kind " ++ format_sexp(A0)));
                false -> Errs
            end
    end.

%% Verifies that a switch terminator has unique arm keys and ends with a default blk-ref.
xa_air_v_check_switch_arms(Rest, SeenKeys, FnName, BlkName, Src, Errs) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "switch missing default blk-ref");
        false -> case al_null(al_cdr(Rest)) of
            true -> case (xa_air_v_op_tag(al_car(Rest)) =:= 'blk-ref') of
                true -> Errs;
                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "switch final arg must be default blk-ref")
            end;
            false -> A = al_car(Rest),
            case (not (xa_air_v_op_tag(A) =:= 'sw-arm')) of
                true -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "switch arm must be sw-arm");
                false ->
                    K = xa_air_v_op_arg1(A),
                    case al_truthy(xa_sb_has_p(K, SeenKeys)) of
                        true ->
                            xa_air_v_check_switch_arms(
                                al_cdr(Rest),
                                SeenKeys,
                                FnName,
                                BlkName,
                                Src,
                                xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Duplicate switch arm key " ++ format_sexp(K)))
                            );
                        false -> xa_air_v_check_switch_arms(al_cdr(Rest), xa_sb_put(K, true, SeenKeys), FnName, BlkName, Src, Errs)
                    end
            end
        end
    end.

%% Computes a feature bitmask (ptr, young, unique) over a parameter list to gate optional verifier passes.
xa_air_v_params_feat_mask(Params, Valtbl, Mask) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Mask;
        false ->
            P = al_car(Params),
            Nm = xa_air_v_param_name(P),
            Ty = xa_air_v_param_type(P),
            Facts = xa_air_v_param_facts(P),
            Vty = xa_air_v_val_type(Nm, Valtbl),
            Vfacts = xa_air_v_val_facts(Nm, Valtbl),
            B2 = case (al_truthy(xa_air_v_type_is_p(Ty, "ptr")) orelse al_truthy(xa_air_v_type_is_p(Vty, "ptr"))) of
                true -> 2;
                false -> 0
            end,
            B4 = case (al_truthy(xa_air_v_has_fact_p(Facts, "young")) orelse
                al_truthy(xa_air_v_has_fact_p(Vfacts, "young"))) of
                true -> 4;
                false -> 0
            end,
            B16 = case (al_truthy(xa_air_v_has_fact_p(Facts, "unique")) orelse
                al_truthy(xa_air_v_has_fact_p(Vfacts, "unique"))) of
                true -> 16;
                false -> 0
            end,
            xa_air_v_params_feat_mask(al_cdr(Params), Valtbl, (Mask bor ((B2 bor B4) bor B16)))
    end.

%% Validates block parameters for SSA uniqueness, valid types/facts, valtbl consistency, and entry unique bans.
xa_air_v_reg_check_blk_params(Params, B, Valtbl, SeenDefs, Fmask, FnName, BlkName, Errs) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [SeenDefs, Errs, Fmask];
        false ->
            P = al_car(Params),
            Nm = xa_air_v_param_name(P),
            Ty = xa_air_v_param_type(P),
            Facts = xa_air_v_param_facts(P),
            E0 = case (not al_truthy(xa_sb_has_p(Nm, SeenDefs))) of
                true -> Errs;
                false -> xa_air_v_push_err(Errs, FnName, BlkName, nil, ("Duplicate SSA definition of " ++ al_str(Nm)))
            end,
            Ns = case (not al_truthy(xa_sb_has_p(Nm, SeenDefs))) of
                true -> xa_sb_put(Nm, [Ty, B, -1], SeenDefs);
                false -> SeenDefs
            end,
            E1 = case al_truthy(xa_air_type_valid_p(Ty)) of
                true -> E0;
                false ->
                    xa_air_v_push_err(
                        E0,
                        FnName,
                        BlkName,
                        nil,
                        xa_cat4("Invalid block param type on ", al_str(Nm), ": ", format_sexp(Ty))
                    )
            end,
            E2 = xa_air_v_check_facts_list(Facts, FnName, BlkName, nil, ("block param " ++ al_str(Nm)), E1),
            Ve = xa_air_v_val_entry(Nm, Valtbl),
            E2u = case ((B =:= 0) andalso
                (al_truthy(xa_air_v_has_fact_p(Facts, "unique")) orelse
                    ((not (Ve =:= nil orelse Ve =:= [])) andalso
                        al_truthy(xa_air_v_has_fact_p(al_nth(2, Ve), "unique"))))) of
                true ->
                    xa_air_v_push_err(
                        E2,
                        FnName,
                        BlkName,
                        nil,
                        ("Entry block param " ++ (al_str(Nm) ++ " cannot carry imported unique fact"))
                    );
                false -> E2
            end,
            E3 = case (Ve =:= nil orelse Ve =:= []) of
                true -> xa_air_v_push_err(E2u, FnName, BlkName, nil, ("Block param missing from valtbl: " ++ al_str(Nm)));
                false -> case (((not al_truthy(xa_air_type_valid_p(Ty))) orelse
                        (not al_truthy(xa_air_type_valid_p(al_nth(1, Ve)))) orelse
                        al_truthy(xa_air_type_eq_p(Ty, al_nth(1, Ve)))) andalso
                    (al_nth(3, Ve) =:= B) andalso
                    ((al_nth(4, Ve) < 0) orelse (al_str(al_nth(5, Ve)) =:= "param"))) of
                    true -> E2u;
                    false -> xa_air_v_push_err(
                        E2u,
                        FnName,
                        BlkName,
                        nil,
                        ("valtbl metadata mismatch for block param " ++ al_str(Nm))
                    )
                end
            end,
            B2 = case (al_truthy(xa_air_v_type_is_p(Ty, "ptr")) orelse
                ((not (Ve =:= nil orelse Ve =:= [])) andalso
                    al_truthy(xa_air_v_type_is_p(al_nth(1, Ve), "ptr")))) of
                true -> 2;
                false -> 0
            end,
            B4 = case (al_truthy(xa_air_v_has_fact_p(Facts, "young")) orelse
                ((not (Ve =:= nil orelse Ve =:= [])) andalso
                    al_truthy(xa_air_v_has_fact_p(al_nth(2, Ve), "young")))) of
                true -> 4;
                false -> 0
            end,
            B16 = case (al_truthy(xa_air_v_has_fact_p(Facts, "unique")) orelse
                ((not (Ve =:= nil orelse Ve =:= [])) andalso
                    al_truthy(xa_air_v_has_fact_p(al_nth(2, Ve), "unique")))) of
                true -> 16;
                false -> 0
            end,
            Nmask = (Fmask bor ((B2 bor B4) bor B16)),
            xa_air_v_reg_check_blk_params(al_cdr(Params), B, Valtbl, Ns, Nmask, FnName, BlkName, E3)
    end.

%% Validates instruction destinations for SSA uniqueness, valid types, valtbl consistency, and feature flags.
xa_air_v_reg_check_dsts(Dsts, B, I, Valtbl, SeenDefs, Fmask, FnName, BlkName, Src, Errs) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> [SeenDefs, Errs, Fmask];
        false ->
            D = al_car(Dsts),
            Nm = xa_air_v_dst_name(D),
            Ty = xa_air_v_dst_type(D),
            E0 = case (not al_truthy(xa_sb_has_p(Nm, SeenDefs))) of
                true -> Errs;
                false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Duplicate SSA definition of " ++ al_str(Nm)))
            end,
            Ns = case (not al_truthy(xa_sb_has_p(Nm, SeenDefs))) of
                true -> xa_sb_put(Nm, [Ty, B, I], SeenDefs);
                false -> SeenDefs
            end,
            E1 = case al_truthy(xa_air_type_valid_p(Ty)) of
                true -> E0;
                false ->
                    xa_air_v_push_err(
                        E0,
                        FnName,
                        BlkName,
                        Src,
                        xa_cat4("Invalid dst type on ", al_str(Nm), ": ", format_sexp(Ty))
                    )
            end,
            Ve = xa_air_v_val_entry(Nm, Valtbl),
            E2 = case (Ve =:= nil orelse Ve =:= []) of
                true -> xa_air_v_push_err(E1, FnName, BlkName, Src, ("Dst variable missing from valtbl: " ++ al_str(Nm)));
                false -> case (((not al_truthy(xa_air_type_valid_p(Ty))) orelse
                        (not al_truthy(xa_air_type_valid_p(al_nth(1, Ve)))) orelse
                        al_truthy(xa_air_type_eq_p(Ty, al_nth(1, Ve)))) andalso
                    (al_nth(3, Ve) =:= B) andalso
                    (al_nth(4, Ve) =:= I)) of
                    true -> E1;
                    false -> xa_air_v_push_err(E1, FnName, BlkName, Src, ("valtbl metadata mismatch for dst " ++ al_str(Nm)))
                end
            end,
            B2 = case (al_truthy(xa_air_v_type_is_p(Ty, "ptr")) orelse
                ((not (Ve =:= nil orelse Ve =:= [])) andalso
                    al_truthy(xa_air_v_type_is_p(al_nth(1, Ve), "ptr")))) of
                true -> 2;
                false -> 0
            end,
            B4 = case ((not (Ve =:= nil orelse Ve =:= [])) andalso
                al_truthy(xa_air_v_has_fact_p(al_nth(2, Ve), "young"))) of
                true -> 4;
                false -> 0
            end,
            B16 = case ((not (Ve =:= nil orelse Ve =:= [])) andalso
                al_truthy(xa_air_v_has_fact_p(al_nth(2, Ve), "unique"))) of
                true -> 16;
                false -> 0
            end,
            Nmask = (Fmask bor ((B2 bor B4) bor B16)),
            xa_air_v_reg_check_dsts(al_cdr(Dsts), B, I, Valtbl, Ns, Nmask, FnName, BlkName, Src, E2)
    end.

%% Rejects unique facts attached to destinations of h.const, h.refine, or imm-data operations.
xa_air_v_check_unique_const_dsts(Dsts, Valtbl, FnName, BlkName, Src, Errs) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> Errs;
        false ->
            Nm = xa_air_v_dst_name(al_car(Dsts)),
            Facts = xa_air_v_val_facts(Nm, Valtbl),
            case al_truthy(xa_air_v_has_fact_p(Facts, "unique")) of
                true ->
                    xa_air_v_check_unique_const_dsts(
                        al_cdr(Dsts),
                        Valtbl,
                        FnName,
                        BlkName,
                        Src,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            ("Illegal unique fact on constant/refined value " ++ al_str(Nm))
                        )
                    );
                false -> xa_air_v_check_unique_const_dsts(al_cdr(Dsts), Valtbl, FnName, BlkName, Src, Errs)
            end
    end.

%% Rejects unique facts attached to destinations of non-allocating instructions.
xa_air_v_check_unique_nonalloc_dsts(Dsts, Opstr, Valtbl, FnName, BlkName, Src, Errs) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> Errs;
        false ->
            Nm = xa_air_v_dst_name(al_car(Dsts)),
            Facts = xa_air_v_val_facts(Nm, Valtbl),
            case al_truthy(xa_air_v_has_fact_p(Facts, "unique")) of
                true ->
                    xa_air_v_check_unique_nonalloc_dsts(
                        al_cdr(Dsts),
                        Opstr,
                        Valtbl,
                        FnName,
                        BlkName,
                        Src,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat4("Illegal unique fact on non-allocating op ", Opstr, " value ", al_str(Nm))
                        )
                    );
                false -> xa_air_v_check_unique_nonalloc_dsts(al_cdr(Dsts), Opstr, Valtbl, FnName, BlkName, Src, Errs)
            end
    end.

%% Walks a block's instructions checking op validity, arity, prefix pinning, unique, TC, offsets, atomics, and typing.
xa_air_v_check_insts_struct(Insts, I, N, B, SeenNonRefine, Blocks, Blkidx, Valtbl, DataMap, FnMap, SeenDefs, Fmask, FnName, BlkName, PrivP, Errs) ->
    case (I >= N) of
        true -> [SeenDefs, Errs, Fmask];
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Inst),
            Opstr = al_str(Op),
            Args = xa_air_inst_args(Inst),
            Dsts = xa_air_inst_dsts(Inst),
            Facts = xa_air_inst_facts(Inst),
            Attrs = xa_air_inst_attrs(Inst),
            Src = xa_air_inst_src(Inst),
            Info = xa_air_op_info(Op),
            Nargs = xa_list_len(Args),
            E1 = case (Info =:= nil orelse Info =:= []) of
                true -> xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Unknown instruction op " ++ Opstr));
                false ->
                    Catstr = al_str(al_nth(1, Info)),
                    MinA = al_nth(2, Info),
                    MaxA = al_nth(3, Info),
                    Ea = case (Catstr =:= "op") of
                        true -> Errs;
                        false ->
                            xa_air_v_push_err(
                                Errs,
                                FnName,
                                BlkName,
                                Src,
                                xa_cat4("Expected op category \"op\" for ", Opstr, ", got ", Catstr)
                            )
                    end,
                    Eb = case ((Nargs >= MinA) andalso
                        ((MaxA =:= nil orelse MaxA =:= []) orelse (MaxA < 0) orelse (Nargs =< MaxA))) of
                        true -> Ea;
                        false ->
                            xa_air_v_push_err(
                                Ea,
                                FnName,
                                BlkName,
                                Src,
                                xa_cat5(
                                    "Arg count mismatch for ",
                                    Opstr,
                                    ": got ",
                                    al_str(Nargs),
                                    xa_cat5(", expected [", al_str(MinA), "..", al_str(MaxA), "]")
                                )
                            )
                    end,
                    Eb
            end,
            Flags = xa_air_v_op_flags(Info),
            IsRefine = ((Opstr =:= "h.refine") orelse (not ((Flags band 4) =:= 0))),
            E2 = case (al_truthy(IsRefine) andalso al_truthy(SeenNonRefine)) of
                true ->
                    xa_air_v_push_err(
                        E1,
                        FnName,
                        BlkName,
                        Src,
                        ("Pinned op " ++ Opstr ++ " must appear only in the leading prefix of block")
                    );
                false -> E1
            end,
            NextNonRefine = case al_truthy(IsRefine) of
                true -> SeenNonRefine;
                false -> true
            end,
            Dres = xa_air_v_reg_check_dsts(Dsts, B, I, Valtbl, SeenDefs, Fmask, FnName, BlkName, Src, E2),
            Ns = al_nth(0, Dres),
            E3 = al_nth(1, Dres),
            Fmask1 = al_nth(2, Dres),
            IsCatchEnt = ((not ((Flags band 128) =:= 0)) orelse (Opstr =:= "h.catch.enter")),
            B32 = case al_truthy(IsCatchEnt) of
                true -> 32;
                false -> 0
            end,
            B64 = case ((not ((Flags band 256) =:= 0)) orelse (Opstr =:= "h.catch.exit")) of
                true -> 64;
                false -> 0
            end,
            B1 = case ((not ((Flags band 96) =:= 0)) orelse
                (Opstr =:= "h.arena.enter") orelse
                (Opstr =:= "h.arena.exit")) of
                true -> 1;
                false -> 0
            end,
            IsPtrOp = ((Opstr =:= "l.alloc") orelse
                (Opstr =:= "l.alloc.fill") orelse
                (Opstr =:= "l.addr") orelse
                (Opstr =:= "l.tag")),
            B2 = case al_truthy(IsPtrOp) of
                true -> 2;
                false -> 0
            end,
            B4 = case (al_truthy(IsPtrOp) orelse
                al_truthy(xa_air_v_wb_op_p(Opstr)) orelse
                al_truthy(xa_air_v_has_fact_p(Facts, "young")) orelse
                ((Opstr =:= "h.refine") andalso al_truthy(xa_air_v_args_have_young_fact_p(Args)))) of
                true -> 4;
                false -> 0
            end,
            B8 = case al_truthy(xa_air_v_consuming_op_p(Opstr, Flags, Attrs)) of
                true -> 8;
                false -> 0
            end,
            UniqueFactP = xa_air_v_has_fact_p(Facts, "unique"),
            B16 = case al_truthy(UniqueFactP) of
                true -> 16;
                false -> 0
            end,
            Nmask = (Fmask1 bor ((B1 bor B2) bor ((B4 bor B8) bor (B16 bor (B32 bor B64))))),
            E4a = case (Facts =:= nil orelse Facts =:= []) of
                true -> E3;
                false -> xa_air_v_check_facts_list(Facts, FnName, BlkName, Src, ("inst " ++ Opstr), E3)
            end,
            E4 = case al_null(xa_air_v_get_attr(Attrs, "ret-guard")) of
                true -> E4a;
                false ->
                    xa_air_v_push_err(
                        E4a,
                        FnName,
                        BlkName,
                        Src,
                        ("ret-guard attribute is only valid on tailcall terminators, not " ++ Opstr)
                    )
            end,
            E5 = xa_air_v_check_op_list(Args, Blocks, Blkidx, Valtbl, DataMap, FnName, BlkName, Src, IsCatchEnt, E4),
            E6 = case ((Opstr =:= "h.const") orelse
                (Opstr =:= "h.refine") orelse
                (al_truthy(xa_air_v_has_imm_data_arg_p(Args)) andalso
                    ((Opstr =:= "l.addr") orelse (Opstr =:= "l.tag") orelse (Opstr =:= "l.copy")))) of
                true -> Ea_1 = xa_air_v_check_unique_const_dsts(Dsts, Valtbl, FnName, BlkName, Src, E5),
                case al_truthy(UniqueFactP) of
                    true -> xa_air_v_push_err(Ea_1, FnName, BlkName, Src, ("Illegal unique fact on " ++ Opstr));
                    false -> Ea_1
                end;
                false -> case (not al_truthy(xa_air_v_unique_alloc_inst_p(Opstr, Args, Attrs))) of
                    true -> Ea_2 = xa_air_v_check_unique_nonalloc_dsts(Dsts, Opstr, Valtbl, FnName, BlkName, Src, E5),
                    case al_truthy(UniqueFactP) of
                        true ->
                            xa_air_v_push_err(
                                Ea_2,
                                FnName,
                                BlkName,
                                Src,
                                ("Illegal unique fact on non-allocating op " ++ Opstr)
                            );
                        false -> Ea_2
                    end;
                    false -> E5
                end
            end,
            _Th1 = case al_truthy(IsCatchEnt) of
                true ->
                    case ((Nargs =:= 1) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'blk-ref')) of
                        true -> E6;
                        false ->
                            xa_air_v_push_err(
                                E6,
                                FnName,
                                BlkName,
                                Src,
                                "h.catch.enter requires exactly 1 (blk HANDLER) argument"
                            )
                    end;
                false -> E6
            end,
            _Th2 = xa_air_v_check_tc_op(Opstr, Args, Dsts, Valtbl, PrivP, FnName, BlkName, Src, _Th1),
            _Th3 = xa_air_v_check_ptr_mem(Opstr, Args, Dsts, Valtbl, PrivP, FnName, BlkName, Src, _Th2),
            _Th4 = xa_air_v_check_const_offset(Opstr, Args, Valtbl, Blocks, FnName, BlkName, Src, _Th3),
            _Th5 = xa_air_v_check_atomic(Opstr, Flags, Args, Attrs, Valtbl, Blocks, FnName, BlkName, Src, _Th4),
            _Th6 = xa_air_v_check_inst_typing(Inst, Valtbl, Blocks, DataMap, FnMap, PrivP, FnName, BlkName, _Th5),
            xa_air_v_check_insts_struct(
                Insts,
                al_wrap((I + 1)),
                N,
                B,
                NextNonRefine,
                Blocks,
                Blkidx,
                Valtbl,
                DataMap,
                FnMap,
                Ns,
                Nmask,
                FnName,
                BlkName,
                PrivP,
                _Th6
            )
    end.

%% Returns true when every element of a return/parameter type list is tagged `val`.
xa_air_v_all_val_types_p(Ts) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_v_type_is_p(al_car(Ts), "val")) of
            true -> xa_air_v_all_val_types_p(al_cdr(Ts));
            false -> nil
        end
    end.

%% Validates a tailcall `(attr ret-guard <kind>)` descriptor against the supported runtime guard codes.
xa_air_v_ret_guard_kind_valid_p(K) ->
    (is_list(K) andalso
        ((K =:= "any") orelse
            (K =:= "fix") orelse
            (K =:= "f64") orelse
            (K =:= "string") orelse
            (K =:= "symbol") orelse
            (K =:= "pair") orelse
            (K =:= "list") orelse
            (K =:= "vec") orelse
            (K =:= "map") orelse
            (K =:= "closure") orelse
            (K =:= "slice") orelse
            (K =:= "strbuf") orelse
            (K =:= "pid") orelse
            (K =:= "i64-vec") orelse
            (K =:= "f64-vec") orelse
            (K =:= "f32-vec") orelse
            (K =:= "i32-vec") orelse
            (K =:= "u8-vec") orelse
            (K =:= "number") orelse
            (K =:= "bigint") orelse
            (K =:= "future") orelse
            (K =:= "raw-f64-struct") orelse
            (K =:= "raw-i64-struct"))).

%% Verifies that a `tailcall.rt` target with `(attr ret-guard ...)` returns tagged `val` results.
xa_air_v_rt_returns_val_p(Cname, FnMap) ->
    Callee = case (Cname =:= nil orelse Cname =:= []) of
        true -> nil;
        false -> xa_sb_get_val(Cname, FnMap)
    end,
    case (not (Callee =:= nil orelse Callee =:= [])) of
        true -> xa_air_v_all_val_types_p(xa_air_fn_rets(Callee));
        false -> case (not is_list(Cname)) of
            true -> nil;
            false -> case ((Cname =:= "rt_call_clo") orelse (Cname =:= "rt_call_clo_vec")) of
                true -> true;
                false -> case ((al_len(Cname) >= 5) andalso (al_sub(Cname, 0, 5) =:= "rt_b_")) of
                    true -> true;
                    false -> nil
                end
            end
        end
    end.

%% Verifies a block's terminator opcode, arity, operands, ret/catch-ret ABI limits, br/switch/trap, and tailcall sigs.
xa_air_v_check_term_struct(Term, Blocks, Blkidx, Valtbl, DataMap, FnMap, FnRets, FnName, BlkName, Errs) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> xa_air_v_push_err(Errs, FnName, BlkName, nil, "Block is missing a terminator");
        false ->
            Op = xa_air_term_op(Term),
            Opstr = al_str(Op),
            Args = xa_air_term_args(Term),
            Src = xa_air_term_src(Term),
            Info = xa_air_op_info(Op),
            Nargs = xa_list_len(Args),
            E1 = case (Info =:= nil orelse Info =:= []) of
                true -> xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Unknown terminator op " ++ Opstr));
                false ->
                    Catstr = al_str(al_nth(1, Info)),
                    MinA = al_nth(2, Info),
                    MaxA = al_nth(3, Info),
                    Ea = case (Catstr =:= "term") of
                        true -> Errs;
                        false ->
                            xa_air_v_push_err(
                                Errs,
                                FnName,
                                BlkName,
                                Src,
                                xa_cat4("Expected term category \"term\" for ", Opstr, ", got ", Catstr)
                            )
                    end,
                    Eb = case ((Nargs >= MinA) andalso
                        ((MaxA =:= nil orelse MaxA =:= []) orelse (MaxA < 0) orelse (Nargs =< MaxA))) of
                        true -> Ea;
                        false ->
                            xa_air_v_push_err(
                                Ea,
                                FnName,
                                BlkName,
                                Src,
                                xa_cat5(
                                    "Terminator arg count mismatch for ",
                                    Opstr,
                                    ": got ",
                                    al_str(Nargs),
                                    xa_cat5(", expected [", al_str(MinA), "..", al_str(MaxA), "]")
                                )
                            )
                    end,
                    Eb
            end,
            E2a = xa_air_v_check_op_list(Args, Blocks, Blkidx, Valtbl, DataMap, FnName, BlkName, Src, nil, E1),
            E2 = case ((not al_truthy(xa_air_v_tailcall_op_p(Opstr))) andalso
                (not al_null(xa_air_v_get_attr(xa_air_term_attrs(Term), "ret-guard")))) of
                true ->
                    xa_air_v_push_err(
                        E2a,
                        FnName,
                        BlkName,
                        Src,
                        ("ret-guard attribute is only valid on tailcall terminators, not " ++ Opstr)
                    );
                false -> E2a
            end,
            E3 = case (Opstr =:= "ret") of
                true -> Mvc = xa_air_v_count_mv_ops(Args, Valtbl, 0, 0),
                Ea_1 = xa_air_v_check_mv_counts(al_car(Mvc), al_cdr(Mvc), "ret", FnName, BlkName, Src, E2),
                xa_air_v_check_ret_types(
                    Args,
                    FnRets,
                    xa_air_v_has_attr_p(xa_air_fn_attrs(xa_sb_get_val(FnName, FnMap)), "var-results"),
                    0,
                    FnName,
                    BlkName,
                    Src,
                    Valtbl,
                    Ea_1
                );
                false -> case (Opstr =:= "h.catch-ret") of
                    true -> Mvc_1 = xa_air_v_count_mv_ops(Args, Valtbl, 0, 0),
                    Ea_2 = xa_air_v_check_mv_counts(al_car(Mvc_1), 0, "h.catch-ret", FnName, BlkName, Src, E2),
                    case (al_cdr(Mvc_1) > 0) of
                        true -> xa_air_v_push_err(Ea_2, FnName, BlkName, Src, "h.catch-ret does not support FP/SIMD operands");
                        false -> Ea_2
                    end;
                    false -> case (Opstr =:= "jump") of
                        true -> case ((Nargs =:= 1) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'blk-ref')) of
                            true -> E2;
                            false -> xa_air_v_push_err(E2, FnName, BlkName, Src, "jump requires single blk-ref argument")
                        end;
                        false -> case (Opstr =:= "br") of
                            true -> Ea_3 = case (Nargs =:= 3) of
                                true ->
                                    Cty = xa_air_v_op_type(al_car(Args), Valtbl),
                                    case ((not (Cty =:= nil orelse Cty =:= [])) andalso al_truthy(xa_air_v_type_is_p(Cty, "b1"))) of
                                        true -> E2;
                                        false ->
                                            xa_air_v_push_err(
                                                E2,
                                                FnName,
                                                BlkName,
                                                Src,
                                                ("br condition must have type b1, got " ++ format_sexp(Cty))
                                            )
                                    end;
                                false -> E2
                            end,
                            case ((Nargs =:= 3) andalso
                                (xa_air_v_op_tag(al_nth(1, Args)) =:= 'blk-ref') andalso
                                (xa_air_v_op_tag(al_nth(2, Args)) =:= 'blk-ref')) of
                                true -> Ea_3;
                                false -> xa_air_v_push_err(Ea_3, FnName, BlkName, Src, "br requires two blk-ref targets")
                            end;
                            false -> case (Opstr =:= "switch") of
                                true -> case (is_list(Args) andalso Args =/= []) of
                                    true ->
                                        Sty = xa_air_v_op_type(al_car(Args), Valtbl),
                                        Ea_4 = case ((not (Sty =:= nil orelse Sty =:= [])) andalso
                                            (al_truthy(xa_air_v_type_is_p(Sty, "val")) orelse al_truthy(xa_air_v_raw_int_type_p(Sty)))) of
                                            true -> E2;
                                            false ->
                                                xa_air_v_push_err(
                                                    E2,
                                                    FnName,
                                                    BlkName,
                                                    Src,
                                                    ("switch scrutinee must be val or raw integer, got " ++ format_sexp(Sty))
                                                )
                                        end,
                                        xa_air_v_check_switch_arms(al_cdr(Args), #{}, FnName, BlkName, Src, Ea_4);
                                    false -> E2
                                end;
                                false -> case (Opstr =:= "trap") of
                                    true -> xa_air_v_check_trap_term(Args, FnName, BlkName, Src, E2);
                                    false -> case al_truthy(xa_air_v_tailcall_op_p(Opstr)) of
                                        true -> Xargs = case (Opstr =:= "tailcall.rt") of
                                            true -> case ((xa_air_v_callee_name(Args) =:= "rt_b_funcall") andalso
                                                (is_list(Args) andalso Args =/= []) andalso
                                                al_pairp(al_cdr(Args))) of
                                                true -> al_cdr(al_cdr(Args));
                                                false -> nil
                                            end;
                                            false -> case (is_list(Args) andalso Args =/= []) of
                                                true -> al_cdr(Args);
                                                false -> nil
                                            end
                                        end,
                                        Exqw = case (Xargs =:= nil orelse Xargs =:= []) of
                                            true -> 0;
                                            false -> xa_air_v_extra_qwords_ops(Xargs, Valtbl, 0, 0, 0)
                                        end,
                                        Ea0 = xa_air_v_check_extra_args(Exqw, Opstr, FnName, BlkName, Src, E2),
                                        RgA = xa_air_v_get_attr(xa_air_term_attrs(Term), "ret-guard"),
                                        Ea_5 = case (RgA =:= nil orelse RgA =:= []) of
                                            true -> Ea0;
                                            false ->
                                                Rk = al_cdr(RgA),
                                                CurFn = xa_sb_get_val(FnName, FnMap),
                                                VrP = case (CurFn =:= nil orelse CurFn =:= []) of
                                                    true -> nil;
                                                    false -> xa_air_v_has_attr_p(xa_air_fn_attrs(CurFn), "var-results")
                                                end,
                                                case (not al_truthy(xa_air_v_ret_guard_kind_valid_p(Rk))) of
                                                    true -> xa_air_v_push_err(Ea0, FnName, BlkName, Src, ("Invalid ret-guard kind on " ++ Opstr));
                                                    false -> case (al_truthy(VrP) orelse
                                                        (not ((is_list(FnRets) andalso FnRets =/= []) andalso
                                                            al_null(al_cdr(FnRets)) andalso
                                                            al_truthy(xa_air_v_type_is_p(al_car(FnRets), "val"))))) of
                                                        true -> xa_air_v_push_err(
                                                            Ea0,
                                                            FnName,
                                                            BlkName,
                                                            Src,
                                                            (Opstr ++ " ret-guard requires single val return signature")
                                                        );
                                                        false -> Ea0
                                                    end
                                                end
                                        end,
                                        case ((Opstr =:= "tailcall") orelse (Opstr =:= "tailcall.u")) of
                                            true -> Cname = xa_air_v_callee_name(Args),
                                            Callee = case (Cname =:= nil orelse Cname =:= []) of
                                                true -> nil;
                                                false -> xa_sb_get_val(Cname, FnMap)
                                            end,
                                            case (Callee =:= nil orelse Callee =:= []) of
                                                true -> Ea_5;
                                                false ->
                                                    Eb_1 = xa_air_v_check_call_sig_args(
                                                        al_cdr(Args),
                                                        xa_air_fn_params(Callee),
                                                        0,
                                                        Cname,
                                                        Valtbl,
                                                        FnName,
                                                        BlkName,
                                                        Src,
                                                        Opstr,
                                                        Ea_5
                                                    ),
                                                    case (not (RgA =:= nil orelse RgA =:= [])) of
                                                        true ->
                                                            case al_truthy(xa_air_v_all_val_types_p(xa_air_fn_rets(Callee))) of
                                                                true -> Eb_1;
                                                                false ->
                                                                    xa_air_v_push_err(
                                                                        Eb_1,
                                                                        FnName,
                                                                        BlkName,
                                                                        Src,
                                                                        xa_cat4(Opstr, " to ", Cname, " ret-guard callee must return val results")
                                                                    )
                                                            end;
                                                        false ->
                                                            CreTs = xa_air_fn_rets(Callee),
                                                            case (al_truthy(xa_air_v_all_val_types_p(CreTs)) andalso
                                                                al_truthy(xa_air_v_all_val_types_p(FnRets)) andalso
                                                                (xa_list_len(CreTs) =< xa_list_len(FnRets))) of
                                                                true -> Eb_1;
                                                                false -> xa_air_v_check_type_lists_match(CreTs, FnRets, 0, Cname, FnName, BlkName, Src, Opstr, Eb_1)
                                                            end
                                                    end
                                            end;
                                            false -> case ((Opstr =:= "tailcall.rt") andalso (not (RgA =:= nil orelse RgA =:= []))) of
                                                true -> Cname_1 = xa_air_v_callee_name(Args),
                                                case al_truthy(xa_air_v_rt_returns_val_p(Cname_1, FnMap)) of
                                                    true -> Ea_5;
                                                    false ->
                                                        xa_air_v_push_err(
                                                            Ea_5,
                                                            FnName,
                                                            BlkName,
                                                            Src,
                                                            ("tailcall.rt ret-guard target must return tagged val: " ++ al_str(Cname_1))
                                                        )
                                                end;
                                                false -> Ea_5
                                            end
                                        end;
                                        false -> E2
                                    end
                                end
                            end
                        end
                    end
                end
            end,
            E3
    end.

%% Iterates over all basic blocks to verify blkidx consistency, block params, instructions, and terminators.
xa_air_v_check_blks_struct(Blocks, B, Nb, Blkidx, Valtbl, DataMap, FnMap, FnRets, SeenDefs, Fmask, FnName, PrivP, Errs) ->
    case (B >= Nb) of
        true -> [SeenDefs, Errs, Fmask];
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Insts = xa_air_blk_insts(Blk),
            Bid0 = xa_sb_get_val(Bname, Blkidx),
            E1 = case ((Bid0 =:= nil orelse Bid0 =:= []) orelse (not (Bid0 =:= B))) of
                true -> xa_air_v_push_err(Errs, FnName, Bname, nil, "Block index mismatch in blkidx");
                false -> Errs
            end,
            Pres = xa_air_v_reg_check_blk_params(xa_air_blk_params(Blk), B, Valtbl, SeenDefs, Fmask, FnName, Bname, E1),
            Ns1 = al_nth(0, Pres),
            E2 = al_nth(1, Pres),
            Fm1 = al_nth(2, Pres),
            Ires = xa_air_v_check_insts_struct(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                B,
                nil,
                Blocks,
                Blkidx,
                Valtbl,
                DataMap,
                FnMap,
                Ns1,
                Fm1,
                FnName,
                Bname,
                PrivP,
                E2
            ),
            Ns2 = al_nth(0, Ires),
            Fm2 = al_nth(2, Ires),
            _Th1 = Ires,
            _Th2 = al_nth(1, _Th1),
            _Th3 = xa_air_v_check_term_struct(
                xa_air_blk_term(Blk),
                Blocks,
                Blkidx,
                Valtbl,
                DataMap,
                FnMap,
                FnRets,
                FnName,
                Bname,
                _Th2
            ),
            xa_air_v_check_blks_struct(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Blkidx,
                Valtbl,
                DataMap,
                FnMap,
                FnRets,
                Ns2,
                Fm2,
                FnName,
                PrivP,
                _Th3
            )
    end.

%% Extracts outgoing CFG edges (target-bid arg-ops nil) from a terminator's blk-ref and sw-arm arguments.
xa_air_v_term_edges_loop(Args, Blkidx, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Args),
            Tag = xa_air_v_op_tag(A),
            case (Tag =:= 'blk-ref') of
                true -> Bid = xa_sb_get_val(xa_air_v_op_arg1(A), Blkidx),
                case (Bid =:= nil orelse Bid =:= []) of
                    true -> xa_air_v_term_edges_loop(al_cdr(Args), Blkidx, Acc);
                    false -> xa_air_v_term_edges_loop(al_cdr(Args), Blkidx, al_cons([Bid, xa_air_v_op_arg2(A), nil], Acc))
                end;
                false -> case (Tag =:= 'sw-arm') of
                    true -> Bref = xa_air_v_op_arg2(A),
                    case (xa_air_v_op_tag(Bref) =:= 'blk-ref') of
                        true ->
                            Bid_1 = xa_sb_get_val(xa_air_v_op_arg1(Bref), Blkidx),
                            case (Bid_1 =:= nil orelse Bid_1 =:= []) of
                                true -> xa_air_v_term_edges_loop(al_cdr(Args), Blkidx, Acc);
                                false -> xa_air_v_term_edges_loop(al_cdr(Args), Blkidx, al_cons([Bid_1, xa_air_v_op_arg2(Bref), nil], Acc))
                            end;
                        false -> xa_air_v_term_edges_loop(al_cdr(Args), Blkidx, Acc)
                    end;
                    false -> xa_air_v_term_edges_loop(al_cdr(Args), Blkidx, Acc)
                end
            end
    end.

%% Extracts exception handler CFG edges (target-bid arg-ops t) from h.catch.enter arguments.
xa_air_v_inst_handler_edges_args(Args, Blkidx, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Acc;
        false ->
            A = al_car(Args),
            case (xa_air_v_op_tag(A) =:= 'blk-ref') of
                true ->
                    Bid = xa_sb_get_val(xa_air_v_op_arg1(A), Blkidx),
                    case (Bid =:= nil orelse Bid =:= []) of
                        true -> xa_air_v_inst_handler_edges_args(al_cdr(Args), Blkidx, Acc);
                        false ->
                            xa_air_v_inst_handler_edges_args(
                                al_cdr(Args),
                                Blkidx,
                                al_cons([Bid, xa_air_v_op_arg2(A), true], Acc)
                            )
                    end;
                false -> xa_air_v_inst_handler_edges_args(al_cdr(Args), Blkidx, Acc)
            end
    end.

%% Scans for the sole catch-enter opcode, collecting handler CFG edges and target IDs.
xa_air_v_catch_edges_insts(Insts, I, N, Blkidx, Acc, TargetsM) ->
    case (I >= N) of
        true -> al_cons(lists:reverse(Acc), TargetsM);
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Inst),
            case (case is_list(Op) of
                true -> Op;
                false -> al_str(Op)
            end =:= "h.catch.enter") of
                true ->
                    Hes = xa_air_v_inst_handler_edges_args(xa_air_inst_args(Inst), Blkidx, nil),
                    Ntm = case (is_list(Hes) andalso Hes =/= []) of
                        true -> xa_sb_put(al_car(al_car(Hes)), true, TargetsM);
                        false -> TargetsM
                    end,
                    xa_air_v_catch_edges_insts(Insts, al_wrap((I + 1)), N, Blkidx, xa_rev_prepend(Hes, Acc), Ntm);
                false -> xa_air_v_catch_edges_insts(Insts, al_wrap((I + 1)), N, Blkidx, Acc, TargetsM)
            end
    end.

%% Projects an edge list to unique successors in first-seen order, without a map for ordinary branches.
xa_air_v_edges_to_succs(Edges, Acc) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> xa_air_v_dedup_ints(lists:reverse(Acc));
        false -> case ((Acc =:= nil orelse Acc =:= []) andalso al_null(al_cdr(Edges))) of
            true -> [al_car(al_car(Edges))];
            false -> case ((Acc =:= nil orelse Acc =:= []) andalso al_null(al_cdr(al_cdr(Edges)))) of
                true -> First = al_car(al_car(Edges)),
                Second = al_car(al_car(al_cdr(Edges))),
                case (First =:= Second) of
                    true -> [First];
                    false -> [First, Second]
                end;
                false -> xa_air_v_edges_to_succs(al_cdr(Edges), al_cons(al_car(al_car(Edges)), Acc))
            end
        end
    end.

%% Records a source block as a predecessor of each target block in the CFG predecessor map.
xa_air_v_add_preds(FromB, Tos, PredsMap) ->
    case (Tos =:= nil orelse Tos =:= []) of
        true -> PredsMap;
        false ->
            ToB = al_car(Tos),
            Cur = xa_sb_get_val(ToB, PredsMap),
            xa_air_v_add_preds(FromB, al_cdr(Tos), xa_sb_put(ToB, al_cons(FromB, Cur), PredsMap))
    end.

%% Records outgoing edges (from-b arg-ops handler-p) into each target block's incoming-edge list.
xa_air_v_add_in_edges(FromB, Edges, InEdgesMap) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> InEdgesMap;
        false ->
            Ed = al_car(Edges),
            ToB = al_car(Ed),
            ArgOps = al_nth(1, Ed),
            HandlerP = al_nth(2, Ed),
            Cur = xa_sb_get_val(ToB, InEdgesMap),
            xa_air_v_add_in_edges(
                FromB,
                al_cdr(Edges),
                xa_sb_put(ToB, al_cons([FromB, ArgOps, HandlerP], Cur), InEdgesMap)
            )
    end.

%% Reverses accumulated predecessor or incoming-edge lists across all blocks to restore block order.
xa_air_v_rev_map_lists(B, Nb, M) ->
    case (B >= Nb) of
        true -> M;
        false ->
            Xs = xa_sb_get_val(B, M),
            case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
                true -> xa_air_v_rev_map_lists(al_wrap((B + 1)), Nb, M);
                false -> xa_air_v_rev_map_lists(al_wrap((B + 1)), Nb, xa_sb_put(B, lists:reverse(Xs), M))
            end
    end.

%% Builds the full CFG representation (edges, succs, preds, in-edges, handler-targets) across all blocks.
%% A fresh build can prepend from the last block down; incremental callers retain the original accumulation order.
xa_air_v_build_cfg_loop(Blocks, B, Nb, Blkidx, EdgesM, SuccsM, PredsM, InEdgesM, HtargetsM) ->
    case ((B =:= 0) andalso
        is_map(EdgesM) andalso
        is_map(SuccsM) andalso
        is_map(PredsM) andalso
        is_map(InEdgesM) andalso
        is_map(HtargetsM) andalso
        (al_len(EdgesM) =:= 0) andalso
        (al_len(SuccsM) =:= 0) andalso
        (al_len(PredsM) =:= 0) andalso
        (al_len(InEdgesM) =:= 0) andalso
        (al_len(HtargetsM) =:= 0)) of
        true ->
            xa_air_v_build_cfg_desc(
                Blocks,
                al_wrap((Nb - 1)),
                Blkidx,
                EdgesM,
                SuccsM,
                PredsM,
                InEdgesM,
                HtargetsM,
                true
            );
        false -> xa_air_v_build_cfg_opts(Blocks, B, Nb, Blkidx, EdgesM, SuccsM, PredsM, InEdgesM, HtargetsM, true)
    end.

%% Build fresh predecessor and incoming-edge tables directly in canonical order. Reverse just a source's
%% edges when it has more than one: duplicate-target switch arms and handler edges must keep their order.
% local
xa_air_v_build_cfg_desc(Blocks, B, Blkidx, EdgesM, SuccsM, PredsM, InEdgesM, HtargetsM, CatchP) ->
    case (B < 0) of
        true -> [EdgesM, SuccsM, PredsM, InEdgesM, HtargetsM];
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Tedges = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_v_term_edges_loop(xa_air_term_args(Term), Blkidx, nil)
            end,
            Cres = case al_truthy(CatchP) of
                true ->
                    Insts = xa_air_blk_insts(Blk),
                    xa_air_v_catch_edges_insts(Insts, 0, xa_air_v_ninsts(Insts), Blkidx, nil, HtargetsM);
                false -> nil
            end,
            Alledges = case (Cres =:= nil orelse Cres =:= []) of
                true -> Tedges;
                false -> xa_append_fast(Tedges, al_car(Cres))
            end,
            Succs = xa_air_v_edges_to_succs(Alledges, nil),
            Incoming = case ((is_list(Alledges) andalso Alledges =/= []) andalso al_pairp(al_cdr(Alledges))) of
                true -> lists:reverse(Alledges);
                false -> Alledges
            end,
            xa_air_v_build_cfg_desc(
                Blocks,
                al_wrap((B - 1)),
                Blkidx,
                xa_sb_put(B, Alledges, EdgesM),
                xa_sb_put(B, Succs, SuccsM),
                xa_air_v_add_preds(B, Succs, PredsM),
                xa_air_v_add_in_edges(B, Incoming, InEdgesM),
                case (Cres =:= nil orelse Cres =:= []) of
                    true -> HtargetsM;
                    false -> al_cdr(Cres)
                end,
                CatchP
            )
    end.

%% Shares the CFG construction path while eliding the catch-edge rescan for a known catch-free function.
xa_air_v_build_cfg_opts(Blocks, B, Nb, Blkidx, EdgesM, SuccsM, PredsM, InEdgesM, HtargetsM, CatchP) ->
    case (B >= Nb) of
        true ->
            [
                EdgesM,
                SuccsM,
                xa_air_v_rev_map_lists(0, Nb, PredsM),
                xa_air_v_rev_map_lists(0, Nb, InEdgesM),
                HtargetsM
            ];
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Tedges = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_v_term_edges_loop(xa_air_term_args(Term), Blkidx, nil)
            end,
            Cres = case al_truthy(CatchP) of
                true ->
                    Insts = xa_air_blk_insts(Blk),
                    xa_air_v_catch_edges_insts(Insts, 0, xa_air_v_ninsts(Insts), Blkidx, nil, HtargetsM);
                false -> nil
            end,
            Alledges = case (Cres =:= nil orelse Cres =:= []) of
                true -> Tedges;
                false -> xa_append_fast(Tedges, al_car(Cres))
            end,
            Succs = xa_air_v_edges_to_succs(Alledges, nil),
            xa_air_v_build_cfg_opts(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Blkidx,
                xa_sb_put(B, Alledges, EdgesM),
                xa_sb_put(B, Succs, SuccsM),
                xa_air_v_add_preds(B, Succs, PredsM),
                xa_air_v_add_in_edges(B, Alledges, InEdgesM),
                case (Cres =:= nil orelse Cres =:= []) of
                    true -> HtargetsM;
                    false -> al_cdr(Cres)
                end,
                CatchP
            )
    end.

%% Iterative DFS computing reverse postorder (RPO) over reachable CFG blocks from the entry block.
xa_air_v_dfs_rpo_loop(Stk, Visited, Post, SuccsM) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Post;
        false ->
            Top = al_car(Stk),
            xa_air_v_dfs_rpo_cursor(al_car(Top), al_cdr(Top), al_cdr(Stk), Visited, Post, SuccsM)
    end.

%% Keep the current DFS frame in arguments. Only descent saves a frame; already-visited edges
%% advance their cursor without allocating, preserving the original successor and RPO order.
% local
xa_air_v_dfs_rpo_cursor(B, RemS, Parents, Visited, Post, SuccsM) ->
    case (RemS =:= nil orelse RemS =:= []) of
        true ->
            Next = al_cons(B, Post),
            case (Parents =:= nil orelse Parents =:= []) of
                true -> Next;
                false ->
                    Top = al_car(Parents),
                    xa_air_v_dfs_rpo_cursor(al_car(Top), al_cdr(Top), al_cdr(Parents), Visited, Next, SuccsM)
            end;
        false ->
            S = al_car(RemS),
            Rest = al_cdr(RemS),
            case al_truthy(xa_sb_has_p(S, Visited)) of
                true -> xa_air_v_dfs_rpo_cursor(B, Rest, Parents, Visited, Post, SuccsM);
                false ->
                    xa_air_v_dfs_rpo_cursor(
                        S,
                        xa_sb_get_val(S, SuccsM),
                        al_cons(al_cons(B, Rest), Parents),
                        xa_sb_put(S, true, Visited),
                        Post,
                        SuccsM
                    )
            end
    end.

%% Maps each reachable block ID to its 0-based RPO index for Cooper-Harvey-Kennedy dominator computation.
xa_air_v_build_rpo_num(Rpo, Idx, M) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> M;
        false -> xa_air_v_build_rpo_num(al_cdr(Rpo), al_wrap((Idx + 1)), xa_sb_put(al_car(Rpo), Idx, M))
    end.

%% Walks a dominator-tree finger upward along idom links until its RPO index is at or before the target.
xa_air_v_chk_up(F, Target, Idom, RpoNum) ->
    Rf = xa_sb_get_val(F, RpoNum),
    Rt = xa_sb_get_val(Target, RpoNum),
    case (Rf > Rt) of
        true -> xa_air_v_chk_up(xa_sb_get_val(F, Idom), Target, Idom, RpoNum);
        false -> F
    end.

%% Computes the nearest common dominator of two blocks using the Cooper-Harvey-Kennedy two-finger algorithm.
xa_air_v_chk_intersect(B1, B2, Idom, RpoNum) ->
    case (B1 =:= B2) of
        true -> B1;
        false ->
            F1 = xa_air_v_chk_up(B1, B2, Idom, RpoNum),
            F2 = xa_air_v_chk_up(B2, F1, Idom, RpoNum),
            xa_air_v_chk_intersect(F1, F2, Idom, RpoNum)
    end.

%% Finds the first predecessor of a block that already has a computed idom entry.
xa_air_v_chk_first_pred(Preds, Idom) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> nil;
        false -> case (not al_truthy(xa_sb_has_p(al_car(Preds), Idom))) of
            true -> xa_air_v_chk_first_pred(al_cdr(Preds), Idom);
            false -> al_cons(al_car(Preds), al_cdr(Preds))
        end
    end.

%% Intersects all processed predecessors' dominator chains to compute a block's new immediate dominator.
xa_air_v_chk_merge_preds(Preds, CurIdom, Idom, RpoNum) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> CurIdom;
        false ->
            P = al_car(Preds),
            case (not al_truthy(xa_sb_has_p(P, Idom))) of
                true -> xa_air_v_chk_merge_preds(al_cdr(Preds), CurIdom, Idom, RpoNum);
                false ->
                    xa_air_v_chk_merge_preds(
                        al_cdr(Preds),
                        xa_air_v_chk_intersect(P, CurIdom, Idom, RpoNum),
                        Idom,
                        RpoNum
                    )
            end
    end.

%% Runs one iterative Cooper-Harvey-Kennedy pass over RPO blocks, returning updated idom map and changed flag.
xa_air_v_chk_pass(Rpo, PredsM, Idom, RpoNum, Changed) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> al_cons(Idom, Changed);
        false ->
            B = al_car(Rpo),
            case (B =:= 0) of
                true -> xa_air_v_chk_pass(al_cdr(Rpo), PredsM, Idom, RpoNum, Changed);
                false ->
                    Ps = xa_sb_get_val(B, PredsM),
                    Fp = xa_air_v_chk_first_pred(Ps, Idom),
                    case (Fp =:= nil orelse Fp =:= []) of
                        true -> xa_air_v_chk_pass(al_cdr(Rpo), PredsM, Idom, RpoNum, Changed);
                        false ->
                            NewId = xa_air_v_chk_merge_preds(al_cdr(Fp), al_car(Fp), Idom, RpoNum),
                            OldId = xa_sb_get_val(B, Idom),
                            case ((OldId =:= nil orelse OldId =:= []) orelse (not (OldId =:= NewId))) of
                                true -> xa_air_v_chk_pass(al_cdr(Rpo), PredsM, xa_sb_put(B, NewId, Idom), RpoNum, true);
                                false -> xa_air_v_chk_pass(al_cdr(Rpo), PredsM, Idom, RpoNum, Changed)
                            end
                    end
            end
    end.

%% Iterates CHK dominator passes until convergence to produce the exact immediate-dominator tree.
xa_air_v_compute_idom_loop(Rpo, PredsM, Idom, RpoNum) ->
    Res = xa_air_v_chk_pass(Rpo, PredsM, Idom, RpoNum, nil),
    case al_null(al_cdr(Res)) of
        true -> al_car(Res);
        false -> xa_air_v_compute_idom_loop(Rpo, PredsM, al_car(Res), RpoNum)
    end.

%% Tests whether block a dominates block b by walking idom links toward the entry block.
xa_air_v_dom_p(A, B, Idom) ->
    case (A =:= B) of
        true -> true;
        false -> case (B =:= 0) of
            true -> nil;
            false -> P = xa_sb_get_val(B, Idom),
            case (P =:= nil orelse P =:= []) of
                true -> nil;
                false -> case (P =:= B) of
                    true -> nil;
                    false -> xa_air_v_dom_p(A, P, Idom)
                end
            end
        end
    end.

%% Verifies that every SSA variable used at (b, idx) is strictly dominated by its defining site.
xa_air_v_check_var_dom(Vars, B, Idx, ReachableP, Valtbl, Idom, FnName, BlkName, Src, Errs) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> Errs;
        false ->
            Vn = al_car(Vars),
            Ve = xa_air_v_val_entry(Vn, Valtbl),
            case (Ve =:= nil orelse Ve =:= []) of
                true -> xa_air_v_check_var_dom(al_cdr(Vars), B, Idx, ReachableP, Valtbl, Idom, FnName, BlkName, Src, Errs);
                false ->
                    DefBlk = al_nth(3, Ve),
                    DefIdx = al_nth(4, Ve),
                    DefOp = al_str(al_nth(5, Ve)),
                    Ok = case (DefBlk =:= B) of
                        true -> ((DefIdx < 0) orelse (DefIdx < Idx) orelse (DefOp =:= "param"));
                        false -> case (ReachableP =:= nil orelse ReachableP =:= []) of
                            true -> true;
                            false -> xa_air_v_dom_p(DefBlk, B, Idom)
                        end
                    end,
                    case al_truthy(Ok) of
                        true -> xa_air_v_check_var_dom(al_cdr(Vars), B, Idx, ReachableP, Valtbl, Idom, FnName, BlkName, Src, Errs);
                        false ->
                            xa_air_v_check_var_dom(
                                al_cdr(Vars),
                                B,
                                Idx,
                                ReachableP,
                                Valtbl,
                                Idom,
                                FnName,
                                BlkName,
                                Src,
                                xa_air_v_push_err(
                                    Errs,
                                    FnName,
                                    BlkName,
                                    Src,
                                    xa_cat5(
                                        "SSA dominance violation: use of ",
                                        al_str(Vn),
                                        " (defined in blk ",
                                        al_str(DefBlk),
                                        xa_cat3(" idx ", al_str(DefIdx), ") not dominated")
                                    )
                                )
                            )
                    end
            end
    end.

%% Checks SSA dominance for all operand uses across a block's instruction sequence.
xa_air_v_check_dom_insts(Insts, I, N, B, ReachableP, Valtbl, Idom, FnName, BlkName, Errs) ->
    case (I >= N) of
        true -> Errs;
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Vars = xa_air_v_inst_vars(Inst),
            E1 = xa_air_v_check_var_dom(
                Vars,
                B,
                I,
                ReachableP,
                Valtbl,
                Idom,
                FnName,
                BlkName,
                xa_air_inst_src(Inst),
                Errs
            ),
            xa_air_v_check_dom_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                B,
                ReachableP,
                Valtbl,
                Idom,
                FnName,
                BlkName,
                E1
            )
    end.

%% Checks SSA dominance across all blocks and rejects orphan handler blocks untargeted by reachable h.catch.enter.
xa_air_v_check_dom_blks(Blocks, B, Nb, RpoNum, Valtbl, Idom, HtargetsM, FnName, Errs) ->
    case (B >= Nb) of
        true -> Errs;
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Insts = xa_air_blk_insts(Blk),
            N = xa_air_v_ninsts(Insts),
            ReachableP = xa_sb_has_p(B, RpoNum),
            IsH = xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler"),
            E0 = case (al_truthy(IsH) andalso
                ((ReachableP =:= nil orelse ReachableP =:= []) orelse
                    (not al_truthy(xa_sb_has_p(B, HtargetsM))))) of
                true ->
                    xa_air_v_push_err(
                        Errs,
                        FnName,
                        Bname,
                        nil,
                        "Orphan handler block not targeted by any reachable h.catch.enter"
                    );
                false -> Errs
            end,
            E1 = xa_air_v_check_dom_insts(Insts, 0, N, B, ReachableP, Valtbl, Idom, FnName, Bname, E0),
            Term = xa_air_blk_term(Blk),
            E2 = case (Term =:= nil orelse Term =:= []) of
                true -> E1;
                false ->
                    xa_air_v_check_var_dom(
                        xa_air_v_term_vars(Term),
                        B,
                        N,
                        ReachableP,
                        Valtbl,
                        Idom,
                        FnName,
                        Bname,
                        xa_air_term_src(Term),
                        E1
                    )
            end,
            xa_air_v_check_dom_blks(Blocks, al_wrap((B + 1)), Nb, RpoNum, Valtbl, Idom, HtargetsM, FnName, E2)
    end.

%% Enforces that edges into a unique block param pass a single-use, non-constant unique variable.
xa_air_v_check_unique_edge_params(ArgOps, Bparams, Idx, Valtbl, Blocks, UsesM, FnName, BlkName, Errs) ->
    case ((ArgOps =:= nil orelse ArgOps =:= []) orelse (Bparams =:= nil orelse Bparams =:= [])) of
        true -> Errs;
        false ->
            Bp = al_car(Bparams),
            Aop = al_car(ArgOps),
            Bfacts = xa_air_v_param_facts(Bp),
            Bname = xa_air_v_param_name(Bp),
            IsU = case xa_air_v_has_fact_p(Bfacts, "unique") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_v_has_fact_p(xa_air_v_val_facts(Bname, Valtbl), "unique")
            end,
            case (IsU =:= nil orelse IsU =:= []) of
                true -> xa_air_v_check_unique_edge_params(
                    al_cdr(ArgOps),
                    al_cdr(Bparams),
                    al_wrap((Idx + 1)),
                    Valtbl,
                    Blocks,
                    UsesM,
                    FnName,
                    BlkName,
                    Errs
                );
                false -> case ((xa_air_v_op_tag(Aop) =:= var) andalso
                    al_truthy(begin
                        Anm = xa_air_v_op_arg1(Aop),
                        case al_truthy(xa_air_v_has_fact_p(xa_air_v_val_facts(Anm, Valtbl), "unique")) of
                            true ->
                                al_null(xa_air_v_val_const_origin_loop(Anm, Valtbl, Blocks, #{}, 0));
                            false -> nil
                        end
                    end)) of
                    true -> Anm_1 = xa_air_v_op_arg1(Aop),
                    Aroot = xa_air_v_refine_root(Anm_1, Valtbl, Blocks, #{}, 0),
                    Uc = begin
                        U = xa_sb_get_val(Aroot, UsesM),
                        case (U =:= nil orelse U =:= []) of
                            true -> 0;
                            false -> U
                        end
                    end,
                    E1 = case (Uc > 1) of
                        true ->
                            xa_air_v_push_err(
                                Errs,
                                FnName,
                                BlkName,
                                nil,
                                ("Block param " ++ (al_str(Bname) ++ (" carries unique fact but edge arg " ++ (al_str(Anm_1) ++ " has multiple uses"))))
                            );
                        false -> Errs
                    end,
                    xa_air_v_check_unique_edge_params(
                        al_cdr(ArgOps),
                        al_cdr(Bparams),
                        al_wrap((Idx + 1)),
                        Valtbl,
                        Blocks,
                        UsesM,
                        FnName,
                        BlkName,
                        E1
                    );
                    false -> xa_air_v_check_unique_edge_params(
                        al_cdr(ArgOps),
                        al_cdr(Bparams),
                        al_wrap((Idx + 1)),
                        Valtbl,
                        Blocks,
                        UsesM,
                        FnName,
                        BlkName,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            nil,
                            ("Block param " ++ (al_str(Bname) ++ " carries unique fact but edge passes non-unique or constant arg"))
                        )
                    )
                end
            end
    end.

%% Checks all incoming CFG edges to a block against its unique block parameters.
xa_air_v_check_unique_edges_loop(InEdges, Bparams, Valtbl, Blocks, UsesM, FnName, BlkName, Errs) ->
    case (InEdges =:= nil orelse InEdges =:= []) of
        true -> Errs;
        false ->
            Ed = al_car(InEdges),
            xa_air_v_check_unique_edges_loop(
                al_cdr(InEdges),
                Bparams,
                Valtbl,
                Blocks,
                UsesM,
                FnName,
                BlkName,
                xa_air_v_check_unique_edge_params(
                    al_nth(1, Ed),
                    Bparams,
                    0,
                    Valtbl,
                    Blocks,
                    UsesM,
                    FnName,
                    BlkName,
                    Errs
                )
            )
    end.

%% Audits unique block-parameter ownership transfer across all non-entry blocks using root use counts.
xa_air_v_check_unique_blks_uses(Blocks, B, Nb, InEdgesM, Valtbl, UsesM, FnName, Errs) ->
    case (B >= Nb) of
        true -> Errs;
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Bparams = xa_air_blk_params(Blk),
            Ies = xa_sb_get_val(B, InEdgesM),
            E1 = case ((B =:= 0) orelse (Ies =:= nil orelse Ies =:= [])) of
                true -> Errs;
                false -> xa_air_v_check_unique_edges_loop(Ies, Bparams, Valtbl, Blocks, UsesM, FnName, Bname, Errs)
            end,
            xa_air_v_check_unique_blks_uses(Blocks, al_wrap((B + 1)), Nb, InEdgesM, Valtbl, UsesM, FnName, E1)
    end.

%% Convenience wrapper invoking xa-air-v-check-unique-blks-uses with an empty use-count map.
xa_air_v_check_unique_blks(Blocks, B, Nb, InEdgesM, Valtbl, FnName, Errs) ->
    xa_air_v_check_unique_blks_uses(Blocks, B, Nb, InEdgesM, Valtbl, #{}, FnName, Errs).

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

%% Converts a list of capability names or bitmasks into a combined mask, reporting unknown capabilities.
xa_air_v_caps_to_mask(Caps, Acc, FnName, BlkName, Src, Errs) ->
    case (Caps =:= nil orelse Caps =:= []) of
        true -> al_cons(Acc, Errs);
        false ->
            C = al_car(Caps),
            case is_number(C) of
                true -> xa_air_v_caps_to_mask(al_cdr(Caps), (Acc bor C), FnName, BlkName, Src, Errs);
                false -> B = xa_air_cap_bit(al_str(C)),
                case (is_number(B) andalso (not (B =:= 0))) of
                    true -> xa_air_v_caps_to_mask(al_cdr(Caps), (Acc bor B), FnName, BlkName, Src, Errs);
                    false ->
                        xa_air_v_caps_to_mask(
                            al_cdr(Caps),
                            Acc,
                            FnName,
                            BlkName,
                            Src,
                            xa_air_v_push_err(Errs, FnName, BlkName, Src, ("Unknown capability " ++ al_str(C)))
                        )
                end
            end
    end.

%% Verifies each required capability in a list against a function's allowed capability set.
xa_air_v_check_req_cap_list(Reqs, Allowed, FnName, BlkName, Src, Ctx, Errs) ->
    case (Reqs =:= nil orelse Reqs =:= []) of
        true -> Errs;
        false ->
            R = al_car(Reqs),
            case is_number(R) of
                true -> case ((R =:= 0) orelse al_truthy(xa_air_cap_allowed_p(R, Allowed))) of
                    true -> xa_air_v_check_req_cap_list(al_cdr(Reqs), Allowed, FnName, BlkName, Src, Ctx, Errs);
                    false ->
                        xa_air_v_check_req_cap_list(
                            al_cdr(Reqs),
                            Allowed,
                            FnName,
                            BlkName,
                            Src,
                            Ctx,
                            xa_air_v_push_err(
                                Errs,
                                FnName,
                                BlkName,
                                Src,
                                xa_cat4("Capability violation in ", Ctx, ": requires ", al_str(R))
                            )
                        )
                end;
                false -> case (xa_air_cap_bit(al_str(R)) =:= 0) of
                    true -> xa_air_v_check_req_cap_list(
                        al_cdr(Reqs),
                        Allowed,
                        FnName,
                        BlkName,
                        Src,
                        Ctx,
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat4("Unknown capability ", al_str(R), " in ", Ctx)
                        )
                    );
                    false -> case al_truthy(xa_air_cap_allowed_p(al_str(R), Allowed)) of
                        true -> xa_air_v_check_req_cap_list(al_cdr(Reqs), Allowed, FnName, BlkName, Src, Ctx, Errs);
                        false -> xa_air_v_check_req_cap_list(
                            al_cdr(Reqs),
                            Allowed,
                            FnName,
                            BlkName,
                            Src,
                            Ctx,
                            xa_air_v_push_err(
                                Errs,
                                FnName,
                                BlkName,
                                Src,
                                xa_cat4("Capability violation in ", Ctx, ": requires ", al_str(R))
                            )
                        )
                    end
                end
            end
    end.

%% Checks whether a single capability, list, or bitmask is permitted by a function's declared capabilities.
xa_air_v_check_cap_allowed(Req, Allowed, FnName, BlkName, Src, Ctx, Errs) ->
    case ((Req =:= nil orelse Req =:= []) orelse (Req =:= 0)) of
        true -> Errs;
        false -> case is_number(Allowed) of
            true -> case is_number(Req) of
                true -> case ((Req =:= 0) orelse al_truthy(xa_air_cap_allowed_p(Req, Allowed))) of
                    true -> Errs;
                    false ->
                        xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat4("Capability violation in ", Ctx, ": requires ", format_sexp(Req))
                        )
                end;
                false -> case (is_list(Req) andalso Req =/= []) of
                    true -> Mr = xa_air_v_caps_to_mask(Req, 0, FnName, BlkName, Src, Errs),
                    Rmask = al_car(Mr),
                    E1 = al_cdr(Mr),
                    case ((Rmask =:= 0) orelse al_truthy(xa_air_cap_allowed_p(Rmask, Allowed))) of
                        true -> E1;
                        false ->
                            xa_air_v_push_err(
                                E1,
                                FnName,
                                BlkName,
                                Src,
                                xa_cat4("Capability violation in ", Ctx, ": requires ", format_sexp(Req))
                            )
                    end;
                    false -> Rmask_1 = xa_air_cap_bit(al_str(Req)),
                    case ((Rmask_1 =:= nil orelse Rmask_1 =:= []) orelse (Rmask_1 =:= 0)) of
                        true -> xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat4("Unknown capability ", al_str(Req), " in ", Ctx)
                        );
                        false -> case al_truthy(xa_air_cap_allowed_p(Rmask_1, Allowed)) of
                            true -> Errs;
                            false -> xa_air_v_push_err(
                                Errs,
                                FnName,
                                BlkName,
                                Src,
                                xa_cat4("Capability violation in ", Ctx, ": requires ", al_str(Req))
                            )
                        end
                    end
                end
            end;
            false -> case (is_list(Req) andalso Req =/= []) of
                true -> xa_air_v_check_req_cap_list(Req, Allowed, FnName, BlkName, Src, Ctx, Errs);
                false -> case (xa_air_cap_bit(al_str(Req)) =:= 0) of
                    true -> xa_air_v_push_err(
                        Errs,
                        FnName,
                        BlkName,
                        Src,
                        xa_cat4("Unknown capability ", al_str(Req), " in ", Ctx)
                    );
                    false -> case al_truthy(xa_air_cap_allowed_p(al_str(Req), Allowed)) of
                        true -> Errs;
                        false -> xa_air_v_push_err(
                            Errs,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat4("Capability violation in ", Ctx, ": requires ", al_str(Req))
                        )
                    end
                end
            end
        end
    end.

%% Validates (cap ...) and (caps ...) instruction/terminator attributes against the function's capabilities.
xa_air_v_check_attr_caps(Attrs, Allowed, FnName, BlkName, Src, Opstr, Errs, HasCap) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> al_cons(HasCap, Errs);
        false ->
            A = al_car(Attrs),
            case ((is_list(A) andalso A =/= []) andalso
                (al_str(al_car(A)) =:= "cap") andalso
                al_pairp(al_cdr(A))) of
                true -> E1 = xa_air_v_check_cap_allowed(al_nth(1, A), Allowed, FnName, BlkName, Src, Opstr, Errs),
                xa_air_v_check_attr_caps(al_cdr(Attrs), Allowed, FnName, BlkName, Src, Opstr, E1, true);
                false -> case ((is_list(A) andalso A =/= []) andalso (al_str(al_car(A)) =:= "caps")) of
                    true -> E1_1 = xa_air_v_check_cap_allowed(al_cdr(A), Allowed, FnName, BlkName, Src, Opstr, Errs),
                    xa_air_v_check_attr_caps(
                        al_cdr(Attrs),
                        Allowed,
                        FnName,
                        BlkName,
                        Src,
                        Opstr,
                        E1_1,
                        case HasCap of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                (not al_null(al_cdr(A)))
                        end
                    );
                    false -> xa_air_v_check_attr_caps(al_cdr(Attrs), Allowed, FnName, BlkName, Src, Opstr, Errs, HasCap)
                end
            end
    end.

%% Checks privilege/capability constraints for one op or terminator and accumulates its effect bitmask.
xa_air_v_check_op_caps_eff(Op, Args, Attrs, Src, PrivP, FnCaps, FnMap, FnName, BlkName, UsedEff, Errs) ->
    Opstr = al_str(Op),
    Info = xa_air_op_info(Op),
    OpEff = xa_air_v_op_eff(Info),
    OpFlags = xa_air_v_op_flags(Info),
    Aeres = xa_air_v_attr_eff_mask(Attrs, 0, nil),
    HasAttrEff = al_car(Aeres),
    AttrEff = al_cdr(Aeres),
    ExtraCap = xa_air_v_op_extra_cap(Info),
    FfiI2pP = case (Opstr =:= "l.i64.to.ptr") of
        true ->
            begin
                Ca = xa_air_v_get_attr(Attrs, "cap"),
                ((not (Ca =:= nil orelse Ca =:= [])) andalso (al_str(al_cdr(Ca)) =:= "ffi"))
            end;
        false -> nil
    end,
    E0 = case ((PrivP =:= nil orelse PrivP =:= []) andalso
        (FfiI2pP =:= nil orelse FfiI2pP =:= []) andalso
        (not ((OpFlags band 1024) =:= 0))) of
        true ->
            xa_air_v_push_err(
                Errs,
                FnName,
                BlkName,
                Src,
                ("Privileged op " ++ (Opstr ++ " requires privileged module"))
            );
        false -> Errs
    end,
    E1 = case al_truthy(PrivP) of
        true -> E0;
        false ->
            Ea = xa_air_v_check_cap_allowed(ExtraCap, FnCaps, FnName, BlkName, Src, Opstr, E0),
            Cr = xa_air_v_check_attr_caps(Attrs, FnCaps, FnName, BlkName, Src, Opstr, Ea, nil),
            HasCap = al_car(Cr),
            Eb = al_cdr(Cr),
            Ec = case ((Opstr =:= "l.sys") andalso (HasCap =:= nil orelse HasCap =:= [])) of
                true ->
                    xa_air_v_push_err(
                        Eb,
                        FnName,
                        BlkName,
                        Src,
                        "l.sys requires explicit (cap ...) attribute in non-privileged module"
                    );
                false -> Eb
            end,
            case ((Opstr =:= "call.clo") orelse (Opstr =:= "tailcall.clo") orelse (Opstr =:= "h.mv.call")) of
                true -> Pa = xa_air_v_get_attr(Attrs, "pure"),
                case ((not (Pa =:= nil orelse Pa =:= [])) andalso (not al_null(al_cdr(Pa)))) of
                    true -> Ec;
                    false -> xa_air_v_check_cap_allowed("dyn", FnCaps, FnName, BlkName, Src, Opstr, Ec)
                end;
                false -> case (Opstr =:= "h.clo.new") of
                    true -> Cname = xa_air_v_callee_name(Args),
                    Ch = case (Cname =:= nil orelse Cname =:= []) of
                        true -> nil;
                        false -> xa_sb_has_p(Cname, FnMap)
                    end,
                    case (Ch =:= nil orelse Ch =:= []) of
                        true -> Ec;
                        false ->
                            xa_air_v_check_cap_allowed(
                                xa_air_fn_caps(xa_sb_get_val(Cname, FnMap)),
                                FnCaps,
                                FnName,
                                BlkName,
                                Src,
                                xa_cat3(Opstr, " ", Cname),
                                Ec
                            )
                    end;
                    false -> Ec
                end
            end
    end,
    RgA = xa_air_v_get_attr(Attrs, "ret-guard"),
    RgTrap = case ((not (RgA =:= nil orelse RgA =:= [])) andalso (not (al_cdr(RgA) =:= "any"))) of
        true -> 32;
        false -> 0
    end,
    case al_truthy(xa_air_v_call_op_p(Opstr)) of
        true -> Cname_1 = xa_air_v_callee_name(Args),
        IsNontail = ((Opstr =:= "call") orelse (Opstr =:= "call.u")),
        CallTrap = (case al_truthy(IsNontail) of
    true -> 32;
    false -> 0
end bor RgTrap),
        Callee = case (Cname_1 =:= nil orelse Cname_1 =:= []) of
            true -> nil;
            false -> xa_sb_get_val(Cname_1, FnMap)
        end,
        RecDiv = case (Cname_1 =:= FnName) of
            true -> 64;
            false -> 0
        end,
        case (Callee =:= nil orelse Callee =:= []) of
            true -> al_cons((((UsedEff bor OpEff) bor AttrEff) bor CallTrap), E1);
            false ->
                Ceff = begin
                    Ce = xa_air_fn_effects(Callee),
                    case (Ce =:= nil orelse Ce =:= []) of
                        true -> 0;
                        false -> Ce
                    end
                end,
                U2 = ((((UsedEff bor Ceff) bor AttrEff) bor CallTrap) bor RecDiv),
                E2 = case al_truthy(PrivP) of
                    true -> E1;
                    false ->
                        xa_air_v_check_cap_allowed(
                            xa_air_fn_caps(Callee),
                            FnCaps,
                            FnName,
                            BlkName,
                            Src,
                            xa_cat3(Opstr, " ", Cname_1),
                            E1
                        )
                end,
                al_cons(U2, E2)
        end;
        false -> case ((Opstr =:= "call.rt") orelse (Opstr =:= "tailcall.rt")) of
            true -> CallTrap_1 = (case (Opstr =:= "call.rt") of
    true -> 32;
    false -> 0
end bor RgTrap),
            U1 = case (al_truthy(PrivP) andalso al_truthy(HasAttrEff)) of
                true -> ((UsedEff bor AttrEff) bor CallTrap_1);
                false -> (((UsedEff bor OpEff) bor AttrEff) bor CallTrap_1)
            end,
            al_cons(U1, E1);
            false -> case ((Opstr =:= "call.clo") orelse (Opstr =:= "h.mv.call")) of
                true -> al_cons((((UsedEff bor OpEff) bor AttrEff) bor 32), E1);
                false -> al_cons((((UsedEff bor OpEff) bor AttrEff) bor RgTrap), E1)
            end
        end
    end.

%% Accumulates effect masks and checks privilege/capability rules across all instructions in a block.
xa_air_v_caps_eff_insts(Insts, I, N, PrivP, FnCaps, FnMap, FnName, BlkName, UsedEff, Errs) ->
    case (I >= N) of
        true -> al_cons(UsedEff, Errs);
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Res = xa_air_v_check_op_caps_eff(
                xa_air_inst_op(Inst),
                xa_air_inst_args(Inst),
                xa_air_inst_attrs(Inst),
                xa_air_inst_src(Inst),
                PrivP,
                FnCaps,
                FnMap,
                FnName,
                BlkName,
                UsedEff,
                Errs
            ),
            xa_air_v_caps_eff_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                PrivP,
                FnCaps,
                FnMap,
                FnName,
                BlkName,
                al_car(Res),
                al_cdr(Res)
            )
    end.

%% Accumulates effect masks and checks privilege/capability rules across all blocks' instructions and terminators.
xa_air_v_caps_eff_blks(Blocks, B, Nb, PrivP, FnCaps, FnMap, FnName, UsedEff, Errs) ->
    case (B >= Nb) of
        true -> al_cons(UsedEff, Errs);
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Insts = xa_air_blk_insts(Blk),
            R1 = xa_air_v_caps_eff_insts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                PrivP,
                FnCaps,
                FnMap,
                FnName,
                Bname,
                UsedEff,
                Errs
            ),
            Term = xa_air_blk_term(Blk),
            R2 = case (Term =:= nil orelse Term =:= []) of
                true -> R1;
                false ->
                    xa_air_v_check_op_caps_eff(
                        xa_air_term_op(Term),
                        xa_air_term_args(Term),
                        xa_air_term_attrs(Term),
                        xa_air_term_src(Term),
                        PrivP,
                        FnCaps,
                        FnMap,
                        FnName,
                        Bname,
                        al_car(R1),
                        al_cdr(R1)
                    )
            end,
            xa_air_v_caps_eff_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                PrivP,
                FnCaps,
                FnMap,
                FnName,
                al_car(R2),
                al_cdr(R2)
            )
    end.

%% Tests whether any successor block has an RPO index <= the predecessor's (indicating a CFG back-edge).
xa_air_v_has_back_edge_succs(Succs, PredRpo, RpoNum) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> nil;
        false ->
            Srpo = xa_sb_get_val(al_car(Succs), RpoNum),
            case ((not (Srpo =:= nil orelse Srpo =:= [])) andalso (Srpo =< PredRpo)) of
                true -> true;
                false -> xa_air_v_has_back_edge_succs(al_cdr(Succs), PredRpo, RpoNum)
            end
    end.

%% Detects whether a function's reachable CFG contains any loop back-edge (requiring div unless total).
xa_air_v_has_back_edge_p(Rpo, SuccsM, RpoNum) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> nil;
        false ->
            B = al_car(Rpo),
            Brpo = xa_sb_get_val(B, RpoNum),
            Succs = xa_sb_get_val(B, SuccsM),
            case ((not (Succs =:= nil orelse Succs =:= [])) andalso
                al_truthy(xa_air_v_has_back_edge_succs(Succs, Brpo, RpoNum))) of
                true -> true;
                false -> xa_air_v_has_back_edge_p(al_cdr(Rpo), SuccsM, RpoNum)
            end
    end.

%% Verifies that declared function effects cover all body, callee, and loop effects and that capability checks hold.
xa_air_v_check_caps_and_effects(Fn, ModAttrs, AllowPrivP, FnMap, Rpo, SuccsM, RpoNum, Errs) ->
    FnName = xa_air_fn_name(Fn),
    Blocks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blocks),
    PrivP = case al_truthy(AllowPrivP) of
        true ->
            xa_air_v_has_attr_p(ModAttrs, "privileged");
        false -> nil
    end,
    FnCaps = xa_air_fn_caps(Fn),
    DeclEff = begin
        De = xa_air_fn_effects(Fn),
        case (De =:= nil orelse De =:= []) of
            true -> 0;
            false -> De
        end
    end,
    Res = xa_air_v_caps_eff_blks(Blocks, 0, Nb, PrivP, FnCaps, FnMap, FnName, 0, Errs),
    LoopDiv = case (al_null(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "total")) andalso
        al_truthy(xa_air_v_has_back_edge_p(Rpo, SuccsM, RpoNum))) of
        true -> 64;
        false -> 0
    end,
    UsedEff = (al_car(Res) bor LoopDiv),
    E1 = al_cdr(Res),
    case ((UsedEff band DeclEff) =:= UsedEff) of
        true -> E1;
        false ->
            Missing = al_wrap(((UsedEff bor DeclEff) - DeclEff)),
            xa_air_v_push_err(
                E1,
                FnName,
                nil,
                nil,
                xa_cat4(
                    "Effect summary mismatch: declared mask ",
                    al_str(DeclEff),
                    " does not cover used effects ",
                    (al_str(UsedEff) ++ (" (missing bits " ++ (al_str(Missing) ++ ")")))
                )
            )
    end.

%% Runs the full target-neutral AIR verifier pipeline on one function (structure, SSA, dom, regions, P1, alloc, reuse, caps).
xa_air_v_verify_fn_opts(Fn, ModAttrs, FnMap, DataMap, AllowPrivP) ->
    FnName = xa_air_fn_name(Fn),
    Blocks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blocks),
    Valtbl = xa_air_fn_valtbl(Fn),
    Blkidx = xa_air_fn_blkidx(Fn),
    Fparams = xa_air_fn_params(Fn),
    Frets = xa_air_fn_rets(Fn),
    OrderedVars = xa_air_v_ordered_vars(Fn),
    PrivP = case al_truthy(AllowPrivP) of
        true ->
            xa_air_v_has_attr_p(ModAttrs, "privileged");
        false -> nil
    end,
    Fattrs = xa_air_fn_attrs(Fn),
    E0 = xa_air_v_check_fn_params(Fparams, #{}, FnName, nil),
    E0p = xa_air_v_check_extra_args(
        xa_air_v_extra_qwords_params(Fparams, 0, 0, 0),
        "Function parameters",
        FnName,
        nil,
        nil,
        E0
    ),
    E0a = case ((PrivP =:= nil orelse PrivP =:= []) andalso al_truthy(xa_air_v_has_attr_p(Fattrs, "noguard"))) of
        true -> xa_air_v_push_err(E0p, FnName, nil, nil, "Function attr noguard requires privileged module");
        false -> E0p
    end,
    E0b = case ((PrivP =:= nil orelse PrivP =:= []) andalso al_truthy(xa_air_v_has_attr_p(Fattrs, "entry"))) of
        true -> xa_air_v_push_err(E0a, FnName, nil, nil, "Function attr entry requires privileged module");
        false -> E0a
    end,
    E1a = xa_air_v_check_fn_rets(Frets, 0, FnName, E0b),
    Rmvc = xa_air_v_count_mv_types(Frets, 0, 0),
    E1b = case (al_truthy(xa_air_v_has_attr_p(Fattrs, "var-results")) andalso
        (not (Frets =:= ["val", "val", "val", "val", "val", "val", "val", "val"]))) of
        true ->
            xa_air_v_push_err(
                E1a,
                FnName,
                nil,
                nil,
                "Function attr var-results requires eight val result slots"
            );
        false -> E1a
    end,
    E1 = xa_air_v_check_mv_counts(
        al_car(Rmvc),
        al_cdr(Rmvc),
        "Function return signature",
        FnName,
        nil,
        nil,
        E1b
    ),
    case (Nb =< 0) of
        true ->
            Errs = lists:reverse(xa_air_v_push_err(E1, FnName, nil, nil, "Function has no basic blocks")),
            [(Errs =:= nil orelse Errs =:= []), Errs];
        false ->
            Blk0 = xa_air_v_blk_at(Blocks, 0),
            E2 = xa_air_v_check_entry_params_loop(
                Fparams,
                xa_air_blk_params(Blk0),
                0,
                FnName,
                xa_air_blk_name(Blk0),
                E1
            ),
            FeatMask0 = xa_air_v_params_feat_mask(Fparams, Valtbl, 0),
            Sres = xa_air_v_check_blks_struct(
                Blocks,
                0,
                Nb,
                Blkidx,
                Valtbl,
                DataMap,
                FnMap,
                Frets,
                #{},
                FeatMask0,
                FnName,
                PrivP,
                E2
            ),
            SeenDefs = al_nth(0, Sres),
            E3 = al_nth(1, Sres),
            FeatMask = al_nth(2, Sres),
            E4 = xa_air_v_check_valtbl_entries(OrderedVars, Valtbl, SeenDefs, FnName, E3),
            E5 = xa_air_v_check_unique_const_valtbl_blks(OrderedVars, Valtbl, Blocks, FnName, E4),
            Cfg = xa_air_v_build_cfg_opts(
                Blocks,
                0,
                Nb,
                Blkidx,
                #{},
                #{},
                #{},
                #{},
                #{},
                (not ((FeatMask band 32) =:= 0))
            ),
            EdgesM = al_nth(0, Cfg),
            SuccsM = al_nth(1, Cfg),
            PredsM = al_nth(2, Cfg),
            InEdgesM = al_nth(3, Cfg),
            HtargetsM = al_nth(4, Cfg),
            S0 = xa_sb_get_val(0, SuccsM),
            Rpo = xa_air_v_dfs_rpo_loop([al_cons(0, S0)], xa_sb_put(0, true, #{}), nil, SuccsM),
            RpoNum = xa_air_v_build_rpo_num(Rpo, 0, #{}),
            Idom = xa_air_v_compute_idom_loop(Rpo, PredsM, xa_sb_put(0, 0, #{}), RpoNum),
            E6 = xa_air_v_check_dom_blks(Blocks, 0, Nb, RpoNum, Valtbl, Idom, HtargetsM, FnName, E5),
            UsesM = case (not ((FeatMask band 24) =:= 0)) of
                true -> xa_air_v_count_fn_uses(Blocks, 0, Nb, Valtbl, #{});
                false -> #{}
            end,
            E7 = xa_air_v_check_unique_blks_uses(Blocks, 0, Nb, InEdgesM, Valtbl, UsesM, FnName, E6),
            Rres = case ((E7 =:= nil orelse E7 =:= []) andalso ((FeatMask band 97) =:= 0)) of
                true -> al_cons(#{}, E7);
                false -> xa_air_v_check_regions_cfg(Fn, OrderedVars, (not ((FeatMask band 1) =:= 0)), SuccsM, E7)
            end,
            RstackM = al_car(Rres),
            E8 = al_cdr(Rres),
            DoYoungWb = case AllowPrivP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not ((FeatMask band 4) =:= 0))
            end,
            DoP1 = case AllowPrivP of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    (not ((FeatMask band 2) =:= 0))
            end,
            Hptrs = case al_truthy(DoYoungWb) of
                true -> xa_air_v_compute_heap_ptrs(Blocks, EdgesM);
                false -> #{}
            end,
            E9 = case al_truthy(DoYoungWb) of
                true -> xa_air_v_check_young_and_wb(Fn, Rpo, RpoNum, SuccsM, InEdgesM, Hptrs, FnMap, PrivP, OrderedVars, E8);
                false -> E8
            end,
            E10 = xa_air_v_check_p1_and_alloc_ext(
                Fn,
                RpoNum,
                RstackM,
                DataMap,
                FnMap,
                PrivP,
                OrderedVars,
                DoP1,
                DoYoungWb,
                E9
            ),
            E11 = case (not ((FeatMask band 8) =:= 0)) of
                true -> xa_air_v_check_consume_uses(Fn, RpoNum, RstackM, OrderedVars, UsesM, E10);
                false -> E10
            end,
            E12 = xa_air_v_check_caps_and_effects(Fn, ModAttrs, AllowPrivP, FnMap, Rpo, SuccsM, RpoNum, E11),
            Errs_1 = lists:reverse(E12),
            [(Errs_1 =:= nil orelse Errs_1 =:= []), Errs_1]
    end.

%% Verifies a single AIR function with privileged mode enabled and an empty static data map.
xa_air_verify_fn(Fn, ModAttrs, FnMap) ->
    xa_air_v_verify_fn_opts(Fn, ModAttrs, FnMap, #{}, true).

%% Builds the module's static data label map while checking for duplicate labels, valid kinds, and valid payloads.
xa_air_v_build_data_map_opts(DataList, DataMap, PrivP, Errs) ->
    case (DataList =:= nil orelse DataList =:= []) of
        true -> al_cons(DataMap, Errs);
        false ->
            D = al_car(DataList),
            Lbl = al_str(al_nth(0, D)),
            Kind = al_str(al_nth(1, D)),
            HasPl = (al_pairp(al_cdr(D)) andalso al_pairp(al_cdr(al_cdr(D)))),
            Payload = case al_truthy(HasPl) of
                true -> al_nth(2, D);
                false -> nil
            end,
            E1 = case (not al_truthy(xa_sb_has_p(Lbl, DataMap))) of
                true -> Errs;
                false -> xa_air_v_push_err(Errs, "<module>", nil, nil, ("Duplicate data label " ++ Lbl))
            end,
            E2 = case (al_truthy(xa_air_data_kind_valid_p(Kind)) orelse al_truthy(xa_air_type_valid_p(Kind))) of
                true -> E1;
                false -> xa_air_v_push_err(E1, "<module>", nil, nil, xa_cat4("Invalid data kind ", Kind, " on ", Lbl))
            end,
            E3 = case ((HasPl =:= nil orelse HasPl =:= []) orelse
                al_truthy(xa_air_v_data_payload_ok_p(Kind, Payload))) of
                true -> E2;
                false -> xa_air_v_push_err(E2, "<module>", nil, nil, xa_cat4("Invalid ", Kind, " data payload on ", Lbl))
            end,
            E4 = case ((PrivP =:= nil orelse PrivP =:= []) andalso (Kind =:= "raw")) of
                true ->
                    xa_air_v_push_err(
                        E3,
                        "<module>",
                        nil,
                        nil,
                        ("Raw data section requires privileged module on " ++ Lbl)
                    );
                false -> E3
            end,
            xa_air_v_build_data_map_opts(al_cdr(DataList), xa_sb_put(Lbl, Kind, DataMap), PrivP, E4)
    end.

%% Builds the module static-data kind map with privileged data kinds enabled by default.
xa_air_v_build_data_map(DataList, DataMap, Errs) ->
    xa_air_v_build_data_map_opts(DataList, DataMap, true, Errs).

%% Builds the module's function lookup table while rejecting duplicate function names.
xa_air_v_build_fn_map(Funcs, FnMap, Errs) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(FnMap, Errs);
        false ->
            Fn = al_car(Funcs),
            Nm = xa_air_fn_name(Fn),
            case (not al_truthy(xa_sb_has_p(Nm, FnMap))) of
                true -> xa_air_v_build_fn_map(al_cdr(Funcs), xa_sb_put(Nm, Fn, FnMap), Errs);
                false ->
                    xa_air_v_build_fn_map(
                        al_cdr(Funcs),
                        FnMap,
                        xa_air_v_push_err(Errs, Nm, nil, nil, "Duplicate function name in module")
                    )
            end
    end.

%% Identifies runtime-reserved linker labels (_start, rt_gc_entry, xa_init_program) forbidden as entry aliases.
xa_air_v_reserved_entry_lbl_p(Lbl) ->
    ((Lbl =:= "_start") orelse (Lbl =:= "rt_gc_entry") orelse (Lbl =:= "xa_init_program")).

%% Validates exported (entry ...) alias names against duplicates, function names, and reserved labels.
xa_air_v_check_entry_names_loop(Xs, FnName, FnMap, SeenAliases, Errs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(SeenAliases, Errs);
        false ->
            X = al_car(Xs),
            case (is_list(X) orelse is_atom(X)) of
                true -> Anm = case is_list(X) of
                    true -> X;
                    false -> symbol_to_string(X)
                end,
                E1 = case (not al_truthy(xa_sb_has_p(Anm, SeenAliases))) of
                    true -> Errs;
                    false -> xa_air_v_push_err(Errs, FnName, nil, nil, ("Duplicate entry alias " ++ Anm))
                end,
                E2 = case (not al_truthy(xa_sb_has_p(Anm, FnMap))) of
                    true -> E1;
                    false -> xa_air_v_push_err(E1, FnName, nil, nil, ("Entry alias collides with function name " ++ Anm))
                end,
                E3 = case al_null(xa_air_v_reserved_entry_lbl_p(Anm)) of
                    true -> E2;
                    false -> xa_air_v_push_err(E2, FnName, nil, nil, ("Entry alias collides with reserved label " ++ Anm))
                end,
                Nsa = case (not al_truthy(xa_sb_has_p(Anm, SeenAliases))) of
                    true -> xa_sb_put(Anm, true, SeenAliases);
                    false -> SeenAliases
                end,
                xa_air_v_check_entry_names_loop(al_cdr(Xs), FnName, FnMap, Nsa, E3);
                false -> case ((is_list(X) andalso X =/= []) andalso al_truthy(xa_air_proper_list_p(X))) of
                    true -> xa_air_v_check_entry_names_loop(xa_append_fast(X, al_cdr(Xs)), FnName, FnMap, SeenAliases, Errs);
                    false -> xa_air_v_check_entry_names_loop(al_cdr(Xs), FnName, FnMap, SeenAliases, Errs)
                end
            end
    end.

%% Scans a function's attribute list to verify all (entry ...) alias declarations.
xa_air_v_check_fn_entry_aliases(Attrs, FnName, FnMap, SeenAliases, Errs) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> al_cons(SeenAliases, Errs);
        false ->
            It = al_car(Attrs),
            case ((is_list(It) andalso It =/= []) andalso
                (string:lowercase(al_str(al_car(It))) =:= "entry") andalso
                al_pairp(al_cdr(It))) of
                true ->
                    Res = xa_air_v_check_entry_names_loop(al_cdr(It), FnName, FnMap, SeenAliases, Errs),
                    xa_air_v_check_fn_entry_aliases(al_cdr(Attrs), FnName, FnMap, al_car(Res), al_cdr(Res));
                false -> xa_air_v_check_fn_entry_aliases(al_cdr(Attrs), FnName, FnMap, SeenAliases, Errs)
            end
    end.

%% Verifies uniqueness and non-collision of (entry ...) aliases across every function in a module.
xa_air_v_check_all_entry_aliases(Funcs, FnMap, SeenAliases, Errs) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> Errs;
        false ->
            Fn = al_car(Funcs),
            Res = xa_air_v_check_fn_entry_aliases(xa_air_fn_attrs(Fn), xa_air_fn_name(Fn), FnMap, SeenAliases, Errs),
            xa_air_v_check_all_entry_aliases(al_cdr(Funcs), FnMap, al_car(Res), al_cdr(Res))
    end.

%% Verifies every function in a module sequentially and accumulates all verifier diagnostics.
xa_air_v_verify_funcs_loop(Funcs, ModAttrs, FnMap, DataMap, AllowPrivP, AccErrs) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> AccErrs;
        false ->
            Res = xa_air_v_verify_fn_opts(al_car(Funcs), ModAttrs, FnMap, DataMap, AllowPrivP),
            Ferrs = al_nth(1, Res),
            xa_air_v_verify_funcs_loop(
                al_cdr(Funcs),
                ModAttrs,
                FnMap,
                DataMap,
                AllowPrivP,
                xa_rev_prepend(Ferrs, AccErrs)
            )
    end.

%% Verifies an AIR module's attributes, static data, entry aliases, and functions with optional privilege allowance.
xa_air_verify_mod_opts(Mod, AllowPrivP) ->
    Funcs = xa_air_mod_funcs(Mod),
    ModAttrs = xa_air_mod_attrs(Mod),
    DataList = xa_air_mod_data(Mod),
    Ep = case ((AllowPrivP =:= nil orelse AllowPrivP =:= []) andalso
        al_truthy(xa_air_v_has_attr_p(ModAttrs, "privileged"))) of
        true -> [("[AIR verify] " ++ (al_str(xa_air_mod_name(Mod)) ++ ": Module declares privileged attr without allow-privileged-p"))];
        false -> nil
    end,
    ModPrivP = case al_truthy(AllowPrivP) of
        true ->
            xa_air_v_has_attr_p(ModAttrs, "privileged");
        false -> nil
    end,
    DmRes = xa_air_v_build_data_map_opts(DataList, #{}, ModPrivP, Ep),
    DataMap = al_car(DmRes),
    E0 = al_cdr(DmRes),
    FmRes = xa_air_v_build_fn_map(Funcs, #{}, E0),
    FnMap = al_car(FmRes),
    E1 = al_cdr(FmRes),
    E1b = xa_air_v_check_all_entry_aliases(Funcs, FnMap, #{}, E1),
    E2 = xa_air_v_verify_funcs_loop(Funcs, ModAttrs, FnMap, DataMap, AllowPrivP, E1b),
    Errs = lists:reverse(E2),
    [(Errs =:= nil orelse Errs =:= []), Errs].

%% Public entry point verifying an unprivileged air-mod record.
xa_air_verify_mod(Mod) ->
    xa_air_verify_mod_opts(Mod, nil).

%% Parses and verifies textual AIR source as an unprivileged module.
xa_air_verify_str(Src) ->
    Pr = xa_air_parse_str(Src),
    case al_null(al_car(Pr)) of
        true -> [nil, [al_cdr(Pr)]];
        false -> xa_air_verify_mod(al_cdr(Pr))
    end.

%% Parses and verifies textual AIR source with privileged module features permitted.
xa_air_verify_str_priv(Src) ->
    Pr = xa_air_parse_str(Src),
    case al_null(al_car(Pr)) of
        true -> [nil, [al_cdr(Pr)]];
        false -> xa_air_verify_mod_opts(al_cdr(Pr), true)
    end.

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

%% End-to-end M4a self-test covering privileged ops, round-trip printing, and negative privilege/P1/TC/data/entry cases.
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
    PrivSrc = "(air-module m4a_priv\n              (attrs privileged)\n              (data d_bytes bytes \"abc\")\n              (data d_bytes_list bytes (65 66 67))\n              (data d_raw raw (1 2 3 4))\n              (data d_str string \"ok\")\n              (func helper ((x val)) -> (val)\n                (attrs (effects alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.cons x x))\n                  (ret c)))\n              (func rt_priv_fn ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) noguard (entry \"rt_b_not\" \"rt_b_not2\"))\n                (block entry ((x val) (n i64))\n                  (= (hp0 i64) (l.hp.get))\n                  (= (hl0 i64) (l.hl.get))\n                  (= (fp0 i64) (l.fp.get))\n                  (= (sa i64) (l.sym.addr (sym rt_symtab)))\n                  (= (p0 ptr) (l.i64.to.ptr hp0))\n                  (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                  (= (i1 i64) (l.ptr.to.i64 p1))\n                  (l.hp.set hp0)\n                  (l.hl.set hl0)\n                  (l.memcpy p1 p0 (i 8))\n                  (l.memset p1 (i 0) (i 8))\n                  (= (_wr i64) (l.sys write (i 1) p0 (i 8)))\n                  (= (ap ptr) (l.addr x))\n                  (= (ai i64) (l.ptr.to.i64 ap))\n                  (= (_c val) (call helper x))\n                  (= (ap2 ptr) (l.i64.to.ptr ai))\n                  (= (ap3 ptr) (l.ptr.add ap2 (i 8)))\n                  (l.store val ap3 (i 0) x)\n                  (= (abuf ptr) (l.alloca (i 24)))\n                  (l.store i64 abuf (i 0) (i 99))\n                  (= (abuf_i i64) (l.ptr.to.i64 abuf))\n                  (l.icache.flush abuf_i (i 32))\n                  (= (_stx i64) (l.sys statx (i -100) abuf (i 0) (i 0) abuf))\n                  (= (_prc i64) (l.sys prctl (i 15) abuf_i (i 0) (i 0) (i 0)))\n                  (= (_sec i64) (l.sys seccomp (i 0) (i 0) abuf))\n                  (= (_cr i64) (l.sys close_range (i 3) (i 10) (i 0)))\n                  (= (_fc i64) (l.sys fchmod (i 3) (i 420)))\n                  (= (_fca i64) (l.sys fchmodat (i -100) abuf (i 420) (i 0)))\n                  (= (_ac4 i64) (l.sys accept4 (i 3) abuf abuf (i 0)))\n                  (= (_prl i64) (l.sys prlimit64 (i 0) (i 7) abuf abuf))\n                  (= (v0 val) (l.val.from.i64 n))\n                  (= (tc0 i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                  (l.tc.store i64 (sym gc-minor-cnt) tc0)\n                  (l.tc.store i64 (sym old-alt-start) n)\n                  (ret v0))))",
    P1 = xa_air_parse_str(PrivSrc),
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
    PosUnprivTc = xa_air_verify_str("(air-module m_unpriv_tc\n                (func f () -> (val)\n                  (attrs (effects read) (caps))\n                  (block entry ()\n                    (= (v val) (l.tc.load extra-args (i 0)))\n                    (ret v))))"),
    E1b = case al_truthy(al_car(PosUnprivTc)) of
        true -> E1;
        false -> al_cons(("pos-unpriv-tc failed: " ++ al_str(al_nth(1, PosUnprivTc))), E1)
    end,
    NegUnpriv = [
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
    ],
    E2 = xa_air_m4a_check_reject_all(NegUnpriv, true, E1b),
    NegPriv = [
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
        ],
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
    ],
    E3 = xa_air_m4a_ptr_mem_errs(xa_air_m4a_check_reject_all(NegPriv, true, E2)),
    BadDataParse = [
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
    ],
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
    R1NegUnpriv = [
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
        ],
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
    ],
    E5 = xa_air_m4a_check_reject_all(R1NegUnpriv, nil, E4),
    R1PosUnpriv = [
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
    ],
    E6 = xa_air_m4a_check_pass_all(R1PosUnpriv, nil, E5),
    OwNeg = [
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
    ],
    E7 = xa_air_m4a_check_reject_all(OwNeg, nil, E6),
    OwPos = [
        [
            "rev-ow-pos-string-tag5-hdr",
            "(air-module ow5 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i -5))) (ret w))))"
        ],
        [
            "rev-ow-pos-pair-tag1-cdr",
            "(air-module ow6 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 1)))\n                    (= (w val) (l.load val q (i 15))) (ret w))))"
        ]
    ],
    E8 = xa_air_m4a_check_pass_all(OwPos, nil, E7),
    case (E8 =:= nil orelse E8 =:= []) of
        true -> [true, "xa-air-m4a-selftest"];
        false -> [nil, "xa-air-m4a-selftest", lists:reverse(E8)]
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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
    end.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


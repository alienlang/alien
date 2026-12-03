% [Alien pure view (erlang) | 627 fns, 0 structs | 165 effectful]
% effects: sys-exec=31, spawn=7, pmap=2
-module(alien_mod).
-export([xal_min2/2, xal_max2/2, xal_list_len_acc/2, xal_list_len/1, xal_rev_append/2, xal_align_pad/2, xal_page_align_4096/1, xal_slice_opt/3, xal_repeat_chunk/3, xal_zeros/1, xal_nops/1, xal_a64_nops/1, xal_bytes_of_loop/2, xal_bytes_of/1, xal_u32_to_i32/1, xal_check_range/4, xal_check_sec_len/2, xal_read_u32_at/2, xal_read_u64_at/2, xal_read_slice_at/4, xal_read_str_at/2, xal_split_prefix/3, xal_v256_chunks/2, xal_list_to_v256/1, xal_v256_ref/2, xal_str_cmp_byte_loop/4, xal_str_cmp_loop/4, xal_str_lt_/2, xal_merge_str_car/3, xal_merge_str_pass/2, xal_runs_str_car/3, xal_msort_str_runs/1, xal_sort_by_car_str/1, xal_merge_str_list/3, xal_merge_str_list_pass/2, xal_runs_str_list/3, xal_msort_str_list_runs/1, xal_sort_str_list/1, xal_merge_fx_car/3, xal_merge_fx_pass/2, xal_runs_fx_car/3, xal_msort_fx_runs/1, xal_sort_by_car_fx/1, xal_merge_vdesc/4, xal_merge_vdesc_pass/3, xal_runs_vdesc/4, xal_msort_vdesc_runs/2, xal_sort_vdesc/2, xal_rfind_byte/3, xal_path_dirname/1, xal_path_basename/1, xal_path_join/2, xal_strip_ext/1, xal_is_stem_ok/1, xal_safe_stem_loop/5, xal_safe_stem/2, xal_mkdir_p_loop/3, xal_mkdir_p/1, xal_atomic_write_ts/5, xal_atomic_write/4, xal_mac_msg/2, xal_mac_path/1, xal_read_regular/1, xal_read_authentic/2, xal_read_authentic_notry/2, xal_authentic_p/2, xal_read_plan_objects/3, xal_plan_obj_worker/2, xal_spawn_plan_workers/4, xal_plan_pool_loop/3, xal_mk_idx_path_jobs/3, xal_collect_plan_raws/4, xal_read_plan_objects_par/3, xal_atomic_write_auth_ts/6, xal_atomic_write_auth/5, xal_sh_me_script/0, xal_pgsafe_defs_script/0, xal_check_ancestors_script/0, xal_cache_secret_script/0, xal_resolve_cache_secret_with_path/0, xal_resolve_cache_secret/0, xal_output_staging/1, xal_rm_empty_stage/1, xal_publish_elf/2, xal_publish_elf_with_stage/3, xal_hex_ch/1, xal_u32_hex8/1, xal_hex_bytes_loop/4, xal_hash16/1, xal_hash8/1, xal_hash16_multi_loop/2, xal_hash16_multi/1, xal_bytes_hex_loop/4, xal_sha256_hex/1, xal_frame_parts_loop/2, xal_sha256_multi_hex/1, xal_hex_nib/1, xal_hex_dec_tail/4, xal_hex_dec_u32/5, xal_hex_decode/3, xal_hex_enc_loop/4, xal_hex_encode/1, xal_parse_int_digits/4, xal_parse_int_slice/3, xal_all_digits_slice/3, xal_is_int_slice/3, xal_parse_u60_digits/4, xal_parse_u60_slice/3, xal_obj_has_local_pfx/1, xal_body_suffix_p/1, xal_body_name_closures/2, xal_is_private_sym/3, xal_is_private_text_sym/2, xal_split_defs_loop/8, xal_split_defs/7, xal_split_cdata_defs_loop/8, xal_split_cdata_defs/3, xal_intern_rels_loop/6, xal_intern_rels/5, xal_pack_rel_pairs_loop/2, xal_pack_rel_pairs/1, xal_tag_off29/2, xal_untag_rel_pairs/2, xal_pack_rel_pairs_a64/1, xal_pack_syms_loop/2, xal_parse_cdata_ref/3, xal_pack_exports_loop/5, xal_has_start_def/1, xal_pack_u64_map_loop/3, xal_pack_u64_map/1, xal_unpack_u64_map_loop/4, xal_unpack_u64_map/1, xal_build_cdata_off_map/2, xal_pack_btbl_field/5, xal_pack_btbl_loop/4, xal_build_obj_full/17, xal_build_obj_arch/15, xal_build_obj/14, xal_encode_xao2/1, xal_btbl_field_end/5, xal_validate_btbl_bin/4, xal_decode_xao2/1, xal_load_xao2_file/2, xal_unpack_syms_v256_loop/4, xal_unpack_syms_v256/1, xal_esc_rep/1, xal_esc_loop/5, xal_esc/1, xal_unesc_loop/5, xal_unesc_slice/3, xal_ser_defs_loop/5, xal_ser_rels_loop/6, xal_read_exp_field_str/2, xal_ser_exports_loop/4, xal_ser_btbl_loop/4, xal_ser_uniq_lines_loop/5, xal_a64_rel_tag/1, xal_ser_a64_rels_loop/5, xal_serialize_xao1/1, xal_is_line_ws/1, xal_skip_ws_l/3, xal_trim_ws_r/3, xal_scan_nonws/3, xal_next_tok/3, xal_parse_def_args/3, xal_parse_rel_args/3, xal_parse_exp_args/3, xal_parse_btbl_args/3, xal_check_btbl_field_bounds/6, xal_check_exports_bounds/4, xal_check_btbl_bounds/4, xal_parse_uniq_args/3, xal_parse_flag_arg/3, xal_check_defs_bounds/5, xal_xao1_finish/2, xal_xao1_sec_len_ok/2, xal_parse_a64_rel_line/7, xal_xao1_line/5, xal_parse_xao1_loop/5, xal_parse_xao1/1, xal_is_lisp_ws/1, xal_is_lisp_delim/1, xal_skip_lisp_str/3, xal_skip_bar_sym/3, xal_bar_name/1, xal_scan_lisp_atom/4, xal_cap_name_mask/1, xal_cap_tok_mask/1, xal_put_nonzero_mask/3, xal_rec_defun/7, xal_finalize_mod_defs_loop/8, xal_mdefs_raw_map/2, xal_flush_mod_refs_loop/3, xal_flush_mod_refs/1, xal_rec_form_def/9, xal_push_decl_tok/2, xal_push_mask_decls_loop/4, xal_decl_start/2, xal_finish_scan_decls/3, xal_scan_in_hdr_p/1, xal_scan_loop/14, xal_skip_shebang/2, xal_scan_sigs/1, xal_pack_top_ord_loop/2, xal_pack_ext_cands_loop/6, xal_pack_pruned_refs_loop/6, xal_pack_imports_loop/3, xal_scan_summary/4, xal_enc_sig_entries/3, xal_save_sig_cache/3, xal_dec_sig_entries/5, xal_load_sig_cache/2, xal_fmt_extern_items/2, xal_format_externs/1, xal_read_manifest_loop/5, xal_dup_def_name/1, xal_dup_scan_forms/4, xal_dup_scan_files/3, xal_dup_parse/1, xal_dup_extract_defs/2, xal_dup_skip_str/3, xal_dup_skip_bar/3, xal_dup_fast_loop/8, xal_dup_defs_for_src/1, xal_dup_worker_loop/1, xal_spawn_dup_workers/3, xal_dup_pool_loop/4, xal_dup_merge_one/4, xal_dup_merge_all/5, xal_dup_scan_srcs_seq/5, xal_manifest_dup_err_with_srcs/3, xal_manifest_dup_err_par/2, xal_manifest_dup_err/1, xal_read_manifest/1, xal_pack_ehdr_arch/2, xal_pack_ehdr/1, xal_pack_phdr_align/6, xal_pack_phdr/5, xal_reg_defs_loop/8, xal_reg_defs/5, xal_idx_list/3, xal_detect_arch_loop/3, xal_detect_arch/1, xal_collect_top_syms/3, xal_p1_text/9, xal_p1_text_start/3, xal_a64_add_veneer/6, xal_a64_scan_obj_rels/10, xal_build_sym_v256_map/2, xal_a64_scan_objs/8, xal_a64_scan_inits/7, xal_collect_a64_veneers/8, xal_map_fx_keys_eq/3, xal_map_fx_eq/2, xal_p1_layout_a64_loop/5, xal_p1_layout_text/3, xal_p1_cdata_loop/5, xal_p1_cdata/5, xal_p1_gmdata_loop/8, xal_p1_gmdata_start/5, xal_read_exp_va_or_sym/5, xal_collect_exps_obj/9, xal_exports_term_bytes/1, xal_collect_exps_all/8, xal_collect_exps_fast/3, xal_read_btbl_va_or_sym/5, xal_obj_barrier_va/5, xal_collect_btbl_bin/7, xal_collect_btbl_exp_fallback/7, xal_collect_btbl_all/8, xal_collect_btbl_fast/5, xal_resolve_obj_syms_loop/8, xal_resolve_obj/4, xal_resolve_all_objs_loop/6, xal_resolve_all_objs/2, xal_has_xclo_sym/1, xal_scan_xclo_defs_loop/7, xal_resolve_lazy_xclo/4, xal_reresolve_missed_objs/5, xal_check_sym_list/4, xal_collect_ext_exp_obj/7, xal_collect_ext_exp_all/5, xal_build_exps_slow_obj/10, xal_build_exps_slow_all/9, xal_build_exps_slow/5, xal_collect_ext_btbl_bin/7, xal_collect_ext_btbl_all/5, xal_build_btbl_slow_bin/8, xal_build_btbl_slow_exp/8, xal_build_btbl_slow_all/9, xal_build_btbl_slow/5, xal_take_n/3, xal_format_missing/1, xal_resolve_target/3, xal_patch_text_loop/11, xal_patch_text_a64_loop/12, xal_patch_cdata_loop/10, xal_exec_patch_job/1, xal_patch_worker_loop/1, xal_patch_pool_loop/4, xal_patch_seq_loop/2, xal_spawn_patch_workers/3, xal_sum_patch_work/2, xal_run_patch_jobs/2, xal_build_patch_jobs/9, xal_emit_texts_patched/7, xal_emit_init_calls/4, xal_emit_init_calls_a64/6, xal_emit_a64_veneers/3, xal_emit_cdatas_patched/4, xal_emit_gmdatas/5, xal_count_rels_loop/3, xal_collect_all_uexp_bin/5, xal_collect_all_uexp/2, xal_opt_strip_u/1, xal_parse_rel_sym/1, xal_check_one_uniq/5, xal_check_obj_uniq_rels/6, xal_verify_uniq_links_loop/2, xal_verify_uniq_links/1, xal_collect_cap_info/4, xal_check_one_cap/6, xal_check_obj_cap_rels/7, xal_verify_cap_links_loop/2, xal_verify_cap_links/1, xal_link_xao_objects_with_thresh_staged/6, xal_link_xao_objects_with_thresh/5, xal_link_xao_objects_staged/5, xal_link_xao_objects/4, xal_link_emit_elf64/1, xal_dispatch_init/3, xal_read_input/1, xal_read_input_notry/1, xal_hash_batch_loop/2, xal_hash_worker_fn/2, xal_bucket_add/3, xal_split_batches_loop/4, xal_make_nil_vec_loop/2, xal_spawn_hash_batches/4, xal_insert_hash_batch/2, xal_recv_hash_batches/3, xal_collect_ordered_fstats/4, xal_hash_seq_fstats_srcs/5, xal_hash_seq_fstats/3, xal_hash_all_sources_with_srcs/2, xal_hash_all_sources/2, xal_read_matching_source/2, xal_read_matching_source_notry/2, xal_scan_matching_source_with/2, xal_scan_matching_source/1, xal_scan_worker_loop/1, xal_scan_pool_loop/3, xal_run_scan_seq_with/3, xal_run_scan_seq/2, xal_spawn_scan_workers/3, xal_run_scan_misses_with/3, xal_run_scan_misses/2, xal_tail_str/2, xal_xao6_entry_name/1, xal_xao6_cmd/1, xal_xao6_missing_err_p/2, xal_compile_one_xao_exec/2, xal_compile_one_xao_nt/7, xal_compile_one_xao/6, xal_exec_iface_job_nt/2, xal_exec_mexp_job_nt/2, xal_exec_compile_job_xao_nt/2, xal_cleanup_atomic_tmps/3, xal_cleanup_job_tmps/2, xal_exec_compile_job_nt/2, xal_exec_compile_job/1, xal_comp_worker_loop/1, xal_comp_pool_loop/3, xal_run_compile_seq/1, xal_spawn_comp_workers/3, xal_run_compile_jobs/2, xal_load_xao2_seq_map/5, xal_load_xao2_seq/4, xal_plan_file_name/0, xal_sig_file_name/0, xal_plan_file_name_for/1, xal_sig_file_name_for/1, xal_compiler_cache_key/2, xal_manifest_key_loop/2, xal_manifest_key/2, xal_pack_str_list/2, xal_save_plan/5, xal_has_nul_p/3, xal_bad_rel_segs_p/4, xal_valid_plan_path_p/2, xal_dec_plan_paths/6, xal_try_load_plan_par/5, xal_try_load_plan/4, xal_prep_sources/7, xal_prep_all_sources/3, xal_merge_summaries/7, xal_merge_all_summaries/4, xal_first_missing_scan/2, xal_skip_exp_field/2, xal_seed_stdlib_sigs/4, xal_merge_top_ord_bin/6, xal_merge_all_sigs_loop/4, xal_merge_all_sigs/4, xal_ext_sig_val/4, xal_collect_externs_bin/7, xal_any_imports_p/1, xal_build_mod_sig_map_loop/5, xal_build_mod_sig_map/4, xal_collect_tbin_set/4, xal_collect_externs_map/7, xal_add_mod_sigs/3, xal_collect_import_externs/6, xal_map_to_alist/3, xal_xif_line_end/3, xal_xif_split_sp/5, xal_xif_unesc_line_loop/5, xal_xif_unesc_line/3, xal_xif_valid_meta_p/1, xal_xif_valid_stub_p/2, xal_xif_parse_sig/1, xal_xif_parse_loop/6, xal_xif_parse/1, xal_xif_path/3, xal_prescan_delim_p/1, xal_prescan_atom_end/3, xal_iface_head_kw_p/1, xal_unit_may_have_iface_loop/5, xal_unit_may_have_iface_p/1, xal_xif_push_tok/2, xal_iface_hdr_loop/8, xal_iface_header_key/2, xal_xif_collect_loop_with/12, xal_xif_collect_loop/11, xal_xif_load_all/4, xal_xif_str_in_list/2, xal_xif_has_sib_idx/2, xal_xif_syms_hit_sib/4, xal_xif_last_slash/4, xal_xif_struct_ctor_name/1, xal_xif_find_ctor2_stub/2, xal_xif_one_field_hit_sib/5, xal_xif_sd_meta_needs_p/4, xal_xif_sd_needs_refine_loop/4, xal_xif_sd_needs_refine_p/3, xal_xif_refine_plan/15, xal_xif_refine_load/3, xal_xif_refine/13, xal_ensure_ifaces/9, xal_xif_meta_name_loop/5, xal_xif_meta_name/1, xal_xif_dup_metas/4, xal_xif_dup_check/5, xal_xif_index_trigs/3, xal_xif_index_sigs/4, xal_xif_index_loop/6, xal_xif_context/3, xal_stdlib_overrides/3, xal_stdlib_overrides_bin/5, xal_xif_seed_gmap/3, xal_xif_self_names/2, xal_xif_add_idxs/3, xal_xif_add_sig/4, xal_xif_add_sig_names/4, xal_xif_trig_idxs/2, xal_xif_scan_cands/7, xal_xif_scan_meta_trigs/6, xal_xif_scan_imports/7, xal_xif_meta_items/3, xal_xif_meta_items_one/2, xal_xif_sig_items/3, xal_xif_pairs/2, xal_xif_cars/2, xal_xif_sort_fx/1, xal_xif_text_syms/1, xal_xif_syms_loop/2, xal_xif_closure_seed/5, xal_xif_closure_idxs/5, xal_xif_closure_add/5, xal_xif_meta_closure/4, xal_xif_ustd_scan/5, xal_xif_ustd_items/2, xal_xif_mods_for/5, xal_xif_meta_text_for/5, xal_xif_text_for/5, xal_xif_drop_self/3, xal_collect_global_decls_h16/3, xal_mac_tolower/1, xal_mac_delim_p/1, xal_mac_skip_cmt/3, xal_mac_skip_str/3, xal_mac_match_at_p/3, xal_mac_bar_unesc/1, xal_mac_defmacro_byte/1, xal_mac_scan_bar/5, xal_may_have_defmacro_loop/4, xal_may_have_defmacro_p/1, xal_any_has_defmacro_loop_with/2, xal_any_has_defmacro_loop/1, xal_package_unit_srcs_loop/4, xal_prelude_macro_names_loop/2, xal_prelude_macro_names/1, xal_unit_needs_mexp_loop/4, xal_unit_needs_mexp_p/2, xal_xme_path/5, xal_xme_collect_loop/13, xal_xme_load_fstats/5, xal_prepare_macro_fstats_with/8, xal_prepare_macro_fstats/7, xal_plan_user_objs/23, xal_plan_all_objs/7, xal_ns_to_ms10/1, xal_fmt_ms10/1, xal_cleanup_stage_info/1, xal_finish_build_staged/8, xal_finish_build/6, xal_reap_stale_tmps_script/0, xal_reap_old_format_script/0, xal_hex_run_p/3, xal_legacy_hex16_before_p/2, xal_may_be_legacy_entry_p/1, xal_scan_reap_needs_loop/3, xal_cache_reap_needs/1, xal_check_cache_entries_script/0, xal_has_bad_ctrl_loop/3, xal_has_bad_ctrl_p/1, xal_abs_path_p/1, xal_has_dot_seg_p/1, xal_lstat_symlink_p/1, xal_dir_p/1, xal_match_at_loop/5, xal_proc_env_find_loop/5, xal_getenv/1, xal_current_dir/0, xal_realpath_f_loop/4, xal_realpath_f/1, xal_logical_cwd/0, xal_walk_abs_symlink_stack/2, xal_check_abs_symlink_hit/1, xal_path_symlink_hit/1, xal_prepare_cache_dir/1, xal_strip_trail_slashes_loop/2, xal_strip_trail_slashes/1, xal_split_segs_loop/5, xal_split_segs/1, xal_abs_parent/1, xal_realpath_m_loop/3, xal_realpath_missing/1, xal_resolve_out_native/1, xal_in_dir_p/2, xal_stat_may_be_ef_p/2, xal_read_proc_env/0, xal_env_get_loop/5, xal_env_get/2, xal_default_key_from_env/1, xal_trim_trail_lf/2, xal_sh_resolve_out_script/0, xal_format_cache_alias/1, xal_output_cache_alias_sh/5, xal_native_same_p/4, xal_native_in_dir_p/5, xal_output_cache_alias/5, xal_output_input_alias_loop/3, xal_output_input_alias_native_loop/5, xal_output_input_alias/2, xal_norm_target/1, xal_preflight_build/2, xal_build_manifest_target/6, xal_build_manifest/5, xal_rt_compile_worker/2, xal_join_rt_actor/1, xal_incr_pipeline/19, xal_run_miss_build/19, xal_ensure_cached_compiler_snap/3, xal_run_miss_with_compiler/20, xal_build_manifest_private/5, xal_emit_rip/5, xal_emit_raw/3, xal_self_test_build_obj2/0, xal_run_self_test_sigs/0, xal_run_self_test_xif/0, xal_run_self_test_xif_closure/0, xal_st_uniq_link_checks/0, xal_st_dollar_u_checks/0, xal_st_cap_roundtrip/1, xal_st_cap_link_checks/0, xal_mktemp_dir/1, xal_rm_temp_dir/1, xal_rc_expected_defs/2, xal_rc_map_same/3, xal_rc_check_text/2, xal_rc_corpus_path/0, xal_st_reader_parity/0, xal_run_self_test/0, xal_parse_cli/2, xalj_hex_nibble/1, xalj_json_esc_char/1, xalj_cont_at_p/5, xalj_utf8_len/3, xalj_json_esc_loop/5, xal_json_esc_loop/4, xal_json_str/1, xal_json_bool/1, xal_print_build_json/1, xal_print_build_text/1, xal_st_name_escape/0, xal_st_hex_ok_p/1, xal_st_cache_checks_1/0, xal_st_cache_dir_checks/1, xal_st_refused_dir_check/1, xal_st_alias_expect_hit/7, xal_st_alias_expect_ok/6, xal_st_cli_alias_reject/8, xal_st_cache_alias_checks/1, xal_st_cache_checks/0, xal_st_a64_xao6_and_parse/0, xal_st_a64_link_and_relocs/0, xal_st_a64_veneer_and_guards/0, xal_st_a64_fwd_veneer_and_guards/0, xal_st_init_freeze_top_order/0, xal_st_check_btbl_elf/6, xal_st_btbl_short_clo_guards/1, xal_st_btbl_and_xao7/0, xal_st_a64_tests/0, xal_run_self_test_all/0, xal_usage_line/0, xal_help_arg_p/1, xa_cli_main/0]).
-export_type([xal_strlist/0, xal_intlist/0, xal_veclist/0, xal_intmap/0, xal_strset/0, xal_vecmap/0, xal_idxintmap/0, xal_idxset/0, xal_idxstrmap/0, xal_idxvecmap/0, xal_uniqstrset/0, xal_uniqintmap/0, xal_uniqvecmap/0, xal_uniqanymap/0, xal_ownermaskmap/0, xal_uniqownermaskmap/0, xal_strpair/0, xal_strintpair/0, xal_intstrpair/0, xal_intpair/0, xal_idxobjpair/0, xal_stranypair/0, xal_strv256/0]).

-type xal_strlist() :: list(string()).

-type xal_intlist() :: list(integer()).

-type xal_veclist() :: list(list()).

-type xal_intmap() :: #{string() => integer()}.

-type xal_strset() :: #{string() => boolean()}.

-type xal_vecmap() :: #{string() => list()}.

-type xal_idxintmap() :: #{integer() => integer()}.

-type xal_idxset() :: #{integer() => boolean()}.

-type xal_idxstrmap() :: #{integer() => string()}.

-type xal_idxvecmap() :: #{integer() => list()}.

-type xal_uniqstrset() :: #{string() => boolean()}.

-type xal_uniqintmap() :: #{string() => integer()}.

-type xal_uniqvecmap() :: #{string() => list()}.

-type xal_uniqanymap() :: #{string() => any()}.

-type xal_ownermaskmap() :: #{string() => {integer(), integer()}}.

-type xal_uniqownermaskmap() :: #{string() => {integer(), integer()}}.

-type xal_strpair() :: {string(), string()}.

-type xal_strintpair() :: {string(), integer()}.

-type xal_intstrpair() :: {integer(), string()}.

-type xal_intpair() :: {integer(), integer()}.

-type xal_idxobjpair() :: {integer(), list()}.

-type xal_stranypair() :: {string(), any()}.

-type xal_strv256() :: list(list(string())).

%% Return the smaller of two fixnum integers.
% -spec xal_min2(integer(), integer()) -> integer().
xal_min2(A, B) ->
    case (A < B) of
        true -> A;
        false -> B
    end.

%% Return the larger of two fixnum integers.
% -spec xal_max2(integer(), integer()) -> integer().
xal_max2(A, B) ->
    case (A > B) of
        true -> A;
        false -> B
    end.

%% Tail-recursive accumulator helper counting elements in a list.
% -spec xal_list_len_acc(list(A), integer()) -> integer().
xal_list_len_acc(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xal_list_len_acc(al_cdr(Xs), al_wrap((Acc + 1)))
    end.

%% Compute list length in O(1) stack space.
% -spec xal_list_len(list(A)) -> integer().
xal_list_len(Xs) ->
    xal_list_len_acc(Xs, 0).

%% Reverse-append a list onto an accumulator in O(n) tail-recursive steps.
% -spec xal_rev_append(list(A), list(A)) -> list(A).
xal_rev_append(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xal_rev_append(al_cdr(Xs), [al_car(Xs) | Acc])
    end.

%% Compute the byte padding needed to round offset n up to a multiple of align.
% -spec xal_align_pad(integer(), integer()) -> integer().
xal_align_pad(N, Align) ->
    Rem = al_mod(N, Align),
    case (Rem =:= 0) of
        true -> 0;
        false -> al_wrap((Align - Rem))
    end.

%% Round a byte offset or size up to the next 4 KiB ELF page boundary.
% -spec xal_page_align_4096(integer()) -> integer().
xal_page_align_4096(N) ->
    (al_wrap((N + 4095)) band -4096).

%% Slice bytes [p0, p1) from a binary string, returning empty string when p0 >= p1.
% -spec xal_slice_opt(string(), integer(), integer()) -> string().
xal_slice_opt(S, P0, P1) ->
    case (P0 >= P1) of
        true -> "";
        false -> al_sub(S, P0, P1)
    end.

%% Repeat a byte chunk cnt times via exponentiation-by-squaring for fast padding generation.
% -spec xal_repeat_chunk(string(), integer(), xal_strlist()) -> string().
xal_repeat_chunk(Chunk, Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> bytes_concat(Acc);
        false ->
            Nacc = case ((Cnt band 1) =:= 1) of
                true -> [Chunk | Acc];
                false -> Acc
            end,
            Nh = (Cnt bsr 1),
            case (Nh =< 0) of
                true -> bytes_concat(Nacc);
                false -> xal_repeat_chunk((Chunk ++ Chunk), Nh, Nacc)
            end
    end.

%% Allocate a zero-filled binary string of n bytes using 8-byte word chunks plus tail bytes.
% -spec xal_zeros(integer()) -> string().
xal_zeros(N) ->
    case (N =< 0) of
        true -> "";
        false ->
            Q = (N bsr 3),
            R = (N band 7),
            Qstr = case (Q > 0) of
                true -> xal_repeat_chunk(bytes_u64(0), Q, nil);
                false -> ""
            end,
            Rstr = case (R > 0) of
                true -> xal_repeat_chunk(bytes_byte(0), R, nil);
                false -> ""
            end,
            case (Q =:= 0) of
                true -> Rstr;
                false -> case (R =:= 0) of
                    true -> Qstr;
                    false -> (Qstr ++ Rstr)
                end
            end
    end.

%% Generate n bytes of x86-64 single-byte NOP (0x90) instructions for .text alignment padding.
% -spec xal_nops(integer()) -> string().
xal_nops(N) ->
    case (N =< 0) of
        true -> "";
        false -> xal_repeat_chunk(bytes_byte(144), N, nil)
    end.

%% Generate n bytes of 4-byte AArch64 NOP (0xD503201F) instructions for .text alignment padding.
% -spec xal_a64_nops(integer()) -> string().
xal_a64_nops(N) ->
    case (N =< 0) of
        true -> "";
        false -> case (not ((N band 3) =:= 0)) of
            true -> error("AArch64 NOP padding must be a multiple of 4");
            false -> xal_repeat_chunk(bytes_u32(3573751839), (N bsr 2), nil)
        end
    end.

%% Tail-recursively convert a list of byte values into a binary string.
% -spec xal_bytes_of_loop(xal_intlist(), xal_strlist()) -> string().
xal_bytes_of_loop(Bs, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xal_bytes_of_loop(al_cdr(Bs), [bytes_byte(al_car(Bs)) | Acc])
    end.

%% Pack a list of unsigned byte integers into a binary string.
% -spec xal_bytes_of(xal_intlist()) -> string().
xal_bytes_of(Bs) ->
    xal_bytes_of_loop(Bs, nil).

%% Sign-extend a 32-bit unsigned integer into a signed fixnum.
% -spec xal_u32_to_i32(integer()) -> integer().
xal_u32_to_i32(U) ->
    case (U >= 2147483648) of
        true -> al_wrap((U - 4294967296));
        false -> U
    end.

%% Bounds-check a binary slice [pos, pos+rlen) against buffer length and the 256 MiB section cap.
% -spec xal_check_range(string(), integer(), integer(), string()) -> any().
xal_check_range(Buf, Pos, Rlen, What) ->
    N = al_len(Buf),
    case ((Pos < 0) orelse
        (Pos > N) orelse
        (Rlen < 0) orelse
        (Rlen > 268435456) orelse
        (Rlen > al_wrap((N - Pos)))) of
        true -> error(("Truncated or malformed binary " ++ What));
        false -> nil
    end.

%% Validate that a decoded XAO7 section length is non-negative and within the 256 MiB cap.
% -spec xal_check_sec_len(integer(), string()) -> integer().
xal_check_sec_len(V, What) ->
    case ((V < 0) orelse (V > 268435456)) of
        true -> error(("Invalid or oversized section length: " ++ What));
        false -> V
    end.

%% Bounds-check and read a little-endian u32 from a binary buffer at pos.
% -spec xal_read_u32_at(string(), integer()) -> integer().
xal_read_u32_at(Buf, Pos) ->
    xal_check_range(Buf, Pos, 4, "u32"),
    bytes_u32_at(Buf, Pos).

%% Bounds-check and read a little-endian u64 from a binary buffer at pos (returns BigInt for values >= 2^60).
% -spec xal_read_u64_at(string(), integer()) -> any().
xal_read_u64_at(Buf, Pos) ->
    xal_check_range(Buf, Pos, 8, "u64"),
    bytes_u64_at(Buf, Pos).

%% Bounds-check and extract a binary slice of length rlen starting at pos.
% -spec xal_read_slice_at(string(), integer(), integer(), string()) -> string().
xal_read_slice_at(Buf, Pos, Rlen, What) ->
    xal_check_range(Buf, Pos, Rlen, What),
    xal_slice_opt(Buf, Pos, al_wrap((Pos + Rlen))).

%% Read a u32-length-prefixed string at pos and return the string plus the next byte offset.
% -spec xal_read_str_at(string(), integer()) -> any().
xal_read_str_at(Buf, Pos) ->
    Slen = xal_read_u32_at(Buf, Pos),
    S0 = al_wrap((Pos + 4)),
    {values, xal_read_slice_at(Buf, S0, Slen, "string"), al_wrap((S0 + Slen))}.

%% 2-level 256-way vector (O(1) lookup, <= 2KB stack for any size!)
%% Split up to remaining elements off the front of a list for 256-way vector chunking.
% -spec xal_split_prefix(list(A), integer(), list(A)) -> any().
xal_split_prefix(Xs, Remaining, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Remaining =< 0)) of
        true -> {values, lists:reverse(Acc), Xs};
        false -> xal_split_prefix(al_cdr(Xs), al_wrap((Remaining - 1)), [al_car(Xs) | Acc])
    end.

%% Partition a flat list into 256-element vector blocks to build a bounded-stack 2-level vector.
% -spec xal_v256_chunks(list(A), list(list(A))) -> list(list(A)).
xal_v256_chunks(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_apply(vec, lists:reverse(Acc));
        false ->
            {values, Blk, Rem} = xal_split_prefix(Xs, 256, nil),
            xal_v256_chunks(Rem, [al_apply(vec, Blk) | Acc])
    end.

%% Convert a list into a 2-level 256-way vector for O(1) indexed relocation lookup.
% -spec xal_list_to_v256(list(A)) -> list(list(A)).
xal_list_to_v256(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_vec([]);
        false -> xal_v256_chunks(Xs, nil)
    end.

%% Bounds-checked O(1) lookup into a 2-level 256-way vector by flat index.
% -spec xal_v256_ref(list(list(A)), integer()) -> A.
xal_v256_ref(V, Idx) ->
    Hi = (Idx bsr 8),
    Lo = (Idx band 255),
    case ((Idx < 0) orelse (Hi >= al_len(V))) of
        true -> error("Relocation symbol index out of bounds");
        false ->
            Blk = al_at(V, Hi),
            case (Lo >= al_len(Blk)) of
                true -> error("Relocation symbol index out of bounds");
                false -> al_at(Blk, Lo)
            end
    end.

%% String comparison & 100% tail-recursive natural bottom-up merge sort
%% Compare bytes from the first nonmatching word or the remaining short suffix.
% -spec xal_str_cmp_byte_loop(string(), string(), integer(), integer()) -> integer().
xal_str_cmp_byte_loop(A, B, I, Lim) ->
    case (I >= Lim) of
        true -> 0;
        false ->
            Ca = al_at(A, I),
            Cb = al_at(B, I),
            case (Ca =:= Cb) of
                true -> xal_str_cmp_byte_loop(A, B, al_wrap((I + 1)), Lim);
                false -> case (Ca < Cb) of
                    true -> -1;
                    false -> 1
                end
            end
    end.

%% Skip equal four-byte chunks of shared prefixes without changing byte order on a mismatch.
% -spec xal_str_cmp_loop(string(), string(), integer(), integer()) -> integer().
xal_str_cmp_loop(A, B, I, Lim) ->
    case ((al_wrap((I + 4)) =< Lim) andalso (bytes_u32_at(A, I) =:= bytes_u32_at(B, I))) of
        true -> xal_str_cmp_loop(A, B, al_wrap((I + 4)), Lim);
        false -> xal_str_cmp_byte_loop(A, B, I, Lim)
    end.

%% Return true if string a is lexicographically less than string b.
% -spec xal_str_lt_(string(), string()) -> boolean().
xal_str_lt_(A, B) ->
    La = al_len(A),
    Lb = al_len(B),
    Lim = case (La < Lb) of
        true -> La;
        false -> Lb
    end,
    C = xal_str_cmp_loop(A, B, 0, Lim),
    case (C =:= 0) of
        true -> (La < Lb);
        false -> (C < 0)
    end.

%% Merge two sorted lists of (string . value) pairs in ascending car order.
% -spec xal_merge_str_car(list({string(), V}), list({string(), V}), list({string(), V})) -> list({string(), V}).
xal_merge_str_car(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xal_rev_append(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xal_rev_append(Acc, A);
            false -> case al_truthy(xal_str_lt_(caar(B), caar(A))) of
                true -> xal_merge_str_car(A, al_cdr(B), [al_car(B) | Acc]);
                false -> xal_merge_str_car(al_cdr(A), B, [al_car(A) | Acc])
            end
        end
    end.

%% Pairwise-merge adjacent sorted runs of (string . value) pairs.
% -spec xal_merge_str_pass(list(list({string(), V})), list(list({string(), V}))) -> list(list({string(), V})).
xal_merge_str_pass(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse([al_car(Runs) | Acc]);
            false -> xal_merge_str_pass(
                al_cdr(al_cdr(Runs)),
                [xal_merge_str_car(al_car(Runs), al_car(al_cdr(Runs)), nil) | Acc]
            )
        end
    end.

%% Extract ascending natural runs from a list of (string . value) pairs for bottom-up merge sort.
% -spec xal_runs_str_car(list({string(), V}), list({string(), V}), list(list({string(), V}))) -> list(list({string(), V})).
xal_runs_str_car(Xs, CurRev, Runs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            lists:reverse(case (CurRev =:= nil orelse CurRev =:= []) of
    true -> Runs;
    false -> [lists:reverse(CurRev) | Runs]
end);
        false ->
            X = al_car(Xs),
            case ((CurRev =:= nil orelse CurRev =:= []) orelse
                (not al_truthy(xal_str_lt_(al_car(X), caar(CurRev))))) of
                true -> xal_runs_str_car(al_cdr(Xs), [X | CurRev], Runs);
                false -> xal_runs_str_car(al_cdr(Xs), [X], [lists:reverse(CurRev) | Runs])
            end
    end.

%% Repeatedly merge sorted (string . value) runs until a single sorted list remains.
% -spec xal_msort_str_runs(list(list({string(), V}))) -> list({string(), V}).
xal_msort_str_runs(Runs) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xal_msort_str_runs(xal_merge_str_pass(Runs, nil))
        end
    end.

%% Tail-recursively sort an association list by ascending string key for deterministic output.
% -spec xal_sort_by_car_str(list({string(), V})) -> list({string(), V}).
xal_sort_by_car_str(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false -> xal_msort_str_runs(xal_runs_str_car(Xs, nil, nil))
    end.

%% Merge two sorted lists of strings in ascending lexicographical order.
% -spec xal_merge_str_list(xal_strlist(), xal_strlist(), xal_strlist()) -> xal_strlist().
xal_merge_str_list(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xal_rev_append(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xal_rev_append(Acc, A);
            false -> case al_truthy(xal_str_lt_(al_car(B), al_car(A))) of
                true -> xal_merge_str_list(A, al_cdr(B), [al_car(B) | Acc]);
                false -> xal_merge_str_list(al_cdr(A), B, [al_car(A) | Acc])
            end
        end
    end.

%% Pairwise-merge adjacent sorted runs of strings.
% -spec xal_merge_str_list_pass(list(xal_strlist()), list(xal_strlist())) -> list(xal_strlist()).
xal_merge_str_list_pass(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse([al_car(Runs) | Acc]);
            false -> xal_merge_str_list_pass(
                al_cdr(al_cdr(Runs)),
                [xal_merge_str_list(al_car(Runs), al_car(al_cdr(Runs)), nil) | Acc]
            )
        end
    end.

%% Extract ascending natural runs from a string list for bottom-up merge sort.
% -spec xal_runs_str_list(xal_strlist(), xal_strlist(), list(xal_strlist())) -> list(xal_strlist()).
xal_runs_str_list(Xs, CurRev, Runs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            lists:reverse(case (CurRev =:= nil orelse CurRev =:= []) of
    true -> Runs;
    false -> [lists:reverse(CurRev) | Runs]
end);
        false ->
            X = al_car(Xs),
            case ((CurRev =:= nil orelse CurRev =:= []) orelse (not al_truthy(xal_str_lt_(X, al_car(CurRev))))) of
                true -> xal_runs_str_list(al_cdr(Xs), [X | CurRev], Runs);
                false -> xal_runs_str_list(al_cdr(Xs), [X], [lists:reverse(CurRev) | Runs])
            end
    end.

%% Repeatedly merge sorted string runs until one sorted list remains.
% -spec xal_msort_str_list_runs(list(xal_strlist())) -> xal_strlist().
xal_msort_str_list_runs(Runs) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xal_msort_str_list_runs(xal_merge_str_list_pass(Runs, nil))
        end
    end.

%% Tail-recursively sort a list of strings lexicographically for canonical cache/table hashing.
% -spec xal_sort_str_list(xal_strlist()) -> xal_strlist().
xal_sort_str_list(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false -> xal_msort_str_list_runs(xal_runs_str_list(Xs, nil, nil))
    end.

%% Merge two sorted lists of (fixnum . value) pairs in ascending car order.
% -spec xal_merge_fx_car(list({integer(), V}), list({integer(), V}), list({integer(), V})) -> list({integer(), V}).
xal_merge_fx_car(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xal_rev_append(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xal_rev_append(Acc, A);
            false -> case (caar(B) < caar(A)) of
                true -> xal_merge_fx_car(A, al_cdr(B), [al_car(B) | Acc]);
                false -> xal_merge_fx_car(al_cdr(A), B, [al_car(A) | Acc])
            end
        end
    end.

%% Pairwise-merge adjacent sorted runs of (fixnum . value) pairs.
% -spec xal_merge_fx_pass(list(list({integer(), V})), list(list({integer(), V}))) -> list(list({integer(), V})).
xal_merge_fx_pass(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse([al_car(Runs) | Acc]);
            false -> xal_merge_fx_pass(
                al_cdr(al_cdr(Runs)),
                [xal_merge_fx_car(al_car(Runs), al_car(al_cdr(Runs)), nil) | Acc]
            )
        end
    end.

%% Extract ascending natural runs from a list of (fixnum . value) pairs.
% -spec xal_runs_fx_car(list({integer(), V}), list({integer(), V}), list(list({integer(), V}))) -> list(list({integer(), V})).
xal_runs_fx_car(Xs, CurRev, Runs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            lists:reverse(case (CurRev =:= nil orelse CurRev =:= []) of
    true -> Runs;
    false -> [lists:reverse(CurRev) | Runs]
end);
        false ->
            X = al_car(Xs),
            case ((CurRev =:= nil orelse CurRev =:= []) orelse (al_car(X) >= caar(CurRev))) of
                true -> xal_runs_fx_car(al_cdr(Xs), [X | CurRev], Runs);
                false -> xal_runs_fx_car(al_cdr(Xs), [X], [lists:reverse(CurRev) | Runs])
            end
    end.

%% Repeatedly merge sorted (fixnum . value) runs until one sorted list remains.
% -spec xal_msort_fx_runs(list(list({integer(), V}))) -> list({integer(), V}).
xal_msort_fx_runs(Runs) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xal_msort_fx_runs(xal_merge_fx_pass(Runs, nil))
        end
    end.

%% Sort relocation or offset pairs in ascending fixnum order for single-pass binary patching.
% -spec xal_sort_by_car_fx(list({integer(), V})) -> list({integer(), V}).
xal_sort_by_car_fx(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false -> xal_msort_fx_runs(xal_runs_fx_car(Xs, nil, nil))
    end.

%% Sort job vectors descending by slot `slot` (for LPT scheduling)
%% Merge two descending-sorted lists of vectors keyed by fixnum element at slot.
% -spec xal_merge_vdesc(xal_veclist(), xal_veclist(), integer(), xal_veclist()) -> xal_veclist().
xal_merge_vdesc(A, B, Slot, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xal_rev_append(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xal_rev_append(Acc, A);
            false -> case (al_at(al_car(B), Slot) > al_at(al_car(A), Slot)) of
                true -> xal_merge_vdesc(A, al_cdr(B), Slot, [al_car(B) | Acc]);
                false -> xal_merge_vdesc(al_cdr(A), B, Slot, [al_car(A) | Acc])
            end
        end
    end.

%% Pairwise-merge adjacent descending-sorted vector runs by slot.
% -spec xal_merge_vdesc_pass(list(xal_veclist()), integer(), list(xal_veclist())) -> list(xal_veclist()).
xal_merge_vdesc_pass(Runs, Slot, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse([al_car(Runs) | Acc]);
            false -> xal_merge_vdesc_pass(
                al_cdr(al_cdr(Runs)),
                Slot,
                [xal_merge_vdesc(al_car(Runs), al_car(al_cdr(Runs)), Slot, nil) | Acc]
            )
        end
    end.

%% Extract descending natural runs of job vectors by slot for Longest-Processing-Time scheduling.
% -spec xal_runs_vdesc(xal_veclist(), integer(), xal_veclist(), list(xal_veclist())) -> list(xal_veclist()).
xal_runs_vdesc(Xs, Slot, CurRev, Runs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            lists:reverse(case (CurRev =:= nil orelse CurRev =:= []) of
    true -> Runs;
    false -> [lists:reverse(CurRev) | Runs]
end);
        false ->
            X = al_car(Xs),
            case ((CurRev =:= nil orelse CurRev =:= []) orelse (al_at(X, Slot) =< al_at(al_car(CurRev), Slot))) of
                true -> xal_runs_vdesc(al_cdr(Xs), Slot, [X | CurRev], Runs);
                false -> xal_runs_vdesc(al_cdr(Xs), Slot, [X], [lists:reverse(CurRev) | Runs])
            end
    end.

%% Repeatedly merge descending vector runs until a single sorted list remains.
% -spec xal_msort_vdesc_runs(list(xal_veclist()), integer()) -> xal_veclist().
xal_msort_vdesc_runs(Runs, Slot) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xal_msort_vdesc_runs(xal_merge_vdesc_pass(Runs, Slot, nil), Slot)
        end
    end.

%% Sort parallel compile job vectors descending by estimated cost (size) for LPT load balancing.
% -spec xal_sort_vdesc(xal_veclist(), integer()) -> xal_veclist().
xal_sort_vdesc(Xs, Slot) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false -> xal_msort_vdesc_runs(xal_runs_vdesc(Xs, Slot, nil, nil), Slot)
    end.

%% Path Helpers
%% Scan backward from index i to find the last occurrence of byte b, or -1 if absent.
% -spec xal_rfind_byte(string(), integer(), integer()) -> integer().
xal_rfind_byte(S, B, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= B) of
            true -> I;
            false -> xal_rfind_byte(S, B, al_wrap((I - 1)))
        end
    end.

%% Return the parent directory portion of a POSIX path.
% -spec xal_path_dirname(string()) -> string().
xal_path_dirname(P) ->
    N = al_len(P),
    Idx = xal_rfind_byte(P, 47, al_wrap((N - 1))),
    case (Idx < 0) of
        true -> ".";
        false -> case (Idx =:= 0) of
            true -> "/";
            false -> al_sub(P, 0, Idx)
        end
    end.

%% Return the final filename component of a POSIX path.
% -spec xal_path_basename(string()) -> string().
xal_path_basename(P) ->
    N = al_len(P),
    Idx = xal_rfind_byte(P, 47, al_wrap((N - 1))),
    case (Idx < 0) of
        true -> P;
        false -> al_sub(P, al_wrap((Idx + 1)), N)
    end.

%% Join two path components with a single slash, omitting empty or '.' prefixes.
% -spec xal_path_join(string(), string()) -> string().
xal_path_join(A, B) ->
    La = al_len(A),
    case ((La =:= 0) orelse (A =:= ".")) of
        true -> B;
        false -> case (al_at(A, al_wrap((La - 1))) =:= 47) of
            true -> (A ++ B);
            false -> (A ++ "/" ++ B)
        end
    end.

%% Strip the trailing '.ext' suffix from a filename when a dot appears after index 0.
% -spec xal_strip_ext(string()) -> string().
xal_strip_ext(Name) ->
    N = al_len(Name),
    Idx = xal_rfind_byte(Name, 46, al_wrap((N - 1))),
    case (Idx > 0) of
        true -> al_sub(Name, 0, Idx);
        false -> Name
    end.

%% Check whether a byte is safe for sanitized cache filenames (alphanumeric, '_', '-', '.').
% -spec xal_is_stem_ok(integer()) -> boolean().
xal_is_stem_ok(C) ->
    (((C >= 48) andalso (C =< 57)) orelse
        ((C >= 65) andalso (C =< 90)) orelse
        ((C >= 97) andalso (C =< 122)) orelse
        (C =:= 95) orelse
        (C =:= 45) orelse
        (C =:= 46)).

%% Collapse runs of unsafe path characters into single underscores to form a safe cache stem.
% -spec xal_safe_stem_loop(string(), integer(), integer(), boolean(), xal_strlist()) -> string().
xal_safe_stem_loop(S, I, N, InBad, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(S, I),
            case al_truthy(xal_is_stem_ok(C)) of
                true -> xal_safe_stem_loop(S, al_wrap((I + 1)), N, nil, [bytes_byte(C) | Acc]);
                false -> case al_truthy(InBad) of
                    true -> xal_safe_stem_loop(S, al_wrap((I + 1)), N, true, Acc);
                    false -> xal_safe_stem_loop(S, al_wrap((I + 1)), N, true, ["_" | Acc])
                end
            end
    end.

%% Sanitize a source filename stem for cache artifact naming, using fallback if empty.
% -spec xal_safe_stem(string(), string()) -> string().
xal_safe_stem(Raw, Fallback) ->
    Res = xal_safe_stem_loop(Raw, 0, al_len(Raw), nil, nil),
    case (al_len(Res) =:= 0) of
        true -> Fallback;
        false -> Res
    end.

%% Create each missing directory prefix along dir using sys-mkdir.
% !caps: !fs-rw
% -spec xal_mkdir_p_loop(string(), integer(), integer()) -> boolean().
xal_mkdir_p_loop(Dir, Pos, N) ->
    case (Pos >= N) of
        true -> sys_mkdir(Dir);
        false ->
            Sl = string_find(Dir, "/", Pos),
            case (Sl < 0) of
                true -> sys_mkdir(Dir);
                false ->
                    case (Sl > 0) of
                        true -> sys_mkdir(al_sub(Dir, 0, Sl));
                        false -> nil
                    end,
                    xal_mkdir_p_loop(Dir, al_wrap((Sl + 1)), N)
            end
    end.

%% Ensure a directory and all its parents exist on disk.
% !caps: !fs
% -spec xal_mkdir_p(string()) -> boolean().
xal_mkdir_p(Dir) ->
    case ((Dir =:= "") orelse (Dir =:= ".") orelse (Dir =:= "/")) of
        true -> true;
        false ->
            St = sys_stat(Dir),
            case (al_truthy(St) andalso al_truthy(al_nth(3, St))) of
                true -> true;
                false -> xal_mkdir_p_loop(Dir, 1, al_len(Dir))
            end
    end.

%% Write bytes to a timestamped temp file beside path and atomically rename into place.
% !caps: (!io !fs)
% -spec xal_atomic_write_ts(string(), string(), integer(), string(), string()) -> boolean().
xal_atomic_write_ts(Data, Path, Mode, Tag, Ts) ->
    Dir = xal_path_dirname(Path),
    Base = xal_path_basename(Path),
    Tmp = xal_path_join(Dir, (".tmp_" ++ Tag ++ "_" ++ Ts ++ "_" ++ Base)),
    xal_mkdir_p(Dir),
    bytes_write_file(Data, Tmp, Mode),
    case al_truthy(sys_rename(Tmp, Path)) of
        true -> true;
        false ->
            sys_unlink(Tmp),
            nil
    end.

%% Atomically write a file using the current nanosecond clock to disambiguate temp names.
% !caps: (!io !fs)
% -spec xal_atomic_write(string(), string(), integer(), string()) -> boolean().
xal_atomic_write(Data, Path, Mode, Tag) ->
    xal_atomic_write_ts(Data, Path, Mode, Tag, al_str(sys_time_ns())).

%% Construct the domain-separated HMAC-SHA256 input binding an artifact's basename and exact bytes.
% -spec xal_mac_msg(string(), string()) -> string().
xal_mac_msg(Path, Data) ->
    Base = xal_path_basename(Path),
    bytes_concat(["alien-xao-cache-v1\n", al_str(al_len(Base)), ":", Base, "\n", Data]).

%% Derive the sidecar HMAC-SHA256 tag path ('<path>.mac') for a cached artifact.
% -spec xal_mac_path(string()) -> string().
xal_mac_path(Path) ->
    (Path ++ ".mac").

%% Read a non-directory file under xa-try, returning nil if missing or unreadable.
% !caps: (!fs-ro !try)
% -spec xal_read_regular(string()) -> any().
xal_read_regular(Path) ->
    St = sys_stat(Path),
    case ((St =:= nil orelse St =:= []) orelse al_truthy(al_nth(3, St))) of
        true -> nil;
        false -> xal_read_input(Path)
    end.

%% Returns the file bytes only if a valid tag for exactly these bytes exists; else nil.
% !caps: (!fs-ro !try)
% -spec xal_read_authentic(string(), string()) -> any().
xal_read_authentic(Key, Path) ->
    Data = xal_read_regular(Path),
    Mac = xal_read_regular(xal_mac_path(Path)),
    case ((not (Data =:= nil orelse Data =:= [])) andalso
        (not (Mac =:= nil orelse Mac =:= [])) andalso
        (al_len(Mac) =:= 32) andalso
        (Mac =:= hmac_sha256(Key, xal_mac_msg(Path, Data)))) of
        true -> Data;
        false -> nil
    end.

%% Verify an artifact's 32-byte HMAC-SHA256 sidecar without !try, returning its bytes or nil on mismatch.
% !caps: !fs-ro
% -spec xal_read_authentic_notry(string(), string()) -> any().
xal_read_authentic_notry(Key, Path) ->
    Data = xal_read_input_notry(Path),
    Mac = xal_read_input_notry(xal_mac_path(Path)),
    case ((not (Data =:= nil orelse Data =:= [])) andalso
        (not (Mac =:= nil orelse Mac =:= [])) andalso
        (al_len(Mac) =:= 32) andalso
        (Mac =:= hmac_sha256(Key, xal_mac_msg(Path, Data)))) of
        true -> Data;
        false -> nil
    end.

%% Return true if a cached file exists and passes HMAC-SHA256 authentication under key.
% !caps: (!fs-ro !try)
% -spec xal_authentic_p(string(), string()) -> boolean().
xal_authentic_p(Key, Path) ->
    (not al_null(xal_read_authentic(Key, Path))).

%% Keep the authenticated object bytes for decoding after the entire plan has passed validation.
% !caps: (!fs-ro !try)
% -spec xal_read_plan_objects(string(), xal_strlist(), xal_strlist()) -> any().
xal_read_plan_objects(Key, Paths, Acc) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> {values, lists:reverse(Acc), true};
        false ->
            Raw = xal_read_authentic(Key, al_car(Paths)),
            case (Raw =:= nil orelse Raw =:= []) of
                true -> {values, nil, nil};
                false -> xal_read_plan_objects(Key, al_cdr(Paths), [Raw | Acc])
            end
    end.

%% Actor worker authenticating plan .xao2 object files in parallel until receiving nil shutdown (catching I/O traps cleanly).
% !caps: (!fs-ro !actors !try)
xal_plan_obj_worker(Parent, Key) ->
    Cont = receive
        nil -> nil;
        Job -> R = al_try(fun() -> xal_read_authentic_notry(Key, al_cdr(Job)) end),
        Raw = case (al_at(R, 0) =:= ok) of
            true -> al_at(R, 1);
            false -> nil
        end,
        (Parent ! al_vec([ok, self(), al_car(Job), Raw])),
        true
    end,
    case al_truthy(Cont) of
        true -> xal_plan_obj_worker(Parent, Key);
        false -> nil
    end.

%% Spawn n actor workers for parallel plan-object HMAC authentication.
% !caps: (!fs-ro !actors !try)
xal_spawn_plan_workers(Parent, Key, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            xal_spawn_plan_workers(
                Parent,
                Key,
                al_wrap((N - 1)),
                [spawn(fun() -> xal_plan_obj_worker(Parent, Key) end) | Acc]
            )
    end.

%% Coordinator loop feeding indexed plan object paths to workers and collecting authenticated byte buffers.
% !caps: !actors
xal_plan_pool_loop(RemJobs, Pending, ResMap) ->
    case (Pending =< 0) of
        true -> ResMap;
        false ->
            Msg = receive
                {al_vec, [ok, Wpid, Idx, Raw]} -> al_vec([Wpid, Idx, Raw])
            end,
            Wpid_1 = al_at(Msg, 0),
            Idx_1 = al_at(Msg, 1),
            Raw_1 = al_at(Msg, 2),
            Nmap = al_put(ResMap, Idx_1, Raw_1),
            case (RemJobs =:= nil orelse RemJobs =:= []) of
                true ->
                    (Wpid_1 ! nil),
                    xal_plan_pool_loop(nil, al_wrap((Pending - 1)), Nmap);
                false ->
                    (Wpid_1 ! al_car(RemJobs)),
                    xal_plan_pool_loop(al_cdr(RemJobs), Pending, Nmap)
            end
    end.

%% Build indexed `(idx . path)` jobs for parallel plan-object authentication.
xal_mk_idx_path_jobs(Paths, Idx, Acc) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> lists:reverse(Acc);
        false -> xal_mk_idx_path_jobs(al_cdr(Paths), al_wrap((Idx + 1)), [[Idx | al_car(Paths)] | Acc])
    end.

%% Reassemble indexed plan-object byte buffers in exact order, returning `(values nil nil)` if any failed auth.
xal_collect_plan_raws(ResMap, I, N, Acc) ->
    case (I >= N) of
        true -> {values, lists:reverse(Acc), true};
        false ->
            Raw = maps:get(I, ResMap, nil),
            case (Raw =:= nil orelse Raw =:= []) of
                true -> {values, nil, nil};
                false -> xal_collect_plan_raws(ResMap, al_wrap((I + 1)), N, [Raw | Acc])
            end
    end.

%% Authenticate all plan .xao2 files in parallel across workers when workers > 1 and >= 16 objects, else sequentially.
% !caps: (!fs-ro !actors !try)
xal_read_plan_objects_par(Key, Paths, Workers) ->
    N = xal_list_len(Paths),
    case ((Workers =< 1) orelse (N < 16)) of
        true -> xal_read_plan_objects(Key, Paths, nil);
        false ->
            Jobs = xal_mk_idx_path_jobs(Paths, 0, nil),
            Nw = xal_min2(Workers, N),
            Pids = xal_spawn_plan_workers(self(), Key, Nw, nil),
            {values, Rem, Pend} = xal_dispatch_init(Pids, Jobs, 0),
            ResMap = xal_plan_pool_loop(Rem, Pend, #{}),
            xal_collect_plan_raws(ResMap, 0, N, nil)
    end.

%% Atomically write a cached artifact and its mode-0600 HMAC-SHA256 sidecar tag.
% !caps: (!io !fs)
% -spec xal_atomic_write_auth_ts(string(), string(), string(), integer(), string(), string()) -> boolean().
xal_atomic_write_auth_ts(Key, Data, Path, Mode, Tag, Ts) ->
    case al_truthy(xal_atomic_write_ts(Data, Path, Mode, Tag, Ts)) of
        true ->
            xal_atomic_write_ts(
                hmac_sha256(Key, xal_mac_msg(Path, Data)),
                xal_mac_path(Path),
                384,
                (Tag ++ "m"),
                Ts
            );
        false -> nil
    end.

%% Atomically write an authenticated cache artifact and sidecar tag using a fresh timestamp.
% !caps: (!io !fs)
% -spec xal_atomic_write_auth(string(), string(), string(), integer(), string()) -> boolean().
xal_atomic_write_auth(Key, Data, Path, Mode, Tag) ->
    xal_atomic_write_auth_ts(Key, Data, Path, Mode, Tag, al_str(sys_time_ns())).

%% Return a POSIX shell snippet setting $me to effective UID via /proc/self/status with /usr/bin/id fallback.
% -spec xal_sh_me_script() -> string().
xal_sh_me_script() ->
    "me=; if [ -r /proc/self/status ]; then while IFS= read -r _sl; do case $_sl in Uid:*) set -- $_sl; me=$3; break;; esac; done < /proc/self/status; fi; [ -n \"$me\" ] || me=$(/usr/bin/id -u); ".

%% Return the POSIX shell definitions of pgdecide() and pgsafe() (single source of truth audited by xat-pg-fixtures-script).
% -spec xal_pgsafe_defs_script() -> string().
xal_pgsafe_defs_script() ->
    ("pgdecide() { dg=$1; dgn=$2; dn=$3; dme=$4; dgr=$5; dpw=$6; gc() { case $1 in 0) return 0;; [1-9]*) case $1 in *[!0-9]*) return 1;; esac; [ ${#1} -le 10 ] && [ \"$1\" -le 4294967295 ];; *) return 1;; esac; }; gc \"$dg\" || return 1; [ -n \"$dgr\" ] && [ -n \"$dpw\" ] || return 1; nl=$(printf '\\n_'); nl=${nl%_}; cnt=0; own=0; bad=0; set -f; IFS=$nl; for l in $dgr; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*) ;; *) continue;; esac; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then cnt=$((cnt+1)); [ \"${l%%:*}\" = \"$dgn\" ] || bad=1; mem=${r#*:}; case $mem in ''|\"$dn\") ;; *) bad=1;; esac; fi; done; for l in $dpw; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*:*) ;; *) continue;; esac; pu=${r%%:*}; r=${r#*:}; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then if [ \"$pu\" = \"$dme\" ]; then own=1; else bad=1; fi; fi; done; unset IFS; set +f; [ \"$cnt\" -eq 1 ] && [ \"$own\" -eq 1 ] && [ \"$bad\" -eq 0 ]; }; " ++ "pgsafe() { g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; [ -n \"$g\" ] && [ -n \"$gn\" ] && [ -n \"$n\" ] || return 1; [ \"$(/usr/bin/stat -c %g -- \"$1\")\" = \"$g\" ] || return 1; [ $((0$2 & 002)) -eq 0 ] || return 1; [ -x /usr/bin/getent ] && [ -r /etc/group ] && [ -r /etc/passwd ] || return 1; gg=$(/usr/bin/getent group) || return 1; pp=$(/usr/bin/getent passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$gg\" \"$pp\" || return 1; eg=$(/usr/bin/cat /etc/group) || return 1; ep=$(/usr/bin/cat /etc/passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$eg\" \"$ep\"; }; " ++ "").

%% Return the POSIX shell guard validating ancestor ownership and non-world/group-writable permissions (with UPG check) using one batched stat call.
xal_check_ancestors_script() ->
    (xal_pgsafe_defs_script() ++ "set --; parent=$directory; while :; do " ++ "if [ -e \"$parent\" ]; then set -- \"$@\" \"$parent\"; fi; " ++ "[ \"$parent\" != / ] || break; parent=${parent%/*}; parent=${parent:-/}; done; " ++ "if [ $# -gt 0 ]; then _st=$(/usr/bin/stat -c '%u %a' -- \"$@\"); _nl=$(printf '\\n_'); _nl=${_nl%_}; " ++ "for _p do _ln=${_st%%\"$_nl\"*}; _st=${_st#*\"$_nl\"}; owner=${_ln%% *}; mode=${_ln#* }; " ++ "[ \"$owner\" = \"$me\" ] || [ \"$owner\" = 0 ]; " ++ "[ $((0$mode & 022)) -eq 0 ] || [ $((0$mode & 01000)) -ne 0 ] || pgsafe \"$_p\" \"$mode\"; done; fi; ").

%% Return the shell script that verifies/generates the per-user 0600 XAO HMAC key outside the cache directory.
% -spec xal_cache_secret_script() -> string().
xal_cache_secret_script() ->
    ("set -eu; PATH=/usr/bin:/bin; umask 077; " ++ xal_sh_me_script() ++ "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; kd=${kf%/*}; kd=${kd:-/}; " ++ "else kd=${XDG_CONFIG_HOME:-${HOME:?HOME not set}/.config}/alien; kf=$kd/xao-cache.key; fi; " ++ "case $kf in /*) ;; *) exit 1;; esac; while [ \"${kd%/}\" != \"$kd\" ] && [ \"$kd\" != / ]; do kd=${kd%/}; done; [ ! -L \"$kd\" ]; directory=$(/usr/bin/realpath -m -- \"$kd\"); " ++ xal_check_ancestors_script() ++ "if [ -z \"${ALIEN_XAO_KEY_FILE:-}\" ] && [ ! -d \"$directory\" ]; then /usr/bin/mkdir -p -- \"$directory\"; fi; kd=$directory; kf=$kd/${kf##*/}; " ++ "[ -d \"$kd\" ] && [ ! -L \"$kd\" ]; " ++ "if [ ! -e \"$kf\" ] && [ ! -L \"$kf\" ]; then t=$(/usr/bin/mktemp -- \"$kd/.key.XXXXXX\"); " ++ "head -c 32 /dev/urandom | od -An -v -tx1 | tr -d ' \\n' > \"$t\"; { mv -n -- \"$t\" \"$kf\" || true; }; rm -f -- \"$t\"; fi; " ++ "[ -f \"$kf\" ] && [ ! -L \"$kf\" ]; " ++ "_ks=$(/usr/bin/stat -c '%u %a %h' -- \"$kd\" \"$kf\"); _nl=$(printf '\\n_'); _nl=${_nl%_}; " ++ "_l1=${_ks%%\"$_nl\"*}; _l2=${_ks#*\"$_nl\"}; " ++ "set -- $_l1; [ \"$1\" = \"$me\" ]; [ $((0$2 & 022)) -eq 0 ]; " ++ "set -- $_l2; [ \"$1\" = \"$me\" ]; [ $((0$2 & 077)) -eq 0 ]; [ \"$3\" = 1 ]; " ++ "k=$(/usr/bin/cat -- \"$kf\"); [ ${#k} -ge 32 ]; printf '%s\\0%s' \"$kf\" \"$k\"").

%% Returns (values secret-or-nil key-path-or-nil err-or-nil)
%% Establish or load the private per-user HMAC cache key and return both the secret and its file path.
% !caps: !exec
xal_resolve_cache_secret_with_path() ->
    Res = sys_exec(["/bin/sh", "-c", xal_cache_secret_script()], ""),
    Out = al_car(al_cdr(Res)),
    Nul = case (al_car(Res) =:= 0) of
        true -> bytes_find_byte(Out, 0, 0);
        false -> -1
    end,
    case ((al_car(Res) =:= 0) andalso
        (Nul > 0) andalso
        (al_wrap((al_len(Out) - al_wrap((Nul + 1)))) >= 32)) of
        true -> {values, al_sub(Out, al_wrap((Nul + 1)), al_len(Out)), al_sub(Out, 0, Nul), nil};
        false -> {values, nil, nil, ("Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory): " ++ xal_tail_str(al_nth(2, Res), 300))}
    end.

%% Returns (values secret-or-nil err-or-nil)
%% Establish or load the private per-user HMAC cache key, discarding its file path.
% !caps: !exec
xal_resolve_cache_secret() ->
    {values, Secret, _Kp, Err} = xal_resolve_cache_secret_with_path(),
    {values, Secret, Err}.

%% Verify output ancestor permissions and create a private 0700 staging directory beside the final ELF path.
% !caps: (!fs !exec)
% -spec xal_output_staging(string()) -> any().
xal_output_staging(Path) ->
    Dir = xal_path_dirname(Path),
    Check = ("set -eu; umask 077; directory=$(/usr/bin/realpath -m -- \"$1\"); " ++ xal_sh_me_script() ++ xal_check_ancestors_script() ++ "[ -d \"$directory\" ] || /usr/bin/mkdir -p -- \"$directory\"; " ++ "exec /usr/bin/mktemp -d -- \"$directory/.alien-xao.XXXXXXXX\""),
    Res = sys_exec(["/bin/sh", "-c", Check, "_", Dir], ""),
    Out = al_car(al_cdr(Res)),
    case ((not (al_car(Res) =:= 0)) orelse (al_len(Out) < 2)) of
        true -> {values, nil, "Cannot stage XAO output under an untrusted or inaccessible directory"};
        false -> {values, al_sub(Out, 0, al_wrap((al_len(Out) - 1))), nil}
    end.

%% Remove an empty staging directory via /bin/rmdir (falling back to /bin/rm -rf if files remain).
% !caps: !exec
xal_rm_empty_stage(Dir) ->
    case (al_truthy(Dir) andalso (al_len(Dir) > 0)) of
        true ->
            R = sys_exec(["/bin/rmdir", "--", Dir], ""),
            case (al_car(R) =:= 0) of
                true -> nil;
                false -> xal_rm_temp_dir(Dir)
            end;
        false -> nil
    end.

%% Write the linked ELF64 executable (mode 0755) into a trusted staging dir and atomically rename it into place.
% !caps: (!fs !exec !try)
% -spec xal_publish_elf(string(), string()) -> boolean().
xal_publish_elf(Data, Path) ->
    {values, Staging, Err} = xal_output_staging(Path),
    case al_truthy(Err) of
        true -> nil;
        false ->
            File = xal_path_join(Staging, "elf"),
            Destination = xal_path_join(xal_path_dirname(Staging), xal_path_basename(Path)),
            Written = al_try(fun() -> bytes_write_file(Data, File, 493) end),
            Published = case (al_at(Written, 0) =:= ok) of true -> sys_rename(File, Destination); false -> nil end,
            xal_rm_empty_stage(Staging),
            Published
    end.

%% Publish a linked ELF64 binary using preflight-verified private dir (zero forks) or pre-created staging dir.
% !caps: (!fs !exec !try)
xal_publish_elf_with_stage(Data, Path, StageInfo) ->
    case (StageInfo =:= nil orelse StageInfo =:= []) of
        true -> xal_publish_elf(Data, Path);
        false -> case (al_at(StageInfo, 0) =:= priv) of
            true -> Odir = al_at(StageInfo, 1),
            Ts = al_at(StageInfo, 2),
            Base = xal_path_basename(Path),
            Dest = xal_path_join(Odir, Base),
            Tmp = xal_path_join(Odir, (".tmp_elf_" ++ Ts ++ "_" ++ al_sub(xal_hash16(Base), 0, 8))),
            Written = al_try(fun() -> bytes_write_file(Data, Tmp, 493) end),
            case ((al_at(Written, 0) =:= ok) andalso al_truthy(sys_rename(Tmp, Dest))) of
                true -> true;
                false ->
                    sys_unlink(Tmp),
                    nil
            end;
            false -> Staging = al_at(StageInfo, 1),
            File = xal_path_join(Staging, "elf"),
            Destination = xal_path_join(xal_path_dirname(Staging), xal_path_basename(Path)),
            Written_1 = al_try(fun() -> bytes_write_file(Data, File, 493) end),
            Published = case (al_at(Written_1, 0) =:= ok) of true -> sys_rename(File, Destination); false -> nil end,
            xal_rm_empty_stage(Staging),
            Published
        end
    end.

%% Map a 4-bit nibble (0..15) to its lowercase hexadecimal digit string.
% -spec xal_hex_ch(integer()) -> string().
xal_hex_ch(N) ->
    case N of
        0 -> "0";
        1 -> "1";
        2 -> "2";
        3 -> "3";
        4 -> "4";
        5 -> "5";
        6 -> "6";
        7 -> "7";
        8 -> "8";
        9 -> "9";
        10 -> "a";
        11 -> "b";
        12 -> "c";
        13 -> "d";
        14 -> "e";
        _ -> "f"
    end.

%% Format a 32-bit unsigned integer as an 8-character lowercase hexadecimal string.
% -spec xal_u32_hex8(integer()) -> string().
xal_u32_hex8(U) ->
    bytes_concat(
        [
            xal_hex_ch(((U bsr 28) band 15)),
            xal_hex_ch(((U bsr 24) band 15)),
            xal_hex_ch(((U bsr 20) band 15)),
            xal_hex_ch(((U bsr 16) band 15)),
            xal_hex_ch(((U bsr 12) band 15)),
            xal_hex_ch(((U bsr 8) band 15)),
            xal_hex_ch(((U bsr 4) band 15)),
            xal_hex_ch((U band 15))
        ]
    ).

%% Tail-recursively hex-encode a raw byte string into lowercase ASCII hex.
% -spec xal_hex_bytes_loop(string(), integer(), integer(), xal_strlist()) -> string().
xal_hex_bytes_loop(D, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            B = al_at(D, I),
            xal_hex_bytes_loop(
                D,
                al_wrap((I + 1)),
                N,
                [xal_hex_ch((B band 15)) | [xal_hex_ch(((B bsr 4) band 15)) | Acc]]
            )
    end.

%% Compute the full 64-character lowercase SHA-256 hex digest of a byte string.
% -spec xal_hash16(string()) -> string().
xal_hash16(S) ->
    xal_hex_bytes_loop(sha256(S), 0, 32, nil).

%% Return the 8-hex-char prefix of a string's SHA-256 digest for compact artifact naming.
% -spec xal_hash8(string()) -> string().
xal_hash8(S) ->
    al_sub(xal_hash16(S), 0, 8).

%% SHA-256 over an unambiguous (u64 length-prefixed) encoding of the parts.
% -spec xal_hash16_multi_loop(xal_strlist(), xal_strlist()) -> string().
xal_hash16_multi_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xal_hash16(bytes_concat(lists:reverse(Acc)));
        false -> xal_hash16_multi_loop(al_cdr(Xs), [al_car(Xs) | [bytes_u64(al_len(al_car(Xs))) | Acc]])
    end.

%% Compute a length-prefixed SHA-256 content identity over a list of byte strings.
% -spec xal_hash16_multi(xal_strlist()) -> string().
xal_hash16_multi(Xs) ->
    xal_hash16_multi_loop(Xs, nil).

%% Tail-recursively encode arbitrary raw digest bytes into lowercase hex characters.
% -spec xal_bytes_hex_loop(string(), integer(), integer(), xal_strlist()) -> string().
xal_bytes_hex_loop(B, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            V = al_at(B, I),
            xal_bytes_hex_loop(
                B,
                al_wrap((I + 1)),
                N,
                [xal_hex_ch((V band 15)) | [xal_hex_ch(((V bsr 4) band 15)) | Acc]]
            )
    end.

%% Hash a string with SHA-256 and return its lowercase hex digest.
% -spec xal_sha256_hex(string()) -> string().
xal_sha256_hex(S) ->
    D = sha256(S),
    xal_bytes_hex_loop(D, 0, al_len(D), nil).

%% Encode a list of strings with '<len>:<bytes>\n' framing for unambiguous multi-part hashing.
% -spec xal_frame_parts_loop(xal_strlist(), xal_strlist()) -> string().
xal_frame_parts_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            X = al_car(Xs),
            xal_frame_parts_loop(al_cdr(Xs), ["\n" | [X | [":" | [al_str(al_len(X)) | Acc]]]])
    end.

%% Compute an unambiguous SHA-256 hex digest over framed multi-part inputs.
% -spec xal_sha256_multi_hex(xal_strlist()) -> string().
xal_sha256_multi_hex(Xs) ->
    xal_sha256_hex(xal_frame_parts_loop(Xs, nil)).

%% Decode one ASCII hex digit byte to 0..15, or -1 if invalid.
% -spec xal_hex_nib(integer()) -> integer().
xal_hex_nib(C) ->
    case ((C >= 48) andalso (C =< 57)) of
        true -> al_wrap((C - 48));
        false -> case ((C >= 97) andalso (C =< 102)) of
            true -> al_wrap((C - 87));
            false -> case ((C >= 65) andalso (C =< 70)) of
                true -> al_wrap((C - 55));
                false -> -1
            end
        end
    end.

%% Decode the remaining (<8 hex chars) byte pairs at the end of a hex-encoded XAO1 section.
% -spec xal_hex_dec_tail(string(), integer(), integer(), xal_strlist()) -> any().
xal_hex_dec_tail(S, I, End, Acc) ->
    case (I >= End) of
        true -> {values, bytes_concat(lists:reverse(Acc)), nil};
        false ->
            Hi = xal_hex_nib(al_at(S, I)),
            Lo = xal_hex_nib(al_at(S, al_wrap((I + 1)))),
            case ((Hi < 0) orelse (Lo < 0)) of
                true -> {values, nil, "Invalid hex digit"};
                false -> xal_hex_dec_tail(S, al_wrap((I + 2)), End, [bytes_byte((al_wrap((Hi bsl 4)) bor Lo)) | Acc])
            end
    end.

%% Fast-path decode 8 hex digits (4 bytes) per iteration into little-endian u32 chunks.
% -spec xal_hex_dec_u32(string(), integer(), integer(), integer(), xal_strlist()) -> any().
xal_hex_dec_u32(S, I, Lim, End, Acc) ->
    case (I > Lim) of
        true -> xal_hex_dec_tail(S, I, End, Acc);
        false ->
            N0 = xal_hex_nib(al_at(S, I)),
            N1 = xal_hex_nib(al_at(S, al_wrap((I + 1)))),
            N2 = xal_hex_nib(al_at(S, al_wrap((I + 2)))),
            N3 = xal_hex_nib(al_at(S, al_wrap((I + 3)))),
            N4 = xal_hex_nib(al_at(S, al_wrap((I + 4)))),
            N5 = xal_hex_nib(al_at(S, al_wrap((I + 5)))),
            N6 = xal_hex_nib(al_at(S, al_wrap((I + 6)))),
            N7 = xal_hex_nib(al_at(S, al_wrap((I + 7)))),
            case ((((N0 bor N1) bor (N2 bor N3)) bor ((N4 bor N5) bor (N6 bor N7))) < 0) of
                true -> {values, nil, "Invalid hex digit"};
                false ->
                    B0 = (al_wrap((N0 bsl 4)) bor N1),
                    B1 = (al_wrap((N2 bsl 4)) bor N3),
                    B2 = (al_wrap((N4 bsl 4)) bor N5),
                    B3 = (al_wrap((N6 bsl 4)) bor N7),
                    W = (B0 bor (al_wrap((B1 bsl 8)) bor (al_wrap((B2 bsl 16)) bor al_wrap((B3 bsl 24))))),
                    xal_hex_dec_u32(S, al_wrap((I + 8)), Lim, End, [bytes_u32(W) | Acc])
            end
    end.

%% Decode an even-length hex slice [start, end) into raw section bytes.
% -spec xal_hex_decode(string(), integer(), integer()) -> any().
xal_hex_decode(S, Start, End) ->
    Len = al_wrap((End - Start)),
    case (Len =:= 0) of
        true -> {values, "", nil};
        false -> case (not ((Len band 1) =:= 0)) of
            true -> {values, nil, "Odd-length hex string"};
            false -> xal_hex_dec_u32(S, Start, al_wrap((End - 8)), End, nil)
        end
    end.

%% Tail-recursively encode raw section bytes into lowercase hexadecimal.
% -spec xal_hex_enc_loop(string(), integer(), integer(), xal_strlist()) -> string().
xal_hex_enc_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            B = al_at(S, I),
            xal_hex_enc_loop(S, al_wrap((I + 1)), N, [xal_hex_ch((B band 15)) | [xal_hex_ch((B bsr 4)) | Acc]])
    end.

%% Encode a binary string into lowercase hexadecimal for XAO1 ASCII serialization.
% -spec xal_hex_encode(string()) -> string().
xal_hex_encode(S) ->
    xal_hex_enc_loop(S, 0, al_len(S), nil).

%% Parse unsigned decimal digits within a slice, guarding against fixnum overflow.
% -spec xal_parse_int_digits(string(), integer(), integer(), integer()) -> any().
xal_parse_int_digits(S, I, End, Acc) ->
    case (I >= End) of
        true -> {values, Acc, true};
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true ->
                    case (Acc > 100000000000000) of
                        true -> {values, 0, nil};
                        false -> xal_parse_int_digits(S, al_wrap((I + 1)), End, al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))))
                    end;
                false -> {values, 0, nil}
            end
    end.

%% Parse an optional-sign decimal integer directly from a string slice without allocating substrings.
% -spec xal_parse_int_slice(string(), integer(), integer()) -> any().
xal_parse_int_slice(S, Start, End) ->
    case (Start >= End) of
        true -> {values, 0, nil};
        false -> case (al_at(S, Start) =:= 45) of
            true -> case (al_wrap((Start + 1)) =:= End) of
                true -> {values, 0, nil};
                false ->
                    {values, V, Ok} = xal_parse_int_digits(S, al_wrap((Start + 1)), End, 0),
                    case al_truthy(Ok) of
                        true -> {values, al_wrap((0 - V)), true};
                        false -> {values, 0, nil}
                    end
            end;
            false -> xal_parse_int_digits(S, Start, End, 0)
        end
    end.

%% Check that every byte in [i, end) is an ASCII decimal digit.
% -spec xal_all_digits_slice(string(), integer(), integer()) -> boolean().
xal_all_digits_slice(S, I, End) ->
    case (I >= End) of
        true -> true;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xal_all_digits_slice(S, al_wrap((I + 1)), End);
                false -> nil
            end
    end.

%% Test whether slice [start, end) syntactically represents an optional-sign decimal integer.
% -spec xal_is_int_slice(string(), integer(), integer()) -> boolean().
xal_is_int_slice(S, Start, End) ->
    case (Start >= End) of
        true -> nil;
        false -> case (al_at(S, Start) =:= 45) of
            true -> case (al_wrap((Start + 1)) < End) of
                true ->
                    xal_all_digits_slice(S, al_wrap((Start + 1)), End);
                false -> nil
            end;
            false -> xal_all_digits_slice(S, Start, End)
        end
    end.

%% Parse unsigned decimal digits up to the signed 61-bit fixnum maximum for capability/uniqueness masks.
% -spec xal_parse_u60_digits(string(), integer(), integer(), integer()) -> any().
xal_parse_u60_digits(S, I, End, Acc) ->
    case (I >= End) of
        true -> {values, Acc, true};
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true ->
                    D = al_wrap((C - 48)),
                    case ((Acc > 115292150460684697) orelse ((Acc =:= 115292150460684697) andalso (D > 5))) of
                        true -> {values, 0, nil};
                        false -> xal_parse_u60_digits(S, al_wrap((I + 1)), End, al_wrap((al_wrap((Acc * 10)) + D)))
                    end;
                false -> {values, 0, nil}
            end
    end.

%% Parse a non-negative 60-bit mask integer directly from a string slice.
% -spec xal_parse_u60_slice(string(), integer(), integer()) -> any().
xal_parse_u60_slice(S, Start, End) ->
    case (Start >= End) of
        true -> {values, 0, nil};
        false -> xal_parse_u60_digits(S, Start, End, 0)
    end.

%% Detect whether obj-id uses the per-unit local symbol prefix ('o..._') separating private symbols from globals.
% -spec xal_obj_has_local_pfx(string()) -> boolean().
xal_obj_has_local_pfx(ObjId) ->
    N = al_len(ObjId),
    ((N >= 3) andalso
        (not (ObjId =:= "_runtime")) andalso
        (al_at(ObjId, 0) =:= 111) andalso
        (al_at(ObjId, al_wrap((N - 1))) =:= 95)).

%% Check whether a symbol name ends with '_body' (used to identify internal tail-entry labels).
% -spec xal_body_suffix_p(string()) -> boolean().
xal_body_suffix_p(Sym) ->
    N = al_len(Sym),
    case (N >= 5) of true -> string_eq_at(Sym, al_wrap((N - 5)), "_body"); false -> nil end.

%% Every compiler-emitted public function has a corresponding closure.
%% Older XAO1 compilers also emitted tail entries under xfn:*_body.
% -spec xal_body_name_closures(list(xal_strintpair()), xal_strset()) -> xal_strset().
xal_body_name_closures(Defs, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            Sym = al_car(al_car(Defs)),
            xal_body_name_closures(
                al_cdr(Defs),
                case (al_truthy(string_eq_at(Sym, 0, "xclo:")) andalso al_truthy(xal_body_suffix_p(Sym))) of
                    true -> al_put(Acc, Sym, true);
                    false -> Acc
                end
            )
    end.

%% Test whether a symbol belongs exclusively to this object unit via its obj-id prefix.
% -spec xal_is_private_sym(string(), string(), boolean()) -> boolean().
xal_is_private_sym(Sym, ObjId, HasPfx) ->
    case al_truthy(HasPfx) of true -> string_eq_at(Sym, 0, ObjId); false -> nil end.

%% Identify unit-private .text labels (xbody:* and unexported xfn:*_body tail entries).
% -spec xal_is_private_text_sym(string(), xal_strset()) -> boolean().
xal_is_private_text_sym(Sym, BodyClosures) ->
    case string_eq_at(Sym, 0, "xbody:") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(string_eq_at(Sym, 0, "xfn:")) of
                true ->
                    case al_truthy(xal_body_suffix_p(Sym)) of
                        true ->
                            (not maps:is_key(("xclo:" ++ xal_slice_opt(Sym, 4, al_len(Sym))), BodyClosures));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Split defs into (global-defs-bin, updated-loc-map) where loc-map[sym] = 0x80000000 | (sec<<29) | off
% -spec xal_split_defs_loop(list(xal_strintpair()), string(), boolean(), integer(), integer(), xal_intmap(), any(), xal_strlist()) -> list().
xal_split_defs_loop(Defs, ObjId, HasPfx, Sec, SecLen, LocMap, BodyClosures, Gacc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true ->
            al_vec([
                case (Gacc =:= nil orelse Gacc =:= []) of
                    true -> "";
                    false -> bytes_concat(lists:reverse(Gacc))
                end,
                LocMap
            ]);
        false ->
            D = al_car(Defs),
            Sym = al_car(D),
            Off = al_cdr(D),
            case ((Off < 0) orelse
                (Off > SecLen) orelse
                (Off >= 536870912) orelse
                (((Sec =:= 1) orelse (Sec =:= 2)) andalso (SecLen =:= 0))) of
                true -> error(("Object " ++ ObjId ++ ": def " ++ Sym ++ " offset " ++ al_str(Off) ++ " out of range"));
                false -> case (al_truthy(xal_is_private_sym(Sym, ObjId, HasPfx)) orelse
                    ((Sec =:= 0) andalso al_truthy(xal_is_private_text_sym(Sym, BodyClosures)))) of
                    true -> Code = (2147483648 bor (al_wrap((Sec bsl 29)) bor Off)),
                    xal_split_defs_loop(
                        al_cdr(Defs),
                        ObjId,
                        HasPfx,
                        Sec,
                        SecLen,
                        al_put(LocMap, Sym, Code),
                        BodyClosures,
                        Gacc
                    );
                    false -> xal_split_defs_loop(
                        al_cdr(Defs),
                        ObjId,
                        HasPfx,
                        Sec,
                        SecLen,
                        LocMap,
                        BodyClosures,
                        [Sym | [bytes_u32(al_len(Sym)) | [bytes_u32(Off) | Gacc]]]
                    )
                end
            end
    end.

%% Partition section definitions into packed global defs binary and a local target-code map.
% -spec xal_split_defs(list(xal_strintpair()), string(), boolean(), integer(), integer(), xal_intmap(), any()) -> any().
xal_split_defs(Defs, ObjId, HasPfx, Sec, SecLen, LocMap, BodyClosures) ->
    R = xal_split_defs_loop(Defs, ObjId, HasPfx, Sec, SecLen, LocMap, BodyClosures, nil),
    {values, al_at(R, 0), al_at(R, 1)}.

%% Split cdata defs into (other-global-defs-bin, xclo-defs-bin, updated-loc-map, local-xclo-map)
% -spec xal_split_cdata_defs_loop(list(xal_strintpair()), string(), boolean(), integer(), xal_intmap(), xal_intmap(), xal_strlist(), xal_strlist()) -> list().
xal_split_cdata_defs_loop(Defs, ObjId, HasPfx, Clen, LocMap, XcloMap, Gacc, Xacc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true ->
            al_vec([
                case (Gacc =:= nil orelse Gacc =:= []) of
                    true -> "";
                    false -> bytes_concat(lists:reverse(Gacc))
                end,
                case (Xacc =:= nil orelse Xacc =:= []) of
                    true -> "";
                    false -> bytes_concat(lists:reverse(Xacc))
                end,
                LocMap,
                XcloMap
            ]);
        false ->
            D = al_car(Defs),
            Sym = al_car(D),
            Off = al_cdr(D),
            case ((Off < 0) orelse (Off > Clen) orelse (Off >= 536870912) orelse (Clen =:= 0)) of
                true -> error(("Object " ++ ObjId ++ ": CDATA_DEF " ++ Sym ++ " offset " ++ al_str(Off) ++ " out of range"));
                false -> case al_truthy(xal_is_private_sym(Sym, ObjId, HasPfx)) of
                    true -> Code = (2147483648 bor (1610612736 bor Off)),
                    xal_split_cdata_defs_loop(
                        al_cdr(Defs),
                        ObjId,
                        HasPfx,
                        Clen,
                        al_put(LocMap, Sym, Code),
                        XcloMap,
                        Gacc,
                        Xacc
                    );
                    false -> case ((al_len(Sym) >= 5) andalso al_truthy(string_eq_at(Sym, 0, "xclo:"))) of
                        true -> xal_split_cdata_defs_loop(
                            al_cdr(Defs),
                            ObjId,
                            HasPfx,
                            Clen,
                            LocMap,
                            al_put(XcloMap, Sym, Off),
                            Gacc,
                            [Sym | [bytes_u32(al_len(Sym)) | [bytes_u32(Off) | Xacc]]]
                        );
                        false -> xal_split_cdata_defs_loop(
                            al_cdr(Defs),
                            ObjId,
                            HasPfx,
                            Clen,
                            LocMap,
                            XcloMap,
                            [Sym | [bytes_u32(al_len(Sym)) | [bytes_u32(Off) | Gacc]]],
                            Xacc
                        )
                    end
                end
            end
    end.

%% Partition .cdata defs into global defs, deferred xclo:* closure defs, and unit-local offset maps.
% -spec xal_split_cdata_defs(list(xal_strintpair()), list(), xal_intmap()) -> any().
xal_split_cdata_defs(Defs, Meta, LocMap) ->
    R = xal_split_cdata_defs_loop(
        Defs,
        al_at(Meta, 0),
        al_at(Meta, 1),
        al_at(Meta, 2),
        LocMap,
        #{},
        nil,
        nil
    ),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3)}.

%% Resolve relocations against local target codes or intern external symbol names into dense indices.
% -spec xal_intern_rels_loop(list(xal_intstrpair()), xal_intmap(), xal_intmap(), xal_strlist(), integer(), list(xal_intpair())) -> list().
xal_intern_rels_loop(Rels, LocMap, Smap, Srev, Cnt, Out) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> al_vec([lists:reverse(Out), Smap, Srev, Cnt]);
        false ->
            R = al_car(Rels),
            Off = al_car(R),
            Sym = al_cdr(R),
            Lv = maps:get(Sym, LocMap, nil),
            case al_truthy(Lv) of
                true -> xal_intern_rels_loop(al_cdr(Rels), LocMap, Smap, Srev, Cnt, [[Off | Lv] | Out]);
                false ->
                    Sv = maps:get(Sym, Smap, nil),
                    case al_truthy(Sv) of
                        true -> xal_intern_rels_loop(al_cdr(Rels), LocMap, Smap, Srev, Cnt, [[Off | Sv] | Out]);
                        false ->
                            xal_intern_rels_loop(
                                al_cdr(Rels),
                                LocMap,
                                al_put(Smap, Sym, Cnt),
                                [Sym | Srev],
                                al_wrap((Cnt + 1)),
                                [[Off | Cnt] | Out]
                            )
                    end
            end
    end.

%% Intern a section's relocations into local target codes and external symbol table indices.
% -spec xal_intern_rels(list(xal_intstrpair()), xal_intmap(), xal_intmap(), xal_strlist(), integer()) -> any().
xal_intern_rels(Rels, LocMap, Smap, Srev, Cnt) ->
    R = xal_intern_rels_loop(Rels, LocMap, Smap, Srev, Cnt, nil),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3)}.

%% Serialize sorted (offset . target_code) relocation pairs into packed 8-byte binary records.
% -spec xal_pack_rel_pairs_loop(list(xal_intpair()), xal_strlist()) -> string().
xal_pack_rel_pairs_loop(Rps, Acc) ->
    case (Rps =:= nil orelse Rps =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            P = al_car(Rps),
            xal_pack_rel_pairs_loop(al_cdr(Rps), [bytes_u32(al_cdr(P)) | [bytes_u32(al_car(P)) | Acc]])
    end.

%% Sort x86-64 relocations by offset and pack them into the XAO7 binary relocation table.
% -spec xal_pack_rel_pairs(list(xal_intpair())) -> string().
xal_pack_rel_pairs(Rps) ->
    case (Rps =:= nil orelse Rps =:= []) of
        true -> "";
        false -> xal_pack_rel_pairs_loop(xal_sort_by_car_fx(Rps), nil)
    end.

%% Pair each AArch64 relocation with its low 29-bit byte offset so sorting ignores the 3-bit kind tag.
% -spec xal_tag_off29(list({integer(), V}), list({integer(), {integer(), V}})) -> list({integer(), {integer(), V}}).
xal_tag_off29(Rps, Acc) ->
    case (Rps =:= nil orelse Rps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Rps),
            xal_tag_off29(al_cdr(Rps), [[(al_car(P) band 536870911) | P] | Acc])
    end.

%% Strip temporary 29-bit sort keys after ordering AArch64 relocations by byte offset.
% -spec xal_untag_rel_pairs(list({integer(), V}), list(V)) -> list(V).
xal_untag_rel_pairs(Tagged, Acc) ->
    case (Tagged =:= nil orelse Tagged =:= []) of
        true -> lists:reverse(Acc);
        false -> xal_untag_rel_pairs(al_cdr(Tagged), [al_cdr(al_car(Tagged)) | Acc])
    end.

%% Sort AArch64 relocations by low-29-bit offset and pack them into the XAO7 relocation table.
% -spec xal_pack_rel_pairs_a64(list(xal_intpair())) -> string().
xal_pack_rel_pairs_a64(Rps) ->
    case (Rps =:= nil orelse Rps =:= []) of
        true -> "";
        false -> xal_pack_rel_pairs_loop(xal_untag_rel_pairs(xal_sort_by_car_fx(xal_tag_off29(Rps, nil)), nil), nil)
    end.

%% Serialize interned external symbol names into u32-length-prefixed binary records.
% -spec xal_pack_syms_loop(xal_strlist(), xal_strlist()) -> string().
xal_pack_syms_loop(Syms, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            S = al_car(Syms),
            xal_pack_syms_loop(al_cdr(Syms), [S | [bytes_u32(al_len(S)) | Acc]])
    end.

%% Parse an '@cdata+<off>' reference into a validated .cdata byte offset (or nil if sym is not an @cdata+ token).
% -spec xal_parse_cdata_ref(string(), integer(), integer()) -> any().
xal_parse_cdata_ref(Sym, Clen, Need) ->
    case ((al_len(Sym) >= 7) andalso al_truthy(string_eq_at(Sym, 0, "@cdata+"))) of
        true ->
            {values, Off, Ok} = xal_parse_int_slice(Sym, 7, al_len(Sym)),
            case (al_truthy(Ok) andalso (Off >= 0) andalso (al_wrap((Off + Need)) =< Clen)) of
                true -> Off;
                false -> error(("Malformed @cdata offset: " ++ Sym))
            end;
        false -> nil
    end.

%% Pack EXPORT entries, replacing local xclo/cstr symbols (and @cdata+<off> refs) with validated direct .cdata offsets.
% -spec xal_pack_exports_loop(xal_veclist(), xal_intmap(), xal_intmap(), integer(), xal_strlist()) -> string().
xal_pack_exports_loop(Exps, LocMap, XcloMap, Clen, Acc) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            E = al_car(Exps),
            Fn = al_at(E, 0),
            Clo = al_at(E, 1),
            Cstr = al_at(E, 2),
            Ar = al_at(E, 3),
            A0 = [Fn | [bytes_u32(al_len(Fn)) | Acc]],
            Xoff0 = xal_parse_cdata_ref(Clo, Clen, 16),
            Xoff = case (Xoff0 =:= nil orelse Xoff0 =:= []) of
                true -> maps:get(Clo, XcloMap, nil);
                false -> Xoff0
            end,
            A1 = case (Xoff =:= nil orelse Xoff =:= []) of
                true -> [Clo | [bytes_u32(al_len(Clo)) | [bytes_u32(4294967295) | A0]]];
                false -> case ((Xoff >= 0) andalso (al_wrap((Xoff + 16)) =< Clen)) of
                    true -> [bytes_u32(Xoff) | A0];
                    false -> error(("Malformed EXPORT local closure offset: " ++ Clo))
                end
            end,
            Coff0 = xal_parse_cdata_ref(Cstr, Clen, 8),
            Lv = case (Coff0 =:= nil orelse Coff0 =:= []) of
                true -> maps:get(Cstr, LocMap, nil);
                false -> nil
            end,
            case (not (Coff0 =:= nil orelse Coff0 =:= [])) of
                true -> xal_pack_exports_loop(
                    al_cdr(Exps),
                    LocMap,
                    XcloMap,
                    Clen,
                    [bytes_u32(Ar) | [bytes_u32(Coff0) | A1]]
                );
                false -> case (al_truthy(Lv) andalso (((Lv bsr 29) band 3) =:= 3)) of
                    true -> Coff = (Lv band 536870911),
                    case ((Coff >= 0) andalso (al_wrap((Coff + 8)) =< Clen)) of
                        true -> xal_pack_exports_loop(al_cdr(Exps), LocMap, XcloMap, Clen, [bytes_u32(Ar) | [bytes_u32(Coff) | A1]]);
                        false -> error(("Malformed EXPORT local cstring offset: " ++ Cstr))
                    end;
                    false -> xal_pack_exports_loop(
                        al_cdr(Exps),
                        LocMap,
                        XcloMap,
                        Clen,
                        [bytes_u32(Ar) | [Cstr | [bytes_u32(al_len(Cstr)) | [bytes_u32(4294967295) | A1]]]]
                    )
                end
            end
    end.

%% Check whether a .text definition list defines '_start', identifying the runtime object.
% -spec xal_has_start_def(list(xal_strintpair())) -> boolean().
xal_has_start_def(Defs) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> nil;
        false -> case (caar(Defs) =:= "_start") of
            true -> true;
            false -> xal_has_start_def(al_cdr(Defs))
        end
    end.

%% Serialize a sorted string->u64 map into packed binary [u32 slen, name, u64 val] entries.
% -spec xal_pack_u64_map_loop(xal_strlist(), xal_intmap(), xal_strlist()) -> string().
xal_pack_u64_map_loop(Keys, Mp, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            K = al_car(Keys),
            xal_pack_u64_map_loop(
                al_cdr(Keys),
                Mp,
                [bytes_u64(al_map_get_or(Mp, K, 0)) | [K | [bytes_u32(al_len(K)) | Acc]]]
            )
    end.

%% Deterministically pack a uniqueness or capability bitmask map into canonical XAO7 binary form.
% -spec xal_pack_u64_map(xal_intmap()) -> string().
xal_pack_u64_map(Mp) ->
    Keys = maps:keys(Mp),
    case (Keys =:= nil orelse Keys =:= []) of
        true -> "";
        false -> xal_pack_u64_map_loop(xal_sort_str_list(Keys), Mp, nil)
    end.

%% Tail-recursively unpack [u32 slen, name, u64 val] entries into a HAMT map.
% -spec xal_unpack_u64_map_loop(string(), integer(), integer(), xal_intmap()) -> xal_intmap().
xal_unpack_u64_map_loop(Bin, Pos, N, Mp) ->
    case (Pos >= N) of
        true -> Mp;
        false ->
            {values, Nm, P1} = xal_read_str_at(Bin, Pos),
            Val = xal_read_u64_at(Bin, P1),
            xal_unpack_u64_map_loop(Bin, al_wrap((P1 + 8)), N, al_put(Mp, Nm, Val))
    end.

%% Unpack a binary uniqueness or capability bitmask table from an XAO7 object.
% -spec xal_unpack_u64_map(string()) -> xal_intmap().
xal_unpack_u64_map(Bin) ->
    case (al_len(Bin) =:= 0) of
        true -> #{};
        false -> xal_unpack_u64_map_loop(Bin, 0, al_len(Bin), #{})
    end.

%% Build a lookup map from every .cdata label to its local byte offset for compact XAO7 BTBL packing.
% -spec xal_build_cdata_off_map(list(xal_strintpair()), xal_intmap()) -> xal_intmap().
xal_build_cdata_off_map(Defs, Mp) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Mp;
        false ->
            D = al_car(Defs),
            xal_build_cdata_off_map(al_cdr(Defs), al_put(Mp, al_car(D), al_cdr(D)))
    end.

%% Pack one BTBL closure or cstring field as a direct .cdata u32 offset (rejecting out-of-bounds local defs) or external symbol name.
% -spec xal_pack_btbl_field(string(), xal_intmap(), integer(), integer(), xal_strlist()) -> xal_strlist().
xal_pack_btbl_field(Sym, Cmap, Clen, Need, Acc) ->
    case ((al_len(Sym) >= 7) andalso al_truthy(string_eq_at(Sym, 0, "@cdata+"))) of
        true ->
            {values, Off, Ok} = xal_parse_int_slice(Sym, 7, al_len(Sym)),
            case (al_truthy(Ok) andalso (Off >= 0) andalso (al_wrap((Off + Need)) =< Clen)) of
                true -> [bytes_u32(Off) | Acc];
                false -> error(("Malformed BTBL @cdata offset: " ++ Sym))
            end;
        false ->
            Off_1 = maps:get(Sym, Cmap, nil),
            case (not (Off_1 =:= nil orelse Off_1 =:= [])) of
                true ->
                    case ((Off_1 >= 0) andalso (al_wrap((Off_1 + Need)) =< Clen)) of
                        true -> [bytes_u32(Off_1) | Acc];
                        false -> error(("Malformed BTBL local .cdata offset: " ++ Sym))
                    end;
                false -> [Sym | [bytes_u32(al_len(Sym)) | [bytes_u32(4294967295) | Acc]]]
            end
    end.

%% Pack BTBL (clo . cstr) pairs into compact XAO7 binary records.
% -spec xal_pack_btbl_loop(list(xal_strpair()), xal_intmap(), integer(), xal_strlist()) -> string().
xal_pack_btbl_loop(Btbl, Cmap, Clen, Acc) ->
    case (Btbl =:= nil orelse Btbl =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            E = al_car(Btbl),
            _Th1 = Acc,
            _Th2 = xal_pack_btbl_field(al_car(E), Cmap, Clen, 16, _Th1),
            _Th3 = xal_pack_btbl_field(al_cdr(E), Cmap, Clen, 1, _Th2),
            xal_pack_btbl_loop(al_cdr(Btbl), Cmap, Clen, _Th3)
    end.

%% Assemble the 25-slot packed XaoObject vector from raw parsed sections, pre-resolving local relocs, exports, and BTBL.
% -spec xal_build_obj_full(string(), any(), boolean(), string(), list(xal_strintpair()), list(xal_intstrpair()), string(), list(xal_strintpair()), string(), list(xal_strintpair()), string(), list(xal_strintpair()), list(xal_intstrpair()), xal_veclist(), boolean(), list(xal_strpair()), any()) -> list().
xal_build_obj_full(ObjId, InitSym, IsRt, TextB, TextDefs, TextRel32, GdataB, GdataDefs, MdataB, MdataDefs, CdataB, CdataDefs, CdataRel64, Exports, IsA64, Btbl, UserTextEnd) ->
    Rt = case IsRt of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (ObjId =:= "_runtime") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (ObjId =:= "rt") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (ObjId =:= "runtime") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xal_has_start_def(TextDefs)
                            end
                    end
            end
    end,
    HasPfx = case (not al_truthy(Rt)) of true -> xal_obj_has_local_pfx(ObjId); false -> nil end,
    Clen = al_len(CdataB),
    Cmap = case (Btbl =:= nil orelse Btbl =:= []) of
        true -> #{};
        false -> xal_build_cdata_off_map(CdataDefs, #{})
    end,
    {values, TdBin, Lm1} = xal_split_defs(
        TextDefs,
        ObjId,
        HasPfx,
        0,
        al_len(TextB),
        #{},
        xal_body_name_closures(CdataDefs, #{})
    ),
    {values, GdBin, Lm2} = xal_split_defs(GdataDefs, ObjId, HasPfx, 1, al_len(GdataB), Lm1, nil),
    {values, MdBin, Lm3} = xal_split_defs(MdataDefs, ObjId, HasPfx, 2, al_len(MdataB), Lm2, nil),
    {values, CdBin, XcBin, Lm4, XcloMap} = xal_split_cdata_defs(CdataDefs, al_vec([ObjId, HasPfx, Clen]), Lm3),
    {values, TrIdx, Smap1, Srev1, Cnt1} = xal_intern_rels(TextRel32, Lm4, #{}, nil, 0),
    {values, CrIdx, _Smap2, Srev2, _Cnt2} = xal_intern_rels(CdataRel64, Lm4, Smap1, Srev1, Cnt1),
    al_vec([
        ObjId,
        InitSym,
        Rt,
        TextB,
        GdataB,
        MdataB,
        CdataB,
        TdBin,
        GdBin,
        MdBin,
        CdBin,
        case al_truthy(IsA64) of
            true -> xal_pack_rel_pairs_a64(TrIdx);
            false -> xal_pack_rel_pairs(TrIdx)
        end,
        xal_pack_rel_pairs(CrIdx),
        case (Srev2 =:= nil orelse Srev2 =:= []) of
            true -> "";
            false -> xal_pack_syms_loop(lists:reverse(Srev2), nil)
        end,
        case (Exports =:= nil orelse Exports =:= []) of
            true -> "";
            false -> xal_pack_exports_loop(Exports, Lm4, XcloMap, Clen, nil)
        end,
        XcBin,
        "",
        "",
        "",
        "",
        nil,
        nil,
        case al_truthy(IsA64) of
            true -> true;
            false -> nil
        end,
        case (Btbl =:= nil orelse Btbl =:= []) of
            true -> "";
            false -> xal_pack_btbl_loop(Btbl, Cmap, Clen, nil)
        end,
        UserTextEnd
    ]).

%% Assemble a 25-slot packed XaoObject vector with no BTBL or user-text-end metadata.
% -spec xal_build_obj_arch(string(), any(), boolean(), string(), list(xal_strintpair()), list(xal_intstrpair()), string(), list(xal_strintpair()), string(), list(xal_strintpair()), string(), list(xal_strintpair()), list(xal_intstrpair()), xal_veclist(), boolean()) -> list().
xal_build_obj_arch(ObjId, InitSym, IsRt, TextB, TextDefs, TextRel32, GdataB, GdataDefs, MdataB, MdataDefs, CdataB, CdataDefs, CdataRel64, Exports, IsA64) ->
    xal_build_obj_full(
        ObjId,
        InitSym,
        IsRt,
        TextB,
        TextDefs,
        TextRel32,
        GdataB,
        GdataDefs,
        MdataB,
        MdataDefs,
        CdataB,
        CdataDefs,
        CdataRel64,
        Exports,
        IsA64,
        nil,
        nil
    ).

%% Assemble an x86-64 XaoObject vector from raw parsed XAO1 sections.
% -spec xal_build_obj(string(), any(), boolean(), string(), list(xal_strintpair()), list(xal_intstrpair()), string(), list(xal_strintpair()), string(), list(xal_strintpair()), string(), list(xal_strintpair()), list(xal_intstrpair()), xal_veclist()) -> list().
xal_build_obj(ObjId, InitSym, IsRt, TextB, TextDefs, TextRel32, GdataB, GdataDefs, MdataB, MdataDefs, CdataB, CdataDefs, CdataRel64, Exports) ->
    xal_build_obj_full(
        ObjId,
        InitSym,
        IsRt,
        TextB,
        TextDefs,
        TextRel32,
        GdataB,
        GdataDefs,
        MdataB,
        MdataDefs,
        CdataB,
        CdataDefs,
        CdataRel64,
        Exports,
        nil,
        nil,
        nil
    ).

%% XAO2 (wire magic "XAO7" with pre-resolved local relocs, local export clo/cstr offsets, lazy xclo defs, !unique & effect cap tables, arch flag, BTBL & user_text_end)
% -spec xal_encode_xao2(list()) -> string().
xal_encode_xao2(Obj) ->
    ObjId = al_at(Obj, 0),
    InitSym = al_at(Obj, 1),
    InitS = case al_truthy(InitSym) of
        true -> InitSym;
        false -> ""
    end,
    IsA64 = al_vec_get_or(Obj, 22, nil),
    Flags = (case al_truthy(al_at(Obj, 2)) of
    true -> 1;
    false -> 0
end bor (case al_truthy(InitSym) of
    true -> 2;
    false -> 0
end bor (case al_truthy(al_at(Obj, 20)) of
    true -> 4;
    false -> 0
end bor (case al_truthy(al_at(Obj, 21)) of
    true -> 8;
    false -> 0
end bor case al_truthy(IsA64) of
    true -> 16;
    false -> 0
end)))),
    Tb = al_at(Obj, 3),
    Gb = al_at(Obj, 4),
    Mb = al_at(Obj, 5),
    Cb = al_at(Obj, 6),
    Td = al_at(Obj, 7),
    Gd = al_at(Obj, 8),
    Md = al_at(Obj, 9),
    Cd = al_at(Obj, 10),
    Tr = al_at(Obj, 11),
    Cr = al_at(Obj, 12),
    Rs = al_at(Obj, 13),
    Ex = al_at(Obj, 14),
    Xc = al_at(Obj, 15),
    Ue = al_at(Obj, 16),
    Uc = al_at(Obj, 17),
    Ce = al_at(Obj, 18),
    Cc = al_at(Obj, 19),
    Bt = case (al_len(Obj) > 23) of
        true -> al_at(Obj, 23);
        false -> ""
    end,
    Ute = case (al_len(Obj) > 24) of
        true -> al_at(Obj, 24);
        false -> nil
    end,
    UteU32 = case (Ute =:= nil orelse Ute =:= []) of
        true -> 4294967295;
        false -> Ute
    end,
    bytes_concat(
        [
            "XAO7",
            bytes_u32(Flags),
            bytes_u32(al_len(ObjId)),
            bytes_u32(al_len(InitS)),
            bytes_u32(al_len(Tb)),
            bytes_u32(al_len(Gb)),
            bytes_u32(al_len(Mb)),
            bytes_u32(al_len(Cb)),
            bytes_u32(al_len(Td)),
            bytes_u32(al_len(Gd)),
            bytes_u32(al_len(Md)),
            bytes_u32(al_len(Cd)),
            bytes_u32(al_len(Tr)),
            bytes_u32(al_len(Cr)),
            bytes_u32(al_len(Rs)),
            bytes_u32(al_len(Ex)),
            bytes_u32(al_len(Xc)),
            bytes_u32(al_len(Ue)),
            bytes_u32(al_len(Uc)),
            bytes_u32(al_len(Ce)),
            bytes_u32(al_len(Cc)),
            bytes_u32(al_len(Bt)),
            bytes_u32(UteU32),
            ObjId,
            InitS,
            Tb,
            Gb,
            Mb,
            Cb,
            Td,
            Gd,
            Md,
            Cd,
            Tr,
            Cr,
            Rs,
            Ex,
            Xc,
            Ue,
            Uc,
            Ce,
            Cc,
            Bt
        ]
    ).

%% Return the next packed BTBL field offset, or -1 for truncated or out-of-bounds data.
% -spec xal_btbl_field_end(string(), integer(), integer(), integer(), integer()) -> integer().
xal_btbl_field_end(Bin, Pos, N, Clen, Need) ->
    P1 = al_wrap((Pos + 4)),
    case (P1 > N) of
        true -> -1;
        false ->
            Off = bytes_u32_at(Bin, Pos),
            case (Off =:= 4294967295) of
                true -> P2 = al_wrap((P1 + 4)),
                case (P2 > N) of
                    true -> -1;
                    false ->
                        End = al_wrap((P2 + bytes_u32_at(Bin, P1))),
                        case (End =< N) of
                            true -> End;
                            false -> -1
                        end
                end;
                false -> case (al_wrap((Off + Need)) =< Clen) of
                    true -> P1;
                    false -> -1
                end
            end
    end.

%% Validate packed BTBL framing and local .cdata bounds before exposing an XAO7 payload.
% -spec xal_validate_btbl_bin(string(), integer(), integer(), integer()) -> boolean().
xal_validate_btbl_bin(Bin, Pos, N, Clen) ->
    case (Pos =:= N) of
        true -> true;
        false ->
            P1 = xal_btbl_field_end(Bin, Pos, N, Clen, 16),
            case (P1 < 0) of
                true -> nil;
                false ->
                    P2 = xal_btbl_field_end(Bin, P1, N, Clen, 1),
                    case (P2 >= 0) of true -> xal_validate_btbl_bin(Bin, P2, N, Clen); false -> nil end
            end
    end.

%% Validate XAO7 magic, section lengths, user_text_end, and alignment, and slice a cached binary into a 25-slot XaoObject.
% -spec xal_decode_xao2(string()) -> any().
xal_decode_xao2(Raw) ->
    N = al_len(Raw),
    case ((N < 92) orelse (not al_truthy(string_eq_at(Raw, 0, "XAO7")))) of
        true -> error("Invalid XAO7 magic or truncated header");
        false ->
            Flags = xal_read_u32_at(Raw, 4),
            IsA64 = (not ((Flags band 16) =:= 0)),
            LId = xal_check_sec_len(xal_read_u32_at(Raw, 8), "obj_id"),
            LIn = xal_check_sec_len(xal_read_u32_at(Raw, 12), "init_sym"),
            LTb = xal_check_sec_len(xal_read_u32_at(Raw, 16), "text"),
            LGb = xal_check_sec_len(xal_read_u32_at(Raw, 20), "gdata"),
            LMb = xal_check_sec_len(xal_read_u32_at(Raw, 24), "mdata"),
            LCb = xal_check_sec_len(xal_read_u32_at(Raw, 28), "cdata"),
            LTd = xal_check_sec_len(xal_read_u32_at(Raw, 32), "text_defs"),
            LGd = xal_check_sec_len(xal_read_u32_at(Raw, 36), "gdata_defs"),
            LMd = xal_check_sec_len(xal_read_u32_at(Raw, 40), "mdata_defs"),
            LCd = xal_check_sec_len(xal_read_u32_at(Raw, 44), "cdata_defs"),
            LTr = xal_check_sec_len(xal_read_u32_at(Raw, 48), "text_rel32"),
            LCr = xal_check_sec_len(xal_read_u32_at(Raw, 52), "cdata_rel64"),
            LRs = xal_check_sec_len(xal_read_u32_at(Raw, 56), "rel_syms"),
            LEx = xal_check_sec_len(xal_read_u32_at(Raw, 60), "exports"),
            LXc = xal_check_sec_len(xal_read_u32_at(Raw, 64), "xclo_defs"),
            LUe = xal_check_sec_len(xal_read_u32_at(Raw, 68), "uexp"),
            LUc = xal_check_sec_len(xal_read_u32_at(Raw, 72), "uchk"),
            LCe = xal_check_sec_len(xal_read_u32_at(Raw, 76), "cexp"),
            LCc = xal_check_sec_len(xal_read_u32_at(Raw, 80), "cchk"),
            LBt = xal_check_sec_len(xal_read_u32_at(Raw, 84), "btbl"),
            UteRaw = xal_read_u32_at(Raw, 88),
            Ute = case (UteRaw =:= 4294967295) of
                true -> nil;
                false -> UteRaw
            end,
            P0 = 92,
            P1 = al_wrap((P0 + LId)),
            P2 = al_wrap((P1 + LIn)),
            P3 = al_wrap((P2 + LTb)),
            P4 = al_wrap((P3 + LGb)),
            P5 = al_wrap((P4 + LMb)),
            P6 = al_wrap((P5 + LCb)),
            P7 = al_wrap((P6 + LTd)),
            P8 = al_wrap((P7 + LGd)),
            P9 = al_wrap((P8 + LMd)),
            P10 = al_wrap((P9 + LCd)),
            P11 = al_wrap((P10 + LTr)),
            P12 = al_wrap((P11 + LCr)),
            P13 = al_wrap((P12 + LRs)),
            P14 = al_wrap((P13 + LEx)),
            P15 = al_wrap((P14 + LXc)),
            P16 = al_wrap((P15 + LUe)),
            P17 = al_wrap((P16 + LUc)),
            P18 = al_wrap((P17 + LCe)),
            P19 = al_wrap((P18 + LCc)),
            P20 = al_wrap((P19 + LBt)),
            case ((not ((LTr band 7) =:= 0)) orelse (not ((LCr band 7) =:= 0))) of
                true -> error("Malformed XAO7 relocation table length");
                false -> case (not (P20 =:= N)) of
                    true -> error("Corrupted XAO7 payload length mismatch");
                    false -> case ((not (Ute =:= nil orelse Ute =:= [])) andalso
                        ((Ute < 0) orelse (Ute > LTb) orelse (al_truthy(IsA64) andalso (not ((Ute band 3) =:= 0))))) of
                        true -> error("Malformed XAO7 user_text_end");
                        false -> case (not al_truthy(xal_validate_btbl_bin(Raw, P19, P20, LCb))) of
                            true -> error("Malformed XAO7 btbl section");
                            false -> {values, al_vec([
    xal_slice_opt(Raw, P0, P1),
    case ((Flags band 2) =:= 0) of
        true -> nil;
        false -> xal_slice_opt(Raw, P1, P2)
    end,
    (not ((Flags band 1) =:= 0)),
    xal_slice_opt(Raw, P2, P3),
    xal_slice_opt(Raw, P3, P4),
    xal_slice_opt(Raw, P4, P5),
    xal_slice_opt(Raw, P5, P6),
    xal_slice_opt(Raw, P6, P7),
    xal_slice_opt(Raw, P7, P8),
    xal_slice_opt(Raw, P8, P9),
    xal_slice_opt(Raw, P9, P10),
    xal_slice_opt(Raw, P10, P11),
    xal_slice_opt(Raw, P11, P12),
    xal_slice_opt(Raw, P12, P13),
    xal_slice_opt(Raw, P13, P14),
    xal_slice_opt(Raw, P14, P15),
    xal_slice_opt(Raw, P15, P16),
    xal_slice_opt(Raw, P16, P17),
    xal_slice_opt(Raw, P17, P18),
    xal_slice_opt(Raw, P18, P19),
    (not ((Flags band 4) =:= 0)),
    (not ((Flags band 8) =:= 0)),
    IsA64,
    xal_slice_opt(Raw, P19, P20),
    Ute
]), nil}
                        end
                    end
                end
            end
    end.

%% Authenticate a cached .xao2 file via HMAC-SHA256 and decode its XAO7 payload.
% !caps: (!fs-ro !try)
% -spec xal_load_xao2_file(string(), string()) -> any().
xal_load_xao2_file(Key, Path) ->
    Raw = xal_read_authentic(Key, Path),
    case (Raw =:= nil orelse Raw =:= []) of
        true -> {values, nil, ("Missing or unauthenticated XAO2 cache file: " ++ Path)};
        false -> xal_decode_xao2(Raw)
    end.

%% XAO1 ASCII Serializer (canonical format matching xa_xao_builder)
%% Unpack length-prefixed external relocation symbol strings into a 2-level 256-way vector.
% -spec xal_unpack_syms_v256_loop(string(), integer(), integer(), xal_strlist()) -> xal_strv256().
xal_unpack_syms_v256_loop(Bin, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> xal_list_to_v256(lists:reverse(Acc));
        false ->
            {values, S, Npos} = xal_read_str_at(Bin, Pos),
            xal_unpack_syms_v256_loop(Bin, Npos, N, [S | Acc])
    end.

%% Build an O(1) 256-way symbol lookup vector from an XAO7 object's rel-syms binary.
% -spec xal_unpack_syms_v256(string()) -> xal_strv256().
xal_unpack_syms_v256(Bin) ->
    xal_unpack_syms_v256_loop(Bin, 0, al_len(Bin), nil).

%% XAO1 name escaping (see xa-xao-esc in src/xa_comp_mod.aln): \\ \s \t \n \r for backslash/space/TAB/LF/CR, \e for "".
%% Map a special byte (backslash, space, tab, LF, CR) to its XAO1 ASCII escape sequence.
% -spec xal_esc_rep(integer()) -> any().
xal_esc_rep(C) ->
    case (C =:= 92) of
        true -> "\\\\";
        false -> case (C =:= 32) of
            true -> "\\s";
            false -> case (C =:= 9) of
                true -> "\\t";
                false -> case (C =:= 10) of
                    true -> "\\n";
                    false -> case (C =:= 13) of
                        true -> "\\r";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Tail-recursively escape special characters in a symbol name for XAO1 ASCII serialization.
% -spec xal_esc_loop(string(), integer(), integer(), integer(), xal_strlist()) -> string().
xal_esc_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse([al_sub(S, Start, N) | Acc]));
        false ->
            R = xal_esc_rep(al_at(S, I)),
            case (R =:= nil orelse R =:= []) of
                true -> xal_esc_loop(S, al_wrap((I + 1)), N, Start, Acc);
                false -> xal_esc_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), [R | [al_sub(S, Start, I) | Acc]])
            end
    end.

%% Escape an arbitrary symbol name into a single whitespace-free XAO1 ASCII token (empty -> \e).
% -spec xal_esc(string()) -> string().
xal_esc(S) ->
    case (al_len(S) =:= 0) of
        true -> "\\e";
        false -> xal_esc_loop(S, 0, al_len(S), 0, nil)
    end.

%% Reverse of xal-esc on text[a,b): returns the name, or nil when the token holds a malformed escape.
% -spec xal_unesc_loop(string(), integer(), integer(), integer(), xal_strlist()) -> any().
xal_unesc_loop(S, I, B, Start, Acc) ->
    case (I >= B) of
        true -> bytes_concat(lists:reverse([al_sub(S, Start, B) | Acc]));
        false -> case (not (al_at(S, I) =:= 92)) of
            true -> xal_unesc_loop(S, al_wrap((I + 1)), B, Start, Acc);
            false -> case (al_wrap((I + 1)) >= B) of
                true -> nil;
                false -> C = al_at(S, al_wrap((I + 1))),
                Rep = case (C =:= 92) of
                    true -> "\\";
                    false -> case (C =:= 115) of
                        true -> " ";
                        false -> case (C =:= 116) of
                            true -> "\t";
                            false -> case (C =:= 110) of
                                true -> "\n";
                                false -> case (C =:= 114) of
                                    true -> "\r";
                                    false -> nil
                                end
                            end
                        end
                    end
                end,
                case (Rep =:= nil orelse Rep =:= []) of
                    true -> nil;
                    false -> xal_unesc_loop(S, al_wrap((I + 2)), B, al_wrap((I + 2)), [Rep | [al_sub(S, Start, I) | Acc]])
                end
            end
        end
    end.

%% Unescape an XAO1 symbol token slice (decoding \e to empty string), returning nil on malformed escapes.
% -spec xal_unesc_slice(string(), integer(), integer()) -> any().
xal_unesc_slice(S, A, B) ->
    case ((al_wrap((B - A)) =:= 2) andalso
        (al_at(S, A) =:= 92) andalso
        (al_at(S, al_wrap((A + 1))) =:= 101)) of
        true -> "";
        false -> xal_unesc_loop(S, A, B, A, nil)
    end.

%% Serialize packed binary section definitions into XAO1 '<TAG> <sym> <off>' lines.
% -spec xal_ser_defs_loop(string(), string(), integer(), integer(), xal_strlist()) -> xal_strlist().
xal_ser_defs_loop(Tag, Bin, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            Off = xal_read_u32_at(Bin, Pos),
            Slen = xal_read_u32_at(Bin, al_wrap((Pos + 4))),
            S0 = al_wrap((Pos + 8)),
            Sym = xal_read_slice_at(Bin, S0, Slen, "def sym"),
            S1 = al_wrap((S0 + Slen)),
            Ln = bytes_concat([Tag, " ", xal_esc(Sym), " ", al_str(Off), "\n"]),
            xal_ser_defs_loop(Tag, Bin, S1, N, [Ln | Acc])
    end.

%% Serialize packed x86-64 relocations into XAO1 '<TAG> <off> <sym>' lines.
% -spec xal_ser_rels_loop(string(), string(), integer(), integer(), xal_strv256(), xal_strlist()) -> xal_strlist().
xal_ser_rels_loop(Tag, Bin, Pos, N, Sv256, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            Off = xal_read_u32_at(Bin, Pos),
            Idx = xal_read_u32_at(Bin, al_wrap((Pos + 4))),
            Sym = xal_v256_ref(Sv256, Idx),
            Ln = bytes_concat([Tag, " ", al_str(Off), " ", xal_esc(Sym), "\n"]),
            xal_ser_rels_loop(Tag, Bin, al_wrap((Pos + 8)), N, Sv256, [Ln | Acc])
    end.

%% Read an EXPORT closure/cstring field as either an external symbol name or '@cdata+<off>'.
% -spec xal_read_exp_field_str(string(), integer()) -> any().
xal_read_exp_field_str(Bin, Pos) ->
    Off = xal_read_u32_at(Bin, Pos),
    case (Off =:= 4294967295) of
        true -> xal_read_str_at(Bin, al_wrap((Pos + 4)));
        false -> {values, ("@cdata+" ++ al_str(Off)), al_wrap((Pos + 4))}
    end.

%% Serialize packed binary EXPORT records into XAO1 ASCII lines.
% -spec xal_ser_exports_loop(string(), integer(), integer(), xal_strlist()) -> xal_strlist().
xal_ser_exports_loop(Bin, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, Fn, P1} = xal_read_str_at(Bin, Pos),
            {values, Clo, P2} = xal_read_exp_field_str(Bin, P1),
            {values, Cstr, P3} = xal_read_exp_field_str(Bin, P2),
            Ar = xal_u32_to_i32(xal_read_u32_at(Bin, P3)),
            Ln = bytes_concat(["EXPORT ", xal_esc(Fn), " ", xal_esc(Clo), " ", xal_esc(Cstr), " ", al_str(Ar), "\n"]),
            xal_ser_exports_loop(Bin, al_wrap((P3 + 4)), N, [Ln | Acc])
    end.

%% Serialize packed binary BTBL records into XAO1 'BTBL <clo> <cstr>' lines.
% -spec xal_ser_btbl_loop(string(), integer(), integer(), xal_strlist()) -> xal_strlist().
xal_ser_btbl_loop(Bin, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, Clo, P1} = xal_read_exp_field_str(Bin, Pos),
            {values, Cstr, P2} = xal_read_exp_field_str(Bin, P1),
            Ln = bytes_concat(["BTBL ", xal_esc(Clo), " ", xal_esc(Cstr), "\n"]),
            xal_ser_btbl_loop(Bin, P2, N, [Ln | Acc])
    end.

%% Serialize packed uniqueness/capability u64 mask tables into XAO1 ASCII lines.
% -spec xal_ser_uniq_lines_loop(string(), string(), integer(), integer(), xal_strlist()) -> xal_strlist().
xal_ser_uniq_lines_loop(Tag, Bin, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, Nm, P1} = xal_read_str_at(Bin, Pos),
            Um = xal_read_u64_at(Bin, P1),
            Ln = bytes_concat([Tag, " ", xal_esc(Nm), " ", al_str(Um), "\n"]),
            xal_ser_uniq_lines_loop(Tag, Bin, al_wrap((P1 + 8)), N, [Ln | Acc])
    end.

%% Map an AArch64 3-bit relocation kind (0..3) to its XAO1 directive name.
% -spec xal_a64_rel_tag(integer()) -> string().
xal_a64_rel_tag(Kind) ->
    case Kind of
        0 -> "TEXT_REL_A64_CALL26";
        1 -> "TEXT_REL_A64_JUMP26";
        2 -> "TEXT_REL_A64_ADR21";
        3 -> "TEXT_REL_A64_ABS64";
        _ -> error("Invalid AArch64 relocation kind")
    end.

%% Serialize packed AArch64 relocations (unpacking kind and 29-bit offset) into XAO1 ASCII lines.
% -spec xal_ser_a64_rels_loop(string(), integer(), integer(), xal_strv256(), xal_strlist()) -> xal_strlist().
xal_ser_a64_rels_loop(Bin, Pos, N, Sv256, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            RawOff = xal_read_u32_at(Bin, Pos),
            Kind = ((RawOff bsr 29) band 7),
            Off = (RawOff band 536870911),
            Idx = xal_read_u32_at(Bin, al_wrap((Pos + 4))),
            Sym = xal_v256_ref(Sv256, Idx),
            Tag = xal_a64_rel_tag(Kind),
            Ln = bytes_concat([Tag, " ", al_str(Off), " ", xal_esc(Sym), "\n"]),
            xal_ser_a64_rels_loop(Bin, al_wrap((Pos + 8)), N, Sv256, [Ln | Acc])
    end.

%% Serialize an in-memory XaoObject back into canonical XAO1 ASCII format.
% -spec xal_serialize_xao1(list()) -> string().
xal_serialize_xao1(Obj) ->
    ObjId = al_at(Obj, 0),
    InitSym = al_at(Obj, 1),
    Tb = al_at(Obj, 3),
    Gb = al_at(Obj, 4),
    Mb = al_at(Obj, 5),
    Cb = al_at(Obj, 6),
    Td = al_at(Obj, 7),
    Gd = al_at(Obj, 8),
    Md = al_at(Obj, 9),
    Cd = al_at(Obj, 10),
    Tr = al_at(Obj, 11),
    Cr = al_at(Obj, 12),
    Sv = xal_unpack_syms_v256(al_at(Obj, 13)),
    Ex = al_at(Obj, 14),
    Xc = al_at(Obj, 15),
    Ue = al_at(Obj, 16),
    Uc = al_at(Obj, 17),
    Ce = al_at(Obj, 18),
    Cc = al_at(Obj, 19),
    Ee = al_at(Obj, 20),
    Pi = al_at(Obj, 21),
    IsA64 = al_vec_get_or(Obj, 22, nil),
    Bt = case (al_len(Obj) > 23) of
        true -> al_at(Obj, 23);
        false -> ""
    end,
    Ute = case (al_len(Obj) > 24) of
        true -> al_at(Obj, 24);
        false -> nil
    end,
    A0 = [("XAO1 " ++ ObjId ++ "\n")],
    A0a = case al_truthy(IsA64) of
        true -> ["ARCH aarch64\n" | A0];
        false -> A0
    end,
    A1 = [("INIT " ++ case al_truthy(InitSym) of
    true -> InitSym;
    false -> "NONE"
end ++ "\n") | A0a],
    A2 = [("TEXT_LEN " ++ al_str(al_len(Tb)) ++ "\n") | A1],
    A3 = [("TEXT_HEX " ++ xal_hex_encode(Tb) ++ "\n") | A2],
    A4 = xal_ser_defs_loop("TEXT_DEF", Td, 0, al_len(Td), A3),
    A5 = case al_truthy(IsA64) of
        true -> xal_ser_a64_rels_loop(Tr, 0, al_len(Tr), Sv, A4);
        false -> xal_ser_rels_loop("TEXT_REL32", Tr, 0, al_len(Tr), Sv, A4)
    end,
    A6 = [("GDATA_LEN " ++ al_str(al_len(Gb)) ++ "\n") | A5],
    A7 = [("GDATA_HEX " ++ xal_hex_encode(Gb) ++ "\n") | A6],
    A8 = xal_ser_defs_loop("GDATA_DEF", Gd, 0, al_len(Gd), A7),
    A9 = case ((al_len(Mb) > 0) orelse (al_len(Md) > 0)) of
        true ->
            _Th1 = A8,
            _Th2 = [("MDATA_LEN " ++ al_str(al_len(Mb)) ++ "\n") | _Th1],
            _Th3 = [("MDATA_HEX " ++ xal_hex_encode(Mb) ++ "\n") | _Th2],
            xal_ser_defs_loop("MDATA_DEF", Md, 0, al_len(Md), _Th3);
        false -> A8
    end,
    A10 = [("CDATA_LEN " ++ al_str(al_len(Cb)) ++ "\n") | A9],
    A11 = [("CDATA_HEX " ++ xal_hex_encode(Cb) ++ "\n") | A10],
    A12 = xal_ser_defs_loop("CDATA_DEF", Cd, 0, al_len(Cd), A11),
    A12b = xal_ser_defs_loop("CDATA_DEF", Xc, 0, al_len(Xc), A12),
    A13 = xal_ser_rels_loop("CDATA_REL64", Cr, 0, al_len(Cr), Sv, A12b),
    A14 = xal_ser_exports_loop(Ex, 0, al_len(Ex), A13),
    A14b = xal_ser_btbl_loop(Bt, 0, al_len(Bt), A14),
    A14t = case (Ute =:= nil orelse Ute =:= []) of
        true -> A14b;
        false -> [("USER_TEXT_END " ++ al_str(Ute) ++ "\n") | A14b]
    end,
    A14u = xal_ser_uniq_lines_loop("UNIQ_EXPORT", Ue, 0, al_len(Ue), A14t),
    A14c = xal_ser_uniq_lines_loop("UNIQ_CHECKED", Uc, 0, al_len(Uc), A14u),
    A14ce = xal_ser_uniq_lines_loop("CAP_EXPORT", Ce, 0, al_len(Ce), A14c),
    A14cc = xal_ser_uniq_lines_loop("CAP_CHECKED", Cc, 0, al_len(Cc), A14ce),
    A14ee = case al_truthy(Ee) of
        true -> ["EFF_ESCAPE 1\n" | A14cc];
        false -> A14cc
    end,
    _Th1_1 = case al_truthy(Pi) of
        true -> ["PURE_IND_CALL 1\n" | A14ee];
        false -> A14ee
    end,
    _Th2_1 = ["END\n" | _Th1_1],
    _Th3_1 = lists:reverse(_Th2_1),
    bytes_concat(_Th3_1).

%% XAO1 ASCII Parser (zero-line-copy fast path using string-find)
%% Check whether a byte is horizontal/CR line whitespace inside an XAO1 line (space, tab, CR).
% -spec xal_is_line_ws(integer()) -> boolean().
xal_is_line_ws(C) ->
    ((C =:= 32) orelse (C =:= 9) orelse (C =:= 13)).

%% Advance past leading horizontal whitespace within an XAO1 line slice.
% -spec xal_skip_ws_l(string(), integer(), integer()) -> integer().
xal_skip_ws_l(S, I, End) ->
    case ((I < End) andalso al_truthy(xal_is_line_ws(al_at(S, I)))) of
        true -> xal_skip_ws_l(S, al_wrap((I + 1)), End);
        false -> I
    end.

%% Retreat past trailing horizontal whitespace within an XAO1 line slice.
% -spec xal_trim_ws_r(string(), integer(), integer()) -> integer().
xal_trim_ws_r(S, Start, I) ->
    case ((I > Start) andalso al_truthy(xal_is_line_ws(al_at(S, al_wrap((I - 1)))))) of
        true -> xal_trim_ws_r(S, Start, al_wrap((I - 1)));
        false -> I
    end.

%% Scan forward to the next whitespace byte or line end to delimit an XAO1 token.
% -spec xal_scan_nonws(string(), integer(), integer()) -> integer().
xal_scan_nonws(S, I, End) ->
    case ((I < End) andalso (not al_truthy(xal_is_line_ws(al_at(S, I))))) of
        true -> xal_scan_nonws(S, al_wrap((I + 1)), End);
        false -> I
    end.

%% Return the [start, end) bounds of the next whitespace-separated token in an XAO1 line.
% -spec xal_next_tok(string(), integer(), integer()) -> any().
xal_next_tok(S, I, End) ->
    T0 = xal_skip_ws_l(S, I, End),
    case (T0 >= End) of
        true -> {values, -1, -1};
        false -> {values, T0, xal_scan_nonws(S, T0, End)}
    end.

%% Parse '<sym> <offset>' arguments from an XAO1 *_DEF directive.
% -spec xal_parse_def_args(string(), integer(), integer()) -> any().
xal_parse_def_args(S, P0, End) ->
    {values, A0, A1} = xal_next_tok(S, P0, End),
    case (A0 < 0) of
        true -> {values, nil, 0, nil};
        false ->
            {values, B0, B1} = xal_next_tok(S, A1, End),
            case (B0 < 0) of
                true -> {values, nil, 0, nil};
                false ->
                    {values, C0, _C1} = xal_next_tok(S, B1, End),
                    case (C0 >= 0) of
                        true -> {values, nil, 0, nil};
                        false ->
                            {values, Off, Ok} = xal_parse_int_slice(S, B0, B1),
                            Nm = xal_unesc_slice(S, A0, A1),
                            case (al_truthy(Ok) andalso (not (Nm =:= nil orelse Nm =:= []))) of
                                true -> {values, Nm, Off, true};
                                false -> {values, nil, 0, nil}
                            end
                    end
            end
    end.

%% Parse '<offset> <sym>' arguments from an XAO1 *_REL* directive.
% -spec xal_parse_rel_args(string(), integer(), integer()) -> any().
xal_parse_rel_args(S, P0, End) ->
    {values, A0, A1} = xal_next_tok(S, P0, End),
    case (A0 < 0) of
        true -> {values, 0, nil, nil};
        false ->
            {values, B0, B1} = xal_next_tok(S, A1, End),
            case (B0 < 0) of
                true -> {values, 0, nil, nil};
                false ->
                    {values, C0, _C1} = xal_next_tok(S, B1, End),
                    case (C0 >= 0) of
                        true -> {values, 0, nil, nil};
                        false ->
                            {values, Off, Ok} = xal_parse_int_slice(S, A0, A1),
                            Nm = xal_unesc_slice(S, B0, B1),
                            case (al_truthy(Ok) andalso (not (Nm =:= nil orelse Nm =:= []))) of
                                true -> {values, Off, Nm, true};
                                false -> {values, 0, nil, nil}
                            end
                    end
            end
    end.

%% Parse '<fn> <clo> <cstr> <arity>' arguments from an XAO1 EXPORT directive.
% -spec xal_parse_exp_args(string(), integer(), integer()) -> any().
xal_parse_exp_args(S, P0, End) ->
    {values, A0, A1} = xal_next_tok(S, P0, End),
    case (A0 < 0) of
        true -> {values, nil, nil};
        false ->
            {values, B0, B1} = xal_next_tok(S, A1, End),
            case (B0 < 0) of
                true -> {values, nil, nil};
                false ->
                    {values, C0, C1} = xal_next_tok(S, B1, End),
                    case (C0 < 0) of
                        true -> {values, nil, nil};
                        false ->
                            {values, D0, D1} = xal_next_tok(S, C1, End),
                            case (D0 < 0) of
                                true -> {values, nil, nil};
                                false ->
                                    {values, E0, _E1} = xal_next_tok(S, D1, End),
                                    case (E0 >= 0) of
                                        true -> {values, nil, nil};
                                        false ->
                                            {values, Ar, Ok} = xal_parse_int_slice(S, D0, D1),
                                            N1 = xal_unesc_slice(S, A0, A1),
                                            N2 = xal_unesc_slice(S, B0, B1),
                                            N3 = xal_unesc_slice(S, C0, C1),
                                            case (al_truthy(Ok) andalso
                                                (not (N1 =:= nil orelse N1 =:= [])) andalso
                                                (not (N2 =:= nil orelse N2 =:= [])) andalso
                                                (not (N3 =:= nil orelse N3 =:= []))) of
                                                true -> {values, al_vec([N1, N2, N3, Ar]), true};
                                                false -> {values, nil, nil}
                                            end
                                    end
                            end
                    end
            end
    end.

%% Parse '<clo> <cstr>' arguments from an XAO1 BTBL directive.
% -spec xal_parse_btbl_args(string(), integer(), integer()) -> any().
xal_parse_btbl_args(S, P0, End) ->
    {values, A0, A1} = xal_next_tok(S, P0, End),
    case (A0 < 0) of
        true -> {values, nil, nil};
        false ->
            {values, B0, B1} = xal_next_tok(S, A1, End),
            case (B0 < 0) of
                true -> {values, nil, nil};
                false ->
                    {values, C0, _C1} = xal_next_tok(S, B1, End),
                    case (C0 >= 0) of
                        true -> {values, nil, nil};
                        false ->
                            N1 = xal_unesc_slice(S, A0, A1),
                            N2 = xal_unesc_slice(S, B0, B1),
                            case ((not (N1 =:= nil orelse N1 =:= [])) andalso (not (N2 =:= nil orelse N2 =:= []))) of
                                true -> {values, [N1 | N2], true};
                                false -> {values, nil, nil}
                            end
                    end
            end
    end.

%% Validate '@cdata+<off>' and local CDATA_DEF symbol refs in parsed XAO1 EXPORT or BTBL entries against .cdata length.
% -spec xal_check_btbl_field_bounds(string(), xal_intmap(), integer(), integer(), string(), string()) -> any().
xal_check_btbl_field_bounds(Sym, Cmap, Clen, Need, ObjId, Tag) ->
    case ((al_len(Sym) >= 7) andalso al_truthy(string_eq_at(Sym, 0, "@cdata+"))) of
        true ->
            {values, Off, Ok} = xal_parse_int_slice(Sym, 7, al_len(Sym)),
            case (al_truthy(Ok) andalso (Off >= 0) andalso (al_wrap((Off + Need)) =< Clen)) of
                true -> nil;
                false -> ("Object " ++ (ObjId ++ (": " ++ (Tag ++ (" @cdata offset out of range: " ++ Sym)))))
            end;
        false ->
            Off_1 = maps:get(Sym, Cmap, nil),
            case ((not (Off_1 =:= nil orelse Off_1 =:= [])) andalso
                ((Off_1 < 0) orelse (al_wrap((Off_1 + Need)) > Clen))) of
                true -> ("Object " ++ (ObjId ++ (": " ++ (Tag ++ (" local symbol offset out of range: " ++ Sym)))));
                false -> nil
            end
    end.

%% Validate all parsed XAO1 EXPORT entries for in-bounds '@cdata+<off>' and local CDATA_DEF offsets before packing.
% -spec xal_check_exports_bounds(xal_veclist(), xal_intmap(), integer(), string()) -> any().
xal_check_exports_bounds(Exps, Cmap, Clen, ObjId) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> nil;
        false ->
            E = al_car(Exps),
            E1 = xal_check_btbl_field_bounds(al_at(E, 1), Cmap, Clen, 16, ObjId, "EXPORT"),
            case al_truthy(E1) of
                true -> E1;
                false ->
                    E2 = xal_check_btbl_field_bounds(al_at(E, 2), Cmap, Clen, 8, ObjId, "EXPORT"),
                    case al_truthy(E2) of
                        true -> E2;
                        false -> xal_check_exports_bounds(al_cdr(Exps), Cmap, Clen, ObjId)
                    end
            end
    end.

%% Validate all parsed XAO1 BTBL entries for in-bounds '@cdata+<off>' and local CDATA_DEF offsets before packing.
% -spec xal_check_btbl_bounds(list(xal_strpair()), xal_intmap(), integer(), string()) -> any().
xal_check_btbl_bounds(Btbl, Cmap, Clen, ObjId) ->
    case (Btbl =:= nil orelse Btbl =:= []) of
        true -> nil;
        false ->
            E = al_car(Btbl),
            E1 = xal_check_btbl_field_bounds(al_car(E), Cmap, Clen, 16, ObjId, "BTBL"),
            case al_truthy(E1) of
                true -> E1;
                false ->
                    E2 = xal_check_btbl_field_bounds(al_cdr(E), Cmap, Clen, 1, ObjId, "BTBL"),
                    case al_truthy(E2) of
                        true -> E2;
                        false -> xal_check_btbl_bounds(al_cdr(Btbl), Cmap, Clen, ObjId)
                    end
            end
    end.

%% Parse '<name> <u60-mask>' arguments from XAO1 UNIQ_* or CAP_* directives.
% -spec xal_parse_uniq_args(string(), integer(), integer()) -> any().
xal_parse_uniq_args(S, P0, End) ->
    {values, A0, A1} = xal_next_tok(S, P0, End),
    case (A0 < 0) of
        true -> {values, nil, 0, nil};
        false ->
            {values, B0, B1} = xal_next_tok(S, A1, End),
            case (B0 < 0) of
                true -> {values, nil, 0, nil};
                false ->
                    {values, C0, _C1} = xal_next_tok(S, B1, End),
                    case (C0 >= 0) of
                        true -> {values, nil, 0, nil};
                        false ->
                            {values, Um, Ok} = xal_parse_u60_slice(S, B0, B1),
                            Nm = xal_unesc_slice(S, A0, A1),
                            case (al_truthy(Ok) andalso (not (Nm =:= nil orelse Nm =:= []))) of
                                true -> {values, Nm, Um, true};
                                false -> {values, nil, 0, nil}
                            end
                    end
            end
    end.

%% Parse a strict 0/1 boolean flag argument from EFF_ESCAPE or PURE_IND_CALL directives.
% -spec xal_parse_flag_arg(string(), integer(), integer()) -> any().
xal_parse_flag_arg(S, P0, End) ->
    {values, A0, A1} = xal_next_tok(S, P0, End),
    case (A0 < 0) of
        true -> {values, nil, nil};
        false ->
            {values, B0, _B1} = xal_next_tok(S, A1, End),
            case (B0 >= 0) of
                true -> {values, nil, nil};
                false ->
                    {values, V, Ok} = xal_parse_int_slice(S, A0, A1),
                    case (al_truthy(Ok) andalso ((V =:= 0) orelse (V =:= 1))) of
                        true -> {values, (V =:= 1), true};
                        false -> {values, nil, nil}
                    end
            end
    end.

%% Parse state vec (30 slots):
%%  0:obj-id 1:init-sym 2:tlen 3:tb 4:tdefs 5:trels
%%  6:glen 7:gb 8:gdefs 9:mlen 10:mb 11:mdefs
%% 12:clen 13:cb 14:cdefs 15:crels 16:exps 17:uexp-map 18:uchk-map
%% 19:cexp-map 20:cchk-map 21:eff-escape 22:pure-ind-call
%% 23:is-a64 24:saw-a64-rel 25:saw-x64-rel 26:seen-arch
%% 27:btbl 28:user-text-end 29:seen-ute
%% Verify every section definition offset is within [0, sec-len] and below the 29-bit local-reloc limit.
% -spec xal_check_defs_bounds(list(xal_strintpair()), integer(), boolean(), string(), string()) -> any().
xal_check_defs_bounds(Defs, SecLen, DisallowEmpty, Kind, ObjId) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> nil;
        false ->
            D = al_car(Defs),
            Sym = al_car(D),
            Off = al_cdr(D),
            case ((Off < 0) orelse
                (Off > SecLen) orelse
                (Off >= 536870912) orelse
                (al_truthy(DisallowEmpty) andalso (SecLen =:= 0))) of
                true -> ("Object " ++ ObjId ++ ": " ++ Kind ++ " " ++ Sym ++ " offset " ++ al_str(Off) ++ " out of range");
                false -> xal_check_defs_bounds(al_cdr(Defs), SecLen, DisallowEmpty, Kind, ObjId)
            end
    end.

%% Validate section sizes, arch/reloc consistency, and def bounds, then build the packed XaoObject.
% -spec xal_xao1_finish(list(), boolean()) -> any().
xal_xao1_finish(St, SawEnd) ->
    ObjId = al_at(St, 0),
    InitSym = al_at(St, 1),
    Tlen = al_at(St, 2),
    Tb = al_at(St, 3),
    Glen = al_at(St, 6),
    Gb = al_at(St, 7),
    Mlen = al_at(St, 9),
    Mb = al_at(St, 10),
    Clen = al_at(St, 12),
    Cb = al_at(St, 13),
    IsA64 = al_at(St, 23),
    SawA64Rel = al_at(St, 24),
    SawX64Rel = al_at(St, 25),
    Tdefs = lists:reverse(al_at(St, 4)),
    Gdefs = lists:reverse(al_at(St, 8)),
    Mdefs = lists:reverse(al_at(St, 11)),
    Cdefs = lists:reverse(al_at(St, 14)),
    Exps = lists:reverse(al_at(St, 16)),
    Btbl = lists:reverse(al_at(St, 27)),
    Ute = al_at(St, 28),
    DefErr = case (ObjId =:= nil orelse ObjId =:= []) of
        true -> nil;
        false -> E1 = xal_check_defs_bounds(Tdefs, al_len(Tb), nil, "TEXT_DEF", ObjId),
        case al_truthy(E1) of
            true -> E1;
            false ->
                E2 = xal_check_defs_bounds(Gdefs, al_len(Gb), true, "GDATA_DEF", ObjId),
                case al_truthy(E2) of
                    true -> E2;
                    false ->
                        E3 = xal_check_defs_bounds(Mdefs, al_len(Mb), true, "MDATA_DEF", ObjId),
                        case al_truthy(E3) of
                            true -> E3;
                            false ->
                                E4 = xal_check_defs_bounds(Cdefs, al_len(Cb), true, "CDATA_DEF", ObjId),
                                case al_truthy(E4) of
                                    true -> E4;
                                    false ->
                                        Cmap = case ((Exps =:= nil orelse Exps =:= []) andalso (Btbl =:= nil orelse Btbl =:= [])) of
                                            true -> #{};
                                            false -> xal_build_cdata_off_map(Cdefs, #{})
                                        end,
                                        E5 = xal_check_exports_bounds(Exps, Cmap, al_len(Cb), ObjId),
                                        case al_truthy(E5) of
                                            true -> E5;
                                            false -> xal_check_btbl_bounds(Btbl, Cmap, al_len(Cb), ObjId)
                                        end
                                end
                        end
                end
        end
    end,
    case (ObjId =:= nil orelse ObjId =:= []) of
        true -> {values, nil, "Missing XAO1 header"};
        false -> case (SawEnd =:= nil orelse SawEnd =:= []) of
            true -> {values, nil, ("Object " ++ ObjId ++ ": missing END directive")};
            false -> case ((al_len(Tb) > 268435456) orelse
                (al_len(Gb) > 268435456) orelse
                (al_len(Mb) > 268435456) orelse
                (al_len(Cb) > 268435456)) of
                true -> {values, nil, ("Object " ++ ObjId ++ ": section exceeds 256 MiB limit")};
                false -> case ((Tlen >= 0) andalso (not (al_len(Tb) =:= Tlen))) of
                    true -> {values, nil, ("Object " ++ ObjId ++ ": TEXT_LEN mismatch")};
                    false -> case (al_truthy(IsA64) andalso (not ((al_len(Tb) band 3) =:= 0))) of
                        true -> {values, nil, ("Object " ++ ObjId ++ ": malformed AArch64 .text length (not a multiple of 4)")};
                        false -> case ((not (Ute =:= nil orelse Ute =:= [])) andalso
                            ((Ute < 0) orelse
                                (Ute > al_len(Tb)) orelse
                                (al_truthy(IsA64) andalso (not ((Ute band 3) =:= 0))))) of
                            true -> {values, nil, ("Object " ++ ObjId ++ ": malformed USER_TEXT_END")};
                            false -> case (al_truthy(IsA64) andalso al_truthy(SawX64Rel)) of
                                true -> {values, nil, ("Object " ++ ObjId ++ ": TEXT_REL32 not valid in ARCH aarch64 object")};
                                false -> case ((not al_truthy(IsA64)) andalso al_truthy(SawA64Rel)) of
                                    true -> {values, nil, ("Object " ++ ObjId ++ ": AArch64 text relocations require ARCH aarch64")};
                                    false -> case ((Glen >= 0) andalso (not (al_len(Gb) =:= Glen))) of
                                        true -> {values, nil, ("Object " ++ ObjId ++ ": GDATA_LEN mismatch")};
                                        false -> case ((Mlen >= 0) andalso (not (al_len(Mb) =:= Mlen))) of
                                            true -> {values, nil, ("Object " ++ ObjId ++ ": MDATA_LEN mismatch")};
                                            false -> case ((Clen >= 0) andalso (not (al_len(Cb) =:= Clen))) of
                                                true -> {values, nil, ("Object " ++ ObjId ++ ": CDATA_LEN mismatch")};
                                                false -> case al_truthy(DefErr) of
                                                    true -> {values, nil, DefErr};
                                                    false -> Obj0 = xal_build_obj_full(
                                                        ObjId,
                                                        InitSym,
                                                        nil,
                                                        Tb,
                                                        Tdefs,
                                                        lists:reverse(al_at(St, 5)),
                                                        Gb,
                                                        Gdefs,
                                                        Mb,
                                                        Mdefs,
                                                        Cb,
                                                        Cdefs,
                                                        lists:reverse(al_at(St, 15)),
                                                        Exps,
                                                        IsA64,
                                                        Btbl,
                                                        Ute
                                                    ),
                                                    Obj1 = al_put(al_put(al_put(al_put(al_put(al_put(Obj0, 16, xal_pack_u64_map(al_at(St, 17))), 17, xal_pack_u64_map(al_at(St, 18))), 18, xal_pack_u64_map(al_at(St, 19))), 19, xal_pack_u64_map(al_at(St, 20))), 20, al_at(St, 21)), 21, al_at(St, 22)),
                                                    {values, Obj1, nil}
                                                end
                                            end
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

%% Check that a parsed XAO1 *_LEN value succeeded and lies within [0, 256 MiB].
% -spec xal_xao1_sec_len_ok(integer(), boolean()) -> boolean().
xal_xao1_sec_len_ok(V, Ok) ->
    case al_truthy(Ok) of true -> ((V >= 0) andalso (V =< 268435456)); false -> nil end.

%% Parse and alignment-check an AArch64 relocation line, packing (kind<<29 | off) into parse state.
% -spec xal_parse_a64_rel_line(string(), integer(), integer(), integer(), list(), integer(), string()) -> any().
xal_parse_a64_rel_line(Text, R0, L1, Lineno, St, Kind, Tag) ->
    {values, Off, Sym, Ok} = xal_parse_rel_args(Text, R0, L1),
    case (al_truthy(Ok) andalso
        (Off >= 0) andalso
        (Off < 536870912) andalso
        ((Kind =:= 3) orelse ((Off band 3) =:= 0))) of
        true ->
            Packed = (al_wrap((Kind bsl 29)) bor Off),
            St1 = al_put(St, 5, [[Packed | Sym] | al_at(St, 5)]),
            {values, al_put(St1, 24, true), nil, nil};
        false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed " ++ Tag)}
    end.

%% Dispatch and parse a single non-empty XAO1 directive line into the 30-slot parser state vector.
% -spec xal_xao1_line(string(), integer(), integer(), integer(), list()) -> any().
xal_xao1_line(Text, L0, L1, Lineno, St) ->
    {values, K0, K1} = xal_next_tok(Text, L0, L1),
    Tag = al_sub(Text, K0, K1),
    R0 = xal_skip_ws_l(Text, K1, L1),
    case (Tag =:= "TEXT_REL32") of
        true -> {values, Off, Sym, Ok} = xal_parse_rel_args(Text, R0, L1),
        case al_truthy(Ok) of
            true -> {values, al_put(al_put(St, 5, [[Off | Sym] | al_at(St, 5)]), 25, true), nil, nil};
            false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed TEXT_REL32")}
        end;
        false -> case (Tag =:= "TEXT_REL_A64_CALL26") of
            true -> xal_parse_a64_rel_line(Text, R0, L1, Lineno, St, 0, Tag);
            false -> case (Tag =:= "TEXT_REL_A64_JUMP26") of
                true -> xal_parse_a64_rel_line(Text, R0, L1, Lineno, St, 1, Tag);
                false -> case (Tag =:= "TEXT_REL_A64_ADR21") of
                    true -> xal_parse_a64_rel_line(Text, R0, L1, Lineno, St, 2, Tag);
                    false -> case (Tag =:= "TEXT_REL_A64_ABS64") of
                        true -> xal_parse_a64_rel_line(Text, R0, L1, Lineno, St, 3, Tag);
                        false -> case (Tag =:= "ARCH") of
                            true -> case al_truthy(al_at(St, 26)) of
                                true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": Duplicate ARCH directive in XAO1")};
                                false ->
                                    {values, A0, A1} = xal_next_tok(Text, R0, L1),
                                    case (A0 < 0) of
                                        true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": missing ARCH value")};
                                        false ->
                                            {values, B0, _B1} = xal_next_tok(Text, A1, L1),
                                            case (B0 >= 0) of
                                                true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed ARCH")};
                                                false ->
                                                    Arch = al_sub(Text, A0, A1),
                                                    St1 = al_put(St, 26, true),
                                                    case (Arch =:= "aarch64") of
                                                        true -> {values, al_put(St1, 23, true), nil, nil};
                                                        false -> case (Arch =:= "x86_64") of
                                                            true -> {values, al_put(St1, 23, nil), nil, nil};
                                                            false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": unknown ARCH " ++ Arch)}
                                                        end
                                                    end
                                            end
                                    end
                            end;
                            false -> case (Tag =:= "TEXT_DEF") of
                                true -> {values, Sym_1, Off_1, Ok_1} = xal_parse_def_args(Text, R0, L1),
                                case al_truthy(Ok_1) of
                                    true -> {values, al_put(St, 4, [[Sym_1 | Off_1] | al_at(St, 4)]), nil, nil};
                                    false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed TEXT_DEF")}
                                end;
                                false -> case (Tag =:= "CDATA_DEF") of
                                    true -> {values, Sym_2, Off_2, Ok_2} = xal_parse_def_args(Text, R0, L1),
                                    case al_truthy(Ok_2) of
                                        true -> {values, al_put(St, 14, [[Sym_2 | Off_2] | al_at(St, 14)]), nil, nil};
                                        false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed CDATA_DEF")}
                                    end;
                                    false -> case (Tag =:= "CDATA_REL64") of
                                        true -> {values, Off_3, Sym_3, Ok_3} = xal_parse_rel_args(Text, R0, L1),
                                        case al_truthy(Ok_3) of
                                            true -> {values, al_put(St, 15, [[Off_3 | Sym_3] | al_at(St, 15)]), nil, nil};
                                            false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed CDATA_REL64")}
                                        end;
                                        false -> case (Tag =:= "GDATA_DEF") of
                                            true -> {values, Sym_4, Off_4, Ok_4} = xal_parse_def_args(Text, R0, L1),
                                            case al_truthy(Ok_4) of
                                                true -> {values, al_put(St, 8, [[Sym_4 | Off_4] | al_at(St, 8)]), nil, nil};
                                                false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed GDATA_DEF")}
                                            end;
                                            false -> case (Tag =:= "MDATA_DEF") of
                                                true -> {values, Sym_5, Off_5, Ok_5} = xal_parse_def_args(Text, R0, L1),
                                                case al_truthy(Ok_5) of
                                                    true -> {values, al_put(St, 11, [[Sym_5 | Off_5] | al_at(St, 11)]), nil, nil};
                                                    false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed MDATA_DEF")}
                                                end;
                                                false -> case (Tag =:= "EXPORT") of
                                                    true -> {values, Exp, Ok_6} = xal_parse_exp_args(Text, R0, L1),
                                                    case al_truthy(Ok_6) of
                                                        true -> {values, al_put(St, 16, [Exp | al_at(St, 16)]), nil, nil};
                                                        false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed EXPORT")}
                                                    end;
                                                    false -> case (Tag =:= "BTBL") of
                                                        true -> {values, Bt, Ok_7} = xal_parse_btbl_args(Text, R0, L1),
                                                        case al_truthy(Ok_7) of
                                                            true -> {values, al_put(St, 27, [Bt | al_at(St, 27)]), nil, nil};
                                                            false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed BTBL")}
                                                        end;
                                                        false -> case (Tag =:= "USER_TEXT_END") of
                                                            true -> case al_truthy(al_at(St, 29)) of
                                                                true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": Duplicate USER_TEXT_END directive in XAO1")};
                                                                false ->
                                                                    {values, A0_1, A1_1} = xal_next_tok(Text, R0, L1),
                                                                    case (A0_1 < 0) of
                                                                        true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": missing USER_TEXT_END value")};
                                                                        false ->
                                                                            {values, B0_1, _B1_1} = xal_next_tok(Text, A1_1, L1),
                                                                            case (B0_1 >= 0) of
                                                                                true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed USER_TEXT_END")};
                                                                                false ->
                                                                                    {values, V, Ok_8} = xal_parse_int_slice(Text, A0_1, A1_1),
                                                                                    case al_truthy(xal_xao1_sec_len_ok(V, Ok_8)) of
                                                                                        true -> {values, al_put(al_put(St, 28, V), 29, true), nil, nil};
                                                                                        false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": bad USER_TEXT_END")}
                                                                                    end
                                                                            end
                                                                    end
                                                            end;
                                                            false -> case (Tag =:= "UNIQ_EXPORT") of
                                                                true -> {values, Nm, Um, Ok_9} = xal_parse_uniq_args(Text, R0, L1),
                                                                case al_truthy(Ok_9) of
                                                                    true ->
                                                                        {values, case (Um > 0) of
    true -> al_put(St, 17, al_put(al_at(St, 17), string:lowercase(Nm), Um));
    false -> St
end, nil, nil};
                                                                    false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed UNIQ_EXPORT")}
                                                                end;
                                                                false -> case (Tag =:= "UNIQ_CHECKED") of
                                                                    true -> {values, Nm_1, Um_1, Ok_10} = xal_parse_uniq_args(Text, R0, L1),
                                                                    case al_truthy(Ok_10) of
                                                                        true -> {values, al_put(St, 18, al_put(al_at(St, 18), string:lowercase(Nm_1), Um_1)), nil, nil};
                                                                        false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed UNIQ_CHECKED")}
                                                                    end;
                                                                    false -> case (Tag =:= "CAP_EXPORT") of
                                                                        true -> {values, Nm_2, Cm, Ok_11} = xal_parse_uniq_args(Text, R0, L1),
                                                                        case al_truthy(Ok_11) of
                                                                            true ->
                                                                                {values, case (Cm > 0) of
    true -> al_put(St, 19, al_put(al_at(St, 19), string:lowercase(Nm_2), Cm));
    false -> St
end, nil, nil};
                                                                            false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed CAP_EXPORT")}
                                                                        end;
                                                                        false -> case (Tag =:= "CAP_CHECKED") of
                                                                            true -> {values, Nm_3, Cm_1, Ok_12} = xal_parse_uniq_args(Text, R0, L1),
                                                                            case al_truthy(Ok_12) of
                                                                                true -> {values, al_put(St, 20, al_put(al_at(St, 20), string:lowercase(Nm_3), Cm_1)), nil, nil};
                                                                                false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed CAP_CHECKED")}
                                                                            end;
                                                                            false -> case (Tag =:= "EFF_ESCAPE") of
                                                                                true -> {values, Flg, Ok_13} = xal_parse_flag_arg(Text, R0, L1),
                                                                                case al_truthy(Ok_13) of
                                                                                    true -> {values, al_put(St, 21, Flg), nil, nil};
                                                                                    false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed EFF_ESCAPE")}
                                                                                end;
                                                                                false -> case (Tag =:= "PURE_IND_CALL") of
                                                                                    true -> {values, Flg_1, Ok_14} = xal_parse_flag_arg(Text, R0, L1),
                                                                                    case al_truthy(Ok_14) of
                                                                                        true -> {values, al_put(St, 22, Flg_1), nil, nil};
                                                                                        false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": malformed PURE_IND_CALL")}
                                                                                    end;
                                                                                    false -> case (Tag =:= "END") of
                                                                                        true -> {values, St, true, nil};
                                                                                        false -> case (Tag =:= "XAO1") of
                                                                                            true -> case (R0 >= L1) of
                                                                                                true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": XAO1 missing obj_id")};
                                                                                                false -> {values, al_put(St, 0, al_sub(Text, R0, L1)), nil, nil}
                                                                                            end;
                                                                                            false -> case (Tag =:= "INIT") of
                                                                                                true -> V_1 = case (R0 >= L1) of
                                                                                                    true -> "";
                                                                                                    false -> al_sub(Text, R0, L1)
                                                                                                end,
                                                                                                {values, al_put(St, 1, case ((V_1 =:= "") orelse (V_1 =:= "NONE")) of
    true -> nil;
    false -> V_1
end), nil, nil};
                                                                                                false -> case (Tag =:= "TEXT_LEN") of
                                                                                                    true -> {values, V_2, Ok_15} = xal_parse_int_slice(Text, R0, L1),
                                                                                                    case al_truthy(xal_xao1_sec_len_ok(V_2, Ok_15)) of
                                                                                                        true -> {values, al_put(St, 2, V_2), nil, nil};
                                                                                                        false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": bad TEXT_LEN")}
                                                                                                    end;
                                                                                                    false -> case (Tag =:= "TEXT_HEX") of
                                                                                                        true -> case (al_wrap((L1 - R0)) > 536870912) of
                                                                                                            true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": TEXT_HEX exceeds 256 MiB limit")};
                                                                                                            false ->
                                                                                                                {values, B, Err} = xal_hex_decode(Text, R0, L1),
                                                                                                                case al_truthy(Err) of
                                                                                                                    true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": " ++ Err)};
                                                                                                                    false -> {values, al_put(St, 3, B), nil, nil}
                                                                                                                end
                                                                                                        end;
                                                                                                        false -> case (Tag =:= "GDATA_LEN") of
                                                                                                            true -> {values, V_3, Ok_16} = xal_parse_int_slice(Text, R0, L1),
                                                                                                            case al_truthy(xal_xao1_sec_len_ok(V_3, Ok_16)) of
                                                                                                                true -> {values, al_put(St, 6, V_3), nil, nil};
                                                                                                                false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": bad GDATA_LEN")}
                                                                                                            end;
                                                                                                            false -> case (Tag =:= "GDATA_HEX") of
                                                                                                                true -> case (al_wrap((L1 - R0)) > 536870912) of
                                                                                                                    true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": GDATA_HEX exceeds 256 MiB limit")};
                                                                                                                    false ->
                                                                                                                        {values, B_1, Err_1} = xal_hex_decode(Text, R0, L1),
                                                                                                                        case al_truthy(Err_1) of
                                                                                                                            true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": " ++ Err_1)};
                                                                                                                            false -> {values, al_put(St, 7, B_1), nil, nil}
                                                                                                                        end
                                                                                                                end;
                                                                                                                false -> case (Tag =:= "MDATA_LEN") of
                                                                                                                    true -> {values, V_4, Ok_17} = xal_parse_int_slice(Text, R0, L1),
                                                                                                                    case al_truthy(xal_xao1_sec_len_ok(V_4, Ok_17)) of
                                                                                                                        true -> {values, al_put(St, 9, V_4), nil, nil};
                                                                                                                        false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": bad MDATA_LEN")}
                                                                                                                    end;
                                                                                                                    false -> case (Tag =:= "MDATA_HEX") of
                                                                                                                        true -> case (al_wrap((L1 - R0)) > 536870912) of
                                                                                                                            true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": MDATA_HEX exceeds 256 MiB limit")};
                                                                                                                            false ->
                                                                                                                                {values, B_2, Err_2} = xal_hex_decode(Text, R0, L1),
                                                                                                                                case al_truthy(Err_2) of
                                                                                                                                    true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": " ++ Err_2)};
                                                                                                                                    false -> {values, al_put(St, 10, B_2), nil, nil}
                                                                                                                                end
                                                                                                                        end;
                                                                                                                        false -> case (Tag =:= "CDATA_LEN") of
                                                                                                                            true -> {values, V_5, Ok_18} = xal_parse_int_slice(Text, R0, L1),
                                                                                                                            case al_truthy(xal_xao1_sec_len_ok(V_5, Ok_18)) of
                                                                                                                                true -> {values, al_put(St, 12, V_5), nil, nil};
                                                                                                                                false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": bad CDATA_LEN")}
                                                                                                                            end;
                                                                                                                            false -> case (Tag =:= "CDATA_HEX") of
                                                                                                                                true -> case (al_wrap((L1 - R0)) > 536870912) of
                                                                                                                                    true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": CDATA_HEX exceeds 256 MiB limit")};
                                                                                                                                    false ->
                                                                                                                                        {values, B_3, Err_3} = xal_hex_decode(Text, R0, L1),
                                                                                                                                        case al_truthy(Err_3) of
                                                                                                                                            true -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": " ++ Err_3)};
                                                                                                                                            false -> {values, al_put(St, 13, B_3), nil, nil}
                                                                                                                                        end
                                                                                                                                end;
                                                                                                                                false -> {values, nil, nil, ("Line " ++ al_str(Lineno) ++ ": unknown XAO1 directive " ++ Tag)}
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Stream through XAO1 text line by line without copying lines until END or EOF.
% -spec xal_parse_xao1_loop(string(), integer(), integer(), integer(), list()) -> any().
xal_parse_xao1_loop(Text, Pos, N, Lineno, St) ->
    case (Pos >= N) of
        true -> xal_xao1_finish(St, nil);
        false ->
            Nl = bytes_find_byte(Text, Pos, 10),
            RawEnd = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Nxt = case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end,
            L0 = xal_skip_ws_l(Text, Pos, RawEnd),
            L1 = xal_trim_ws_r(Text, L0, RawEnd),
            case (L0 >= L1) of
                true -> xal_parse_xao1_loop(Text, Nxt, N, al_wrap((Lineno + 1)), St);
                false ->
                    {values, St2, Done, Err} = xal_xao1_line(Text, L0, L1, Lineno, St),
                    case al_truthy(Err) of
                        true -> {values, nil, Err};
                        false -> case al_truthy(Done) of
                            true -> xal_xao1_finish(St2, true);
                            false -> xal_parse_xao1_loop(Text, Nxt, N, al_wrap((Lineno + 1)), St2)
                        end
                    end
            end
    end.

%% Parse XAO1 ASCII compiler output inside a temporary arena into a packed XaoObject.
% -spec xal_parse_xao1(string()) -> any().
xal_parse_xao1(Text) ->
    R = begin
        % with-arena
        {values, Obj, Err} = xal_parse_xao1_loop(
            Text,
            0,
            al_len(Text),
            1,
            al_vec([
                nil,
                nil,
                -1,
                "",
                nil,
                nil,
                -1,
                "",
                nil,
                -1,
                "",
                nil,
                -1,
                "",
                nil,
                nil,
                nil,
                #{},
                #{},
                #{},
                #{},
                nil,
                nil,
                nil,
                nil,
                nil,
                nil,
                nil,
                nil,
                nil
            ])
        ),
        al_vec([Obj, Err])
    end,
    {values, al_at(R, 0), al_at(R, 1)}.

%% Check whether a byte is Lisp whitespace recognized by the signature scanner (matches parse-lisp).
% -spec xal_is_lisp_ws(integer()) -> boolean().
xal_is_lisp_ws(C) ->
    ((C =:= 32) orelse (C =:= 10) orelse (C =:= 9) orelse (C =:= 13)).

%% Check whether a byte delimits a Lisp atom token in the signature scanner.
% -spec xal_is_lisp_delim(integer()) -> boolean().
xal_is_lisp_delim(C) ->
    case xal_is_lisp_ws(C) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((C =:= 40) orelse
                (C =:= 41) orelse
                (C =:= 34) orelse
                (C =:= 39) orelse
                (C =:= 59) orelse
                (C =:= 44) orelse
                (C =:= 96))
    end.

%% Skip a double-quoted Lisp string literal while respecting backslash escapes.
% -spec xal_skip_lisp_str(string(), integer(), integer()) -> integer().
xal_skip_lisp_str(S, I, N) ->
    case (I >= N) of
        true -> N;
        false ->
            C = al_at(S, I),
            case (C =:= 34) of
                true -> al_wrap((I + 1));
                false -> case (C =:= 92) of
                    true -> xal_skip_lisp_str(S, al_wrap((I + 2)), N);
                    false -> xal_skip_lisp_str(S, al_wrap((I + 1)), N)
                end
            end
    end.

%% |...| symbol token (only at a token start, like the compiler's reader): runs to the matching unescaped `|`
%% (backslash escapes the next byte); an unterminated one runs to the end of the text.
% -spec xal_skip_bar_sym(string(), integer(), integer()) -> integer().
xal_skip_bar_sym(S, I, N) ->
    case (I >= N) of
        true -> N;
        false ->
            C = al_at(S, I),
            case (C =:= 124) of
                true -> al_wrap((I + 1));
                false -> case (C =:= 92) of
                    true -> xal_skip_bar_sym(S, al_wrap((I + 2)), N);
                    false -> xal_skip_bar_sym(S, al_wrap((I + 1)), N)
                end
            end
    end.

%% Symbol name of a |...| token, decoded by the compiler's own reader (case folding and escapes included).
%% An unreadable token (unterminated) keeps its raw text.
% -spec xal_bar_name(string()) -> string().
xal_bar_name(Raw) ->
    R = al_try_parse_lisp(Raw),
    case ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1)) andalso is_atom(al_car(al_at(R, 1)))) of
        true -> al_str(al_car(al_at(R, 1)));
        false -> Raw
    end.

%% Scan to the end of a Lisp atom and track whether any uppercase ASCII letter requires downcasing.
% -spec xal_scan_lisp_atom(string(), integer(), integer(), boolean()) -> any().
xal_scan_lisp_atom(S, I, N, HasUp) ->
    case (I >= N) of
        true -> {values, I, HasUp};
        false ->
            C = al_at(S, I),
            case al_truthy(xal_is_lisp_delim(C)) of
                true -> {values, I, HasUp};
                false ->
                    xal_scan_lisp_atom(
                        S,
                        al_wrap((I + 1)),
                        N,
                        case HasUp of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                ((C >= 65) andalso (C =< 90))
                        end
                    )
            end
    end.

%% Map a capability name string (io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, dyn) to its bitmask.
% -spec xal_cap_name_mask(string()) -> integer().
xal_cap_name_mask(C) ->
    case (C =:= "io") of
        true -> 1;
        false -> case (C =:= "fs-ro") of
            true -> 2;
            false -> case (C =:= "fs-rw") of
                true -> 4;
                false -> case (C =:= "fs") of
                    true -> 6;
                    false -> case (C =:= "net") of
                        true -> 8;
                        false -> case (C =:= "exec") of
                            true -> 16;
                            false -> case (C =:= "actors") of
                                true -> 32;
                                false -> case (C =:= "jit") of
                                    true -> 64;
                                    false -> case (C =:= "try") of
                                        true -> 128;
                                        false -> case (C =:= "dyn") of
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
        end
    end.

%% Convert a '!cap' token into its capability bitmask, or 0 if not a capability annotation.
% -spec xal_cap_tok_mask(string()) -> integer().
xal_cap_tok_mask(Tok) ->
    N = al_len(Tok),
    case ((N >= 2) andalso (al_at(Tok, 0) =:= 33)) of
        true -> xal_cap_name_mask(al_sub(Tok, 1, N));
        false -> 0
    end.

%% Store a positive uniqueness/capability bitmask for name, deleting any stale zero entry.
% -spec xal_put_nonzero_mask(xal_intmap(), string(), integer()) -> xal_intmap().
xal_put_nonzero_mask(Mp, Nm, Mask) ->
    case (Mask > 0) of
        true -> al_put(Mp, Nm, Mask);
        false -> case maps:is_key(Nm, Mp) of
            true -> maps:remove(Nm, Mp);
            false -> Mp
        end
    end.

%% Record a top-level public or private defun signature and its uniqueness/capability masks.
% -spec xal_rec_defun(list(), integer(), integer(), xal_intmap(), xal_intmap(), list(xal_strintpair()), list()) -> any().
xal_rec_defun(Meta, Umask, Cmask, Defuns, Ldefuns, TopOrd, Mst) ->
    Kind = al_at(Meta, 0),
    Name = al_at(Meta, 1),
    Pc = al_at(Meta, 2),
    case (Kind =:= 1) of
        true ->
            Uq1 = xal_put_nonzero_mask(al_at(Mst, 9), Name, Umask),
            Cp1 = xal_put_nonzero_mask(al_at(Mst, 11), Name, Cmask),
            {values, al_put(Defuns, Name, Pc), Ldefuns, [[Name | Pc] | TopOrd], al_put(al_put(Mst, 9, Uq1), 11, Cp1)};
        false -> {values, Defuns, al_put(Ldefuns, Name, Pc), TopOrd, Mst}
    end.

%% Qualify module-local definitions as '<mod>/<name>' and promote exported defs to public signatures.
% -spec xal_finalize_mod_defs_loop(string(), xal_strset(), xal_veclist(), xal_intmap(), xal_intmap(), list(xal_strintpair()), xal_intmap(), xal_intmap()) -> any().
xal_finalize_mod_defs_loop(CurMod, Mexp, Mdefs, Defuns, Ldefuns, TopOrd, Uniqs, Caps) ->
    case (Mdefs =:= nil orelse Mdefs =:= []) of
        true -> {values, Defuns, Ldefuns, TopOrd, Uniqs, Caps};
        false ->
            Ent = al_car(Mdefs),
            Kind = al_at(Ent, 0),
            Raw = al_at(Ent, 1),
            Ar = al_at(Ent, 2),
            Umask = al_at(Ent, 3),
            Cmask = al_at(Ent, 4),
            Mangled = (CurMod ++ "/" ++ Raw),
            IsExp = (maps:is_key(Raw, Mexp) orelse maps:is_key("*", Mexp) orelse maps:is_key(":all", Mexp)),
            case ((Kind =:= 1) andalso al_truthy(IsExp)) of
                true ->
                    xal_finalize_mod_defs_loop(
                        CurMod,
                        Mexp,
                        al_cdr(Mdefs),
                        al_put(Defuns, Mangled, Ar),
                        Ldefuns,
                        [[Mangled | Ar] | TopOrd],
                        xal_put_nonzero_mask(Uniqs, Mangled, Umask),
                        xal_put_nonzero_mask(Caps, Mangled, Cmask)
                    );
                false ->
                    xal_finalize_mod_defs_loop(
                        CurMod,
                        Mexp,
                        al_cdr(Mdefs),
                        Defuns,
                        al_put(Ldefuns, Mangled, Ar),
                        TopOrd,
                        Uniqs,
                        Caps
                    )
            end
    end.

%% Build a set of raw unqualified function names defined inside the current (module ...) block.
% -spec xal_mdefs_raw_map(xal_veclist(), xal_uniqstrset()) -> xal_uniqstrset().
xal_mdefs_raw_map(Mdefs, Acc) ->
    case (Mdefs =:= nil orelse Mdefs =:= []) of
        true -> Acc;
        false -> xal_mdefs_raw_map(al_cdr(Mdefs), al_put(Acc, al_at(al_car(Mdefs), 1), true))
    end.

%% Propagate unresolved module-body symbol references to top-level refs after excluding module-local defs.
% -spec xal_flush_mod_refs_loop(xal_strlist(), xal_strset(), xal_strset()) -> xal_strset().
xal_flush_mod_refs_loop(Ks, Mraw, Tr) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Tr;
        false ->
            K = al_car(Ks),
            xal_flush_mod_refs_loop(
                al_cdr(Ks),
                Mraw,
                case maps:is_key(K, Mraw) of
                    true -> Tr;
                    false -> al_put(Tr, K, true)
                end
            )
    end.

%% Flush deferred symbol references recorded inside a closed (module ...) block into unit-level references.
% -spec xal_flush_mod_refs(list()) -> xal_strset().
xal_flush_mod_refs(Mst) ->
    Mrefs = al_at(Mst, 13),
    case (al_len(Mrefs) =:= 0) of
        true -> al_at(Mst, 12);
        false -> xal_flush_mod_refs_loop(maps:keys(Mrefs), xal_mdefs_raw_map(al_at(Mst, 2), #{}), al_at(Mst, 12))
    end.

%% Record a parsed defun signature either at file scope or inside the active (module ...) accumulator.
% -spec xal_rec_form_def(integer(), string(), integer(), integer(), integer(), list(), xal_intmap(), xal_intmap(), list(xal_strintpair())) -> any().
xal_rec_form_def(Kind, Name, Pc, Umask, Cmask, Mst, Defuns, Ldefuns, TopOrd) ->
    CurMod = al_at(Mst, 0),
    Mst0 = al_put(al_put(al_put(Mst, 7, 0), 8, 0), 10, 0),
    case (al_len(CurMod) =:= 0) of
        true -> xal_rec_defun(al_vec([Kind, Name, Pc]), Umask, Cmask, Defuns, Ldefuns, TopOrd, Mst0);
        false ->
            Nm2 = al_put(al_put(Mst0, 2, [al_vec([Kind, Name, Pc, Umask, Cmask]) | al_at(Mst0, 2)]), 3, al_put(al_at(Mst0, 3), Name, true)),
            {values, Defuns, Ldefuns, TopOrd, Nm2}
    end.

%% Append a length-prefixed token to the structural declaration fingerprint stream for cache invalidation.
% -spec xal_push_decl_tok(list(), string()) -> list().
xal_push_decl_tok(Mst, Tok) ->
    Acc = al_at(Mst, 6),
    al_put(Mst, 6, [Tok | [bytes_u32(al_len(Tok)) | Acc]]).

%% Append sorted '<pfx><name>:<mask>' tokens into the declaration hash stream so mask changes invalidate caches.
% -spec xal_push_mask_decls_loop(string(), xal_strlist(), xal_intmap(), xal_strlist()) -> xal_strlist().
xal_push_mask_decls_loop(Pfx, Keys, Mp, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            Tok = (Pfx ++ K ++ ":" ++ al_str(al_map_get_or(Mp, K, 0))),
            xal_push_mask_decls_loop(Pfx, al_cdr(Keys), Mp, [Tok | [bytes_u32(al_len(Tok)) | Acc]])
    end.

%% Mark the start of a structural top-level declaration (macro/struct/data/import/export) in the fingerprint stream.
% -spec xal_decl_start(list(), string()) -> list().
xal_decl_start(Mst, Kind) ->
    CurMod = al_at(Mst, 0),
    xal_push_decl_tok(xal_push_decl_tok(Mst, ("@" ++ CurMod)), ("(" ++ Kind)).

%% Append sorted uniqueness and capability mask tokens to the declaration stream and return its SHA-256 hash.
% -spec xal_finish_scan_decls(xal_intmap(), xal_intmap(), list()) -> string().
xal_finish_scan_decls(U2, C2, Mst) ->
    Ukeys = maps:keys(U2),
    Drev1 = case (Ukeys =:= nil orelse Ukeys =:= []) of
        true -> al_at(Mst, 6);
        false -> xal_push_mask_decls_loop("!u:", xal_sort_str_list(Ukeys), U2, al_at(Mst, 6))
    end,
    Ckeys = maps:keys(C2),
    Drev2 = case (Ckeys =:= nil orelse Ckeys =:= []) of
        true -> Drev1;
        false -> xal_push_mask_decls_loop("!c:", xal_sort_str_list(Ckeys), C2, Drev1)
    end,
    case (Drev2 =:= nil orelse Drev2 =:= []) of
        true -> "";
        false -> xal_hash16(bytes_concat(lists:reverse(Drev2)))
    end.

%% Check whether the signature scanner state is currently inspecting a defun's return-type or capability header.
% -spec xal_scan_in_hdr_p(integer()) -> boolean().
xal_scan_in_hdr_p(Hst) ->
    ((Hst =:= 9) orelse (Hst =:= 10) orelse (Hst =:= 12) orelse (Hst =:= 13) orelse (Hst =:= 14)).

%% Single-pass tail-recursive Lisp scanner collecting defun arities, module exports, imports, refs, decl hashes, and !unique/cap masks.
% -spec xal_scan_loop(string(), integer(), integer(), integer(), boolean(), integer(), integer(), string(), integer(), xal_intmap(), xal_intmap(), list(xal_strintpair()), xal_uniqstrset(), list()) -> list().
xal_scan_loop(S, I, N, Depth, Tq, Hst, Hkind, Hname, Pc, Defuns, Ldefuns, TopOrd, Refs, Mst) ->
    CurMod = al_at(Mst, 0),
    InMod = (not (al_len(CurMod) =:= 0)),
    Bdepth = case al_truthy(InMod) of
        true -> 1;
        false -> 0
    end,
    case (I >= N) of
        true ->
            case al_truthy(InMod) of
                true ->
                    {values, D2, Ld2, To2, U2, C2} = xal_finalize_mod_defs_loop(
                        CurMod,
                        al_at(Mst, 1),
                        lists:reverse(al_at(Mst, 2)),
                        Defuns,
                        Ldefuns,
                        TopOrd,
                        al_at(Mst, 9),
                        al_at(Mst, 11)
                    ),
                    Dh16 = xal_finish_scan_decls(U2, C2, Mst),
                    Tr2 = xal_flush_mod_refs(Mst),
                    al_vec([
                        D2,
                        Ld2,
                        lists:reverse(To2),
                        Refs,
                        al_at(Mst, 4),
                        al_at(Mst, 5),
                        al_at(Mst, 3),
                        Dh16,
                        U2,
                        C2,
                        Tr2
                    ]);
                false ->
                    U2_1 = al_at(Mst, 9),
                    C2_1 = al_at(Mst, 11),
                    Dh16_1 = xal_finish_scan_decls(U2_1, C2_1, Mst),
                    al_vec([
                        Defuns,
                        Ldefuns,
                        lists:reverse(TopOrd),
                        Refs,
                        al_at(Mst, 4),
                        al_at(Mst, 5),
                        al_at(Mst, 3),
                        Dh16_1,
                        U2_1,
                        C2_1,
                        al_at(Mst, 12)
                    ])
            end;
        false ->
            C = al_at(S, I),
            case ((C =:= 32) orelse (C =:= 10) orelse (C =:= 9) orelse (C =:= 13)) of
                true -> xal_scan_loop(
                    S,
                    bytes_skip_ws(S, al_wrap((I + 1))),
                    N,
                    Depth,
                    Tq,
                    Hst,
                    Hkind,
                    Hname,
                    Pc,
                    Defuns,
                    Ldefuns,
                    TopOrd,
                    Refs,
                    Mst
                );
                false -> case (C =:= 59) of
                    true -> Nl = bytes_find_byte(S, al_wrap((I + 1)), 10),
                    Ni = case (Nl < 0) of
                        true -> N;
                        false -> al_wrap((Nl + 1))
                    end,
                    xal_scan_loop(S, Ni, N, Depth, Tq, Hst, Hkind, Hname, Pc, Defuns, Ldefuns, TopOrd, Refs, Mst);
                    false -> case (C =:= 34) of
                        true -> Ni_1 = xal_skip_lisp_str(S, al_wrap((I + 1)), N),
                        case (Depth =:= Bdepth) of
                            true -> xal_scan_loop(S, Ni_1, N, Depth, nil, 0, 0, "", 0, Defuns, Ldefuns, TopOrd, Refs, Mst);
                            false -> case al_truthy(xal_scan_in_hdr_p(Hst)) of
                                true -> {values, D2_1, Ld2_1, To2_1, Nmst} = xal_rec_form_def(
                                    Hkind,
                                    Hname,
                                    Pc,
                                    al_at(Mst, 7),
                                    case (Hst =:= 14) of
                                        true -> al_at(Mst, 10);
                                        false -> 0
                                    end,
                                    Mst,
                                    Defuns,
                                    Ldefuns,
                                    TopOrd
                                ),
                                xal_scan_loop(S, Ni_1, N, Depth, nil, 0, 0, "", 0, D2_1, Ld2_1, To2_1, Refs, Nmst);
                                false -> Nmst0 = case ((Hst =:= 8) orelse (Hst =:= 7)) of
                                    true -> xal_push_decl_tok(Mst, al_sub(S, I, Ni_1));
                                    false -> Mst
                                end,
                                Nmst_1 = case ((Hst =:= 4) andalso (Depth =:= al_wrap((Bdepth + 3)))) of
                                    true ->
                                        Ptok = al_at(Nmst0, 8),
                                        K = al_wrap((Pc - 1)),
                                        IsBang = ((Ptok =:= 1) andalso
                                            (al_wrap((Ni_1 - I)) >= 4) andalso
                                            (al_at(S, al_wrap((I + 1))) =:= 33) andalso
                                            (K >= 0) andalso
                                            (K < 60)),
                                        Um0 = al_at(Nmst0, 7),
                                        Um1 = case (al_truthy(IsBang) andalso ((Um0 band al_wrap((1 bsl K))) =:= 0)) of
                                            true -> (Um0 bor al_wrap((1 bsl K)));
                                            false -> Um0
                                        end,
                                        al_put(al_put(Nmst0, 7, Um1), 8, al_wrap((Ptok + 1)));
                                    false -> Nmst0
                                end,
                                Nhst = case ((Hst =:= 4) orelse (Hst =:= 7) orelse (Hst =:= 8) orelse (Hst =:= 11)) of
                                    true -> Hst;
                                    false -> 0
                                end,
                                xal_scan_loop(S, Ni_1, N, Depth, nil, Nhst, Hkind, Hname, Pc, Defuns, Ldefuns, TopOrd, Refs, Nmst_1)
                            end
                        end;
                        false -> case ((C =:= 39) orelse (C =:= 96) orelse (C =:= 44)) of
                            true -> IsSpl = ((C =:= 44) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 64)),
                            Ni_2 = case al_truthy(IsSpl) of
                                true -> al_wrap((I + 2));
                                false -> al_wrap((I + 1))
                            end,
                            Nrefs = case al_truthy(IsSpl) of
                                true -> al_put(Refs, "xa-std-proper-list-p", true);
                                false -> Refs
                            end,
                            MstS = case al_truthy(IsSpl) of
                                true ->
                                    case al_truthy(InMod) of
                                        true -> al_put(Mst, 13, al_put(al_at(Mst, 13), "xa-std-proper-list-p", true));
                                        false -> al_put(Mst, 12, al_put(al_at(Mst, 12), "xa-std-proper-list-p", true))
                                    end;
                                false -> Mst
                            end,
                            case (Depth =:= Bdepth) of
                                true -> xal_scan_loop(
                                    S,
                                    Ni_2,
                                    N,
                                    Depth,
                                    ((C =:= 39) orelse (C =:= 96)),
                                    0,
                                    0,
                                    "",
                                    0,
                                    Defuns,
                                    Ldefuns,
                                    TopOrd,
                                    Nrefs,
                                    MstS
                                );
                                false -> case al_truthy(xal_scan_in_hdr_p(Hst)) of
                                    true -> {values, D2_2, Ld2_2, To2_2, Nmst_2} = xal_rec_form_def(
                                        Hkind,
                                        Hname,
                                        Pc,
                                        al_at(MstS, 7),
                                        case (Hst =:= 14) of
                                            true -> al_at(MstS, 10);
                                            false -> 0
                                        end,
                                        MstS,
                                        Defuns,
                                        Ldefuns,
                                        TopOrd
                                    ),
                                    xal_scan_loop(S, Ni_2, N, Depth, nil, 0, 0, "", 0, D2_2, Ld2_2, To2_2, Nrefs, Nmst_2);
                                    false -> Nmst0_1 = case ((Hst =:= 8) orelse (Hst =:= 7)) of
                                        true -> xal_push_decl_tok(MstS, al_sub(S, I, Ni_2));
                                        false -> MstS
                                    end,
                                    Nmst_3 = case ((Hst =:= 4) andalso (Depth =:= al_wrap((Bdepth + 3)))) of
                                        true -> al_put(Nmst0_1, 8, al_wrap((al_at(Nmst0_1, 8) + 1)));
                                        false -> Nmst0_1
                                    end,
                                    Nhst_1 = case ((Hst =:= 4) orelse (Hst =:= 7) orelse (Hst =:= 8) orelse (Hst =:= 11)) of
                                        true -> Hst;
                                        false -> 0
                                    end,
                                    xal_scan_loop(
                                        S,
                                        Ni_2,
                                        N,
                                        Depth,
                                        nil,
                                        Nhst_1,
                                        Hkind,
                                        Hname,
                                        Pc,
                                        Defuns,
                                        Ldefuns,
                                        TopOrd,
                                        Nrefs,
                                        Nmst_3
                                    )
                                end
                            end;
                            false -> case ((C =:= 35) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 40)) of
                                true -> case (Depth =:= Bdepth) of
                                    true -> xal_scan_loop(
                                        S,
                                        al_wrap((I + 2)),
                                        N,
                                        al_wrap((Depth + 1)),
                                        nil,
                                        0,
                                        0,
                                        "",
                                        0,
                                        Defuns,
                                        Ldefuns,
                                        TopOrd,
                                        Refs,
                                        Mst
                                    );
                                    false -> case al_truthy(xal_scan_in_hdr_p(Hst)) of
                                        true -> {values, D2_3, Ld2_3, To2_3, Nmst_4} = xal_rec_form_def(Hkind, Hname, Pc, al_at(Mst, 7), 0, Mst, Defuns, Ldefuns, TopOrd),
                                        xal_scan_loop(
                                            S,
                                            al_wrap((I + 2)),
                                            N,
                                            al_wrap((Depth + 1)),
                                            nil,
                                            0,
                                            0,
                                            "",
                                            0,
                                            D2_3,
                                            Ld2_3,
                                            To2_3,
                                            Refs,
                                            Nmst_4
                                        );
                                        false -> Nmst0_2 = case ((Hst =:= 7) orelse (Hst =:= 8)) of
                                            true -> xal_push_decl_tok(Mst, "#(");
                                            false -> Mst
                                        end,
                                        Nmst_5 = case ((Hst =:= 4) andalso (Depth =:= al_wrap((Bdepth + 3)))) of
                                            true -> al_put(Nmst0_2, 8, al_wrap((al_at(Nmst0_2, 8) + 1)));
                                            false -> Nmst0_2
                                        end,
                                        Nhst_2 = case ((Hst =:= 4) orelse (Hst =:= 7) orelse (Hst =:= 8) orelse (Hst =:= 11)) of
                                            true -> Hst;
                                            false -> 0
                                        end,
                                        xal_scan_loop(
                                            S,
                                            al_wrap((I + 2)),
                                            N,
                                            al_wrap((Depth + 1)),
                                            nil,
                                            Nhst_2,
                                            Hkind,
                                            Hname,
                                            Pc,
                                            Defuns,
                                            Ldefuns,
                                            TopOrd,
                                            Refs,
                                            Nmst_5
                                        )
                                    end
                                end;
                                false -> case (C =:= 40) of
                                    true -> case (Depth =:= Bdepth) of
                                        true -> case al_truthy(Tq) of
                                            true ->
                                                xal_scan_loop(
                                                    S,
                                                    al_wrap((I + 1)),
                                                    N,
                                                    al_wrap((Depth + 1)),
                                                    nil,
                                                    0,
                                                    0,
                                                    "",
                                                    0,
                                                    Defuns,
                                                    Ldefuns,
                                                    TopOrd,
                                                    Refs,
                                                    Mst
                                                );
                                            false ->
                                                xal_scan_loop(
                                                    S,
                                                    al_wrap((I + 1)),
                                                    N,
                                                    al_wrap((Depth + 1)),
                                                    nil,
                                                    1,
                                                    0,
                                                    "",
                                                    0,
                                                    Defuns,
                                                    Ldefuns,
                                                    TopOrd,
                                                    Refs,
                                                    Mst
                                                )
                                        end;
                                        false -> case ((Depth =:= al_wrap((Bdepth + 1))) andalso (Hst =:= 2)) of
                                            true -> xal_scan_loop(
                                                S,
                                                al_wrap((I + 1)),
                                                N,
                                                al_wrap((Depth + 1)),
                                                nil,
                                                15,
                                                Hkind,
                                                "",
                                                0,
                                                Defuns,
                                                Ldefuns,
                                                TopOrd,
                                                Refs,
                                                al_put(al_put(al_put(Mst, 7, 0), 8, 0), 10, 0)
                                            );
                                            false -> case ((Depth =:= al_wrap((Bdepth + 1))) andalso (Hst =:= 3)) of
                                                true -> xal_scan_loop(
                                                    S,
                                                    al_wrap((I + 1)),
                                                    N,
                                                    al_wrap((Depth + 1)),
                                                    nil,
                                                    4,
                                                    Hkind,
                                                    Hname,
                                                    0,
                                                    Defuns,
                                                    Ldefuns,
                                                    TopOrd,
                                                    Refs,
                                                    al_put(al_put(al_put(Mst, 7, 0), 8, 0), 10, 0)
                                                );
                                                false -> case ((Depth =:= al_wrap((Bdepth + 2))) andalso (Hst =:= 4)) of
                                                    true -> xal_scan_loop(
                                                        S,
                                                        al_wrap((I + 1)),
                                                        N,
                                                        al_wrap((Depth + 1)),
                                                        nil,
                                                        4,
                                                        Hkind,
                                                        Hname,
                                                        al_wrap((Pc + 1)),
                                                        Defuns,
                                                        Ldefuns,
                                                        TopOrd,
                                                        Refs,
                                                        al_put(Mst, 8, 0)
                                                    );
                                                    false -> case ((Depth =:= al_wrap((Bdepth + 1))) andalso ((Hst =:= 9) orelse (Hst =:= 12))) of
                                                        true -> xal_scan_loop(
                                                            S,
                                                            al_wrap((I + 1)),
                                                            N,
                                                            al_wrap((Depth + 1)),
                                                            nil,
                                                            13,
                                                            Hkind,
                                                            Hname,
                                                            Pc,
                                                            Defuns,
                                                            Ldefuns,
                                                            TopOrd,
                                                            Refs,
                                                            al_put(Mst, 10, 0)
                                                        );
                                                        false -> case ((Depth =:= al_wrap((Bdepth + 1))) andalso (Hst =:= 10)) of
                                                            true -> xal_scan_loop(
                                                                S,
                                                                al_wrap((I + 1)),
                                                                N,
                                                                al_wrap((Depth + 1)),
                                                                nil,
                                                                11,
                                                                Hkind,
                                                                Hname,
                                                                Pc,
                                                                Defuns,
                                                                Ldefuns,
                                                                TopOrd,
                                                                Refs,
                                                                Mst
                                                            );
                                                            false -> case ((Hst =:= 13) orelse (Hst =:= 14)) of
                                                                true -> {values, D2_4, Ld2_4, To2_4, Nmst_6} = xal_rec_form_def(Hkind, Hname, Pc, al_at(Mst, 7), 0, Mst, Defuns, Ldefuns, TopOrd),
                                                                xal_scan_loop(
                                                                    S,
                                                                    al_wrap((I + 1)),
                                                                    N,
                                                                    al_wrap((Depth + 1)),
                                                                    nil,
                                                                    0,
                                                                    0,
                                                                    "",
                                                                    0,
                                                                    D2_4,
                                                                    Ld2_4,
                                                                    To2_4,
                                                                    Refs,
                                                                    Nmst_6
                                                                );
                                                                false -> Nmst0_3 = case ((Hst =:= 7) orelse (Hst =:= 8)) of
                                                                    true -> xal_push_decl_tok(Mst, "(");
                                                                    false -> Mst
                                                                end,
                                                                Nmst_7 = case ((Hst =:= 4) andalso (Depth =:= al_wrap((Bdepth + 3)))) of
                                                                    true -> al_put(Nmst0_3, 8, al_wrap((al_at(Nmst0_3, 8) + 1)));
                                                                    false -> Nmst0_3
                                                                end,
                                                                Nhst_3 = case ((Hst =:= 4) orelse (Hst =:= 7) orelse (Hst =:= 8) orelse (Hst =:= 11)) of
                                                                    true -> Hst;
                                                                    false -> 0
                                                                end,
                                                                xal_scan_loop(
                                                                    S,
                                                                    al_wrap((I + 1)),
                                                                    N,
                                                                    al_wrap((Depth + 1)),
                                                                    nil,
                                                                    Nhst_3,
                                                                    Hkind,
                                                                    Hname,
                                                                    Pc,
                                                                    Defuns,
                                                                    Ldefuns,
                                                                    TopOrd,
                                                                    Refs,
                                                                    Nmst_7
                                                                )
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end;
                                    false -> case (C =:= 41) of
                                        true -> case (Depth =:= 0) of
                                            true -> xal_scan_loop(S, al_wrap((I + 1)), N, 0, nil, 0, 0, "", 0, Defuns, Ldefuns, TopOrd, Refs, Mst);
                                            false -> case ((Depth =:= 1) andalso al_truthy(InMod)) of
                                                true -> {values, D2_5, Ld2_5, To2_5, U2_2, C2_2} = xal_finalize_mod_defs_loop(
                                                    CurMod,
                                                    al_at(Mst, 1),
                                                    lists:reverse(al_at(Mst, 2)),
                                                    Defuns,
                                                    Ldefuns,
                                                    TopOrd,
                                                    al_at(Mst, 9),
                                                    al_at(Mst, 11)
                                                ),
                                                Tr2_1 = xal_flush_mod_refs(Mst),
                                                Nmst_8 = al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(Mst, 0, ""), 1, #{}), 2, nil), 7, 0), 8, 0), 9, U2_2), 10, 0), 11, C2_2), 12, Tr2_1), 13, #{}),
                                                xal_scan_loop(S, al_wrap((I + 1)), N, 0, nil, 0, 0, "", 0, D2_5, Ld2_5, To2_5, Refs, Nmst_8);
                                                false -> case ((Depth =:= al_wrap((Bdepth + 2))) andalso (Hst =:= 4)) of
                                                    true -> xal_scan_loop(
                                                        S,
                                                        al_wrap((I + 1)),
                                                        N,
                                                        al_wrap((Depth - 1)),
                                                        nil,
                                                        9,
                                                        Hkind,
                                                        Hname,
                                                        Pc,
                                                        Defuns,
                                                        Ldefuns,
                                                        TopOrd,
                                                        Refs,
                                                        al_put(Mst, 10, 0)
                                                    );
                                                    false -> case ((Depth =:= al_wrap((Bdepth + 1))) andalso
                                                        ((Hst =:= 9) orelse (Hst =:= 10) orelse (Hst =:= 12))) of
                                                        true -> {values, D2_6, Ld2_6, To2_6, Nmst_9} = xal_rec_form_def(Hkind, Hname, Pc, al_at(Mst, 7), 0, Mst, Defuns, Ldefuns, TopOrd),
                                                        xal_scan_loop(
                                                            S,
                                                            al_wrap((I + 1)),
                                                            N,
                                                            al_wrap((Depth - 1)),
                                                            nil,
                                                            0,
                                                            0,
                                                            "",
                                                            0,
                                                            D2_6,
                                                            Ld2_6,
                                                            To2_6,
                                                            Refs,
                                                            Nmst_9
                                                        );
                                                        false -> case ((Depth =:= al_wrap((Bdepth + 2))) andalso ((Hst =:= 13) orelse (Hst =:= 14))) of
                                                            true -> Cm = case (Hst =:= 14) of
                                                                true -> al_at(Mst, 10);
                                                                false -> 0
                                                            end,
                                                            {values, D2_7, Ld2_7, To2_7, Nmst_10} = xal_rec_form_def(Hkind, Hname, Pc, al_at(Mst, 7), Cm, Mst, Defuns, Ldefuns, TopOrd),
                                                            xal_scan_loop(
                                                                S,
                                                                al_wrap((I + 1)),
                                                                N,
                                                                al_wrap((Depth - 1)),
                                                                nil,
                                                                0,
                                                                0,
                                                                "",
                                                                0,
                                                                D2_7,
                                                                Ld2_7,
                                                                To2_7,
                                                                Refs,
                                                                Nmst_10
                                                            );
                                                            false -> case ((Depth =:= al_wrap((Bdepth + 2))) andalso (Hst =:= 16)) of
                                                                true -> xal_scan_loop(
                                                                    S,
                                                                    al_wrap((I + 1)),
                                                                    N,
                                                                    al_wrap((Depth - 1)),
                                                                    nil,
                                                                    3,
                                                                    Hkind,
                                                                    Hname,
                                                                    0,
                                                                    Defuns,
                                                                    Ldefuns,
                                                                    TopOrd,
                                                                    Refs,
                                                                    al_put(al_put(al_put(Mst, 7, 0), 8, 0), 10, 0)
                                                                );
                                                                false -> Nd = al_wrap((Depth - 1)),
                                                                InDecl = ((Hst =:= 6) orelse (Hst =:= 7) orelse (Hst =:= 8)),
                                                                Nmst_11 = case al_truthy(InDecl) of
                                                                    true -> xal_push_decl_tok(Mst, ")");
                                                                    false -> Mst
                                                                end,
                                                                Nhst_4 = case ((Hst =:= 4) andalso (Nd >= al_wrap((Bdepth + 2)))) of
                                                                    true -> 4;
                                                                    false -> case (Hst =:= 11) of
                                                                        true -> case (Nd >= al_wrap((Bdepth + 2))) of
                                                                            true -> 11;
                                                                            false -> 12
                                                                        end;
                                                                        false -> case ((Hst =:= 7) andalso (Nd >= al_wrap((Bdepth + 1)))) of
                                                                            true -> 7;
                                                                            false -> case ((Hst =:= 8) andalso (Nd >= al_wrap((Bdepth + 1)))) of
                                                                                true -> 8;
                                                                                false -> 0
                                                                            end
                                                                        end
                                                                    end
                                                                end,
                                                                xal_scan_loop(
                                                                    S,
                                                                    al_wrap((I + 1)),
                                                                    N,
                                                                    Nd,
                                                                    nil,
                                                                    Nhst_4,
                                                                    Hkind,
                                                                    Hname,
                                                                    Pc,
                                                                    Defuns,
                                                                    Ldefuns,
                                                                    TopOrd,
                                                                    Refs,
                                                                    Nmst_11
                                                                )
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end;
                                        false -> {values, E, HasUp} = case (C =:= 124) of
                                            true -> {values, xal_skip_bar_sym(S, al_wrap((I + 1)), N), nil};
                                            false -> xal_scan_lisp_atom(S, al_wrap((I + 1)), N, ((C >= 65) andalso (C =< 90)))
                                        end,
                                        IsDot = ((al_wrap((E - I)) =:= 1) andalso (C =:= 46)),
                                        IsInt = case (not al_truthy(IsDot)) of
                                            true ->
                                                case ((C =:= 45) orelse ((C >= 48) andalso (C =< 57))) of
                                                    true ->
                                                        xal_is_int_slice(S, I, E);
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end,
                                        IsSym = ((not al_truthy(IsDot)) andalso (not al_truthy(IsInt))),
                                        RawTok = case (al_truthy(IsSym) orelse (not (Hst =:= 0))) of
                                            true ->
                                                case (C =:= 124) of
                                                    true -> xal_bar_name(al_sub(S, I, E));
                                                    false -> al_sub(S, I, E)
                                                end;
                                            false -> ""
                                        end,
                                        Tok = case al_truthy(HasUp) of
                                            true -> string:lowercase(RawTok);
                                            false -> RawTok
                                        end,
                                        IsUspl = case al_truthy(IsSym) of true -> (Tok =:= "unquote-splicing"); false -> nil end,
                                        Nrefs0 = case al_truthy(IsSym) of
                                            true -> al_put(Refs, Tok, true);
                                            false -> Refs
                                        end,
                                        Nrefs_1 = case al_truthy(IsUspl) of
                                            true -> al_put(Nrefs0, "xa-std-proper-list-p", true);
                                            false -> Nrefs0
                                        end,
                                        MstTr0 = case al_truthy(IsSym) of
                                            true ->
                                                case al_truthy(InMod) of
                                                    true -> al_put(Mst, 13, al_put(al_at(Mst, 13), Tok, true));
                                                    false -> al_put(Mst, 12, al_put(al_at(Mst, 12), Tok, true))
                                                end;
                                            false -> Mst
                                        end,
                                        MstTr = case al_truthy(IsUspl) of
                                            true ->
                                                case al_truthy(InMod) of
                                                    true -> al_put(MstTr0, 13, al_put(al_at(MstTr0, 13), "xa-std-proper-list-p", true));
                                                    false -> al_put(MstTr0, 12, al_put(al_at(MstTr0, 12), "xa-std-proper-list-p", true))
                                                end;
                                            false -> MstTr0
                                        end,
                                        case (Depth =:= Bdepth) of
                                            true -> xal_scan_loop(S, E, N, Depth, nil, 0, 0, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr);
                                            false -> case (Hst =:= 1) of
                                                true -> case ((Tok =:= "defun") orelse (Tok =:= "def")) of
                                                    true -> xal_scan_loop(S, E, N, Depth, nil, 2, 1, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr);
                                                    false -> case ((Tok =:= "defun-local") orelse (Tok =:= "def-")) of
                                                        true -> xal_scan_loop(S, E, N, Depth, nil, 2, 2, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr);
                                                        false -> case ((not al_truthy(InMod)) andalso (Tok =:= "module")) of
                                                            true -> xal_scan_loop(S, E, N, Depth, nil, 5, 0, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr);
                                                            false -> case (Tok =:= "import") of
                                                                true -> xal_scan_loop(
                                                                    S,
                                                                    E,
                                                                    N,
                                                                    Depth,
                                                                    nil,
                                                                    6,
                                                                    0,
                                                                    "",
                                                                    0,
                                                                    Defuns,
                                                                    Ldefuns,
                                                                    TopOrd,
                                                                    Nrefs_1,
                                                                    xal_decl_start(MstTr, "import")
                                                                );
                                                                false -> case (al_truthy(InMod) andalso (Tok =:= "export")) of
                                                                    true -> xal_scan_loop(
                                                                        S,
                                                                        E,
                                                                        N,
                                                                        Depth,
                                                                        nil,
                                                                        7,
                                                                        0,
                                                                        "",
                                                                        0,
                                                                        Defuns,
                                                                        Ldefuns,
                                                                        TopOrd,
                                                                        Nrefs_1,
                                                                        xal_decl_start(MstTr, "export")
                                                                    );
                                                                    false -> case ((Tok =:= "struct") orelse
                                                                        (Tok =:= "defstruct") orelse
                                                                        (Tok =:= "data") orelse
                                                                        (Tok =:= "type") orelse
                                                                        (Tok =:= "defmacro")) of
                                                                        true -> xal_scan_loop(
                                                                            S,
                                                                            E,
                                                                            N,
                                                                            Depth,
                                                                            nil,
                                                                            8,
                                                                            0,
                                                                            "",
                                                                            0,
                                                                            Defuns,
                                                                            Ldefuns,
                                                                            TopOrd,
                                                                            Nrefs_1,
                                                                            xal_decl_start(MstTr, Tok)
                                                                        );
                                                                        false -> xal_scan_loop(S, E, N, Depth, nil, 0, 0, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr)
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end;
                                                false -> case (Hst =:= 2) of
                                                    true -> case al_truthy(IsInt) of
                                                        true -> xal_scan_loop(S, E, N, Depth, nil, 0, 0, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr);
                                                        false ->
                                                            xal_scan_loop(
                                                                S,
                                                                E,
                                                                N,
                                                                Depth,
                                                                nil,
                                                                3,
                                                                Hkind,
                                                                Tok,
                                                                0,
                                                                Defuns,
                                                                Ldefuns,
                                                                TopOrd,
                                                                Nrefs_1,
                                                                al_put(al_put(al_put(MstTr, 7, 0), 8, 0), 10, 0)
                                                            )
                                                    end;
                                                    false -> case (Hst =:= 3) of
                                                        true -> case ((not (C =:= 124)) andalso (Tok =:= "nil")) of
                                                            true ->
                                                                xal_scan_loop(
                                                                    S,
                                                                    E,
                                                                    N,
                                                                    Depth,
                                                                    nil,
                                                                    9,
                                                                    Hkind,
                                                                    Hname,
                                                                    0,
                                                                    Defuns,
                                                                    Ldefuns,
                                                                    TopOrd,
                                                                    Nrefs_1,
                                                                    al_put(al_put(al_put(MstTr, 7, 0), 8, 0), 10, 0)
                                                                );
                                                            false -> xal_scan_loop(S, E, N, Depth, nil, 0, 0, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr)
                                                        end;
                                                        false -> case (Hst =:= 4) of
                                                            true -> case (Depth =:= al_wrap((Bdepth + 2))) of
                                                                true ->
                                                                    Npc = case al_truthy(IsSym) of
                                                                        true -> al_wrap((Pc + 1));
                                                                        false -> Pc
                                                                    end,
                                                                    xal_scan_loop(S, E, N, Depth, nil, 4, Hkind, Hname, Npc, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr);
                                                                false ->
                                                                    Nmst_12 = case (Depth =:= al_wrap((Bdepth + 3))) of
                                                                        true -> Ptok_1 = al_at(MstTr, 8),
                                                                        K_1 = al_wrap((Pc - 1)),
                                                                        IsBang_1 = case (Ptok_1 =:= 1) of
                                                                            true ->
                                                                                case al_truthy(IsSym) of
                                                                                    true ->
                                                                                        ((al_len(Tok) >= 2) andalso (al_at(Tok, 0) =:= 33) andalso (K_1 >= 0) andalso (K_1 < 60));
                                                                                    false -> nil
                                                                                end;
                                                                            false -> nil
                                                                        end,
                                                                        Um0_1 = al_at(MstTr, 7),
                                                                        Um1_1 = case (al_truthy(IsBang_1) andalso ((Um0_1 band al_wrap((1 bsl K_1))) =:= 0)) of
                                                                            true -> (Um0_1 bor al_wrap((1 bsl K_1)));
                                                                            false -> Um0_1
                                                                        end,
                                                                        al_put(al_put(MstTr, 7, Um1_1), 8, al_wrap((Ptok_1 + 1)));
                                                                        false -> case ((Depth =:= al_wrap((Bdepth + 4))) andalso
                                                                            al_truthy(IsSym) andalso
                                                                            ((Tok =:= "!unique") orelse (Tok =:= "!vec") orelse (Tok =:= "!map")) andalso
                                                                            (al_at(MstTr, 8) =:= 2)) of
                                                                            true -> K_2 = al_wrap((Pc - 1)),
                                                                            Um0_2 = al_at(MstTr, 7),
                                                                            Um1_2 = case ((K_2 >= 0) andalso (K_2 < 60) andalso ((Um0_2 band al_wrap((1 bsl K_2))) =:= 0)) of
                                                                                true -> (Um0_2 bor al_wrap((1 bsl K_2)));
                                                                                false -> Um0_2
                                                                            end,
                                                                            al_put(MstTr, 7, Um1_2);
                                                                            false -> MstTr
                                                                        end
                                                                    end,
                                                                    xal_scan_loop(S, E, N, Depth, nil, 4, Hkind, Hname, Pc, Defuns, Ldefuns, TopOrd, Nrefs_1, Nmst_12)
                                                            end;
                                                            false -> case (Hst =:= 5) of
                                                                true -> case (al_truthy(IsSym) andalso (not (Tok =:= "nil")) andalso (not (Tok =:= "t"))) of
                                                                    true ->
                                                                        Nmst_13 = al_put(al_put(al_put(al_put(al_put(MstTr, 0, Tok), 1, #{}), 2, nil), 5, al_put(al_at(MstTr, 5), Tok, true)), 13, #{}),
                                                                        xal_scan_loop(S, E, N, Depth, nil, 0, 0, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, Nmst_13);
                                                                    false -> xal_scan_loop(S, E, N, Depth, nil, 0, 0, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr)
                                                                end;
                                                                false -> case (Hst =:= 6) of
                                                                    true -> Nmst0_4 = xal_push_decl_tok(MstTr, Tok),
                                                                    Nmst_14 = case (al_truthy(IsSym) andalso (not (Tok =:= "nil")) andalso (not (Tok =:= "t"))) of
                                                                        true -> al_put(Nmst0_4, 4, al_put(al_at(Nmst0_4, 4), Tok, true));
                                                                        false -> Nmst0_4
                                                                    end,
                                                                    xal_scan_loop(S, E, N, Depth, nil, 8, 0, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, Nmst_14);
                                                                    false -> case (Hst =:= 7) of
                                                                        true -> Nmst0_5 = xal_push_decl_tok(MstTr, Tok),
                                                                        Nmst_15 = case (al_truthy(IsSym) andalso
                                                                            (Depth =:= al_wrap((Bdepth + 1))) andalso
                                                                            (not (Tok =:= "nil")) andalso
                                                                            (not (Tok =:= "t"))) of
                                                                            true -> al_put(Nmst0_5, 1, al_put(al_at(Nmst0_5, 1), Tok, true));
                                                                            false -> Nmst0_5
                                                                        end,
                                                                        xal_scan_loop(S, E, N, Depth, nil, 7, 0, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, Nmst_15);
                                                                        false -> case (Hst =:= 8) of
                                                                            true -> xal_scan_loop(
                                                                                S,
                                                                                E,
                                                                                N,
                                                                                Depth,
                                                                                nil,
                                                                                8,
                                                                                0,
                                                                                "",
                                                                                0,
                                                                                Defuns,
                                                                                Ldefuns,
                                                                                TopOrd,
                                                                                Nrefs_1,
                                                                                xal_push_decl_tok(MstTr, Tok)
                                                                            );
                                                                            false -> case (Hst =:= 9) of
                                                                                true -> case (al_truthy(IsSym) andalso (Tok =:= "->")) of
                                                                                    true -> xal_scan_loop(S, E, N, Depth, nil, 10, Hkind, Hname, Pc, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr);
                                                                                    false ->
                                                                                        Cm_1 = case al_truthy(IsSym) of
                                                                                            true -> xal_cap_tok_mask(Tok);
                                                                                            false -> 0
                                                                                        end,
                                                                                        {values, D2_8, Ld2_8, To2_8, Nmst_16} = xal_rec_form_def(Hkind, Hname, Pc, al_at(MstTr, 7), Cm_1, MstTr, Defuns, Ldefuns, TopOrd),
                                                                                        xal_scan_loop(S, E, N, Depth, nil, 0, 0, "", 0, D2_8, Ld2_8, To2_8, Nrefs_1, Nmst_16)
                                                                                end;
                                                                                false -> case (Hst =:= 10) of
                                                                                    true -> xal_scan_loop(S, E, N, Depth, nil, 12, Hkind, Hname, Pc, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr);
                                                                                    false -> case (Hst =:= 11) of
                                                                                        true -> xal_scan_loop(S, E, N, Depth, nil, 11, Hkind, Hname, Pc, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr);
                                                                                        false -> case (Hst =:= 12) of
                                                                                            true -> Cm_2 = case al_truthy(IsSym) of
                                                                                                true -> xal_cap_tok_mask(Tok);
                                                                                                false -> 0
                                                                                            end,
                                                                                            {values, D2_9, Ld2_9, To2_9, Nmst_17} = xal_rec_form_def(Hkind, Hname, Pc, al_at(MstTr, 7), Cm_2, MstTr, Defuns, Ldefuns, TopOrd),
                                                                                            xal_scan_loop(S, E, N, Depth, nil, 0, 0, "", 0, D2_9, Ld2_9, To2_9, Nrefs_1, Nmst_17);
                                                                                            false -> case (Hst =:= 13) of
                                                                                                true -> Cm_3 = case (al_truthy(IsSym) andalso (al_len(Tok) >= 2) andalso (al_at(Tok, 0) =:= 33)) of
                                                                                                    true -> xal_cap_tok_mask(Tok);
                                                                                                    false -> -1
                                                                                                end,
                                                                                                case (Cm_3 >= 0) of
                                                                                                    true ->
                                                                                                        xal_scan_loop(
                                                                                                            S,
                                                                                                            E,
                                                                                                            N,
                                                                                                            Depth,
                                                                                                            nil,
                                                                                                            14,
                                                                                                            Hkind,
                                                                                                            Hname,
                                                                                                            Pc,
                                                                                                            Defuns,
                                                                                                            Ldefuns,
                                                                                                            TopOrd,
                                                                                                            Nrefs_1,
                                                                                                            al_put(MstTr, 10, Cm_3)
                                                                                                        );
                                                                                                    false ->
                                                                                                        {values, D2_10, Ld2_10, To2_10, Nmst_18} = xal_rec_form_def(Hkind, Hname, Pc, al_at(MstTr, 7), 0, MstTr, Defuns, Ldefuns, TopOrd),
                                                                                                        xal_scan_loop(S, E, N, Depth, nil, 0, 0, "", 0, D2_10, Ld2_10, To2_10, Nrefs_1, Nmst_18)
                                                                                                end;
                                                                                                false -> case (Hst =:= 14) of
                                                                                                    true -> Cm_4 = case al_truthy(IsSym) of
                                                                                                        true -> (al_at(MstTr, 10) bor xal_cap_tok_mask(Tok));
                                                                                                        false -> al_at(MstTr, 10)
                                                                                                    end,
                                                                                                    xal_scan_loop(
                                                                                                        S,
                                                                                                        E,
                                                                                                        N,
                                                                                                        Depth,
                                                                                                        nil,
                                                                                                        14,
                                                                                                        Hkind,
                                                                                                        Hname,
                                                                                                        Pc,
                                                                                                        Defuns,
                                                                                                        Ldefuns,
                                                                                                        TopOrd,
                                                                                                        Nrefs_1,
                                                                                                        al_put(MstTr, 10, Cm_4)
                                                                                                    );
                                                                                                    false -> case (Hst =:= 15) of
                                                                                                        true -> case al_truthy(IsInt) of
                                                                                                            true -> xal_scan_loop(S, E, N, Depth, nil, 0, 0, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr);
                                                                                                            false ->
                                                                                                                xal_scan_loop(
                                                                                                                    S,
                                                                                                                    E,
                                                                                                                    N,
                                                                                                                    Depth,
                                                                                                                    nil,
                                                                                                                    16,
                                                                                                                    Hkind,
                                                                                                                    Tok,
                                                                                                                    0,
                                                                                                                    Defuns,
                                                                                                                    Ldefuns,
                                                                                                                    TopOrd,
                                                                                                                    Nrefs_1,
                                                                                                                    al_put(al_put(al_put(MstTr, 7, 0), 8, 0), 10, 0)
                                                                                                                )
                                                                                                        end;
                                                                                                        false -> case (Hst =:= 16) of
                                                                                                            true -> xal_scan_loop(S, E, N, Depth, nil, 16, Hkind, Hname, 0, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr);
                                                                                                            false -> xal_scan_loop(S, E, N, Depth, nil, 0, 0, "", 0, Defuns, Ldefuns, TopOrd, Nrefs_1, MstTr)
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
% -spec xal_skip_shebang(string(), integer()) -> integer().
xal_skip_shebang(S, N) ->
    case ((N >= 2) andalso (al_at(S, 0) =:= 35) andalso (al_at(S, 1) =:= 33)) of
        true ->
            Nl = bytes_find_byte(S, 2, 10),
            case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end;
        false -> 0
    end.

%% Run the single-pass signature scanner over a source string to produce module/signature metadata.
% -spec xal_scan_sigs(string()) -> list().
xal_scan_sigs(Src) ->
    N = al_len(Src),
    xal_scan_loop(
        Src,
        xal_skip_shebang(Src, N),
        N,
        0,
        nil,
        0,
        0,
        "",
        0,
        #{},
        #{},
        nil,
        #{},
        al_vec(["", #{}, nil, #{}, #{}, #{}, nil, 0, 0, #{}, 0, #{}, #{}, #{}])
    ).

%% Pack ordered (name . arity) public definitions into binary [u32 slen, name, u32 arity] records.
% -spec xal_pack_top_ord_loop(list(xal_strintpair()), xal_strlist()) -> string().
xal_pack_top_ord_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            P = al_car(Xs),
            Nm = al_car(P),
            Ar = al_cdr(P),
            xal_pack_top_ord_loop(al_cdr(Xs), [bytes_u32(Ar) | [Nm | [bytes_u32(al_len(Nm)) | Acc]]])
    end.

%% Pack candidate external symbol references (excluding locally defined functions) for dependency resolution.
% -spec xal_pack_ext_cands_loop(xal_strlist(), xal_intmap(), xal_intmap(), xal_strset(), xal_strset(), xal_strlist()) -> string().
xal_pack_ext_cands_loop(Keys, Defuns, Ldefuns, ModRaw, TopRefs, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            K = al_car(Keys),
            case (maps:is_key(K, Defuns) orelse
                maps:is_key(K, Ldefuns) orelse
                (maps:is_key(K, ModRaw) andalso (not maps:is_key(K, TopRefs)))) of
                true -> xal_pack_ext_cands_loop(al_cdr(Keys), Defuns, Ldefuns, ModRaw, TopRefs, Acc);
                false ->
                    xal_pack_ext_cands_loop(
                        al_cdr(Keys),
                        Defuns,
                        Ldefuns,
                        ModRaw,
                        TopRefs,
                        [K | [bytes_u32(al_len(K)) | Acc]]
                    )
            end
    end.

%% Pack referenced symbols pruned by local defuns/module-locals so XIF meta lookup still sees sibling type names.
% -spec xal_pack_pruned_refs_loop(xal_strlist(), xal_intmap(), xal_intmap(), xal_strset(), xal_strset(), xal_strlist()) -> string().
xal_pack_pruned_refs_loop(Keys, Defuns, Ldefuns, ModRaw, TopRefs, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            K = al_car(Keys),
            case (maps:is_key(K, Defuns) orelse
                maps:is_key(K, Ldefuns) orelse
                (maps:is_key(K, ModRaw) andalso (not maps:is_key(K, TopRefs)))) of
                true ->
                    xal_pack_pruned_refs_loop(
                        al_cdr(Keys),
                        Defuns,
                        Ldefuns,
                        ModRaw,
                        TopRefs,
                        [K | [bytes_u32(al_len(K)) | Acc]]
                    );
                false -> xal_pack_pruned_refs_loop(al_cdr(Keys), Defuns, Ldefuns, ModRaw, TopRefs, Acc)
            end
    end.

%% Pack external module import names (excluding inline-defined modules) into binary records.
% -spec xal_pack_imports_loop(xal_strlist(), xal_strset(), xal_strlist()) -> string().
xal_pack_imports_loop(Keys, SelfMods, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            K = al_car(Keys),
            case maps:is_key(K, SelfMods) of
                true -> xal_pack_imports_loop(al_cdr(Keys), SelfMods, Acc);
                false -> xal_pack_imports_loop(al_cdr(Keys), SelfMods, [K | [bytes_u32(al_len(K)) | Acc]])
            end
    end.

%% Compact cached signature summary vec (11 slots: top-ord, ext-cands, imports, decls-h16, uniq-bin, cap-bin, pruned-refs):
%% 0:size 1:mtime 2:src-hash16 3:has-std-parse 4:top-ord-bin 5:ext-cands-bin 6:imports-bin 7:decls-h16 8:uniq-bin 9:cap-bin 10:pruned-refs-bin
%% Scan a source file inside a temporary arena and pack its 11-slot XSG8 cached signature summary vector.
% -spec xal_scan_summary(string(), any(), any(), string()) -> list().
xal_scan_summary(Src, Sz, Mt, Hash16) ->
    % with-arena
    Sig = xal_scan_sigs(Src),
    Defuns = al_at(Sig, 0),
    Ldefuns = al_at(Sig, 1),
    TopOrd = al_at(Sig, 2),
    Refs = al_at(Sig, 3),
    Imports = al_at(Sig, 4),
    SelfMods = al_at(Sig, 5),
    ModRaw = al_at(Sig, 6),
    Dbin = al_at(Sig, 7),
    Ubin = xal_pack_u64_map(al_at(Sig, 8)),
    CbinCaps = xal_pack_u64_map(al_at(Sig, 9)),
    HasStd = (maps:is_key("xa-std-parse-lisp", Defuns) orelse maps:is_key("xa-std-parse-lisp", Ldefuns)),
    Tbin = xal_pack_top_ord_loop(TopOrd, nil),
    RefKeys = xal_sort_str_list(maps:keys(Refs)),
    Cbin = xal_pack_ext_cands_loop(RefKeys, Defuns, Ldefuns, ModRaw, al_at(Sig, 10), nil),
    Pbin = xal_pack_pruned_refs_loop(RefKeys, Defuns, Ldefuns, ModRaw, al_at(Sig, 10), nil),
    Ibin = xal_pack_imports_loop(xal_sort_str_list(maps:keys(Imports)), SelfMods, nil),
    al_vec([Sz, Mt, Hash16, HasStd, Tbin, Cbin, Ibin, Dbin, Ubin, CbinCaps, Pbin]).

%% Binary Sig Cache (_sigs_v8.bin, magic "XSG8": zero-decode-loop O(1) entry slicing!)
%% Serialize sorted signature cache map entries into the XSG8 binary blob.
% -spec xal_enc_sig_entries(xal_strlist(), xal_vecmap(), xal_strlist()) -> string().
xal_enc_sig_entries(Keys, Cmap, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            P = al_car(Keys),
            Ent = maps:get(P, Cmap, nil),
            Sz = al_at(Ent, 0),
            Mt = al_at(Ent, 1),
            H16 = al_at(Ent, 2),
            Hstd = case al_truthy(al_at(Ent, 3)) of
                true -> 1;
                false -> 0
            end,
            Tbin = al_at(Ent, 4),
            Cbin = al_at(Ent, 5),
            Ibin = al_at(Ent, 6),
            Dbin = al_at(Ent, 7),
            Ubin = al_at(Ent, 8),
            Cpbin = al_at(Ent, 9),
            Pbin = al_at(Ent, 10),
            A1 = [P | [bytes_u32(al_len(P)) | Acc]],
            _Th1 = [bytes_u32(Hstd) | [H16 | [bytes_u64(Mt) | [bytes_u64(Sz) | A1]]]],
            _Th2 = [bytes_u32(al_len(Tbin)) | _Th1],
            _Th3 = [Tbin | _Th2],
            _Th4 = [bytes_u32(al_len(Cbin)) | _Th3],
            _Th5 = [Cbin | _Th4],
            _Th6 = [bytes_u32(al_len(Ibin)) | _Th5],
            _Th7 = [Ibin | _Th6],
            _Th8 = [bytes_u32(al_len(Dbin)) | _Th7],
            _Th9 = [Dbin | _Th8],
            _Th10 = [bytes_u32(al_len(Ubin)) | _Th9],
            _Th11 = [Ubin | _Th10],
            _Th12 = [bytes_u32(al_len(Cpbin)) | _Th11],
            _Th13 = [Cpbin | _Th12],
            _Th14 = [bytes_u32(al_len(Pbin)) | _Th13],
            _Th15 = [Pbin | _Th14],
            xal_enc_sig_entries(al_cdr(Keys), Cmap, _Th15)
    end.

%% Atomically write and HMAC-sign the _sigs_v8.bin (XSG8) signature cache file.
% !caps: (!io !fs)
% -spec xal_save_sig_cache(string(), string(), xal_vecmap()) -> boolean().
xal_save_sig_cache(Key, CachePath, Cmap) ->
    Keys = xal_sort_str_list(maps:keys(Cmap)),
    Hdr = [bytes_u32(xal_list_len(Keys)), "XSG8"],
    Blob = xal_enc_sig_entries(Keys, Cmap, Hdr),
    xal_atomic_write_auth(Key, Blob, CachePath, 420, "sigs").

%% Decode XSG8 binary signature cache entries into a path->summary-vector map with strict bounds checking.
% -spec xal_dec_sig_entries(string(), integer(), integer(), integer(), xal_uniqvecmap()) -> xal_uniqvecmap().
xal_dec_sig_entries(Buf, Pos, N, Rem, Cmap) ->
    case (Rem =< 0) of
        true -> case (Pos =:= N) of
            true -> Cmap;
            false -> error("Trailing bytes in XSG8 sig cache")
        end;
        false -> case (Pos >= N) of
            true -> error("Truncated XSG8 sig cache");
            false -> {values, P, P1} = xal_read_str_at(Buf, Pos),
            Sz = xal_read_u64_at(Buf, P1),
            Mt = xal_read_u64_at(Buf, al_wrap((P1 + 8))),
            H16 = xal_read_slice_at(Buf, al_wrap((P1 + 16)), 64, "XSG8 hash16"),
            Hstd = (not (xal_read_u32_at(Buf, al_wrap((P1 + 80))) =:= 0)),
            Tl = xal_read_u32_at(Buf, al_wrap((P1 + 84))),
            T0 = al_wrap((P1 + 88)),
            Tbin = xal_read_slice_at(Buf, T0, Tl, "XSG8 top-ord"),
            T1 = al_wrap((T0 + Tl)),
            Cl = xal_read_u32_at(Buf, T1),
            C0 = al_wrap((T1 + 4)),
            Cbin = xal_read_slice_at(Buf, C0, Cl, "XSG8 ext-cands"),
            C1 = al_wrap((C0 + Cl)),
            Il = xal_read_u32_at(Buf, C1),
            I0 = al_wrap((C1 + 4)),
            Ibin = xal_read_slice_at(Buf, I0, Il, "XSG8 imports"),
            I1 = al_wrap((I0 + Il)),
            Dl = xal_read_u32_at(Buf, I1),
            D0 = al_wrap((I1 + 4)),
            Dbin = xal_read_slice_at(Buf, D0, Dl, "XSG8 decls"),
            D1 = al_wrap((D0 + Dl)),
            Ul = xal_read_u32_at(Buf, D1),
            U0 = al_wrap((D1 + 4)),
            Ubin = xal_read_slice_at(Buf, U0, Ul, "XSG8 uniqs"),
            U1 = al_wrap((U0 + Ul)),
            Cpl = xal_read_u32_at(Buf, U1),
            Cp0 = al_wrap((U1 + 4)),
            Cpbin = xal_read_slice_at(Buf, Cp0, Cpl, "XSG8 caps"),
            Cp1 = al_wrap((Cp0 + Cpl)),
            Pl = xal_read_u32_at(Buf, Cp1),
            P0 = al_wrap((Cp1 + 4)),
            Pbin = xal_read_slice_at(Buf, P0, Pl, "XSG8 pruned-refs"),
            P2 = al_wrap((P0 + Pl)),
            xal_dec_sig_entries(
                Buf,
                P2,
                N,
                al_wrap((Rem - 1)),
                al_put(Cmap, P, al_vec([Sz, Mt, H16, Hstd, Tbin, Cbin, Ibin, Dbin, Ubin, Cpbin, Pbin]))
            )
        end
    end.

%% Authenticate via HMAC-SHA256 and decode the XSG8 signature cache, returning an empty map on miss.
% !caps: (!fs-ro !try)
% -spec xal_load_sig_cache(string(), string()) -> xal_vecmap().
xal_load_sig_cache(Key, CachePath) ->
    Buf = xal_read_authentic(Key, CachePath),
    case (Buf =:= nil orelse Buf =:= []) of
        true -> #{};
        false -> case (al_len(Buf) < 8) of
            true -> error("Truncated XSG8 sig cache header");
            false -> case (not al_truthy(string_eq_at(Buf, 0, "XSG8"))) of
                true -> error("Invalid XSG8 sig cache header");
                false -> Cnt = xal_read_u32_at(Buf, 4),
                case ((Cnt < 0) orelse (Cnt > 1000000)) of
                    true -> error("Invalid XSG8 sig cache entry count");
                    false -> xal_dec_sig_entries(Buf, 8, al_len(Buf), Cnt, #{})
                end
            end
        end
    end.

%% Format externs alist
%% Format extern signature alist entries (arity plus optional uniqueness and capability masks) as safely quoted S-expression strings.
% -spec xal_fmt_extern_items(list(xal_stranypair()), xal_strlist()) -> xal_strlist().
xal_fmt_extern_items(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            E = al_car(Xs),
            Nm = format_sexp(al_car(E)),
            V = al_cdr(E),
            Item = case (is_list(V) andalso V =/= []) of
                true ->
                    Ar = al_car(V),
                    Rest = al_cdr(V),
                    case (is_list(Rest) andalso Rest =/= []) of
                        true -> bytes_concat(["(", Nm, " ", al_str(Ar), " ", al_str(al_car(Rest)), " . ", al_str(al_cdr(Rest)), ")"]);
                        false -> bytes_concat(["(", Nm, " ", al_str(Ar), " . ", al_str(Rest), ")"])
                    end;
                false -> bytes_concat(["(", Nm, " . ", al_str(V), ")"])
            end,
            xal_fmt_extern_items(al_cdr(Xs), [Item | Acc])
    end.

%% Render the externs signature list written to temporary compiler externs files.
% -spec xal_format_externs(list(xal_stranypair())) -> string().
xal_format_externs(Externs) ->
    case (Externs =:= nil orelse Externs =:= []) of
        true -> "()\n";
        false -> bytes_concat(["(", string_join(xal_fmt_extern_items(Externs, nil), " "), ")\n"])
    end.

%% Parse non-comment manifest lines, resolving each entry relative to CWD or the manifest directory.
% !caps: !fs-ro
% -spec xal_read_manifest_loop(string(), integer(), integer(), string(), xal_strlist()) -> any().
xal_read_manifest_loop(Text, Pos, N, ManDir, Acc) ->
    case (Pos >= N) of
        true -> {values, lists:reverse(Acc), nil};
        false ->
            Nl = bytes_find_byte(Text, Pos, 10),
            RawEnd = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Nxt = case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end,
            L0 = xal_skip_ws_l(Text, Pos, RawEnd),
            L1 = xal_trim_ws_r(Text, L0, RawEnd),
            case ((L0 >= L1) orelse (al_at(Text, L0) =:= 35)) of
                true -> xal_read_manifest_loop(Text, Nxt, N, ManDir, Acc);
                false ->
                    Line = al_sub(Text, L0, L1),
                    case al_truthy(sys_stat(Line)) of
                        true -> xal_read_manifest_loop(Text, Nxt, N, ManDir, [Line | Acc]);
                        false ->
                            Rel = xal_path_join(ManDir, Line),
                            case al_truthy(sys_stat(Rel)) of
                                true -> xal_read_manifest_loop(Text, Nxt, N, ManDir, [Rel | Acc]);
                                false -> {values, nil, ("Manifest entry not found: " ++ Line)}
                            end
                    end
            end
    end.

%% Cross-file duplicate top-level definitions (`def`/`defun`/`def-`/`defun-local` directly at file level; forms inside
%% `module` are namespaced and never collide) are a compile error in every build mode. Repeats inside one file keep
%% their historical meaning (the later definition wins). Unparsable files are left to the compiler to diagnose.
%% The linker gives each file its own scope for `def-`/`defun-local` helpers (a private helper may shadow a public name of
%% another file inside its own unit), so only two PUBLIC definitions of one name in different files are an error here
%% (the whole-program CLI path rejects private collisions too, since it has one flat scope).
%% Extract (name . is-public) from a top-level def/defun/def-/defun-local form (plain or generic), or nil otherwise.
xal_dup_def_name(F) ->
    case ((is_list(F) andalso F =/= []) andalso
        al_pairp(al_cdr(F)) andalso
        is_atom(al_car(F)) andalso
        ((al_str(al_car(F)) =:= "def") orelse
            (al_str(al_car(F)) =:= "defun") orelse
            (al_str(al_car(F)) =:= "def-") orelse
            (al_str(al_car(F)) =:= "defun-local"))) of
        true ->
            Hdr = al_nth(1, F),
            Nm = case is_atom(Hdr) of
                true -> Hdr;
                false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr))) of
                    true -> al_car(Hdr);
                    false -> nil
                end
            end,
            case al_truthy(Nm) of
                true -> [al_str(Nm) | ((al_str(al_car(F)) =:= "def") orelse (al_str(al_car(F)) =:= "defun"))];
                false -> nil
            end;
        false -> nil
    end.

%% Scan one parsed file's top-level forms for cross-file duplicate definitions under strict or public-only rules.
% -spec xal_dup_scan_forms(list(any()), string(), #{string() => {string(), any()}}, boolean()) -> any().
xal_dup_scan_forms(Forms, Path, Seen, Strict) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Seen;
        false ->
            D = xal_dup_def_name(al_car(Forms)),
            Nm = case al_truthy(D) of
                true -> al_car(D);
                false -> nil
            end,
            Prev = case al_truthy(Nm) of
                true -> maps:get(Nm, Seen, nil);
                false -> nil
            end,
            PubPath = case al_truthy(Prev) of
                true -> al_cdr(Prev);
                false -> nil
            end,
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xal_dup_scan_forms(al_cdr(Forms), Path, Seen, Strict);
                false -> case (al_truthy(Strict) andalso al_truthy(Prev) andalso (not (al_car(Prev) =:= Path))) of
                    true -> ("Duplicate definition of " ++ Nm ++ " (in " ++ al_car(Prev) ++ " and " ++ Path ++ ")");
                    false -> case (al_truthy(al_cdr(D)) andalso al_truthy(PubPath) andalso (not (PubPath =:= Path))) of
                        true -> ("Duplicate definition of " ++ Nm ++ " (in " ++ PubPath ++ " and " ++ Path ++ ")");
                        false -> xal_dup_scan_forms(
                            al_cdr(Forms),
                            Path,
                            al_put(Seen, Nm, [case al_truthy(Prev) of
                                true -> al_car(Prev);
                                false -> Path
                            end | case al_truthy(al_cdr(D)) of
                                true ->
                                    case al_truthy(PubPath) of
                                        true -> PubPath;
                                        false -> Path
                                    end;
                                false -> PubPath
                            end]),
                            Strict
                        )
                    end
                end
            end
    end.

%% Parse and check a list of manifest source files for cross-file duplicate definitions.
% !caps: !fs-ro
% -spec xal_dup_scan_files(xal_strlist(), #{string() => {string(), any()}}, boolean()) -> any().
xal_dup_scan_files(Paths, Seen, Strict) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> nil;
        false ->
            Pr = xal_dup_parse(read_file(al_car(Paths))),
            R = case al_truthy(al_car(Pr)) of
                true -> xal_dup_scan_forms(al_cdr(Pr), al_car(Paths), Seen, Strict);
                false -> Seen
            end,
            case is_list(R) of
                true -> R;
                false -> xal_dup_scan_files(al_cdr(Paths), R, Strict)
            end
    end.

%% Parse Alien source via pure try-parse-lisp for duplicate-definition checking, returning (nil . nil) on parse error.
% -spec xal_dup_parse(string()) -> {boolean(), list(any())}.
xal_dup_parse(Src) ->
    R = al_try_parse_lisp(Src),
    case (al_at(R, 0) =:= ok) of
        true -> [true | al_at(R, 1)];
        false -> [nil]
    end.

%% Extract `(name . is-pub)` top-level definition entries from parsed forms in source order.
xal_dup_extract_defs(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = xal_dup_def_name(al_car(Forms)),
            xal_dup_extract_defs(
                al_cdr(Forms),
                case al_truthy(D) of
                    true -> [D | Acc];
                    false -> Acc
                end
            )
    end.

%% Skip a double-quoted string returning the index after its closing quote, or -1 if unterminated.
xal_dup_skip_str(S, I, N) ->
    case (I >= N) of
        true -> -1;
        false ->
            C = al_at(S, I),
            case (C =:= 34) of
                true -> al_wrap((I + 1));
                false -> case (C =:= 92) of
                    true -> case (al_wrap((I + 1)) >= N) of
                        true -> -1;
                        false -> xal_dup_skip_str(S, al_wrap((I + 2)), N)
                    end;
                    false -> xal_dup_skip_str(S, al_wrap((I + 1)), N)
                end
            end
    end.

%% Skip a '|...|' escaped symbol returning the index after its closing bar, or -1 if unterminated.
xal_dup_skip_bar(S, I, N) ->
    case (I >= N) of
        true -> -1;
        false ->
            C = al_at(S, I),
            case (C =:= 124) of
                true -> al_wrap((I + 1));
                false -> case (C =:= 92) of
                    true -> case (al_wrap((I + 1)) >= N) of
                        true -> -1;
                        false -> xal_dup_skip_bar(S, al_wrap((I + 2)), N)
                    end;
                    false -> xal_dup_skip_bar(S, al_wrap((I + 1)), N)
                end
            end
    end.

%% Fast zero-AST depth-0 scanner extracting top-level `(def|defun|def-|defun-local name ...)` entries,
%% returning `(t . defs)` or `(nil . nil)` when rare escapes, `#(`, dotted pairs, dangling quotes, or syntax require full `parse-lisp` fallback.
xal_dup_fast_loop(S, I, N, Depth, St, IsPub, Qp, Acc) ->
    case (I >= N) of
        true ->
            case ((Depth =:= 0) andalso (not al_truthy(Qp))) of
                true -> [true | lists:reverse(Acc)];
                false -> [nil]
            end;
        false ->
            C = al_at(S, I),
            case ((C =:= 32) orelse (C =:= 10) orelse (C =:= 9) orelse (C =:= 13)) of
                true -> xal_dup_fast_loop(S, bytes_skip_ws(S, al_wrap((I + 1))), N, Depth, St, IsPub, Qp, Acc);
                false -> case (C < 32) of
                    true -> [nil];
                    false -> case (C =:= 59) of
                        true -> Nl = bytes_find_byte(S, al_wrap((I + 1)), 10),
                        xal_dup_fast_loop(
                            S,
                            case (Nl < 0) of
                                true -> N;
                                false -> al_wrap((Nl + 1))
                            end,
                            N,
                            Depth,
                            St,
                            IsPub,
                            Qp,
                            Acc
                        );
                        false -> case (C =:= 34) of
                            true -> Ni = xal_dup_skip_str(S, al_wrap((I + 1)), N),
                            case (Ni < 0) of
                                true -> [nil];
                                false ->
                                    xal_dup_fast_loop(
                                        S,
                                        Ni,
                                        N,
                                        Depth,
                                        case ((St =:= 1) orelse (St =:= 2)) of
                                            true -> 0;
                                            false -> St
                                        end,
                                        case ((St =:= 1) orelse (St =:= 2)) of
                                            true -> nil;
                                            false -> IsPub
                                        end,
                                        nil,
                                        Acc
                                    )
                            end;
                            false -> case (C =:= 124) of
                                true -> case ((St =:= 1) orelse (St =:= 2)) of
                                    true -> [nil];
                                    false ->
                                        Ni_1 = xal_dup_skip_bar(S, al_wrap((I + 1)), N),
                                        case (Ni_1 < 0) of
                                            true -> [nil];
                                            false -> xal_dup_fast_loop(S, Ni_1, N, Depth, St, IsPub, nil, Acc)
                                        end
                                end;
                                false -> case ((C =:= 39) orelse (C =:= 96)) of
                                    true -> case ((St =:= 1) orelse (St =:= 2) orelse (Depth =:= 0)) of
                                        true -> [nil];
                                        false -> xal_dup_fast_loop(S, al_wrap((I + 1)), N, Depth, St, IsPub, true, Acc)
                                    end;
                                    false -> case (C =:= 44) of
                                        true -> case ((St =:= 1) orelse (St =:= 2) orelse (Depth =:= 0)) of
                                            true -> [nil];
                                            false ->
                                                Ni_2 = case ((al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 64)) of
                                                    true -> al_wrap((I + 2));
                                                    false -> al_wrap((I + 1))
                                                end,
                                                xal_dup_fast_loop(S, Ni_2, N, Depth, St, IsPub, true, Acc)
                                        end;
                                        false -> case ((C =:= 35) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 40)) of
                                            true -> [nil];
                                            false -> case (C =:= 40) of
                                                true -> case (Depth =:= 0) of
                                                    true -> xal_dup_fast_loop(S, al_wrap((I + 1)), N, 1, 1, nil, nil, Acc);
                                                    false -> case (St =:= 2) of
                                                        true -> [nil];
                                                        false -> xal_dup_fast_loop(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)), 0, nil, nil, Acc)
                                                    end
                                                end;
                                                false -> case (C =:= 41) of
                                                    true -> case ((Depth =< 0) orelse al_truthy(Qp)) of
                                                        true -> [nil];
                                                        false -> xal_dup_fast_loop(S, al_wrap((I + 1)), N, al_wrap((Depth - 1)), 0, nil, nil, Acc)
                                                    end;
                                                    false -> E = bytes_scan_atom(S, al_wrap((I + 1))),
                                                    case ((al_wrap((E - I)) =:= 1) andalso (C =:= 46)) of
                                                        true -> [nil];
                                                        false -> case (St =:= 1) of
                                                            true -> Tok = string:lowercase(al_sub(S, I, E)),
                                                            case ((Tok =:= "def") orelse (Tok =:= "defun")) of
                                                                true -> xal_dup_fast_loop(S, E, N, Depth, 2, true, nil, Acc);
                                                                false -> case ((Tok =:= "def-") orelse (Tok =:= "defun-local")) of
                                                                    true -> xal_dup_fast_loop(S, E, N, Depth, 2, nil, nil, Acc);
                                                                    false -> xal_dup_fast_loop(S, E, N, Depth, 0, nil, nil, Acc)
                                                                end
                                                            end;
                                                            false -> case (St =:= 2) of
                                                                true -> Nm = string:lowercase(al_sub(S, I, E)),
                                                                case ((al_len(Nm) =:= 0) orelse
                                                                    (C =:= 35) orelse
                                                                    (Nm =:= ".") orelse
                                                                    (Nm =:= "nil") orelse
                                                                    ((C >= 48) andalso (C =< 57)) orelse
                                                                    (((C =:= 45) orelse (C =:= 43)) andalso
                                                                        (al_len(Nm) > 1) andalso
                                                                        ((al_at(S, al_wrap((I + 1))) =:= 46) orelse
                                                                            ((al_at(S, al_wrap((I + 1))) >= 48) andalso (al_at(S, al_wrap((I + 1))) =< 57))))) of
                                                                    true -> [nil];
                                                                    false -> xal_dup_fast_loop(S, E, N, Depth, 0, nil, nil, [[Nm | IsPub] | Acc])
                                                                end;
                                                                false -> xal_dup_fast_loop(S, E, N, Depth, 0, nil, nil, Acc)
                                                            end
                                                        end
                                                    end
                                                end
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

%% Extract top-level def entries using the zero-AST fast scanner, falling back to full `parse-lisp` on rare syntax.
% !caps: !try
xal_dup_defs_for_src(Src) ->
    N = al_len(Src),
    Start = xal_skip_shebang(Src, N),
    Fr = xal_dup_fast_loop(Src, Start, N, 0, 0, nil, nil, nil),
    case al_truthy(al_car(Fr)) of
        true -> al_cdr(Fr);
        false ->
            Pr = xal_dup_parse(Src),
            case al_truthy(al_car(Pr)) of
                true -> xal_dup_extract_defs(al_cdr(Pr), nil);
                false -> nil
            end
    end.

%% Actor worker scanning manifest source files in parallel to extract top-level definition lists (catching I/O errors cleanly).
% !caps: (!fs-ro !actors !try)
xal_dup_worker_loop(Parent) ->
    Cont = receive
        nil -> nil;
        Job -> Src = xal_read_input(al_cdr(Job)),
        case (Src =:= nil orelse Src =:= []) of
            true -> (Parent ! al_vec([err, self(), al_car(Job), ("Cannot read " ++ al_cdr(Job))]));
            false -> (Parent ! al_vec([ok, self(), al_car(Job), xal_dup_defs_for_src(Src)]))
        end,
        true
    end,
    case al_truthy(Cont) of
        true -> xal_dup_worker_loop(Parent);
        false -> nil
    end.

%% Spawn n actor workers for parallel duplicate-definition parsing.
% !caps: (!fs-ro !actors !try)
xal_spawn_dup_workers(Parent, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            xal_spawn_dup_workers(
                Parent,
                al_wrap((N - 1)),
                [spawn(fun() -> xal_dup_worker_loop(Parent) end) | Acc]
            )
    end.

%% Coordinator loop feeding indexed file paths to duplicate-scan workers, draining cleanly on worker errors.
% !caps: !actors
xal_dup_pool_loop(RemJobs, Pending, ResMap, FirstErr) ->
    case (Pending =< 0) of
        true -> {values, ResMap, FirstErr};
        false ->
            Msg = receive
                {al_vec, [ok, Wpid, Idx, Defs]} -> al_vec([ok, Wpid, Idx, Defs]);
                {al_vec, [err, Wpid_1, Idx_1, Err]} -> al_vec([err, Wpid_1, Idx_1, Err])
            end,
            Tag = al_at(Msg, 0),
            Wpid_2 = al_at(Msg, 1),
            Idx_2 = al_at(Msg, 2),
            Val = al_at(Msg, 3),
            Nerr = case ((FirstErr =:= nil orelse FirstErr =:= []) andalso (Tag =:= err)) of
                true ->
                    case is_list(Val) of
                        true -> Val;
                        false -> format_sexp(Val)
                    end;
                false -> FirstErr
            end,
            Nmap = case (Tag =:= ok) of
                true -> al_put(ResMap, Idx_2, Val);
                false -> ResMap
            end,
            case ((RemJobs =:= nil orelse RemJobs =:= []) orelse (not (Nerr =:= nil orelse Nerr =:= []))) of
                true ->
                    (Wpid_2 ! nil),
                    xal_dup_pool_loop(nil, al_wrap((Pending - 1)), Nmap, Nerr);
                false ->
                    (Wpid_2 ! al_car(RemJobs)),
                    xal_dup_pool_loop(al_cdr(RemJobs), Pending, Nmap, Nerr)
            end
    end.

%% Merge one file's extracted `(name . is-pub)` list into `seen`, returning an error string on collision.
xal_dup_merge_one(Defs, Path, Seen, Strict) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Seen;
        false ->
            D = al_car(Defs),
            Nm = al_car(D),
            Prev = maps:get(Nm, Seen, nil),
            PubPath = case al_truthy(Prev) of
                true -> al_cdr(Prev);
                false -> nil
            end,
            case (al_truthy(Strict) andalso al_truthy(Prev) andalso (not (al_car(Prev) =:= Path))) of
                true -> ("Duplicate definition of " ++ Nm ++ " (in " ++ al_car(Prev) ++ " and " ++ Path ++ ")");
                false -> case (al_truthy(al_cdr(D)) andalso al_truthy(PubPath) andalso (not (PubPath =:= Path))) of
                    true -> ("Duplicate definition of " ++ Nm ++ " (in " ++ PubPath ++ " and " ++ Path ++ ")");
                    false -> xal_dup_merge_one(
                        al_cdr(Defs),
                        Path,
                        al_put(Seen, Nm, [case al_truthy(Prev) of
                            true -> al_car(Prev);
                            false -> Path
                        end | case al_truthy(al_cdr(D)) of
                            true ->
                                case al_truthy(PubPath) of
                                    true -> PubPath;
                                    false -> Path
                                end;
                            false -> PubPath
                        end]),
                        Strict
                    )
                end
            end
    end.

%% Merge per-file extracted definition lists in deterministic manifest order to detect cross-file duplicates.
xal_dup_merge_all(Paths, Idx, ResMap, Seen, Strict) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> nil;
        false ->
            R = xal_dup_merge_one(maps:get(Idx, ResMap, nil), al_car(Paths), Seen, Strict),
            case is_list(R) of
                true -> R;
                false -> xal_dup_merge_all(al_cdr(Paths), al_wrap((Idx + 1)), ResMap, R, Strict)
            end
    end.

%% Check manifest source files for cross-file duplicate public definitions, reusing preloaded src-map and avoiding actor overhead on small manifests.
% !caps: (!fs-ro !try)
xal_dup_scan_srcs_seq(Paths, Idx, SrcMap, Seen, Strict) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> nil;
        false ->
            P = al_car(Paths),
            Cached = case al_truthy(SrcMap) of
                true -> maps:get(Idx, SrcMap, nil);
                false -> nil
            end,
            Src = case al_truthy(Cached) of
                true -> Cached;
                false -> xal_read_input(P)
            end,
            case (Src =:= nil orelse Src =:= []) of
                true -> ("Cannot read source during duplicate check: " ++ P);
                false ->
                    R = xal_dup_merge_one(xal_dup_defs_for_src(Src), P, Seen, Strict),
                    case is_list(R) of
                        true -> R;
                        false -> xal_dup_scan_srcs_seq(al_cdr(Paths), al_wrap((Idx + 1)), SrcMap, R, Strict)
                    end
            end
    end.

%% Check manifest source files for cross-file duplicate public definitions, fast-pathing in-memory src-map sequentially.
% !caps: (!fs-ro !actors !try)
xal_manifest_dup_err_with_srcs(Paths, Workers, SrcMap) ->
    case ((not (SrcMap =:= nil orelse SrcMap =:= [])) orelse
        (Workers =< 1) orelse
        (Paths =:= nil orelse Paths =:= []) orelse
        al_null(al_cdr(Paths))) of
        true -> xal_dup_scan_srcs_seq(Paths, 0, SrcMap, #{}, nil);
        false -> xal_manifest_dup_err_par(Paths, Workers)
    end.

%% Check manifest source files for cross-file duplicate public definitions in parallel when workers > 1.
% !caps: (!fs-ro !actors !try)
xal_manifest_dup_err_par(Paths, Workers) ->
    case ((Workers =< 1) orelse (Paths =:= nil orelse Paths =:= []) orelse al_null(al_cdr(Paths))) of
        true -> xal_dup_scan_files(Paths, #{}, nil);
        false ->
            Jobs = xal_mk_idx_path_jobs(Paths, 0, nil),
            Nw = xal_min2(Workers, xal_list_len(Jobs)),
            Pids = xal_spawn_dup_workers(self(), Nw, nil),
            {values, Rem, Pend} = xal_dispatch_init(Pids, Jobs, 0),
            {values, ResMap, Werr} = xal_dup_pool_loop(Rem, Pend, #{}, nil),
            case (not (Werr =:= nil orelse Werr =:= [])) of
                true -> ("Cannot read source during duplicate check: " ++ Werr);
                false -> xal_dup_merge_all(Paths, 0, ResMap, #{}, nil)
            end
    end.

%% Check manifest source files for cross-file duplicate public definitions (private helpers are unit-scoped in XAO).
% !caps: !fs-ro
% -spec xal_manifest_dup_err(xal_strlist()) -> any().
xal_manifest_dup_err(Paths) ->
    xal_dup_scan_files(Paths, #{}, nil).

%% Read and resolve all source file paths from an Alien manifest file.
% !caps: !fs-ro
% -spec xal_read_manifest(string()) -> any().
xal_read_manifest(ManifestPath) ->
    case al_null(sys_stat(ManifestPath)) of
        true -> {values, nil, ("Manifest file not found: " ++ ManifestPath)};
        false ->
            Text = read_file(ManifestPath),
            xal_read_manifest_loop(Text, 0, al_len(Text), xal_path_dirname(ManifestPath), nil)
    end.

%% Construct the 64-byte ELF64 ET_EXEC header for x86-64 (EM_X86_64) or AArch64 (EM_AARCH64).
% -spec xal_pack_ehdr_arch(integer(), boolean()) -> string().
xal_pack_ehdr_arch(EntryVa, IsA64) ->
    bytes_concat(
        [
            bytes_byte(127),
            "ELF",
            bytes_byte(2),
            bytes_byte(1),
            bytes_byte(1),
            bytes_byte(0),
            bytes_u64(0),
            bytes_u32(
                case al_truthy(IsA64) of
                    true -> 11993090;
                    false -> 4063234
                end
            ),
            bytes_u32(1),
            bytes_u64(EntryVa),
            bytes_u64(64),
            bytes_u64(0),
            bytes_u32(0),
            bytes_u32(3670080),
            bytes_u32(2),
            bytes_u32(0)
        ]
    ).

%% Construct the default x86-64 64-byte ELF64 executable header.
% -spec xal_pack_ehdr(integer()) -> string().
xal_pack_ehdr(EntryVa) ->
    xal_pack_ehdr_arch(EntryVa, nil).

%% Construct a 56-byte PT_LOAD ELF64 program header with explicit alignment (4 KiB x86-64, 64 KiB AArch64).
% -spec xal_pack_phdr_align(integer(), integer(), integer(), integer(), integer(), integer()) -> string().
xal_pack_phdr_align(Flags, Off, Vaddr, Filesz, Memsz, Palign) ->
    bytes_concat(
        [
            bytes_u32(1),
            bytes_u32(Flags),
            bytes_u64(Off),
            bytes_u64(Vaddr),
            bytes_u64(Vaddr),
            bytes_u64(Filesz),
            bytes_u64(Memsz),
            bytes_u64(Palign)
        ]
    ).

%% Construct a 4 KiB-aligned PT_LOAD ELF64 program header.
% -spec xal_pack_phdr(integer(), integer(), integer(), integer(), integer()) -> string().
xal_pack_phdr(Flags, Off, Vaddr, Filesz, Memsz) ->
    xal_pack_phdr_align(Flags, Off, Vaddr, Filesz, Memsz, 4096).

%% Register packed global defs-bin into sym-va HAMT, checking [0, sec-len] bounds
% -spec xal_reg_defs_loop(string(), integer(), integer(), integer(), integer(), string(), string(), xal_intmap()) -> list().
xal_reg_defs_loop(DefsBin, Pos, N, BaseVa, SecLen, ObjId, Kind, SymVa) ->
    case (Pos >= N) of
        true -> al_vec([SymVa, nil]);
        false ->
            DefOff = xal_read_u32_at(DefsBin, Pos),
            Slen = xal_read_u32_at(DefsBin, al_wrap((Pos + 4))),
            S0 = al_wrap((Pos + 8)),
            Sym = xal_read_slice_at(DefsBin, S0, Slen, "def sym"),
            S1 = al_wrap((S0 + Slen)),
            case ((DefOff < 0) orelse (DefOff > SecLen)) of
                true ->
                    al_vec([
                        nil,
                        bytes_concat(["Object ", ObjId, ": ", Kind, " ", Sym, " offset ", al_str(DefOff), " out of range"])
                    ]);
                false ->
                    xal_reg_defs_loop(
                        DefsBin,
                        S1,
                        N,
                        BaseVa,
                        SecLen,
                        ObjId,
                        Kind,
                        al_put(SymVa, Sym, al_wrap((BaseVa + DefOff)))
                    )
            end
    end.

%% Register a section's packed global definitions into the global symbol-to-VA map.
% -spec xal_reg_defs(string(), integer(), integer(), list(), xal_intmap()) -> any().
xal_reg_defs(DefsBin, BaseVa, SecLen, Meta, SymVa) ->
    R = xal_reg_defs_loop(
        DefsBin,
        0,
        al_len(DefsBin),
        BaseVa,
        SecLen,
        al_at(Meta, 0),
        al_at(Meta, 1),
        SymVa
    ),
    {values, al_at(R, 0), al_at(R, 1)}.

%% Index objects as (idx . obj)
% -spec xal_idx_list(list(A), integer(), list({integer(), A})) -> list({integer(), A}).
xal_idx_list(Xs, Idx, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xal_idx_list(al_cdr(Xs), al_wrap((Idx + 1)), [[Idx | al_car(Xs)] | Acc])
    end.

%% Detect and validate homogeneous target architecture across input objects
% -spec xal_detect_arch_loop(xal_veclist(), boolean(), boolean()) -> any().
xal_detect_arch_loop(Objs, SeenX64, SeenA64) ->
    case (Objs =:= nil orelse Objs =:= []) of
        true ->
            case (al_truthy(SeenX64) andalso al_truthy(SeenA64)) of
                true -> {values, nil, "Cannot link mixed x86-64 and aarch64 objects"};
                false -> {values, SeenA64, nil}
            end;
        false ->
            Obj = al_car(Objs),
            A64 = al_vec_get_or(Obj, 22, nil),
            Nx64 = case SeenX64 of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not al_truthy(A64))
            end,
            Na64 = case SeenA64 of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> A64 end,
            case (al_truthy(Nx64) andalso al_truthy(Na64)) of
                true -> {values, nil, "Cannot link mixed x86-64 and aarch64 objects"};
                false -> xal_detect_arch_loop(al_cdr(Objs), Nx64, Na64)
            end
    end.

%% Verify all input XaoObjects share one target architecture (x86-64 or aarch64), rejecting mixed links.
% -spec xal_detect_arch(xal_veclist()) -> any().
xal_detect_arch(Objs) ->
    xal_detect_arch_loop(Objs, nil, nil).

%% Collect matching `xa_top_<suffix>` symbols present in `sym-va` for each `xa_init_<suffix>` entry in object order.
xal_collect_top_syms(InitSyms, SymVa, Acc) ->
    case (InitSyms =:= nil orelse InitSyms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Isym = al_car(InitSyms),
            N = al_len(Isym),
            case ((N >= 8) andalso al_truthy(string_eq_at(Isym, 0, "xa_init_"))) of
                true ->
                    Tsym = ("xa_top_" ++ al_sub(Isym, 8, N)),
                    xal_collect_top_syms(
                        al_cdr(InitSyms),
                        SymVa,
                        case al_truthy(maps:get(Tsym, SymVa, nil)) of
                            true -> [Tsym | Acc];
                            false -> Acc
                        end
                    );
                false -> xal_collect_top_syms(al_cdr(InitSyms), SymVa, Acc)
            end
    end.

%% Pass 1a: Lay out .text & register global text_defs, recording per-idx text-off
% -spec xal_p1_text(list(xal_idxobjpair()), integer(), xal_intmap(), xal_idxintmap(), xal_strlist(), list(xal_idxobjpair()), list(xal_idxobjpair()), boolean(), any()) -> list().
xal_p1_text(Iobjs, CurOff, SymVa, ToffsMap, InitSymsRev, RtRev, NonrtRev, IsA64, VenCounts) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true ->
            Pad = xal_align_pad(CurOff, 16),
            InitOff = al_wrap((CurOff + Pad)),
            BaseInitSyms = lists:reverse(InitSymsRev),
            TopSyms = xal_collect_top_syms(BaseInitSyms, SymVa, nil),
            InitSyms = case (TopSyms =:= nil orelse TopSyms =:= []) of
                true -> BaseInitSyms;
                false -> case al_truthy(maps:get("rt_freeze_const_globals", SymVa, nil)) of
                    true -> (BaseInitSyms ++ ["rt_freeze_const_globals" | TopSyms]);
                    false -> (BaseInitSyms ++ TopSyms)
                end
            end,
            NInit = xal_list_len(InitSyms),
            SymVa2 = al_put(SymVa, "xa_init_program", al_wrap((4194304 + InitOff))),
            InitEnd = case al_truthy(IsA64) of
                true -> al_wrap((InitOff + al_wrap((28 + al_wrap((NInit * 4))))));
                false -> al_wrap((InitOff + al_wrap((10 + al_wrap((NInit * 5))))))
            end,
            NInitVen = case (al_truthy(IsA64) andalso al_truthy(VenCounts)) of
                true -> al_map_get_or(VenCounts, -1, 0);
                false -> 0
            end,
            Codeend = al_wrap((InitEnd + al_wrap((NInitVen * 16)))),
            case (al_truthy(IsA64) andalso (al_wrap((Codeend - InitOff)) > 134217724)) of
                true ->
                    al_vec([
                        nil,
                        nil,
                        0,
                        0,
                        nil,
                        nil,
                        nil,
                        "xa_init_program: AArch64 .text + veneers exceeds 134217724 bytes",
                        0
                    ]);
                false ->
                    al_vec([
                        ToffsMap,
                        InitSyms,
                        InitOff,
                        InitEnd,
                        SymVa2,
                        lists:reverse(RtRev),
                        lists:reverse(NonrtRev),
                        nil,
                        Codeend
                    ])
            end;
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            ObjId = al_at(Obj, 0),
            InitSym = al_at(Obj, 1),
            IsRt = al_at(Obj, 2),
            Tlen = al_len(al_at(Obj, 3)),
            Tdefs = al_at(Obj, 7),
            NVen = case (al_truthy(IsA64) andalso al_truthy(VenCounts)) of
                true -> al_map_get_or(VenCounts, Idx, 0);
                false -> 0
            end,
            Vbytes = al_wrap((NVen * 16)),
            case (al_truthy(IsA64) andalso (not ((Tlen band 3) =:= 0))) of
                true -> al_vec([
                    nil,
                    nil,
                    0,
                    0,
                    nil,
                    nil,
                    nil,
                    ("Object " ++ ObjId ++ ": malformed AArch64 .text length (not a multiple of 4)"),
                    0
                ]);
                false -> case (al_truthy(IsA64) andalso (al_wrap((Tlen + Vbytes)) > 134217724)) of
                    true -> al_vec([
                        nil,
                        nil,
                        0,
                        0,
                        nil,
                        nil,
                        nil,
                        ("Object " ++ ObjId ++ ": AArch64 .text + veneers exceeds 134217724 bytes"),
                        0
                    ]);
                    false -> Pad_1 = xal_align_pad(CurOff, 16),
                    ObjOff = al_wrap((CurOff + Pad_1)),
                    {values, SymVa2_1, Err} = xal_reg_defs(Tdefs, al_wrap((4194304 + ObjOff)), Tlen, al_vec([ObjId, "TEXT_DEF"]), SymVa),
                    case al_truthy(Err) of
                        true -> al_vec([nil, nil, 0, 0, nil, nil, nil, Err, 0]);
                        false ->
                            NInits = case (al_truthy(InitSym) andalso
                                (not (InitSym =:= "")) andalso
                                (not (InitSym =:= "NONE")) andalso
                                (not (InitSym =:= "_start"))) of
                                true -> [InitSym | InitSymsRev];
                                false -> InitSymsRev
                            end,
                            NRt = case al_truthy(IsRt) of
                                true -> [Pair | RtRev];
                                false -> RtRev
                            end,
                            NNrt = case al_truthy(IsRt) of
                                true -> NonrtRev;
                                false -> [Pair | NonrtRev]
                            end,
                            xal_p1_text(
                                al_cdr(Iobjs),
                                al_wrap((ObjOff + al_wrap((Tlen + Vbytes)))),
                                SymVa2_1,
                                al_put(ToffsMap, Idx, ObjOff),
                                NInits,
                                NRt,
                                NNrt,
                                IsA64,
                                VenCounts
                            )
                    end
                end
            end
    end.

%% Start Pass 1a .text layout immediately after the 176-byte ELF64 header and two program headers.
% -spec xal_p1_text_start(list(xal_idxobjpair()), boolean(), any()) -> list().
xal_p1_text_start(Iobjs, IsA64, VenCounts) ->
    xal_p1_text(Iobjs, 176, #{}, #{}, nil, nil, nil, IsA64, VenCounts).

%% AArch64 per-object x16 veneer island planner (deduplicated by target VA per object)
%% Reserve a 16-byte deduplicated x16 branch veneer slot when an AArch64 branch target exceeds threshold distance.
% -spec xal_a64_add_veneer(integer(), integer(), integer(), xal_idxintmap(), xal_intlist(), integer()) -> any().
xal_a64_add_veneer(Tva, Pc, Thresh, Vmap, VlistRev, NextVoff) ->
    Delta = al_wrap((Tva - Pc)),
    AbsD = case (Delta < 0) of
        true -> al_wrap((0 - Delta));
        false -> Delta
    end,
    case ((AbsD >= Thresh) andalso al_null(maps:get(Tva, Vmap, nil))) of
        true ->
            Vva = al_wrap((4194304 + NextVoff)),
            {values, al_put(Vmap, Tva, Vva), [Tva | VlistRev], al_wrap((NextVoff + 16))};
        false -> {values, Vmap, VlistRev, NextVoff}
    end.

%% Scan an object's AArch64 CALL26/JUMP26 relocations to plan out-of-range x16 veneer slots.
% -spec xal_a64_scan_obj_rels(string(), integer(), integer(), integer(), xal_strv256(), xal_intmap(), integer(), xal_idxintmap(), xal_intlist(), integer()) -> any().
xal_a64_scan_obj_rels(Tr, Pos, Rlen, ObjOff, SymV256, SymVa, Thresh, Vmap, VlistRev, NextVoff) ->
    case (Pos >= Rlen) of
        true -> {values, Vmap, VlistRev, NextVoff};
        false ->
            RawOff = xal_read_u32_at(Tr, Pos),
            Tc = xal_read_u32_at(Tr, al_wrap((Pos + 4))),
            Kind = ((RawOff bsr 29) band 7),
            RelOff = (RawOff band 536870911),
            case ((Kind =:= 0) orelse (Kind =:= 1)) of
                true ->
                    Tva = case (Tc >= 2147483648) of
                        true ->
                            case (((Tc bsr 29) band 3) =:= 0) of
                                true -> al_wrap((4194304 + al_wrap((ObjOff + (Tc band 536870911)))));
                                false -> nil
                            end;
                        false -> maps:get(xal_v256_ref(SymV256, Tc), SymVa, nil)
                    end,
                    case (Tva =:= nil orelse Tva =:= []) of
                        true ->
                            xal_a64_scan_obj_rels(
                                Tr,
                                al_wrap((Pos + 8)),
                                Rlen,
                                ObjOff,
                                SymV256,
                                SymVa,
                                Thresh,
                                Vmap,
                                VlistRev,
                                NextVoff
                            );
                        false ->
                            Pc = al_wrap((4194304 + al_wrap((ObjOff + RelOff)))),
                            {values, Vm2, Vl2, Nv2} = xal_a64_add_veneer(Tva, Pc, Thresh, Vmap, VlistRev, NextVoff),
                            xal_a64_scan_obj_rels(Tr, al_wrap((Pos + 8)), Rlen, ObjOff, SymV256, SymVa, Thresh, Vm2, Vl2, Nv2)
                    end;
                false ->
                    xal_a64_scan_obj_rels(
                        Tr,
                        al_wrap((Pos + 8)),
                        Rlen,
                        ObjOff,
                        SymV256,
                        SymVa,
                        Thresh,
                        Vmap,
                        VlistRev,
                        NextVoff
                    )
            end
    end.

%% Pre-unpack external relocation symbol vectors for all objects with .text relocations before AArch64 veneer layout.
% -spec xal_build_sym_v256_map(list(xal_idxobjpair()), #{integer() => xal_strv256()}) -> #{integer() => xal_strv256()}.
xal_build_sym_v256_map(Iobjs, Acc) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> Acc;
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            case (al_len(al_at(Obj, 11)) > 0) of
                true -> xal_build_sym_v256_map(al_cdr(Iobjs), al_put(Acc, Idx, xal_unpack_syms_v256(al_at(Obj, 13))));
                false -> xal_build_sym_v256_map(al_cdr(Iobjs), Acc)
            end
    end.

%% Compute per-object AArch64 veneer tables and slot counts across all linked objects.
% -spec xal_a64_scan_objs(list(xal_idxobjpair()), xal_idxintmap(), #{integer() => xal_strv256()}, xal_intmap(), integer(), #{integer() => xal_idxintmap()}, #{integer() => xal_intlist()}, xal_idxintmap()) -> any().
xal_a64_scan_objs(Iobjs, ToffsMap, SymV256Map, SymVa, Thresh, ObjVmaps, ObjVlists, VenCounts) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> {values, ObjVmaps, ObjVlists, VenCounts};
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            Tr = al_at(Obj, 11),
            Rlen = al_len(Tr),
            case (Rlen =:= 0) of
                true ->
                    xal_a64_scan_objs(
                        al_cdr(Iobjs),
                        ToffsMap,
                        SymV256Map,
                        SymVa,
                        Thresh,
                        ObjVmaps,
                        ObjVlists,
                        VenCounts
                    );
                false ->
                    SymV256 = maps:get(Idx, SymV256Map, nil),
                    ObjOff = maps:get(Idx, ToffsMap, nil),
                    VenStart = al_wrap((ObjOff + al_len(al_at(Obj, 3)))),
                    {values, Vm2, VlRev, _Nv2} = xal_a64_scan_obj_rels(Tr, 0, Rlen, ObjOff, SymV256, SymVa, Thresh, #{}, nil, VenStart),
                    case (VlRev =:= nil orelse VlRev =:= []) of
                        true ->
                            xal_a64_scan_objs(
                                al_cdr(Iobjs),
                                ToffsMap,
                                SymV256Map,
                                SymVa,
                                Thresh,
                                ObjVmaps,
                                ObjVlists,
                                VenCounts
                            );
                        false ->
                            Vl = lists:reverse(VlRev),
                            xal_a64_scan_objs(
                                al_cdr(Iobjs),
                                ToffsMap,
                                SymV256Map,
                                SymVa,
                                Thresh,
                                al_put(ObjVmaps, Idx, Vm2),
                                al_put(ObjVlists, Idx, Vl),
                                al_put(VenCounts, Idx, xal_list_len(Vl))
                            )
                    end
            end
    end.

%% Scan synthesized xa_init_program AArch64 BL calls and reserve veneer slots for out-of-range init targets.
% -spec xal_a64_scan_inits(xal_strlist(), integer(), xal_intmap(), integer(), xal_idxintmap(), xal_intlist(), integer()) -> any().
xal_a64_scan_inits(InitSyms, CurOff, SymVa, Thresh, Vmap, VlistRev, NextVoff) ->
    case (InitSyms =:= nil orelse InitSyms =:= []) of
        true -> {values, Vmap, VlistRev, NextVoff};
        false ->
            Tva = maps:get(al_car(InitSyms), SymVa, nil),
            Pc = al_wrap((4194304 + CurOff)),
            case (Tva =:= nil orelse Tva =:= []) of
                true -> xal_a64_scan_inits(al_cdr(InitSyms), al_wrap((CurOff + 4)), SymVa, Thresh, Vmap, VlistRev, NextVoff);
                false ->
                    {values, Vm2, Vl2, Nv2} = xal_a64_add_veneer(Tva, Pc, Thresh, Vmap, VlistRev, NextVoff),
                    xal_a64_scan_inits(al_cdr(InitSyms), al_wrap((CurOff + 4)), SymVa, Thresh, Vm2, Vl2, Nv2)
            end
    end.

%% Plan all per-object and xa_init_program AArch64 veneers for the current .text layout iteration.
% -spec xal_collect_a64_veneers(list(xal_idxobjpair()), xal_idxintmap(), #{integer() => xal_strv256()}, xal_intmap(), integer(), xal_strlist(), integer(), integer()) -> list().
xal_collect_a64_veneers(Iobjs, ToffsMap, SymV256Map, SymVa, InitOff, InitSyms, InitEnd, Thresh) ->
    {values, ObjVmaps, ObjVlists, Vc1} = xal_a64_scan_objs(Iobjs, ToffsMap, SymV256Map, SymVa, Thresh, #{}, #{}, #{}),
    {values, InitVmap, InitVlRev, Codeend} = xal_a64_scan_inits(InitSyms, al_wrap((InitOff + 16)), SymVa, Thresh, #{}, nil, InitEnd),
    InitVl = lists:reverse(InitVlRev),
    Vc2 = case (InitVl =:= nil orelse InitVl =:= []) of
        true -> Vc1;
        false -> al_put(Vc1, -1, xal_list_len(InitVl))
    end,
    al_vec([ObjVmaps, ObjVlists, InitVmap, InitVl, Codeend, Vc2]).

%% Check whether two fixnum-keyed maps hold equal values for every listed key.
% -spec xal_map_fx_keys_eq(xal_intlist(), xal_idxintmap(), xal_idxintmap()) -> boolean().
xal_map_fx_keys_eq(Ks, M1, M2) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            K = al_car(Ks),
            case (maps:get(K, M1, nil) =:= maps:get(K, M2, nil)) of
                true -> xal_map_fx_keys_eq(al_cdr(Ks), M1, M2);
                false -> nil
            end
    end.

%% Test structural equality of two per-object veneer-count maps for fixed-point convergence.
% -spec xal_map_fx_eq(xal_idxintmap(), xal_idxintmap()) -> boolean().
xal_map_fx_eq(M1, M2) ->
    case (al_len(M1) =:= al_len(M2)) of
        true ->
            xal_map_fx_keys_eq(maps:keys(M1), M1, M2);
        false -> nil
    end.

%% Iterate AArch64 .text layout and veneer planning (up to 64 rounds) until veneer counts reach a fixed point.
% -spec xal_p1_layout_a64_loop(list(xal_idxobjpair()), #{integer() => xal_strv256()}, integer(), xal_idxintmap(), integer()) -> list().
xal_p1_layout_a64_loop(Iobjs, SymV256Map, Thresh, VenCounts, Iter) ->
    case (Iter >= 64) of
        true ->
            al_vec([
                nil,
                nil,
                0,
                0,
                nil,
                nil,
                nil,
                nil,
                nil,
                nil,
                nil,
                0,
                "AArch64 veneer layout failed to converge"
            ]);
        false ->
            R = xal_p1_text_start(Iobjs, true, VenCounts),
            Err1 = al_at(R, 7),
            case al_truthy(Err1) of
                true -> al_vec([nil, nil, 0, 0, nil, nil, nil, nil, nil, nil, nil, 0, Err1]);
                false ->
                    ToffsMap = al_at(R, 0),
                    InitSyms = al_at(R, 1),
                    InitOff = al_at(R, 2),
                    InitEnd = al_at(R, 3),
                    SymVa1 = al_at(R, 4),
                    RtIobjs = al_at(R, 5),
                    NonrtIobjs = al_at(R, 6),
                    Codeend0 = al_at(R, 8),
                    Vres = xal_collect_a64_veneers(Iobjs, ToffsMap, SymV256Map, SymVa1, InitOff, InitSyms, InitEnd, Thresh),
                    NewVc = al_at(Vres, 5),
                    case al_truthy(xal_map_fx_eq(VenCounts, NewVc)) of
                        true ->
                            al_vec([
                                ToffsMap,
                                InitSyms,
                                InitOff,
                                InitEnd,
                                SymVa1,
                                RtIobjs,
                                NonrtIobjs,
                                al_at(Vres, 0),
                                al_at(Vres, 1),
                                al_at(Vres, 2),
                                al_at(Vres, 3),
                                Codeend0,
                                nil
                            ]);
                        false -> xal_p1_layout_a64_loop(Iobjs, SymV256Map, Thresh, NewVc, al_wrap((Iter + 1)))
                    end
            end
    end.

%% Execute Pass 1a .text layout, running iterative veneer convergence on AArch64 or a single pass on x86-64.
% -spec xal_p1_layout_text(list(xal_idxobjpair()), boolean(), integer()) -> list().
xal_p1_layout_text(Iobjs, IsA64, VeneerThresh) ->
    case al_truthy(IsA64) of
        true ->
            SymV256Map = xal_build_sym_v256_map(Iobjs, #{}),
            xal_p1_layout_a64_loop(Iobjs, SymV256Map, VeneerThresh, #{}, 0);
        false ->
            R = xal_p1_text_start(Iobjs, nil, nil),
            al_vec([
                al_at(R, 0),
                al_at(R, 1),
                al_at(R, 2),
                al_at(R, 3),
                al_at(R, 4),
                al_at(R, 5),
                al_at(R, 6),
                nil,
                nil,
                nil,
                nil,
                al_at(R, 8),
                al_at(R, 7)
            ])
    end.

%% Pass 1b: Lay out cdata sections (registers ONLY non-xclo cdata defs; xclo defs resolve lazily!)
% -spec xal_p1_cdata_loop(list(xal_idxobjpair()), integer(), integer(), xal_intmap(), xal_idxintmap()) -> list().
xal_p1_cdata_loop(Iobjs, CurDlen, Datavaddr, SymVa, CvaMap) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> al_vec([CurDlen, SymVa, CvaMap, nil]);
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            ObjId = al_at(Obj, 0),
            Clen = al_len(al_at(Obj, 6)),
            Cdefs = al_at(Obj, 10),
            Crels = al_at(Obj, 12),
            Xdefs = al_at(Obj, 15),
            case ((Clen =:= 0) andalso
                (al_len(Cdefs) =:= 0) andalso
                (al_len(Xdefs) =:= 0) andalso
                (al_len(Crels) =:= 0)) of
                true -> xal_p1_cdata_loop(al_cdr(Iobjs), CurDlen, Datavaddr, SymVa, al_put(CvaMap, Idx, 0));
                false ->
                    Base = al_wrap((CurDlen + xal_align_pad(CurDlen, 8))),
                    Cva = al_wrap((Datavaddr + Base)),
                    {values, SymVa2, Err} = xal_reg_defs(Cdefs, Cva, Clen, al_vec([ObjId, "CDATA_DEF"]), SymVa),
                    case al_truthy(Err) of
                        true -> al_vec([0, nil, nil, Err]);
                        false ->
                            xal_p1_cdata_loop(
                                al_cdr(Iobjs),
                                al_wrap((Base + Clen)),
                                Datavaddr,
                                SymVa2,
                                al_put(CvaMap, Idx, Cva)
                            )
                    end
            end
    end.

%% Lay out a group of objects' .cdata sections (8-byte aligned) and register non-xclo global symbols.
% -spec xal_p1_cdata(list(xal_idxobjpair()), integer(), integer(), xal_intmap(), xal_idxintmap()) -> any().
xal_p1_cdata(Iobjs, CurDlen, Datavaddr, SymVa, CvaMap) ->
    R = xal_p1_cdata_loop(Iobjs, CurDlen, Datavaddr, SymVa, CvaMap),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3)}.

%% Pass 1c: Lay out GDATA or MDATA sections, recording base VA per idx
% -spec xal_p1_gmdata_loop(list(xal_idxobjpair()), integer(), integer(), string(), integer(), integer(), xal_intmap(), xal_idxintmap()) -> list().
xal_p1_gmdata_loop(Iobjs, ByteSlot, DefSlot, Kind, CurDlen, Datavaddr, SymVa, VaMap) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> al_vec([CurDlen, SymVa, VaMap, nil]);
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            ObjId = al_at(Obj, 0),
            Slen = al_len(al_at(Obj, ByteSlot)),
            Defs = al_at(Obj, DefSlot),
            case ((Slen =:= 0) andalso (al_len(Defs) =:= 0)) of
                true ->
                    xal_p1_gmdata_loop(
                        al_cdr(Iobjs),
                        ByteSlot,
                        DefSlot,
                        Kind,
                        CurDlen,
                        Datavaddr,
                        SymVa,
                        al_put(VaMap, Idx, 0)
                    );
                false ->
                    Base = al_wrap((CurDlen + xal_align_pad(CurDlen, 8))),
                    Bva = al_wrap((Datavaddr + Base)),
                    {values, SymVa2, Err} = xal_reg_defs(Defs, Bva, Slen, al_vec([ObjId, Kind]), SymVa),
                    case al_truthy(Err) of
                        true -> al_vec([0, nil, nil, Err]);
                        false ->
                            xal_p1_gmdata_loop(
                                al_cdr(Iobjs),
                                ByteSlot,
                                DefSlot,
                                Kind,
                                al_wrap((Base + Slen)),
                                Datavaddr,
                                SymVa2,
                                al_put(VaMap, Idx, Bva)
                            )
                    end
            end
    end.

%% Lay out contiguous .gdata or .mdata sections across all objects and register their global symbol VAs.
% -spec xal_p1_gmdata_start(list(xal_idxobjpair()), list(), integer(), integer(), xal_intmap()) -> any().
xal_p1_gmdata_start(Iobjs, Spec, CurDlen, Datavaddr, SymVa) ->
    R = xal_p1_gmdata_loop(
        Iobjs,
        al_at(Spec, 0),
        al_at(Spec, 1),
        al_at(Spec, 2),
        CurDlen,
        Datavaddr,
        SymVa,
        #{}
    ),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3)}.

%% Pass 1d: Single-pass direct exports collector (ZERO exp-map HAMT & ZERO sym-va lookups on local exports!)
%% Decode an EXPORT closure/cstring field into a resolved .cdata VA (requiring at least need bytes) or an external symbol string.
% -spec xal_read_exp_va_or_sym(string(), integer(), integer(), integer(), integer()) -> any().
xal_read_exp_va_or_sym(Bin, Pos, CdataVa, CdataLen, Need) ->
    Off = xal_read_u32_at(Bin, Pos),
    case (Off =:= 4294967295) of
        true -> xal_read_str_at(Bin, al_wrap((Pos + 4)));
        false -> case ((Off < 0) orelse (al_wrap((Off + Need)) > CdataLen)) of
            true -> error("export cdata offset out of range");
            false -> {values, al_wrap((CdataVa + Off)), al_wrap((Pos + 4))}
        end
    end.

%% Scan one object's packed EXPORT table, emitting fast-path 24-byte entries unless duplicates or external refs appear.
% -spec xal_collect_exps_obj(string(), integer(), integer(), xal_intpair(), xal_strset(), xal_vecmap(), boolean(), integer(), xal_strlist()) -> list().
xal_collect_exps_obj(Bin, Pos, N, Cinfo, Seen, Dups, HasExt, NExps, Chunks) ->
    case (Pos >= N) of
        true -> al_vec([Seen, Dups, HasExt, NExps, Chunks]);
        false ->
            CdataVa = al_car(Cinfo),
            CdataLen = al_cdr(Cinfo),
            {values, Fn, P1} = xal_read_str_at(Bin, Pos),
            {values, CloV, P2} = xal_read_exp_va_or_sym(Bin, P1, CdataVa, CdataLen, 16),
            {values, CstrV, P3} = xal_read_exp_va_or_sym(Bin, P2, CdataVa, CdataLen, 8),
            Ar = xal_u32_to_i32(xal_read_u32_at(Bin, P3)),
            Np = al_wrap((P3 + 4)),
            ExtNow = case HasExt of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (is_list(CloV) orelse is_list(CstrV))
            end,
            case al_truthy(maps:get(Fn, Seen, nil)) of
                true ->
                    xal_collect_exps_obj(
                        Bin,
                        Np,
                        N,
                        Cinfo,
                        Seen,
                        al_put(Dups, Fn, al_vec([CloV, CstrV, Ar])),
                        ExtNow,
                        NExps,
                        nil
                    );
                false ->
                    Nseen = al_put(Seen, Fn, true),
                    Nch = case (al_truthy(ExtNow) orelse (al_len(Dups) > 0)) of
                        true -> nil;
                        false -> [bytes_u64(Ar) | [bytes_u64(CloV) | [bytes_u64(CstrV) | Chunks]]]
                    end,
                    xal_collect_exps_obj(Bin, Np, N, Cinfo, Nseen, Dups, ExtNow, al_wrap((NExps + 1)), Nch)
            end
    end.

%% Build the 24-byte public xa_exports_table terminator (carrying BTBL magic 1112817986 when BTBL follows).
% -spec xal_exports_term_bytes(boolean()) -> string().
xal_exports_term_bytes(HasBtbl) ->
    case al_truthy(HasBtbl) of
        true -> bytes_concat([bytes_u64(0), bytes_u64(1112817986), bytes_u64(0)]);
        false -> xal_zeros(24)
    end.

%% Collect all objects' exports in a single pass, producing finished xa_exports_table bytes on the fast path.
% -spec xal_collect_exps_all(list(xal_idxobjpair()), xal_idxintmap(), boolean(), xal_strset(), xal_vecmap(), boolean(), integer(), xal_strlist()) -> list().
xal_collect_exps_all(Iobjs, CvaMap, HasBtbl, Seen, Dups, HasExt, NExps, Chunks) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true ->
            FastBytes = case (al_truthy(HasExt) orelse (al_len(Dups) > 0)) of
                true -> nil;
                false -> bytes_concat(lists:reverse([xal_exports_term_bytes(HasBtbl) | Chunks]))
            end,
            al_vec([NExps, Dups, HasExt, FastBytes]);
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            Ebin = al_at(Obj, 14),
            Elen = al_len(Ebin),
            case (Elen =:= 0) of
                true -> xal_collect_exps_all(al_cdr(Iobjs), CvaMap, HasBtbl, Seen, Dups, HasExt, NExps, Chunks);
                false ->
                    R = xal_collect_exps_obj(
                        Ebin,
                        0,
                        Elen,
                        [maps:get(Idx, CvaMap, nil) | al_len(al_at(Obj, 6))],
                        Seen,
                        Dups,
                        HasExt,
                        NExps,
                        Chunks
                    ),
                    xal_collect_exps_all(
                        al_cdr(Iobjs),
                        CvaMap,
                        HasBtbl,
                        al_at(R, 0),
                        al_at(R, 1),
                        al_at(R, 2),
                        al_at(R, 3),
                        al_at(R, 4)
                    )
            end
    end.

%% Run the fast single-pass export collector and report duplicate/external flags for slow-path fallback.
% -spec xal_collect_exps_fast(list(xal_idxobjpair()), xal_idxintmap(), boolean()) -> any().
xal_collect_exps_fast(Iobjs, CvaMap, HasBtbl) ->
    R = xal_collect_exps_all(Iobjs, CvaMap, HasBtbl, #{}, #{}, nil, 0, nil),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3)}.

%% Decode a BTBL closure/cstring field into a resolved .cdata VA (requiring at least need bytes) or an external symbol string.
% -spec xal_read_btbl_va_or_sym(string(), integer(), integer(), integer(), integer()) -> any().
xal_read_btbl_va_or_sym(Bin, Pos, CdataVa, CdataLen, Need) ->
    Off = xal_read_u32_at(Bin, Pos),
    case (Off =:= 4294967295) of
        true -> xal_read_str_at(Bin, al_wrap((Pos + 4)));
        false -> case ((Off < 0) orelse (al_wrap((Off + Need)) > CdataLen)) of
            true -> error("btbl cdata offset out of range");
            false -> {values, al_wrap((CdataVa + Off)), al_wrap((Pos + 4))}
        end
    end.

%% Compute the non-user code barrier VA for one object (covering runtime, init/top/hooks, and veneers), or nil if none.
% -spec xal_obj_barrier_va(list(), integer(), xal_idxintmap(), boolean(), any()) -> any().
xal_obj_barrier_va(Obj, Idx, ToffsMap, IsA64, ObjVlists) ->
    Tlen = al_len(al_at(Obj, 3)),
    Vlist = case (al_truthy(IsA64) andalso al_truthy(ObjVlists)) of
        true -> maps:get(Idx, ObjVlists, nil);
        false -> nil
    end,
    Vbytes = case (Vlist =:= nil orelse Vlist =:= []) of
        true -> 0;
        false -> al_wrap((xal_list_len(Vlist) * 16))
    end,
    TotTlen = al_wrap((Tlen + Vbytes)),
    Ute = case (al_len(Obj) > 24) of
        true -> al_at(Obj, 24);
        false -> nil
    end,
    EffUte = case (not (Ute =:= nil orelse Ute =:= [])) of
        true -> Ute;
        false -> case al_truthy(al_at(Obj, 2)) of
            true -> 0;
            false -> case (Vbytes > 0) of
                true -> Tlen;
                false -> nil
            end
        end
    end,
    case ((not (EffUte =:= nil orelse EffUte =:= [])) andalso (EffUte < TotTlen)) of
        true -> al_wrap((4194304 + al_wrap((maps:get(Idx, ToffsMap, nil) + EffUte))));
        false -> nil
    end.

%% Scan one object's packed BTBL table, emitting 24-byte backtrace entries on the fast path when all refs are local.
% -spec xal_collect_btbl_bin(string(), integer(), integer(), xal_intpair(), boolean(), integer(), xal_strlist()) -> list().
xal_collect_btbl_bin(Bin, Pos, N, Cinfo, HasExt, NBt, Chunks) ->
    case (Pos >= N) of
        true -> al_vec([HasExt, NBt, Chunks]);
        false ->
            CdataVa = al_car(Cinfo),
            CdataLen = al_cdr(Cinfo),
            {values, CloV, P1} = xal_read_btbl_va_or_sym(Bin, Pos, CdataVa, CdataLen, 16),
            {values, CstrV, P2} = xal_read_btbl_va_or_sym(Bin, P1, CdataVa, CdataLen, 1),
            ExtNow = case HasExt of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (is_list(CloV) orelse is_list(CstrV))
            end,
            Nch = case al_truthy(ExtNow) of
                true -> nil;
                false -> [bytes_u64(0) | [bytes_u64(CloV) | [bytes_u64(CstrV) | Chunks]]]
            end,
            xal_collect_btbl_bin(Bin, P2, N, Cinfo, ExtNow, al_wrap((NBt + 1)), Nch)
    end.

%% Scan a legacy non-runtime object's EXPORT table as fallback BTBL entries when the object carries no BTBL section.
% -spec xal_collect_btbl_exp_fallback(string(), integer(), integer(), xal_intpair(), boolean(), integer(), xal_strlist()) -> list().
xal_collect_btbl_exp_fallback(Bin, Pos, N, Cinfo, HasExt, NBt, Chunks) ->
    case (Pos >= N) of
        true -> al_vec([HasExt, NBt, Chunks]);
        false ->
            CdataVa = al_car(Cinfo),
            CdataLen = al_cdr(Cinfo),
            {values, _Fn, P1} = xal_read_str_at(Bin, Pos),
            {values, CloV, P2} = xal_read_btbl_va_or_sym(Bin, P1, CdataVa, CdataLen, 16),
            {values, CstrV, P3} = xal_read_btbl_va_or_sym(Bin, P2, CdataVa, CdataLen, 1),
            _Chk = xal_check_range(Bin, P3, 4, "btbl fallback arity"),
            ExtNow = case HasExt of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (is_list(CloV) orelse is_list(CstrV))
            end,
            Nch = case al_truthy(ExtNow) of
                true -> nil;
                false -> [bytes_u64(0) | [bytes_u64(CloV) | [bytes_u64(CstrV) | Chunks]]]
            end,
            xal_collect_btbl_exp_fallback(Bin, al_wrap((P3 + 4)), N, Cinfo, ExtNow, al_wrap((NBt + 1)), Nch)
    end.

%% Collect all objects' BTBL entries and non-user code barriers in a single pass, building finished BTBL bytes on the fast path.
% -spec xal_collect_btbl_all(list(xal_idxobjpair()), xal_idxintmap(), xal_idxintmap(), boolean(), any(), boolean(), integer(), xal_strlist()) -> list().
xal_collect_btbl_all(Iobjs, CvaMap, ToffsMap, IsA64, ObjVlists, HasExt, NBt, Chunks) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true ->
            FastBytes = case (NBt =:= 0) of
                true -> "";
                false -> case al_truthy(HasExt) of
                    true -> nil;
                    false -> bytes_concat(lists:reverse([xal_zeros(24) | Chunks]))
                end
            end,
            al_vec([NBt, HasExt, FastBytes]);
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            Cinfo = [maps:get(Idx, CvaMap, nil) | al_len(al_at(Obj, 6))],
            Btbin = case (al_len(Obj) > 23) of
                true -> al_at(Obj, 23);
                false -> ""
            end,
            Btlen = al_len(Btbin),
            Ebin = al_at(Obj, 14),
            Elen = al_len(Ebin),
            R = case (Btlen > 0) of
                true -> xal_collect_btbl_bin(Btbin, 0, Btlen, Cinfo, HasExt, NBt, Chunks);
                false -> case ((not al_truthy(al_at(Obj, 2))) andalso (Elen > 0)) of
                    true -> xal_collect_btbl_exp_fallback(Ebin, 0, Elen, Cinfo, HasExt, NBt, Chunks);
                    false -> al_vec([HasExt, NBt, Chunks])
                end
            end,
            Ext1 = al_at(R, 0),
            N1 = al_at(R, 1),
            Ch1 = al_at(R, 2),
            BarVa = xal_obj_barrier_va(Obj, Idx, ToffsMap, IsA64, ObjVlists),
            N2 = case al_truthy(BarVa) of
                true -> al_wrap((N1 + 1));
                false -> N1
            end,
            Ch2 = case ((BarVa =:= nil orelse BarVa =:= []) orelse al_truthy(Ext1)) of
                true -> Ch1;
                false -> [bytes_u64(BarVa) | [bytes_u64(0) | [bytes_u64(1) | Ch1]]]
            end,
            xal_collect_btbl_all(al_cdr(Iobjs), CvaMap, ToffsMap, IsA64, ObjVlists, Ext1, N2, Ch2)
    end.

%% Run the fast single-pass BTBL collector across all objects, returning entry count, external-ref flag, and optional finished bytes.
% -spec xal_collect_btbl_fast(list(xal_idxobjpair()), xal_idxintmap(), xal_idxintmap(), boolean(), any()) -> any().
xal_collect_btbl_fast(Iobjs, CvaMap, ToffsMap, IsA64, ObjVlists) ->
    R = xal_collect_btbl_all(Iobjs, CvaMap, ToffsMap, IsA64, ObjVlists, nil, 0, nil),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2)}.

%% Pass 2a: Resolve external rel-syms-bin -> flat u64 VA string, with lazy xclo:* fallback!
%% Resolve one object's interned external symbols into a packed u64 VA table, recording any missing symbols.
% -spec xal_resolve_obj_syms_loop(string(), integer(), integer(), xal_intmap(), xal_strset(), xal_strlist(), xal_strlist(), boolean()) -> list().
xal_resolve_obj_syms_loop(Bin, Pos, N, SymVa, MissMap, MissRev, VasRev, HadMiss) ->
    case (Pos >= N) of
        true ->
            al_vec([
                case (VasRev =:= nil orelse VasRev =:= []) of
                    true -> "";
                    false -> bytes_concat(lists:reverse(VasRev))
                end,
                MissMap,
                MissRev,
                HadMiss
            ]);
        false ->
            {values, Sym, Npos} = xal_read_str_at(Bin, Pos),
            Va = maps:get(Sym, SymVa, nil),
            case al_truthy(Va) of
                true -> xal_resolve_obj_syms_loop(Bin, Npos, N, SymVa, MissMap, MissRev, [bytes_u64(Va) | VasRev], HadMiss);
                false -> case al_truthy(maps:get(Sym, MissMap, nil)) of
                    true -> xal_resolve_obj_syms_loop(Bin, Npos, N, SymVa, MissMap, MissRev, [bytes_u64(0) | VasRev], true);
                    false -> xal_resolve_obj_syms_loop(
                        Bin,
                        Npos,
                        N,
                        SymVa,
                        al_put(MissMap, Sym, true),
                        [Sym | MissRev],
                        [bytes_u64(0) | VasRev],
                        true
                    )
                end
            end
    end.

%% Resolve an object's rel-syms binary against global sym-va and accumulate unresolved symbol names.
% -spec xal_resolve_obj(string(), xal_intmap(), xal_strset(), xal_strlist()) -> any().
xal_resolve_obj(Rbin, SymVa, MissMap, MissRev) ->
    R = xal_resolve_obj_syms_loop(Rbin, 0, al_len(Rbin), SymVa, MissMap, MissRev, nil, nil),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3)}.

%% Resolve external symbol VA tables for all objects, tracking which objects had unresolved symbols.
% -spec xal_resolve_all_objs_loop(list(xal_idxobjpair()), xal_intmap(), xal_strset(), xal_strlist(), xal_idxstrmap(), list(xal_idxobjpair())) -> list().
xal_resolve_all_objs_loop(Iobjs, SymVa, MissMap, MissRev, VasMap, MissIobjs) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> al_vec([VasMap, MissMap, MissRev, lists:reverse(MissIobjs)]);
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Rbin = al_at(al_cdr(Pair), 13),
            case (al_len(Rbin) =:= 0) of
                true ->
                    xal_resolve_all_objs_loop(
                        al_cdr(Iobjs),
                        SymVa,
                        MissMap,
                        MissRev,
                        al_put(VasMap, Idx, ""),
                        MissIobjs
                    );
                false ->
                    {values, Vbin, Mm2, Mr2, Hmiss} = xal_resolve_obj(Rbin, SymVa, MissMap, MissRev),
                    xal_resolve_all_objs_loop(
                        al_cdr(Iobjs),
                        SymVa,
                        Mm2,
                        Mr2,
                        al_put(VasMap, Idx, Vbin),
                        case al_truthy(Hmiss) of
                            true -> [Pair | MissIobjs];
                            false -> MissIobjs
                        end
                    )
            end
    end.

%% Run Pass 2a symbol resolution across all objects to produce per-object VA tables and missing-symbol lists.
% -spec xal_resolve_all_objs(list(xal_idxobjpair()), xal_intmap()) -> any().
xal_resolve_all_objs(Iobjs, SymVa) ->
    R = xal_resolve_all_objs_loop(Iobjs, SymVa, #{}, nil, #{}, nil),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3)}.

%% Check whether any unresolved symbol starts with 'xclo:', triggering lazy closure symbol registration.
% -spec xal_has_xclo_sym(xal_strlist()) -> boolean().
xal_has_xclo_sym(Syms) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> nil;
        false ->
            S = al_car(Syms),
            case ((al_len(S) >= 5) andalso al_truthy(string_eq_at(S, 0, "xclo:"))) of
                true -> true;
                false -> xal_has_xclo_sym(al_cdr(Syms))
            end
    end.

%% Scan xclo-defs-bin in forward object order (last-defun-wins), inserting ONLY syms needed in need-map!
% -spec xal_scan_xclo_defs_loop(string(), integer(), integer(), integer(), integer(), xal_strset(), xal_intmap()) -> xal_intmap().
xal_scan_xclo_defs_loop(Xbin, Pos, N, Cva, CdataLen, NeedMap, SymVa) ->
    case (Pos >= N) of
        true -> SymVa;
        false ->
            Off = xal_read_u32_at(Xbin, Pos),
            Slen = xal_read_u32_at(Xbin, al_wrap((Pos + 4))),
            S0 = al_wrap((Pos + 8)),
            Sym = xal_read_slice_at(Xbin, S0, Slen, "xclo def sym"),
            S1 = al_wrap((S0 + Slen)),
            case ((Off < 0) orelse (al_wrap((Off + 16)) > CdataLen)) of
                true -> error("xclo def offset out of range");
                false -> case al_truthy(maps:get(Sym, NeedMap, nil)) of
                    true -> xal_scan_xclo_defs_loop(
                        Xbin,
                        S1,
                        N,
                        Cva,
                        CdataLen,
                        NeedMap,
                        al_put(SymVa, Sym, al_wrap((Cva + Off)))
                    );
                    false -> xal_scan_xclo_defs_loop(Xbin, S1, N, Cva, CdataLen, NeedMap, SymVa)
                end
            end
    end.

%% Lazily register only the deferred xclo:* closure VAs actually referenced by relocations or exports.
% -spec xal_resolve_lazy_xclo(list(xal_idxobjpair()), xal_idxintmap(), xal_strset(), xal_intmap()) -> xal_intmap().
xal_resolve_lazy_xclo(Iobjs, CvaMap, NeedMap, SymVa) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> SymVa;
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            Xbin = al_at(Obj, 15),
            Xlen = al_len(Xbin),
            case (Xlen =:= 0) of
                true -> xal_resolve_lazy_xclo(al_cdr(Iobjs), CvaMap, NeedMap, SymVa);
                false ->
                    xal_resolve_lazy_xclo(
                        al_cdr(Iobjs),
                        CvaMap,
                        NeedMap,
                        xal_scan_xclo_defs_loop(
                            Xbin,
                            0,
                            Xlen,
                            maps:get(Idx, CvaMap, nil),
                            al_len(al_at(Obj, 6)),
                            NeedMap,
                            SymVa
                        )
                    )
            end
    end.

%% Re-resolve only objects that previously missed symbols after lazy xclo:* registration populates sym-va.
% -spec xal_reresolve_missed_objs(list(xal_idxobjpair()), xal_intmap(), xal_idxstrmap(), xal_strset(), xal_strlist()) -> any().
xal_reresolve_missed_objs(MissIobjs, SymVa, VasMap, Mm, Mr) ->
    case (MissIobjs =:= nil orelse MissIobjs =:= []) of
        true -> {values, VasMap, Mm, Mr};
        false ->
            Pair = al_car(MissIobjs),
            Idx = al_car(Pair),
            Rbin = al_at(al_cdr(Pair), 13),
            {values, Vbin, Mm2, Mr2, _Hm} = xal_resolve_obj(Rbin, SymVa, Mm, Mr),
            xal_reresolve_missed_objs(al_cdr(MissIobjs), SymVa, al_put(VasMap, Idx, Vbin), Mm2, Mr2)
    end.

%% Verify every symbol in a list (such as init_syms) is defined in sym-va, recording any missing entries.
% -spec xal_check_sym_list(xal_strlist(), xal_intmap(), xal_strset(), xal_strlist()) -> any().
xal_check_sym_list(Syms, SymVa, MissMap, MissRev) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> {values, MissMap, MissRev};
        false ->
            S = al_car(Syms),
            case (al_truthy(maps:get(S, SymVa, nil)) orelse al_truthy(maps:get(S, MissMap, nil))) of
                true -> xal_check_sym_list(al_cdr(Syms), SymVa, MissMap, MissRev);
                false -> xal_check_sym_list(al_cdr(Syms), SymVa, al_put(MissMap, S, true), [S | MissRev])
            end
    end.

%% Collect any external string symbols referenced by exports (only called when has-ext=t)
% -spec xal_collect_ext_exp_obj(string(), integer(), integer(), xal_intpair(), xal_intmap(), xal_strset(), xal_strlist()) -> list().
xal_collect_ext_exp_obj(Bin, Pos, N, Cinfo, SymVa, Mm, Mr) ->
    case (Pos >= N) of
        true -> al_vec([Mm, Mr]);
        false ->
            CdataVa = al_car(Cinfo),
            CdataLen = al_cdr(Cinfo),
            {values, _Fn, P1} = xal_read_str_at(Bin, Pos),
            {values, CloV, P2} = xal_read_exp_va_or_sym(Bin, P1, CdataVa, CdataLen, 16),
            {values, CstrV, P3} = xal_read_exp_va_or_sym(Bin, P2, CdataVa, CdataLen, 8),
            _Chk = xal_check_range(Bin, P3, 4, "export arity"),
            Mm1 = case (is_list(CloV) andalso
                (not al_truthy(maps:get(CloV, SymVa, nil))) andalso
                (not al_truthy(maps:get(CloV, Mm, nil)))) of
                true -> al_put(Mm, CloV, true);
                false -> Mm
            end,
            Mr1 = case (is_list(CloV) andalso
                (not al_truthy(maps:get(CloV, SymVa, nil))) andalso
                (not al_truthy(maps:get(CloV, Mm, nil)))) of
                true -> [CloV | Mr];
                false -> Mr
            end,
            Mm2 = case (is_list(CstrV) andalso
                (not al_truthy(maps:get(CstrV, SymVa, nil))) andalso
                (not al_truthy(maps:get(CstrV, Mm1, nil)))) of
                true -> al_put(Mm1, CstrV, true);
                false -> Mm1
            end,
            Mr2 = case (is_list(CstrV) andalso
                (not al_truthy(maps:get(CstrV, SymVa, nil))) andalso
                (not al_truthy(maps:get(CstrV, Mm1, nil)))) of
                true -> [CstrV | Mr1];
                false -> Mr1
            end,
            xal_collect_ext_exp_obj(Bin, al_wrap((P3 + 4)), N, Cinfo, SymVa, Mm2, Mr2)
    end.

%% Collect unresolved external closure/cstring symbols referenced by EXPORT tables across all objects.
% -spec xal_collect_ext_exp_all(list(xal_idxobjpair()), xal_idxintmap(), xal_intmap(), xal_strset(), xal_strlist()) -> any().
xal_collect_ext_exp_all(Iobjs, CvaMap, SymVa, Mm, Mr) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> {values, Mm, Mr};
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            Ebin = al_at(Obj, 14),
            Elen = al_len(Ebin),
            case (Elen =:= 0) of
                true -> xal_collect_ext_exp_all(al_cdr(Iobjs), CvaMap, SymVa, Mm, Mr);
                false ->
                    R = xal_collect_ext_exp_obj(
                        Ebin,
                        0,
                        Elen,
                        [maps:get(Idx, CvaMap, nil) | al_len(al_at(Obj, 6))],
                        SymVa,
                        Mm,
                        Mr
                    ),
                    xal_collect_ext_exp_all(al_cdr(Iobjs), CvaMap, SymVa, al_at(R, 0), al_at(R, 1))
            end
    end.

%% Slow-path export table builder (only used when duplicate exports OR external export syms exist!)
%% Preserves EXACT first-seen insertion order with last-defun-wins via tiny dups & dup-done maps!
% -spec xal_build_exps_slow_obj(string(), integer(), integer(), xal_intpair(), xal_vecmap(), xal_strset(), xal_intmap(), xal_strset(), xal_strlist(), xal_strlist()) -> list().
xal_build_exps_slow_obj(Bin, Pos, N, Cinfo, Dups, DupDone, SymVa, Mm, Mr, Chunks) ->
    case (Pos >= N) of
        true -> al_vec([DupDone, Mm, Mr, Chunks]);
        false ->
            CdataVa = al_car(Cinfo),
            CdataLen = al_cdr(Cinfo),
            {values, Fn, P1} = xal_read_str_at(Bin, Pos),
            {values, CloV, P2} = xal_read_exp_va_or_sym(Bin, P1, CdataVa, CdataLen, 16),
            {values, CstrV, P3} = xal_read_exp_va_or_sym(Bin, P2, CdataVa, CdataLen, 8),
            Ar = xal_u32_to_i32(xal_read_u32_at(Bin, P3)),
            Np = al_wrap((P3 + 4)),
            Drec = maps:get(Fn, Dups, nil),
            case (al_truthy(Drec) andalso al_truthy(maps:get(Fn, DupDone, nil))) of
                true -> xal_build_exps_slow_obj(Bin, Np, N, Cinfo, Dups, DupDone, SymVa, Mm, Mr, Chunks);
                false ->
                    Ndone = case al_truthy(Drec) of
                        true -> al_put(DupDone, Fn, true);
                        false -> DupDone
                    end,
                    Cv = case al_truthy(Drec) of
                        true -> al_at(Drec, 0);
                        false -> CloV
                    end,
                    Sv = case al_truthy(Drec) of
                        true -> al_at(Drec, 1);
                        false -> CstrV
                    end,
                    Av = case al_truthy(Drec) of
                        true -> al_at(Drec, 2);
                        false -> Ar
                    end,
                    CloVa = case is_list(Cv) of
                        true -> maps:get(Cv, SymVa, nil);
                        false -> Cv
                    end,
                    CstrVa = case is_list(Sv) of
                        true -> maps:get(Sv, SymVa, nil);
                        false -> Sv
                    end,
                    case (al_truthy(CloVa) andalso al_truthy(CstrVa)) of
                        true ->
                            xal_build_exps_slow_obj(
                                Bin,
                                Np,
                                N,
                                Cinfo,
                                Dups,
                                Ndone,
                                SymVa,
                                Mm,
                                Mr,
                                case al_truthy(Mr) of
                                    true -> Chunks;
                                    false -> [bytes_u64(Av) | [bytes_u64(CloVa) | [bytes_u64(CstrVa) | Chunks]]]
                                end
                            );
                        false ->
                            Mm1 = case (al_truthy(CstrVa) orelse al_truthy(maps:get(Sv, Mm, nil))) of
                                true -> Mm;
                                false -> al_put(Mm, Sv, true)
                            end,
                            Mr1 = case (al_truthy(CstrVa) orelse al_truthy(maps:get(Sv, Mm, nil))) of
                                true -> Mr;
                                false -> [Sv | Mr]
                            end,
                            Mm2 = case (al_truthy(CloVa) orelse al_truthy(maps:get(Cv, Mm1, nil))) of
                                true -> Mm1;
                                false -> al_put(Mm1, Cv, true)
                            end,
                            Mr2 = case (al_truthy(CloVa) orelse al_truthy(maps:get(Cv, Mm1, nil))) of
                                true -> Mr1;
                                false -> [Cv | Mr1]
                            end,
                            xal_build_exps_slow_obj(Bin, Np, N, Cinfo, Dups, Ndone, SymVa, Mm2, Mr2, Chunks)
                    end
            end
    end.

%% Build the null-terminated xa_exports_table on the slow path when duplicate exports or external refs exist.
% -spec xal_build_exps_slow_all(list(xal_idxobjpair()), xal_idxintmap(), boolean(), xal_vecmap(), xal_strset(), xal_intmap(), xal_strset(), xal_strlist(), xal_strlist()) -> list().
xal_build_exps_slow_all(Iobjs, CvaMap, HasBtbl, Dups, DupDone, SymVa, Mm, Mr, Chunks) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true ->
            al_vec([
                case al_truthy(Mr) of
                    true -> "";
                    false -> bytes_concat(lists:reverse([xal_exports_term_bytes(HasBtbl) | Chunks]))
                end,
                Mm,
                Mr
            ]);
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            Ebin = al_at(Obj, 14),
            Elen = al_len(Ebin),
            case (Elen =:= 0) of
                true -> xal_build_exps_slow_all(al_cdr(Iobjs), CvaMap, HasBtbl, Dups, DupDone, SymVa, Mm, Mr, Chunks);
                false ->
                    R = xal_build_exps_slow_obj(
                        Ebin,
                        0,
                        Elen,
                        [maps:get(Idx, CvaMap, nil) | al_len(al_at(Obj, 6))],
                        Dups,
                        DupDone,
                        SymVa,
                        Mm,
                        Mr,
                        Chunks
                    ),
                    xal_build_exps_slow_all(
                        al_cdr(Iobjs),
                        CvaMap,
                        HasBtbl,
                        Dups,
                        al_at(R, 0),
                        SymVa,
                        al_at(R, 1),
                        al_at(R, 2),
                        al_at(R, 3)
                    )
            end
    end.

%% Entrypoint for slow-path xa_exports_table construction preserving first-seen order with last-definition-wins.
% -spec xal_build_exps_slow(list(xal_idxobjpair()), list(), xal_intmap(), xal_strset(), xal_strlist()) -> any().
xal_build_exps_slow(Iobjs, Cfg, SymVa, Mm, Mr) ->
    R = xal_build_exps_slow_all(Iobjs, al_at(Cfg, 0), al_at(Cfg, 2), al_at(Cfg, 1), #{}, SymVa, Mm, Mr, nil),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2)}.

%% Collect unresolved external closure/cstring symbols from one object's packed BTBL section.
% -spec xal_collect_ext_btbl_bin(string(), integer(), integer(), xal_intpair(), xal_intmap(), xal_strset(), xal_strlist()) -> list().
xal_collect_ext_btbl_bin(Bin, Pos, N, Cinfo, SymVa, Mm, Mr) ->
    case (Pos >= N) of
        true -> al_vec([Mm, Mr]);
        false ->
            CdataVa = al_car(Cinfo),
            CdataLen = al_cdr(Cinfo),
            {values, CloV, P1} = xal_read_btbl_va_or_sym(Bin, Pos, CdataVa, CdataLen, 16),
            {values, CstrV, P2} = xal_read_btbl_va_or_sym(Bin, P1, CdataVa, CdataLen, 1),
            Mm1 = case (is_list(CloV) andalso
                (not al_truthy(maps:get(CloV, SymVa, nil))) andalso
                (not al_truthy(maps:get(CloV, Mm, nil)))) of
                true -> al_put(Mm, CloV, true);
                false -> Mm
            end,
            Mr1 = case (is_list(CloV) andalso
                (not al_truthy(maps:get(CloV, SymVa, nil))) andalso
                (not al_truthy(maps:get(CloV, Mm, nil)))) of
                true -> [CloV | Mr];
                false -> Mr
            end,
            Mm2 = case (is_list(CstrV) andalso
                (not al_truthy(maps:get(CstrV, SymVa, nil))) andalso
                (not al_truthy(maps:get(CstrV, Mm1, nil)))) of
                true -> al_put(Mm1, CstrV, true);
                false -> Mm1
            end,
            Mr2 = case (is_list(CstrV) andalso
                (not al_truthy(maps:get(CstrV, SymVa, nil))) andalso
                (not al_truthy(maps:get(CstrV, Mm1, nil)))) of
                true -> [CstrV | Mr1];
                false -> Mr1
            end,
            xal_collect_ext_btbl_bin(Bin, P2, N, Cinfo, SymVa, Mm2, Mr2)
    end.

%% Collect unresolved external closure/cstring symbols referenced by BTBL entries across all objects.
% -spec xal_collect_ext_btbl_all(list(xal_idxobjpair()), xal_idxintmap(), xal_intmap(), xal_strset(), xal_strlist()) -> any().
xal_collect_ext_btbl_all(Iobjs, CvaMap, SymVa, Mm, Mr) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> {values, Mm, Mr};
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            Cinfo = [maps:get(Idx, CvaMap, nil) | al_len(al_at(Obj, 6))],
            Btbin = case (al_len(Obj) > 23) of
                true -> al_at(Obj, 23);
                false -> ""
            end,
            Btlen = al_len(Btbin),
            Ebin = al_at(Obj, 14),
            Elen = al_len(Ebin),
            case (Btlen > 0) of
                true -> R = xal_collect_ext_btbl_bin(Btbin, 0, Btlen, Cinfo, SymVa, Mm, Mr),
                xal_collect_ext_btbl_all(al_cdr(Iobjs), CvaMap, SymVa, al_at(R, 0), al_at(R, 1));
                false -> case ((not al_truthy(al_at(Obj, 2))) andalso (Elen > 0)) of
                    true -> R_1 = xal_collect_ext_exp_obj(Ebin, 0, Elen, Cinfo, SymVa, Mm, Mr),
                    xal_collect_ext_btbl_all(al_cdr(Iobjs), CvaMap, SymVa, al_at(R_1, 0), al_at(R_1, 1));
                    false -> xal_collect_ext_btbl_all(al_cdr(Iobjs), CvaMap, SymVa, Mm, Mr)
                end
            end
    end.

%% Resolve and emit one object's packed BTBL records on the slow path (when external symbol refs exist).
% -spec xal_build_btbl_slow_bin(string(), integer(), integer(), xal_intpair(), xal_intmap(), xal_strset(), xal_strlist(), xal_strlist()) -> list().
xal_build_btbl_slow_bin(Bin, Pos, N, Cinfo, SymVa, Mm, Mr, Chunks) ->
    case (Pos >= N) of
        true -> al_vec([Mm, Mr, Chunks]);
        false ->
            CdataVa = al_car(Cinfo),
            CdataLen = al_cdr(Cinfo),
            {values, CloV, P1} = xal_read_btbl_va_or_sym(Bin, Pos, CdataVa, CdataLen, 16),
            {values, CstrV, P2} = xal_read_btbl_va_or_sym(Bin, P1, CdataVa, CdataLen, 1),
            CloVa = case is_list(CloV) of
                true -> maps:get(CloV, SymVa, nil);
                false -> CloV
            end,
            CstrVa = case is_list(CstrV) of
                true -> maps:get(CstrV, SymVa, nil);
                false -> CstrV
            end,
            case (al_truthy(CloVa) andalso al_truthy(CstrVa)) of
                true ->
                    xal_build_btbl_slow_bin(
                        Bin,
                        P2,
                        N,
                        Cinfo,
                        SymVa,
                        Mm,
                        Mr,
                        case al_truthy(Mr) of
                            true -> Chunks;
                            false -> [bytes_u64(0) | [bytes_u64(CloVa) | [bytes_u64(CstrVa) | Chunks]]]
                        end
                    );
                false ->
                    Mm1 = case (al_truthy(CstrVa) orelse al_truthy(maps:get(CstrV, Mm, nil))) of
                        true -> Mm;
                        false -> al_put(Mm, CstrV, true)
                    end,
                    Mr1 = case (al_truthy(CstrVa) orelse al_truthy(maps:get(CstrV, Mm, nil))) of
                        true -> Mr;
                        false -> [CstrV | Mr]
                    end,
                    Mm2 = case (al_truthy(CloVa) orelse al_truthy(maps:get(CloV, Mm1, nil))) of
                        true -> Mm1;
                        false -> al_put(Mm1, CloV, true)
                    end,
                    Mr2 = case (al_truthy(CloVa) orelse al_truthy(maps:get(CloV, Mm1, nil))) of
                        true -> Mr1;
                        false -> [CloV | Mr1]
                    end,
                    xal_build_btbl_slow_bin(Bin, P2, N, Cinfo, SymVa, Mm2, Mr2, Chunks)
            end
    end.

%% Resolve and emit a legacy non-runtime object's EXPORT records as BTBL entries on the slow path.
% -spec xal_build_btbl_slow_exp(string(), integer(), integer(), xal_intpair(), xal_intmap(), xal_strset(), xal_strlist(), xal_strlist()) -> list().
xal_build_btbl_slow_exp(Bin, Pos, N, Cinfo, SymVa, Mm, Mr, Chunks) ->
    case (Pos >= N) of
        true -> al_vec([Mm, Mr, Chunks]);
        false ->
            CdataVa = al_car(Cinfo),
            CdataLen = al_cdr(Cinfo),
            {values, _Fn, P1} = xal_read_str_at(Bin, Pos),
            {values, CloV, P2} = xal_read_btbl_va_or_sym(Bin, P1, CdataVa, CdataLen, 16),
            {values, CstrV, P3} = xal_read_btbl_va_or_sym(Bin, P2, CdataVa, CdataLen, 1),
            _Chk = xal_check_range(Bin, P3, 4, "btbl slow fallback arity"),
            Np = al_wrap((P3 + 4)),
            CloVa = case is_list(CloV) of
                true -> maps:get(CloV, SymVa, nil);
                false -> CloV
            end,
            CstrVa = case is_list(CstrV) of
                true -> maps:get(CstrV, SymVa, nil);
                false -> CstrV
            end,
            case (al_truthy(CloVa) andalso al_truthy(CstrVa)) of
                true ->
                    xal_build_btbl_slow_exp(
                        Bin,
                        Np,
                        N,
                        Cinfo,
                        SymVa,
                        Mm,
                        Mr,
                        case al_truthy(Mr) of
                            true -> Chunks;
                            false -> [bytes_u64(0) | [bytes_u64(CloVa) | [bytes_u64(CstrVa) | Chunks]]]
                        end
                    );
                false ->
                    Mm1 = case (al_truthy(CstrVa) orelse al_truthy(maps:get(CstrV, Mm, nil))) of
                        true -> Mm;
                        false -> al_put(Mm, CstrV, true)
                    end,
                    Mr1 = case (al_truthy(CstrVa) orelse al_truthy(maps:get(CstrV, Mm, nil))) of
                        true -> Mr;
                        false -> [CstrV | Mr]
                    end,
                    Mm2 = case (al_truthy(CloVa) orelse al_truthy(maps:get(CloV, Mm1, nil))) of
                        true -> Mm1;
                        false -> al_put(Mm1, CloV, true)
                    end,
                    Mr2 = case (al_truthy(CloVa) orelse al_truthy(maps:get(CloV, Mm1, nil))) of
                        true -> Mr1;
                        false -> [CloV | Mr1]
                    end,
                    xal_build_btbl_slow_exp(Bin, Np, N, Cinfo, SymVa, Mm2, Mr2, Chunks)
            end
    end.

%% Build the null-terminated BTBL section across all objects on the slow path when external BTBL symbol refs exist.
% -spec xal_build_btbl_slow_all(list(xal_idxobjpair()), xal_idxintmap(), xal_idxintmap(), boolean(), any(), xal_intmap(), xal_strset(), xal_strlist(), xal_strlist()) -> list().
xal_build_btbl_slow_all(Iobjs, CvaMap, ToffsMap, IsA64, ObjVlists, SymVa, Mm, Mr, Chunks) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true ->
            al_vec([
                case al_truthy(Mr) of
                    true -> "";
                    false -> bytes_concat(lists:reverse([xal_zeros(24) | Chunks]))
                end,
                Mm,
                Mr
            ]);
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            Cinfo = [maps:get(Idx, CvaMap, nil) | al_len(al_at(Obj, 6))],
            Btbin = case (al_len(Obj) > 23) of
                true -> al_at(Obj, 23);
                false -> ""
            end,
            Btlen = al_len(Btbin),
            Ebin = al_at(Obj, 14),
            Elen = al_len(Ebin),
            R = case (Btlen > 0) of
                true -> xal_build_btbl_slow_bin(Btbin, 0, Btlen, Cinfo, SymVa, Mm, Mr, Chunks);
                false -> case ((not al_truthy(al_at(Obj, 2))) andalso (Elen > 0)) of
                    true -> xal_build_btbl_slow_exp(Ebin, 0, Elen, Cinfo, SymVa, Mm, Mr, Chunks);
                    false -> al_vec([Mm, Mr, Chunks])
                end
            end,
            Mm1 = al_at(R, 0),
            Mr1 = al_at(R, 1),
            Ch1 = al_at(R, 2),
            BarVa = xal_obj_barrier_va(Obj, Idx, ToffsMap, IsA64, ObjVlists),
            Ch2 = case ((BarVa =:= nil orelse BarVa =:= []) orelse al_truthy(Mr1)) of
                true -> Ch1;
                false -> [bytes_u64(BarVa) | [bytes_u64(0) | [bytes_u64(1) | Ch1]]]
            end,
            xal_build_btbl_slow_all(al_cdr(Iobjs), CvaMap, ToffsMap, IsA64, ObjVlists, SymVa, Mm1, Mr1, Ch2)
    end.

%% Entrypoint for slow-path BTBL construction resolving external symbol references and appending per-object barriers.
% -spec xal_build_btbl_slow(list(xal_idxobjpair()), list(), xal_intmap(), xal_strset(), xal_strlist()) -> any().
xal_build_btbl_slow(Iobjs, Cfg, SymVa, Mm, Mr) ->
    R = xal_build_btbl_slow_all(
        Iobjs,
        al_at(Cfg, 0),
        al_at(Cfg, 1),
        al_at(Cfg, 2),
        al_at(Cfg, 3),
        SymVa,
        Mm,
        Mr,
        nil
    ),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2)}.

%% Take at most the first k elements from a list (used to bound missing-symbol diagnostics).
% -spec xal_take_n(list(A), integer(), list(A)) -> list(A).
xal_take_n(Xs, K, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (K =< 0)) of
        true -> lists:reverse(Acc);
        false -> xal_take_n(al_cdr(Xs), al_wrap((K - 1)), [al_car(Xs) | Acc])
    end.

%% Format up to 20 unresolved symbol names (plus remaining count) into a link error message.
% -spec xal_format_missing(xal_strlist()) -> string().
xal_format_missing(MissList) ->
    Tot = xal_list_len(MissList),
    Prev = string_join(xal_take_n(MissList, 20, nil), ", "),
    More = case (Tot > 20) of
        true -> (" (+" ++ al_str(al_wrap((Tot - 20))) ++ " more)");
        false -> ""
    end,
    bytes_concat(["Unresolved symbols (", al_str(Tot), "): ", Prev, More]).

%% Pass 2b: Per-object and split-slice relocation patching (local bit31 or packed external VA index)
%% Resolve a local relocation from its section VA, or index the packed external VA table directly.
% -spec xal_resolve_target(integer(), list(integer()), string()) -> any().
xal_resolve_target(Tc, BaseVas, VasBin) ->
    case (Tc >= 2147483648) of
        true -> Bva = al_at(BaseVas, ((Tc bsr 29) band 3)),
        case (Bva =:= 0) of
            true -> nil;
            false -> al_wrap((Bva + (Tc band 536870911)))
        end;
        false -> case (Tc < (al_len(VasBin) bsr 3)) of
            true -> bytes_u64_at(VasBin, al_wrap((Tc bsl 3)));
            false -> error("Relocation symbol index out of bounds")
        end
    end.

%% Apply sorted x86-64 PC-relative 32-bit relocations (TEXT_REL32) to a .text byte slice with overflow checks.
% -spec xal_patch_text_loop(string(), integer(), integer(), string(), integer(), integer(), list(integer()), string(), integer(), xal_strlist(), string()) -> list().
xal_patch_text_loop(Tbytes, Tlim, TextVa, RelBin, Pos, Rend, BaseVas, VasBin, Prev, Chunks, ObjId) ->
    case (Pos >= Rend) of
        true ->
            C2 = case (Prev < Tlim) of
                true -> [al_sub(Tbytes, Prev, Tlim) | Chunks];
                false -> Chunks
            end,
            al_vec([bytes_concat(lists:reverse(C2)), nil]);
        false ->
            RelOff = bytes_u32_at(RelBin, Pos),
            Tc = bytes_u32_at(RelBin, al_wrap((Pos + 4))),
            case ((RelOff < 0) orelse (al_wrap((RelOff + 4)) > Tlim)) of
                true -> al_vec([nil, ("Object " ++ ObjId ++ ": TEXT_REL32 offset out of range")]);
                false -> case (RelOff < Prev) of
                    true -> al_vec([nil, ("Object " ++ ObjId ++ ": overlapping or unsorted TEXT_REL32")]);
                    false -> Tva = xal_resolve_target(Tc, BaseVas, VasBin),
                    case (Tva =:= nil orelse Tva =:= []) of
                        true -> al_vec([nil, ("Object " ++ ObjId ++ ": local relocation targets unallocated section")]);
                        false ->
                            Rel = al_wrap((Tva - al_wrap((TextVa + al_wrap((RelOff + 4)))))),
                            case ((Rel < -2147483648) orelse (Rel > 2147483647)) of
                                true -> al_vec([nil, ("Object " ++ ObjId ++ ": TEXT_REL32 overflow")]);
                                false ->
                                    C1 = case (RelOff > Prev) of
                                        true -> [al_sub(Tbytes, Prev, RelOff) | Chunks];
                                        false -> Chunks
                                    end,
                                    C2_1 = [bytes_u32(Rel) | C1],
                                    xal_patch_text_loop(
                                        Tbytes,
                                        Tlim,
                                        TextVa,
                                        RelBin,
                                        al_wrap((Pos + 8)),
                                        Rend,
                                        BaseVas,
                                        VasBin,
                                        al_wrap((RelOff + 4)),
                                        C2_1,
                                        ObjId
                                    )
                            end
                    end
                end
            end
    end.

%% Apply sorted AArch64 relocations (CALL26/JUMP26 with veneers, ADRP+ADD ADR21, and ABS64) to a .text slice.
% -spec xal_patch_text_a64_loop(string(), integer(), integer(), string(), integer(), integer(), list(integer()), string(), list(), integer(), xal_strlist(), string()) -> list().
xal_patch_text_a64_loop(Tbytes, Tlim, TextVa, RelBin, Pos, Rend, BaseVas, VasBin, A64Cfg, Prev, Chunks, ObjId) ->
    case (Pos >= Rend) of
        true ->
            C2 = case (Prev < Tlim) of
                true -> [al_sub(Tbytes, Prev, Tlim) | Chunks];
                false -> Chunks
            end,
            al_vec([bytes_concat(lists:reverse(C2)), nil]);
        false ->
            RawOff = bytes_u32_at(RelBin, Pos),
            Tc = bytes_u32_at(RelBin, al_wrap((Pos + 4))),
            Kind = ((RawOff bsr 29) band 7),
            RelOff = (RawOff band 536870911),
            Rsize = case (Kind >= 2) of
                true -> 8;
                false -> 4
            end,
            case ((Kind < 0) orelse (Kind > 3)) of
                true -> al_vec([nil, ("Object " ++ ObjId ++ ": unknown AArch64 relocation kind")]);
                false -> case ((Kind < 3) andalso (not ((RelOff band 3) =:= 0))) of
                    true -> al_vec([nil, ("Object " ++ ObjId ++ ": unaligned AArch64 text relocation")]);
                    false -> case ((RelOff < 0) orelse (al_wrap((RelOff + Rsize)) > Tlim)) of
                        true -> al_vec([nil, ("Object " ++ ObjId ++ ": AArch64 text relocation offset out of range")]);
                        false -> case (RelOff < Prev) of
                            true -> al_vec([nil, ("Object " ++ ObjId ++ ": overlapping or unsorted AArch64 text relocation")]);
                            false -> Tva = xal_resolve_target(Tc, BaseVas, VasBin),
                            case (Tva =:= nil orelse Tva =:= []) of
                                true -> al_vec([nil, ("Object " ++ ObjId ++ ": local relocation targets unallocated section")]);
                                false ->
                                    Pc = al_wrap((TextVa + RelOff)),
                                    C1 = case (RelOff > Prev) of
                                        true -> [al_sub(Tbytes, Prev, RelOff) | Chunks];
                                        false -> Chunks
                                    end,
                                    case ((Kind =:= 0) orelse (Kind =:= 1)) of
                                        true -> VeneerMap = al_at(A64Cfg, 0),
                                        Thresh = al_at(A64Cfg, 1),
                                        RawD = al_wrap((Tva - Pc)),
                                        AbsD = case (RawD < 0) of
                                            true -> al_wrap((0 - RawD));
                                            false -> RawD
                                        end,
                                        UseV = (AbsD >= Thresh),
                                        EffTva = case al_truthy(UseV) of
                                            true -> case al_truthy(VeneerMap) of true -> maps:get(Tva, VeneerMap, nil); false -> nil end;
                                            false -> Tva
                                        end,
                                        case (EffTva =:= nil orelse EffTva =:= []) of
                                            true -> al_vec([nil, ("Object " ++ ObjId ++ ": missing AArch64 veneer for target")]);
                                            false ->
                                                Delta = al_wrap((EffTva - Pc)),
                                                case ((not ((Delta band 3) =:= 0)) orelse (Delta < -134217728) orelse (Delta > 134217724)) of
                                                    true -> al_vec([nil, ("Object " ++ ObjId ++ ": AArch64 CALL26/JUMP26 overflow")]);
                                                    false ->
                                                        BaseOp = case (Kind =:= 0) of
                                                            true -> 2483027968;
                                                            false -> 335544320
                                                        end,
                                                        Word = (BaseOp bor ((Delta bsr 2) band 67108863)),
                                                        C2_1 = [bytes_u32(Word) | C1],
                                                        xal_patch_text_a64_loop(
                                                            Tbytes,
                                                            Tlim,
                                                            TextVa,
                                                            RelBin,
                                                            al_wrap((Pos + 8)),
                                                            Rend,
                                                            BaseVas,
                                                            VasBin,
                                                            A64Cfg,
                                                            al_wrap((RelOff + 4)),
                                                            C2_1,
                                                            ObjId
                                                        )
                                                end
                                        end;
                                        false -> case (Kind =:= 2) of
                                            true -> W0 = xal_read_u32_at(Tbytes, RelOff),
                                            W1 = xal_read_u32_at(Tbytes, al_wrap((RelOff + 4))),
                                            Rd = (W0 band 31),
                                            case (not (((W0 band 2667577344) =:= 2415919104) andalso
                                                ((W1 band 4290772992) =:= 2432696320) andalso
                                                ((W1 band 31) =:= Rd) andalso
                                                (((W1 bsr 5) band 31) =:= Rd) andalso
                                                (not (Rd =:= 31)))) of
                                                true -> al_vec([nil, ("Object " ++ ObjId ++ ": invalid AArch64 ADR21 template or rd=31")]);
                                                false ->
                                                    Pdelta = al_wrap(((Tva bsr 12) - (Pc bsr 12))),
                                                    case ((Pdelta < -1048576) orelse (Pdelta > 1048575)) of
                                                        true -> al_vec([nil, ("Object " ++ ObjId ++ ": AArch64 ADR21 overflow")]);
                                                        false ->
                                                            Immlo = (Pdelta band 3),
                                                            Immhi = ((Pdelta bsr 2) band 524287),
                                                            AdrpW = (2415919104 bor (al_wrap((Immlo bsl 29)) bor (al_wrap((Immhi bsl 5)) bor Rd))),
                                                            Lo12 = (Tva band 4095),
                                                            AddW = (2432696320 bor (al_wrap((Lo12 bsl 10)) bor (al_wrap((Rd bsl 5)) bor Rd))),
                                                            C2_2 = [(bytes_u32(AdrpW) ++ bytes_u32(AddW)) | C1],
                                                            xal_patch_text_a64_loop(
                                                                Tbytes,
                                                                Tlim,
                                                                TextVa,
                                                                RelBin,
                                                                al_wrap((Pos + 8)),
                                                                Rend,
                                                                BaseVas,
                                                                VasBin,
                                                                A64Cfg,
                                                                al_wrap((RelOff + 8)),
                                                                C2_2,
                                                                ObjId
                                                            )
                                                    end
                                            end;
                                            false -> C2_3 = [bytes_u64(Tva) | C1],
                                            xal_patch_text_a64_loop(
                                                Tbytes,
                                                Tlim,
                                                TextVa,
                                                RelBin,
                                                al_wrap((Pos + 8)),
                                                Rend,
                                                BaseVas,
                                                VasBin,
                                                A64Cfg,
                                                al_wrap((RelOff + 8)),
                                                C2_3,
                                                ObjId
                                            )
                                        end
                                    end
                            end
                        end
                    end
                end
            end
    end.

%% Apply sorted 64-bit absolute relocations (CDATA_REL64) to a .cdata buffer.
% -spec xal_patch_cdata_loop(string(), integer(), string(), integer(), integer(), list(integer()), string(), integer(), xal_strlist(), string()) -> list().
xal_patch_cdata_loop(Cbytes, Clen, RelBin, Pos, Rlen, BaseVas, VasBin, Prev, Chunks, ObjId) ->
    case (Pos >= Rlen) of
        true ->
            C2 = case (Prev < Clen) of
                true -> [al_sub(Cbytes, Prev, Clen) | Chunks];
                false -> Chunks
            end,
            al_vec([bytes_concat(lists:reverse(C2)), nil]);
        false ->
            RelOff = bytes_u32_at(RelBin, Pos),
            Tc = bytes_u32_at(RelBin, al_wrap((Pos + 4))),
            case ((RelOff < 0) orelse (al_wrap((RelOff + 8)) > Clen)) of
                true -> al_vec([nil, ("Object " ++ ObjId ++ ": CDATA_REL64 offset out of range")]);
                false -> case (RelOff < Prev) of
                    true -> al_vec([nil, ("Object " ++ ObjId ++ ": overlapping or unsorted CDATA_REL64")]);
                    false -> Tva = xal_resolve_target(Tc, BaseVas, VasBin),
                    case (Tva =:= nil orelse Tva =:= []) of
                        true -> al_vec([nil, ("Object " ++ ObjId ++ ": local relocation targets unallocated section")]);
                        false ->
                            C1 = case (RelOff > Prev) of
                                true -> [al_sub(Cbytes, Prev, RelOff) | Chunks];
                                false -> Chunks
                            end,
                            C2_1 = [bytes_u64(Tva) | C1],
                            xal_patch_cdata_loop(
                                Cbytes,
                                Clen,
                                RelBin,
                                al_wrap((Pos + 8)),
                                Rlen,
                                BaseVas,
                                VasBin,
                                al_wrap((RelOff + 8)),
                                C2_1,
                                ObjId
                            )
                    end
                end
            end
    end.

%% Patch job vec (11 slots):
%% kind=0 (whole obj): #(0 idx tb tr cb cr bvas vbin oid work-size a64-cfg)
%% kind=1 (text slice): #(1 key tb tr (vec t0 t1 r0 r1) nil bvas vbin oid work-size a64-cfg)
%% kind=2 (cdata only): #(2 key nil nil cb cr bvas vbin oid work-size a64-cfg)
%% Execute one relocation-patching job (whole object, split .text slice, or .cdata-only) inside a temporary arena.
% -spec xal_exec_patch_job(list()) -> list().
xal_exec_patch_job(Job) ->
    % with-arena
    Kind = al_at(Job, 0),
    Key = al_at(Job, 1),
    Bvas = al_at(Job, 6),
    VasBin = al_at(Job, 7),
    _VasCheck = case ((al_len(VasBin) band 7) =:= 0) of
        true -> nil;
        false -> error("Truncated u64 table")
    end,
    Oid = al_at(Job, 8),
    A64Cfg = al_vec_get_or(Job, 10, nil),
    case (Kind =:= 0) of
        true -> Tb = al_at(Job, 2),
        Tr = al_at(Job, 3),
        Cb = al_at(Job, 4),
        Cr = al_at(Job, 5),
        PtRes = case (al_len(Tr) =:= 0) of
            true -> al_vec([Tb, nil]);
            false -> case al_truthy(A64Cfg) of
                true -> xal_patch_text_a64_loop(
                    Tb,
                    al_len(Tb),
                    al_at(Bvas, 0),
                    Tr,
                    0,
                    al_len(Tr),
                    Bvas,
                    VasBin,
                    A64Cfg,
                    0,
                    nil,
                    Oid
                );
                false -> xal_patch_text_loop(Tb, al_len(Tb), al_at(Bvas, 0), Tr, 0, al_len(Tr), Bvas, VasBin, 0, nil, Oid)
            end
        end,
        case al_truthy(al_at(PtRes, 1)) of
            true -> al_vec([err, Key, al_at(PtRes, 1)]);
            false ->
                PcRes = case (al_len(Cr) =:= 0) of
                    true -> al_vec([Cb, nil]);
                    false -> xal_patch_cdata_loop(Cb, al_len(Cb), Cr, 0, al_len(Cr), Bvas, VasBin, 0, nil, Oid)
                end,
                case al_truthy(al_at(PcRes, 1)) of
                    true -> al_vec([err, Key, al_at(PcRes, 1)]);
                    false -> al_vec([ok, Key, [al_at(PtRes, 0) | al_at(PcRes, 0)]])
                end
        end;
        false -> case (Kind =:= 1) of
            true -> Tb_1 = al_at(Job, 2),
            Tr_1 = al_at(Job, 3),
            Rng = al_at(Job, 4),
            PtRes_1 = case al_truthy(A64Cfg) of
                true ->
                    xal_patch_text_a64_loop(
                        Tb_1,
                        al_at(Rng, 1),
                        al_at(Bvas, 0),
                        Tr_1,
                        al_at(Rng, 2),
                        al_at(Rng, 3),
                        Bvas,
                        VasBin,
                        A64Cfg,
                        al_at(Rng, 0),
                        nil,
                        Oid
                    );
                false ->
                    xal_patch_text_loop(
                        Tb_1,
                        al_at(Rng, 1),
                        al_at(Bvas, 0),
                        Tr_1,
                        al_at(Rng, 2),
                        al_at(Rng, 3),
                        Bvas,
                        VasBin,
                        al_at(Rng, 0),
                        nil,
                        Oid
                    )
            end,
            case al_truthy(al_at(PtRes_1, 1)) of
                true -> al_vec([err, Key, al_at(PtRes_1, 1)]);
                false -> al_vec([ok, Key, al_at(PtRes_1, 0)])
            end;
            false -> Cb_1 = al_at(Job, 4),
            Cr_1 = al_at(Job, 5),
            PcRes_1 = xal_patch_cdata_loop(Cb_1, al_len(Cb_1), Cr_1, 0, al_len(Cr_1), Bvas, VasBin, 0, nil, Oid),
            case al_truthy(al_at(PcRes_1, 1)) of
                true -> al_vec([err, Key, al_at(PcRes_1, 1)]);
                false -> al_vec([ok, Key, al_at(PcRes_1, 0)])
            end
        end
    end.

%% Actor worker loop receiving relocation patch jobs and returning tagged patched byte chunks until nil shutdown.
% !caps: !actors
% -spec xal_patch_worker_loop(pid()) -> any().
xal_patch_worker_loop(Parent) ->
    Cont = receive
        nil -> nil;
        Job -> (Parent ! [self() | xal_exec_patch_job(Job)]),
        true
    end,
    case al_truthy(Cont) of
        true -> xal_patch_worker_loop(Parent);
        false -> nil
    end.

%% Coordinator loop collecting parallel relocation patch results and draining workers cleanly on completion or error.
% !caps: !actors
% -spec xal_patch_pool_loop(xal_veclist(), integer(), #{integer() => any()}, any()) -> any().
xal_patch_pool_loop(RemJobs, Pending, Pmap, FirstErr) ->
    case (Pending =< 0) of
        true -> {values, Pmap, FirstErr};
        false ->
            Wrap = receive AlMsg_1 -> AlMsg_1 end,
            Wpid = al_car(Wrap),
            Res = al_cdr(Wrap),
            Tag = al_at(Res, 0),
            Key = al_at(Res, 1),
            Npmap = case (Tag =:= ok) of
                true -> al_put(Pmap, Key, al_at(Res, 2));
                false -> Pmap
            end,
            Nerr = case ((Tag =:= err) andalso (FirstErr =:= nil orelse FirstErr =:= [])) of
                true -> al_at(Res, 2);
                false -> FirstErr
            end,
            case ((RemJobs =:= nil orelse RemJobs =:= []) orelse al_truthy(Nerr)) of
                true ->
                    (Wpid ! nil),
                    xal_patch_pool_loop(RemJobs, al_wrap((Pending - 1)), Npmap, Nerr);
                false ->
                    (Wpid ! al_car(RemJobs)),
                    xal_patch_pool_loop(al_cdr(RemJobs), Pending, Npmap, Nerr)
            end
    end.

%% Run relocation patch jobs sequentially when workers <= 1 or only one job exists.
% -spec xal_patch_seq_loop(xal_veclist(), #{integer() => any()}) -> any().
xal_patch_seq_loop(Jobs, Pmap) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> {values, Pmap, nil};
        false ->
            Res = xal_exec_patch_job(al_car(Jobs)),
            case (al_at(Res, 0) =:= err) of
                true -> {values, nil, al_at(Res, 2)};
                false -> xal_patch_seq_loop(al_cdr(Jobs), al_put(Pmap, al_at(Res, 1), al_at(Res, 2)))
            end
    end.

%% Spawn n actor workers for parallel relocation patching.
% !caps: !actors
% -spec xal_spawn_patch_workers(pid(), integer(), list(pid())) -> list(pid()).
xal_spawn_patch_workers(Parent, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            xal_spawn_patch_workers(
                Parent,
                al_wrap((N - 1)),
                [spawn(fun() -> xal_patch_worker_loop(Parent) end) | Acc]
            )
    end.

%% Sum relocation work bytes across patch jobs to avoid actor-spawn overhead on small links.
% -spec xal_sum_patch_work(xal_veclist(), integer()) -> integer().
xal_sum_patch_work(Jobs, Acc) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> Acc;
        false -> xal_sum_patch_work(al_cdr(Jobs), al_wrap((Acc + al_at(al_car(Jobs), 9))))
    end.

%% Execute relocation patch jobs sequentially for small links (<256 KiB reloc work) or across a work-stealing LPT actor pool.
% !caps: !actors
% -spec xal_run_patch_jobs(xal_veclist(), integer()) -> any().
xal_run_patch_jobs(Jobs, Workers) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> {values, #{}, nil};
        false -> case ((Workers =< 1) orelse al_null(al_cdr(Jobs)) orelse (xal_sum_patch_work(Jobs, 0) < 262144)) of
            true -> xal_patch_seq_loop(Jobs, #{});
            false -> Sorted = xal_sort_vdesc(Jobs, 9),
            Nw = xal_min2(Workers, xal_list_len(Sorted)),
            Pids = xal_spawn_patch_workers(self(), Nw, nil),
            {values, Rem, Pend} = xal_dispatch_init(Pids, Sorted, 0),
            xal_patch_pool_loop(Rem, Pend, #{}, nil)
        end
    end.

%% Split huge .text (>= 32KB rel32 = 4096 relocs) into 4 parallel slices across workers!
% -spec xal_build_patch_jobs(list(xal_idxobjpair()), xal_idxintmap(), xal_idxintmap(), xal_idxintmap(), xal_idxintmap(), xal_idxstrmap(), integer(), any(), xal_veclist()) -> xal_veclist().
xal_build_patch_jobs(Iobjs, ToffsMap, GvaMap, MvaMap, CvaMap, VasMap, Workers, A64Cfg, Acc) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            Tr = al_at(Obj, 11),
            Cr = al_at(Obj, 12),
            Trlen = al_len(Tr),
            Crlen = al_len(Cr),
            Work = al_wrap((Trlen + Crlen)),
            case (Work =:= 0) of
                true -> xal_build_patch_jobs(al_cdr(Iobjs), ToffsMap, GvaMap, MvaMap, CvaMap, VasMap, Workers, A64Cfg, Acc);
                false ->
                    Bvas = al_vec([
                        al_wrap((4194304 + maps:get(Idx, ToffsMap, nil))),
                        maps:get(Idx, GvaMap, nil),
                        maps:get(Idx, MvaMap, nil),
                        maps:get(Idx, CvaMap, nil)
                    ]),
                    Tb = al_at(Obj, 3),
                    Cb = al_at(Obj, 6),
                    Vbin = maps:get(Idx, VasMap, nil),
                    Oid = al_at(Obj, 0),
                    Basek = al_wrap((Idx bsl 3)),
                    JobA64 = case al_truthy(A64Cfg) of
                        true -> al_vec([maps:get(Idx, al_at(A64Cfg, 0), nil), al_at(A64Cfg, 1)]);
                        false -> nil
                    end,
                    case ((Workers > 1) andalso (Trlen >= 32768)) of
                        true ->
                            Tlen = al_len(Tb),
                            Q1 = ((Trlen bsr 2) band -8),
                            Q2 = ((Trlen bsr 1) band -8),
                            Q3 = (al_wrap((Q2 + Q1)) band -8),
                            R1 = xal_read_u32_at(Tr, Q1),
                            R2 = xal_read_u32_at(Tr, Q2),
                            R3 = xal_read_u32_at(Tr, Q3),
                            O1 = case al_truthy(A64Cfg) of
                                true -> (R1 band 536870911);
                                false -> R1
                            end,
                            O2 = case al_truthy(A64Cfg) of
                                true -> (R2 band 536870911);
                                false -> R2
                            end,
                            O3 = case al_truthy(A64Cfg) of
                                true -> (R3 band 536870911);
                                false -> R3
                            end,
                            case ((O1 =< O2) andalso (O2 =< O3) andalso (O3 =< Tlen)) of
                                true ->
                                    J0 = al_vec([1, al_wrap((Basek + 1)), Tb, Tr, al_vec([0, O1, 0, Q1]), nil, Bvas, Vbin, Oid, Q1, JobA64]),
                                    J1 = al_vec([
                                        1,
                                        al_wrap((Basek + 2)),
                                        Tb,
                                        Tr,
                                        al_vec([O1, O2, Q1, Q2]),
                                        nil,
                                        Bvas,
                                        Vbin,
                                        Oid,
                                        al_wrap((Q2 - Q1)),
                                        JobA64
                                    ]),
                                    J2 = al_vec([
                                        1,
                                        al_wrap((Basek + 3)),
                                        Tb,
                                        Tr,
                                        al_vec([O2, O3, Q2, Q3]),
                                        nil,
                                        Bvas,
                                        Vbin,
                                        Oid,
                                        al_wrap((Q3 - Q2)),
                                        JobA64
                                    ]),
                                    J3 = al_vec([
                                        1,
                                        al_wrap((Basek + 4)),
                                        Tb,
                                        Tr,
                                        al_vec([O3, Tlen, Q3, Trlen]),
                                        nil,
                                        Bvas,
                                        Vbin,
                                        Oid,
                                        al_wrap((Trlen - Q3)),
                                        JobA64
                                    ]),
                                    A1 = [J3 | [J2 | [J1 | [J0 | Acc]]]],
                                    A2 = case (Crlen > 0) of
                                        true -> [al_vec([2, al_wrap((Basek + 5)), nil, nil, Cb, Cr, Bvas, Vbin, Oid, Crlen, JobA64]) | A1];
                                        false -> A1
                                    end,
                                    xal_build_patch_jobs(al_cdr(Iobjs), ToffsMap, GvaMap, MvaMap, CvaMap, VasMap, Workers, A64Cfg, A2);
                                false ->
                                    Job = al_vec([0, Basek, Tb, Tr, Cb, Cr, Bvas, Vbin, Oid, Work, JobA64]),
                                    xal_build_patch_jobs(
                                        al_cdr(Iobjs),
                                        ToffsMap,
                                        GvaMap,
                                        MvaMap,
                                        CvaMap,
                                        VasMap,
                                        Workers,
                                        A64Cfg,
                                        [Job | Acc]
                                    )
                            end;
                        false ->
                            Job_1 = al_vec([0, Basek, Tb, Tr, Cb, Cr, Bvas, Vbin, Oid, Work, JobA64]),
                            xal_build_patch_jobs(
                                al_cdr(Iobjs),
                                ToffsMap,
                                GvaMap,
                                MvaMap,
                                CvaMap,
                                VasMap,
                                Workers,
                                A64Cfg,
                                [Job_1 | Acc]
                            )
                    end
            end
    end.

%% Final chunk assembly helpers (only ~250 whole-section chunks!)
%% Assemble aligned patched .text buffers (reassembling 4-way split slices) and AArch64 veneer islands in order.
% -spec xal_emit_texts_patched(list(xal_idxobjpair()), xal_idxintmap(), integer(), #{integer() => any()}, boolean(), any(), xal_strlist()) -> any().
xal_emit_texts_patched(Iobjs, ToffsMap, CurOff, Pmap, IsA64, ObjVlists, Chunks) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> {values, CurOff, Chunks};
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            ObjOff = maps:get(Idx, ToffsMap, nil),
            Pad = al_wrap((ObjOff - CurOff)),
            C0 = case (Pad > 0) of
                true ->
                    [case al_truthy(IsA64) of
    true -> xal_a64_nops(Pad);
    false -> xal_nops(Pad)
end | Chunks];
                false -> Chunks
            end,
            Basek = al_wrap((Idx bsl 3)),
            S0 = maps:get(al_wrap((Basek + 1)), Pmap, nil),
            Tlen = al_len(al_at(Obj, 3)),
            C1 = case al_truthy(S0) of
                true ->
                    S1 = maps:get(al_wrap((Basek + 2)), Pmap, nil),
                    S2 = maps:get(al_wrap((Basek + 3)), Pmap, nil),
                    S3 = maps:get(al_wrap((Basek + 4)), Pmap, nil),
                    [S3 | [S2 | [S1 | [S0 | C0]]]];
                false ->
                    Pr = maps:get(Basek, Pmap, nil),
                    Tb = case al_truthy(Pr) of
                        true -> al_car(Pr);
                        false -> al_at(Obj, 3)
                    end,
                    case (Tlen > 0) of
                        true -> [Tb | C0];
                        false -> C0
                    end
            end,
            EndOff = al_wrap((ObjOff + Tlen)),
            Vlist = case al_truthy(IsA64) of
                true ->
                    case al_truthy(ObjVlists) of true -> maps:get(Idx, ObjVlists, nil); false -> nil end;
                false -> nil
            end,
            case al_truthy(Vlist) of
                true ->
                    {values, ToffV, C2} = xal_emit_a64_veneers(Vlist, EndOff, C1),
                    xal_emit_texts_patched(al_cdr(Iobjs), ToffsMap, ToffV, Pmap, IsA64, ObjVlists, C2);
                false -> xal_emit_texts_patched(al_cdr(Iobjs), ToffsMap, EndOff, Pmap, IsA64, ObjVlists, C1)
            end
    end.

%% Emit x86-64 relative CALL instructions for each unit init routine followed by leave/ret in xa_init_program.
% -spec xal_emit_init_calls(xal_strlist(), integer(), xal_intmap(), xal_strlist()) -> any().
xal_emit_init_calls(InitSyms, CurOff, SymVa, Chunks) ->
    case (InitSyms =:= nil orelse InitSyms =:= []) of
        true -> {values, al_wrap((CurOff + 2)), [xal_bytes_of([201, 195]) | Chunks], nil};
        false ->
            Isym = al_car(InitSyms),
            Tva = maps:get(Isym, SymVa, nil),
            Rel = al_wrap((Tva - al_wrap((4194304 + al_wrap((CurOff + 5)))))),
            case ((Rel < -2147483648) orelse (Rel > 2147483647)) of
                true -> {values, 0, nil, ("xa_init_program TEXT_REL32 overflow for " ++ Isym)};
                false ->
                    xal_emit_init_calls(
                        al_cdr(InitSyms),
                        al_wrap((CurOff + 5)),
                        SymVa,
                        [bytes_u32(Rel) | [bytes_byte(232) | Chunks]]
                    )
            end
    end.

%% Emit AArch64 BL calls (via veneers when out of range) for each unit init routine plus epilogue in xa_init_program.
% -spec xal_emit_init_calls_a64(xal_strlist(), integer(), xal_intmap(), any(), integer(), xal_strlist()) -> any().
xal_emit_init_calls_a64(InitSyms, CurOff, SymVa, VeneerMap, VeneerThresh, Chunks) ->
    case (InitSyms =:= nil orelse InitSyms =:= []) of
        true ->
            C1 = [bytes_u32(3596551104) | [bytes_u32(2831252477) | [bytes_u32(2432697279) | Chunks]]],
            {values, al_wrap((CurOff + 12)), C1, nil};
        false ->
            Isym = al_car(InitSyms),
            Tva = maps:get(Isym, SymVa, nil),
            Pc = al_wrap((4194304 + CurOff)),
            RawD = al_wrap((Tva - Pc)),
            AbsD = case (RawD < 0) of
                true -> al_wrap((0 - RawD));
                false -> RawD
            end,
            UseV = (AbsD >= VeneerThresh),
            EffTva = case al_truthy(UseV) of
                true -> case al_truthy(VeneerMap) of true -> maps:get(Tva, VeneerMap, nil); false -> nil end;
                false -> Tva
            end,
            case (EffTva =:= nil orelse EffTva =:= []) of
                true -> {values, 0, nil, ("xa_init_program AArch64 veneer missing for " ++ Isym)};
                false ->
                    Delta = al_wrap((EffTva - Pc)),
                    case ((not ((Delta band 3) =:= 0)) orelse (Delta < -134217728) orelse (Delta > 134217724)) of
                        true -> {values, 0, nil, ("xa_init_program AArch64 CALL26 overflow for " ++ Isym)};
                        false ->
                            Word = (2483027968 bor ((Delta bsr 2) band 67108863)),
                            xal_emit_init_calls_a64(
                                al_cdr(InitSyms),
                                al_wrap((CurOff + 4)),
                                SymVa,
                                VeneerMap,
                                VeneerThresh,
                                [bytes_u32(Word) | Chunks]
                            )
                    end
            end
    end.

%% Emit 16-byte AArch64 x16 absolute-branch veneer trampolines (movz/movk/movk/br x16) for each target VA.
% -spec xal_emit_a64_veneers(xal_intlist(), integer(), xal_strlist()) -> any().
xal_emit_a64_veneers(Tvas, CurOff, Chunks) ->
    case (Tvas =:= nil orelse Tvas =:= []) of
        true -> {values, CurOff, Chunks};
        false ->
            Tva = al_car(Tvas),
            W0 = (3531603984 bor al_wrap(((Tva band 65535) bsl 5))),
            W1 = (4070572048 bor al_wrap((((Tva bsr 16) band 65535) bsl 5))),
            W2 = (4072669200 bor al_wrap((((Tva bsr 32) band 65535) bsl 5))),
            W3 = 3592356352,
            C1 = [bytes_u32(W3) | [bytes_u32(W2) | [bytes_u32(W1) | [bytes_u32(W0) | Chunks]]]],
            xal_emit_a64_veneers(al_cdr(Tvas), al_wrap((CurOff + 16)), C1)
    end.

%% Assemble 8-byte-aligned patched .cdata sections into the ELF data segment chunk list.
% -spec xal_emit_cdatas_patched(list(xal_idxobjpair()), integer(), #{integer() => any()}, xal_strlist()) -> any().
xal_emit_cdatas_patched(Iobjs, CurDlen, Pmap, Chunks) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> {values, CurDlen, Chunks};
        false ->
            Pair = al_car(Iobjs),
            Idx = al_car(Pair),
            Obj = al_cdr(Pair),
            Basek = al_wrap((Idx bsl 3)),
            COnly = maps:get(al_wrap((Basek + 5)), Pmap, nil),
            Pr = case al_truthy(COnly) of
                true -> nil;
                false -> maps:get(Basek, Pmap, nil)
            end,
            Cb = case al_truthy(COnly) of
                true -> COnly;
                false -> case al_truthy(Pr) of
                    true -> al_cdr(Pr);
                    false -> al_at(Obj, 6)
                end
            end,
            Clen = al_len(Cb),
            Cdefs = al_at(Obj, 10),
            Crels = al_at(Obj, 12),
            Xdefs = al_at(Obj, 15),
            case ((Clen =:= 0) andalso
                (al_len(Cdefs) =:= 0) andalso
                (al_len(Xdefs) =:= 0) andalso
                (al_len(Crels) =:= 0)) of
                true -> xal_emit_cdatas_patched(al_cdr(Iobjs), CurDlen, Pmap, Chunks);
                false ->
                    Pad = xal_align_pad(CurDlen, 8),
                    C0 = case (Pad > 0) of
                        true -> [xal_zeros(Pad) | Chunks];
                        false -> Chunks
                    end,
                    C1 = case (Clen > 0) of
                        true -> [Cb | C0];
                        false -> C0
                    end,
                    xal_emit_cdatas_patched(al_cdr(Iobjs), al_wrap((CurDlen + al_wrap((Pad + Clen)))), Pmap, C1)
            end
    end.

%% Assemble 8-byte-aligned .gdata or .mdata sections into the ELF data segment chunk list.
% -spec xal_emit_gmdatas(list(xal_idxobjpair()), integer(), integer(), integer(), xal_strlist()) -> any().
xal_emit_gmdatas(Iobjs, ByteSlot, DefSlot, CurDlen, Chunks) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> {values, CurDlen, Chunks};
        false ->
            Obj = al_cdr(al_car(Iobjs)),
            B = al_at(Obj, ByteSlot),
            Blen = al_len(B),
            Defs = al_at(Obj, DefSlot),
            case ((Blen =:= 0) andalso (al_len(Defs) =:= 0)) of
                true -> xal_emit_gmdatas(al_cdr(Iobjs), ByteSlot, DefSlot, CurDlen, Chunks);
                false ->
                    Pad = xal_align_pad(CurDlen, 8),
                    C0 = case (Pad > 0) of
                        true -> [xal_zeros(Pad) | Chunks];
                        false -> Chunks
                    end,
                    C1 = case (Blen > 0) of
                        true -> [B | C0];
                        false -> C0
                    end,
                    xal_emit_gmdatas(al_cdr(Iobjs), ByteSlot, DefSlot, al_wrap((CurDlen + al_wrap((Pad + Blen)))), C1)
            end
    end.

%% Sum total packed 8-byte relocation entries across all objects for link statistics.
% -spec xal_count_rels_loop(xal_veclist(), integer(), integer()) -> integer().
xal_count_rels_loop(Objs, Slot, Acc) ->
    case (Objs =:= nil orelse Objs =:= []) of
        true -> Acc;
        false -> xal_count_rels_loop(al_cdr(Objs), Slot, al_wrap((Acc + (al_len(al_at(al_car(Objs), Slot)) bsr 3))))
    end.

%% Unpack one object's UNIQ_EXPORT or CAP_EXPORT binary table into a global fn -> (owner-idx . mask) map.
% -spec xal_collect_all_uexp_bin(string(), integer(), integer(), integer(), xal_uniqownermaskmap()) -> xal_uniqownermaskmap().
xal_collect_all_uexp_bin(Bin, Pos, N, Oi, Mp) ->
    case (Pos >= N) of
        true -> Mp;
        false ->
            {values, Nm, P1} = xal_read_str_at(Bin, Pos),
            Um = xal_read_u64_at(Bin, P1),
            xal_collect_all_uexp_bin(Bin, al_wrap((P1 + 8)), N, Oi, al_put(Mp, Nm, [Oi | Um]))
    end.

%% Collect all exported !unique parameter bitmasks across all linked objects.
% -spec xal_collect_all_uexp(list(xal_idxobjpair()), xal_uniqownermaskmap()) -> xal_uniqownermaskmap().
xal_collect_all_uexp(Iobjs, Mp) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> Mp;
        false ->
            Pair = al_car(Iobjs),
            Oi = al_car(Pair),
            Ue = al_at(al_cdr(Pair), 16),
            Ulen = al_len(Ue),
            xal_collect_all_uexp(
                al_cdr(Iobjs),
                case (Ulen =:= 0) of
                    true -> Mp;
                    false -> xal_collect_all_uexp_bin(Ue, 0, Ulen, Oi, Mp)
                end
            )
    end.

%% Return the base name without a trailing '$u' unchecked-entry suffix, or nil if absent.
% -spec xal_opt_strip_u(string()) -> any().
xal_opt_strip_u(S) ->
    N = al_len(S),
    case ((N >= 3) andalso al_truthy(string_eq_at(S, al_wrap((N - 2)), "$u"))) of
        true -> al_sub(S, 0, al_wrap((N - 2)));
        false -> nil
    end.

%% Classify a relocation symbol as #(kind raw stripped-or-nil); closures never strip '$u' so '*$u' names cannot evade checks.
% -spec xal_parse_rel_sym(string()) -> any().
xal_parse_rel_sym(Sym) ->
    N = al_len(Sym),
    case ((N >= 5) andalso al_truthy(string_eq_at(Sym, 0, "xfn:"))) of
        true -> Raw = string:lowercase(al_sub(Sym, 4, N)),
        al_vec([fn, Raw, xal_opt_strip_u(Raw)]);
        false -> case ((N >= 7) andalso al_truthy(string_eq_at(Sym, 0, "xa_fn_"))) of
            true -> Raw_1 = string:lowercase(al_sub(Sym, 6, N)),
            al_vec([fn, Raw_1, xal_opt_strip_u(Raw_1)]);
            false -> case ((N >= 6) andalso al_truthy(string_eq_at(Sym, 0, "xclo:"))) of
                true -> al_vec([clo, string:lowercase(al_sub(Sym, 5, N)), nil]);
                false -> case ((N >= 8) andalso al_truthy(string_eq_at(Sym, 0, "xa_clo_"))) of
                    true -> al_vec([clo, string:lowercase(al_sub(Sym, 7, N)), nil]);
                    false -> nil
                end
            end
        end
    end.

%% Verify one candidate function name against global UNIQ_EXPORT masks and the caller's UNIQ_CHECKED set.
% -spec xal_check_one_uniq(atom(), string(), integer(), xal_intmap(), xal_ownermaskmap()) -> any().
xal_check_one_uniq(Kind, Fn, Oi, ObjUchk, AllUexp) ->
    Exp = maps:get(Fn, AllUexp, nil),
    case (Exp =:= nil orelse Exp =:= []) of
        true -> nil;
        false -> case (Kind =:= clo) of
            true -> ("Link error: !unique function " ++ Fn ++ " cannot escape as closure across .xao2");
            false -> case (not (al_car(Exp) =:= Oi)) of
                true -> Want = al_cdr(Exp),
                Got = maps:get(Fn, ObjUchk, nil),
                case (al_truthy(Got) andalso (Got =:= Want)) of
                    true -> nil;
                    false -> ("Link error: cross-unit !unique contract mismatch for " ++ Fn)
                end;
                false -> nil
            end
        end
    end.

%% Enforce that no !unique function escapes as a cross-unit closure and that every cross-unit caller matches UNIQ_EXPORT.
% -spec xal_check_obj_uniq_rels(string(), integer(), integer(), integer(), xal_intmap(), xal_ownermaskmap()) -> any().
xal_check_obj_uniq_rels(Rbin, Pos, N, Oi, ObjUchk, AllUexp) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            {values, Sym, Npos} = xal_read_str_at(Rbin, Pos),
            Parsed = xal_parse_rel_sym(Sym),
            case (Parsed =:= nil orelse Parsed =:= []) of
                true -> xal_check_obj_uniq_rels(Rbin, Npos, N, Oi, ObjUchk, AllUexp);
                false ->
                    Kind = al_at(Parsed, 0),
                    Raw = al_at(Parsed, 1),
                    Alt = al_at(Parsed, 2),
                    E1 = xal_check_one_uniq(Kind, Raw, Oi, ObjUchk, AllUexp),
                    case al_truthy(E1) of
                        true -> E1;
                        false ->
                            E2 = case al_truthy(Alt) of
                                true -> xal_check_one_uniq(Kind, Alt, Oi, ObjUchk, AllUexp);
                                false -> nil
                            end,
                            case al_truthy(E2) of
                                true -> E2;
                                false -> xal_check_obj_uniq_rels(Rbin, Npos, N, Oi, ObjUchk, AllUexp)
                            end
                    end
            end
    end.

%% Verify !unique contract consistency for every object's external relocations.
% -spec xal_verify_uniq_links_loop(list(xal_idxobjpair()), xal_ownermaskmap()) -> any().
xal_verify_uniq_links_loop(Iobjs, AllUexp) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> nil;
        false ->
            Pair = al_car(Iobjs),
            Oi = al_car(Pair),
            Obj = al_cdr(Pair),
            Rbin = al_at(Obj, 13),
            Rlen = al_len(Rbin),
            case (Rlen =:= 0) of
                true -> xal_verify_uniq_links_loop(al_cdr(Iobjs), AllUexp);
                false ->
                    ObjUchk = xal_unpack_u64_map(al_at(Obj, 17)),
                    Err = xal_check_obj_uniq_rels(Rbin, 0, Rlen, Oi, ObjUchk, AllUexp),
                    case al_truthy(Err) of
                        true -> Err;
                        false -> xal_verify_uniq_links_loop(al_cdr(Iobjs), AllUexp)
                    end
            end
    end.

%% Run cross-unit !unique contract and non-escaping closure verification across all linked XaoObjects.
% -spec xal_verify_uniq_links(list(xal_idxobjpair())) -> any().
xal_verify_uniq_links(Iobjs) ->
    % with-arena
    AllUexp = xal_collect_all_uexp(Iobjs, #{}),
    case (al_len(AllUexp) =:= 0) of
        true -> nil;
        false -> xal_verify_uniq_links_loop(Iobjs, AllUexp)
    end.

%% Aggregate all CAP_EXPORT masks plus global EFF_ESCAPE and PURE_IND_CALL flags across all linked objects.
% -spec xal_collect_cap_info(list(xal_idxobjpair()), xal_uniqownermaskmap(), boolean(), boolean()) -> list().
xal_collect_cap_info(Iobjs, AllCexp, AnyEe, AnyPic) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> al_vec([AllCexp, AnyEe, AnyPic]);
        false ->
            Pair = al_car(Iobjs),
            Oi = al_car(Pair),
            Obj = al_cdr(Pair),
            Ce = al_at(Obj, 18),
            Clen = al_len(Ce),
            Nce = case (Clen =:= 0) of
                true -> AllCexp;
                false -> xal_collect_all_uexp_bin(Ce, 0, Clen, Oi, AllCexp)
            end,
            Nee = case AnyEe of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_at(Obj, 20) end,
            Npic = case AnyPic of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> al_at(Obj, 21) end,
            xal_collect_cap_info(al_cdr(Iobjs), Nce, Nee, Npic)
    end.

%% Verify one candidate function name against global CAP_EXPORT masks and !dyn closure-escape rules.
% -spec xal_check_one_cap(atom(), string(), integer(), boolean(), xal_intmap(), xal_ownermaskmap()) -> any().
xal_check_one_cap(Kind, Fn, Oi, ObjEe, ObjCchk, AllCexp) ->
    Exp = maps:get(Fn, AllCexp, nil),
    case (Exp =:= nil orelse Exp =:= []) of
        true -> nil;
        false ->
            Owner = al_car(Exp),
            Cmask = al_cdr(Exp),
            case (Kind =:= clo) of
                true -> case (Owner =:= Oi) of
                    true ->
                        case ((Cmask > 0) andalso (not al_truthy(ObjEe))) of
                            true -> ("Link error: effectful function " ++ Fn ++ " cannot escape as closure across .xao2 without !dyn");
                            false -> nil
                        end;
                    false ->
                        Got = maps:get(Fn, ObjCchk, nil),
                        case (Cmask > 0) of
                            true -> case (al_truthy(ObjEe) andalso (Got =:= Cmask)) of
                                true -> nil;
                                false -> ("Link error: effectful function " ++ Fn ++ " cannot escape as closure across .xao2 without !dyn")
                            end;
                            false -> case (Got =:= Cmask) of
                                true -> nil;
                                false -> ("Link error: cross-unit capability mismatch for " ++ Fn)
                            end
                        end
                end;
                false -> case (not (Owner =:= Oi)) of
                    true -> case (maps:get(Fn, ObjCchk, nil) =:= Cmask) of
                        true -> nil;
                        false -> ("Link error: cross-unit capability mismatch for " ++ Fn)
                    end;
                    false -> nil
                end
            end
    end.

%% Verify cross-unit capability masks and reject effectful closure escapes without !dyn.
% -spec xal_check_obj_cap_rels(string(), integer(), integer(), integer(), boolean(), xal_intmap(), xal_ownermaskmap()) -> any().
xal_check_obj_cap_rels(Rbin, Pos, N, Oi, ObjEe, ObjCchk, AllCexp) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            {values, Sym, Npos} = xal_read_str_at(Rbin, Pos),
            Parsed = xal_parse_rel_sym(Sym),
            case (Parsed =:= nil orelse Parsed =:= []) of
                true -> xal_check_obj_cap_rels(Rbin, Npos, N, Oi, ObjEe, ObjCchk, AllCexp);
                false ->
                    Kind = al_at(Parsed, 0),
                    Raw = al_at(Parsed, 1),
                    Alt = al_at(Parsed, 2),
                    E1 = xal_check_one_cap(Kind, Raw, Oi, ObjEe, ObjCchk, AllCexp),
                    case al_truthy(E1) of
                        true -> E1;
                        false ->
                            E2 = case al_truthy(Alt) of
                                true -> xal_check_one_cap(Kind, Alt, Oi, ObjEe, ObjCchk, AllCexp);
                                false -> nil
                            end,
                            case al_truthy(E2) of
                                true -> E2;
                                false -> xal_check_obj_cap_rels(Rbin, Npos, N, Oi, ObjEe, ObjCchk, AllCexp)
                            end
                    end
            end
    end.

%% Verify capability contract consistency for every object's external relocations.
% -spec xal_verify_cap_links_loop(list(xal_idxobjpair()), xal_ownermaskmap()) -> any().
xal_verify_cap_links_loop(Iobjs, AllCexp) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> nil;
        false ->
            Pair = al_car(Iobjs),
            Oi = al_car(Pair),
            Obj = al_cdr(Pair),
            Rbin = al_at(Obj, 13),
            Rlen = al_len(Rbin),
            case (Rlen =:= 0) of
                true -> xal_verify_cap_links_loop(al_cdr(Iobjs), AllCexp);
                false ->
                    ObjEe = al_at(Obj, 20),
                    ObjCchk = xal_unpack_u64_map(al_at(Obj, 19)),
                    Err = xal_check_obj_cap_rels(Rbin, 0, Rlen, Oi, ObjEe, ObjCchk, AllCexp),
                    case al_truthy(Err) of
                        true -> Err;
                        false -> xal_verify_cap_links_loop(al_cdr(Iobjs), AllCexp)
                    end
            end
    end.

%% Enforce cross-unit static capability safety, rejecting pure dynamic closure calls combined with escaping effectful closures.
% -spec xal_verify_cap_links(list(xal_idxobjpair())) -> any().
xal_verify_cap_links(Iobjs) ->
    % with-arena
    Info = xal_collect_cap_info(Iobjs, #{}, nil, nil),
    AllCexp = al_at(Info, 0),
    AnyEe = al_at(Info, 1),
    AnyPic = al_at(Info, 2),
    case (al_truthy(AnyEe) andalso al_truthy(AnyPic)) of
        true -> "Link error: cannot link pure dynamic closure call with escaping effectful closure";
        false -> case (al_len(AllCexp) =:= 0) of
            true -> nil;
            false -> xal_verify_cap_links_loop(Iobjs, AllCexp)
        end
    end.

%% Main Linker Entry: returns (values stats-vec err-or-nil)
%% stats-vec: #(out-elf elf-bytes code-bytes data-bytes bss-bytes symbols exports rel32 rel64)
%% Link XaoObjects into an ELF64 executable using explicit veneer threshold and optional preflight output staging info.
% !caps: (!fs !exec !actors !try)
% -spec xal_link_xao_objects_with_thresh_staged(xal_veclist(), string(), integer(), integer(), integer(), any()) -> any().
xal_link_xao_objects_with_thresh_staged(Objs, OutElf, BssSize, Workers, VeneerThresh, StageInfo) ->
    case (Objs =:= nil orelse Objs =:= []) of
        true -> {values, nil, "Cannot link empty object list"};
        false -> case ((BssSize < 0) orelse (BssSize > 268435456)) of
            true -> {values, nil, "Invalid bss-size (must be 0..268435456)"};
            false -> case ((Workers < 0) orelse (Workers > 64)) of
                true -> {values, nil, "Invalid workers (must be 0..64)"};
                false -> {values, IsA64, ArchErr} = xal_detect_arch(Objs),
                case al_truthy(ArchErr) of
                    true -> {values, nil, ArchErr};
                    false ->
                        Iobjs = xal_idx_list(Objs, 0, nil),
                        Uerr = xal_verify_uniq_links(Iobjs),
                        Cerr = case al_truthy(Uerr) of
                            true -> Uerr;
                            false -> xal_verify_cap_links(Iobjs)
                        end,
                        case al_truthy(Cerr) of
                            true -> {values, nil, Cerr};
                            false ->
                                Tlay = xal_p1_layout_text(Iobjs, IsA64, VeneerThresh),
                                Err1 = al_at(Tlay, 12),
                                case al_truthy(Err1) of
                                    true -> {values, nil, Err1};
                                    false ->
                                        ToffsMap = al_at(Tlay, 0),
                                        InitSyms = al_at(Tlay, 1),
                                        InitOff = al_at(Tlay, 2),
                                        SymVa1 = al_at(Tlay, 4),
                                        RtIobjs = al_at(Tlay, 5),
                                        NonrtIobjs = al_at(Tlay, 6),
                                        ObjVmaps = al_at(Tlay, 7),
                                        ObjVlists = al_at(Tlay, 8),
                                        InitVmap = al_at(Tlay, 9),
                                        InitVlist = al_at(Tlay, 10),
                                        Codeend = al_at(Tlay, 11),
                                        Dataoff = case al_truthy(IsA64) of
                                            true -> (al_wrap((Codeend + 65535)) band -65536);
                                            false -> xal_page_align_4096(Codeend)
                                        end,
                                        Datavaddr = al_wrap((4194304 + Dataoff)),
                                        A64Cfg = case al_truthy(IsA64) of
                                            true -> al_vec([ObjVmaps, VeneerThresh]);
                                            false -> nil
                                        end,
                                        {values, D1, SymVa2, CvaMap1, Err2} = xal_p1_cdata(RtIobjs, 0, Datavaddr, SymVa1, #{}),
                                        case al_truthy(Err2) of
                                            true -> {values, nil, Err2};
                                            false ->
                                                D1a = al_wrap((D1 + xal_align_pad(D1, 8))),
                                                ConstStartVa = al_wrap((Datavaddr + D1a)),
                                                Sv2b = al_put(al_put(SymVa2, "xa_user_globals_start", ConstStartVa), "xa_const_globals_start", ConstStartVa),
                                                {values, D2, SymVa3, GvaMap, Err3} = xal_p1_gmdata_start(Iobjs, al_vec([4, 8, "GDATA_DEF"]), D1a, Datavaddr, Sv2b),
                                                case al_truthy(Err3) of
                                                    true -> {values, nil, Err3};
                                                    false ->
                                                        D2a = al_wrap((D2 + xal_align_pad(D2, 8))),
                                                        ConstEndVa = al_wrap((Datavaddr + D2a)),
                                                        Sv3b = al_put(al_put(SymVa3, "xa_const_globals_end", ConstEndVa), "xa_mut_globals_start", ConstEndVa),
                                                        {values, D3, SymVa4, MvaMap, Err4} = xal_p1_gmdata_start(Iobjs, al_vec([5, 9, "MDATA_DEF"]), D2a, Datavaddr, Sv3b),
                                                        case al_truthy(Err4) of
                                                            true -> {values, nil, Err4};
                                                            false ->
                                                                D3a = al_wrap((D3 + xal_align_pad(D3, 8))),
                                                                MutEndVa = al_wrap((Datavaddr + D3a)),
                                                                Sv4b = al_put(al_put(SymVa4, "xa_mut_globals_end", MutEndVa), "xa_user_globals_end", MutEndVa),
                                                                {values, D4, SymVa5, CvaMap, Err5} = xal_p1_cdata(NonrtIobjs, D3a, Datavaddr, Sv4b, CvaMap1),
                                                                case al_truthy(Err5) of
                                                                    true -> {values, nil, Err5};
                                                                    false ->
                                                                        {values, NBtbl, HasBtExt, FastBtBytes} = xal_collect_btbl_fast(Iobjs, CvaMap, ToffsMap, IsA64, ObjVlists),
                                                                        HasBtbl = (NBtbl > 0),
                                                                        {values, NExps, Dups, HasExt, FastExpBytes} = xal_collect_exps_fast(Iobjs, CvaMap, HasBtbl),
                                                                        D4a = al_wrap((D4 + xal_align_pad(D4, 8))),
                                                                        Sv5b = al_put(SymVa5, "xa_exports_table", al_wrap((Datavaddr + D4a))),
                                                                        ExpTblBytes = al_wrap((al_wrap((al_wrap((NExps + 1)) * 24)) + case al_truthy(HasBtbl) of
    true -> al_wrap((al_wrap((NBtbl + 1)) * 24));
    false -> 0
end)),
                                                                        D5 = al_wrap((D4a + ExpTblBytes)),
                                                                        D5a = al_wrap((D5 + xal_align_pad(D5, 8))),
                                                                        NeedProf = (not al_truthy(maps:get("xa_prof_table", Sv5b, nil))),
                                                                        Sv5c = case al_truthy(NeedProf) of
                                                                            true -> al_put(Sv5b, "xa_prof_table", al_wrap((Datavaddr + D5a)));
                                                                            false -> Sv5b
                                                                        end,
                                                                        Datasz = case al_truthy(NeedProf) of
                                                                            true -> al_wrap((D5a + 8));
                                                                            false -> D5a
                                                                        end,
                                                                        Bsspad = xal_align_pad(Datasz, 8),
                                                                        SymVa0 = al_put(Sv5c, "xa_bss_base", al_wrap((Datavaddr + al_wrap((Datasz + Bsspad))))),
                                                                        Dmemsz = al_wrap((Datasz + al_wrap((Bsspad + BssSize)))),
                                                                        StartVa = maps:get("_start", SymVa0, nil),
                                                                        case (StartVa =:= nil orelse StartVa =:= []) of
                                                                            true -> {values, nil, "Missing entry symbol '_start'"};
                                                                            false ->
                                                                                {values, VasMap0, Mm1, Mr1, MissIobjs} = xal_resolve_all_objs(Iobjs, SymVa0),
                                                                                {values, Mm1e0, Mr1e0} = case al_truthy(HasExt) of
                                                                                    true -> xal_collect_ext_exp_all(Iobjs, CvaMap, SymVa0, Mm1, Mr1);
                                                                                    false -> {values, Mm1, Mr1}
                                                                                end,
                                                                                {values, Mm1e, Mr1e} = case al_truthy(HasBtExt) of
                                                                                    true -> xal_collect_ext_btbl_all(Iobjs, CvaMap, SymVa0, Mm1e0, Mr1e0);
                                                                                    false -> {values, Mm1e0, Mr1e0}
                                                                                end,
                                                                                NeedLazy = case (not (Mr1e =:= nil orelse Mr1e =:= [])) of true -> xal_has_xclo_sym(Mr1e); false -> nil end,
                                                                                SymVa = case al_truthy(NeedLazy) of
                                                                                    true -> xal_resolve_lazy_xclo(Iobjs, CvaMap, Mm1e, SymVa0);
                                                                                    false -> SymVa0
                                                                                end,
                                                                                {values, VasMap, Mm2, Mr2} = case al_truthy(NeedLazy) of
                                                                                    true -> xal_reresolve_missed_objs(MissIobjs, SymVa, VasMap0, #{}, nil);
                                                                                    false -> {values, VasMap0, Mm1, Mr1}
                                                                                end,
                                                                                {values, Mm3, Mr3} = xal_check_sym_list(InitSyms, SymVa, Mm2, Mr2),
                                                                                {values, PubExpBytes, Mm4a, Mr4a} = case al_truthy(FastExpBytes) of
                                                                                    true -> {values, FastExpBytes, Mm3, Mr3};
                                                                                    false -> xal_build_exps_slow(Iobjs, al_vec([CvaMap, Dups, HasBtbl]), SymVa, Mm3, Mr3)
                                                                                end,
                                                                                {values, BtBytes, _Mm4, Mr4} = case (not al_truthy(HasBtbl)) of
                                                                                    true -> {values, "", Mm4a, Mr4a};
                                                                                    false -> case al_truthy(FastBtBytes) of
                                                                                        true -> {values, FastBtBytes, Mm4a, Mr4a};
                                                                                        false -> xal_build_btbl_slow(Iobjs, al_vec([CvaMap, ToffsMap, IsA64, ObjVlists]), SymVa, Mm4a, Mr4a)
                                                                                    end
                                                                                end,
                                                                                case al_truthy(Mr4) of
                                                                                    true -> {values, nil, xal_format_missing(lists:reverse(Mr4))};
                                                                                    false ->
                                                                                        ExpBytes = case al_truthy(HasBtbl) of
                                                                                            true -> bytes_concat([PubExpBytes, BtBytes]);
                                                                                            false -> PubExpBytes
                                                                                        end,
                                                                                        Pjobs = xal_build_patch_jobs(Iobjs, ToffsMap, GvaMap, MvaMap, CvaMap, VasMap, Workers, A64Cfg, nil),
                                                                                        {values, Pmap, Perr} = xal_run_patch_jobs(Pjobs, Workers),
                                                                                        case al_truthy(Perr) of
                                                                                            true -> {values, nil, Perr};
                                                                                            false ->
                                                                                                xal_link_emit_elf64(
                                                                                                    al_vec([
                                                                                                        StartVa,
                                                                                                        Codeend,
                                                                                                        Dataoff,
                                                                                                        Datavaddr,
                                                                                                        Datasz,
                                                                                                        Dmemsz,
                                                                                                        Iobjs,
                                                                                                        ToffsMap,
                                                                                                        Pmap,
                                                                                                        InitOff,
                                                                                                        InitSyms,
                                                                                                        SymVa,
                                                                                                        RtIobjs,
                                                                                                        NonrtIobjs,
                                                                                                        ExpBytes,
                                                                                                        NExps,
                                                                                                        NeedProf,
                                                                                                        Objs,
                                                                                                        BssSize,
                                                                                                        OutElf,
                                                                                                        IsA64,
                                                                                                        ObjVlists,
                                                                                                        InitVmap,
                                                                                                        InitVlist,
                                                                                                        VeneerThresh,
                                                                                                        StageInfo
                                                                                                    ])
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
        end
    end.

%% Link XaoObjects into an ELF64 executable (verify arch/!unique/caps, Pass 1 layout, lazy xclo, Pass 2 parallel patch, emit).
% !caps: (!fs !exec !actors !try)
xal_link_xao_objects_with_thresh(Objs, OutElf, BssSize, Workers, VeneerThresh) ->
    xal_link_xao_objects_with_thresh_staged(Objs, OutElf, BssSize, Workers, VeneerThresh, nil).

%% Link XaoObjects into an ELF64 executable using the default 128 MiB AArch64 veneer threshold and optional preflight staging.
% !caps: (!fs !exec !actors !try)
xal_link_xao_objects_staged(Objs, OutElf, BssSize, Workers, StageInfo) ->
    xal_link_xao_objects_with_thresh_staged(Objs, OutElf, BssSize, Workers, 134217728, StageInfo).

%% Link XaoObjects into an ELF64 executable using the default 128 MiB AArch64 veneer threshold.
% !caps: (!fs !exec !actors !try)
% -spec xal_link_xao_objects(xal_veclist(), string(), integer(), integer()) -> any().
xal_link_xao_objects(Objs, OutElf, BssSize, Workers) ->
    xal_link_xao_objects_with_thresh_staged(Objs, OutElf, BssSize, Workers, 134217728, nil).

%% Concatenate ELF64 headers, patched .text, synthesized xa_init_program, .data segments, and atomically publish the binary.
% !caps: (!fs !exec !try)
% -spec xal_link_emit_elf64(list()) -> any().
xal_link_emit_elf64(St) ->
    StartVa = al_at(St, 0),
    Codeend = al_at(St, 1),
    Dataoff = al_at(St, 2),
    Datavaddr = al_at(St, 3),
    Datasz = al_at(St, 4),
    Dmemsz = al_at(St, 5),
    Iobjs = al_at(St, 6),
    ToffsMap = al_at(St, 7),
    Pmap = al_at(St, 8),
    InitOff = al_at(St, 9),
    InitSyms = al_at(St, 10),
    SymVa = al_at(St, 11),
    RtIobjs = al_at(St, 12),
    NonrtIobjs = al_at(St, 13),
    ExpBytes = al_at(St, 14),
    NExps = al_at(St, 15),
    NeedProf = al_at(St, 16),
    Objs = al_at(St, 17),
    BssSize = al_at(St, 18),
    OutElf = al_at(St, 19),
    IsA64 = al_at(St, 20),
    ObjVlists = al_at(St, 21),
    InitVmap = al_at(St, 22),
    InitVlist = al_at(St, 23),
    VeneerThresh = al_at(St, 24),
    StageInfo = case (al_len(St) > 25) of
        true -> al_at(St, 25);
        false -> nil
    end,
    Palign = case al_truthy(IsA64) of
        true -> 65536;
        false -> 4096
    end,
    Ehdr = xal_pack_ehdr_arch(StartVa, IsA64),
    Pht = xal_pack_phdr_align(5, 0, 4194304, Codeend, Codeend, Palign),
    Phd = xal_pack_phdr_align(6, Dataoff, Datavaddr, Datasz, Dmemsz, Palign),
    Ch0 = [Phd, Pht, Ehdr],
    {values, Toff1, Ch1} = xal_emit_texts_patched(Iobjs, ToffsMap, 176, Pmap, IsA64, ObjVlists, Ch0),
    Ipad = al_wrap((InitOff - Toff1)),
    Ch2 = case (Ipad > 0) of
        true ->
            [case al_truthy(IsA64) of
    true -> xal_a64_nops(Ipad);
    false -> xal_nops(Ipad)
end | Ch1];
        false -> Ch1
    end,
    Ch3 = case al_truthy(IsA64) of
        true -> [bytes_u32(2835382271) | [bytes_u32(3506455551) | [bytes_u32(2432697341) | [bytes_u32(2847898621) | Ch2]]]];
        false -> [xal_bytes_of([85, 72, 137, 229, 106, 0, 106, 0]) | Ch2]
    end,
    {values, Toff2a, Ch4a, ErrI} = case al_truthy(IsA64) of
        true -> xal_emit_init_calls_a64(InitSyms, al_wrap((InitOff + 16)), SymVa, InitVmap, VeneerThresh, Ch3);
        false -> xal_emit_init_calls(InitSyms, al_wrap((InitOff + 8)), SymVa, Ch3)
    end,
    case al_truthy(ErrI) of
        true -> {values, nil, ErrI};
        false ->
            {values, Toff2, Ch4} = case (al_truthy(IsA64) andalso al_truthy(InitVlist)) of
                true -> xal_emit_a64_veneers(InitVlist, Toff2a, Ch4a);
                false -> {values, Toff2a, Ch4a}
            end,
            Ppad = al_wrap((Dataoff - Toff2)),
            Ch5 = case (Ppad > 0) of
                true -> [xal_zeros(Ppad) | Ch4];
                false -> Ch4
            end,
            {values, Dl1, Ch6} = xal_emit_cdatas_patched(RtIobjs, 0, Pmap, Ch5),
            Gp0 = xal_align_pad(Dl1, 8),
            Ch6a = case (Gp0 > 0) of
                true -> [xal_zeros(Gp0) | Ch6];
                false -> Ch6
            end,
            {values, Dl2, Ch7} = xal_emit_gmdatas(Iobjs, 4, 8, al_wrap((Dl1 + Gp0)), Ch6a),
            Mp0 = xal_align_pad(Dl2, 8),
            Ch7a = case (Mp0 > 0) of
                true -> [xal_zeros(Mp0) | Ch7];
                false -> Ch7
            end,
            {values, Dl3, Ch8} = xal_emit_gmdatas(Iobjs, 5, 9, al_wrap((Dl2 + Mp0)), Ch7a),
            Np0 = xal_align_pad(Dl3, 8),
            Ch8a = case (Np0 > 0) of
                true -> [xal_zeros(Np0) | Ch8];
                false -> Ch8
            end,
            {values, Dl4, Ch9} = xal_emit_cdatas_patched(NonrtIobjs, al_wrap((Dl3 + Np0)), Pmap, Ch8a),
            Ep0 = xal_align_pad(Dl4, 8),
            Ch9a = case (Ep0 > 0) of
                true -> [xal_zeros(Ep0) | Ch9];
                false -> Ch9
            end,
            Ch10 = [ExpBytes | Ch9a],
            Dl5 = al_wrap((Dl4 + al_wrap((Ep0 + al_len(ExpBytes))))),
            Pp1 = xal_align_pad(Dl5, 8),
            Ch10a = case (Pp1 > 0) of
                true -> [xal_zeros(Pp1) | Ch10];
                false -> Ch10
            end,
            Ch11 = case al_truthy(NeedProf) of
                true -> [bytes_u64(0) | Ch10a];
                false -> Ch10a
            end,
            ElfBytes = bytes_concat(lists:reverse(Ch11)),
            NRel32 = al_wrap((xal_count_rels_loop(Objs, 11, 0) + xal_list_len(InitSyms))),
            NRel64 = al_wrap((xal_count_rels_loop(Objs, 12, 0) + al_wrap((NExps * 2)))),
            case (not (al_len(ElfBytes) =:= al_wrap((Dataoff + Datasz)))) of
                true -> {values, nil, "Internal ELF64 size mismatch"};
                false -> case al_truthy(xal_publish_elf_with_stage(ElfBytes, OutElf, StageInfo)) of
                    true -> {values, al_vec([
    OutElf,
    al_len(ElfBytes),
    al_wrap((Codeend - 176)),
    Datasz,
    BssSize,
    al_len(SymVa),
    NExps,
    NRel32,
    NRel64
]), nil};
                    false -> {values, nil, ("Failed to write ELF64 atomically to " ++ OutElf)}
                end
            end
    end.

%% Send one initial job to each spawned actor worker and return remaining queued jobs plus active count.
% !caps: !actors
% -spec xal_dispatch_init(list(pid()), list(A), integer()) -> any().
xal_dispatch_init(Pids, Jobs, Pending) ->
    case ((Pids =:= nil orelse Pids =:= []) orelse (Jobs =:= nil orelse Jobs =:= [])) of
        true -> {values, Jobs, Pending};
        false ->
            (al_car(Pids) ! al_car(Jobs)),
            xal_dispatch_init(al_cdr(Pids), al_cdr(Jobs), al_wrap((Pending + 1)))
    end.

%% 8a. Parallel Source Content Hashing (keeps 3.5MB+ source strings OFF main thread GC heap!)
%% Read a source file under xa-try, returning nil on I/O error.
% !caps: (!fs-ro !try)
% -spec xal_read_input(string()) -> any().
xal_read_input(Path) ->
    Result = al_try(fun() -> read_file(Path) end),
    case (al_at(Result, 0) =:= ok) of
        true -> al_at(Result, 1);
        false -> nil
    end.

%% Stat and read a non-directory file without !try for worker actor contexts.
% !caps: !fs-ro
% -spec xal_read_input_notry(string()) -> any().
xal_read_input_notry(Path) ->
    St = sys_stat(Path),
    case ((St =:= nil orelse St =:= []) orelse al_truthy(al_nth(3, St))) of
        true -> nil;
        false -> read_file(Path)
    end.

%% Stat, read, and SHA-256 hash a worker's assigned batch of source files off the main heap.
% !caps: (!fs-ro !try)
% -spec xal_hash_batch_loop(list(xal_intstrpair()), xal_veclist()) -> list().
xal_hash_batch_loop(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> al_vec([ok, lists:reverse(Acc)]);
        false ->
            It = al_car(Items),
            Idx = al_car(It),
            P = al_cdr(It),
            St = sys_stat(P),
            case (St =:= nil orelse St =:= []) of
                true -> al_vec([err, ("Source file not found: " ++ P)]);
                false ->
                    Sz = al_car(St),
                    Mt = al_car(al_cdr(St)),
                    Src = xal_read_input(P),
                    case (Src =:= nil orelse Src =:= []) of
                        true -> al_vec([err, ("Cannot read source file: " ++ P)]);
                        false -> xal_hash_batch_loop(al_cdr(Items), [al_vec([Idx, P, Sz, Mt, xal_hash16(Src)]) | Acc])
                    end
            end
    end.

%% Actor worker entrypoint that hashes a batch of source files and replies to the coordinator.
% !caps: (!fs-ro !actors !try)
% -spec xal_hash_worker_fn(pid(), list(xal_intstrpair())) -> any().
xal_hash_worker_fn(Parent, Batch) ->
    (Parent ! xal_hash_batch_loop(Batch, nil)).

%% Prepend an item into bucket bi of a round-robin worker batch vector.
% -spec xal_bucket_add(list(list(A)), integer(), A) -> list(list(A)).
xal_bucket_add(Bvec, Bi, Item) ->
    al_put(Bvec, Bi, [Item | al_at(Bvec, Bi)]).

%% Partition manifest paths round-robin across nw worker buckets for parallel content hashing.
% -spec xal_split_batches_loop(xal_strlist(), integer(), integer(), list(list(xal_intstrpair()))) -> list(list(xal_intstrpair())).
xal_split_batches_loop(Paths, Idx, Nw, Bvec) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> Bvec;
        false ->
            Bi = al_mod(Idx, Nw),
            xal_split_batches_loop(
                al_cdr(Paths),
                al_wrap((Idx + 1)),
                Nw,
                xal_bucket_add(Bvec, Bi, [Idx | al_car(Paths)])
            )
    end.

%% Allocate a vector of n nil slots to hold worker job buckets.
% -spec xal_make_nil_vec_loop(integer(), list(list(xal_intstrpair()))) -> list(list(xal_intstrpair())).
xal_make_nil_vec_loop(N, Acc) ->
    case (N =< 0) of
        true -> al_apply(vec, Acc);
        false -> xal_make_nil_vec_loop(al_wrap((N - 1)), [nil | Acc])
    end.

%% Spawn one content-hashing actor per populated bucket.
% !caps: (!fs-ro !actors !try)
% -spec xal_spawn_hash_batches(list(list(xal_intstrpair())), integer(), integer(), pid()) -> any().
xal_spawn_hash_batches(Bvec, I, Nw, Parent) ->
    case (I >= Nw) of
        true -> nil;
        false ->
            spawn(fun() -> xal_hash_worker_fn(Parent, lists:reverse(al_at(Bvec, I))) end),
            xal_spawn_hash_batches(Bvec, al_wrap((I + 1)), Nw, Parent)
    end.

%% Merge a worker's returned (idx, path, size, mtime, hash16) records into the index map.
% -spec xal_insert_hash_batch(xal_veclist(), xal_idxvecmap()) -> xal_idxvecmap().
xal_insert_hash_batch(Ents, Hmap) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> Hmap;
        false ->
            E = al_car(Ents),
            xal_insert_hash_batch(al_cdr(Ents), al_put(Hmap, al_at(E, 0), E))
    end.

%% Collect results from all spawned hashing workers, preserving the first I/O error if any.
% !caps: !actors
% -spec xal_recv_hash_batches(integer(), xal_idxvecmap(), any()) -> any().
xal_recv_hash_batches(Rem, Hmap, FirstErr) ->
    case (Rem =< 0) of
        true -> {values, Hmap, FirstErr};
        false ->
            Res = receive
                {al_vec, [err, Msg]} -> [nil | Msg];
                {al_vec, [ok, Items]} -> [true | Items]
            end,
            case al_truthy(al_car(Res)) of
                true -> xal_recv_hash_batches(al_wrap((Rem - 1)), xal_insert_hash_batch(al_cdr(Res), Hmap), FirstErr);
                false ->
                    xal_recv_hash_batches(
                        al_wrap((Rem - 1)),
                        Hmap,
                        case al_truthy(FirstErr) of
                            true -> FirstErr;
                            false -> al_cdr(Res)
                        end
                    )
            end
    end.

%% Reconstruct the manifest-ordered fstats list from the index-keyed hash result map.
% -spec xal_collect_ordered_fstats(xal_idxvecmap(), integer(), integer(), xal_veclist()) -> xal_veclist().
xal_collect_ordered_fstats(Hmap, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xal_collect_ordered_fstats(Hmap, al_wrap((I + 1)), N, [maps:get(I, Hmap, nil) | Acc])
    end.

%% Stat, read, and SHA-256 hash manifest source files sequentially, retaining in-memory sources up to 4 MiB total.
% !caps: (!fs-ro !try)
% -spec xal_hash_seq_fstats_srcs(xal_strlist(), integer(), xal_veclist(), any(), integer()) -> any().
xal_hash_seq_fstats_srcs(Paths, Idx, Acc, SrcMap, TotSz) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> {values, lists:reverse(Acc), SrcMap, nil};
        false ->
            P = al_car(Paths),
            St = sys_stat(P),
            case (St =:= nil orelse St =:= []) of
                true -> {values, nil, nil, ("Source file not found: " ++ P)};
                false ->
                    Sz = al_car(St),
                    Mt = al_car(al_cdr(St)),
                    Src = xal_read_input(P),
                    case (Src =:= nil orelse Src =:= []) of
                        true -> {values, nil, nil, ("Cannot read source file: " ++ P)};
                        false ->
                            Ntot = al_wrap((TotSz + Sz)),
                            Nsmap = case ((not (SrcMap =:= nil orelse SrcMap =:= [])) andalso (Ntot =< 4194304)) of
                                true -> al_put(SrcMap, Idx, Src);
                                false -> nil
                            end,
                            xal_hash_seq_fstats_srcs(
                                al_cdr(Paths),
                                al_wrap((Idx + 1)),
                                [al_vec([Idx, P, Sz, Mt, xal_hash16(Src)]) | Acc],
                                Nsmap,
                                Ntot
                            )
                    end
            end
    end.

%% Stat, read, and SHA-256 hash manifest source files sequentially when workers <= 1 or < 16 files.
% !caps: (!fs-ro !try)
% -spec xal_hash_seq_fstats(xal_strlist(), integer(), xal_veclist()) -> any().
xal_hash_seq_fstats(Paths, Idx, Acc) ->
    {values, Fstats, _Sm, Err} = xal_hash_seq_fstats_srcs(Paths, Idx, Acc, nil, 0),
    {values, Fstats, Err}.

%% Content-hash all manifest source files (retaining an in-memory src-map for <= 4 MiB sequential manifests).
% !caps: (!fs-ro !actors !try)
% -spec xal_hash_all_sources_with_srcs(xal_strlist(), integer()) -> any().
xal_hash_all_sources_with_srcs(Paths, Workers) ->
    N = xal_list_len(Paths),
    case ((Workers =< 1) orelse (N < 16)) of
        true -> xal_hash_seq_fstats_srcs(Paths, 0, nil, #{}, 0);
        false ->
            Nw = xal_min2(Workers, N),
            Bvec = xal_split_batches_loop(Paths, 0, Nw, xal_make_nil_vec_loop(Nw, nil)),
            xal_spawn_hash_batches(Bvec, 0, Nw, self()),
            {values, Hmap, Err} = xal_recv_hash_batches(Nw, #{}, nil),
            case al_truthy(Err) of
                true -> {values, nil, nil, Err};
                false -> {values, xal_collect_ordered_fstats(Hmap, 0, N, nil), nil, nil}
            end
    end.

%% Content-hash all manifest source files (in parallel via actors for >= 16 files) to drive plan and sig caching.
% !caps: (!fs-ro !actors !try)
xal_hash_all_sources(Paths, Workers) ->
    {values, Fstats, _Sm, Err} = xal_hash_all_sources_with_srcs(Paths, Workers),
    {values, Fstats, Err}.

%% 8a2. Parallel Signature Scanning (workers read their own file path, zero main-heap src garbage!)
%% Re-read a source file under xa-try and verify its SHA-256 still matches the pre-hashed expected digest (TOCTOU guard).
% !caps: (!fs-ro !try)
% -spec xal_read_matching_source(string(), string()) -> any().
xal_read_matching_source(Path, Expected) ->
    Source = xal_read_input(Path),
    case (al_truthy(Source) andalso (xal_hash16(Source) =:= Expected)) of
        true -> Source;
        false -> nil
    end.

%% Re-read a source file without !try and verify its SHA-256 matches the expected digest (TOCTOU guard).
% !caps: !fs-ro
% -spec xal_read_matching_source_notry(string(), string()) -> any().
xal_read_matching_source_notry(Path, Expected) ->
    Source = xal_read_input_notry(Path),
    case (al_truthy(Source) andalso (xal_hash16(Source) =:= Expected)) of
        true -> Source;
        false -> nil
    end.

%% Verify a job's source file has not changed (or reuse pre-verified src-map entry) and run the signature scanner.
% !caps: (!fs-ro !try)
xal_scan_matching_source_with(Job, SrcMap) ->
    Cached = case al_truthy(SrcMap) of
        true -> maps:get(al_at(Job, 0), SrcMap, nil);
        false -> nil
    end,
    Source = case al_truthy(Cached) of
        true -> Cached;
        false -> xal_read_matching_source(al_at(Job, 1), al_at(Job, 4))
    end,
    case (Source =:= nil orelse Source =:= []) of
        true -> nil;
        false -> xal_scan_summary(Source, al_at(Job, 2), al_at(Job, 3), al_at(Job, 4))
    end.

%% Verify a job's source file has not changed and run the signature scanner to build its XSG8 summary.
% !caps: (!fs-ro !try)
% -spec xal_scan_matching_source(list()) -> any().
xal_scan_matching_source(Job) ->
    xal_scan_matching_source_with(Job, nil).

%% Actor worker loop receiving signature-scan jobs and replying with scanned summaries until nil shutdown.
% !caps: (!fs-ro !actors !try)
% -spec xal_scan_worker_loop(pid()) -> any().
xal_scan_worker_loop(Parent) ->
    Cont = receive
        nil -> nil;
        Job -> (Parent ! al_vec([ok, self(), al_at(Job, 0), xal_scan_matching_source(Job)])),
        true
    end,
    case al_truthy(Cont) of
        true -> xal_scan_worker_loop(Parent);
        false -> nil
    end.

%% Coordinator loop feeding signature-scan misses to workers and collecting indexed scan results.
% !caps: !actors
% -spec xal_scan_pool_loop(xal_veclist(), integer(), #{integer() => any()}) -> #{integer() => any()}.
xal_scan_pool_loop(RemJobs, Pending, ResMap) ->
    case (Pending =< 0) of
        true -> ResMap;
        false ->
            Msg = receive
                {al_vec, [ok, Wpid, Idx, Sum]} -> al_vec([Wpid, Idx, Sum])
            end,
            Wpid_1 = al_at(Msg, 0),
            Idx_1 = al_at(Msg, 1),
            Sum_1 = al_at(Msg, 2),
            Nmap = al_put(ResMap, Idx_1, Sum_1),
            case (RemJobs =:= nil orelse RemJobs =:= []) of
                true ->
                    (Wpid_1 ! nil),
                    xal_scan_pool_loop(nil, al_wrap((Pending - 1)), Nmap);
                false ->
                    (Wpid_1 ! al_car(RemJobs)),
                    xal_scan_pool_loop(al_cdr(RemJobs), Pending, Nmap)
            end
    end.

%% Scan signature-cache misses sequentially, reusing in-memory src-map entries when available.
% !caps: (!fs-ro !try)
% -spec xal_run_scan_seq_with(xal_veclist(), any(), #{integer() => any()}) -> #{integer() => any()}.
xal_run_scan_seq_with(Misses, SrcMap, Acc) ->
    case (Misses =:= nil orelse Misses =:= []) of
        true -> Acc;
        false ->
            Job = al_car(Misses),
            Sum = xal_scan_matching_source_with(Job, SrcMap),
            xal_run_scan_seq_with(al_cdr(Misses), SrcMap, al_put(Acc, al_at(Job, 0), Sum))
    end.

%% Scan signature-cache misses sequentially when workers <= 1 or only one miss exists.
% !caps: (!fs-ro !try)
xal_run_scan_seq(Misses, Acc) ->
    xal_run_scan_seq_with(Misses, nil, Acc).

%% Spawn n actor workers for parallel Lisp signature scanning.
% !caps: (!fs-ro !actors !try)
% -spec xal_spawn_scan_workers(pid(), integer(), list(pid())) -> list(pid()).
xal_spawn_scan_workers(Parent, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            xal_spawn_scan_workers(
                Parent,
                al_wrap((N - 1)),
                [spawn(fun() -> xal_scan_worker_loop(Parent) end) | Acc]
            )
    end.

%% Scan all signature-cache misses sequentially (when src-map is available or small) or via an LPT-sorted actor pool.
% !caps: (!fs-ro !actors !try)
% -spec xal_run_scan_misses_with(xal_veclist(), integer(), any()) -> #{integer() => any()}.
xal_run_scan_misses_with(Misses, Workers, SrcMap) ->
    case (Misses =:= nil orelse Misses =:= []) of
        true -> #{};
        false -> case ((not (SrcMap =:= nil orelse SrcMap =:= [])) orelse
            (Workers =< 1) orelse
            al_null(al_cdr(Misses))) of
            true -> xal_run_scan_seq_with(Misses, SrcMap, #{});
            false -> Sorted = xal_sort_vdesc(Misses, 2),
            Nw = xal_min2(Workers, xal_list_len(Sorted)),
            Pids = xal_spawn_scan_workers(self(), Nw, nil),
            {values, Rem, Pend} = xal_dispatch_init(Pids, Sorted, 0),
            xal_scan_pool_loop(Rem, Pend, #{})
        end
    end.

%% Scan all signature-cache misses either sequentially or via an LPT-sorted actor pool.
% !caps: (!fs-ro !actors !try)
xal_run_scan_misses(Misses, Workers) ->
    xal_run_scan_misses_with(Misses, Workers, nil).

%% 8b. Parallel XAO Compilation (sys-exec -> parse XAO1 -> encode XAO7 -> atomic write)
%% Return the last maxn bytes of compiler stdout/stderr for concise error diagnostics.
% -spec xal_tail_str(string(), integer()) -> string().
xal_tail_str(S, Maxn) ->
    N = al_len(S),
    case (N =< Maxn) of
        true -> S;
        false -> al_sub(S, al_wrap((N - Maxn)), N)
    end.

%% Map a legacy XAO1 compiler entrypoint name to its direct binary XAO7 counterpart.
% -spec xal_xao6_entry_name(string()) -> any().
xal_xao6_entry_name(Fn) ->
    case (Fn =:= "xa-compile-xao") of
        true -> "xa-compile-xao7";
        false -> case (Fn =:= "xa-compile-xao-a64") of
            true -> "xa-compile-xao7-a64";
            false -> case (Fn =:= "xa-compile-xao-air-x64") of
                true -> "xa-compile-xao7-air-x64";
                false -> case (Fn =:= "xa-compile-stdlib-xao") of
                    true -> "xa-compile-stdlib-xao7";
                    false -> case (Fn =:= "xa-compile-stdlib-xao-a64") of
                        true -> "xa-compile-stdlib-xao7-a64";
                        false -> case (Fn =:= "xa-compile-stdlib-xao-air-x64") of
                            true -> "xa-compile-stdlib-xao7-air-x64";
                            false -> case (Fn =:= "xa-compile-rt-xao") of
                                true -> "xa-compile-rt-xao7";
                                false -> case (Fn =:= "xa-compile-rt-xao-a64") of
                                    true -> "xa-compile-rt-xao7-a64";
                                    false -> case (Fn =:= "xa-compile-rt-xao-air-x64") of
                                        true -> "xa-compile-rt-xao7-air-x64";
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

%% Rewrite a compiler argv list to try the direct binary XAO7 entrypoint when available.
% -spec xal_xao6_cmd(xal_strlist()) -> xal_strlist().
xal_xao6_cmd(Cmd) ->
    case ((is_list(Cmd) andalso Cmd =/= []) andalso
        al_pairp(al_cdr(Cmd)) andalso
        al_pairp(al_cdr(al_cdr(Cmd))) andalso
        (al_car(al_cdr(Cmd)) =:= "--call")) of
        true ->
            X6 = xal_xao6_entry_name(al_nth(2, Cmd)),
            case al_truthy(X6) of
                true -> [al_car(Cmd) | ["--call" | [X6 | al_cdr(al_cdr(al_cdr(Cmd)))]]];
                false -> nil
            end;
        false -> nil
    end.

%% Detect an 'Unknown exported/--call function' error indicating an older compiler lacking direct XAO7 entrypoints.
% -spec xal_xao6_missing_err_p(string(), string()) -> boolean().
xal_xao6_missing_err_p(OutS, ErrS) ->
    ((string_find(ErrS, "Unknown exported function", 0) >= 0) orelse
        (string_find(OutS, "Unknown exported function", 0) >= 0) orelse
        (string_find(ErrS, "Unknown --call function", 0) >= 0) orelse
        (string_find(OutS, "Unknown --call function", 0) >= 0)).

%% Execute the compiler to emit an object file, preferring direct XAO7 with automatic fallback to XAO1.
% !caps: (!io !fs !exec)
% -spec xal_compile_one_xao_exec(xal_strlist(), string()) -> any().
xal_compile_one_xao_exec(Cmd, TmpXao1) ->
    X6Cmd = xal_xao6_cmd(Cmd),
    case (X6Cmd =:= nil orelse X6Cmd =:= []) of
        true -> sys_exec((Cmd ++ ["--raw", "--out", TmpXao1]), "");
        false ->
            R6 = sys_exec((X6Cmd ++ ["--raw", "--out", TmpXao1]), ""),
            Rc6 = al_car(R6),
            case (Rc6 =:= 0) of
                true -> R6;
                false -> case al_truthy(xal_xao6_missing_err_p(al_car(al_cdr(R6)), al_nth(2, R6))) of
                    true -> sys_unlink(TmpXao1),
                    sys_exec((Cmd ++ ["--raw", "--out", TmpXao1]), "");
                    false -> R6
                end
            end
    end.

%% Invoke the compiler into a temp file, convert XAO1 to XAO7 if needed, and atomically write an HMAC-signed .xao2.
% !caps: (!io !fs !exec)
% -spec xal_compile_one_xao_nt(xal_strlist(), string(), string(), string(), string(), string(), string()) -> any().
xal_compile_one_xao_nt(Cmd, OutXao2, Label, CacheDir, Tag, Key, Ts) ->
    TmpXao1 = xal_path_join(CacheDir, (".tmp_x1_" ++ Tag ++ "_" ++ Ts ++ ".xao")),
    Res = xal_compile_one_xao_exec(Cmd, TmpXao1),
    Rc = al_car(Res),
    OutS = al_car(al_cdr(Res)),
    ErrS = al_nth(2, Res),
    case (not (Rc =:= 0)) of
        true ->
            sys_unlink(TmpXao1),
            bytes_concat(
                [
                    "Compiler failed for ",
                    Label,
                    " (rc=",
                    al_str(Rc),
                    "):\nstdout: ",
                    xal_tail_str(OutS, 800),
                    "\nstderr: ",
                    xal_tail_str(ErrS, 800)
                ]
            );
        false ->
            St = sys_stat(TmpXao1),
            case ((St =:= nil orelse St =:= []) orelse (al_car(St) =< 0)) of
                true ->
                    sys_unlink(TmpXao1),
                    ("Compiler produced empty .xao for " ++ Label);
                false ->
                    Raw = read_file(TmpXao1),
                    case ((al_len(Raw) >= 92) andalso al_truthy(string_eq_at(Raw, 0, "XAO7"))) of
                        true ->
                            case (al_truthy(sys_rename(TmpXao1, OutXao2)) andalso
                                al_truthy(xal_atomic_write_ts(
                                    hmac_sha256(Key, xal_mac_msg(OutXao2, Raw)),
                                    xal_mac_path(OutXao2),
                                    384,
                                    (Tag ++ "m"),
                                    Ts
                                ))) of
                                true -> nil;
                                false ->
                                    sys_unlink(TmpXao1),
                                    ("Failed writing XAO2 for " ++ Label)
                            end;
                        false ->
                            sys_unlink(TmpXao1),
                            {values, Obj, Perr} = xal_parse_xao1(Raw),
                            case al_truthy(Perr) of
                                true -> ("Failed parsing XAO1 for " ++ Label ++ ": " ++ Perr);
                                false ->
                                    X2 = xal_encode_xao2(Obj),
                                    case al_truthy(xal_atomic_write_auth_ts(Key, X2, OutXao2, 420, Tag, Ts)) of
                                        true -> nil;
                                        false -> ("Failed writing XAO2 for " ++ Label)
                                    end
                            end
                    end
            end
    end.

%% Compile one XAO object with a fresh nanosecond timestamp tag.
% !caps: (!io !fs !exec)
% -spec xal_compile_one_xao(xal_strlist(), string(), string(), string(), string(), string()) -> any().
xal_compile_one_xao(Cmd, OutXao2, Label, CacheDir, Tag, Key) ->
    xal_compile_one_xao_nt(Cmd, OutXao2, Label, CacheDir, Tag, Key, al_str(sys_time_ns())).

%% Compile job vec (7 slots): #(kind arg1 arg2 arg3 arg4 out-xao2 sort-size)
%% Execute an 'iface' job: TOCTOU-verify source, run xa-xao-iface (or, when slot 3 carries phase-2 sibling
%% `(xif-meta ...)` items, xa-xao-iface-with), and atomically write an HMAC-signed .xif file.
% !caps: (!io !fs !exec)
% -spec xal_exec_iface_job_nt(list(), string()) -> any().
xal_exec_iface_job_nt(Job, Ts) ->
    Comp = al_at(Job, 1),
    SrcPath = al_at(Job, 2),
    Items = al_at(Job, 3),
    Meta = al_at(Job, 4),
    Out = al_at(Job, 5),
    Cdir = al_at(Meta, 0),
    Idx = al_at(Meta, 1),
    OrigPath = al_vec_get_or(Meta, 3, SrcPath),
    Source = xal_read_matching_source_notry(SrcPath, al_at(Meta, 2)),
    Suffix = ("i" ++ al_str(Idx) ++ "_" ++ Ts ++ ".aln"),
    SrcTmp = xal_path_join(Cdir, (".tmp_isrc_" ++ Suffix)),
    ItmTmp = xal_path_join(Cdir, (".tmp_iitm_" ++ Suffix)),
    OutTmp = xal_path_join(Cdir, (".tmp_xif_" ++ Suffix)),
    case (Source =:= nil orelse Source =:= []) of
        true -> ("Source changed during XAO build: " ++ OrigPath);
        false ->
            bytes_write_file(Source, SrcTmp, 420),
            case al_truthy(Items) of
                true -> bytes_write_file(Items, ItmTmp, 420);
                false -> nil
            end,
            Argv = case al_truthy(Items) of
                true ->
                    [
                        Comp,
                        "--call",
                        "xa-xao-iface-with",
                        "--aln-file-arg",
                        SrcTmp,
                        "--aln-file-arg",
                        ItmTmp,
                        "--raw",
                        "--out",
                        OutTmp
                    ];
                false -> [Comp, "--call", "xa-xao-iface", "--aln-file-arg", SrcTmp, "--raw", "--out", OutTmp]
            end,
            Res = sys_exec(Argv, ""),
            Rc = al_car(Res),
            sys_unlink(SrcTmp),
            case al_truthy(Items) of
                true -> sys_unlink(ItmTmp);
                false -> nil
            end,
            case (not (Rc =:= 0)) of
                true ->
                    sys_unlink(OutTmp),
                    bytes_concat(
                        [
                            "Compiler failed for ",
                            OrigPath,
                            " (interface, rc=",
                            al_str(Rc),
                            "):\nstdout: ",
                            xal_tail_str(al_car(al_cdr(Res)), 800),
                            "\nstderr: ",
                            xal_tail_str(al_nth(2, Res), 800)
                        ]
                    );
                false ->
                    St = sys_stat(OutTmp),
                    case ((St =:= nil orelse St =:= []) orelse (al_car(St) =< 0)) of
                        true ->
                            sys_unlink(OutTmp),
                            ("Compiler produced empty interface for " ++ OrigPath);
                        false ->
                            Txt = read_file(OutTmp),
                            sys_unlink(OutTmp),
                            case al_truthy(xal_atomic_write_auth_ts(al_at(Job, 7), Txt, Out, 420, ("xif" ++ al_str(Idx)), Ts)) of
                                true -> nil;
                                false -> ("Failed writing interface for " ++ OrigPath)
                            end
                    end
            end
    end.

%% Execute an 'mexp' job: verify source and HMAC-authenticated macro prelude, run xa-xao-expand-unit, and cache .xme.
% !caps: (!io !fs !exec)
% -spec xal_exec_mexp_job_nt(list(), string()) -> any().
xal_exec_mexp_job_nt(Job, Ts) ->
    Comp = al_at(Job, 1),
    SrcPath = al_at(Job, 2),
    PrePath = al_at(Job, 3),
    Meta = al_at(Job, 4),
    Out = al_at(Job, 5),
    Secret = al_at(Job, 7),
    Cdir = al_at(Meta, 0),
    Idx = al_at(Meta, 1),
    SrcH16 = al_at(Meta, 2),
    SrcSha = al_at(Meta, 3),
    PreSha = al_at(Meta, 4),
    CompKey = al_at(Meta, 5),
    Source = xal_read_matching_source_notry(SrcPath, SrcH16),
    PreSrc = xal_read_authentic_notry(Secret, PrePath),
    Suffix = ("m" ++ al_str(Idx) ++ "_" ++ Ts ++ ".aln"),
    SrcTmp = xal_path_join(Cdir, (".tmp_msrc_" ++ Suffix)),
    PreTmp = xal_path_join(Cdir, (".tmp_mpre_" ++ Suffix)),
    OutTmp = xal_path_join(Cdir, (".tmp_xme_" ++ Suffix)),
    case ((Source =:= nil orelse Source =:= []) orelse (not (xal_sha256_hex(Source) =:= SrcSha))) of
        true -> ("Source changed during XAO build: " ++ SrcPath);
        false -> case ((PreSrc =:= nil orelse PreSrc =:= []) orelse
            (not (xal_sha256_multi_hex([CompKey, "xmac2", PreSrc]) =:= PreSha))) of
            true -> ("Macro prelude authentication failed: " ++ PrePath);
            false -> bytes_write_file(Source, SrcTmp, 420),
            bytes_write_file(PreSrc, PreTmp, 420),
            Res = sys_exec(
                [
                    Comp,
                    "--call",
                    "xa-xao-expand-unit",
                    "--aln-file-arg",
                    SrcTmp,
                    "--aln-file-arg",
                    PreTmp,
                    "--arg",
                    al_str(Idx),
                    "--format-program",
                    "--out",
                    OutTmp
                ],
                ""
            ),
            Rc = al_car(Res),
            sys_unlink(SrcTmp),
            sys_unlink(PreTmp),
            case (not (Rc =:= 0)) of
                true ->
                    sys_unlink(OutTmp),
                    bytes_concat(
                        [
                            "Compiler failed for ",
                            SrcPath,
                            " (macro expansion, rc=",
                            al_str(Rc),
                            "):\nstdout: ",
                            xal_tail_str(al_car(al_cdr(Res)), 800),
                            "\nstderr: ",
                            xal_tail_str(al_nth(2, Res), 800)
                        ]
                    );
                false ->
                    St = sys_stat(OutTmp),
                    case ((St =:= nil orelse St =:= []) orelse (al_car(St) < 0)) of
                        true ->
                            sys_unlink(OutTmp),
                            ("Compiler produced no macro expansion output for " ++ SrcPath);
                        false ->
                            Txt = case (al_car(St) =:= 0) of
                                true -> "";
                                false -> read_file(OutTmp)
                            end,
                            sys_unlink(OutTmp),
                            case al_truthy(xal_atomic_write_auth_ts(Secret, Txt, Out, 420, ("xme" ++ al_str(Idx)), Ts)) of
                                true -> nil;
                                false -> ("Failed writing macro expansion for " ++ SrcPath)
                            end
                    end
            end
        end
    end.

%% Execute a base (_runtime/_stdlib) or user-unit XAO compilation job with TOCTOU-checked temp inputs.
% !caps: (!io !fs !exec)
% -spec xal_exec_compile_job_xao_nt(list(), string()) -> any().
xal_exec_compile_job_xao_nt(Job, Ts) ->
    Kind = al_at(Job, 0),
    Comp = al_at(Job, 1),
    OutXao2 = al_at(Job, 5),
    case (Kind =:= base) of
        true ->
            CallFn = al_at(Job, 2),
            Label = al_at(Job, 3),
            Cdir = al_at(Job, 4),
            xal_compile_one_xao_nt([Comp, "--call", CallFn], OutXao2, Label, Cdir, Label, al_at(Job, 7), Ts);
        false ->
            SrcPath = al_at(Job, 2),
            ObjId = al_at(Job, 3),
            Meta = al_at(Job, 4),
            Stem = al_at(Meta, 0),
            ExtB = al_at(Meta, 1),
            Cdir_1 = al_at(Meta, 2),
            Idx = al_at(Meta, 3),
            OrigPath = al_vec_get_or(Meta, 5, SrcPath),
            ModeTag = al_vec_get_or(Meta, 6, nil),
            CallFn_1 = case ((ModeTag =:= true) orelse (ModeTag =:= "aarch64-linux")) of
                true -> "xa-compile-xao-a64";
                false -> case (ModeTag =:= "x86_64-linux-air") of
                    true -> "xa-compile-xao-air-x64";
                    false -> "xa-compile-xao"
                end
            end,
            Source = xal_read_matching_source_notry(SrcPath, al_at(Meta, 4)),
            Tag = ("u" ++ al_str(Idx)),
            Suffix = (Tag ++ "_" ++ Ts ++ "_" ++ ObjId ++ Stem ++ ".aln"),
            ExtTmp = xal_path_join(Cdir_1, (".tmp_ext_" ++ Suffix)),
            SrcTmp = xal_path_join(Cdir_1, (".tmp_source_" ++ Suffix)),
            case (Source =:= nil orelse Source =:= []) of
                true -> ("Source changed during XAO build: " ++ OrigPath);
                false ->
                    bytes_write_file(ExtB, ExtTmp, 420),
                    bytes_write_file(Source, SrcTmp, 420),
                    Err = xal_compile_one_xao_nt(
                        [Comp, "--call", CallFn_1, "--aln-file-arg", SrcTmp, "--arg", ObjId, "--aln-file-arg", ExtTmp],
                        OutXao2,
                        (Stem ++ " (" ++ OrigPath ++ ")"),
                        Cdir_1,
                        Tag,
                        al_at(Job, 7),
                        Ts
                    ),
                    sys_unlink(ExtTmp),
                    sys_unlink(SrcTmp),
                    Err
            end
    end.

%% Unlink any leftover temporary data or .mac sidecar files from an aborted atomic cache write.
% !caps: !fs
% -spec xal_cleanup_atomic_tmps(string(), string(), string()) -> any().
xal_cleanup_atomic_tmps(OutPath, Tag, Ts) ->
    Dir = xal_path_dirname(OutPath),
    Base = xal_path_basename(OutPath),
    Mpath = xal_mac_path(OutPath),
    Mdir = xal_path_dirname(Mpath),
    Mbase = xal_path_basename(Mpath),
    sys_unlink(xal_path_join(Dir, (".tmp_" ++ Tag ++ "_" ++ Ts ++ "_" ++ Base))),
    sys_unlink(xal_path_join(Mdir, (".tmp_" ++ Tag ++ "m_" ++ Ts ++ "_" ++ Mbase))),
    nil.

%% Clean up all temporary input/output/atomic files created by a failed or aborted compile/iface/mexp job.
% !caps: !fs
% -spec xal_cleanup_job_tmps(list(), string()) -> any().
xal_cleanup_job_tmps(Job, Ts) ->
    Kind = al_at(Job, 0),
    Out = al_at(Job, 5),
    case (Kind =:= iface) of
        true -> Meta = al_at(Job, 4),
        Cdir = al_at(Meta, 0),
        Idx = al_at(Meta, 1),
        Suffix = ("i" ++ al_str(Idx) ++ "_" ++ Ts ++ ".aln"),
        sys_unlink(xal_path_join(Cdir, (".tmp_isrc_" ++ Suffix))),
        sys_unlink(xal_path_join(Cdir, (".tmp_iitm_" ++ Suffix))),
        sys_unlink(xal_path_join(Cdir, (".tmp_xif_" ++ Suffix))),
        xal_cleanup_atomic_tmps(Out, ("xif" ++ al_str(Idx)), Ts);
        false -> case (Kind =:= mexp) of
            true -> Meta_1 = al_at(Job, 4),
            Cdir_1 = al_at(Meta_1, 0),
            Idx_1 = al_at(Meta_1, 1),
            Suffix_1 = ("m" ++ al_str(Idx_1) ++ "_" ++ Ts ++ ".aln"),
            sys_unlink(xal_path_join(Cdir_1, (".tmp_msrc_" ++ Suffix_1))),
            sys_unlink(xal_path_join(Cdir_1, (".tmp_mpre_" ++ Suffix_1))),
            sys_unlink(xal_path_join(Cdir_1, (".tmp_xme_" ++ Suffix_1))),
            xal_cleanup_atomic_tmps(Out, ("xme" ++ al_str(Idx_1)), Ts);
            false -> case (Kind =:= base) of
                true -> Label = al_at(Job, 3),
                Cdir_2 = al_at(Job, 4),
                sys_unlink(xal_path_join(Cdir_2, (".tmp_x1_" ++ Label ++ "_" ++ Ts ++ ".xao"))),
                xal_cleanup_atomic_tmps(Out, Label, Ts);
                false -> ObjId = al_at(Job, 3),
                Meta_2 = al_at(Job, 4),
                Stem = al_at(Meta_2, 0),
                Cdir_3 = al_at(Meta_2, 2),
                Idx_2 = al_at(Meta_2, 3),
                Tag = ("u" ++ al_str(Idx_2)),
                Suffix_2 = (Tag ++ "_" ++ Ts ++ "_" ++ ObjId ++ Stem ++ ".aln"),
                sys_unlink(xal_path_join(Cdir_3, (".tmp_ext_" ++ Suffix_2))),
                sys_unlink(xal_path_join(Cdir_3, (".tmp_source_" ++ Suffix_2))),
                sys_unlink(xal_path_join(Cdir_3, (".tmp_x1_" ++ Tag ++ "_" ++ Ts ++ ".xao"))),
                xal_cleanup_atomic_tmps(Out, Tag, Ts)
            end
        end
    end.

%% Dispatch a tagged compile job ('iface, 'mexp, 'base, or 'user) without !try.
% !caps: (!io !fs !exec)
% -spec xal_exec_compile_job_nt(list(), string()) -> any().
xal_exec_compile_job_nt(Job, Ts) ->
    case (al_at(Job, 0) =:= iface) of
        true -> xal_exec_iface_job_nt(Job, Ts);
        false -> case (al_at(Job, 0) =:= mexp) of
            true -> xal_exec_mexp_job_nt(Job, Ts);
            false -> xal_exec_compile_job_xao_nt(Job, Ts)
        end
    end.

%% Run a compile job under xa-try, cleaning up all temporary files if an exception occurs.
% !caps: (!io !fs !exec !try)
% -spec xal_exec_compile_job(list()) -> any().
xal_exec_compile_job(Job) ->
    Ts = al_str(sys_time_ns()),
    Tr = al_try(fun() -> xal_exec_compile_job_nt(Job, Ts) end),
    case (al_at(Tr, 0) =:= ok) of
        true -> al_at(Tr, 1);
        false ->
            xal_cleanup_job_tmps(Job, Ts),
            al_at(Tr, 1)
    end.

%% Actor worker loop executing compile/iface/mexp jobs under xa-try and reporting ok/err until nil shutdown.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_comp_worker_loop(pid()) -> any().
xal_comp_worker_loop(Parent) ->
    Cont = receive
        nil -> nil;
        Job -> Ts = al_str(sys_time_ns()),
        Tr = al_try(fun() -> xal_exec_compile_job_nt(Job, Ts) end),
        Err = case (al_at(Tr, 0) =:= ok) of
            true -> al_at(Tr, 1);
            false ->
                xal_cleanup_job_tmps(Job, Ts),
                al_at(Tr, 1)
        end,
        case al_truthy(Err) of
            true -> (Parent ! al_vec([err, self(), Err]));
            false -> (Parent ! al_vec([ok, self(), nil]))
        end,
        true
    end,
    case al_truthy(Cont) of
        true -> xal_comp_worker_loop(Parent);
        false -> nil
    end.

%% Coordinator loop feeding compile jobs to workers and stopping dispatch on the first error while draining in-flight jobs.
% !caps: !actors
% -spec xal_comp_pool_loop(xal_veclist(), integer(), any()) -> any().
xal_comp_pool_loop(RemJobs, Pending, FirstErr) ->
    case (Pending =< 0) of
        true -> FirstErr;
        false ->
            Msg = receive
                {al_vec, [err, Wpid, Err]} -> [Wpid | Err];
                {al_vec, [ok, Wpid_1, _Ok]} -> [Wpid_1]
            end,
            Wpid_2 = al_car(Msg),
            Nerr = case (al_truthy(al_cdr(Msg)) andalso (FirstErr =:= nil orelse FirstErr =:= [])) of
                true -> al_cdr(Msg);
                false -> FirstErr
            end,
            case ((RemJobs =:= nil orelse RemJobs =:= []) orelse al_truthy(Nerr)) of
                true ->
                    (Wpid_2 ! nil),
                    xal_comp_pool_loop(RemJobs, al_wrap((Pending - 1)), Nerr);
                false ->
                    (Wpid_2 ! al_car(RemJobs)),
                    xal_comp_pool_loop(al_cdr(RemJobs), Pending, Nerr)
            end
    end.

%% Execute compile jobs sequentially, stopping on the first error.
% !caps: (!io !fs !exec !try)
% -spec xal_run_compile_seq(xal_veclist()) -> any().
xal_run_compile_seq(Jobs) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> nil;
        false ->
            Err = xal_exec_compile_job(al_car(Jobs)),
            case al_truthy(Err) of
                true -> Err;
                false -> xal_run_compile_seq(al_cdr(Jobs))
            end
    end.

%% Spawn n actor workers for parallel XAO/interface/macro-expansion compilation.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_spawn_comp_workers(pid(), integer(), list(pid())) -> list(pid()).
xal_spawn_comp_workers(Parent, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            xal_spawn_comp_workers(
                Parent,
                al_wrap((N - 1)),
                [spawn(fun() -> xal_comp_worker_loop(Parent) end) | Acc]
            )
    end.

%% Run compile jobs sequentially or across an LPT-sorted multicore actor pool.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_run_compile_jobs(xal_veclist(), integer()) -> any().
xal_run_compile_jobs(Jobs, Workers) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> nil;
        false -> case ((Workers =< 1) orelse al_null(al_cdr(Jobs))) of
            true -> xal_run_compile_seq(Jobs);
            false -> Sorted = xal_sort_vdesc(Jobs, 6),
            Nw = xal_min2(Workers, xal_list_len(Sorted)),
            Pids = xal_spawn_comp_workers(self(), Nw, nil),
            {values, Rem, Pend} = xal_dispatch_init(Pids, Sorted, 0),
            xal_comp_pool_loop(Rem, Pend, nil)
        end
    end.

%% 8c. Fast Zero-Copy Direct XAO2 Loading (O(1) per file, zero actor msg copy overhead!)
%% Decode cached objects in manifest order, reusing authenticated bytes from a plan-hit list or an incremental path->bytes map.
% !caps: (!fs-ro !try)
% -spec xal_load_xao2_seq_map(string(), xal_strlist(), xal_strlist(), any(), xal_veclist()) -> any().
xal_load_xao2_seq_map(Key, Paths, VerifiedRaws, RawsMap, Acc) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> {values, lists:reverse(Acc), nil};
        false ->
            P = al_car(Paths),
            Raw = case al_truthy(VerifiedRaws) of
                true -> al_car(VerifiedRaws);
                false -> case al_truthy(RawsMap) of
                    true -> maps:get(P, RawsMap, nil);
                    false -> nil
                end
            end,
            {values, Obj, Err} = case al_truthy(Raw) of
                true -> xal_decode_xao2(Raw);
                false -> xal_load_xao2_file(Key, P)
            end,
            case al_truthy(Err) of
                true -> {values, nil, Err};
                false ->
                    xal_load_xao2_seq_map(
                        Key,
                        al_cdr(Paths),
                        case al_truthy(VerifiedRaws) of
                            true -> al_cdr(VerifiedRaws);
                            false -> nil
                        end,
                        RawsMap,
                        [Obj | Acc]
                    )
            end
    end.

%% Decode cached objects in manifest order, reusing the authenticated bytes when a plan hit supplied them.
% !caps: (!fs-ro !try)
xal_load_xao2_seq(Key, Paths, VerifiedRaws, Acc) ->
    xal_load_xao2_seq_map(Key, Paths, VerifiedRaws, nil, Acc).

%% Manifest-level content-verified plan key: hashes comp-key + every (path, src-hash16)
%% Return the default x86-64 binary plan cache filename (_plan_v2.bin).
% -spec xal_plan_file_name() -> string().
xal_plan_file_name() ->
    "_plan_v2.bin".

%% Return the default x86-64 binary signature cache filename (_sigs_v8.bin).
% -spec xal_sig_file_name() -> string().
xal_sig_file_name() ->
    "_sigs_v8.bin".

%% Return the target-qualified binary plan cache filename so x86-64 and AArch64 caches stay isolated.
% -spec xal_plan_file_name_for(any()) -> string().
xal_plan_file_name_for(Target) ->
    case ((Target =:= nil orelse Target =:= []) orelse (Target =:= "x86_64-linux")) of
        true -> "_plan_v2.bin";
        false -> ("_plan_v2_" ++ Target ++ ".bin")
    end.

%% Return the target-qualified binary signature cache filename for the active target architecture.
% -spec xal_sig_file_name_for(any()) -> string().
xal_sig_file_name_for(Target) ->
    case ((Target =:= nil orelse Target =:= []) orelse (Target =:= "x86_64-linux")) of
        true -> "_sigs_v8.bin";
        false -> ("_sigs_v8_" ++ Target ++ ".bin")
    end.

%% Derive the compiler coherence key by SHA-256 hashing the format tag, target, and SHA-256 of compiler binary bytes (zero 16 MiB copy).
% -spec xal_compiler_cache_key(string(), string()) -> string().
xal_compiler_cache_key(Target, CompBytes) ->
    xal_hash16_multi(["private-xao-v7", Target, sha256(CompBytes)]).

%% Accumulate (path, src-hash16) pairs from fstats into a multi-part manifest content hash.
% -spec xal_manifest_key_loop(xal_veclist(), xal_strlist()) -> string().
xal_manifest_key_loop(Fstats, Acc) ->
    case (Fstats =:= nil orelse Fstats =:= []) of
        true -> xal_hash16_multi(lists:reverse(Acc));
        false ->
            Fs = al_car(Fstats),
            xal_manifest_key_loop(al_cdr(Fstats), [al_at(Fs, 4) | [al_at(Fs, 1) | Acc]])
    end.

%% Compute the XPL2 manifest-level cache key over the compiler key and every source path and content hash.
% -spec xal_manifest_key(string(), xal_veclist()) -> string().
xal_manifest_key(CompKey, Fstats) ->
    xal_manifest_key_loop(Fstats, ["xpl2", CompKey]).

%% Binary Plan Cache (_plan_v2.bin, magic "XPL2")
%% Pack a list of strings as u32-length-prefixed binary records for the XPL2 plan file.
% -spec xal_pack_str_list(xal_strlist(), xal_strlist()) -> string().
xal_pack_str_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            S = al_car(Xs),
            xal_pack_str_list(al_cdr(Xs), [S | [bytes_u32(al_len(S)) | Acc]])
    end.

%% Atomically write and HMAC-sign the XPL2 manifest plan cache (_plan_v2*.bin).
% !caps: (!io !fs)
% -spec xal_save_plan(string(), string(), string(), boolean(), xal_strlist()) -> boolean().
xal_save_plan(Key, PlanPath, Mkey, IncludeStdlib, AllX2Paths) ->
    Hdr = [
        bytes_u32(xal_list_len(AllX2Paths)),
        bytes_u32(
            case al_truthy(IncludeStdlib) of
                true -> 1;
                false -> 0
            end
        ),
        Mkey,
        "XPL2"
    ],
    Blob = xal_pack_str_list(AllX2Paths, Hdr),
    xal_atomic_write_auth(Key, Blob, PlanPath, 420, "plan").

%% Check whether a decoded cache path string contains an embedded NUL byte.
% -spec xal_has_nul_p(string(), integer(), integer()) -> boolean().
xal_has_nul_p(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case (al_at(S, I) =:= 0) of
            true -> true;
            false -> xal_has_nul_p(S, al_wrap((I + 1)), N)
        end
    end.

%% Reject empty, '.', or '..' path segments when validating paths stored in the plan cache.
% -spec xal_bad_rel_segs_p(string(), integer(), integer(), integer()) -> boolean().
xal_bad_rel_segs_p(S, I, N, SegStart) ->
    case (I >= N) of
        true -> Seg = al_sub(S, SegStart, N),
        ((al_len(Seg) =:= 0) orelse (Seg =:= ".") orelse (Seg =:= ".."));
        false -> case (al_at(S, I) =:= 47) of
            true -> Seg_1 = al_sub(S, SegStart, I),
            case ((al_len(Seg_1) =:= 0) orelse (Seg_1 =:= ".") orelse (Seg_1 =:= "..")) of
                true -> true;
                false -> xal_bad_rel_segs_p(S, al_wrap((I + 1)), N, al_wrap((I + 1)))
            end;
            false -> xal_bad_rel_segs_p(S, al_wrap((I + 1)), N, SegStart)
        end
    end.

%% Verify every path decoded from _plan_v2.bin stays directly inside cache-dir with no traversal or NUL bytes.
% -spec xal_valid_plan_path_p(string(), string()) -> boolean().
xal_valid_plan_path_p(P, CacheDir) ->
    Pn = al_len(P),
    case ((Pn =:= 0) orelse al_truthy(xal_has_nul_p(P, 0, Pn))) of
        true -> nil;
        false ->
            IsDot = ((al_len(CacheDir) =:= 0) orelse (CacheDir =:= ".")),
            Pfx = case al_truthy(IsDot) of
                true -> "";
                false -> case (al_at(CacheDir, al_wrap((al_len(CacheDir) - 1))) =:= 47) of
                    true -> CacheDir;
                    false -> (CacheDir ++ "/")
                end
            end,
            Plen = al_len(Pfx),
            case al_truthy(IsDot) of
                true -> ((not (al_at(P, 0) =:= 47)) andalso (not al_truthy(xal_bad_rel_segs_p(P, 0, Pn, 0))));
                false ->
                    case (Pn > Plen) of
                        true ->
                            case al_truthy(string_eq_at(P, 0, Pfx)) of
                                true ->
                                    begin
                                        Rel = al_sub(P, Plen, Pn),
                                        ((string_find(Rel, "/", 0) < 0) andalso
                                            (not al_truthy(xal_bad_rel_segs_p(Rel, 0, al_len(Rel), 0))))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Decode and path-validate all .xao2 paths from an XPL2 plan blob, reporting a miss if any file is absent.
% !caps: !fs-ro
% -spec xal_dec_plan_paths(string(), integer(), integer(), integer(), string(), xal_strlist()) -> any().
xal_dec_plan_paths(Buf, Pos, N, Rem, CacheDir, Acc) ->
    case (Rem =< 0) of
        true -> case (Pos =:= N) of
            true -> {values, lists:reverse(Acc), true};
            false -> error("Trailing bytes in _plan_v2.bin")
        end;
        false -> case (Pos >= N) of
            true -> error("Truncated _plan_v2.bin");
            false -> {values, P, Np} = xal_read_str_at(Buf, Pos),
            case (not al_truthy(xal_valid_plan_path_p(P, CacheDir))) of
                true -> error(("Unsafe path in _plan_v2.bin: " ++ P));
                false -> case al_null(sys_stat(P)) of
                    true -> {values, nil, nil};
                    false -> xal_dec_plan_paths(Buf, Np, N, al_wrap((Rem - 1)), CacheDir, [P | Acc])
                end
            end
        end
    end.

%% Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification in parallel.
% !caps: (!fs-ro !actors !try)
xal_try_load_plan_par(Key, PlanPath, Mkey, CacheDir, Workers) ->
    Buf = xal_read_authentic(Key, PlanPath),
    case (Buf =:= nil orelse Buf =:= []) of
        true -> {values, nil, nil, nil, nil};
        false -> case (al_len(Buf) < 76) of
            true -> error("Truncated _plan_v2.bin header");
            false -> case ((al_len(Buf) < 76) orelse (not al_truthy(string_eq_at(Buf, 0, "XPL2")))) of
                true -> error("Invalid _plan_v2.bin header");
                false -> case (not al_truthy(string_eq_at(Buf, 4, Mkey))) of
                    true -> {values, nil, nil, nil, nil};
                    false -> IncStd = (not (xal_read_u32_at(Buf, 68) =:= 0)),
                    Cnt = xal_read_u32_at(Buf, 72),
                    case ((Cnt < 0) orelse (Cnt > 1000000)) of
                        true -> error("Invalid _plan_v2.bin entry count");
                        false ->
                            {values, Paths, Ok} = xal_dec_plan_paths(Buf, 76, al_len(Buf), Cnt, CacheDir, nil),
                            case (not al_truthy(Ok)) of
                                true -> {values, nil, nil, nil, nil};
                                false ->
                                    {values, Raws, Authentic} = xal_read_plan_objects_par(Key, Paths, Workers),
                                    case al_truthy(Authentic) of
                                        true -> {values, true, IncStd, Paths, Raws};
                                        false -> {values, nil, nil, nil, nil}
                                    end
                            end
                    end
                end
            end
        end
    end.

%% Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification.
% !caps: (!fs-ro !try)
% -spec xal_try_load_plan(string(), string(), string(), string()) -> any().
xal_try_load_plan(Key, PlanPath, Mkey, CacheDir) ->
    Buf = xal_read_authentic(Key, PlanPath),
    case (Buf =:= nil orelse Buf =:= []) of
        true -> {values, nil, nil, nil, nil};
        false -> case (al_len(Buf) < 76) of
            true -> error("Truncated _plan_v2.bin header");
            false -> case ((al_len(Buf) < 76) orelse (not al_truthy(string_eq_at(Buf, 0, "XPL2")))) of
                true -> error("Invalid _plan_v2.bin header");
                false -> case (not al_truthy(string_eq_at(Buf, 4, Mkey))) of
                    true -> {values, nil, nil, nil, nil};
                    false -> IncStd = (not (xal_read_u32_at(Buf, 68) =:= 0)),
                    Cnt = xal_read_u32_at(Buf, 72),
                    case ((Cnt < 0) orelse (Cnt > 1000000)) of
                        true -> error("Invalid _plan_v2.bin entry count");
                        false ->
                            {values, Paths, Ok} = xal_dec_plan_paths(Buf, 76, al_len(Buf), Cnt, CacheDir, nil),
                            case (not al_truthy(Ok)) of
                                true -> {values, nil, nil, nil, nil};
                                false ->
                                    {values, Raws, Authentic} = xal_read_plan_objects(Key, Paths, nil),
                                    case al_truthy(Authentic) of
                                        true -> {values, true, IncStd, Paths, Raws};
                                        false -> {values, nil, nil, nil, nil}
                                    end
                            end
                    end
                end
            end
        end
    end.

%% Stage 1 helper: check precomputed (idx, read-path, sz, mt, h16) against sig cache keyed by orig-path
% -spec xal_prep_sources(xal_strlist(), xal_veclist(), xal_vecmap(), xal_strlist(), xal_intlist(), xal_idxvecmap(), xal_veclist()) -> list().
xal_prep_sources(OrigPaths, Fstats, SigCache, HashesRev, SizesRev, HitsMap, MissesRev) ->
    case (Fstats =:= nil orelse Fstats =:= []) of
        true -> al_vec([lists:reverse(HashesRev), lists:reverse(SizesRev), HitsMap, lists:reverse(MissesRev)]);
        false ->
            OrigP = al_car(OrigPaths),
            Fs = al_car(Fstats),
            Idx = al_at(Fs, 0),
            ReadP = al_at(Fs, 1),
            Sz = al_at(Fs, 2),
            Mt = al_at(Fs, 3),
            H16 = al_at(Fs, 4),
            Ent = maps:get(OrigP, SigCache, nil),
            case (al_truthy(Ent) andalso
                (al_at(Ent, 0) =:= Sz) andalso
                (al_at(Ent, 1) =:= Mt) andalso
                (al_at(Ent, 2) =:= H16)) of
                true ->
                    xal_prep_sources(
                        al_cdr(OrigPaths),
                        al_cdr(Fstats),
                        SigCache,
                        [H16 | HashesRev],
                        [Sz | SizesRev],
                        al_put(HitsMap, Idx, Ent),
                        MissesRev
                    );
                false ->
                    xal_prep_sources(
                        al_cdr(OrigPaths),
                        al_cdr(Fstats),
                        SigCache,
                        [H16 | HashesRev],
                        [Sz | SizesRev],
                        HitsMap,
                        [al_vec([Idx, ReadP, Sz, Mt, H16, OrigP]) | MissesRev]
                    )
            end
    end.

%% Split manifest sources into signature-cache hits and scan misses using size, mtime, and SHA-256 hash16.
% -spec xal_prep_all_sources(xal_strlist(), xal_veclist(), xal_vecmap()) -> any().
xal_prep_all_sources(OrigPaths, Fstats, SigCache) ->
    R = xal_prep_sources(OrigPaths, Fstats, SigCache, nil, nil, #{}, nil),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3)}.

%% Combine signature-cache hits and newly scanned summaries in manifest order, updating the sig cache and stdlib flag.
% -spec xal_merge_summaries(xal_strlist(), integer(), xal_idxvecmap(), #{integer() => any()}, xal_vecmap(), xal_veclist(), boolean()) -> list().
xal_merge_summaries(Paths, Idx, HitMap, MissMap, SigCache, SumsRev, HasStd) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> al_vec([lists:reverse(SumsRev), SigCache, HasStd]);
        false ->
            P = al_car(Paths),
            H = maps:get(Idx, HitMap, nil),
            Sum = case al_truthy(H) of
                true -> H;
                false -> maps:get(Idx, MissMap, nil)
            end,
            Ncache = case al_truthy(H) of
                true -> SigCache;
                false -> al_put(SigCache, P, Sum)
            end,
            Nhstd = case HasStd of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_at(Sum, 3) end,
            xal_merge_summaries(
                al_cdr(Paths),
                al_wrap((Idx + 1)),
                HitMap,
                MissMap,
                Ncache,
                [Sum | SumsRev],
                Nhstd
            )
    end.

%% Merge all unit signature summaries and detect whether any user file defines xa-std-parse-lisp.
% -spec xal_merge_all_summaries(xal_strlist(), xal_idxvecmap(), #{integer() => any()}, xal_vecmap()) -> any().
xal_merge_all_summaries(Paths, HitMap, MissMap, SigCache) ->
    R = xal_merge_summaries(Paths, 0, HitMap, MissMap, SigCache, nil, nil),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2)}.

%% Return the first source path whose parallel signature scan failed (e.g., source modified mid-build), or nil.
% -spec xal_first_missing_scan(xal_veclist(), #{integer() => any()}) -> any().
xal_first_missing_scan(Jobs, Scans) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> nil;
        false ->
            Job = al_car(Jobs),
            case al_truthy(maps:get(al_at(Job, 0), Scans, nil)) of
                true -> xal_first_missing_scan(al_cdr(Jobs), Scans);
                false -> al_vec_get_or(Job, 5, al_at(Job, 1))
            end
    end.

%% Advance past one packed EXPORT closure or cstring field (either local u32 offset or length-prefixed symbol).
% -spec xal_skip_exp_field(string(), integer()) -> integer().
xal_skip_exp_field(Ebin, Pos) ->
    Off = xal_read_u32_at(Ebin, Pos),
    case (Off =:= 4294967295) of
        true ->
            Slen = xal_read_u32_at(Ebin, al_wrap((Pos + 4))),
            xal_check_range(Ebin, al_wrap((Pos + 8)), Slen, "export field"),
            al_wrap((Pos + al_wrap((8 + Slen))));
        false -> al_wrap((Pos + 4))
    end.

%% Seed the global function-arity map from the compiled _stdlib .xao2 object's packed EXPORT table.
% -spec xal_seed_stdlib_sigs(string(), integer(), integer(), xal_uniqintmap()) -> xal_uniqintmap().
xal_seed_stdlib_sigs(Ebin, Pos, N, Gmap) ->
    case (Pos >= N) of
        true -> Gmap;
        false ->
            {values, Fn, P1} = xal_read_str_at(Ebin, Pos),
            P2 = xal_skip_exp_field(Ebin, P1),
            P3 = xal_skip_exp_field(Ebin, P2),
            Ar = xal_u32_to_i32(xal_read_u32_at(Ebin, P3)),
            xal_seed_stdlib_sigs(Ebin, al_wrap((P3 + 4)), N, al_put(Gmap, string:lowercase(Fn), Ar))
    end.

%% Merge one unit's ordered public definitions into global arity, uniqueness, and capability maps (last-def-wins).
% -spec xal_merge_top_ord_bin(string(), integer(), integer(), xal_intmap(), xal_intmap(), xal_intmap()) -> any().
xal_merge_top_ord_bin(Tbin, Pos, N, Gmap, Umap, Cmap) ->
    case (Pos >= N) of
        true -> {values, Gmap, Umap, Cmap};
        false ->
            {values, Nm, P1} = xal_read_str_at(Tbin, Pos),
            Ar = xal_u32_to_i32(xal_read_u32_at(Tbin, P1)),
            xal_merge_top_ord_bin(
                Tbin,
                al_wrap((P1 + 4)),
                N,
                al_put(Gmap, Nm, Ar),
                case maps:is_key(Nm, Umap) of
                    true -> maps:remove(Nm, Umap);
                    false -> Umap
                end,
                case maps:is_key(Nm, Cmap) of
                    true -> maps:remove(Nm, Cmap);
                    false -> Cmap
                end
            )
    end.

%% Fold every unit's packed public definitions, !unique masks, and capability masks into the global signature maps.
% -spec xal_merge_all_sigs_loop(xal_veclist(), xal_intmap(), xal_intmap(), xal_intmap()) -> any().
xal_merge_all_sigs_loop(Sums, Gmap, Umap, Cmap) ->
    case (Sums =:= nil orelse Sums =:= []) of
        true -> {values, Gmap, Umap, Cmap};
        false ->
            Sum = al_car(Sums),
            Tbin = al_at(Sum, 4),
            Ubin = al_at(Sum, 8),
            Cpbin = al_at(Sum, 9),
            {values, Gm1, Um1, Cm1} = xal_merge_top_ord_bin(Tbin, 0, al_len(Tbin), Gmap, Umap, Cmap),
            Um2 = case (al_len(Ubin) =:= 0) of
                true -> Um1;
                false -> xal_unpack_u64_map_loop(Ubin, 0, al_len(Ubin), Um1)
            end,
            Cm2 = case (al_len(Cpbin) =:= 0) of
                true -> Cm1;
                false -> xal_unpack_u64_map_loop(Cpbin, 0, al_len(Cpbin), Cm1)
            end,
            xal_merge_all_sigs_loop(al_cdr(Sums), Gm1, Um2, Cm2)
    end.

%% Build the merged cross-unit global arity, uniqueness, and capability maps from all unit summaries.
% -spec xal_merge_all_sigs(xal_veclist(), xal_intmap(), xal_intmap(), xal_intmap()) -> any().
xal_merge_all_sigs(Sums, Gmap, Umap, Cmap) ->
    xal_merge_all_sigs_loop(Sums, Gmap, Umap, Cmap).

%% Encode an extern signature entry as arity, (arity . umask), or (arity umask . cmask) depending on nonzero masks.
% -spec xal_ext_sig_val(string(), integer(), xal_intmap(), xal_intmap()) -> any().
xal_ext_sig_val(Sym, Ar, Umap, Cmap) ->
    Um = begin
        U = al_map_get_or(Umap, Sym, 0),
        case (U > 0) of
            true -> U;
            false -> 0
        end
    end,
    Cm = begin
        C = al_map_get_or(Cmap, Sym, 0),
        case (C > 0) of
            true -> C;
            false -> 0
        end
    end,
    case (Cm > 0) of
        true -> [Ar | [Um | Cm]];
        false -> case (Um > 0) of
            true -> [Ar | Um];
            false -> Ar
        end
    end.

%% Resolve a unit's external candidate symbols against global signature maps into an externs alist.
% -spec xal_collect_externs_bin(string(), integer(), integer(), xal_intmap(), xal_intmap(), xal_intmap(), list(xal_stranypair())) -> list(xal_stranypair()).
xal_collect_externs_bin(Cbin, Pos, N, Gmap, Umap, Cmap, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, Sym, Npos} = xal_read_str_at(Cbin, Pos),
            V = maps:get(Sym, Gmap, nil),
            case al_truthy(V) of
                true ->
                    xal_collect_externs_bin(
                        Cbin,
                        Npos,
                        N,
                        Gmap,
                        Umap,
                        Cmap,
                        [[Sym | xal_ext_sig_val(Sym, V, Umap, Cmap)] | Acc]
                    );
                false -> xal_collect_externs_bin(Cbin, Npos, N, Gmap, Umap, Cmap, Acc)
            end
    end.

%% Check whether any manifest unit declares external (import ...) dependencies.
% -spec xal_any_imports_p(xal_veclist()) -> boolean().
xal_any_imports_p(Sums) ->
    case (Sums =:= nil orelse Sums =:= []) of
        true -> nil;
        false -> case (al_len(al_at(al_car(Sums), 6)) > 0) of
            true -> true;
            false -> xal_any_imports_p(al_cdr(Sums))
        end
    end.

%% Index '<module>/<fn>' global definitions by module prefix for fast import extern expansion.
% -spec xal_build_mod_sig_map_loop(xal_strlist(), xal_intmap(), xal_intmap(), xal_intmap(), #{string() => list(xal_stranypair())}) -> #{string() => list(xal_stranypair())}.
xal_build_mod_sig_map_loop(Keys, Gmap, Umap, Cmap, Msm) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Msm;
        false ->
            K = al_car(Keys),
            Sl = string_find(K, "/", 0),
            case (Sl =< 0) of
                true -> xal_build_mod_sig_map_loop(al_cdr(Keys), Gmap, Umap, Cmap, Msm);
                false ->
                    Mname = al_sub(K, 0, Sl),
                    Ent = [K | xal_ext_sig_val(K, al_map_get_or(Gmap, K, 0), Umap, Cmap)],
                    Cur = al_map_get_or(Msm, Mname, nil),
                    xal_build_mod_sig_map_loop(al_cdr(Keys), Gmap, Umap, Cmap, al_put(Msm, Mname, [Ent | Cur]))
            end
    end.

%% Build the module->signatures index when at least one unit uses (import ...).
% -spec xal_build_mod_sig_map(xal_veclist(), xal_intmap(), xal_intmap(), xal_intmap()) -> #{string() => list(xal_stranypair())}.
xal_build_mod_sig_map(Sums, Gmap, Umap, Cmap) ->
    case al_truthy(xal_any_imports_p(Sums)) of
        true -> xal_build_mod_sig_map_loop(maps:keys(Gmap), Gmap, Umap, Cmap, #{});
        false -> #{}
    end.

%% Build a set of a unit's own public definition names so imported module signatures never shadow self definitions.
% -spec xal_collect_tbin_set(string(), integer(), integer(), xal_uniqstrset()) -> xal_uniqstrset().
xal_collect_tbin_set(Tbin, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, Nm, P1} = xal_read_str_at(Tbin, Pos),
            xal_collect_tbin_set(Tbin, al_wrap((P1 + 4)), N, al_put(Acc, Nm, true))
    end.

%% Resolve a unit's candidate symbol references into a deduplicated externs HAMT map.
% -spec xal_collect_externs_map(string(), integer(), integer(), xal_intmap(), xal_intmap(), xal_intmap(), xal_uniqanymap()) -> xal_uniqanymap().
xal_collect_externs_map(Cbin, Pos, N, Gmap, Umap, Cmap, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, Sym, Npos} = xal_read_str_at(Cbin, Pos),
            V = maps:get(Sym, Gmap, nil),
            case al_truthy(V) of
                true ->
                    xal_collect_externs_map(
                        Cbin,
                        Npos,
                        N,
                        Gmap,
                        Umap,
                        Cmap,
                        al_put(Acc, Sym, xal_ext_sig_val(Sym, V, Umap, Cmap))
                    );
                false -> xal_collect_externs_map(Cbin, Npos, N, Gmap, Umap, Cmap, Acc)
            end
    end.

%% Add an imported module's exported signatures to a unit's externs map, skipping names defined by the unit itself.
% -spec xal_add_mod_sigs(list(xal_stranypair()), xal_strset(), xal_uniqanymap()) -> xal_uniqanymap().
xal_add_mod_sigs(Ents, SelfSigs, Acc) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> Acc;
        false ->
            E = al_car(Ents),
            K = al_car(E),
            case maps:is_key(K, SelfSigs) of
                true -> xal_add_mod_sigs(al_cdr(Ents), SelfSigs, Acc);
                false -> xal_add_mod_sigs(al_cdr(Ents), SelfSigs, al_put(Acc, K, al_cdr(E)))
            end
    end.

%% Expand all (import <mod>) declarations in a unit into its externs map.
% -spec xal_collect_import_externs(string(), integer(), integer(), #{string() => list(xal_stranypair())}, xal_strset(), xal_uniqanymap()) -> xal_uniqanymap().
xal_collect_import_externs(Ibin, Pos, N, ModSigMap, SelfSigs, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, ImpMod, Npos} = xal_read_str_at(Ibin, Pos),
            Ents = al_map_get_or(ModSigMap, ImpMod, nil),
            xal_collect_import_externs(
                Ibin,
                Npos,
                N,
                ModSigMap,
                SelfSigs,
                xal_add_mod_sigs(Ents, SelfSigs, Acc)
            )
    end.

%% Convert a HAMT map into an association list over the given key list.
% -spec xal_map_to_alist(list(K), #{K => V}, list({K, V})) -> list({K, V}).
xal_map_to_alist(Keys, Mp, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            Key = al_car(Keys),
            xal_map_to_alist(al_cdr(Keys), Mp, [[Key | maps:get(Key, Mp, nil)] | Acc])
    end.

%% The compiler itself derives each module's interface (`xa-xao-iface`, run once
%% per distinct source+compiler and cached as an authenticated xif_<key>.xif
%% file). Line protocol: "XIF1" / "T trig..." / "M <meta>" / "S <name> <ar> <stub>".
%% A dependent module receives (xif-meta ..)/(xif-sig ..) items for exactly the
%% sibling names it references; they are part of its object cache key, so a
%% changed interface recompiles precisely the dependents that use it.
%% Find the offset of the next LF byte or end-of-text in an XIF1 interface buffer.
% -spec xal_xif_line_end(string(), integer(), integer()) -> integer().
xal_xif_line_end(Text, Pos, N) ->
    Nl = string_find(Text, "\n", Pos),
    case (Nl < 0) of
        true -> N;
        false -> Nl
    end.

%% Split an XIF1 'T' trigger line on ASCII spaces and unescape each token, failing closed on malformed escapes.
% -spec xal_xif_split_sp(string(), integer(), integer(), integer(), xal_strlist()) -> any().
xal_xif_split_sp(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> case (Start < N) of
            true ->
                U = xal_unesc_slice(S, Start, N),
                case (U =:= nil orelse U =:= []) of
                    true -> {values, nil, "Malformed interface trigger line"};
                    false -> {values, lists:reverse([U | Acc]), nil}
                end;
            false -> {values, lists:reverse(Acc), nil}
        end;
        false -> case (al_at(S, I) =:= 32) of
            true -> case (Start < I) of
                true ->
                    U_1 = xal_unesc_slice(S, Start, I),
                    case (U_1 =:= nil orelse U_1 =:= []) of
                        true -> {values, nil, "Malformed interface trigger line"};
                        false -> xal_xif_split_sp(S, al_wrap((I + 1)), N, al_wrap((I + 1)), [U_1 | Acc])
                    end;
                false -> xal_xif_split_sp(S, al_wrap((I + 1)), N, al_wrap((I + 1)), Acc)
            end;
            false -> xal_xif_split_sp(S, al_wrap((I + 1)), N, Start, Acc)
        end
    end.

%% Reverse single-line XIF1 payload escapes (\\, \n, \r) on s[a,b), returning nil on malformed escapes or raw CR/LF.
% -spec xal_xif_unesc_line_loop(string(), integer(), integer(), integer(), xal_strlist()) -> any().
xal_xif_unesc_line_loop(S, I, B, Start, Acc) ->
    case (I >= B) of
        true -> bytes_concat(lists:reverse([al_sub(S, Start, B) | Acc]));
        false -> case ((al_at(S, I) =:= 10) orelse (al_at(S, I) =:= 13)) of
            true -> nil;
            false -> case (not (al_at(S, I) =:= 92)) of
                true -> xal_xif_unesc_line_loop(S, al_wrap((I + 1)), B, Start, Acc);
                false -> case (al_wrap((I + 1)) >= B) of
                    true -> nil;
                    false -> C = al_at(S, al_wrap((I + 1))),
                    Rep = case (C =:= 92) of
                        true -> "\\";
                        false -> case (C =:= 110) of
                            true -> "\n";
                            false -> case (C =:= 114) of
                                true -> "\r";
                                false -> nil
                            end
                        end
                    end,
                    case (Rep =:= nil orelse Rep =:= []) of
                        true -> nil;
                        false ->
                            xal_xif_unesc_line_loop(
                                S,
                                al_wrap((I + 2)),
                                B,
                                al_wrap((I + 2)),
                                [Rep | [al_sub(S, Start, I) | Acc]]
                            )
                    end
                end
            end
        end
    end.

%% Decode an escaped XIF1 'M' or 'S' payload slice, returning nil if framing escapes are malformed.
% -spec xal_xif_unesc_line(string(), integer(), integer()) -> any().
xal_xif_unesc_line(S, A, B) ->
    case (A >= B) of
        true -> nil;
        false -> xal_xif_unesc_line_loop(S, A, B, A, nil)
    end.

%% Validate that an unescaped XIF1 'M' payload parses as one __xa_struct_meta, __xa_data_meta, or 5-elem __xa_type_meta form.
% -spec xal_xif_valid_meta_p(string()) -> boolean().
xal_xif_valid_meta_p(M) ->
    R = al_try_parse_lisp(M),
    case (not (al_at(R, 0) =:= ok)) of
        true -> nil;
        false ->
            Fs = al_at(R, 1),
            case (is_list(Fs) andalso Fs =/= []) of
                true ->
                    case al_null(al_cdr(Fs)) of
                        true ->
                            begin
                                F = al_car(Fs),
                                case (is_list(F) andalso F =/= []) of
                                    true ->
                                        case is_atom(al_car(F)) of
                                            true ->
                                                begin
                                                    H = string:lowercase(al_str(al_car(F))),
                                                    case ((H =:= "__xa_struct_meta") orelse (H =:= "__xa_data_meta")) of
                                                        true -> true;
                                                        false -> case (H =:= "__xa_type_meta") of
                                                            true -> (al_pairp(al_cdr(F)) andalso
                                                                al_pairp(al_cdr(al_cdr(F))) andalso
                                                                al_pairp(al_cdr(al_cdr(al_cdr(F)))) andalso
                                                                al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(F))))) andalso
                                                                al_null(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F)))))) andalso
                                                                is_list(al_nth(1, F)) andalso
                                                                (al_len(al_nth(1, F)) > 0) andalso
                                                                is_number(al_nth(2, F)) andalso
                                                                (al_nth(2, F) >= 0));
                                                            false -> nil
                                                        end
                                                    end
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Validate that an unescaped XIF1 'S' stub parses as one plain or generic def/defun matching the declared signature name.
% -spec xal_xif_valid_stub_p(string(), string()) -> boolean().
xal_xif_valid_stub_p(Name, Stub) ->
    R = al_try_parse_lisp(Stub),
    case (not (al_at(R, 0) =:= ok)) of
        true -> nil;
        false ->
            Fs = al_at(R, 1),
            case (is_list(Fs) andalso Fs =/= []) of
                true ->
                    case al_null(al_cdr(Fs)) of
                        true ->
                            begin
                                F = al_car(Fs),
                                case (is_list(F) andalso F =/= []) of
                                    true ->
                                        case is_atom(al_car(F)) of
                                            true ->
                                                case al_truthy(begin
                                                    H = string:lowercase(al_str(al_car(F))),
                                                    ((H =:= "def") orelse (H =:= "defun"))
                                                end) of
                                                    true ->
                                                        case al_pairp(al_cdr(F)) of
                                                            true ->
                                                                case al_pairp(al_cdr(al_cdr(F))) of
                                                                    true ->
                                                                        begin
                                                                            Hdr = al_nth(1, F),
                                                                            case is_atom(Hdr) of
                                                                                true -> (string:lowercase(al_str(Hdr)) =:= string:lowercase(Name));
                                                                                false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr)) andalso al_pairp(al_cdr(Hdr))) of
                                                                                    true -> (string:lowercase(al_str(al_car(Hdr))) =:= string:lowercase(Name));
                                                                                    false -> nil
                                                                                end
                                                                            end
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
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% S line body "name arity stub": returns (vec name arity stub-text) or nil
% -spec xal_xif_parse_sig(string()) -> any().
xal_xif_parse_sig(Body) ->
    N = al_len(Body),
    S1 = string_find(Body, " ", 0),
    case (S1 =< 0) of
        true -> nil;
        false ->
            S2 = string_find(Body, " ", al_wrap((S1 + 1))),
            case (S2 =< al_wrap((S1 + 1))) of
                true -> nil;
                false -> case (not al_truthy(xal_is_int_slice(Body, al_wrap((S1 + 1)), S2))) of
                    true -> nil;
                    false -> Nm = xal_unesc_slice(Body, 0, S1),
                    Stub = xal_xif_unesc_line(Body, al_wrap((S2 + 1)), N),
                    case ((Nm =:= nil orelse Nm =:= []) orelse (Stub =:= nil orelse Stub =:= [])) of
                        true -> nil;
                        false ->
                            {values, Ar, Ok} = xal_parse_int_slice(Body, al_wrap((S1 + 1)), S2),
                            case (al_truthy(Ok) andalso (Ar >= 0) andalso al_truthy(xal_xif_valid_stub_p(Nm, Stub))) of
                                true -> al_vec([Nm, Ar, Stub]);
                                false -> nil
                            end
                    end
                end
            end
    end.

%% Parses interface text -> (values (vec trigs metas sigs) err). metas: sexp texts, sigs: (vec name ar stub) in order.
% -spec xal_xif_parse_loop(string(), integer(), integer(), xal_strlist(), xal_strlist(), xal_veclist()) -> any().
xal_xif_parse_loop(Text, Pos, N, Trigs, Metas, Sigs) ->
    case (Pos >= N) of
        true -> {values, al_vec([Trigs, lists:reverse(Metas), lists:reverse(Sigs)]), nil};
        false ->
            E = xal_xif_line_end(Text, Pos, N),
            Nxt = al_wrap((E + 1)),
            case (E =:= Pos) of
                true -> xal_xif_parse_loop(Text, Nxt, N, Trigs, Metas, Sigs);
                false ->
                    C = al_at(Text, Pos),
                    case ((al_wrap((E - Pos)) > 1) andalso (al_at(Text, al_wrap((Pos + 1))) =:= 32)) of
                        true -> case (C =:= 84) of
                            true -> {values, Ts, Terr} = xal_xif_split_sp(Text, al_wrap((Pos + 2)), E, al_wrap((Pos + 2)), nil),
                            case al_truthy(Terr) of
                                true -> {values, nil, Terr};
                                false -> xal_xif_parse_loop(Text, Nxt, N, Ts, Metas, Sigs)
                            end;
                            false -> case (C =:= 77) of
                                true -> M = xal_xif_unesc_line(Text, al_wrap((Pos + 2)), E),
                                case (al_truthy(M) andalso al_truthy(xal_xif_valid_meta_p(M))) of
                                    true -> xal_xif_parse_loop(Text, Nxt, N, Trigs, [M | Metas], Sigs);
                                    false -> {values, nil, "Malformed interface metadata line"}
                                end;
                                false -> case (C =:= 83) of
                                    true -> Sg = xal_xif_parse_sig(al_sub(Text, al_wrap((Pos + 2)), E)),
                                    case al_truthy(Sg) of
                                        true -> xal_xif_parse_loop(Text, Nxt, N, Trigs, Metas, [Sg | Sigs]);
                                        false -> {values, nil, "Malformed interface signature line"}
                                    end;
                                    false -> {values, nil, "Unknown interface line"}
                                end
                            end
                        end;
                        false -> case ((C =:= 84) andalso (al_wrap((E - Pos)) =:= 1)) of
                            true -> xal_xif_parse_loop(Text, Nxt, N, nil, Metas, Sigs);
                            false -> {values, nil, "Unknown interface line"}
                        end
                    end
            end
    end.

%% Validate the 'XIF1\n' header and parse a cached module interface into triggers, metas, and typed signatures.
% -spec xal_xif_parse(string()) -> any().
xal_xif_parse(Text) ->
    case (not al_truthy(string_eq_at(Text, 0, "XIF1\n"))) of
        true -> {values, nil, "Invalid interface header"};
        false -> xal_xif_parse_loop(Text, 5, al_len(Text), nil, nil, nil)
    end.

%% Compute the content-addressed cache filename ('xif_<hash>.xif') for a unit's interface file.
% -spec xal_xif_path(string(), string(), string()) -> string().
xal_xif_path(CacheDir, CompKey, H16) ->
    xal_path_join(CacheDir, ("xif_" ++ xal_hash16_multi([CompKey, "xif3", H16]) ++ ".xif")).

%% Check whether a byte is a true parse-lisp delimiter (whitespace 9/10/13/32 or syntax delimiters).
% -spec xal_prescan_delim_p(integer()) -> boolean().
xal_prescan_delim_p(C) ->
    ((C =:= 32) orelse
        (C =:= 10) orelse
        (C =:= 9) orelse
        (C =:= 13) orelse
        (C =:= 40) orelse
        (C =:= 41) orelse
        (C =:= 59) orelse
        (C =:= 34) orelse
        (C =:= 39) orelse
        (C =:= 44) orelse
        (C =:= 96)).

%% Scan end index of an unescaped Lisp atom token starting at i, stopping on true parse-lisp delimiters, escapes, or non-WS control bytes.
% -spec xal_prescan_atom_end(string(), integer(), integer()) -> integer().
xal_prescan_atom_end(S, I, N) ->
    case (I >= N) of
        true -> I;
        false ->
            C = al_at(S, I),
            case (al_truthy(xal_prescan_delim_p(C)) orelse (C < 32) orelse (C =:= 124) orelse (C =:= 92)) of
                true -> I;
                false -> xal_prescan_atom_end(S, al_wrap((I + 1)), N)
            end
    end.

%% Test whether a top-level form head keyword requires XIF1 interface extraction.
% -spec xal_iface_head_kw_p(string()) -> boolean().
xal_iface_head_kw_p(Tok) ->
    ((Tok =:= "defmacro") orelse
        (Tok =:= "module") orelse
        (Tok =:= "struct") orelse
        (Tok =:= "defstruct") orelse
        (Tok =:= "data") orelse
        (Tok =:= "type")).

%% Conservatively scan source text to test whether xa-xao-iface could emit any non-empty triggers, metas, or sigs.
% -spec xal_unit_may_have_iface_loop(string(), integer(), integer(), integer(), integer()) -> boolean().
xal_unit_may_have_iface_loop(S, I, N, Depth, Hst) ->
    case (I >= N) of
        true -> (not (Depth =:= 0));
        false ->
            C = al_at(S, I),
            case ((C =:= 32) orelse (C =:= 10) orelse (C =:= 9) orelse (C =:= 13)) of
                true -> xal_unit_may_have_iface_loop(S, bytes_skip_ws(S, al_wrap((I + 1))), N, Depth, Hst);
                false -> case (C < 32) of
                    true -> true;
                    false -> case (C =:= 59) of
                        true -> Nl = bytes_find_byte(S, al_wrap((I + 1)), 10),
                        xal_unit_may_have_iface_loop(
                            S,
                            case (Nl < 0) of
                                true -> N;
                                false -> al_wrap((Nl + 1))
                            end,
                            N,
                            Depth,
                            Hst
                        );
                        false -> case (C =:= 34) of
                            true -> case ((Hst >= 1) andalso (Hst =< 4)) of
                                true -> true;
                                false ->
                                    xal_unit_may_have_iface_loop(
                                        S,
                                        xal_mac_skip_str(S, al_wrap((I + 1)), N),
                                        N,
                                        Depth,
                                        case (Hst =:= 5) of
                                            true -> 0;
                                            false -> Hst
                                        end
                                    )
                            end;
                            false -> case (C =:= 124) of
                                true -> case ((Hst >= 1) andalso (Hst =< 5)) of
                                    true -> true;
                                    false ->
                                        Res = xal_mac_scan_bar(S, al_wrap((I + 1)), N, 0, true),
                                        case al_truthy(al_car(Res)) of
                                            true -> true;
                                            false -> xal_unit_may_have_iface_loop(S, al_cdr(Res), N, Depth, 0)
                                        end
                                end;
                                false -> case (C =:= 92) of
                                    true -> case ((Hst >= 1) andalso (Hst =< 5)) of
                                        true -> true;
                                        false -> xal_unit_may_have_iface_loop(S, bytes_scan_atom(S, al_wrap((I + 1))), N, Depth, 0)
                                    end;
                                    false -> case ((C =:= 39) orelse (C =:= 96) orelse (C =:= 44)) of
                                        true -> case ((Hst >= 1) andalso (Hst =< 4)) of
                                            true -> true;
                                            false -> xal_unit_may_have_iface_loop(S, al_wrap((I + 1)), N, Depth, 0)
                                        end;
                                        false -> case ((C =:= 35) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 40)) of
                                            true -> case ((Hst >= 1) andalso (Hst =< 4)) of
                                                true -> true;
                                                false -> xal_unit_may_have_iface_loop(S, al_wrap((I + 1)), N, Depth, 0)
                                            end;
                                            false -> case (C =:= 40) of
                                                true -> case (Depth =:= 0) of
                                                    true -> xal_unit_may_have_iface_loop(S, al_wrap((I + 1)), N, 1, 1);
                                                    false -> case (Hst =:= 1) of
                                                        true -> true;
                                                        false -> case (Hst =:= 2) of
                                                            true -> true;
                                                            false -> case (Hst =:= 3) of
                                                                true -> xal_unit_may_have_iface_loop(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)), 4);
                                                                false -> case (Hst =:= 4) of
                                                                    true -> true;
                                                                    false -> xal_unit_may_have_iface_loop(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)), 0)
                                                                end
                                                            end
                                                        end
                                                    end
                                                end;
                                                false -> case (C =:= 41) of
                                                    true -> case (Depth =< 0) of
                                                        true -> true;
                                                        false -> case ((Depth =:= 2) andalso (Hst =:= 4)) of
                                                            true -> xal_unit_may_have_iface_loop(S, al_wrap((I + 1)), N, 1, 5);
                                                            false -> case (Depth =:= 1) of
                                                                true -> xal_unit_may_have_iface_loop(S, al_wrap((I + 1)), N, 0, 0);
                                                                false -> xal_unit_may_have_iface_loop(S, al_wrap((I + 1)), N, al_wrap((Depth - 1)), 0)
                                                            end
                                                        end
                                                    end;
                                                    false -> E = bytes_scan_atom(S, al_wrap((I + 1))),
                                                    case (((C =:= 100) orelse (C =:= 68)) andalso al_truthy(xal_mac_match_at_p(S, I, N))) of
                                                        true -> true;
                                                        false -> case (Hst =:= 1) of
                                                            true -> Tok = string:lowercase(al_sub(S, I, E)),
                                                            case al_truthy(xal_iface_head_kw_p(Tok)) of
                                                                true -> true;
                                                                false -> case ((Tok =:= "def") orelse (Tok =:= "defun")) of
                                                                    true -> xal_unit_may_have_iface_loop(S, E, N, Depth, 2);
                                                                    false -> xal_unit_may_have_iface_loop(S, E, N, Depth, 0)
                                                                end
                                                            end;
                                                            false -> case (Hst =:= 2) of
                                                                true -> xal_unit_may_have_iface_loop(S, E, N, Depth, 3);
                                                                false -> case (Hst =:= 3) of
                                                                    true -> case (string:lowercase(al_sub(S, I, E)) =:= "nil") of
                                                                        true -> xal_unit_may_have_iface_loop(S, E, N, Depth, 5);
                                                                        false -> true
                                                                    end;
                                                                    false -> case (Hst =:= 4) of
                                                                        true -> case (C =:= 33) of
                                                                            true -> true;
                                                                            false -> xal_unit_may_have_iface_loop(S, E, N, Depth, 4)
                                                                        end;
                                                                        false -> case (Hst =:= 5) of
                                                                            true -> case ((al_wrap((E - I)) =:= 2) andalso (C =:= 45) andalso (al_at(S, al_wrap((I + 1))) =:= 62)) of
                                                                                true -> true;
                                                                                false -> xal_unit_may_have_iface_loop(S, E, N, Depth, 0)
                                                                            end;
                                                                            false -> xal_unit_may_have_iface_loop(S, E, N, Depth, 0)
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Conservative fast check deciding whether a unit's source may have a non-empty XIF1 interface.
% -spec xal_unit_may_have_iface_p(any()) -> boolean().
xal_unit_may_have_iface_p(Src) ->
    case (Src =:= nil orelse Src =:= []) of
        true -> true;
        false ->
            N = al_len(Src),
            xal_unit_may_have_iface_loop(Src, xal_skip_shebang(Src, N), N, 0, 0)
    end.

%% Append a length-prefixed token onto the XIF header fingerprint accumulator.
xal_xif_push_tok(Acc, Tok) ->
    [Tok | [bytes_u32(al_len(Tok)) | Acc]].

%% Single-pass conservative scanner hashing only XIF-relevant forms (struct/defstruct/data/module/export/import + def/defun headers),
%% skipping function bodies and comments while failing closed to full-h16 on defmacro, |...|, escapes, control bytes, or unusual syntax.
%% Modes: 0=skip body, 1=form head at bdepth+1, 2=record full decl form, 3=module name, 4=def name, 5=def params start,
%% 6=def params body, 7=after def params (expect -> or skip), 8=return-type start, 9=return-type list body.
xal_iface_hdr_loop(S, I, N, Depth, Bdepth, Mode, MayIf, Acc) ->
    case (I >= N) of
        true ->
            case ((Depth =:= 0) andalso (Bdepth =:= 0)) of
                true ->
                    {values, case al_truthy(MayIf) of
    true -> xal_hash16(bytes_concat(lists:reverse(Acc)));
    false -> ""
end, MayIf};
                false -> {values, nil, true}
            end;
        false ->
            C = al_at(S, I),
            case ((C =:= 32) orelse (C =:= 10) orelse (C =:= 9) orelse (C =:= 13)) of
                true -> xal_iface_hdr_loop(S, bytes_skip_ws(S, al_wrap((I + 1))), N, Depth, Bdepth, Mode, MayIf, Acc);
                false -> case (C < 32) of
                    true -> {values, nil, true};
                    false -> case (C =:= 59) of
                        true -> Nl = bytes_find_byte(S, al_wrap((I + 1)), 10),
                        xal_iface_hdr_loop(
                            S,
                            case (Nl < 0) of
                                true -> N;
                                false -> al_wrap((Nl + 1))
                            end,
                            N,
                            Depth,
                            Bdepth,
                            Mode,
                            MayIf,
                            Acc
                        );
                        false -> case ((C =:= 124) orelse (C =:= 92)) of
                            true -> {values, nil, true};
                            false -> case (C =:= 34) of
                                true -> Ni = xal_mac_skip_str(S, al_wrap((I + 1)), N),
                                case (Depth =:= Bdepth) of
                                    true -> {values, nil, true};
                                    false -> case ((Mode =:= 1) orelse (Mode =:= 3) orelse (Mode =:= 4) orelse (Mode =:= 5)) of
                                        true -> {values, nil, true};
                                        false -> case ((Mode =:= 2) orelse (Mode =:= 6) orelse (Mode =:= 9)) of
                                            true -> xal_iface_hdr_loop(S, Ni, N, Depth, Bdepth, Mode, MayIf, xal_xif_push_tok(Acc, al_sub(S, I, Ni)));
                                            false -> case (Mode =:= 7) of
                                                true -> xal_iface_hdr_loop(S, Ni, N, Depth, Bdepth, 0, MayIf, Acc);
                                                false -> case (Mode =:= 8) of
                                                    true -> xal_iface_hdr_loop(S, Ni, N, Depth, Bdepth, 0, true, xal_xif_push_tok(Acc, al_sub(S, I, Ni)));
                                                    false -> xal_iface_hdr_loop(S, Ni, N, Depth, Bdepth, 0, MayIf, Acc)
                                                end
                                            end
                                        end
                                    end
                                end;
                                false -> case ((C =:= 39) orelse (C =:= 96) orelse (C =:= 44)) of
                                    true -> case (Depth =:= Bdepth) of
                                        true -> {values, nil, true};
                                        false -> case ((Mode =:= 1) orelse (Mode =:= 3) orelse (Mode =:= 4) orelse (Mode =:= 5) orelse (Mode =:= 8)) of
                                            true -> {values, nil, true};
                                            false -> case ((Mode =:= 2) orelse (Mode =:= 6) orelse (Mode =:= 9)) of
                                                true -> Ni_1 = case ((C =:= 44) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 64)) of
                                                    true -> al_wrap((I + 2));
                                                    false -> al_wrap((I + 1))
                                                end,
                                                xal_iface_hdr_loop(
                                                    S,
                                                    Ni_1,
                                                    N,
                                                    Depth,
                                                    Bdepth,
                                                    Mode,
                                                    MayIf,
                                                    xal_xif_push_tok(Acc, al_sub(S, I, Ni_1))
                                                );
                                                false -> case (Mode =:= 7) of
                                                    true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Depth, Bdepth, 0, MayIf, Acc);
                                                    false -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Depth, Bdepth, 0, MayIf, Acc)
                                                end
                                            end
                                        end
                                    end;
                                    false -> case ((C =:= 35) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 40)) of
                                        true -> case ((Depth =:= Bdepth) orelse
                                            (Mode =:= 1) orelse
                                            (Mode =:= 2) orelse
                                            (Mode =:= 3) orelse
                                            (Mode =:= 4) orelse
                                            (Mode =:= 5) orelse
                                            (Mode =:= 6) orelse
                                            (Mode =:= 8) orelse
                                            (Mode =:= 9)) of
                                            true -> {values, nil, true};
                                            false -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Depth, Bdepth, 0, MayIf, Acc)
                                        end;
                                        false -> case (C =:= 40) of
                                            true -> case (Depth =:= Bdepth) of
                                                true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)), Bdepth, 1, MayIf, Acc);
                                                false -> case ((Mode =:= 1) orelse (Mode =:= 3) orelse (Mode =:= 4)) of
                                                    true -> {values, nil, true};
                                                    false -> case (Mode =:= 2) of
                                                        true -> xal_iface_hdr_loop(
                                                            S,
                                                            al_wrap((I + 1)),
                                                            N,
                                                            al_wrap((Depth + 1)),
                                                            Bdepth,
                                                            2,
                                                            MayIf,
                                                            xal_xif_push_tok(Acc, "(")
                                                        );
                                                        false -> case (Mode =:= 5) of
                                                            true -> xal_iface_hdr_loop(
                                                                S,
                                                                al_wrap((I + 1)),
                                                                N,
                                                                al_wrap((Depth + 1)),
                                                                Bdepth,
                                                                6,
                                                                MayIf,
                                                                xal_xif_push_tok(Acc, "(")
                                                            );
                                                            false -> case (Mode =:= 6) of
                                                                true -> xal_iface_hdr_loop(
                                                                    S,
                                                                    al_wrap((I + 1)),
                                                                    N,
                                                                    al_wrap((Depth + 1)),
                                                                    Bdepth,
                                                                    6,
                                                                    true,
                                                                    xal_xif_push_tok(Acc, "(")
                                                                );
                                                                false -> case (Mode =:= 7) of
                                                                    true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)), Bdepth, 0, MayIf, Acc);
                                                                    false -> case (Mode =:= 8) of
                                                                        true -> xal_iface_hdr_loop(
                                                                            S,
                                                                            al_wrap((I + 1)),
                                                                            N,
                                                                            al_wrap((Depth + 1)),
                                                                            Bdepth,
                                                                            9,
                                                                            true,
                                                                            xal_xif_push_tok(Acc, "(")
                                                                        );
                                                                        false -> case (Mode =:= 9) of
                                                                            true -> xal_iface_hdr_loop(
                                                                                S,
                                                                                al_wrap((I + 1)),
                                                                                N,
                                                                                al_wrap((Depth + 1)),
                                                                                Bdepth,
                                                                                9,
                                                                                true,
                                                                                xal_xif_push_tok(Acc, "(")
                                                                            );
                                                                            false -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)), Bdepth, 0, MayIf, Acc)
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end;
                                            false -> case (C =:= 41) of
                                                true -> case (Depth =< 0) of
                                                    true -> {values, nil, true};
                                                    false -> case ((Depth =:= 1) andalso (Bdepth =:= 1)) of
                                                        true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, 0, 0, 0, MayIf, xal_xif_push_tok(Acc, ")mod"));
                                                        false -> case ((Mode =:= 1) orelse (Mode =:= 3) orelse (Mode =:= 4) orelse (Mode =:= 5) orelse (Mode =:= 8)) of
                                                            true -> {values, nil, true};
                                                            false -> case (Mode =:= 2) of
                                                                true -> Nd = al_wrap((Depth - 1)),
                                                                xal_iface_hdr_loop(
                                                                    S,
                                                                    al_wrap((I + 1)),
                                                                    N,
                                                                    Nd,
                                                                    Bdepth,
                                                                    case (Nd =:= Bdepth) of
                                                                        true -> 0;
                                                                        false -> 2
                                                                    end,
                                                                    MayIf,
                                                                    xal_xif_push_tok(Acc, ")")
                                                                );
                                                                false -> case (Mode =:= 6) of
                                                                    true -> Nd_1 = al_wrap((Depth - 1)),
                                                                    case (Nd_1 =:= al_wrap((Bdepth + 1))) of
                                                                        true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Nd_1, Bdepth, 7, MayIf, xal_xif_push_tok(Acc, ")"));
                                                                        false -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Nd_1, Bdepth, 6, MayIf, xal_xif_push_tok(Acc, ")"))
                                                                    end;
                                                                    false -> case (Mode =:= 9) of
                                                                        true -> Nd_2 = al_wrap((Depth - 1)),
                                                                        case (Nd_2 =:= al_wrap((Bdepth + 1))) of
                                                                            true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Nd_2, Bdepth, 0, MayIf, xal_xif_push_tok(Acc, ")"));
                                                                            false -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Nd_2, Bdepth, 9, MayIf, xal_xif_push_tok(Acc, ")"))
                                                                        end;
                                                                        false -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, al_wrap((Depth - 1)), Bdepth, 0, MayIf, Acc)
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end;
                                                false -> E = xal_prescan_atom_end(S, I, N),
                                                case ((E < N) andalso
                                                    ((al_at(S, E) =:= 124) orelse
                                                        (al_at(S, E) =:= 92) orelse
                                                        ((al_at(S, E) < 32) andalso
                                                            (not ((al_at(S, E) =:= 9) orelse (al_at(S, E) =:= 10) orelse (al_at(S, E) =:= 13)))))) of
                                                    true -> {values, nil, true};
                                                    false -> case (((C =:= 100) orelse (C =:= 68)) andalso al_truthy(xal_mac_match_at_p(S, I, N))) of
                                                        true -> {values, nil, true};
                                                        false -> case (Depth =:= Bdepth) of
                                                            true -> xal_iface_hdr_loop(S, E, N, Depth, Bdepth, 0, MayIf, Acc);
                                                            false -> case (Mode =:= 1) of
                                                                true -> Tok = string:lowercase(al_sub(S, I, E)),
                                                                case (Tok =:= "defmacro") of
                                                                    true -> {values, nil, true};
                                                                    false -> case ((Tok =:= "struct") orelse
                                                                        (Tok =:= "defstruct") orelse
                                                                        (Tok =:= "data") orelse
                                                                        (Tok =:= "type") orelse
                                                                        (Tok =:= "export") orelse
                                                                        (Tok =:= "import")) of
                                                                        true -> xal_iface_hdr_loop(
                                                                            S,
                                                                            E,
                                                                            N,
                                                                            Depth,
                                                                            Bdepth,
                                                                            2,
                                                                            true,
                                                                            xal_xif_push_tok(xal_xif_push_tok(Acc, "("), Tok)
                                                                        );
                                                                        false -> case (Tok =:= "module") of
                                                                            true -> case (Bdepth > 0) of
                                                                                true -> {values, nil, true};
                                                                                false ->
                                                                                    xal_iface_hdr_loop(
                                                                                        S,
                                                                                        E,
                                                                                        N,
                                                                                        Depth,
                                                                                        Bdepth,
                                                                                        3,
                                                                                        true,
                                                                                        xal_xif_push_tok(xal_xif_push_tok(Acc, "("), Tok)
                                                                                    )
                                                                            end;
                                                                            false -> case ((Tok =:= "def") orelse (Tok =:= "defun")) of
                                                                                true -> xal_iface_hdr_loop(
                                                                                    S,
                                                                                    E,
                                                                                    N,
                                                                                    Depth,
                                                                                    Bdepth,
                                                                                    4,
                                                                                    MayIf,
                                                                                    xal_xif_push_tok(xal_xif_push_tok(Acc, "("), "def")
                                                                                );
                                                                                false -> xal_iface_hdr_loop(S, E, N, Depth, Bdepth, 0, MayIf, Acc)
                                                                            end
                                                                        end
                                                                    end
                                                                end;
                                                                false -> case (Mode =:= 2) of
                                                                    true -> xal_iface_hdr_loop(
                                                                        S,
                                                                        E,
                                                                        N,
                                                                        Depth,
                                                                        Bdepth,
                                                                        2,
                                                                        MayIf,
                                                                        xal_xif_push_tok(Acc, string:lowercase(al_sub(S, I, E)))
                                                                    );
                                                                    false -> case (Mode =:= 3) of
                                                                        true -> xal_iface_hdr_loop(
                                                                            S,
                                                                            E,
                                                                            N,
                                                                            Depth,
                                                                            1,
                                                                            0,
                                                                            true,
                                                                            xal_xif_push_tok(Acc, string:lowercase(al_sub(S, I, E)))
                                                                        );
                                                                        false -> case (Mode =:= 4) of
                                                                            true -> xal_iface_hdr_loop(
                                                                                S,
                                                                                E,
                                                                                N,
                                                                                Depth,
                                                                                Bdepth,
                                                                                5,
                                                                                MayIf,
                                                                                xal_xif_push_tok(Acc, string:lowercase(al_sub(S, I, E)))
                                                                            );
                                                                            false -> case (Mode =:= 5) of
                                                                                true -> Tok_1 = string:lowercase(al_sub(S, I, E)),
                                                                                case (Tok_1 =:= "nil") of
                                                                                    true -> xal_iface_hdr_loop(S, E, N, Depth, Bdepth, 7, MayIf, xal_xif_push_tok(Acc, "nil"));
                                                                                    false -> {values, nil, true}
                                                                                end;
                                                                                false -> case (Mode =:= 6) of
                                                                                    true -> xal_iface_hdr_loop(
                                                                                        S,
                                                                                        E,
                                                                                        N,
                                                                                        Depth,
                                                                                        Bdepth,
                                                                                        6,
                                                                                        case MayIf of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (C =:= 33) end,
                                                                                        xal_xif_push_tok(Acc, string:lowercase(al_sub(S, I, E)))
                                                                                    );
                                                                                    false -> case (Mode =:= 7) of
                                                                                        true -> case ((al_wrap((E - I)) =:= 2) andalso (C =:= 45) andalso (al_at(S, al_wrap((I + 1))) =:= 62)) of
                                                                                            true -> xal_iface_hdr_loop(S, E, N, Depth, Bdepth, 8, true, xal_xif_push_tok(Acc, "->"));
                                                                                            false -> xal_iface_hdr_loop(S, E, N, Depth, Bdepth, 0, MayIf, Acc)
                                                                                        end;
                                                                                        false -> case (Mode =:= 8) of
                                                                                            true -> xal_iface_hdr_loop(
                                                                                                S,
                                                                                                E,
                                                                                                N,
                                                                                                Depth,
                                                                                                Bdepth,
                                                                                                0,
                                                                                                true,
                                                                                                xal_xif_push_tok(Acc, string:lowercase(al_sub(S, I, E)))
                                                                                            );
                                                                                            false -> case (Mode =:= 9) of
                                                                                                true -> xal_iface_hdr_loop(
                                                                                                    S,
                                                                                                    E,
                                                                                                    N,
                                                                                                    Depth,
                                                                                                    Bdepth,
                                                                                                    9,
                                                                                                    true,
                                                                                                    xal_xif_push_tok(Acc, string:lowercase(al_sub(S, I, E)))
                                                                                                );
                                                                                                false -> xal_iface_hdr_loop(S, E, N, Depth, Bdepth, 0, MayIf, Acc)
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Compute a conservative XIF1 header cache key (falling back to full-h16 on defmacro/escapes) plus may-have-iface flag.
xal_iface_header_key(Src, FullH16) ->
    case (Src =:= nil orelse Src =:= []) of
        true -> {values, FullH16, true};
        false ->
            N = al_len(Src),
            {values, HdrH16, MayIf} = xal_iface_hdr_loop(Src, xal_skip_shebang(Src, N), N, 0, 0, 0, nil, nil),
            case (not al_truthy(MayIf)) of
                true -> {values, "", nil};
                false -> case (HdrH16 =:= nil orelse HdrH16 =:= []) of
                    true -> {values, FullH16, true};
                    false -> {values, HdrH16, true}
                end
            end
    end.

%% Probe HMAC-authenticated .xif interface files (using header-key to skip body-only edits and keeping hit bytes) and enqueue 'iface' jobs for misses.
% !caps: (!fs-ro !try)
xal_xif_collect_loop_with(OrigPaths, Paths, Hashes, Sizes, Idx, CompKey, CacheDir, CompilerBin, Secret, SrcMap, JobsRev, OutRev) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> {values, lists:reverse(JobsRev), lists:reverse(OutRev)};
        false ->
            P = al_car(Paths),
            H16 = al_car(Hashes),
            CachedSrc = case al_truthy(SrcMap) of
                true -> maps:get(Idx, SrcMap, nil);
                false -> nil
            end,
            Src = case al_truthy(CachedSrc) of
                true -> CachedSrc;
                false -> xal_read_matching_source(P, H16)
            end,
            {values, XifKey, MayIf} = xal_iface_header_key(Src, H16),
            case ((not (Src =:= nil orelse Src =:= [])) andalso (not al_truthy(MayIf))) of
                true ->
                    xal_xif_collect_loop_with(
                        al_cdr(OrigPaths),
                        al_cdr(Paths),
                        al_cdr(Hashes),
                        al_cdr(Sizes),
                        al_wrap((Idx + 1)),
                        CompKey,
                        CacheDir,
                        CompilerBin,
                        Secret,
                        SrcMap,
                        JobsRev,
                        [nil | OutRev]
                    );
                false ->
                    Xp = xal_xif_path(CacheDir, CompKey, XifKey),
                    Txt = xal_read_authentic(Secret, Xp),
                    case al_truthy(Txt) of
                        true ->
                            xal_xif_collect_loop_with(
                                al_cdr(OrigPaths),
                                al_cdr(Paths),
                                al_cdr(Hashes),
                                al_cdr(Sizes),
                                al_wrap((Idx + 1)),
                                CompKey,
                                CacheDir,
                                CompilerBin,
                                Secret,
                                SrcMap,
                                JobsRev,
                                [[hit | Txt] | OutRev]
                            );
                        false ->
                            Job = al_vec([
                                iface,
                                CompilerBin,
                                P,
                                nil,
                                al_vec([CacheDir, Idx, H16, al_car(OrigPaths)]),
                                Xp,
                                al_car(Sizes),
                                Secret
                            ]),
                            xal_xif_collect_loop_with(
                                al_cdr(OrigPaths),
                                al_cdr(Paths),
                                al_cdr(Hashes),
                                al_cdr(Sizes),
                                al_wrap((Idx + 1)),
                                CompKey,
                                CacheDir,
                                CompilerBin,
                                Secret,
                                SrcMap,
                                [Job | JobsRev],
                                [[miss | Xp] | OutRev]
                            )
                    end
            end
    end.

%% Probe HMAC-authenticated .xif interface files (skipping provably empty interfaces) and enqueue 'iface' jobs for misses.
% !caps: (!fs-ro !try)
xal_xif_collect_loop(OrigPaths, Paths, Hashes, Sizes, Idx, CompKey, CacheDir, CompilerBin, Secret, JobsRev, OutRev) ->
    xal_xif_collect_loop_with(
        OrigPaths,
        Paths,
        Hashes,
        Sizes,
        Idx,
        CompKey,
        CacheDir,
        CompilerBin,
        Secret,
        nil,
        JobsRev,
        OutRev
    ).

%% Authenticate and parse every unit's .xif interface file (reusing already-authenticated hit bytes) into an index->interface map.
% !caps: (!fs-ro !try)
xal_xif_load_all(Xps, Secret, Idx, Acc) ->
    case (Xps =:= nil orelse Xps =:= []) of
        true -> {values, Acc, nil};
        false ->
            Xp = al_car(Xps),
            case (Xp =:= nil orelse Xp =:= []) of
                true -> xal_xif_load_all(al_cdr(Xps), Secret, al_wrap((Idx + 1)), al_put(Acc, Idx, al_vec([nil, nil, nil])));
                false -> case ((is_list(Xp) andalso Xp =/= []) andalso (al_car(Xp) =:= hit)) of
                    true -> {values, Rec, Perr} = xal_xif_parse(al_cdr(Xp)),
                    case al_truthy(Perr) of
                        true -> {values, nil, (Perr ++ ": cached interface")};
                        false -> xal_xif_load_all(al_cdr(Xps), Secret, al_wrap((Idx + 1)), al_put(Acc, Idx, Rec))
                    end;
                    false -> Path = case (is_list(Xp) andalso Xp =/= []) of
                        true -> al_cdr(Xp);
                        false -> Xp
                    end,
                    Txt = xal_read_authentic(Secret, Path),
                    case (Txt =:= nil orelse Txt =:= []) of
                        true -> {values, nil, ("Cannot read module interface: " ++ Path)};
                        false ->
                            {values, Rec_1, Perr_1} = xal_xif_parse(Txt),
                            case al_truthy(Perr_1) of
                                true -> {values, nil, (Perr_1 ++ ": " ++ Path)};
                                false -> xal_xif_load_all(al_cdr(Xps), Secret, al_wrap((Idx + 1)), al_put(Acc, Idx, Rec_1))
                            end
                    end
                end
            end
    end.

%% Test whether `s` occurs in a list of strings (used to skip a generic struct/data's own type parameters).
% -spec xal_xif_str_in_list(string(), any()) -> boolean().
xal_xif_str_in_list(S, Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case (is_list(al_car(Xs)) andalso (S =:= al_car(Xs))) of
            true -> true;
            false -> xal_xif_str_in_list(S, al_cdr(Xs))
        end
    end.

%% Test whether trigger owner list `idxs` includes any sibling unit index other than `self`.
% -spec xal_xif_has_sib_idx(xal_intlist(), integer()) -> boolean().
xal_xif_has_sib_idx(Idxs, Self) ->
    case (Idxs =:= nil orelse Idxs =:= []) of
        true -> nil;
        false -> case (not (al_car(Idxs) =:= Self)) of
            true -> true;
            false -> xal_xif_has_sib_idx(al_cdr(Idxs), Self)
        end
    end.

%% Test whether any non-type-parameter symbol in `syms` triggers a sibling unit's metas in `tmap`.
% -spec xal_xif_syms_hit_sib(xal_strlist(), any(), integer(), #{string() => xal_intlist()}) -> boolean().
xal_xif_syms_hit_sib(Syms, Tparams, Self, Tmap) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> nil;
        false ->
            Tok = al_car(Syms),
            case ((not al_truthy(xal_xif_str_in_list(Tok, Tparams))) andalso
                al_truthy(xal_xif_has_sib_idx(xal_xif_trig_idxs(Tok, Tmap), Self))) of
                true -> true;
                false -> xal_xif_syms_hit_sib(al_cdr(Syms), Tparams, Self, Tmap)
            end
    end.

%% Find the byte index of the last `/` in `s` (or -1 when absent) to derive generated constructor names.
% -spec xal_xif_last_slash(string(), integer(), integer(), integer()) -> integer().
xal_xif_last_slash(S, I, N, Last) ->
    case (I >= N) of
        true -> Last;
        false ->
            xal_xif_last_slash(
                S,
                al_wrap((I + 1)),
                N,
                case (al_at(S, I) =:= 47) of
                    true -> I;
                    false -> Last
                end
            )
    end.

%% Derive the generated constructor name (`make-<s>` or `<mod>/make-<s>`) for struct name `nstr`.
% -spec xal_xif_struct_ctor_name(string()) -> string().
xal_xif_struct_ctor_name(Nstr) ->
    Sl = xal_xif_last_slash(Nstr, 0, al_len(Nstr), -1),
    case (Sl < 0) of
        true -> ("make-" ++ Nstr);
        false -> (al_sub(Nstr, 0, al_wrap((Sl + 1))) ++ "make-" ++ al_sub(Nstr, al_wrap((Sl + 1)), al_len(Nstr)))
    end.

%% Find the 2-arity constructor stub text for `ctor` in a unit's parsed XIF1 `S` records, or nil.
% -spec xal_xif_find_ctor2_stub(xal_veclist(), string()) -> any().
xal_xif_find_ctor2_stub(Sigs, Ctor) ->
    case (Sigs =:= nil orelse Sigs =:= []) of
        true -> nil;
        false ->
            Sg = al_car(Sigs),
            case ((al_at(Sg, 0) =:= Ctor) andalso (al_at(Sg, 1) =:= 2)) of
                true -> al_at(Sg, 2);
                false -> xal_xif_find_ctor2_stub(al_cdr(Sigs), Ctor)
            end
    end.

%% Detect a 1-field struct `(struct S (x T))` that phase 1 misparsed as 2 untyped fields because `T` is a sibling type:
%% its generated 2-arg constructor stub `(def make-s (x t) ...)` carries the candidate type name `t` as its 2nd param.
% -spec xal_xif_one_field_hit_sib(string(), xal_veclist(), any(), integer(), #{string() => xal_intlist()}) -> boolean().
xal_xif_one_field_hit_sib(Nstr, Sigs, Tparams, Self, Tmap) ->
    Stub = xal_xif_find_ctor2_stub(Sigs, xal_xif_struct_ctor_name(Nstr)),
    case (Stub =:= nil orelse Stub =:= []) of
        true -> nil;
        false ->
            R = al_try_parse_lisp(Stub),
            case (not (al_at(R, 0) =:= ok)) of
                true -> nil;
                false ->
                    Fs = al_at(R, 1),
                    F = case (is_list(Fs) andalso Fs =/= []) of
                        true -> al_car(Fs);
                        false -> nil
                    end,
                    Ps = case ((is_list(F) andalso F =/= []) andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F)))) of
                        true -> al_nth(2, F);
                        false -> nil
                    end,
                    P2 = case ((is_list(Ps) andalso Ps =/= []) andalso al_pairp(al_cdr(Ps))) of
                        true -> al_car(al_cdr(Ps));
                        false -> nil
                    end,
                    case (is_atom(P2) andalso (not (P2 =:= nil orelse P2 =:= []))) of
                        true ->
                            Tok = string:lowercase(al_str(P2)),
                            case (not al_truthy(xal_xif_str_in_list(Tok, Tparams))) of
                                true ->
                                    xal_xif_has_sib_idx(xal_xif_trig_idxs(Tok, Tmap), Self);
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Test whether one `__xa_struct_meta` or `__xa_data_meta` string references any sibling meta trigger in `tmap`.
% -spec xal_xif_sd_meta_needs_p(string(), xal_veclist(), integer(), #{string() => xal_intlist()}) -> boolean().
xal_xif_sd_meta_needs_p(M, Sigs, Self, Tmap) ->
    case al_truthy(string_eq_at(M, 0, "(__xa_struct_meta")) of
        true -> R = al_try_parse_lisp(M),
        case (not (al_at(R, 0) =:= ok)) of
            true -> true;
            false ->
                Fs = al_at(R, 1),
                F = case (is_list(Fs) andalso Fs =/= []) of
                    true -> al_car(Fs);
                    false -> nil
                end,
                Nstr = case ((is_list(F) andalso F =/= []) andalso al_pairp(al_cdr(F)) andalso is_list(al_nth(1, F))) of
                    true -> al_nth(1, F);
                    false -> ""
                end,
                Nf = case ((is_list(F) andalso F =/= []) andalso
                    al_pairp(al_cdr(al_cdr(F))) andalso
                    is_number(al_nth(2, F))) of
                    true -> al_nth(2, F);
                    false -> 0
                end,
                Ftypes = case ((is_list(F) andalso F =/= []) andalso al_pairp(al_cdr(al_cdr(al_cdr(F))))) of
                    true -> al_nth(3, F);
                    false -> nil
                end,
                Rawftypes = case ((is_list(F) andalso F =/= []) andalso al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F))))))) of
                    true -> al_nth(5, F);
                    false -> nil
                end,
                Tparams = case ((is_list(F) andalso F =/= []) andalso
                    al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F)))))))) of
                    true -> al_nth(6, F);
                    false -> nil
                end,
                case al_truthy(xal_xif_syms_hit_sib(xal_xif_syms_loop([Rawftypes], nil), Tparams, Self, Tmap)) of
                    true -> true;
                    false ->
                        case (Nf =:= 2) of
                            true ->
                                case (Ftypes =:= [0, 0]) of
                                    true ->
                                        case (Rawftypes =:= [0, 0]) of
                                            true ->
                                                xal_xif_one_field_hit_sib(Nstr, Sigs, Tparams, Self, Tmap);
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                end
        end;
        false -> case al_truthy(string_eq_at(M, 0, "(__xa_data_meta")) of
            true -> R_1 = al_try_parse_lisp(M),
            case (not (al_at(R_1, 0) =:= ok)) of
                true -> true;
                false ->
                    Fs_1 = al_at(R_1, 1),
                    F_1 = case (is_list(Fs_1) andalso Fs_1 =/= []) of
                        true -> al_car(Fs_1);
                        false -> nil
                    end,
                    Tparams_1 = case ((is_list(F_1) andalso F_1 =/= []) andalso
                        al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F_1))))))) of
                        true -> al_nth(5, F_1);
                        false -> nil
                    end,
                    Rawvars = case ((is_list(F_1) andalso F_1 =/= []) andalso
                        al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F_1)))))))) of
                        true -> al_nth(6, F_1);
                        false -> nil
                    end,
                    xal_xif_syms_hit_sib(xal_xif_syms_loop([Rawvars], nil), Tparams_1, Self, Tmap)
            end;
            false -> nil
        end
    end.

%% Scan a unit's phase-1 metas to decide whether any own struct/data meta depends on a sibling meta trigger.
% -spec xal_xif_sd_needs_refine_loop(xal_strlist(), xal_veclist(), integer(), #{string() => xal_intlist()}) -> boolean().
xal_xif_sd_needs_refine_loop(Metas, Sigs, Self, Tmap) ->
    case (Metas =:= nil orelse Metas =:= []) of
        true -> nil;
        false -> case al_truthy(xal_xif_sd_meta_needs_p(al_car(Metas), Sigs, Self, Tmap)) of
            true -> true;
            false -> xal_xif_sd_needs_refine_loop(al_cdr(Metas), Sigs, Self, Tmap)
        end
    end.

%% Gate interface phase 2: true only when unit `self` defines a struct/data whose field types mention a sibling trigger.
% -spec xal_xif_sd_needs_refine_p(integer(), list(), list()) -> boolean().
xal_xif_sd_needs_refine_p(Self, Rec, Ictx) ->
    xal_xif_sd_needs_refine_loop(al_at(Rec, 1), al_at(Rec, 2), Self, al_at(Ictx, 1)).

%% Plan interface phase 2: for each unit whose own struct/data metas reference a sibling trigger, reuse the cached
%% refined interface keyed by its header key + sibling meta items, or queue an 'iface job carrying the items.
%% Returns (values jobs plan) where plan is a list of (idx . ('hit . text)) / (idx . ('miss . path)).
% !caps: (!fs-ro !try)
xal_xif_refine_plan(Idx, Imap, Ictx, Sums, OrigPaths, Paths, Hashes, Sizes, CompKey, CacheDir, CompilerBin, Secret, SrcMap, Jobs, Plan) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> {values, lists:reverse(Jobs), lists:reverse(Plan)};
        false ->
            Rec = maps:get(Idx, Imap, nil),
            Sum = al_car(Sums),
            Items = case (al_truthy(Rec) andalso al_truthy(xal_xif_sd_needs_refine_p(Idx, Rec, Ictx))) of
                true -> xal_xif_meta_text_for(Idx, al_at(Sum, 5), al_at(Sum, 10), al_at(Sum, 6), Ictx);
                false -> ""
            end,
            case (al_len(Items) =:= 0) of
                true ->
                    xal_xif_refine_plan(
                        al_wrap((Idx + 1)),
                        Imap,
                        Ictx,
                        al_cdr(Sums),
                        al_cdr(OrigPaths),
                        al_cdr(Paths),
                        al_cdr(Hashes),
                        al_cdr(Sizes),
                        CompKey,
                        CacheDir,
                        CompilerBin,
                        Secret,
                        SrcMap,
                        Jobs,
                        Plan
                    );
                false ->
                    P = al_car(Paths),
                    H16 = al_car(Hashes),
                    CachedSrc = case al_truthy(SrcMap) of
                        true -> maps:get(Idx, SrcMap, nil);
                        false -> nil
                    end,
                    Src = case al_truthy(CachedSrc) of
                        true -> CachedSrc;
                        false -> xal_read_matching_source(P, H16)
                    end,
                    {values, Hkey, _May} = xal_iface_header_key(Src, H16),
                    Xp = xal_xif_path(CacheDir, CompKey, xal_hash16_multi(["xifr1", Hkey, Items])),
                    Txt = xal_read_authentic(Secret, Xp),
                    case al_truthy(Txt) of
                        true ->
                            xal_xif_refine_plan(
                                al_wrap((Idx + 1)),
                                Imap,
                                Ictx,
                                al_cdr(Sums),
                                al_cdr(OrigPaths),
                                al_cdr(Paths),
                                al_cdr(Hashes),
                                al_cdr(Sizes),
                                CompKey,
                                CacheDir,
                                CompilerBin,
                                Secret,
                                SrcMap,
                                Jobs,
                                [[Idx | [hit | Txt]] | Plan]
                            );
                        false ->
                            xal_xif_refine_plan(
                                al_wrap((Idx + 1)),
                                Imap,
                                Ictx,
                                al_cdr(Sums),
                                al_cdr(OrigPaths),
                                al_cdr(Paths),
                                al_cdr(Hashes),
                                al_cdr(Sizes),
                                CompKey,
                                CacheDir,
                                CompilerBin,
                                Secret,
                                SrcMap,
                                [al_vec([
                                    iface,
                                    CompilerBin,
                                    P,
                                    Items,
                                    al_vec([CacheDir, Idx, H16, al_car(OrigPaths)]),
                                    Xp,
                                    al_car(Sizes),
                                    Secret
                                ]) | Jobs],
                                [[Idx | [miss | Xp]] | Plan]
                            )
                    end
            end
    end.

%% Parse every planned refined interface (authenticating misses just written) into the index->interface map.
% !caps: (!fs-ro !try)
xal_xif_refine_load(Plan, Imap, Secret) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> {values, Imap, nil};
        false ->
            Idx = al_car(al_car(Plan)),
            Ent = al_cdr(al_car(Plan)),
            Txt = case (al_car(Ent) =:= hit) of
                true -> al_cdr(Ent);
                false -> xal_read_authentic(Secret, al_cdr(Ent))
            end,
            case (Txt =:= nil orelse Txt =:= []) of
                true -> {values, nil, ("Cannot read refined module interface: " ++ al_cdr(Ent))};
                false ->
                    {values, Rec, Perr} = xal_xif_parse(Txt),
                    case al_truthy(Perr) of
                        true -> {values, nil, (Perr ++ ": refined interface")};
                        false -> xal_xif_refine_load(al_cdr(Plan), al_put(Imap, Idx, Rec), Secret)
                    end
            end
    end.

%% Interface phase 2 (N-01/N-02): a unit's isolated interface parses its struct/data fields without sibling `type`
%% aliases or struct names, while its compile sees them; re-derive such interfaces with exactly the sibling metas
%% the unit's compile receives so dependents get the same raw-f64/raw-i64 layout and single-field arity.
% !caps: (!io !fs !exec !actors !try)
xal_xif_refine(Imap, Ictx, Sums, OrigPaths, Paths, Hashes, Sizes, CompKey, CacheDir, CompilerBin, Secret, SrcMap, Nw) ->
    {values, Jobs, Plan} = xal_xif_refine_plan(
        0,
        Imap,
        Ictx,
        Sums,
        OrigPaths,
        Paths,
        Hashes,
        Sizes,
        CompKey,
        CacheDir,
        CompilerBin,
        Secret,
        SrcMap,
        nil,
        nil
    ),
    case (Plan =:= nil orelse Plan =:= []) of
        true -> {values, Imap, nil};
        false ->
            Jerr = xal_run_compile_jobs(Jobs, Nw),
            case al_truthy(Jerr) of
                true -> {values, nil, Jerr};
                false -> xal_xif_refine_load(Plan, Imap, Secret)
            end
    end.

%% Ensure every module's interface exists (compile misses in parallel) and load them: (values imap err)
% !caps: (!io !fs !exec !actors !try)
% -spec xal_ensure_ifaces(xal_strlist(), xal_strlist(), xal_strlist(), xal_intlist(), string(), string(), string(), string(), integer()) -> any().
xal_ensure_ifaces(OrigPaths, Paths, Hashes, Sizes, CompKey, CacheDir, CompilerBin, Secret, Workers) ->
    {values, Jobs, Xps} = xal_xif_collect_loop(
        OrigPaths,
        Paths,
        Hashes,
        Sizes,
        0,
        CompKey,
        CacheDir,
        CompilerBin,
        Secret,
        nil,
        nil
    ),
    Jerr = xal_run_compile_jobs(Jobs, Workers),
    case al_truthy(Jerr) of
        true -> {values, nil, Jerr};
        false ->
            {values, Imap, Lerr} = xal_xif_load_all(Xps, Secret, 0, #{}),
            case al_truthy(Lerr) of
                true -> {values, nil, Lerr};
                false ->
                    Derr = xal_xif_dup_check(0, al_len(Xps), Imap, OrigPaths, #{}),
                    case al_truthy(Derr) of
                        true -> {values, nil, Derr};
                        false -> {values, Imap, nil}
                    end
            end
    end.

%% A struct/data type name may be defined by exactly one module: two modules
%% defining the same name with different layouts would silently share the type
%% tag and confuse every cross-module accessor. Modules that only USE a type
%% carry no meta for it, so they are unaffected.
%% Unescape the first double-quoted string literal in an XIF1 'M' metadata S-expression.
% -spec xal_xif_meta_name_loop(string(), integer(), integer(), integer(), xal_strlist()) -> any().
xal_xif_meta_name_loop(M, I, N, Start, Acc) ->
    case (I >= N) of
        true -> nil;
        false -> case (al_at(M, I) =:= 34) of
            true -> bytes_concat(lists:reverse([al_sub(M, Start, I) | Acc]));
            false -> case (al_at(M, I) =:= 92) of
                true -> case (al_wrap((I + 1)) >= N) of
                    true -> nil;
                    false ->
                        C = al_at(M, al_wrap((I + 1))),
                        Rep = case (C =:= 110) of
                            true -> "\n";
                            false -> case (C =:= 116) of
                                true -> "\t";
                                false -> case (C =:= 114) of
                                    true -> "\r";
                                    false -> case (C =:= 34) of
                                        true -> "\"";
                                        false -> case (C =:= 92) of
                                            true -> "\\";
                                            false -> al_sub(M, al_wrap((I + 1)), al_wrap((I + 2)))
                                        end
                                    end
                                end
                            end
                        end,
                        xal_xif_meta_name_loop(
                            M,
                            al_wrap((I + 2)),
                            N,
                            al_wrap((I + 2)),
                            [Rep | [al_sub(M, Start, I) | Acc]]
                        )
                end;
                false -> xal_xif_meta_name_loop(M, al_wrap((I + 1)), N, Start, Acc)
            end
        end
    end.

%% Extract the double-quoted struct/data type name from an XIF1 'M' metadata S-expression.
% -spec xal_xif_meta_name(string()) -> any().
xal_xif_meta_name(M) ->
    Q1 = string_find(M, "\"", 0),
    case (Q1 >= 0) of
        true -> xal_xif_meta_name_loop(M, al_wrap((Q1 + 1)), al_len(M), al_wrap((Q1 + 1)), nil);
        false -> nil
    end.

%% Check one unit's struct/data metadata entries against previously seen type owners to reject cross-file type collisions.
% -spec xal_xif_dup_metas(xal_strlist(), integer(), xal_strlist(), xal_intmap()) -> {any(), xal_intmap()}.
xal_xif_dup_metas(Ms, Idx, Paths, Seen) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> [nil | Seen];
        false ->
            Nm = xal_xif_meta_name(al_car(Ms)),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xal_xif_dup_metas(al_cdr(Ms), Idx, Paths, Seen);
                false ->
                    Prev = maps:get(Nm, Seen, nil),
                    case ((not (Prev =:= nil orelse Prev =:= [])) andalso (not (Prev =:= Idx))) of
                        true -> [("Link error: duplicate struct/data type " ++ Nm ++ " defined in both " ++ al_nth(Prev, Paths) ++ " and " ++ al_nth(Idx, Paths)) | Seen];
                        false -> xal_xif_dup_metas(al_cdr(Ms), Idx, Paths, al_put(Seen, Nm, Idx))
                    end
            end
    end.

%% Enforce that every struct/data type name across the manifest is defined by at most one module.
% -spec xal_xif_dup_check(integer(), integer(), xal_idxvecmap(), xal_strlist(), xal_intmap()) -> any().
xal_xif_dup_check(I, N, Imap, Paths, Seen) ->
    case (I >= N) of
        true -> nil;
        false ->
            R = xal_xif_dup_metas(al_at(maps:get(I, Imap, nil), 1), I, Paths, Seen),
            case al_truthy(al_car(R)) of
                true -> al_car(R);
                false -> xal_xif_dup_check(al_wrap((I + 1)), N, Imap, Paths, al_cdr(R))
            end
    end.

%% Index XIF1 trigger tokens to the list of unit indices that provide matching struct/data metadata.
% -spec xal_xif_index_trigs(xal_strlist(), integer(), #{string() => xal_intlist()}) -> #{string() => xal_intlist()}.
xal_xif_index_trigs(Trigs, Idx, Tmap) ->
    case (Trigs =:= nil orelse Trigs =:= []) of
        true -> Tmap;
        false ->
            xal_xif_index_trigs(
                al_cdr(Trigs),
                Idx,
                al_put(Tmap, al_car(Trigs), [Idx | al_map_get_or(Tmap, al_car(Trigs), nil)])
            )
    end.

%% Index XIF1 typed/unique function signatures by full name and by module prefix.
% -spec xal_xif_index_sigs(xal_veclist(), integer(), xal_vecmap(), #{string() => xal_strlist()}) -> list().
xal_xif_index_sigs(Sigs, Idx, Smap, Msmap) ->
    case (Sigs =:= nil orelse Sigs =:= []) of
        true -> al_vec([Smap, Msmap]);
        false ->
            Sg = al_car(Sigs),
            Nm = al_at(Sg, 0),
            Sl = string_find(Nm, "/", 0),
            Nms = case (Sl > 0) of
                true -> al_put(Msmap, al_sub(Nm, 0, Sl), [Nm | al_map_get_or(Msmap, al_sub(Nm, 0, Sl), nil)]);
                false -> Msmap
            end,
            xal_xif_index_sigs(
                al_cdr(Sigs),
                Idx,
                al_put(Smap, Nm, al_vec([Idx, al_at(Sg, 1), al_at(Sg, 2)])),
                Nms
            )
    end.

%% Build the cross-module trigger, signature, and module-prefix maps across all loaded XIF1 interfaces.
% -spec xal_xif_index_loop(integer(), integer(), xal_idxvecmap(), #{string() => xal_intlist()}, xal_vecmap(), #{string() => xal_strlist()}) -> list().
xal_xif_index_loop(I, N, Imap, Tmap, Smap, Msmap) ->
    case (I >= N) of
        true -> al_vec([Tmap, Smap, Msmap]);
        false ->
            Rec = maps:get(I, Imap, nil),
            Tm2 = xal_xif_index_trigs(al_at(Rec, 0), I, Tmap),
            Sm = xal_xif_index_sigs(al_at(Rec, 2), I, Smap, Msmap),
            xal_xif_index_loop(al_wrap((I + 1)), N, Imap, Tm2, al_at(Sm, 0), al_at(Sm, 1))
    end.

%% Interface context vec: 0:imap 1:trig-map 2:sig-map 3:module-prefix sig-name map 4:stdlib-override set
% -spec xal_xif_context(xal_idxvecmap(), integer(), xal_strset()) -> list().
xal_xif_context(Imap, N, Ovr) ->
    Ix = xal_xif_index_loop(0, N, Imap, #{}, #{}, #{}),
    al_vec([Imap, al_at(Ix, 0), al_at(Ix, 1), al_at(Ix, 2), Ovr]).

%% Lowercased user top-level definition names that shadow a stdlib export (`std` = gmap0 keys), so callers in
%% other units stop treating them as the read-only builtin borrows (`xif-ustd` items, U4).
% -spec xal_stdlib_overrides(xal_veclist(), xal_intmap(), xal_strset()) -> xal_strset().
xal_stdlib_overrides(Sums, Std, Acc) ->
    case (Sums =:= nil orelse Sums =:= []) of
        true -> Acc;
        false ->
            Tbin = al_at(al_car(Sums), 4),
            xal_stdlib_overrides(al_cdr(Sums), Std, xal_stdlib_overrides_bin(Tbin, 0, al_len(Tbin), Std, Acc))
    end.

%% Add every name of one packed `top-ord` table (u32-length name + u32 arity) that is also a stdlib export.
% -spec xal_stdlib_overrides_bin(string(), integer(), integer(), xal_intmap(), xal_strset()) -> xal_strset().
xal_stdlib_overrides_bin(Tbin, Pos, N, Std, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, Nm, P1} = xal_read_str_at(Tbin, Pos),
            Low = string:lowercase(Nm),
            xal_stdlib_overrides_bin(
                Tbin,
                al_wrap((P1 + 4)),
                N,
                Std,
                case maps:is_key(Low, Std) of
                    true -> al_put(Acc, Low, true);
                    false -> Acc
                end
            )
    end.

%% Arity map of generated/typed names so unqualified siblings resolve as externs
% -spec xal_xif_seed_gmap(xal_strlist(), xal_vecmap(), xal_intmap()) -> xal_intmap().
xal_xif_seed_gmap(Names, Smap, Gmap) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Gmap;
        false ->
            Nm = al_car(Names),
            xal_xif_seed_gmap(
                al_cdr(Names),
                Smap,
                case maps:is_key(Nm, Gmap) of
                    true -> Gmap;
                    false -> al_put(Gmap, Nm, al_at(maps:get(Nm, Smap, nil), 1))
                end
            )
    end.

%% Collect the set of signature names defined by the current unit so it never imports its own XIF stubs.
% -spec xal_xif_self_names(xal_veclist(), xal_strset()) -> xal_strset().
xal_xif_self_names(Sigs, Acc) ->
    case (Sigs =:= nil orelse Sigs =:= []) of
        true -> Acc;
        false -> xal_xif_self_names(al_cdr(Sigs), al_put(Acc, al_at(al_car(Sigs), 0), true))
    end.

%% Record all sibling unit indices (excluding self) triggered by a referenced symbol.
% -spec xal_xif_add_idxs(xal_intlist(), integer(), xal_idxset()) -> xal_idxset().
xal_xif_add_idxs(Idxs, Self, Mods) ->
    case (Idxs =:= nil orelse Idxs =:= []) of
        true -> Mods;
        false ->
            xal_xif_add_idxs(
                al_cdr(Idxs),
                Self,
                case (al_car(Idxs) =:= Self) of
                    true -> Mods;
                    false -> al_put(Mods, al_car(Idxs), true)
                end
            )
    end.

%% Record a referenced sibling XIF1 signature name when owned by a different unit.
% -spec xal_xif_add_sig(string(), integer(), xal_vecmap(), xal_strset()) -> xal_strset().
xal_xif_add_sig(Nm, Self, Smap, Sigs) ->
    Rec = maps:get(Nm, Smap, nil),
    case (al_truthy(Rec) andalso (not (al_at(Rec, 0) =:= Self))) of
        true -> al_put(Sigs, Nm, true);
        false -> Sigs
    end.

%% Record all sibling XIF1 signature names exported by an imported module.
% -spec xal_xif_add_sig_names(xal_strlist(), integer(), xal_vecmap(), xal_strset()) -> xal_strset().
xal_xif_add_sig_names(Names, Self, Smap, Sigs) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Sigs;
        false -> xal_xif_add_sig_names(al_cdr(Names), Self, Smap, xal_xif_add_sig(al_car(Names), Self, Smap, Sigs))
    end.

%% Look up unit indices triggered by `tok` (also matching the base type name when `tok` carries a `!` uniqueness prefix).
% -spec xal_xif_trig_idxs(string(), #{string() => xal_intlist()}) -> xal_intlist().
xal_xif_trig_idxs(Tok, Tmap) ->
    Hit = al_map_get_or(Tmap, Tok, nil),
    case ((Hit =:= nil orelse Hit =:= []) andalso (al_len(Tok) > 1) andalso (al_at(Tok, 0) =:= 33)) of
        true -> al_map_get_or(Tmap, al_sub(Tok, 1, al_len(Tok)), nil);
        false -> Hit
    end.

%% Scan a unit's external candidate tokens to find which sibling XIF1 metas and typed signatures it depends on.
% -spec xal_xif_scan_cands(string(), integer(), integer(), integer(), list(), xal_idxset(), xal_strset()) -> list().
xal_xif_scan_cands(Cbin, Pos, N, Self, Ictx, Mods, Sigs) ->
    case (Pos >= N) of
        true -> al_vec([Mods, Sigs]);
        false ->
            {values, Tok, Np} = xal_read_str_at(Cbin, Pos),
            xal_xif_scan_cands(
                Cbin,
                Np,
                N,
                Self,
                Ictx,
                xal_xif_add_idxs(xal_xif_trig_idxs(Tok, al_at(Ictx, 1)), Self, Mods),
                xal_xif_add_sig(Tok, Self, al_at(Ictx, 2), Sigs)
            )
    end.

%% Scan locally-defined symbol tokens against the XIF1 trigger map only so sibling type/struct/data metas stay visible.
% -spec xal_xif_scan_meta_trigs(string(), integer(), integer(), integer(), #{string() => xal_intlist()}, xal_idxset()) -> xal_idxset().
xal_xif_scan_meta_trigs(Pbin, Pos, N, Self, Tmap, Mods) ->
    case (Pos >= N) of
        true -> Mods;
        false ->
            {values, Tok, Np} = xal_read_str_at(Pbin, Pos),
            xal_xif_scan_meta_trigs(
                Pbin,
                Np,
                N,
                Self,
                Tmap,
                xal_xif_add_idxs(xal_xif_trig_idxs(Tok, Tmap), Self, Mods)
            )
    end.

%% Scan a unit's imported module names to include their 'mod:<m>' metadata triggers and exported XIF1 signatures.
% -spec xal_xif_scan_imports(string(), integer(), integer(), integer(), list(), xal_idxset(), xal_strset()) -> list().
xal_xif_scan_imports(Ibin, Pos, N, Self, Ictx, Mods, Sigs) ->
    case (Pos >= N) of
        true -> al_vec([Mods, Sigs]);
        false ->
            {values, M, Np} = xal_read_str_at(Ibin, Pos),
            xal_xif_scan_imports(
                Ibin,
                Np,
                N,
                Self,
                Ictx,
                xal_xif_add_idxs(al_map_get_or(al_at(Ictx, 1), ("mod:" ++ M), nil), Self, Mods),
                xal_xif_add_sig_names(al_map_get_or(al_at(Ictx, 3), M, nil), Self, al_at(Ictx, 2), Sigs)
            )
    end.

%% Format all referenced sibling units' metadata S-expressions into (xif-meta ...) entries.
% -spec xal_xif_meta_items(xal_intlist(), xal_idxvecmap(), xal_strlist()) -> xal_strlist().
xal_xif_meta_items(Idxs, Imap, Acc) ->
    case (Idxs =:= nil orelse Idxs =:= []) of
        true -> Acc;
        false ->
            xal_xif_meta_items(
                al_cdr(Idxs),
                Imap,
                xal_xif_meta_items_one(al_at(maps:get(al_car(Idxs), Imap, nil), 1), Acc)
            )
    end.

%% Wrap each raw metadata S-expression from one sibling unit in an '(xif-meta ...)' form.
% -spec xal_xif_meta_items_one(xal_strlist(), xal_strlist()) -> xal_strlist().
xal_xif_meta_items_one(Metas, Acc) ->
    case (Metas =:= nil orelse Metas =:= []) of
        true -> Acc;
        false -> xal_xif_meta_items_one(al_cdr(Metas), [("(xif-meta " ++ al_car(Metas) ++ ")\n") | Acc])
    end.

%% Format sorted referenced sibling signatures into '(xif-sig "<name>" <arity> <stub>)' entries with escaped string literals.
% -spec xal_xif_sig_items(xal_strlist(), xal_vecmap(), xal_strlist()) -> xal_strlist().
xal_xif_sig_items(Names, Smap, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            R = maps:get(al_car(Names), Smap, nil),
            xal_xif_sig_items(
                al_cdr(Names),
                Smap,
                [bytes_concat(["(xif-sig ", format_sexp(al_car(Names)), " ", al_str(al_at(R, 1)), " ", al_at(R, 2), ")\n"]) | Acc]
            )
    end.

%% Pair each fixnum unit index with a dummy value so xal-sort-by-car-fx can sort indices.
% -spec xal_xif_pairs(xal_intlist(), list(xal_intpair())) -> list(xal_intpair()).
xal_xif_pairs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xal_xif_pairs(al_cdr(Xs), [[al_car(Xs) | 0] | Acc])
    end.

%% Extract the sorted fixnum unit indices back out of dummy-paired tuples.
% -spec xal_xif_cars(list({A, B}), list(A)) -> list(A).
xal_xif_cars(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xal_xif_cars(al_cdr(Xs), [al_car(al_car(Xs)) | Acc])
    end.

%% Sort a list of unit indices ascending for deterministic XIF1 metadata ordering and cache keys.
% -spec xal_xif_sort_fx(xal_intlist()) -> xal_intlist().
xal_xif_sort_fx(Xs) ->
    xal_xif_cars(xal_sort_by_car_fx(xal_xif_pairs(Xs, nil)), nil).

%% Lowercased symbol tokens of one XIF S-expression payload (strings and numbers ignored; nil if unparsable).
% -spec xal_xif_text_syms(string()) -> xal_strlist().
xal_xif_text_syms(Txt) ->
    R = al_try_parse_lisp(Txt),
    case (al_at(R, 0) =:= ok) of
        true -> xal_xif_syms_loop([al_at(R, 1)], nil);
        false -> nil
    end.

%% Explicit-stack walk collecting the lowercased names of every non-nil symbol in a parsed S-expression.
% -spec xal_xif_syms_loop(any(), xal_strlist()) -> xal_strlist().
xal_xif_syms_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            case (is_list(X) andalso X =/= []) of
                true -> xal_xif_syms_loop([al_car(X) | [al_cdr(X) | al_cdr(Stk)]], Acc);
                false -> case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
                    true -> xal_xif_syms_loop(al_cdr(Stk), [string:lowercase(al_str(X)) | Acc]);
                    false -> xal_xif_syms_loop(al_cdr(Stk), Acc)
                end
            end
    end.

%% Seed the transitive meta closure with the stub text of every pulled sibling signature and the metas of
%% every sibling unit a direct trigger already pulled.
% -spec xal_xif_closure_seed(xal_strlist(), xal_vecmap(), xal_intlist(), xal_idxvecmap(), xal_strlist()) -> xal_strlist().
xal_xif_closure_seed(Snames, Smap, Idxs, Imap, Acc) ->
    case (not (Snames =:= nil orelse Snames =:= [])) of
        true -> xal_xif_closure_seed(
            al_cdr(Snames),
            Smap,
            Idxs,
            Imap,
            [al_at(maps:get(al_car(Snames), Smap, nil), 2) | Acc]
        );
        false -> case (not (Idxs =:= nil orelse Idxs =:= [])) of
            true -> xal_xif_closure_seed(
                nil,
                Smap,
                al_cdr(Idxs),
                Imap,
                (al_at(maps:get(al_car(Idxs), Imap, nil), 1) ++ Acc)
            );
            false -> Acc
        end
    end.

%% Pull each not-yet-pulled sibling unit (never self) providing a trigger, queueing its metas; returns (mods . texts).
% -spec xal_xif_closure_idxs(xal_intlist(), integer(), xal_idxvecmap(), xal_idxset(), xal_strlist()) -> any().
xal_xif_closure_idxs(Idxs, Self, Imap, Mods, Texts) ->
    case (Idxs =:= nil orelse Idxs =:= []) of
        true -> [Mods | Texts];
        false -> case ((al_car(Idxs) =:= Self) orelse maps:is_key(al_car(Idxs), Mods)) of
            true -> xal_xif_closure_idxs(al_cdr(Idxs), Self, Imap, Mods, Texts);
            false -> xal_xif_closure_idxs(
                al_cdr(Idxs),
                Self,
                Imap,
                al_put(Mods, al_car(Idxs), true),
                (al_at(maps:get(al_car(Idxs), Imap, nil), 1) ++ Texts)
            )
        end
    end.

%% Resolve every symbol token against the trigger map, pulling the units that define them; returns (mods . texts).
% -spec xal_xif_closure_add(xal_strlist(), integer(), list(), xal_idxset(), xal_strlist()) -> any().
xal_xif_closure_add(Toks, Self, Ictx, Mods, Texts) ->
    case (Toks =:= nil orelse Toks =:= []) of
        true -> [Mods | Texts];
        false ->
            R = xal_xif_closure_idxs(
                xal_xif_trig_idxs(al_car(Toks), al_at(Ictx, 1)),
                Self,
                al_at(Ictx, 0),
                Mods,
                Texts
            ),
            xal_xif_closure_add(al_cdr(Toks), Self, Ictx, al_car(R), al_cdr(R))
    end.

%% Worklist closure: a type alias, struct, or data name mentioned by a pulled stub or meta pulls its defining
%% unit's metas too, so a `!T` alias defined in a third unit still expands in the caller's stubs (U7).
% -spec xal_xif_meta_closure(xal_strlist(), integer(), list(), xal_idxset()) -> xal_idxset().
xal_xif_meta_closure(Texts, Self, Ictx, Mods) ->
    case (Texts =:= nil orelse Texts =:= []) of
        true -> Mods;
        false ->
            R = xal_xif_closure_add(xal_xif_text_syms(al_car(Texts)), Self, Ictx, Mods, al_cdr(Texts)),
            xal_xif_meta_closure(al_cdr(R), Self, Ictx, al_car(R))
    end.

%% Collect the caller's external references that some user unit defines over a stdlib export (U4).
% -spec xal_xif_ustd_scan(string(), integer(), integer(), xal_strset(), xal_strset()) -> xal_strset().
xal_xif_ustd_scan(Cbin, Pos, N, Ovr, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, Tok, Np} = xal_read_str_at(Cbin, Pos),
            xal_xif_ustd_scan(
                Cbin,
                Np,
                N,
                Ovr,
                case maps:is_key(string:lowercase(Tok), Ovr) of
                    true -> al_put(Acc, Tok, true);
                    false -> Acc
                end
            )
    end.

%% Format `(xif-ustd "<name>")` items: the named stdlib function is a sibling unit's user definition.
% -spec xal_xif_ustd_items(xal_strlist(), xal_strlist()) -> xal_strlist().
xal_xif_ustd_items(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            xal_xif_ustd_items(
                al_cdr(Names),
                [bytes_concat(["(xif-ustd ", format_sexp(al_car(Names)), ")\n"]) | Acc]
            )
    end.

%% Sibling units whose metas module `self` pulls (direct triggers from external and locally-pruned tokens, imports, and
%% the transitive meta closure) plus the sorted sibling signature names it references: `(vec mods snames)`.
% -spec xal_xif_mods_for(integer(), string(), string(), string(), list()) -> list().
xal_xif_mods_for(Self, Cbin, Pbin, Ibin, Ictx) ->
    R1 = xal_xif_scan_cands(Cbin, 0, al_len(Cbin), Self, Ictx, #{}, #{}),
    M1 = case (al_len(Pbin) =:= 0) of
        true -> al_at(R1, 0);
        false -> xal_xif_scan_meta_trigs(Pbin, 0, al_len(Pbin), Self, al_at(Ictx, 1), al_at(R1, 0))
    end,
    R2 = case (al_len(Ibin) =:= 0) of
        true -> al_vec([M1, al_at(R1, 1)]);
        false -> xal_xif_scan_imports(Ibin, 0, al_len(Ibin), Self, Ictx, M1, al_at(R1, 1))
    end,
    Snames = xal_sort_str_list(maps:keys(al_at(R2, 1))),
    Seed = xal_xif_closure_seed(Snames, al_at(Ictx, 2), maps:keys(al_at(R2, 0)), al_at(Ictx, 0), nil),
    al_vec([xal_xif_meta_closure(Seed, Self, Ictx, al_at(R2, 0)), Snames]).

%% Only the `(xif-meta ...)` items module `self`'s compile receives (or "" when none), the input of interface phase 2.
% -spec xal_xif_meta_text_for(integer(), string(), string(), string(), list()) -> string().
xal_xif_meta_text_for(Self, Cbin, Pbin, Ibin, Ictx) ->
    Mods = al_at(xal_xif_mods_for(Self, Cbin, Pbin, Ibin, Ictx), 0),
    case (xal_list_len(maps:keys(Mods)) =:= 0) of
        true -> "";
        false -> bytes_concat(["(" | (lists:reverse(xal_xif_meta_items(xal_xif_sort_fx(maps:keys(Mods)), al_at(Ictx, 0), nil)) ++ [")\n"])])
    end.

%% Interface item text for module `self` (or "" when it references no sibling interface names)
% -spec xal_xif_text_for(integer(), string(), string(), string(), list()) -> string().
xal_xif_text_for(Self, Cbin, Pbin, Ibin, Ictx) ->
    Ms = xal_xif_mods_for(Self, Cbin, Pbin, Ibin, Ictx),
    Mods = al_at(Ms, 0),
    Snames = al_at(Ms, 1),
    Ustd = xal_xif_ustd_scan(Cbin, 0, al_len(Cbin), al_at(Ictx, 4), #{}),
    case ((xal_list_len(maps:keys(Mods)) =:= 0) andalso
        (Snames =:= nil orelse Snames =:= []) andalso
        (xal_list_len(maps:keys(Ustd)) =:= 0)) of
        true -> "";
        false ->
            Midx = xal_xif_sort_fx(maps:keys(Mods)),
            MItems = xal_xif_meta_items(Midx, al_at(Ictx, 0), nil),
            SItems = xal_xif_sig_items(Snames, al_at(Ictx, 2), nil),
            UItems = xal_xif_ustd_items(xal_sort_str_list(maps:keys(Ustd)), nil),
            bytes_concat(["(" | (lists:reverse(MItems) ++ (lists:reverse(SItems) ++ (lists:reverse(UItems) ++ [")\n"])))])
    end.

%% Drop extern entries shadowed by a unit's own XIF1-declared generated or typed definitions.
% -spec xal_xif_drop_self(list({string(), V}), xal_strset(), list({string(), V})) -> list({string(), V}).
xal_xif_drop_self(Exts, SelfNames, Acc) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xal_xif_drop_self(
                al_cdr(Exts),
                SelfNames,
                case maps:is_key(al_car(al_car(Exts)), SelfNames) of
                    true -> Acc;
                    false -> [al_car(Exts) | Acc]
                end
            )
    end.

%% Combine per-unit structural declaration hashes into one manifest-wide hash for cache coherence.
% -spec xal_collect_global_decls_h16(xal_veclist(), boolean(), xal_strlist()) -> string().
xal_collect_global_decls_h16(Sums, HasAny, Acc) ->
    case (Sums =:= nil orelse Sums =:= []) of
        true ->
            case al_truthy(HasAny) of
                true -> xal_hash16_multi(lists:reverse(Acc));
                false -> ""
            end;
        false ->
            Dbin = al_at(al_car(Sums), 7),
            xal_collect_global_decls_h16(
                al_cdr(Sums),
                case HasAny of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (al_len(Dbin) > 0)
                end,
                [Dbin | Acc]
            )
    end.

%% Fold an ASCII uppercase byte to lowercase during fast defmacro prescanning.
% -spec xal_mac_tolower(integer()) -> integer().
xal_mac_tolower(C) ->
    case ((C >= 65) andalso (C =< 90)) of
        true -> al_wrap((C + 32));
        false -> C
    end.

%% Check whether a byte terminates a Lisp symbol token during defmacro prescanning.
% -spec xal_mac_delim_p(integer()) -> boolean().
xal_mac_delim_p(C) ->
    ((C =< 32) orelse
        (C =:= 40) orelse
        (C =:= 41) orelse
        (C =:= 59) orelse
        (C =:= 34) orelse
        (C =:= 39) orelse
        (C =:= 44) orelse
        (C =:= 96)).

%% Skip from ';' to the end of the line during defmacro prescanning using vectorized byte search.
% -spec xal_mac_skip_cmt(string(), integer(), integer()) -> integer().
xal_mac_skip_cmt(S, I, N) ->
    Nl = bytes_find_byte(S, I, 10),
    case (Nl < 0) of
        true -> N;
        false -> Nl
    end.

%% Skip a double-quoted string literal (respecting backslash escapes) during defmacro prescanning.
% -spec xal_mac_skip_str(string(), integer(), integer()) -> integer().
xal_mac_skip_str(S, I, N) ->
    case (I >= N) of
        true -> N;
        false ->
            C = al_at(S, I),
            case (C =:= 34) of
                true -> al_wrap((I + 1));
                false -> case ((C =:= 92) andalso (al_wrap((I + 1)) < N)) of
                    true -> xal_mac_skip_str(S, al_wrap((I + 2)), N);
                    false -> xal_mac_skip_str(S, al_wrap((I + 1)), N)
                end
            end
    end.

%% Test whether index i begins a delimiter-terminated case-insensitive 'defmacro' keyword.
% -spec xal_mac_match_at_p(string(), integer(), integer()) -> boolean().
xal_mac_match_at_p(S, I, N) ->
    case (al_wrap((I + 8)) =< N) of
        true ->
            case (xal_mac_tolower(al_at(S, I)) =:= 100) of
                true ->
                    case (xal_mac_tolower(al_at(S, al_wrap((I + 1)))) =:= 101) of
                        true ->
                            case (xal_mac_tolower(al_at(S, al_wrap((I + 2)))) =:= 102) of
                                true ->
                                    case (xal_mac_tolower(al_at(S, al_wrap((I + 3)))) =:= 109) of
                                        true ->
                                            case (xal_mac_tolower(al_at(S, al_wrap((I + 4)))) =:= 97) of
                                                true ->
                                                    case (xal_mac_tolower(al_at(S, al_wrap((I + 5)))) =:= 99) of
                                                        true ->
                                                            case (xal_mac_tolower(al_at(S, al_wrap((I + 6)))) =:= 114) of
                                                                true ->
                                                                    case (xal_mac_tolower(al_at(S, al_wrap((I + 7)))) =:= 111) of
                                                                        true ->
                                                                            case (al_wrap((I + 8)) =:= N) of
                                                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                _ ->
                                                                                    xal_mac_delim_p(al_at(S, al_wrap((I + 8))))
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
            end;
        false -> nil
    end.

%% Decode a backslash escape inside a '|...|' escaped symbol during defmacro prescanning.
% -spec xal_mac_bar_unesc(integer()) -> integer().
xal_mac_bar_unesc(C) ->
    case (C =:= 110) of
        true -> 10;
        false -> case (C =:= 116) of
            true -> 9;
            false -> case (C =:= 114) of
                true -> 13;
                false -> case (C =:= 34) of
                    true -> 34;
                    false -> case (C =:= 92) of
                        true -> 92;
                        false -> C
                    end
                end
            end
        end
    end.

%% Return the expected lowercase ASCII byte at offset pos of 'defmacro'.
% -spec xal_mac_defmacro_byte(integer()) -> integer().
xal_mac_defmacro_byte(Pos) ->
    case (Pos =:= 0) of
        true -> 100;
        false -> case (Pos =:= 1) of
            true -> 101;
            false -> case (Pos =:= 2) of
                true -> 102;
                false -> case (Pos =:= 3) of
                    true -> 109;
                    false -> case (Pos =:= 4) of
                        true -> 97;
                        false -> case (Pos =:= 5) of
                            true -> 99;
                            false -> case (Pos =:= 6) of
                                true -> 114;
                                false -> case (Pos =:= 7) of
                                    true -> 111;
                                    false -> -1
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Scan a '|...|' escaped symbol token to test whether its unescaped spelling is 'defmacro'.
% -spec xal_mac_scan_bar(string(), integer(), integer(), integer(), boolean()) -> {boolean(), integer()}.
xal_mac_scan_bar(S, Idx, N, Pos, Ok) ->
    case (Idx >= N) of
        true -> [nil | N];
        false ->
            C = al_at(S, Idx),
            case (C =:= 124) of
                true -> [case al_truthy(Ok) of true -> (Pos =:= 8); false -> nil end | al_wrap((Idx + 1))];
                false -> case (C =:= 92) of
                    true -> case (al_wrap((Idx + 1)) >= N) of
                        true -> [nil | N];
                        false ->
                            Uc = xal_mac_bar_unesc(al_at(S, al_wrap((Idx + 1)))),
                            Nok = case al_truthy(Ok) of
                                true ->
                                    ((Pos < 8) andalso (xal_mac_tolower(Uc) =:= xal_mac_defmacro_byte(Pos)));
                                false -> nil
                            end,
                            xal_mac_scan_bar(S, al_wrap((Idx + 2)), N, al_wrap((Pos + 1)), Nok)
                    end;
                    false -> Nok_1 = case al_truthy(Ok) of
                        true ->
                            ((Pos < 8) andalso (xal_mac_tolower(C) =:= xal_mac_defmacro_byte(Pos)));
                        false -> nil
                    end,
                    xal_mac_scan_bar(S, al_wrap((Idx + 1)), N, al_wrap((Pos + 1)), Nok_1)
                end
            end
    end.

%% Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro.
% -spec xal_may_have_defmacro_loop(string(), integer(), integer(), boolean()) -> boolean().
xal_may_have_defmacro_loop(S, I, N, PrevDelim) ->
    case (I >= N) of
        true -> nil;
        false ->
            C = al_at(S, I),
            case (C =:= 59) of
                true -> xal_may_have_defmacro_loop(S, xal_mac_skip_cmt(S, al_wrap((I + 1)), N), N, true);
                false -> case (C =:= 34) of
                    true -> xal_may_have_defmacro_loop(S, xal_mac_skip_str(S, al_wrap((I + 1)), N), N, true);
                    false -> case (al_truthy(PrevDelim) andalso (C =:= 124)) of
                        true -> Res = xal_mac_scan_bar(S, al_wrap((I + 1)), N, 0, true),
                        case al_truthy(al_car(Res)) of
                            true -> true;
                            false -> xal_may_have_defmacro_loop(S, al_cdr(Res), N, true)
                        end;
                        false -> case al_truthy(xal_mac_delim_p(C)) of
                            true -> xal_may_have_defmacro_loop(S, al_wrap((I + 1)), N, true);
                            false -> case (al_truthy(PrevDelim) andalso al_truthy(xal_mac_match_at_p(S, I, N))) of
                                true -> true;
                                false -> xal_may_have_defmacro_loop(S, al_wrap((I + 1)), N, nil)
                            end
                        end
                    end
                end
            end
    end.

%% Fast prescan deciding whether a source unit may declare a defmacro requiring cross-file macro expansion.
% -spec xal_may_have_defmacro_p(any()) -> boolean().
xal_may_have_defmacro_p(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> nil;
        false ->
            N = al_len(S),
            xal_may_have_defmacro_loop(S, xal_skip_shebang(S, N), N, true)
    end.

%% Check all TOCTOU-verified manifest sources (reusing in-memory src-map when present) to see if any unit contains a defmacro.
% !caps: (!fs-ro !try)
xal_any_has_defmacro_loop_with(Fstats, SrcMap) ->
    case (Fstats =:= nil orelse Fstats =:= []) of
        true -> {values, nil, nil};
        false ->
            Fs = al_car(Fstats),
            Idx = al_at(Fs, 0),
            P = al_at(Fs, 1),
            H16 = al_at(Fs, 4),
            Cached = case al_truthy(SrcMap) of
                true -> maps:get(Idx, SrcMap, nil);
                false -> nil
            end,
            Src = case al_truthy(Cached) of
                true -> Cached;
                false -> xal_read_matching_source(P, H16)
            end,
            case (Src =:= nil orelse Src =:= []) of
                true -> {values, nil, ("Source changed during XAO build: " ++ P)};
                false -> case al_truthy(xal_may_have_defmacro_p(Src)) of
                    true -> {values, true, nil};
                    false -> xal_any_has_defmacro_loop_with(al_cdr(Fstats), SrcMap)
                end
            end
    end.

%% Check all TOCTOU-verified manifest sources to see if any unit contains a defmacro.
% !caps: (!fs-ro !try)
xal_any_has_defmacro_loop(Fstats) ->
    xal_any_has_defmacro_loop_with(Fstats, nil).

%% Serialize all manifest unit sources as quoted S-expression strings while retaining raw sources and precomputed SHA-256 digests.
% !caps: (!fs-ro !try)
% -spec xal_package_unit_srcs_loop(xal_veclist(), xal_strlist(), xal_strlist(), xal_strlist()) -> any().
xal_package_unit_srcs_loop(Fstats, Acc, ShasRev, SrcsRev) ->
    case (Fstats =:= nil orelse Fstats =:= []) of
        true -> {values, bytes_concat(lists:reverse(Acc)), lists:reverse(ShasRev), lists:reverse(SrcsRev), nil};
        false ->
            Fs = al_car(Fstats),
            P = al_at(Fs, 1),
            H16 = al_at(Fs, 4),
            Src = xal_read_matching_source(P, H16),
            case (Src =:= nil orelse Src =:= []) of
                true -> {values, nil, nil, nil, ("Source changed during XAO build: " ++ P)};
                false ->
                    xal_package_unit_srcs_loop(
                        al_cdr(Fstats),
                        ["\n" | [format_sexp(Src) | Acc]],
                        [H16 | ShasRev],
                        [Src | SrcsRev]
                    )
            end
    end.

%% Extract all lowercase macro names defined inside parsed XAO macro prelude items, returning nil on non-standard items.
xal_prelude_macro_names_loop(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            It = al_car(Items),
            case ((is_list(It) andalso It =/= []) andalso is_atom(al_car(It))) of
                true ->
                    Tag = string:lowercase(al_str(al_car(It))),
                    case ((Tag =:= "xao-pre-item") andalso
                        al_pairp(al_cdr(It)) andalso
                        al_pairp(al_cdr(al_cdr(It))) andalso
                        al_null(al_cdr(al_cdr(al_cdr(It))))) of
                        true -> Form = al_nth(2, It),
                        case ((is_list(Form) andalso Form =/= []) andalso
                            is_atom(al_car(Form)) andalso
                            (string:lowercase(al_str(al_car(Form))) =:= "defmacro") andalso
                            al_pairp(al_cdr(Form)) andalso
                            is_atom(al_nth(1, Form))) of
                            true ->
                                xal_prelude_macro_names_loop(
                                    al_cdr(Items),
                                    al_put(Acc, string:lowercase(al_str(al_nth(1, Form))), true)
                                );
                            false -> xal_prelude_macro_names_loop(al_cdr(Items), Acc)
                        end;
                        false -> case (Tag =:= "xao-pre-alias") of
                            true -> xal_prelude_macro_names_loop(al_cdr(Items), Acc);
                            false -> nil
                        end
                    end;
                false -> nil
            end
    end.

%% Parse cached macro prelude text into a lowercase macro-name set, or return nil to force conservative full expansion.
% !caps: !try
xal_prelude_macro_names(PreTxt) ->
    Pr = xal_dup_parse(PreTxt),
    case al_truthy(al_car(Pr)) of
        true -> xal_prelude_macro_names_loop(al_cdr(Pr), #{});
        false -> nil
    end.

%% Conservatively scan a unit's source for defmacro/module/import/__xam_*/escapes/control bytes or any macro name in pmset.
xal_unit_needs_mexp_loop(S, I, N, Pmset) ->
    case (I >= N) of
        true -> nil;
        false ->
            C = al_at(S, I),
            case ((C =:= 32) orelse (C =:= 10) orelse (C =:= 9) orelse (C =:= 13)) of
                true -> xal_unit_needs_mexp_loop(S, bytes_skip_ws(S, al_wrap((I + 1))), N, Pmset);
                false -> case (C < 32) of
                    true -> true;
                    false -> case (C =:= 59) of
                        true -> xal_unit_needs_mexp_loop(S, xal_mac_skip_cmt(S, al_wrap((I + 1)), N), N, Pmset);
                        false -> case (C =:= 34) of
                            true -> xal_unit_needs_mexp_loop(S, xal_mac_skip_str(S, al_wrap((I + 1)), N), N, Pmset);
                            false -> case ((C =:= 124) orelse (C =:= 92)) of
                                true -> true;
                                false -> case al_truthy(xal_prescan_delim_p(C)) of
                                    true -> xal_unit_needs_mexp_loop(S, al_wrap((I + 1)), N, Pmset);
                                    false -> E = xal_prescan_atom_end(S, I, N),
                                    case ((E < N) andalso
                                        ((al_at(S, E) =:= 124) orelse
                                            (al_at(S, E) =:= 92) orelse
                                            ((al_at(S, E) < 32) andalso
                                                (not ((al_at(S, E) =:= 9) orelse (al_at(S, E) =:= 10) orelse (al_at(S, E) =:= 13)))))) of
                                        true -> true;
                                        false ->
                                            Tok = string:lowercase(al_sub(S, I, E)),
                                            Tl = al_len(Tok),
                                            case ((Tok =:= "defmacro") orelse (Tok =:= "module") orelse (Tok =:= "import")) of
                                                true -> true;
                                                false -> case ((Tl >= 6) andalso al_truthy(string_eq_at(Tok, 0, "__xam_"))) of
                                                    true -> true;
                                                    false -> case maps:is_key(Tok, Pmset) of
                                                        true -> true;
                                                        false -> xal_unit_needs_mexp_loop(S, E, N, Pmset)
                                                    end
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

%% Return true if a unit may require xa-xao-expand-unit against prelude macro set pmset (nil pmset forces conservative true).
xal_unit_needs_mexp_p(Src, Pmset) ->
    case ((Pmset =:= nil orelse Pmset =:= []) orelse (Src =:= nil orelse Src =:= [])) of
        true -> true;
        false ->
            N = al_len(Src),
            xal_unit_needs_mexp_loop(Src, xal_skip_shebang(Src, N), N, Pmset)
    end.

%% Compute the content-addressed cache path ('xme_<sha256>.xme') for one macro-expanded unit.
% -spec xal_xme_path(string(), string(), integer(), string(), string()) -> string().
xal_xme_path(CacheDir, CompKey, Idx, SrcSha, PreSha) ->
    xal_path_join(
        CacheDir,
        ("xme_" ++ xal_sha256_multi_hex([CompKey, "xme2", al_str(Idx), SrcSha, PreSha]) ++ ".xme")
    ).

%% Probe HMAC-authenticated .xme expanded units (skipping provably no-op units) and enqueue parallel 'mexp' jobs for misses.
% !caps: (!fs-ro !try)
% -spec xal_xme_collect_loop(xal_veclist(), xal_strlist(), xal_strlist(), any(), string(), string(), string(), string(), string(), string(), xal_strset(), xal_veclist(), list()) -> any().
xal_xme_collect_loop(Fstats, SrcShas, Srcs, Pmset, PrePath, PreSha, CompKey, CacheDir, CompilerBin, Secret, Queued, JobsRev, EntriesRev) ->
    case (Fstats =:= nil orelse Fstats =:= []) of
        true -> {values, lists:reverse(JobsRev), lists:reverse(EntriesRev)};
        false ->
            Fs = al_car(Fstats),
            Idx = al_at(Fs, 0),
            P = al_at(Fs, 1),
            Sz = al_at(Fs, 2),
            H16 = al_at(Fs, 4),
            SrcSha = al_car(SrcShas),
            Src = al_car(Srcs),
            case (not al_truthy(xal_unit_needs_mexp_p(Src, Pmset))) of
                true ->
                    xal_xme_collect_loop(
                        al_cdr(Fstats),
                        al_cdr(SrcShas),
                        al_cdr(Srcs),
                        Pmset,
                        PrePath,
                        PreSha,
                        CompKey,
                        CacheDir,
                        CompilerBin,
                        Secret,
                        Queued,
                        JobsRev,
                        [[nil | Fs] | EntriesRev]
                    );
                false ->
                    Xp = xal_xme_path(CacheDir, CompKey, Idx, SrcSha, PreSha),
                    Need = ((not maps:is_key(Xp, Queued)) andalso (not al_truthy(xal_authentic_p(Secret, Xp)))),
                    Queued2 = case al_truthy(Need) of
                        true -> al_put(Queued, Xp, true);
                        false -> Queued
                    end,
                    Jobs2 = case al_truthy(Need) of
                        true ->
                            [al_vec([
    mexp,
    CompilerBin,
    P,
    PrePath,
    al_vec([CacheDir, Idx, H16, SrcSha, PreSha, CompKey]),
    Xp,
    Sz,
    Secret
]) | JobsRev];
                        false -> JobsRev
                    end,
                    xal_xme_collect_loop(
                        al_cdr(Fstats),
                        al_cdr(SrcShas),
                        al_cdr(Srcs),
                        Pmset,
                        PrePath,
                        PreSha,
                        CompKey,
                        CacheDir,
                        CompilerBin,
                        Secret,
                        Queued2,
                        Jobs2,
                        [[true | Xp] | EntriesRev]
                    )
            end
    end.

%% Authenticate and hash cached .xme expanded units while passing skipped no-op unit fstats through directly.
% !caps: (!fs-ro !try)
% -spec xal_xme_load_fstats(list(), string(), integer(), xal_strlist(), xal_veclist()) -> any().
xal_xme_load_fstats(Entries, Secret, Idx, PathsRev, FstatsRev) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> {values, lists:reverse(PathsRev), lists:reverse(FstatsRev), nil};
        false ->
            Ent = al_car(Entries),
            case al_null(al_car(Ent)) of
                true ->
                    Fs = al_cdr(Ent),
                    xal_xme_load_fstats(
                        al_cdr(Entries),
                        Secret,
                        al_wrap((Idx + 1)),
                        [al_at(Fs, 1) | PathsRev],
                        [Fs | FstatsRev]
                    );
                false ->
                    Xp = al_cdr(Ent),
                    Txt = xal_read_authentic(Secret, Xp),
                    case (Txt =:= nil orelse Txt =:= []) of
                        true -> {values, nil, nil, ("Cannot read cached macro expansion: " ++ Xp)};
                        false ->
                            xal_xme_load_fstats(
                                al_cdr(Entries),
                                Secret,
                                al_wrap((Idx + 1)),
                                [Xp | PathsRev],
                                [al_vec([Idx, Xp, al_len(Txt), 0, xal_hash16(Txt)]) | FstatsRev]
                            )
                    end
            end
    end.

%% When any manifest file has a defmacro, extract and cache the shared macro prelude (.xmp) and expand only affected units in parallel (.xme), reusing src-map when no macros exist.
% !caps: (!io !fs !exec !actors !try)
xal_prepare_macro_fstats_with(UserPaths, Fstats, SrcMap, CompKey, CacheDir, CompilerBin, Secret, Nw) ->
    {values, HasMac, Herr} = xal_any_has_defmacro_loop_with(Fstats, SrcMap),
    case al_truthy(Herr) of
        true -> {values, nil, nil, nil, Herr};
        false -> case (HasMac =:= nil orelse HasMac =:= []) of
            true -> {values, UserPaths, Fstats, SrcMap, nil};
            false -> {values, EffP, EffF, Err} = xal_prepare_macro_fstats(UserPaths, Fstats, CompKey, CacheDir, CompilerBin, Secret, Nw),
            {values, EffP, EffF, nil, Err}
        end
    end.

%% When any manifest file has a defmacro, extract and cache the shared macro prelude (.xmp) and expand only affected units in parallel (.xme).
% !caps: (!io !fs !exec !actors !try)
% -spec xal_prepare_macro_fstats(xal_strlist(), xal_veclist(), string(), string(), string(), string(), integer()) -> any().
xal_prepare_macro_fstats(UserPaths, Fstats, CompKey, CacheDir, CompilerBin, Secret, Nw) ->
    {values, HasMac, Herr} = xal_any_has_defmacro_loop(Fstats),
    case al_truthy(Herr) of
        true -> {values, nil, nil, Herr};
        false -> case (HasMac =:= nil orelse HasMac =:= []) of
            true -> {values, UserPaths, Fstats, nil};
            false -> {values, AllSrc, SrcShas, Srcs, Cerr} = xal_package_unit_srcs_loop(Fstats, nil, nil, nil),
            case al_truthy(Cerr) of
                true -> {values, nil, nil, Cerr};
                false ->
                    Ts = al_str(sys_time_ns()),
                    AllTmp = xal_path_join(CacheDir, (".tmp_mall_" ++ Ts ++ ".aln")),
                    PreTmp = xal_path_join(CacheDir, (".tmp_mpre_out_" ++ Ts ++ ".aln")),
                    Wr = al_try(fun() -> bytes_write_file(AllSrc, AllTmp, 420) end),
                    case (not (al_at(Wr, 0) =:= ok)) of
                        true ->
                            sys_unlink(AllTmp),
                            {values, nil, nil, ("Failed writing macro prelude input: " ++ al_at(Wr, 1))};
                        false ->
                            Res = sys_exec(
                                [
                                    CompilerBin,
                                    "--call",
                                    "xa-xao-macro-prelude-srcs",
                                    "--aln-file-arg",
                                    AllTmp,
                                    "--format-program",
                                    "--out",
                                    PreTmp
                                ],
                                ""
                            ),
                            Rc = al_car(Res),
                            sys_unlink(AllTmp),
                            case (not (Rc =:= 0)) of
                                true ->
                                    sys_unlink(PreTmp),
                                    {values, nil, nil, bytes_concat(
    [
        "Compiler failed extracting manifest macro prelude (rc=",
        al_str(Rc),
        "):\nstdout: ",
        xal_tail_str(al_car(al_cdr(Res)), 800),
        "\nstderr: ",
        xal_tail_str(al_nth(2, Res), 800)
    ]
)};
                                false ->
                                    St = sys_stat(PreTmp),
                                    case ((St =:= nil orelse St =:= []) orelse (al_car(St) < 0)) of
                                        true ->
                                            sys_unlink(PreTmp),
                                            {values, nil, nil, "Compiler produced no macro prelude output"};
                                        false ->
                                            Rd = case (al_car(St) =:= 0) of
                                                true -> al_vec([ok, ""]);
                                                false -> al_try(fun() -> read_file(PreTmp) end)
                                            end,
                                            sys_unlink(PreTmp),
                                            case (not (al_at(Rd, 0) =:= ok)) of
                                                true -> {values, nil, nil, ("Failed reading macro prelude output: " ++ al_at(Rd, 1))};
                                                false ->
                                                    PreTxt = al_at(Rd, 1),
                                                    case (al_len(PreTxt) =:= 0) of
                                                        true -> {values, UserPaths, Fstats, nil};
                                                        false ->
                                                            PreSha = xal_sha256_multi_hex([CompKey, "xmac2", PreTxt]),
                                                            PrePath = xal_path_join(CacheDir, ("xmp_" ++ PreSha ++ ".xmp")),
                                                            ExistingPre = xal_read_authentic(Secret, PrePath),
                                                            PreRes = case ((not (ExistingPre =:= nil orelse ExistingPre =:= [])) andalso (ExistingPre =:= PreTxt)) of
                                                                true -> al_vec([ok, true]);
                                                                false -> al_try(fun() -> xal_atomic_write_auth_ts(Secret, PreTxt, PrePath, 420, "xmp", Ts) end)
                                                            end,
                                                            case (not (al_at(PreRes, 0) =:= ok)) of
                                                                true -> xal_cleanup_atomic_tmps(PrePath, "xmp", Ts),
                                                                {values, nil, nil, ("Failed writing macro prelude cache: " ++ PrePath ++ " (" ++ al_at(PreRes, 1) ++ ")")};
                                                                false -> case (not al_truthy(al_at(PreRes, 1))) of
                                                                    true -> {values, nil, nil, ("Failed writing macro prelude cache: " ++ PrePath)};
                                                                    false -> Pmset = xal_prelude_macro_names(PreTxt),
                                                                    {values, Jobs, Entries} = xal_xme_collect_loop(
                                                                        Fstats,
                                                                        SrcShas,
                                                                        Srcs,
                                                                        Pmset,
                                                                        PrePath,
                                                                        PreSha,
                                                                        CompKey,
                                                                        CacheDir,
                                                                        CompilerBin,
                                                                        Secret,
                                                                        #{},
                                                                        nil,
                                                                        nil
                                                                    ),
                                                                    Jerr = xal_run_compile_jobs(Jobs, Nw),
                                                                    case al_truthy(Jerr) of
                                                                        true -> {values, nil, nil, Jerr};
                                                                        false ->
                                                                            {values, EffPaths, EffFstats, Lerr} = xal_xme_load_fstats(Entries, Secret, 0, nil, nil),
                                                                            case al_truthy(Lerr) of
                                                                                true -> {values, nil, nil, Lerr};
                                                                                false -> {values, EffPaths, EffFstats, nil}
                                                                            end
                                                                    end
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

%% Compute each unit's obj-id, externs + XIF1 slice, and content cache key, keeping authenticated hit .xao2 bytes in raws-map and queuing parallel 'user' compile jobs for misses.
% !caps: (!fs-ro !try)
xal_plan_user_objs(OrigPaths, Paths, Hashes, Sizes, Sums, Idx, CompilerBin, CompilerKey, CacheDir, Secret, Gmap, Umap, Cmap, ModSigMap, GlobalDeclsH16, Ictx, TgtTag, UsedIds, X2pathsRev, JobsRev, Uhits, Umisses, RawsMap) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> al_vec([lists:reverse(X2pathsRev), lists:reverse(JobsRev), Uhits, Umisses, RawsMap]);
        false ->
            OrigPath = al_car(OrigPaths),
            SrcPath = al_car(Paths),
            SrcH16 = al_car(Hashes),
            SrcSz = al_car(Sizes),
            Sum = al_car(Sums),
            BaseId = ("o" ++ xal_hash8(OrigPath) ++ "_"),
            ObjId = case maps:is_key(BaseId, UsedIds) of
                true -> (BaseId ++ al_str(Idx) ++ "_");
                false -> BaseId
            end,
            Nused = al_put(UsedIds, ObjId, true),
            Cbin = al_at(Sum, 5),
            Pbin = al_at(Sum, 10),
            Ibin = al_at(Sum, 6),
            ExtsRaw = case (al_len(Ibin) =:= 0) of
                true -> xal_collect_externs_bin(Cbin, 0, al_len(Cbin), Gmap, Umap, Cmap, nil);
                false ->
                    SelfSigs = xal_collect_tbin_set(al_at(Sum, 4), 0, al_len(al_at(Sum, 4)), #{}),
                    Em0 = xal_collect_externs_map(Cbin, 0, al_len(Cbin), Gmap, Umap, Cmap, #{}),
                    Em1 = xal_collect_import_externs(Ibin, 0, al_len(Ibin), ModSigMap, SelfSigs, Em0),
                    xal_map_to_alist(maps:keys(Em1), Em1, nil)
            end,
            Selfrec = maps:get(Idx, al_at(Ictx, 0), nil),
            Exts = xal_sort_by_car_str(xal_xif_drop_self(ExtsRaw, xal_xif_self_names(al_at(Selfrec, 2), #{}), nil)),
            ExtBytes = (xal_format_externs(Exts) ++ xal_xif_text_for(Idx, Cbin, Pbin, Ibin, Ictx)),
            KeyParts = case (al_len(GlobalDeclsH16) =:= 0) of
                true -> [CompilerKey, "xif3", ObjId, SrcH16, ExtBytes];
                false -> [CompilerKey, "xif3", ObjId, SrcH16, ExtBytes, GlobalDeclsH16]
            end,
            Key16 = xal_hash16_multi(KeyParts),
            RawStem = xal_strip_ext(xal_path_basename(OrigPath)),
            Stem = xal_safe_stem(RawStem, ("eng" ++ al_str(Idx))),
            X2path = xal_path_join(CacheDir, (Stem ++ "_" ++ Key16 ++ ".xao2")),
            RawHit = xal_read_authentic(Secret, X2path),
            case al_truthy(RawHit) of
                true ->
                    xal_plan_user_objs(
                        al_cdr(OrigPaths),
                        al_cdr(Paths),
                        al_cdr(Hashes),
                        al_cdr(Sizes),
                        al_cdr(Sums),
                        al_wrap((Idx + 1)),
                        CompilerBin,
                        CompilerKey,
                        CacheDir,
                        Secret,
                        Gmap,
                        Umap,
                        Cmap,
                        ModSigMap,
                        GlobalDeclsH16,
                        Ictx,
                        TgtTag,
                        Nused,
                        [X2path | X2pathsRev],
                        JobsRev,
                        al_wrap((Uhits + 1)),
                        Umisses,
                        al_put(RawsMap, X2path, RawHit)
                    );
                false ->
                    Job = al_vec([
                        user,
                        CompilerBin,
                        SrcPath,
                        ObjId,
                        al_vec([Stem, ExtBytes, CacheDir, Idx, SrcH16, OrigPath, TgtTag]),
                        X2path,
                        SrcSz,
                        Secret
                    ]),
                    xal_plan_user_objs(
                        al_cdr(OrigPaths),
                        al_cdr(Paths),
                        al_cdr(Hashes),
                        al_cdr(Sizes),
                        al_cdr(Sums),
                        al_wrap((Idx + 1)),
                        CompilerBin,
                        CompilerKey,
                        CacheDir,
                        Secret,
                        Gmap,
                        Umap,
                        Cmap,
                        ModSigMap,
                        GlobalDeclsH16,
                        Ictx,
                        TgtTag,
                        Nused,
                        [X2path | X2pathsRev],
                        [Job | JobsRev],
                        Uhits,
                        al_wrap((Umisses + 1)),
                        RawsMap
                    )
            end
    end.

%% Plan all manifest user .xao2 objects using merged signatures, module index, global decl hash, and XIF1 context, returning hit raw bytes in raws-map.
% !caps: (!fs-ro !try)
xal_plan_all_objs(OrigPaths, Paths, Hashes, Sizes, Sums, Cfg, RawsMap) ->
    Gmap = al_at(Cfg, 3),
    Umap = al_at(Cfg, 4),
    Cmap = al_at(Cfg, 5),
    TgtTag = al_vec_get_or(Cfg, 8, nil),
    ModSigMap = xal_build_mod_sig_map(Sums, Gmap, Umap, Cmap),
    Gdecls = xal_collect_global_decls_h16(Sums, nil, nil),
    R = xal_plan_user_objs(
        OrigPaths,
        Paths,
        Hashes,
        Sizes,
        Sums,
        0,
        al_at(Cfg, 0),
        al_at(Cfg, 1),
        al_at(Cfg, 2),
        al_at(Cfg, 6),
        Gmap,
        Umap,
        Cmap,
        ModSigMap,
        Gdecls,
        al_at(Cfg, 7),
        TgtTag,
        #{},
        nil,
        nil,
        0,
        0,
        RawsMap
    ),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3), al_at(R, 4)}.

%% Convert nanoseconds to rounded tenths of a millisecond for build timing summaries.
% -spec xal_ns_to_ms10(integer()) -> integer().
xal_ns_to_ms10(Ns) ->
    al_wrap(al_div(al_wrap((Ns + 50000)), 100000)).

%% Format tenths of a millisecond as '<whole>.<frac>'.
% -spec xal_fmt_ms10(integer()) -> string().
xal_fmt_ms10(Ms10) ->
    (al_str(al_wrap(al_div(Ms10, 10))) ++ "." ++ al_str(al_mod(Ms10, 10))).

%% Clean up an unused preflight staging directory when a build aborts before ELF publication.
% !caps: !exec
xal_cleanup_stage_info(StageInfo) ->
    case (al_truthy(StageInfo) andalso (al_at(StageInfo, 0) =:= stage)) of
        true -> xal_rm_empty_stage(al_at(StageInfo, 1));
        false -> nil
    end.

%% Shared load+link tail for both plan-hit fast path and full incremental build path
% !caps: (!io !fs !exec !actors !try)
xal_finish_build_staged(AllX2s, VerifiedRaws, RawsMap, Meta, TTot0, ScanNs, CompNs, StageInfo) ->
    OutElf = al_at(Meta, 0),
    ManifestPath = al_at(Meta, 1),
    CompilerBin = al_at(Meta, 2),
    CacheDir = al_at(Meta, 3),
    NUser = al_at(Meta, 4),
    IncludeStdlib = al_at(Meta, 5),
    Hits = al_at(Meta, 6),
    MissesTot = al_at(Meta, 7),
    Uhits = al_at(Meta, 8),
    Umisses = al_at(Meta, 9),
    RtHit = al_at(Meta, 10),
    StdHit = al_at(Meta, 11),
    Nw = al_at(Meta, 12),
    BssSize = al_at(Meta, 13),
    TLoad0 = sys_time_ns(),
    EffStage = case (al_truthy(StageInfo) andalso (al_at(StageInfo, 0) =:= priv)) of
        true -> al_vec([priv, al_at(StageInfo, 1), al_str(sys_time_ns())]);
        false -> StageInfo
    end,
    {values, Loaded, Lerr} = xal_load_xao2_seq_map(al_at(Meta, 14), AllX2s, VerifiedRaws, RawsMap, nil),
    case al_truthy(Lerr) of
        true ->
            xal_cleanup_stage_info(StageInfo),
            {values, nil, Lerr};
        false ->
            RtObj = al_put(al_car(Loaded), 2, true),
            AllObjs = [RtObj | al_cdr(Loaded)],
            LoadNs = al_wrap((sys_time_ns() - TLoad0)),
            TLink0 = sys_time_ns(),
            {values, Lstats, Lkerr} = xal_link_xao_objects_staged(AllObjs, OutElf, BssSize, Nw, EffStage),
            case al_truthy(Lkerr) of
                true ->
                    xal_cleanup_stage_info(StageInfo),
                    {values, nil, Lkerr};
                false ->
                    LinkNs = al_wrap((sys_time_ns() - TLink0)),
                    TotNs = al_wrap((sys_time_ns() - TTot0)),
                    {values, al_vec([
    OutElf,
    ManifestPath,
    CompilerBin,
    CacheDir,
    xal_list_len(AllObjs),
    NUser,
    IncludeStdlib,
    Hits,
    MissesTot,
    Uhits,
    Umisses,
    RtHit,
    StdHit,
    xal_ns_to_ms10(ScanNs),
    xal_ns_to_ms10(CompNs),
    xal_ns_to_ms10(LoadNs),
    xal_ns_to_ms10(LinkNs),
    xal_ns_to_ms10(TotNs),
    al_at(Lstats, 1),
    al_at(Lstats, 2),
    al_at(Lstats, 3),
    al_at(Lstats, 5),
    al_at(Lstats, 6),
    al_at(Lstats, 7),
    al_at(Lstats, 8)
]), nil}
            end
    end.

%% Shared load+link tail without preflight staging info.
% !caps: (!io !fs !exec !actors !try)
xal_finish_build(AllX2s, VerifiedRaws, Meta, TTot0, ScanNs, CompNs) ->
    xal_finish_build_staged(AllX2s, VerifiedRaws, nil, Meta, TTot0, ScanNs, CompNs, nil).

%% Main incremental build entry: returns (values stats-vec err-or-nil)
%% Reap temp files orphaned by a killed link: ONLY regular, user-owned, non-symlink files named
%% `.tmp_*` directly inside the validated cache dir and older than ALIEN_XAO_TMP_AGE_MIN minutes
%% (default 60; a non-numeric value falls back to 60). Live links keep their temps younger than that.
% -spec xal_reap_stale_tmps_script() -> string().
xal_reap_stale_tmps_script() ->
    ("age=${ALIEN_XAO_TMP_AGE_MIN:-60}; case \"$age\" in ''|*[!0-9]*) age=60;; esac; " ++ "/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" " ++ "-name '.tmp_*' -mmin \"+$age\" -delete 2>/dev/null || true; ").

%% Remove cache files of the pre-SHA-256 formats (exact names this tool used to generate, never produced by
%% the current formats): `_sigs_v1..v5.bin`, `_plan_v1.bin`, `<stem>_<16 hex>.xao2` (current objects carry a 64-hex
%% key, so the last `_` is followed by 64 hex digits and cannot match), `xif_<16 hex>.xif`, `xme_<16 hex>.xme`.
%% Every file this tool ever wrote carries an HMAC sidecar `<file>.mac`, so a name match alone is not enough: an
%% old-format file is removed ONLY together with its regular, user-owned, non-symlink sidecar (look-alike user files
%% without a sidecar stay), and an old-format sidecar whose data file is gone is removed as an orphan.
%% Regular, user-owned, non-symlink files directly inside the validated cache dir only.
% -spec xal_reap_old_format_script() -> string().
xal_reap_old_format_script() ->
    ("/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" " ++ "-regextype posix-extended -regex '.*/(_sigs_v[1-5][.]bin|_plan_v1[.]bin|[^/]+_[0-9a-f]{16}[.]xao2|xif_[0-9a-f]{16}[.]xif|xme_[0-9a-f]{16}[.]xme)([.]mac)?' " ++ "-exec /bin/sh -c 'for f; do case \"$f\" in " ++ "*.mac) d=${f%.mac}; if [ ! -e \"$d\" ] && [ ! -L \"$d\" ]; then /bin/rm -f -- \"$f\"; fi;; " ++ "*) m=\"$f.mac\"; if [ -f \"$m\" ] && [ ! -L \"$m\" ] && [ -O \"$m\" ]; then /bin/rm -f -- \"$f\" \"$m\"; fi;; " ++ "esac; done' _ {} + 2>/dev/null || true; ").

%% Return true if string `s` contains `rem` consecutive lowercase hex bytes starting at `i`.
xal_hex_run_p(S, I, Rem) ->
    case (Rem =< 0) of
        true -> true;
        false ->
            B = al_at(S, I),
            case (((B >= 48) andalso (B =< 57)) orelse ((B >= 97) andalso (B =< 102))) of
                true -> xal_hex_run_p(S, al_wrap((I + 1)), al_wrap((Rem - 1)));
                false -> nil
            end
    end.

%% Return true if `s` has `_<16 lowercase hex>` immediately before `end` (matching legacy 16-hex cache keys, not 64-hex SHA-256 keys).
xal_legacy_hex16_before_p(S, End) ->
    case (End >= 18) of
        true ->
            case (al_at(S, al_wrap((End - 17))) =:= 95) of
                true ->
                    xal_hex_run_p(S, al_wrap((End - 16)), 16);
                false -> nil
            end;
        false -> nil
    end.

%% Test whether a filename matches a pre-SHA-256 legacy cache file (_sigs_v1..5, _plan_v1, or _<16 hex>.{xao2,xif,xme}[.mac]).
xal_may_be_legacy_entry_p(Name) ->
    N = al_len(Name),
    case ((N >= 12) andalso
        al_truthy(string_eq_at(Name, 0, "_sigs_v")) andalso
        (al_at(Name, 7) >= 49) andalso
        (al_at(Name, 7) =< 53)) of
        true -> true;
        false -> case ((N >= 12) andalso al_truthy(string_eq_at(Name, 0, "_plan_v1.bin"))) of
            true -> true;
            false -> case ((N >= 23) andalso al_truthy(string_eq_at(Name, al_wrap((N - 5)), ".xao2"))) of
                true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 5)));
                false -> case ((N >= 27) andalso al_truthy(string_eq_at(Name, al_wrap((N - 9)), ".xao2.mac"))) of
                    true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 9)));
                    false -> case ((N >= 22) andalso al_truthy(string_eq_at(Name, al_wrap((N - 4)), ".xif"))) of
                        true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 4)));
                        false -> case ((N >= 26) andalso al_truthy(string_eq_at(Name, al_wrap((N - 8)), ".xif.mac"))) of
                            true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 8)));
                            false -> case ((N >= 22) andalso al_truthy(string_eq_at(Name, al_wrap((N - 4)), ".xme"))) of
                                true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 4)));
                                false -> case ((N >= 26) andalso al_truthy(string_eq_at(Name, al_wrap((N - 8)), ".xme.mac"))) of
                                    true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 8)));
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Scan sys-readdir entries of a cache directory to decide whether stale-.tmp_ or legacy-format reaping is needed.
xal_scan_reap_needs_loop(Ents, NeedTmp, NeedOld) ->
    case ((Ents =:= nil orelse Ents =:= []) orelse (al_truthy(NeedTmp) andalso al_truthy(NeedOld))) of
        true -> {values, NeedTmp, NeedOld};
        false ->
            Nm = al_car(Ents),
            Nt = case NeedTmp of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (al_len(Nm) >= 5) of true -> string_eq_at(Nm, 0, ".tmp_"); false -> nil end
            end,
            No = case NeedOld of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xal_may_be_legacy_entry_p(Nm)
            end,
            xal_scan_reap_needs_loop(al_cdr(Ents), Nt, No)
    end.

%% Inspect a directory natively with sys-readdir to skip unnecessary reap find subprocesses on clean caches.
% !caps: (!fs-ro !try)
xal_cache_reap_needs(Dir) ->
    Rd = al_try(fun() -> sys_readdir(Dir) end),
    case (al_at(Rd, 0) =:= ok) of
        true -> xal_scan_reap_needs_loop(al_at(Rd, 1), nil, nil);
        false -> {values, true, true}
    end.

%% POSIX shell snippet verifying every direct child of $directory is a regular, user-owned, non-group/world-writable, nlink==1 file
%% using one batched stat call (<=200 entries) with automatic /usr/bin/find fallback for large directories or concurrent races.
xal_check_cache_entries_script() ->
    ("_ce_find() { bad=$(/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 " ++ "\\( ! -type f -o ! -uid \"$me\" -o -perm /022 -o -links +1 \\) -print -quit); [ -z \"$bad\" ]; }; " ++ "set --; _cnt=0; _over=0; " ++ "for _e in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do " ++ "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; " ++ "_cnt=$((_cnt+1)); if [ \"$_cnt\" -gt 200 ]; then _over=1; break; fi; " ++ "set -- \"$@\" \"$_e\"; done; " ++ "if [ \"$_over\" -eq 1 ]; then _ce_find; " ++ "elif [ $# -gt 0 ]; then " ++ "if _cs=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null); then " ++ "_nl=$(printf '\\n_'); _nl=${_nl%_}; " ++ "while [ -n \"$_cs\" ]; do " ++ "_ln=${_cs%%\"$_nl\"*}; case \"$_cs\" in *\"$_nl\"*) _cs=${_cs#*\"$_nl\"} ;; *) _cs= ;; esac; " ++ "_eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; " ++ "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && " ++ "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 1; " ++ "done; else _ce_find; fi; fi; ").

%% Tail-recursively scan a string for disallowed ASCII control bytes (NUL..US or DEL).
xal_has_bad_ctrl_loop(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case ((al_at(S, I) < 32) orelse (al_at(S, I) =:= 127)) of
            true -> true;
            false -> xal_has_bad_ctrl_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Return true if a path contains unsafe ASCII control bytes.
xal_has_bad_ctrl_p(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> nil;
        false -> xal_has_bad_ctrl_loop(S, 0, al_len(S))
    end.

%% Check whether a path is non-empty and begins with '/'.
xal_abs_path_p(P) ->
    ((not (P =:= nil orelse P =:= [])) andalso (al_len(P) > 0) andalso (al_at(P, 0) =:= 47)).

%% Check whether a path segment list contains "." or ".." dot segments.
xal_has_dot_seg_p(Segs) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> nil;
        false -> case ((al_car(Segs) =:= ".") orelse (al_car(Segs) =:= "..")) of
            true -> true;
            false -> xal_has_dot_seg_p(al_cdr(Segs))
        end
    end.

%% Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK).
% !caps: !fs-ro
xal_lstat_symlink_p(P) ->
    St = sys_lstat(P),
    ((not (St =:= nil orelse St =:= [])) andalso ((al_nth(2, St) band 61440) =:= 40960)).

%% Check via sys-stat whether a path exists and resolves to a directory.
% !caps: !fs-ro
xal_dir_p(P) ->
    St = sys_stat(P),
    ((not (St =:= nil orelse St =:= [])) andalso (not al_null(al_nth(3, St)))).

%% Compare needle bytes against haystack starting at byte offset pos.
xal_match_at_loop(Hay, Pos, Needle, J, Nlen) ->
    case (J >= Nlen) of
        true -> true;
        false -> case (al_at(Hay, al_wrap((Pos + J))) =:= al_at(Needle, J)) of
            true -> xal_match_at_loop(Hay, Pos, Needle, al_wrap((J + 1)), Nlen);
            false -> nil
        end
    end.

%% Scan NUL-delimited KEY=VAL entries in /proc/self/environ for an exact variable name match.
xal_proc_env_find_loop(Buf, Pos, N, Name, Nlen) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            Nul = bytes_find_byte(Buf, Pos, 0),
            End = case (Nul < 0) of
                true -> N;
                false -> Nul
            end,
            Elen = al_wrap((End - Pos)),
            case ((Elen > Nlen) andalso
                (al_at(Buf, al_wrap((Pos + Nlen))) =:= 61) andalso
                al_truthy(xal_match_at_loop(Buf, Pos, Name, 0, Nlen))) of
                true -> [true | al_sub(Buf, al_wrap((Pos + al_wrap((Nlen + 1)))), End)];
                false -> xal_proc_env_find_loop(Buf, al_wrap((End + 1)), N, Name, Nlen)
            end
    end.

%% Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
% !caps: (!fs-ro !exec !try)
xal_getenv(Name) ->
    Pr = al_try(fun() -> read_file("/proc/self/environ") end),
    case (al_at(Pr, 0) =:= ok) of
        true ->
            Buf = al_at(Pr, 1),
            Hit = xal_proc_env_find_loop(Buf, 0, al_len(Buf), Name, al_len(Name)),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> nil;
                false -> al_cdr(Hit)
            end;
        false ->
            ShCmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"",
            Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Name], ""),
            case (al_nth(0, Ex) =:= 0) of
                true -> al_nth(1, Ex);
                false -> nil
            end
    end.

%% Read physical current working directory via sys-getcwd under xa-try, returning nil on failure.
% !caps: (!fs-ro !try)
xal_current_dir() ->
    R = al_try(fun() -> sys_getcwd() end),
    case ((al_at(R, 0) =:= ok) andalso al_truthy(xal_abs_path_p(al_at(R, 1)))) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Iteratively resolve path segments via sys-lstat and sys-readlink up to 40 symlink hops (matching readlink -f).
% !caps: !fs-ro
xal_realpath_f_loop(Cur, Segs, Hops, WantDir) ->
    case (Hops > 40) of
        true -> nil;
        false -> case (Segs =:= nil orelse Segs =:= []) of
            true -> case (al_truthy(WantDir) andalso
                al_truthy(begin
                    St = sys_lstat(Cur),
                    ((St =:= nil orelse St =:= []) orelse al_null(al_nth(3, St)))
                end)) of
                true -> nil;
                false -> Cur
            end;
            false -> Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xal_realpath_f_loop(Cur, Rem, Hops, WantDir);
                false -> case (Seg =:= "..") of
                    true -> Cst = sys_lstat(Cur),
                    case ((Cst =:= nil orelse Cst =:= []) orelse al_null(al_nth(3, Cst))) of
                        true -> nil;
                        false -> xal_realpath_f_loop(xal_abs_parent(Cur), Rem, Hops, WantDir)
                    end;
                    false -> Next = case (Cur =:= "/") of
                        true -> ("/" ++ Seg);
                        false -> (Cur ++ "/" ++ Seg)
                    end,
                    St_1 = sys_lstat(Next),
                    case ((not (St_1 =:= nil orelse St_1 =:= [])) andalso ((al_nth(2, St_1) band 61440) =:= 40960)) of
                        true -> Tgt = sys_readlink(Next),
                        case ((Tgt =:= nil orelse Tgt =:= []) orelse
                            (al_len(Tgt) =:= 0) orelse
                            al_truthy(xal_has_bad_ctrl_p(Tgt))) of
                            true -> nil;
                            false ->
                                Ttrail = ((al_len(Tgt) > 1) andalso (al_at(Tgt, al_wrap((al_len(Tgt) - 1))) =:= 47)),
                                Nwant = case (Rem =:= nil orelse Rem =:= []) of
                                    true -> case WantDir of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Ttrail end;
                                    false -> WantDir
                                end,
                                Tsegs = xal_split_segs(Tgt),
                                Base = case al_truthy(xal_abs_path_p(Tgt)) of
                                    true -> "/";
                                    false -> Cur
                                end,
                                xal_realpath_f_loop(Base, (Tsegs ++ Rem), al_wrap((Hops + 1)), Nwant)
                        end;
                        false -> case (Rem =:= nil orelse Rem =:= []) of
                            true -> case (al_truthy(WantDir) andalso ((St_1 =:= nil orelse St_1 =:= []) orelse al_null(al_nth(3, St_1)))) of
                                true -> nil;
                                false -> Next
                            end;
                            false -> case ((not (St_1 =:= nil orelse St_1 =:= [])) andalso (not al_null(al_nth(3, St_1)))) of
                                true -> xal_realpath_f_loop(Next, Rem, Hops, WantDir);
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Resolve canonical absolute path via native syscalls without forking, or return nil on failure.
% !caps: (!fs-ro !try)
xal_realpath_f(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse
        (al_len(Path) =:= 0) orelse
        al_truthy(xal_has_bad_ctrl_p(Path))) of
        true -> nil;
        false ->
            WantDir = ((al_len(Path) > 1) andalso (al_at(Path, al_wrap((al_len(Path) - 1))) =:= 47)),
            AbsP = case al_truthy(xal_abs_path_p(Path)) of
                true -> Path;
                false ->
                    Cwd = xal_current_dir(),
                    case (Cwd =:= nil orelse Cwd =:= []) of
                        true -> nil;
                        false -> xal_path_join(Cwd, Path)
                    end
            end,
            case (AbsP =:= nil orelse AbsP =:= []) of
                true -> nil;
                false -> xal_realpath_f_loop("/", xal_split_segs(AbsP), 0, WantDir)
            end
    end.

%% Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else physical CWD) or nil.
% !caps: (!fs-ro !exec !try)
xal_logical_cwd() ->
    Phys = xal_current_dir(),
    case (Phys =:= nil orelse Phys =:= []) of
        true -> nil;
        false ->
            PwdRaw = xal_getenv("PWD"),
            case ((not (PwdRaw =:= nil orelse PwdRaw =:= [])) andalso
                al_truthy(xal_abs_path_p(PwdRaw)) andalso
                (not al_truthy(xal_has_bad_ctrl_p(PwdRaw)))) of
                true ->
                    PwdClean = xal_strip_trail_slashes(PwdRaw),
                    case ((not al_truthy(xal_has_dot_seg_p(xal_split_segs(PwdClean)))) andalso
                        al_truthy(xal_dir_p(PwdClean)) andalso
                        (xal_realpath_f(PwdClean) =:= Phys)) of
                        true -> PwdClean;
                        false -> Phys
                    end;
                false -> Phys
            end
    end.

%% Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
% !caps: !fs-ro
xal_walk_abs_symlink_stack(Segs, Stk) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> nil;
        false ->
            Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xal_walk_abs_symlink_stack(Rem, Stk);
                false -> case (Seg =:= "..") of
                    true -> xal_walk_abs_symlink_stack(
                        Rem,
                        case (Stk =:= nil orelse Stk =:= []) of
                            true -> nil;
                            false -> al_cdr(Stk)
                        end
                    );
                    false -> Next = case (Stk =:= nil orelse Stk =:= []) of
                        true -> ("/" ++ Seg);
                        false -> (al_car(Stk) ++ "/" ++ Seg)
                    end,
                    case al_truthy(xal_lstat_symlink_p(Next)) of
                        true -> Next;
                        false -> xal_walk_abs_symlink_stack(Rem, [Next | Stk])
                    end
                end
            end
    end.

%% Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot bypass symlink checks.
% !caps: !fs-ro
xal_check_abs_symlink_hit(AbsPath) ->
    xal_walk_abs_symlink_stack(xal_split_segs(AbsPath), nil).

%% Walk every prefix of a writable cache path (expanding logical $PWD for relative paths) and return the first symlink found.
% !caps: (!fs-ro !exec !try)
xal_path_symlink_hit(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse (al_len(Path) =:= 0)) of
        true -> nil;
        false -> case al_truthy(xal_has_bad_ctrl_p(Path)) of
            true -> Path;
            false -> P = xal_strip_trail_slashes(Path),
            case al_truthy(xal_abs_path_p(P)) of
                true -> xal_check_abs_symlink_hit(P);
                false ->
                    Lcwd = xal_logical_cwd(),
                    case (Lcwd =:= nil orelse Lcwd =:= []) of
                        true -> Path;
                        false -> xal_check_abs_symlink_hit(xal_path_join(Lcwd, P))
                    end
            end
        end
    end.

%% Verify symlink-free prefixes, ancestor ownership/permissions, and 0700 private cache directory integrity, then reap stale temps and legacy cache files.
% !caps: (!fs-ro !exec !try)
xal_prepare_cache_dir(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse
        (al_len(Path) =:= 0) orelse
        al_truthy(xal_has_bad_ctrl_p(Path)) orelse
        (not al_null(xal_path_symlink_hit(Path)))) of
        true -> nil;
        false ->
            Cpath = xal_strip_trail_slashes(Path),
            Lst = sys_lstat(Cpath),
            case (al_truthy(Lst) andalso ((al_nth(2, Lst) band 61440) =:= 40960)) of
                true -> nil;
                false ->
                    {values, NeedTmp, NeedOld} = case (al_truthy(Lst) andalso al_truthy(al_nth(3, Lst))) of
                        true -> xal_cache_reap_needs(Cpath);
                        false -> {values, nil, nil}
                    end,
                    Check = ("set -eu; umask 077; " ++ "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " ++ "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " ++ "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " ++ "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " ++ "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " ++ "[ ! -L \"$cur\" ] || return 1; done; return 0; }; " ++ "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$(/usr/bin/realpath -m -- \"$1\"); chk_pfx \"$directory\"; " ++ xal_sh_me_script() ++ xal_check_ancestors_script() ++ "[ -d \"$directory\" ] || /usr/bin/mkdir -p -- \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; " ++ "_ds=$(/usr/bin/stat -c '%u %a' -- \"$directory\"); set -- $_ds; [ \"$1\" = \"$me\" ]; [ \"$2\" = 700 ]; " ++ xal_check_cache_entries_script() ++ case al_truthy(NeedTmp) of
    true -> xal_reap_stale_tmps_script();
    false -> ""
end ++ case al_truthy(NeedOld) of
    true -> xal_reap_old_format_script();
    false -> ""
end ++ "printf %s \"$directory\""),
                    Res = sys_exec(["/bin/sh", "-c", Check, "_", Cpath], ""),
                    case (al_car(Res) =:= 0) of
                        true -> al_car(al_cdr(Res));
                        false -> nil
                    end
            end
    end.

%% Strip trailing '/' bytes from a non-root path.
xal_strip_trail_slashes_loop(P, Hi) ->
    case ((Hi > 1) andalso (al_at(P, al_wrap((Hi - 1))) =:= 47)) of
        true -> xal_strip_trail_slashes_loop(P, al_wrap((Hi - 1)));
        false -> al_sub(P, 0, Hi)
    end.

%% Return path with redundant trailing '/' characters removed while preserving "/".
xal_strip_trail_slashes(P) ->
    N = al_len(P),
    case (N =< 1) of
        true -> P;
        false -> xal_strip_trail_slashes_loop(P, N)
    end.

%% Tail-recursively split a POSIX path string on '/' into non-empty segments.
xal_split_segs_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> lists:reverse(case (I > Start) of
    true -> [al_sub(S, Start, I) | Acc];
    false -> Acc
end);
        false -> case (al_at(S, I) =:= 47) of
            true -> Acc2 = case (I > Start) of
                true -> [al_sub(S, Start, I) | Acc];
                false -> Acc
            end,
            xal_split_segs_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), Acc2);
            false -> xal_split_segs_loop(S, al_wrap((I + 1)), N, Start, Acc)
        end
    end.

%% Split a POSIX path on '/' into non-empty components.
xal_split_segs(S) ->
    xal_split_segs_loop(S, 0, al_len(S), 0, nil).

%% Pop the last segment of an absolute canonical path, clamping at "/".
xal_abs_parent(Cur) ->
    N = al_len(Cur),
    case (N =< 1) of
        true -> "/";
        false ->
            Idx = xal_rfind_byte(Cur, 47, al_wrap((N - 1))),
            case (Idx =< 0) of
                true -> "/";
                false -> al_sub(Cur, 0, Idx)
            end
    end.

%% Walk canonical path segments via sys-lstat and sys-readlink (up to 40 symlink hops), matching realpath -m.
% !caps: !fs-ro
xal_realpath_m_loop(Cur, Segs, Hops) ->
    case (Hops > 40) of
        true -> nil;
        false -> case (Segs =:= nil orelse Segs =:= []) of
            true -> Cur;
            false -> Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xal_realpath_m_loop(Cur, Rem, Hops);
                false -> case (Seg =:= "..") of
                    true -> xal_realpath_m_loop(xal_abs_parent(Cur), Rem, Hops);
                    false -> NextP = case (Cur =:= "/") of
                        true -> ("/" ++ Seg);
                        false -> (Cur ++ "/" ++ Seg)
                    end,
                    St = sys_lstat(NextP),
                    case ((not (St =:= nil orelse St =:= [])) andalso ((al_nth(2, St) band 61440) =:= 40960)) of
                        true ->
                            Target = sys_readlink(NextP),
                            case ((Target =:= nil orelse Target =:= []) orelse
                                (al_len(Target) =:= 0) orelse
                                al_truthy(xal_has_nul_p(Target, 0, al_len(Target)))) of
                                true -> nil;
                                false ->
                                    Base = case (al_at(Target, 0) =:= 47) of
                                        true -> "/";
                                        false -> Cur
                                    end,
                                    xal_realpath_m_loop(Base, (xal_split_segs(Target) ++ Rem), al_wrap((Hops + 1)))
                            end;
                        false -> xal_realpath_m_loop(NextP, Rem, Hops)
                    end
                end
            end
        end
    end.

%% Canonicalize path using native syscalls without forking (matching realpath -m), returning nil on symlink loop or NUL.
% !caps: !fs-ro
xal_realpath_missing(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse
        (al_len(Path) =:= 0) orelse
        al_truthy(xal_has_nul_p(Path, 0, al_len(Path)))) of
        true -> nil;
        false ->
            AbsP = case (al_at(Path, 0) =:= 47) of
                true -> Path;
                false ->
                    Cwd = sys_getcwd(),
                    case ((Cwd =:= nil orelse Cwd =:= []) orelse (al_len(Cwd) =:= 0)) of
                        true -> nil;
                        false -> case (Cwd =:= "/") of
                            true -> ("/" ++ Path);
                            false -> (Cwd ++ "/" ++ Path)
                        end
                    end
            end,
            case (AbsP =:= nil orelse AbsP =:= []) of
                true -> nil;
                false -> xal_realpath_m_loop("/", xal_split_segs(AbsP), 0)
            end
    end.

%% Natively compute (values out_r out_p out_d) matching xal-sh-resolve-out-script without forking.
% !caps: !fs-ro
xal_resolve_out_native(Out) ->
    case ((Out =:= nil orelse Out =:= []) orelse (al_len(Out) =:= 0)) of
        true -> {values, nil, nil, nil};
        false ->
            OutR = xal_realpath_missing(Out),
            case (OutR =:= nil orelse OutR =:= []) of
                true -> {values, nil, nil, nil};
                false ->
                    Tpath = xal_strip_trail_slashes(Out),
                    Tn = al_len(Tpath),
                    Sl = xal_rfind_byte(Tpath, 47, al_wrap((Tn - 1))),
                    case (Tpath =:= "/") of
                        true -> {values, OutR, "/", "/"};
                        false -> case (Sl >= 0) of
                            true -> D = case (Sl =:= 0) of
                                true -> "/";
                                false -> al_sub(Tpath, 0, Sl)
                            end,
                            B = al_sub(Tpath, al_wrap((Sl + 1)), Tn),
                            OutP = xal_realpath_missing(D),
                            case (OutP =:= nil orelse OutP =:= []) of
                                true -> {values, nil, nil, nil};
                                false ->
                                    OutD = case ((al_len(B) =:= 0) orelse (B =:= ".")) of
                                        true -> OutP;
                                        false -> case (B =:= "..") of
                                            true -> xal_realpath_missing((OutP ++ "/.."));
                                            false -> case (OutP =:= "/") of
                                                true -> ("/" ++ B);
                                                false -> (OutP ++ "/" ++ B)
                                            end
                                        end
                                    end,
                                    case (OutD =:= nil orelse OutD =:= []) of
                                        true -> {values, nil, nil, nil};
                                        false -> {values, OutR, OutP, OutD}
                                    end
                            end;
                            false -> case ((Tpath =:= ".") orelse (Tpath =:= "..")) of
                                true -> OutP_1 = xal_realpath_missing("."),
                                case (OutP_1 =:= nil orelse OutP_1 =:= []) of
                                    true -> {values, nil, nil, nil};
                                    false -> {values, OutR, OutP_1, OutR}
                                end;
                                false -> OutP_2 = xal_realpath_missing("."),
                                case (OutP_2 =:= nil orelse OutP_2 =:= []) of
                                    true -> {values, nil, nil, nil};
                                    false ->
                                        {values, OutR, OutP_2, case (OutP_2 =:= "/") of
    true -> ("/" ++ Tpath);
    false -> (OutP_2 ++ "/" ++ Tpath)
end}
                                end
                            end
                        end
                    end
            end
    end.

%% Check whether canonical path a equals or lies inside canonical directory b.
xal_in_dir_p(A, B) ->
    La = al_len(A),
    Lb = al_len(B),
    case (A =:= B) of
        true -> true;
        false -> case (B =:= "/") of
            true -> true;
            false -> case ((La > Lb) andalso al_truthy(string_eq_at(A, 0, B)) andalso (al_at(A, Lb) =:= 47)) of
                true -> true;
                false -> nil
            end
        end
    end.

%% Return true only if both stat records exist and match on size, mtime, mode, and is-dir (necessary condition for hardlink -ef).
xal_stat_may_be_ef_p(St1, St2) ->
    ((not (St1 =:= nil orelse St1 =:= [])) andalso
        (not (St2 =:= nil orelse St2 =:= [])) andalso
        (al_car(St1) =:= al_car(St2)) andalso
        (al_car(al_cdr(St1)) =:= al_car(al_cdr(St2))) andalso
        (al_nth(2, St1) =:= al_nth(2, St2)) andalso
        (al_nth(3, St1) =:= al_nth(3, St2))).

%% Read /proc/self/environ under xa-try, returning the raw NUL-delimited buffer or nil.
% !caps: (!fs-ro !try)
xal_read_proc_env() ->
    R = al_try(fun() -> read_file("/proc/self/environ") end),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Scan a NUL-delimited /proc/self/environ buffer for 'KEY=' and return its value or nil.
xal_env_get_loop(Buf, Pos, N, Pfx, Plen) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            Nul = bytes_find_byte(Buf, Pos, 0),
            End = case (Nul < 0) of
                true -> N;
                false -> Nul
            end,
            Nxt = case (Nul < 0) of
                true -> N;
                false -> al_wrap((Nul + 1))
            end,
            case ((al_wrap((End - Pos)) >= Plen) andalso al_truthy(string_eq_at(Buf, Pos, Pfx))) of
                true -> al_sub(Buf, al_wrap((Pos + Plen)), End);
                false -> xal_env_get_loop(Buf, Nxt, N, Pfx, Plen)
            end
    end.

%% Look up an environment variable name in a /proc/self/environ buffer, returning nil if absent.
xal_env_get(EnvBuf, Name) ->
    case (EnvBuf =:= nil orelse EnvBuf =:= []) of
        true -> nil;
        false ->
            Pfx = (Name ++ "="),
            xal_env_get_loop(EnvBuf, 0, al_len(EnvBuf), Pfx, al_len(Pfx))
    end.

%% Derive (values key-file-path explicit-p) from /proc/self/environ matching xal-cache-secret-script.
xal_default_key_from_env(EnvBuf) ->
    Akf = xal_env_get(EnvBuf, "ALIEN_XAO_KEY_FILE"),
    case (al_truthy(Akf) andalso (al_len(Akf) > 0)) of
        true -> {values, Akf, true};
        false ->
            Xdg = xal_env_get(EnvBuf, "XDG_CONFIG_HOME"),
            case (al_truthy(Xdg) andalso (al_len(Xdg) > 0)) of
                true -> {values, (Xdg ++ "/alien/xao-cache.key"), nil};
                false ->
                    Hm = xal_env_get(EnvBuf, "HOME"),
                    case (al_truthy(Hm) andalso (al_len(Hm) > 0)) of
                        true -> {values, (Hm ++ "/.config/alien/xao-cache.key"), nil};
                        false -> {values, nil, nil}
                    end
            end
    end.

%% Strip trailing LF bytes from a key file read natively so it matches POSIX $(cat -- "$kf").
xal_trim_trail_lf(S, Hi) ->
    case ((Hi > 0) andalso (al_at(S, al_wrap((Hi - 1))) =:= 10)) of
        true -> xal_trim_trail_lf(S, al_wrap((Hi - 1)));
        false -> al_sub(S, 0, Hi)
    end.

%% Return the POSIX shell snippet canonicalizing --out-elf into target realpath (out_r), parent realpath (out_p), and symlink-preserving path (out_d).
% -spec xal_sh_resolve_out_script() -> string().
xal_sh_resolve_out_script() ->
    ("[ -n \"$out\" ] || exit 2; " ++ "out_r=$(/usr/bin/realpath -m -- \"$out\") || exit 2; " ++ "t=$out; while [ \"${t%/}\" != \"$t\" ] && [ \"$t\" != \"/\" ]; do t=${t%/}; done; " ++ "case \"$t\" in " ++ "/) out_p=/; out_d=/ ;; " ++ "*/*) d=${t%/*}; d=${d:-/}; b=${t##*/}; " ++ "out_p=$(/usr/bin/realpath -m -- \"$d\") || exit 2; " ++ "case \"$b\" in ''|.) out_d=$out_p ;; ..) out_d=$(/usr/bin/realpath -m -- \"$out_p/..\") || exit 2 ;; *) out_d=${out_p%/}/$b ;; esac ;; " ++ ".|..) out_p=$(/usr/bin/realpath -m -- .) || exit 2; out_d=$out_r ;; " ++ "*) out_p=$(/usr/bin/realpath -m -- .) || exit 2; out_d=${out_p%/}/$t ;; " ++ "esac; ").

%% Turn a tagged cache-alias probe result (key:/plan:/cache:/stage:) into a clear error message.
% -spec xal_format_cache_alias(string()) -> string().
xal_format_cache_alias(Raw) ->
    case ((al_len(Raw) >= 4) andalso (al_sub(Raw, 0, 4) =:= "key:")) of
        true -> ("XAO output aliases the XAO cache key file: " ++ al_sub(Raw, 4, al_len(Raw)));
        false -> case ((al_len(Raw) >= 5) andalso (al_sub(Raw, 0, 5) =:= "plan:")) of
            true -> ("XAO output aliases the XAO cache plan file: " ++ al_sub(Raw, 5, al_len(Raw)));
            false -> case ((al_len(Raw) >= 6) andalso (al_sub(Raw, 0, 6) =:= "cache:")) of
                true -> ("XAO output aliases the XAO cache directory or a file inside it: " ++ al_sub(Raw, 6, al_len(Raw)));
                false -> case ((al_len(Raw) >= 6) andalso (al_sub(Raw, 0, 6) =:= "stage:")) of
                    true -> ("XAO output aliases the XAO private staging directory: " ++ al_sub(Raw, 6, al_len(Raw)));
                    false -> ("XAO output aliases an XAO cache path: " ++ Raw)
                end
            end
        end
    end.

%% Shell fallback for xal-output-cache-alias used only on symlink loops, missing /proc/self/environ, or hardlink stat collisions.
% !caps: !exec
xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir) ->
    Check = ("out=$1; cdir=$2; kf=$3; pf=$4; sdir=$5; " ++ xal_sh_resolve_out_script() ++ "in_dir() { [ \"$1\" = \"$2\" ] && return 0; case \"$2\" in /) return 0;; *) case \"$1\" in \"$2\"/*) return 0;; esac;; esac; return 1; }; " ++ "same_p() { [ \"$out\" -ef \"$1\" ] && return 0; r=$(/usr/bin/realpath -m -- \"$1\") || exit 2; [ \"$out_r\" = \"$r\" ] || [ \"$out_d\" = \"$r\" ]; }; " ++ "if [ -z \"$kf\" ]; then " ++ "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; " ++ "elif [ -n \"${XDG_CONFIG_HOME:-}\" ]; then kf=$XDG_CONFIG_HOME/alien/xao-cache.key; " ++ "elif [ -n \"${HOME:-}\" ]; then kf=$HOME/.config/alien/xao-cache.key; fi; fi; " ++ "if [ -n \"$kf\" ] && same_p \"$kf\"; then printf 'key:%s' \"$kf\" || exit 2; exit 0; fi; " ++ "if [ -n \"$pf\" ] && same_p \"$pf\"; then printf 'plan:%s' \"$pf\" || exit 2; exit 0; fi; " ++ "if [ -n \"$cdir\" ]; then cr=$(/usr/bin/realpath -m -- \"$cdir\") || exit 2; " ++ "if [ \"$out\" -ef \"$cdir\" ] || in_dir \"$out_r\" \"$cr\" || in_dir \"$out_d\" \"$cr\" || in_dir \"$out_p\" \"$cr\"; then printf 'cache:%s' \"$cr\" || exit 2; exit 0; fi; fi; " ++ "if [ -n \"$sdir\" ]; then sr=$(/usr/bin/realpath -m -- \"$sdir\") || exit 2; " ++ "if [ \"$out\" -ef \"$sdir\" ] || in_dir \"$out_r\" \"$sr\" || in_dir \"$out_d\" \"$sr\" || in_dir \"$out_p\" \"$sr\"; then printf 'stage:%s' \"$sr\" || exit 2; exit 0; fi; fi; " ++ "exit 1"),
    Res = sys_exec(
        [
            "/bin/sh",
            "-c",
            Check,
            "_",
            Output,
            case (CacheDir =:= nil orelse CacheDir =:= []) of
                true -> "";
                false -> CacheDir
            end,
            case (KeyPath =:= nil orelse KeyPath =:= []) of
                true -> "";
                false -> KeyPath
            end,
            case (PlanPath =:= nil orelse PlanPath =:= []) of
                true -> "";
                false -> PlanPath
            end,
            case (StagingDir =:= nil orelse StagingDir =:= []) of
                true -> "";
                false -> StagingDir
            end
        ],
        ""
    ),
    case (al_car(Res) =:= 0) of
        true -> {values, xal_format_cache_alias(al_car(al_cdr(Res))), nil};
        false -> case (al_car(Res) =:= 1) of
            true -> {values, nil, nil};
            false -> {values, nil, "Cannot check XAO output against XAO cache paths"}
        end
    end.

%% Check whether a single target path aliases output natively (returns 'yes, 'no, or 'fallback for hardlink/symlink-loop).
% !caps: !fs-ro
xal_native_same_p(OutR, OutD, OutSt, Target) ->
    Tr = xal_realpath_missing(Target),
    case (Tr =:= nil orelse Tr =:= []) of
        true -> fallback;
        false -> case ((OutR =:= Tr) orelse (OutD =:= Tr)) of
            true -> yes;
            false -> case (al_truthy(OutSt) andalso al_truthy(xal_stat_may_be_ef_p(OutSt, sys_stat(Target)))) of
                true -> fallback;
                false -> no
            end
        end
    end.

%% Check whether a directory target aliases or encloses output natively (returns (values 'yes|'no|'fallback canon-dir)).
% !caps: !fs-ro
xal_native_in_dir_p(OutR, OutP, OutD, OutSt, Dir) ->
    Dr = xal_realpath_missing(Dir),
    case (Dr =:= nil orelse Dr =:= []) of
        true -> {values, fallback, nil};
        false -> case (al_truthy(xal_in_dir_p(OutR, Dr)) orelse
            al_truthy(xal_in_dir_p(OutD, Dr)) orelse
            al_truthy(xal_in_dir_p(OutP, Dr))) of
            true -> {values, yes, Dr};
            false -> case (al_truthy(OutSt) andalso al_truthy(xal_stat_may_be_ef_p(OutSt, sys_stat(Dir)))) of
                true -> {values, fallback, Dr};
                false -> {values, no, Dr}
            end
        end
    end.

%% Refuse --out-elf aliasing the cache key file, plan file, cache dir (or any path inside it),
%% or the private staging dir: natively with zero forks, falling back to /bin/sh only on symlink loops or hardlink stat collisions.
% !caps: (!fs-ro !exec !try)
xal_output_cache_alias(Output, CacheDir, KeyPath, PlanPath, StagingDir) ->
    {values, OutR, OutP, OutD} = xal_resolve_out_native(Output),
    case (OutR =:= nil orelse OutR =:= []) of
        true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
        false ->
            EnvBuf = case ((KeyPath =:= nil orelse KeyPath =:= []) orelse (al_len(KeyPath) =:= 0)) of
                true -> xal_read_proc_env();
                false -> nil
            end,
            Kf = case (al_truthy(KeyPath) andalso (al_len(KeyPath) > 0)) of
                true -> KeyPath;
                false -> case (EnvBuf =:= nil orelse EnvBuf =:= []) of
                    true -> nil;
                    false -> {values, Dkf, _Exp} = xal_default_key_from_env(EnvBuf),
                    case al_truthy(Dkf) of
                        true -> Dkf;
                        false -> ""
                    end
                end
            end,
            case (Kf =:= nil orelse Kf =:= []) of
                true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
                false ->
                    OutSt = sys_stat(Output),
                    Kres = case (al_len(Kf) > 0) of
                        true -> xal_native_same_p(OutR, OutD, OutSt, Kf);
                        false -> no
                    end,
                    case (Kres =:= yes) of
                        true -> {values, xal_format_cache_alias(("key:" ++ Kf)), nil};
                        false -> case (Kres =:= fallback) of
                            true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
                            false -> Pres = case (al_truthy(PlanPath) andalso (al_len(PlanPath) > 0)) of
                                true -> xal_native_same_p(OutR, OutD, OutSt, PlanPath);
                                false -> no
                            end,
                            case (Pres =:= yes) of
                                true -> {values, xal_format_cache_alias(("plan:" ++ PlanPath)), nil};
                                false -> case (Pres =:= fallback) of
                                    true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
                                    false -> {values, Cres, Cr} = case (al_truthy(CacheDir) andalso (al_len(CacheDir) > 0)) of
                                        true -> xal_native_in_dir_p(OutR, OutP, OutD, OutSt, CacheDir);
                                        false -> {values, no, nil}
                                    end,
                                    case (Cres =:= yes) of
                                        true -> {values, xal_format_cache_alias(("cache:" ++ Cr)), nil};
                                        false -> case (Cres =:= fallback) of
                                            true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
                                            false -> {values, Sres, Sr} = case (al_truthy(StagingDir) andalso (al_len(StagingDir) > 0)) of
                                                true -> xal_native_in_dir_p(OutR, OutP, OutD, OutSt, StagingDir);
                                                false -> {values, no, nil}
                                            end,
                                            case (Sres =:= yes) of
                                                true -> {values, xal_format_cache_alias(("stage:" ++ Sr)), nil};
                                                false -> case (Sres =:= fallback) of
                                                    true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
                                                    false -> {values, nil, nil}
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

%% Check in bounded argv batches (falling back to size 1 on E2BIG) whether --out-elf aliases any build input file.
% !caps: !exec
% -spec xal_output_input_alias_loop(string(), xal_strlist(), integer()) -> any().
xal_output_input_alias_loop(Output, Inputs, BatchSize) ->
    case (Inputs =:= nil orelse Inputs =:= []) of
        true -> {values, nil, nil};
        false ->
            {values, Batch, Remaining} = xal_split_prefix(Inputs, BatchSize, nil),
            Check = ("out=$1; shift; " ++ xal_sh_resolve_out_script() ++ case al_pairp(al_cdr(Batch)) of
    true -> ("check_batch() { resolved=$(/usr/bin/realpath -m -- \"$@\" && printf .) || return; " ++ "nl='\n'; alias=; for input do case $resolved in *\"$nl\"*) ;; *) return;; esac; " ++ "in_r=${resolved%%\"$nl\"*}; resolved=${resolved#*\"$nl\"}; " ++ "if [ -z \"$alias\" ] && { [ \"$out\" -ef \"$input\" ] || [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; }; then alias=$input; fi; " ++ "done; [ \"$resolved\" = . ] || return; [ -n \"$alias\" ] || exit 1; printf %s \"$alias\" || exit 2; exit 0; }; " ++ "check_batch \"$@\"; ");
    false -> ""
end ++ "for input do " ++ "if [ \"$out\" -ef \"$input\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; " ++ "in_r=$(/usr/bin/realpath -m -- \"$input\") || exit 2; " ++ "if [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; " ++ "done; exit 1"),
            Res = sys_exec(["/bin/sh" | ["-c" | [Check | ["_" | [Output | Batch]]]]], ""),
            case (al_car(Res) =:= 0) of
                true -> {values, al_car(al_cdr(Res)), nil};
                false -> case (al_car(Res) =:= 1) of
                    true -> xal_output_input_alias_loop(Output, Remaining, BatchSize);
                    false -> case al_pairp(al_cdr(Batch)) of
                        true -> xal_output_input_alias_loop(Output, Inputs, 1);
                        false -> {values, nil, "Cannot check XAO output against build inputs"}
                    end
                end
            end
    end.

%% Scan input paths natively against resolved output path, collecting only hardlink stat-collision candidates for shell -ef verification.
% !caps: !fs-ro
xal_output_input_alias_native_loop(Inputs, OutR, OutD, OutSt, NeedEf) ->
    case (Inputs =:= nil orelse Inputs =:= []) of
        true -> {values, nil, lists:reverse(NeedEf), nil};
        false ->
            Inp = al_car(Inputs),
            InR = xal_realpath_missing(Inp),
            case (InR =:= nil orelse InR =:= []) of
                true -> {values, nil, Inputs, true};
                false -> case ((OutR =:= InR) orelse (OutD =:= InR)) of
                    true -> {values, Inp, nil, nil};
                    false -> case (al_truthy(OutSt) andalso al_truthy(xal_stat_may_be_ef_p(OutSt, sys_stat(Inp)))) of
                        true -> xal_output_input_alias_native_loop(al_cdr(Inputs), OutR, OutD, OutSt, [Inp | NeedEf]);
                        false -> xal_output_input_alias_native_loop(al_cdr(Inputs), OutR, OutD, OutSt, NeedEf)
                    end
                end
            end
    end.

%% Verify --out-elf does not alias the compiler binary, manifest, or any manifest source file (zero forks unless hardlink stat match or symlink loop).
% !caps: (!fs-ro !exec)
xal_output_input_alias(Output, Inputs) ->
    {values, OutR, _OutP, OutD} = xal_resolve_out_native(Output),
    case (OutR =:= nil orelse OutR =:= []) of
        true -> xal_output_input_alias_loop(Output, Inputs, 16);
        false ->
            {values, Hit, NeedEf, FullFb} = xal_output_input_alias_native_loop(Inputs, OutR, OutD, sys_stat(Output), nil),
            case al_truthy(Hit) of
                true -> {values, Hit, nil};
                false -> case al_truthy(FullFb) of
                    true -> xal_output_input_alias_loop(Output, Inputs, 16);
                    false -> case (NeedEf =:= nil orelse NeedEf =:= []) of
                        true -> {values, nil, nil};
                        false -> xal_output_input_alias_loop(Output, Inputs, 16)
                    end
                end
            end
    end.

%% Normalize target triples (x86-64-linux/x86_64-linux, aarch64-linux/arm64-linux) or return nil on invalid targets.
% -spec xal_norm_target(string()) -> any().
xal_norm_target(Tgt) ->
    case ((Tgt =:= "x86_64-linux") orelse (Tgt =:= "x86-64-linux")) of
        true -> "x86_64-linux";
        false -> case ((Tgt =:= "x86_64-linux-air") orelse (Tgt =:= "x86-64-linux-air")) of
            true -> "x86_64-linux-air";
            false -> case ((Tgt =:= "aarch64-linux") orelse (Tgt =:= "arm64-linux")) of
                true -> "aarch64-linux";
                false -> nil
            end
        end
    end.

%% Single-shell combined fast-path preflight verifying cache-dir, key-file, cache entries, and out-dir ancestors in ONE /usr/bin/stat call.
%% Returns (values status private-dir key-path secret stage-info) where status is 'ok, 'fallback, 'bad-cache, 'bad-key, or 'bad-out.
% !caps: (!fs-ro !exec !try)
xal_preflight_build(CacheDir, OutElf) ->
    case ((CacheDir =:= nil orelse CacheDir =:= []) orelse
        (al_len(CacheDir) =:= 0) orelse
        al_truthy(xal_has_bad_ctrl_p(CacheDir)) orelse
        (not al_null(xal_path_symlink_hit(CacheDir)))) of
        true -> {values, 'bad-cache', nil, nil, nil, nil};
        false ->
            EnvBuf = xal_read_proc_env(),
            CdirClean = xal_strip_trail_slashes(CacheDir),
            CdirLst = sys_lstat(CdirClean),
            case (EnvBuf =:= nil orelse EnvBuf =:= []) of
                true -> {values, fallback, nil, nil, nil, nil};
                false -> case (al_truthy(CdirLst) andalso ((al_nth(2, CdirLst) band 61440) =:= 40960)) of
                    true -> {values, 'bad-cache', nil, nil, nil, nil};
                    false -> {values, RawKf, _ExpKf} = xal_default_key_from_env(EnvBuf),
                    RawKd = case (al_truthy(RawKf) andalso (al_len(RawKf) > 1) andalso (al_at(RawKf, 0) =:= 47)) of
                        true -> xal_strip_trail_slashes(xal_path_dirname(RawKf));
                        false -> nil
                    end,
                    RawOd = xal_path_dirname(OutElf),
                    CdirR = case (al_truthy(CdirLst) andalso al_truthy(al_nth(3, CdirLst))) of
                        true -> xal_realpath_missing(CdirClean);
                        false -> nil
                    end,
                    KdLst = case al_truthy(RawKd) of
                        true -> sys_lstat(RawKd);
                        false -> nil
                    end,
                    KdSym = case al_truthy(KdLst) of true -> ((al_nth(2, KdLst) band 61440) =:= 40960); false -> nil end,
                    KdirR = case (al_truthy(KdLst) andalso al_truthy(al_nth(3, KdLst)) andalso (not al_truthy(KdSym))) of
                        true -> xal_realpath_missing(RawKd);
                        false -> nil
                    end,
                    KfR = case al_truthy(KdirR) of
                        true -> xal_path_join(KdirR, xal_path_basename(RawKf));
                        false -> nil
                    end,
                    KfLst = case al_truthy(KfR) of
                        true -> sys_lstat(KfR);
                        false -> nil
                    end,
                    OdR = xal_realpath_missing(RawOd),
                    OdSt = case al_truthy(OdR) of
                        true -> sys_stat(OdR);
                        false -> nil
                    end,
                    case al_truthy(KdSym) of
                        true -> {values, 'bad-key', nil, nil, nil, nil};
                        false -> case ((CdirR =:= nil orelse CdirR =:= []) orelse
                            (KdirR =:= nil orelse KdirR =:= []) orelse
                            (KfR =:= nil orelse KfR =:= []) orelse
                            (KfLst =:= nil orelse KfLst =:= []) orelse
                            (not ((al_nth(2, KfLst) band 61440) =:= 32768)) orelse
                            (OdR =:= nil orelse OdR =:= []) orelse
                            (OdSt =:= nil orelse OdSt =:= []) orelse
                            (not al_truthy(al_nth(3, OdSt)))) of
                            true -> {values, fallback, nil, nil, nil, nil};
                            false -> {values, NeedTmp, NeedOld} = xal_cache_reap_needs(CdirR),
                            Script = ("set -eu; umask 077; " ++ "rc=$1; cdir=$2; rkd=$3; kdir=$4; kf=$5; odir=$6; " ++ "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " ++ "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " ++ "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " ++ "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " ++ "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " ++ "[ ! -L \"$cur\" ] || return 1; done; return 0; }; " ++ xal_sh_me_script() ++ xal_pgsafe_defs_script() ++ "chk_pfx \"$rc\" && chk_pfx \"$cdir\" || exit 11; " ++ "[ ! -L \"$rc\" ] && [ -d \"$cdir\" ] && [ ! -L \"$cdir\" ] || exit 11; " ++ "[ ! -L \"$rkd\" ] && [ -d \"$kdir\" ] && [ ! -L \"$kdir\" ] && [ -f \"$kf\" ] && [ ! -L \"$kf\" ] || exit 12; " ++ "[ -d \"$odir\" ] && [ ! -L \"$odir\" ] || exit 10; " ++ "set -- \"$cdir\" \"$kdir\" \"$kf\" \"$odir\"; " ++ "_n_c=0; _p=$cdir; while :; do set -- \"$@\" \"$_p\"; _n_c=$((_n_c+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " ++ "_n_k=0; _p=$kdir; while :; do set -- \"$@\" \"$_p\"; _n_k=$((_n_k+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " ++ "_n_o=0; _p=$odir; while :; do set -- \"$@\" \"$_p\"; _n_o=$((_n_o+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " ++ "_n_e=0; _over=0; " ++ "for _e in \"$cdir\"/* \"$cdir\"/.[!.]* \"$cdir\"/..?*; do " ++ "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; " ++ "_n_e=$((_n_e+1)); if [ \"$_n_e\" -gt 200 ]; then _over=1; break; fi; " ++ "set -- \"$@\" \"$_e\"; done; " ++ "if [ \"$_over\" -eq 1 ]; then exit 10; fi; " ++ "_st=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null) || exit 10; " ++ "_nl=$(printf '\\n_'); _nl=${_nl%_}; " ++ "next_ln() { _ln=${_st%%\"$_nl\"*}; case \"$_st\" in *\"$_nl\"*) _st=${_st#*\"$_nl\"} ;; *) _st= ;; esac; }; " ++ "chk_anc() { next_ln; _u=${_ln%% *}; _r=${_ln#* }; _a=${_r%% *}; _r=${_r#* }; _h=${_r%% *}; _f=${_r#* }; " ++ "[ \"$_f\" = directory ] || exit $2; " ++ "[ \"$_u\" = \"$me\" ] || [ \"$_u\" = 0 ] || exit $2; " ++ "[ $((0$_a & 022)) -eq 0 ] || [ $((0$_a & 01000)) -ne 0 ] || pgsafe \"$1\" \"$_a\" || exit $2; }; " ++ "next_ln; _cu=${_ln%% *}; _r=${_ln#* }; _ca=${_r%% *}; _r=${_r#* }; _ch=${_r%% *}; _cf=${_r#* }; " ++ "[ \"$_cf\" = directory ] && [ \"$_cu\" = \"$me\" ] && [ \"$_ca\" = 700 ] || exit 11; " ++ "next_ln; _ku=${_ln%% *}; _r=${_ln#* }; _ka=${_r%% *}; _r=${_r#* }; _kh=${_r%% *}; _kf=${_r#* }; " ++ "[ \"$_kf\" = directory ] && [ \"$_ku\" = \"$me\" ] && [ $((0$_ka & 022)) -eq 0 ] || exit 12; " ++ "next_ln; _fu=${_ln%% *}; _r=${_ln#* }; _fa=${_r%% *}; _r=${_r#* }; _fh=${_r%% *}; _ff=${_r#* }; " ++ "[ \"$_fu\" = \"$me\" ] && [ $((0$_fa & 077)) -eq 0 ] && [ \"$_fh\" = 1 ] && { [ \"$_ff\" = 'regular file' ] || [ \"$_ff\" = 'regular empty file' ]; } || exit 12; " ++ "next_ln; _ou=${_ln%% *}; _r=${_ln#* }; _oa=${_r%% *}; _r=${_r#* }; _oh=${_r%% *}; _of=${_r#* }; " ++ "[ \"$_of\" = directory ] || exit 13; " ++ "shift 4; " ++ "_i=0; while [ \"$_i\" -lt \"$_n_c\" ]; do chk_anc \"$1\" 11; shift; _i=$((_i+1)); done; " ++ "_i=0; while [ \"$_i\" -lt \"$_n_k\" ]; do chk_anc \"$1\" 12; shift; _i=$((_i+1)); done; " ++ "_i=0; while [ \"$_i\" -lt \"$_n_o\" ]; do chk_anc \"$1\" 13; shift; _i=$((_i+1)); done; " ++ "_i=0; while [ \"$_i\" -lt \"$_n_e\" ]; do " ++ "next_ln; _eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; " ++ "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && " ++ "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 11; " ++ "shift; _i=$((_i+1)); done; " ++ "directory=$cdir; " ++ case al_truthy(NeedTmp) of
    true -> xal_reap_stale_tmps_script();
    false -> ""
end ++ case al_truthy(NeedOld) of
    true -> xal_reap_old_format_script();
    false -> ""
end ++ "if [ \"$_ou\" = \"$me\" ] && [ $((0$_oa & 022)) -eq 0 ]; then " ++ "printf 'P%s' \"$odir\"; " ++ "else _sd=$(/usr/bin/mktemp -d -- \"$odir/.alien-xao.XXXXXXXX\") || exit 13; printf 'S%s' \"$_sd\"; fi"),
                            Res = sys_exec(["/bin/sh", "-c", Script, "_", CdirClean, CdirR, RawKd, KdirR, KfR, OdR], ""),
                            Rc = al_car(Res),
                            Out = al_car(al_cdr(Res)),
                            case (Rc =:= 11) of
                                true -> {values, 'bad-cache', nil, nil, nil, nil};
                                false -> case (Rc =:= 12) of
                                    true -> {values, 'bad-key', nil, nil, nil, nil};
                                    false -> case (Rc =:= 13) of
                                        true -> {values, 'bad-out', nil, nil, nil, nil};
                                        false -> case ((not (Rc =:= 0)) orelse (al_len(Out) < 2)) of
                                            true -> {values, fallback, nil, nil, nil, nil};
                                            false -> RawSec = xal_read_input(KfR),
                                            Sec = case al_truthy(RawSec) of
                                                true -> xal_trim_trail_lf(RawSec, al_len(RawSec));
                                                false -> nil
                                            end,
                                            Tag = al_at(Out, 0),
                                            Spath = al_sub(Out, 1, al_len(Out)),
                                            Sinfo = case (Tag =:= 80) of
                                                true -> al_vec([priv, Spath, ""]);
                                                false -> al_vec([stage, Spath])
                                            end,
                                            case ((Sec =:= nil orelse Sec =:= []) orelse (al_len(Sec) < 32)) of
                                                true ->
                                                    xal_cleanup_stage_info(Sinfo),
                                                    {values, 'bad-key', nil, nil, nil, nil};
                                                false -> {values, ok, CdirR, KfR, Sec, Sinfo}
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

%% Top-level incremental manifest builder: check aliases natively, run single-stat preflight (with fallback), retain compiler bytes in RAM, and run the build pipeline.
% !caps: (!io !fs !exec !actors !try)
xal_build_manifest_target(ManifestPath, OutElf, CompilerBin, CacheDir, WbPair, Target) ->
    Ntgt = xal_norm_target(
        case ((Target =:= nil orelse Target =:= []) orelse (Target =:= "")) of
            true -> "x86_64-linux";
            false -> Target
        end
    ),
    case (Ntgt =:= nil orelse Ntgt =:= []) of
        true -> {values, nil, ("Invalid target (expected x86_64-linux, x86_64-linux-air, or aarch64-linux): " ++ Target)};
        false ->
            Bytes = xal_read_input(CompilerBin),
            case (Bytes =:= nil orelse Bytes =:= []) of
                true -> {values, nil, ("Cannot read native compiler: " ++ CompilerBin)};
                false ->
                    PrePlan = xal_path_join(CacheDir, xal_plan_file_name_for(Ntgt)),
                    {values, Calias, Cerr} = xal_output_cache_alias(OutElf, CacheDir, nil, PrePlan, nil),
                    case al_truthy(Cerr) of
                        true -> {values, nil, Cerr};
                        false -> case al_truthy(Calias) of
                            true -> {values, nil, Calias};
                            false -> {values, Upaths, Merr} = xal_read_manifest(ManifestPath),
                            {values, Ialias, Ierr} = case (not al_truthy(Merr)) of
                                true -> xal_output_input_alias(OutElf, [CompilerBin | [ManifestPath | Upaths]]);
                                false -> {values, nil, nil}
                            end,
                            case al_truthy(Merr) of
                                true -> {values, nil, Merr};
                                false -> case al_truthy(Ierr) of
                                    true -> {values, nil, Ierr};
                                    false -> case al_truthy(Ialias) of
                                        true -> {values, nil, ("XAO output aliases a build input: " ++ Ialias)};
                                        false -> {values, Pstat, Pdir, Kp, Sec, Sinfo} = xal_preflight_build(CacheDir, OutElf),
                                        case (Pstat =:= 'bad-cache') of
                                            true -> {values, nil, "XAO cache must be a private, user-owned directory containing regular cache files"};
                                            false -> case (Pstat =:= 'bad-key') of
                                                true -> {values, nil, "Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory)"};
                                                false -> case (Pstat =:= 'bad-out') of
                                                    true -> {values, nil, "Cannot stage XAO output under an untrusted or inaccessible directory"};
                                                    false -> case (Pstat =:= ok) of
                                                        true -> Key = xal_compiler_cache_key(Ntgt, Bytes),
                                                        Sdir = case (al_truthy(Sinfo) andalso (al_at(Sinfo, 0) =:= stage)) of
                                                            true -> al_at(Sinfo, 1);
                                                            false -> nil
                                                        end,
                                                        xal_build_manifest_private(
                                                            ManifestPath,
                                                            OutElf,
                                                            al_vec([nil, Key, CompilerBin, Sec, Ntgt, Kp, Sdir, Bytes, Sinfo, Upaths]),
                                                            Pdir,
                                                            WbPair
                                                        );
                                                        false -> PrivateDir = xal_prepare_cache_dir(CacheDir),
                                                        case (PrivateDir =:= nil orelse PrivateDir =:= []) of
                                                            true -> {values, nil, "XAO cache must be a private, user-owned directory containing regular cache files"};
                                                            false ->
                                                                {values, Secret, KeyPath, Serr} = xal_resolve_cache_secret_with_path(),
                                                                case al_truthy(Serr) of
                                                                    true -> {values, nil, Serr};
                                                                    false ->
                                                                        Key_1 = xal_compiler_cache_key(Ntgt, Bytes),
                                                                        xal_build_manifest_private(
                                                                            ManifestPath,
                                                                            OutElf,
                                                                            al_vec([nil, Key_1, CompilerBin, Secret, Ntgt, KeyPath, nil, Bytes, nil, Upaths]),
                                                                            PrivateDir,
                                                                            WbPair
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
            end
    end.

%% Incremental manifest builder entrypoint defaulting to x86_64-linux.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_build_manifest(string(), string(), string(), string(), xal_intpair()) -> any().
xal_build_manifest(ManifestPath, OutElf, CompilerBin, CacheDir, WbPair) ->
    xal_build_manifest_target(ManifestPath, OutElf, CompilerBin, CacheDir, WbPair, "x86_64-linux").

%% Dedicated background actor compiling _runtime.xao2 concurrently with macro expansion, signature scanning, and _stdlib.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_rt_compile_worker(pid(), list()) -> any().
xal_rt_compile_worker(Parent, Job) ->
    Err = xal_exec_compile_job(Job),
    (Parent ! al_vec(['rt-done', self(), Err])).

%% Wait for the background _runtime compilation actor (if spawned) and return its error status.
% !caps: !actors
xal_join_rt_actor(RtPid) ->
    case (RtPid =:= nil orelse RtPid =:= []) of
        true -> nil;
        false ->
            receive
                {al_vec, ['rt-done', Pid, Err]} when (Pid =:= RtPid) -> Err
            end
    end.

%% Execute the full incremental cache-miss pipeline: macro expansion, XSG8 sig scan, overlapped _stdlib + XIF1 interfaces, and parallel user .xao2 builds.
% !caps: (!io !fs !exec !actors !try)
xal_incr_pipeline(UserPaths, Fstats, SrcMap, RtX2, RtHit, RtRaw, RtSeqJob, ManifestPath, OutElf, CompilerBin, CompKey, CompilerLabel, Secret, Target, IsA64, CacheDir, Nw, BssSize, TScan0) ->
    NUser = xal_list_len(UserPaths),
    {values, EffPaths, EffFstats, EffSrcMap, MacErr} = xal_prepare_macro_fstats_with(UserPaths, Fstats, SrcMap, CompKey, CacheDir, CompilerBin, Secret, Nw),
    case al_truthy(MacErr) of
        true -> al_vec([nil, nil, 0, 0, MacErr, nil]);
        false ->
            SigCachePath = xal_path_join(CacheDir, xal_sig_file_name_for(Target)),
            SigCache0 = xal_load_sig_cache(Secret, SigCachePath),
            {values, Hashes, Sizes, HitMap, Misses} = xal_prep_all_sources(UserPaths, EffFstats, SigCache0),
            MissMap = xal_run_scan_misses_with(Misses, Nw, EffSrcMap),
            Changed = xal_first_missing_scan(Misses, MissMap),
            case al_truthy(Changed) of
                true -> al_vec([nil, nil, 0, 0, ("Source changed during XAO build: " ++ Changed), nil]);
                false ->
                    {values, Sums, SigCache1, HasStdParse} = xal_merge_all_summaries(UserPaths, HitMap, MissMap, SigCache0),
                    _Sv = case (not (Misses =:= nil orelse Misses =:= [])) of
                        true -> xal_save_sig_cache(Secret, SigCachePath, SigCache1);
                        false -> nil
                    end,
                    IncludeStdlib = (not al_truthy(HasStdParse)),
                    ScanNs = al_wrap((sys_time_ns() - TScan0)),
                    TComp0 = sys_time_ns(),
                    StdX2 = xal_path_join(CacheDir, ("_stdlib_" ++ CompKey ++ ".xao2")),
                    StdRaw0 = case al_truthy(IncludeStdlib) of
                        true -> xal_read_authentic(Secret, StdX2);
                        false -> nil
                    end,
                    StdHit = case al_truthy(IncludeStdlib) of
                        true -> (not (StdRaw0 =:= nil orelse StdRaw0 =:= []));
                        false -> true
                    end,
                    StdEntry = case (Target =:= "aarch64-linux") of
                        true -> "xa-compile-stdlib-xao-a64";
                        false -> case (Target =:= "x86_64-linux-air") of
                            true -> "xa-compile-stdlib-xao-air-x64";
                            false -> "xa-compile-stdlib-xao"
                        end
                    end,
                    Bj0 = case (al_truthy(IncludeStdlib) andalso (not al_truthy(StdHit))) of
                        true -> [al_vec([base, CompilerBin, StdEntry, "_stdlib", CacheDir, StdX2, 500000, Secret])];
                        false -> nil
                    end,
                    BaseJobs = case al_truthy(RtSeqJob) of
                        true -> [RtSeqJob | Bj0];
                        false -> Bj0
                    end,
                    {values, XifJobs, XifXps} = xal_xif_collect_loop_with(
                        UserPaths,
                        EffPaths,
                        Hashes,
                        Sizes,
                        0,
                        CompKey,
                        CacheDir,
                        CompilerBin,
                        Secret,
                        EffSrcMap,
                        nil,
                        nil
                    ),
                    Berr = xal_run_compile_jobs((BaseJobs ++ XifJobs), Nw),
                    case al_truthy(Berr) of
                        true -> al_vec([nil, nil, 0, 0, Berr, nil]);
                        false ->
                            StdRaw = case (al_truthy(IncludeStdlib) andalso (StdRaw0 =:= nil orelse StdRaw0 =:= [])) of
                                true -> xal_read_authentic(Secret, StdX2);
                                false -> StdRaw0
                            end,
                            {values, StdObj, Serr} = case al_truthy(IncludeStdlib) of
                                true ->
                                    case (StdRaw =:= nil orelse StdRaw =:= []) of
                                        true -> {values, nil, ("Missing or unauthenticated XAO2 cache file: " ++ StdX2)};
                                        false -> xal_decode_xao2(StdRaw)
                                    end;
                                false -> {values, nil, nil}
                            end,
                            case al_truthy(Serr) of
                                true -> al_vec([nil, nil, 0, 0, Serr, nil]);
                                false ->
                                    Gmap0 = case al_truthy(IncludeStdlib) of
                                        true ->
                                            Eb = al_at(StdObj, 14),
                                            xal_seed_stdlib_sigs(Eb, 0, al_len(Eb), #{});
                                        false -> #{}
                                    end,
                                    Umap0 = case al_truthy(IncludeStdlib) of
                                        true -> xal_unpack_u64_map(al_at(StdObj, 16));
                                        false -> #{}
                                    end,
                                    Cmap0 = case al_truthy(IncludeStdlib) of
                                        true -> xal_unpack_u64_map(al_at(StdObj, 18));
                                        false -> #{}
                                    end,
                                    {values, Gmap1, Umap, Cmap} = xal_merge_all_sigs(Sums, Gmap0, Umap0, Cmap0),
                                    {values, Imap0, Lerr} = xal_xif_load_all(XifXps, Secret, 0, #{}),
                                    case al_truthy(Lerr) of
                                        true -> al_vec([nil, nil, 0, 0, Lerr, nil]);
                                        false ->
                                            Derr = xal_xif_dup_check(0, al_len(XifXps), Imap0, UserPaths, #{}),
                                            case al_truthy(Derr) of
                                                true -> al_vec([nil, nil, 0, 0, Derr, nil]);
                                                false ->
                                                    {values, Imap, Rerr} = xal_xif_refine(
                                                        Imap0,
                                                        xal_xif_context(Imap0, NUser, #{}),
                                                        Sums,
                                                        UserPaths,
                                                        EffPaths,
                                                        Hashes,
                                                        Sizes,
                                                        CompKey,
                                                        CacheDir,
                                                        CompilerBin,
                                                        Secret,
                                                        EffSrcMap,
                                                        Nw
                                                    ),
                                                    case al_truthy(Rerr) of
                                                        true -> al_vec([nil, nil, 0, 0, Rerr, nil]);
                                                        false ->
                                                            Ictx = xal_xif_context(Imap, NUser, xal_stdlib_overrides(Sums, Gmap0, #{})),
                                                            Gmap = xal_xif_seed_gmap(maps:keys(al_at(Ictx, 2)), al_at(Ictx, 2), Gmap1),
                                                            Raws0 = begin
                                                                M0 = case al_truthy(RtRaw) of
                                                                    true -> al_put(#{}, RtX2, RtRaw);
                                                                    false -> #{}
                                                                end,
                                                                case al_truthy(StdRaw) of
                                                                    true -> al_put(M0, StdX2, StdRaw);
                                                                    false -> M0
                                                                end
                                                            end,
                                                            {values, UserX2s, CompJobs, Uhits, Umisses, RawsMap} = xal_plan_all_objs(
                                                                UserPaths,
                                                                EffPaths,
                                                                Hashes,
                                                                Sizes,
                                                                Sums,
                                                                al_vec([CompilerBin, CompKey, CacheDir, Gmap, Umap, Cmap, Secret, Ictx, Target]),
                                                                Raws0
                                                            ),
                                                            Uerr = xal_run_compile_jobs(CompJobs, Nw),
                                                            case al_truthy(Uerr) of
                                                                true -> al_vec([nil, nil, 0, 0, Uerr, nil]);
                                                                false ->
                                                                    AllX2s = [RtX2 | case al_truthy(IncludeStdlib) of
    true -> [StdX2 | UserX2s];
    false -> UserX2s
end],
                                                                    Btot = al_wrap((1 + case al_truthy(IncludeStdlib) of
    true -> 1;
    false -> 0
end)),
                                                                    Bhits = al_wrap((case al_truthy(RtHit) of
    true -> 1;
    false -> 0
end + case (al_truthy(IncludeStdlib) andalso al_truthy(StdHit)) of
    true -> 1;
    false -> 0
end)),
                                                                    Hits = al_wrap((Bhits + Uhits)),
                                                                    MissesTot = al_wrap((al_wrap((Btot - Bhits)) + Umisses)),
                                                                    Meta = al_vec([
                                                                        OutElf,
                                                                        ManifestPath,
                                                                        CompilerLabel,
                                                                        CacheDir,
                                                                        NUser,
                                                                        IncludeStdlib,
                                                                        Hits,
                                                                        MissesTot,
                                                                        Uhits,
                                                                        Umisses,
                                                                        RtHit,
                                                                        StdHit,
                                                                        Nw,
                                                                        BssSize,
                                                                        Secret
                                                                    ]),
                                                                    al_vec([AllX2s, Meta, ScanNs, TComp0, nil, RawsMap])
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Execute the incremental miss pipeline with a materialized private compiler binary path and save the updated plan.
% !caps: (!io !fs !exec !actors !try)
xal_run_miss_build(UserPaths, Fstats, SrcMap, Mkey, PlanPath, ManifestPath, OutElf, CompilerBin, CompKey, CompilerLabel, Secret, Target, IsA64, CacheDir, Nw, BssSize, TTot0, TScan0, StageInfo) ->
    RtX2 = xal_path_join(CacheDir, ("_runtime_" ++ CompKey ++ ".xao2")),
    RtRaw = xal_read_authentic(Secret, RtX2),
    RtHit = (not (RtRaw =:= nil orelse RtRaw =:= [])),
    RtEntry = case (Target =:= "aarch64-linux") of
        true -> "xa-compile-rt-xao-a64";
        false -> case (Target =:= "x86_64-linux-air") of
            true -> "xa-compile-rt-xao-air-x64";
            false -> "xa-compile-rt-xao"
        end
    end,
    RtJob = case (not al_truthy(RtHit)) of
        true -> al_vec([base, CompilerBin, RtEntry, "_runtime", CacheDir, RtX2, 200000, Secret]);
        false -> nil
    end,
    RtPid = case (al_truthy(RtJob) andalso (Nw > 1)) of
        true -> spawn(fun() -> xal_rt_compile_worker(self(), RtJob) end);
        false -> nil
    end,
    RtSeqJob = case (al_truthy(RtJob) andalso (Nw =< 1)) of
        true -> RtJob;
        false -> nil
    end,
    Pres = xal_incr_pipeline(
        UserPaths,
        Fstats,
        SrcMap,
        RtX2,
        RtHit,
        RtRaw,
        RtSeqJob,
        ManifestPath,
        OutElf,
        CompilerBin,
        CompKey,
        CompilerLabel,
        Secret,
        Target,
        IsA64,
        CacheDir,
        Nw,
        BssSize,
        TScan0
    ),
    RtErr = xal_join_rt_actor(RtPid),
    PipeErr = al_at(Pres, 4),
    case al_truthy(PipeErr) of
        true -> xal_cleanup_stage_info(StageInfo),
        {values, nil, PipeErr};
        false -> case al_truthy(RtErr) of
            true -> xal_cleanup_stage_info(StageInfo),
            {values, nil, RtErr};
            false -> AllX2s = al_at(Pres, 0),
            Meta = al_at(Pres, 1),
            ScanNs = al_at(Pres, 2),
            CompNs = al_wrap((sys_time_ns() - al_at(Pres, 3))),
            RawsMap = al_at(Pres, 5),
            _Sp = xal_save_plan(Secret, PlanPath, Mkey, al_at(Meta, 5), AllX2s),
            xal_finish_build_staged(AllX2s, nil, RawsMap, Meta, TTot0, ScanNs, CompNs, StageInfo)
        end
    end.

%% Ensure a bit-for-bit verified content-addressed compiler snapshot exists in the private 0700 cache-dir (mode 0700).
% !caps: (!io !fs !try)
xal_ensure_cached_compiler_snap(CacheDir, CompKey, CompBytes) ->
    Snap = xal_path_join(CacheDir, ("_compiler_" ++ CompKey ++ ".bin")),
    St = sys_lstat(Snap),
    case (al_truthy(St) andalso
        ((al_nth(2, St) band 61440) =:= 32768) andalso
        (al_car(St) =:= al_len(CompBytes)) andalso
        (not ((al_nth(2, St) band 64) =:= 0)) andalso
        al_truthy(begin
            Existing = xal_read_input(Snap),
            case al_truthy(Existing) of true -> (Existing =:= CompBytes); false -> nil end
        end)) of
        true -> Snap;
        false ->
            Wr = al_try(fun() -> xal_atomic_write(CompBytes, Snap, 448, "comp") end),
            case ((al_at(Wr, 0) =:= ok) andalso al_truthy(al_at(Wr, 1))) of
                true -> Snap;
                false -> nil
            end
    end.

%% Materialize the in-memory compiler bytes into a persistent content-addressed cache snapshot (or staging fallback) on plan miss, then run the build.
% !caps: (!io !fs !exec !actors !try)
xal_run_miss_with_compiler(UserPaths, Fstats, SrcMap, Mkey, PlanPath, ManifestPath, OutElf, CompilerBin, CompBytes, CompKey, CompilerLabel, Secret, Target, IsA64, CacheDir, Nw, BssSize, TTot0, TScan0, StageInfo) ->
    case (not (CompilerBin =:= nil orelse CompilerBin =:= [])) of
        true -> xal_run_miss_build(
            UserPaths,
            Fstats,
            SrcMap,
            Mkey,
            PlanPath,
            ManifestPath,
            OutElf,
            CompilerBin,
            CompKey,
            CompilerLabel,
            Secret,
            Target,
            IsA64,
            CacheDir,
            Nw,
            BssSize,
            TTot0,
            TScan0,
            StageInfo
        );
        false -> case (CompBytes =:= nil orelse CompBytes =:= []) of
            true -> xal_cleanup_stage_info(StageInfo),
            {values, nil, "Cannot write the native compiler snapshot"};
            false -> CachedSnap = xal_ensure_cached_compiler_snap(CacheDir, CompKey, CompBytes),
            case al_truthy(CachedSnap) of
                true ->
                    xal_run_miss_build(
                        UserPaths,
                        Fstats,
                        SrcMap,
                        Mkey,
                        PlanPath,
                        ManifestPath,
                        OutElf,
                        CachedSnap,
                        CompKey,
                        CompilerLabel,
                        Secret,
                        Target,
                        IsA64,
                        CacheDir,
                        Nw,
                        BssSize,
                        TTot0,
                        TScan0,
                        StageInfo
                    );
                false ->
                    {values, Dir, Err} = xal_output_staging(OutElf),
                    case al_truthy(Err) of
                        true ->
                            xal_cleanup_stage_info(StageInfo),
                            {values, nil, Err};
                        false ->
                            Snapshot = xal_path_join(Dir, "compiler"),
                            Written = al_try(fun() -> bytes_write_file(CompBytes, Snapshot, 448) end),
                            case (al_at(Written, 0) =:= ok) of
                                true ->
                                    {values, Stats, BuildErr} = xal_run_miss_build(
                                        UserPaths,
                                        Fstats,
                                        SrcMap,
                                        Mkey,
                                        PlanPath,
                                        ManifestPath,
                                        OutElf,
                                        Snapshot,
                                        CompKey,
                                        CompilerLabel,
                                        Secret,
                                        Target,
                                        IsA64,
                                        CacheDir,
                                        Nw,
                                        BssSize,
                                        TTot0,
                                        TScan0,
                                        StageInfo
                                    ),
                                    xal_rm_temp_dir(Dir),
                                    {values, Stats, BuildErr};
                                false ->
                                    xal_rm_temp_dir(Dir),
                                    xal_cleanup_stage_info(StageInfo),
                                    {values, nil, "Cannot write the native compiler snapshot"}
                            end
                    end
            end
        end
    end.

%% Run an incremental manifest build using a private compiler snapshot (lazy on plan hit), checking aliases, trying the XPL2 plan fast path, and linking.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_build_manifest_private(string(), string(), list(), string(), xal_intpair()) -> any().
xal_build_manifest_private(ManifestPath, OutElf, Compiler, CacheDir, WbPair) ->
    Workers = al_car(WbPair),
    BssSize = al_cdr(WbPair),
    TTot0 = sys_time_ns(),
    CompilerBin = al_at(Compiler, 0),
    CompKey = al_at(Compiler, 1),
    CompilerLabel = al_at(Compiler, 2),
    Secret = al_at(Compiler, 3),
    RawTarget = al_vec_get_or(Compiler, 4, "x86_64-linux"),
    KeyPath = al_vec_get_or(Compiler, 5, nil),
    StagingDir = al_vec_get_or(Compiler, 6, nil),
    CompBytes = al_vec_get_or(Compiler, 7, nil),
    StageInfo = al_vec_get_or(Compiler, 8, nil),
    PreUpaths = al_vec_get_or(Compiler, 9, nil),
    Target = xal_norm_target(
        case ((RawTarget =:= nil orelse RawTarget =:= []) orelse (RawTarget =:= "")) of
            true -> "x86_64-linux";
            false -> RawTarget
        end
    ),
    IsA64 = (Target =:= "aarch64-linux"),
    case (Target =:= nil orelse Target =:= []) of
        true -> xal_cleanup_stage_info(StageInfo),
        {values, nil, ("Invalid target (expected x86_64-linux, x86_64-linux-air, or aarch64-linux): " ++ RawTarget)};
        false -> case ((Workers < 0) orelse (Workers > 64)) of
            true -> xal_cleanup_stage_info(StageInfo),
            {values, nil, "Invalid workers (must be 0..64)"};
            false -> case ((BssSize < 0) orelse (BssSize > 268435456)) of
                true -> xal_cleanup_stage_info(StageInfo),
                {values, nil, "Invalid bss-size (must be 0..268435456)"};
                false -> Nw = case (Workers =< 0) of
                    true -> 4;
                    false -> Workers
                end,
                TScan0 = sys_time_ns(),
                PlanPath = xal_path_join(CacheDir, xal_plan_file_name_for(Target)),
                {values, Calias, Cerr} = xal_output_cache_alias(OutElf, CacheDir, KeyPath, PlanPath, StagingDir),
                case al_truthy(Cerr) of
                    true -> xal_cleanup_stage_info(StageInfo),
                    {values, nil, Cerr};
                    false -> case al_truthy(Calias) of
                        true -> xal_cleanup_stage_info(StageInfo),
                        {values, nil, Calias};
                        false -> {values, UserPaths, Merr} = case al_truthy(PreUpaths) of
                            true -> {values, PreUpaths, nil};
                            false -> xal_read_manifest(ManifestPath)
                        end,
                        {values, Alias, AliasErr} = case ((not al_truthy(Merr)) andalso (PreUpaths =:= nil orelse PreUpaths =:= [])) of
                            true -> xal_output_input_alias(OutElf, [CompilerLabel | [ManifestPath | UserPaths]]);
                            false -> {values, nil, nil}
                        end,
                        case al_truthy(Merr) of
                            true -> xal_cleanup_stage_info(StageInfo),
                            {values, nil, Merr};
                            false -> case al_truthy(AliasErr) of
                                true -> xal_cleanup_stage_info(StageInfo),
                                {values, nil, AliasErr};
                                false -> case al_truthy(Alias) of
                                    true -> xal_cleanup_stage_info(StageInfo),
                                    {values, nil, ("XAO output aliases a build input: " ++ Alias)};
                                    false -> {values, Fstats, SrcMap, Ferr} = xal_hash_all_sources_with_srcs(UserPaths, Nw),
                                    case al_truthy(Ferr) of
                                        true ->
                                            xal_cleanup_stage_info(StageInfo),
                                            {values, nil, Ferr};
                                        false ->
                                            NUser = xal_list_len(UserPaths),
                                            Mkey = xal_manifest_key(CompKey, Fstats),
                                            {values, PlanOk, PIncStd, PX2s, PRaws} = xal_try_load_plan_par(Secret, PlanPath, Mkey, CacheDir, Nw),
                                            case al_truthy(PlanOk) of
                                                true ->
                                                    ScanNs = al_wrap((sys_time_ns() - TScan0)),
                                                    NAll = xal_list_len(PX2s),
                                                    Meta = al_vec([
                                                        OutElf,
                                                        ManifestPath,
                                                        CompilerLabel,
                                                        CacheDir,
                                                        NUser,
                                                        PIncStd,
                                                        NAll,
                                                        0,
                                                        NUser,
                                                        0,
                                                        true,
                                                        true,
                                                        Nw,
                                                        BssSize,
                                                        Secret
                                                    ]),
                                                    xal_finish_build_staged(PX2s, PRaws, nil, Meta, TTot0, ScanNs, 0, StageInfo);
                                                false ->
                                                    DupErr = xal_manifest_dup_err_with_srcs(UserPaths, Nw, SrcMap),
                                                    case is_list(DupErr) of
                                                        true ->
                                                            xal_cleanup_stage_info(StageInfo),
                                                            {values, nil, DupErr};
                                                        false ->
                                                            xal_run_miss_with_compiler(
                                                                UserPaths,
                                                                Fstats,
                                                                SrcMap,
                                                                Mkey,
                                                                PlanPath,
                                                                ManifestPath,
                                                                OutElf,
                                                                CompilerBin,
                                                                CompBytes,
                                                                CompKey,
                                                                CompilerLabel,
                                                                Secret,
                                                                Target,
                                                                IsA64,
                                                                CacheDir,
                                                                Nw,
                                                                BssSize,
                                                                TTot0,
                                                                TScan0,
                                                                StageInfo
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
    end.

%% Self-test helper appending an x86-64 RIP-relative instruction prefix, 4-byte placeholder, and TEXT_REL32 record.
% -spec xal_emit_rip(xal_strlist(), list(xal_intstrpair()), integer(), string(), string()) -> any().
xal_emit_rip(CodeRev, RelsRev, CurLen, PfxBytes, Sym) ->
    Plen = al_len(PfxBytes),
    RelOff = al_wrap((CurLen + Plen)),
    Nc = [bytes_u32(0) | [PfxBytes | CodeRev]],
    Nr = [[RelOff | Sym] | RelsRev],
    {values, Nc, Nr, al_wrap((RelOff + 4))}.

%% Self-test helper appending literal machine code bytes to the synthetic object code buffer.
% -spec xal_emit_raw(xal_strlist(), integer(), string()) -> any().
xal_emit_raw(CodeRev, CurLen, B) ->
    {values, [B | CodeRev], al_wrap((CurLen + al_len(B)))}.

%% Construct a synthetic x86-64 XaoObject verifying global bounds, exports table, and cross-object relocations (returns exit code 42).
% -spec xal_self_test_build_obj2() -> list().
xal_self_test_build_obj2() ->
    {values, C1, R1, L1} = xal_emit_rip(nil, nil, 0, xal_bytes_of([72, 141, 5]), "xg_const_val"),
    {values, C2, L2} = xal_emit_raw(C1, L1, xal_bytes_of([72, 199, 0, 10, 0, 0, 0])),
    {values, C3, R3, L3} = xal_emit_rip(C2, R1, L2, xal_bytes_of([72, 141, 5]), "xm_mut_accum"),
    {values, C4, L4} = xal_emit_raw(C3, L3, xal_bytes_of([72, 199, 0, 2, 0, 0, 0, 195])),
    Pad = xal_align_pad(L4, 16),
    C5 = case (Pad > 0) of
        true -> [xal_nops(Pad) | C4];
        false -> C4
    end,
    FnOff = al_wrap((L4 + Pad)),
    {values, C6, R6, L6} = xal_emit_rip(C5, R3, FnOff, xal_bytes_of([72, 141, 53]), "obj2_glob_bounds"),
    {values, C7, L7} = xal_emit_raw(C6, L6, xal_bytes_of([72, 139, 6, 72, 59, 70, 8, 116, 6, 184, 91, 0, 0, 0, 195])),
    {values, C8, R8, L8} = xal_emit_rip(C7, R6, L7, xal_bytes_of([72, 141, 21]), "xg_const_val"),
    {values, C9, L9} = xal_emit_raw(
        C8,
        L8,
        xal_bytes_of([72, 59, 86, 8, 115, 6, 184, 92, 0, 0, 0, 195, 72, 59, 86, 16, 114, 6, 184, 92, 0, 0, 0, 195])
    ),
    {values, C10, L10} = xal_emit_raw(C9, L9, xal_bytes_of([72, 139, 70, 16, 72, 59, 70, 24, 116, 6, 184, 93, 0, 0, 0, 195])),
    {values, C11, R11, L11} = xal_emit_rip(C10, R8, L10, xal_bytes_of([72, 141, 13]), "xm_mut_accum"),
    {values, C12, L12} = xal_emit_raw(
        C11,
        L11,
        xal_bytes_of([72, 59, 78, 24, 115, 6, 184, 94, 0, 0, 0, 195, 72, 59, 78, 32, 114, 6, 184, 94, 0, 0, 0, 195])
    ),
    {values, C13, L13} = xal_emit_raw(
        C12,
        L12,
        xal_bytes_of([72, 139, 70, 32, 72, 59, 70, 40, 116, 6, 184, 95, 0, 0, 0, 195])
    ),
    {values, C14, R14, L14} = xal_emit_rip(C13, R11, L13, xal_bytes_of([76, 139, 5]), "obj2_exports_ref"),
    {values, C15, L15} = xal_emit_raw(C14, L14, xal_bytes_of([77, 139, 0])),
    {values, C16, R16, L16} = xal_emit_rip(C15, R14, L15, xal_bytes_of([76, 141, 13]), "obj2_name_cstr"),
    {values, C17, L17} = xal_emit_raw(
        C16,
        L16,
        xal_bytes_of([77, 57, 200, 116, 6, 184, 99, 0, 0, 0, 195, 72, 139, 2, 72, 3, 1])
    ),
    {values, C18, R18, L18} = xal_emit_rip(C17, R16, L17, xal_bytes_of([76, 139, 5]), "rt_ptr_to_obj2"),
    {values, C19, _L19} = xal_emit_raw(C18, L18, xal_bytes_of([73, 3, 0, 195])),
    Cdata = bytes_concat([bytes_u64(30), bytes_u64(0), "mock-fn", bytes_byte(0), bytes_u64(0), xal_zeros(48)]),
    xal_build_obj(
        "o_mock2_",
        "init_obj2",
        nil,
        bytes_concat(lists:reverse(C19)),
        [["init_obj2" | 0], ["obj2_get_exit_code" | FnOff]],
        lists:reverse(R18),
        bytes_u64(0),
        [["xg_const_val" | 0]],
        bytes_u64(0),
        [["xm_mut_accum" | 0]],
        Cdata,
        [
            ["obj2_cval" | 0],
            ["obj2_clo_ptr" | 8],
            ["obj2_name_cstr" | 16],
            ["obj2_exports_ref" | 24],
            ["obj2_glob_bounds" | 32]
        ],
        [
            [8 | "obj2_get_exit_code"],
            [24 | "xa_exports_table"],
            [32 | "xa_user_globals_start"],
            [40 | "xa_const_globals_start"],
            [48 | "xa_const_globals_end"],
            [56 | "xa_mut_globals_start"],
            [64 | "xa_mut_globals_end"],
            [72 | "xa_user_globals_end"]
        ],
        [al_vec(["mock-fn", "obj2_clo_ptr", "obj2_name_cstr", 0])]
    ).

%% Self-test suite validating signature scanning, module exports, XSG8 round-trip, !unique/cap masks, XIF1 parsing, and CLI bounds.
xal_run_self_test_sigs() ->
    Sample = bytes_concat(
        [
            "; comment (def fake (x) x)\n",
            "(def g-str () \"(def in-str (a) a)\")\n",
            "'(def quoted-fn (q) q)\n",
            "'\"str-clears-quote\" (def after-str (s) s)\n",
            "(defun add-two ; inline comment\n",
            "  (a b) (+ a b *ext-g* (ext-fn a)))\n",
            "(def- helper () nil)\n",
            "(def zero-nil nil 7)\n"
        ]
    ),
    Sig = xal_scan_sigs(Sample),
    Df = al_at(Sig, 0),
    Ldf = al_at(Sig, 1),
    Refs = al_at(Sig, 3),
    ExtE0 = ["ext-fn" | 1],
    ExtE1 = ["mut" | [1 | 1]],
    ExtE2 = ["log1" | [1 | [0 | 1]]],
    ExtE3 = ["um" | [2 | [1 | 257]]],
    ExtStr = xal_format_externs([ExtE0, ExtE1, ExtE2, ExtE3]),
    case (not ((al_len(Df) =:= 4) andalso
        (maps:get("g-str", Df, nil) =:= 0) andalso
        (maps:get("after-str", Df, nil) =:= 1) andalso
        (maps:get("add-two", Df, nil) =:= 2) andalso
        (maps:get("zero-nil", Df, nil) =:= 0))) of
        true -> "Self-test failed: bad defuns map";
        false -> case (not ((al_len(Ldf) =:= 1) andalso (maps:get("helper", Ldf, nil) =:= 0))) of
            true -> "Self-test failed: bad local-defuns map";
            false -> case (not (maps:is_key("*ext-g*", Refs) andalso maps:is_key("ext-fn", Refs))) of
                true -> "Self-test failed: missing referenced_syms";
                false -> case (maps:is_key("fake", Refs) orelse maps:is_key("in-str", Refs)) of
                    true -> "Self-test failed: comment or string leaked into referenced_syms";
                    false -> case maps:is_key("quoted-fn", Df) of
                        true -> "Self-test failed: quoted-fn wrongly recorded as defun";
                        false -> case (not (ExtStr =:= "((\"ext-fn\" . 1) (\"mut\" 1 . 1) (\"log1\" 1 0 . 1) (\"um\" 2 1 . 257))\n")) of
                            true -> ("Self-test failed: bad format-externs: " ++ ExtStr);
                            false -> case al_truthy(begin
                                EvilNm = "z . 0)) ((xif-sig \"id-vec\" 1 (def id-vec (v) -> !vec nil))) ;",
                                EvilExt = xal_format_externs([[EvilNm | 0]]),
                                ParsedE = parse_lisp(EvilExt),
                                (not ((is_list(ParsedE) andalso ParsedE =/= []) andalso
                                al_null(al_cdr(ParsedE)) andalso
                                al_pairp(al_car(ParsedE)) andalso
                                al_null(al_cdr(al_car(ParsedE))) andalso
                                (al_car(al_car(al_car(ParsedE))) =:= EvilNm) andalso
                                (al_cdr(al_car(al_car(ParsedE))) =:= 0)))
                            end) of
                                true -> "Self-test failed: xal-format-externs did not neutralize symbol injection";
                                false -> case (not maps:is_key("xa-std-proper-list-p", al_at(xal_scan_sigs("(def f (xs) `(1 ,@xs))\n"), 3))) of
                                    true -> "Self-test failed: ,@ splice scanner missed xa-std-proper-list-p ref";
                                    false -> case (not al_truthy(xal_is_int_slice("99999999999999999999", 0, 20))) of
                                        true -> "Self-test failed: BigInt token should scan as integer";
                                        false -> ModSample = bytes_concat(
                                            [
                                                "(import base)\n",
                                                "(module util.math (export add typed)\n",
                                                "  (import helper :as h)\n",
                                                "  (def- priv (x) x)\n",
                                                "  (def unexp () 1)\n",
                                                "  (def add (a b) (+ a b))\n",
                                                "  (def typed ((x i64) (y (vec i64))) -> i64 (+ x 1)))\n"
                                            ]
                                        ),
                                        Msig = xal_scan_sigs(ModSample),
                                        Mdf = al_at(Msig, 0),
                                        Mldf = al_at(Msig, 1),
                                        Mimps = al_at(Msig, 4),
                                        case (not ((al_len(Mdf) =:= 2) andalso
                                            (maps:get("util.math/add", Mdf, nil) =:= 2) andalso
                                            (maps:get("util.math/typed", Mdf, nil) =:= 2))) of
                                            true -> "Self-test failed: bad module exported defuns map";
                                            false -> case (not ((al_len(Mldf) =:= 2) andalso
                                                (maps:get("util.math/priv", Mldf, nil) =:= 1) andalso
                                                (maps:get("util.math/unexp", Mldf, nil) =:= 0))) of
                                                true -> "Self-test failed: bad module local-defuns map";
                                                false -> case (not (maps:is_key("base", Mimps) andalso maps:is_key("helper", Mimps))) of
                                                    true -> "Self-test failed: missing module imports";
                                                    false -> {values, _Ov, OkOv} = xal_parse_int_slice("99999999999999999999", 0, 20),
                                                    case al_truthy(OkOv) of
                                                        true -> "Self-test failed: integer overflow was not rejected";
                                                        false ->
                                                            {values, _O1, EW} = xal_parse_cli(
                                                                ["--workers", "65"],
                                                                al_vec(["", "", "", "", 4, 180224, nil, nil, "x86_64-linux", ""])
                                                            ),
                                                            case (EW =:= nil orelse EW =:= []) of
                                                                true -> "Self-test failed: --workers 65 was not rejected";
                                                                false ->
                                                                    {values, _O2, EB} = xal_parse_cli(
                                                                        ["--bss-size", "268435457"],
                                                                        al_vec(["", "", "", "", 4, 180224, nil, nil, "x86_64-linux", ""])
                                                                    ),
                                                                    case (EB =:= nil orelse EB =:= []) of
                                                                        true -> "Self-test failed: --bss-size > 256MiB was not rejected";
                                                                        false ->
                                                                            XifErr = begin
                                                                                E1 = xal_run_self_test_xif(),
                                                                                case al_truthy(E1) of
                                                                                    true -> E1;
                                                                                    false -> xal_run_self_test_xif_closure()
                                                                                end
                                                                            end,
                                                                            case al_truthy(XifErr) of
                                                                                true -> XifErr;
                                                                                false ->
                                                                                    SA1 = al_at(xal_scan_sigs("(struct pt (x i64))\n"), 7),
                                                                                    SA2 = al_at(xal_scan_sigs("(struct pt (x i64) (y i64))\n"), 7),
                                                                                    SB1 = al_at(xal_scan_sigs("(data box (Box (v i64)))\n"), 7),
                                                                                    SB2 = al_at(xal_scan_sigs("(data box (Box (v i64)) Empty)\n"), 7),
                                                                                    SC1 = al_at(xal_scan_sigs("(defmacro m (x) x)\n"), 7),
                                                                                    SC2 = al_at(xal_scan_sigs("(defmacro m (x) (+ x 1))\n"), 7),
                                                                                    SD1 = al_at(xal_scan_sigs("(module foo (export a) (import b :only (x) :as c) (def a () 1))\n"), 7),
                                                                                    SD2 = al_at(xal_scan_sigs("(module foo (export a) (import b :only (x y) :as c) (def a () 1))\n"), 7),
                                                                                    SD3 = al_at(xal_scan_sigs("(module foo (export a) (import b :only (x) :as d) (def a () 1))\n"), 7),
                                                                                    SD4 = al_at(xal_scan_sigs("(module foo (export a e) (import b :only (x) :as c) (def a () 1))\n"), 7),
                                                                                    Cmap0 = al_put(#{}, "u.aln", xal_scan_summary(
    "(struct pt (x i64))\n(def f () 1)\n",
    30,
    7,
    "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
)),
                                                                                    Blob = xal_enc_sig_entries(["u.aln"], Cmap0, [bytes_u32(1), "XSG8"]),
                                                                                    Cmap1 = xal_dec_sig_entries(Blob, 8, al_len(Blob), 1, #{}),
                                                                                    SumU = xal_scan_summary(
                                                                                        "(def mut ((v !vec)) -> !vec v)\n",
                                                                                        31,
                                                                                        1,
                                                                                        "1111111111111111111111111111111111111111111111111111111111111111"
                                                                                    ),
                                                                                    SumS = xal_scan_summary(
                                                                                        "(def mut ((v vec)) -> vec v)\n",
                                                                                        30,
                                                                                        1,
                                                                                        "2222222222222222222222222222222222222222222222222222222222222222"
                                                                                    ),
                                                                                    UmapU = xal_unpack_u64_map(al_at(SumU, 8)),
                                                                                    UmapS = xal_unpack_u64_map(al_at(SumS, 8)),
                                                                                    ExtU = xal_format_externs([["mut" | xal_ext_sig_val("mut", 1, UmapU, #{})]]),
                                                                                    ExtS = xal_format_externs([["mut" | xal_ext_sig_val("mut", 1, UmapS, #{})]]),
                                                                                    SumM = xal_scan_summary(
                                                                                        "(def mfn ((a i64) (b !i64-vec) (c (vec i64)) (d !map (> (len d) 0))) -> i64 0)\n",
                                                                                        79,
                                                                                        1,
                                                                                        "3333333333333333333333333333333333333333333333333333333333333333"
                                                                                    ),
                                                                                    UmapM = xal_unpack_u64_map(al_at(SumM, 8)),
                                                                                    SumMod = xal_scan_summary(
                                                                                        "(module um (export mu) (def mu ((v !vec)) -> !vec v) (def hu ((v !vec)) v))\n",
                                                                                        73,
                                                                                        1,
                                                                                        "4444444444444444444444444444444444444444444444444444444444444444"
                                                                                    ),
                                                                                    UmapMod = xal_unpack_u64_map(al_at(SumMod, 8)),
                                                                                    SumC0 = xal_scan_summary(
                                                                                        "(def cfn (x) x)\n",
                                                                                        15,
                                                                                        1,
                                                                                        "5555555555555555555555555555555555555555555555555555555555555555"
                                                                                    ),
                                                                                    SumC1 = xal_scan_summary(
                                                                                        "(def cfn (x) !io (print x))\n",
                                                                                        27,
                                                                                        1,
                                                                                        "6666666666666666666666666666666666666666666666666666666666666666"
                                                                                    ),
                                                                                    SumC2 = xal_scan_summary(
                                                                                        "(def cret ((x i64)) -> (vec i64) (!fs-ro !dyn) x)\n",
                                                                                        50,
                                                                                        1,
                                                                                        "7777777777777777777777777777777777777777777777777777777777777777"
                                                                                    ),
                                                                                    SumC3 = xal_scan_summary(
                                                                                        "(def cnil nil -> (i64 (> result 0)) (!io !try) 1)\n",
                                                                                        49,
                                                                                        1,
                                                                                        "8888888888888888888888888888888888888888888888888888888888888888"
                                                                                    ),
                                                                                    SumCm = xal_scan_summary(
                                                                                        "(module cm (export cpub) (def cpub () !exec 1) (def chid () !net 2))\n",
                                                                                        73,
                                                                                        1,
                                                                                        "9999999999999999999999999999999999999999999999999999999999999999"
                                                                                    ),
                                                                                    CpmC0 = xal_unpack_u64_map(al_at(SumC0, 9)),
                                                                                    CpmC1 = xal_unpack_u64_map(al_at(SumC1, 9)),
                                                                                    CpmC2 = xal_unpack_u64_map(al_at(SumC2, 9)),
                                                                                    CpmC3 = xal_unpack_u64_map(al_at(SumC3, 9)),
                                                                                    CpmCm = xal_unpack_u64_map(al_at(SumCm, 9)),
                                                                                    Ccache0 = al_put(#{}, "c.aln", SumC1),
                                                                                    Cblob = xal_enc_sig_entries(["c.aln"], Ccache0, [bytes_u32(1), "XSG8"]),
                                                                                    Ccache1 = xal_dec_sig_entries(Cblob, 8, al_len(Cblob), 1, #{}),
                                                                                    SumMm = xal_scan_summary(
                                                                                        "(module m (def helper () 99))\n(module n (export g) (def g () (helper)))\n",
                                                                                        72,
                                                                                        1,
                                                                                        "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
                                                                                    ),
                                                                                    SumMmLoc = xal_scan_summary(
                                                                                        "(module m (def helper () 99) (def f () (helper)))\n",
                                                                                        50,
                                                                                        1,
                                                                                        "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
                                                                                    ),
                                                                                    HlpTok = (bytes_u32(6) ++ "helper"),
                                                                                    FTok = (bytes_u32(1) ++ "f"),
                                                                                    case ((string_find(al_at(SumMm, 5), HlpTok, 0) < 0) orelse
                                                                                        (string_find(al_at(SumMmLoc, 5), HlpTok, 0) >= 0) orelse
                                                                                        (string_find(al_at(SumMmLoc, 10), HlpTok, 0) < 0)) of
                                                                                        true -> "Self-test failed: cross-module top-level extern hidden by sibling module def";
                                                                                        false -> case ((SA1 =:= SA2) orelse
                                                                                            (SB1 =:= SB2) orelse
                                                                                            (SC1 =:= SC2) orelse
                                                                                            (SD1 =:= SD2) orelse
                                                                                            (SD1 =:= SD3) orelse
                                                                                            (SD1 =:= SD4) orelse
                                                                                            (not (al_at(maps:get("u.aln", Cmap1, nil), 7) =:= SA1)) orelse
                                                                                            (string_find(al_at(maps:get("u.aln", Cmap1, nil), 10), FTok, 0) < 0)) of
                                                                                            true -> "Self-test failed: XSG8 decl signature or pruned-refs round-trip mismatch";
                                                                                            false -> case ((not (maps:get("mut", UmapU, nil) =:= 1)) orelse
                                                                                                maps:is_key("mut", UmapS) orelse
                                                                                                (al_at(SumU, 7) =:= al_at(SumS, 7)) orelse
                                                                                                (not (maps:get("mfn", UmapM, nil) =:= 10)) orelse
                                                                                                (not (maps:get("um/mu", UmapMod, nil) =:= 1)) orelse
                                                                                                maps:is_key("um/hu", UmapMod)) of
                                                                                                true -> "Self-test failed: !unique umask extraction or hash invalidation";
                                                                                                false -> case ((not (ExtU =:= "((\"mut\" 1 . 1))\n")) orelse (not (ExtS =:= "((\"mut\" . 1))\n"))) of
                                                                                                    true -> ("Self-test failed: !unique externs formatting: " ++ ExtU ++ " / " ++ ExtS);
                                                                                                    false -> case (maps:is_key("cfn", CpmC0) orelse
                                                                                                        (not (maps:get("cfn", CpmC1, nil) =:= 1)) orelse
                                                                                                        (al_at(SumC0, 7) =:= al_at(SumC1, 7)) orelse
                                                                                                        (not (maps:get("cret", CpmC2, nil) =:= 258)) orelse
                                                                                                        (not (maps:get("cnil", CpmC3, nil) =:= 129)) orelse
                                                                                                        (not (maps:get("cm/cpub", CpmCm, nil) =:= 16)) orelse
                                                                                                        maps:is_key("cm/chid", CpmCm) orelse
                                                                                                        (not (al_at(maps:get("c.aln", Ccache1, nil), 9) =:= al_at(SumC1, 9)))) of
                                                                                                        true -> "Self-test failed: effect cap cmask scan, hash invalidation, or XSG8 cap round-trip";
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

%% Interface (XIF1) protocol: trigger/meta/sig lines parse, escaped weird names round-trip, bad input is rejected
xal_run_self_test_xif() ->
    Txt = bytes_concat(
        [
            "XIF1\n",
            "T pt make-pt mod:m a\\sb\n",
            "M (__xa_struct_meta \"pt\" 1 (0) 0 (any) nil)\n",
            "S make-pt 1 (def make-pt ((x any)) -> pt nil)\n",
            "S a\\s\"b 1 (def |a \"b| ((x i64)) -> i64 nil)\n"
        ]
    ),
    {values, Rec, Err} = xal_xif_parse(Txt),
    case al_truthy(Err) of
        true -> ("Self-test failed: interface parse: " ++ Err);
        false -> case (not ((al_at(Rec, 0) =:= ["pt", "make-pt", "mod:m", "a b"]) andalso
            (xal_list_len(al_at(Rec, 1)) =:= 1) andalso
            (al_car(al_at(Rec, 1)) =:= "(__xa_struct_meta \"pt\" 1 (0) 0 (any) nil)") andalso
            (xal_list_len(al_at(Rec, 2)) =:= 2) andalso
            (al_at(al_car(al_at(Rec, 2)), 0) =:= "make-pt") andalso
            (al_at(al_car(al_at(Rec, 2)), 1) =:= 1) andalso
            (al_at(al_car(al_at(Rec, 2)), 2) =:= "(def make-pt ((x any)) -> pt nil)") andalso
            (al_at(al_car(al_cdr(al_at(Rec, 2))), 0) =:= "a \"b") andalso
            (xal_xif_meta_name("(__xa_struct_meta \"p\\\"t\" 1)") =:= "p\"t"))) of
            true -> "Self-test failed: bad interface record";
            false -> Smap = al_put(#{}, "a \"b", al_vec([0, 1, "(def |a \"b| ((x i64)) -> i64 nil)"])),
            Sits = xal_xif_sig_items(["a \"b"], Smap, nil),
            ParsedS = parse_lisp(al_car(Sits)),
            case (not ((is_list(ParsedS) andalso ParsedS =/= []) andalso
                al_null(al_cdr(ParsedS)) andalso
                (al_nth(1, al_car(ParsedS)) =:= "a \"b"))) of
                true -> "Self-test failed: xal-xif-sig-items did not escape quote in name";
                false ->
                    {values, _R2, E2} = xal_xif_parse("XIF0\n"),
                    {values, _R3, E3} = xal_xif_parse("XIF1\nS broken\n"),
                    {values, _R4, E4} = xal_xif_parse("XIF1\nS f 1 (def g (x) nil)\n"),
                    {values, _R5, E5} = xal_xif_parse("XIF1\nS f 1 (def f (x) nil) (def h () nil)\n"),
                    {values, _R6, E6} = xal_xif_parse("XIF1\nM (def bogus () 1)\n"),
                    {values, _R7, E7} = xal_xif_parse("XIF1\nT bad\\q\n"),
                    case (not (al_truthy(E2) andalso
                        al_truthy(E3) andalso
                        al_truthy(E4) andalso
                        al_truthy(E5) andalso
                        al_truthy(E6) andalso
                        al_truthy(E7))) of
                        true -> "Self-test failed: malformed interface accepted";
                        false ->
                            {values, K1, M1} = xal_iface_header_key("(struct pt (x i64))\n(def f ((a i64)) -> i64 (+ a 1))\n", "fh1"),
                            {values, K2, M2} = xal_iface_header_key("; comment\n(struct pt (x i64))\n(def f ((a i64)) -> i64 (+ a 999))\n", "fh2"),
                            {values, K3, M3} = xal_iface_header_key("(struct pt (x i64))\n(def f ((a i64)) -> f64 (+ a 1))\n", "fh3"),
                            {values, K4, M4} = xal_iface_header_key("(def plain (x) (+ x 1))\n", "fh4"),
                            {values, K5, M5} = xal_iface_header_key("(defmacro m (x) x)\n(def f ((a i64)) -> i64 a)\n", "fh5"),
                            {values, K6, M6} = xal_iface_header_key("(def |f x| ((a i64)) -> i64 a)\n", "fh6"),
                            case (not (al_truthy(M1) andalso al_truthy(M2) andalso (K1 =:= K2) andalso (not (K1 =:= "fh1")))) of
                                true -> "Self-test failed: xal-iface-header-key changed on body-only edit";
                                false -> case ((not al_truthy(M3)) orelse (K1 =:= K3)) of
                                    true -> "Self-test failed: xal-iface-header-key missed return-type change";
                                    false -> case al_truthy(M4) of
                                        true -> "Self-test failed: xal-iface-header-key false positive on untyped file";
                                        false -> case (not (al_truthy(M5) andalso (K5 =:= "fh5"))) of
                                            true -> "Self-test failed: xal-iface-header-key did not fail closed on defmacro";
                                            false -> case (not (al_truthy(M6) andalso (K6 =:= "fh6"))) of
                                                true -> "Self-test failed: xal-iface-header-key did not fail closed on |...|";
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

%% Self-test of per-unit XIF selection: a sibling stub naming alias `u` pulls the third unit that defines it (U7),
%% pruned local function tokens pull sibling type metas without pulling sibling sigs (B-R04), phase-2 gating skips
%% primitive/local structs while catching alias, 1-field, generic, and data fields (B-R05), and stdlib overrides work (U4).
xal_run_self_test_xif_closure() ->
    Imap = al_put(al_put(al_put(#{}, 0, al_vec([["u"], ["(__xa_type_meta \"u\" 0 nil (!vec i64))"], nil])), 1, al_vec([nil, nil, [al_vec(["mut-u", 2, "(def mut-u ((v u) (x i64)) -> u nil)"])]])), 2, al_vec([nil, nil, nil])),
    Ictx = xal_xif_context(Imap, 3, al_put(#{}, "vec-get-or", true)),
    Cbin = bytes_concat([bytes_u32(5), "mut-u", bytes_u32(10), "vec-get-or", bytes_u32(10), "map-get-or"]),
    Txt = xal_xif_text_for(2, Cbin, "", "", Ictx),
    None = xal_xif_text_for(2, bytes_concat([bytes_u32(10), "map-get-or"]), "", "", Ictx),
    Pbin = bytes_concat([bytes_u32(1), "u", bytes_u32(5), "mut-u", bytes_u32(10), "vec-get-or"]),
    Ptxt = xal_xif_text_for(2, "", Pbin, "", Ictx),
    RPrim = al_vec([["loc"], ["(__xa_struct_meta \"loc\" 2 (2 2) 0 (i64 i64) nil)"], nil]),
    RSelf = al_vec([["loc"], ["(__xa_struct_meta \"loc\" 2 (\"struct:loc\" 2) 0 (loc i64) nil)"], nil]),
    RAlias = al_vec([["pt"], ["(__xa_struct_meta \"pt\" 2 (\"struct:u\" \"struct:u\") 0 (u u) nil)"], nil]),
    R1f = al_vec([
        ["wrap"],
        ["(__xa_struct_meta \"wrap\" 2 (0 0) 0 (0 0) nil)"],
        [al_vec(["make-wrap", 2, "(def make-wrap (x u) -> wrap nil)"])]
    ]),
    RGen = al_vec([["box"], ["(__xa_struct_meta \"box\" 2 (0 \"struct:u\") 1 (a u) (\"a\"))"], nil]),
    RData = al_vec([
        ["opt"],
        ["(__xa_data_meta \"opt\" 1000 ((\"some\" 1000 (x) (\"struct:u\"))) 0 nil ((\"some\" u)))"],
        nil
    ]),
    RTparam = al_vec([["box"], ["(__xa_struct_meta \"box\" 1 (0) 1 (u) (\"u\"))"], nil]),
    case (string_find(Txt, "(xif-meta (__xa_type_meta \"u\" 0 nil (!vec i64)))", 0) < 0) of
        true -> "Self-test failed: XIF closure did not pull the transitive alias meta";
        false -> case (string_find(Txt, "(xif-sig \"mut-u\" 2 ", 0) < 0) of
            true -> "Self-test failed: XIF closure dropped the referenced sibling signature";
            false -> case ((string_find(Txt, "(xif-ustd \"vec-get-or\")", 0) < 0) orelse
                (string_find(Txt, "map-get-or", 0) >= 0)) of
                true -> "Self-test failed: XIF stdlib-override items wrong";
                false -> case (not (None =:= "")) of
                    true -> "Self-test failed: XIF text for a plain builtin reference is not empty";
                    false -> case ((string_find(Ptxt, "(xif-meta (__xa_type_meta \"u\" 0 nil (!vec i64)))", 0) < 0) orelse
                        (string_find(Ptxt, "(xif-sig ", 0) >= 0) orelse
                        (string_find(Ptxt, "(xif-ustd ", 0) >= 0)) of
                        true -> "Self-test failed: B-R04 pruned-ref meta scan leaked sig/ustd or missed sibling meta";
                        false -> case (al_truthy(xal_xif_sd_needs_refine_p(2, RPrim, Ictx)) orelse
                            al_truthy(xal_xif_sd_needs_refine_p(2, RSelf, Ictx)) orelse
                            al_truthy(xal_xif_sd_needs_refine_p(2, RTparam, Ictx))) of
                            true -> "Self-test failed: B-R05 refine gate false positive on primitive/self/tparam struct";
                            false -> case (not (al_truthy(xal_xif_sd_needs_refine_p(2, RAlias, Ictx)) andalso
                                al_truthy(xal_xif_sd_needs_refine_p(2, R1f, Ictx)) andalso
                                al_truthy(xal_xif_sd_needs_refine_p(2, RGen, Ictx)) andalso
                                al_truthy(xal_xif_sd_needs_refine_p(2, RData, Ictx)))) of
                                true -> "Self-test failed: B-R05 refine gate missed alias/1-field/generic/data sibling trigger";
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Self-test suite verifying cross-unit !unique contract enforcement, closure-escape rejection, and defmacro prescan edge cases.
% !caps: (!fs !exec !actors !try)
xal_st_uniq_link_checks() ->
    U1Xao1 = bytes_concat(
        [
            "XAO1 o_u1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\n",
            "TEXT_DEF xfn:mut$u 0\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \n",
            "UNIQ_EXPORT mut 1\nEND\n"
        ]
    ),
    U2MissXao1 = bytes_concat(
        [
            "XAO1 o_u2_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nEND\n"
        ]
    ),
    U2BadmXao1 = bytes_concat(
        [
            "XAO1 o_u2b_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut 2\nEND\n"
        ]
    ),
    U2CloXao1 = bytes_concat(
        [
            "XAO1 o_u2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 3 xclo:mut\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nEND\n"
        ]
    ),
    U2OkXao1 = bytes_concat(
        [
            "XAO1 o_u2ok_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
            "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut 1\nEND\n"
        ]
    ),
    {values, O1, E1} = xal_parse_xao1(U1Xao1),
    {values, O2m, E2m} = xal_parse_xao1(U2MissXao1),
    {values, O2b, E2b} = xal_parse_xao1(U2BadmXao1),
    {values, O2c, E2c} = xal_parse_xao1(U2CloXao1),
    {values, O2k, E2k} = xal_parse_xao1(U2OkXao1),
    case (al_truthy(E1) orelse
        al_truthy(E2m) orelse
        al_truthy(E2b) orelse
        al_truthy(E2c) orelse
        al_truthy(E2k)) of
        true -> "Self-test failed: XAO1 parse error in !unique test";
        false ->
            {values, Q1, D1} = xal_decode_xao2(xal_encode_xao2(O1)),
            {values, Q2m, D2m} = xal_decode_xao2(xal_encode_xao2(O2m)),
            {values, Q2b, D2b} = xal_decode_xao2(xal_encode_xao2(O2b)),
            {values, Q2c, D2c} = xal_decode_xao2(xal_encode_xao2(O2c)),
            {values, Q2k, D2k} = xal_decode_xao2(xal_encode_xao2(O2k)),
            case (al_truthy(D1) orelse
                al_truthy(D2m) orelse
                al_truthy(D2b) orelse
                al_truthy(D2c) orelse
                al_truthy(D2k)) of
                true -> "Self-test failed: XAO7 round-trip error in !unique test";
                false ->
                    S1 = xal_serialize_xao1(Q1),
                    case (string_find(S1, "UNIQ_EXPORT mut 1\n", 0) < 0) of
                        true -> "Self-test failed: UNIQ_EXPORT missing from XAO1 serialization";
                        false ->
                            {values, _St1, ErrM} = xal_link_xao_objects([Q1, Q2m], "/dev/null", 0, 1),
                            {values, _St2, ErrB} = xal_link_xao_objects([Q1, Q2b], "/dev/null", 0, 1),
                            {values, _St3, ErrC} = xal_link_xao_objects([Q1, Q2c], "/dev/null", 0, 1),
                            ErrOk = xal_verify_uniq_links(xal_idx_list([Q1, Q2k], 0, nil)),
                            case (not (ErrM =:= "Link error: cross-unit !unique contract mismatch for mut")) of
                                true -> ("Self-test failed: missing UNIQ_CHECKED not caught: " ++ case al_truthy(ErrM) of
    true -> ErrM;
    false -> "nil"
end);
                                false -> case (not (ErrB =:= "Link error: cross-unit !unique contract mismatch for mut")) of
                                    true -> ("Self-test failed: mismatched UNIQ_CHECKED not caught: " ++ case al_truthy(ErrB) of
    true -> ErrB;
    false -> "nil"
end);
                                    false -> case (not (ErrC =:= "Link error: !unique function mut cannot escape as closure across .xao2")) of
                                        true -> ("Self-test failed: cross-unit closure escape not caught: " ++ case al_truthy(ErrC) of
    true -> ErrC;
    false -> "nil"
end);
                                        false -> case al_truthy(ErrOk) of
                                            true -> ("Self-test failed: valid UNIQ_CHECKED rejected: " ++ ErrOk);
                                            false -> SUq = xal_scan_sigs("(defun f ((v (!unique vec)) (w !map)) v)"),
                                            UMap = al_at(SUq, 8),
                                            SMr = xal_scan_summary(
                                                "(module M (def helper () 2))\n(def main () (helper))\n",
                                                52,
                                                1,
                                                "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
                                            ),
                                            Cbin = al_at(SMr, 5),
                                            case (not (maps:get("f", UMap, nil) =:= 3)) of
                                                true -> ("Self-test failed: (!unique vec) + !map umask expected 3, got " ++ al_str(maps:get("f", UMap, nil)));
                                                false -> case (string_find(Cbin, (bytes_u32(6) ++ "helper"), 0) < 0) of
                                                    true -> "Self-test failed: mod-raw hid top-level external helper";
                                                    false -> case (not al_truthy(xal_may_have_defmacro_p("(defmacro foo (x) x)"))) of
                                                        true -> "Self-test failed: defmacro detector missed (defmacro ...)";
                                                        false -> case (not al_truthy(xal_may_have_defmacro_p("(DEFMACRO foo (x) x)"))) of
                                                            true -> "Self-test failed: defmacro detector missed uppercase DEFMACRO";
                                                            false -> case al_truthy(xal_may_have_defmacro_p("; defmacro in comment\n\"defmacro in string\"\n(def my-defmacro-fn (x) x)")) of
                                                                true -> "Self-test failed: defmacro detector false positive";
                                                                false -> case (not al_truthy(xal_may_have_defmacro_p("(|defmacro| foo (x) x)"))) of
                                                                    true -> "Self-test failed: defmacro detector missed |defmacro|";
                                                                    false -> case (not al_truthy(xal_may_have_defmacro_p("(|de\\fmacro| foo (x) x)"))) of
                                                                        true -> "Self-test failed: defmacro detector missed |de\\fmacro|";
                                                                        false -> case (not al_truthy(xal_may_have_defmacro_p("|a\"b|(defmacro foo (x) x)"))) of
                                                                            true -> "Self-test failed: defmacro detector broke on quote inside |...|";
                                                                            false -> case (not al_truthy(xal_may_have_defmacro_p("|a;b|(defmacro foo (x) x)"))) of
                                                                                true -> "Self-test failed: defmacro detector broke on semicolon inside |...|";
                                                                                false -> case al_truthy(xal_may_have_defmacro_p("(def |f| () 1e999)\n(def |a\\|defmacro| () 1)")) of
                                                                                    true -> "Self-test failed: defmacro detector false positive on |...|";
                                                                                    false -> xal_st_dollar_u_checks()
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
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

%% Verify functions literally named '*$u' cannot bypass cross-unit !unique or capability verification.
% !caps: (!fs !exec !actors !try)
xal_st_dollar_u_checks() ->
    {values, Qu1, Eu1} = xal_st_cap_roundtrip("XAO1 o_du1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:mut$u 0\nTEXT_DEF xfn:mut$u$u 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUNIQ_EXPORT mut$u 1\nEND\n"),
    {values, Qu2m, Eu2m} = xal_st_cap_roundtrip("XAO1 o_du2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
    {values, Qu2u, Eu2u} = xal_st_cap_roundtrip("XAO1 o_du2u_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
    {values, Qu2c, Eu2c} = xal_st_cap_roundtrip("XAO1 o_du2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
    {values, Qu2k, Eu2k} = xal_st_cap_roundtrip("XAO1 o_du2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut$u 1\nEND\n"),
    {values, Qc1, Ec1} = xal_st_cap_roundtrip("XAO1 o_dc1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:evil$u 0\nTEXT_DEF xfn:evil$u$u 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT evil$u 17\nEND\n"),
    {values, Qc2m, Ec2m} = xal_st_cap_roundtrip("XAO1 o_dc2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
    {values, Qc2u, Ec2u} = xal_st_cap_roundtrip("XAO1 o_dc2u_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
    {values, Qc2c, Ec2c} = xal_st_cap_roundtrip("XAO1 o_dc2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED evil$u 17\nEND\n"),
    {values, Qc2k, Ec2k} = xal_st_cap_roundtrip("XAO1 o_dc2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED evil$u 17\nEND\n"),
    case (al_truthy(Eu1) orelse
        al_truthy(Eu2m) orelse
        al_truthy(Eu2u) orelse
        al_truthy(Eu2c) orelse
        al_truthy(Eu2k) orelse
        al_truthy(Ec1) orelse
        al_truthy(Ec2m) orelse
        al_truthy(Ec2u) orelse
        al_truthy(Ec2c) orelse
        al_truthy(Ec2k)) of
        true -> "Self-test failed: XAO round-trip error in $u-suffix security test";
        false ->
            Um = xal_verify_uniq_links(xal_idx_list([Qu1, Qu2m], 0, nil)),
            Uu = xal_verify_uniq_links(xal_idx_list([Qu1, Qu2u], 0, nil)),
            Uc = xal_verify_uniq_links(xal_idx_list([Qu1, Qu2c], 0, nil)),
            Uk = xal_verify_uniq_links(xal_idx_list([Qu1, Qu2k], 0, nil)),
            Cm = xal_verify_cap_links(xal_idx_list([Qc1, Qc2m], 0, nil)),
            Cu = xal_verify_cap_links(xal_idx_list([Qc1, Qc2u], 0, nil)),
            Cc = xal_verify_cap_links(xal_idx_list([Qc1, Qc2c], 0, nil)),
            Ck = xal_verify_cap_links(xal_idx_list([Qc1, Qc2k], 0, nil)),
            case (not (Um =:= "Link error: cross-unit !unique contract mismatch for mut$u")) of
                true -> ("Self-test failed: *$u checked uniq bypass not caught: " ++ case al_truthy(Um) of
    true -> Um;
    false -> "nil"
end);
                false -> case (not (Uu =:= "Link error: cross-unit !unique contract mismatch for mut$u")) of
                    true -> ("Self-test failed: *$u unchecked uniq bypass not caught: " ++ case al_truthy(Uu) of
    true -> Uu;
    false -> "nil"
end);
                    false -> case (not (Uc =:= "Link error: !unique function mut$u cannot escape as closure across .xao2")) of
                        true -> ("Self-test failed: *$u closure uniq bypass not caught: " ++ case al_truthy(Uc) of
    true -> Uc;
    false -> "nil"
end);
                        false -> case al_truthy(Uk) of
                            true -> ("Self-test failed: valid *$u UNIQ_CHECKED rejected: " ++ Uk);
                            false -> case (not (Cm =:= "Link error: cross-unit capability mismatch for evil$u")) of
                                true -> ("Self-test failed: *$u checked cap bypass not caught: " ++ case al_truthy(Cm) of
    true -> Cm;
    false -> "nil"
end);
                                false -> case (not (Cu =:= "Link error: cross-unit capability mismatch for evil$u")) of
                                    true -> ("Self-test failed: *$u unchecked cap bypass not caught: " ++ case al_truthy(Cu) of
    true -> Cu;
    false -> "nil"
end);
                                    false -> case (not (Cc =:= "Link error: effectful function evil$u cannot escape as closure across .xao2 without !dyn")) of
                                        true -> ("Self-test failed: *$u closure cap bypass not caught: " ++ case al_truthy(Cc) of
    true -> Cc;
    false -> "nil"
end);
                                        false -> case al_truthy(Ck) of
                                            true -> ("Self-test failed: valid *$u CAP_CHECKED rejected: " ++ Ck);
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

%% Self-test helper round-tripping an XAO1 snippet through XAO1 parse, XAO7 encode, and XAO7 decode.
% -spec xal_st_cap_roundtrip(string()) -> any().
xal_st_cap_roundtrip(Raw) ->
    {values, O, Pe} = xal_parse_xao1(Raw),
    case al_truthy(Pe) of
        true -> {values, nil, Pe};
        false ->
            {values, Q, De} = xal_decode_xao2(xal_encode_xao2(O)),
            {values, Q, De}
    end.

%% Self-test suite verifying cross-unit CAP_EXPORT/CAP_CHECKED, EFF_ESCAPE, PURE_IND_CALL, and !dyn link rules.
% !caps: (!fs !exec !actors !try)
xal_st_cap_link_checks() ->
    C1Xao1 = "XAO1 o_c1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:log1 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT log1 1\nEND\n",
    C2mXao1 = "XAO1 o_c2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n",
    C2bXao1 = "XAO1 o_c2b_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 2\nEND\n",
    C2cXao1 = "XAO1 o_c2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 1\nEND\n",
    C2c2Xao1 = "XAO1 o_c2c2_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED log1 2\nEND\n",
    C2kXao1 = "XAO1 o_c2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 1\nEND\n",
    C2ckXao1 = "XAO1 o_c2ck_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED log1 1\nEND\n",
    CselfXao1 = "XAO1 o_cs_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF xfn:log1 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT log1 1\nEFF_ESCAPE 1\nEND\n",
    CpicXao1 = "XAO1 o_cpic_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nPURE_IND_CALL 1\nEND\n",
    Cdyn1Xao1 = "XAO1 o_cd1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:dyn_fn 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT dyn_fn 256\nEND\n",
    Cdyn2bXao1 = "XAO1 o_cd2b_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED dyn_fn 256\nEND\n",
    CdynSbXao1 = "XAO1 o_cdsb_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF xfn:dyn_fn 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT dyn_fn 256\nEND\n",
    CdynU1Xao1 = "XAO1 o_cdu1_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:apply-dyn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED apply-dyn 256\nEND\n",
    CdynU2Xao1 = "XAO1 o_cdu2_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:apply-dyn 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT apply-dyn 256\nEND\n",
    {values, Q1, E1} = xal_st_cap_roundtrip(C1Xao1),
    {values, Q2m, E2m} = xal_st_cap_roundtrip(C2mXao1),
    {values, Q2b, E2b} = xal_st_cap_roundtrip(C2bXao1),
    {values, Q2c, E2c} = xal_st_cap_roundtrip(C2cXao1),
    {values, Q2c2, E2c2} = xal_st_cap_roundtrip(C2c2Xao1),
    {values, Q2k, E2k} = xal_st_cap_roundtrip(C2kXao1),
    {values, Q2ck, E2ck} = xal_st_cap_roundtrip(C2ckXao1),
    {values, Qself, Eself} = xal_st_cap_roundtrip(CselfXao1),
    {values, Qpic, Epic} = xal_st_cap_roundtrip(CpicXao1),
    {values, Qd1, Ed1} = xal_st_cap_roundtrip(Cdyn1Xao1),
    {values, Qd2b, Ed2b} = xal_st_cap_roundtrip(Cdyn2bXao1),
    {values, Qdsb, Edsb} = xal_st_cap_roundtrip(CdynSbXao1),
    {values, Qu1, Eu1} = xal_st_cap_roundtrip(CdynU1Xao1),
    {values, Qu2, Eu2} = xal_st_cap_roundtrip(CdynU2Xao1),
    case (al_truthy(E1) orelse
        al_truthy(E2m) orelse
        al_truthy(E2b) orelse
        al_truthy(E2c) orelse
        al_truthy(E2c2) orelse
        al_truthy(E2k) orelse
        al_truthy(E2ck) orelse
        al_truthy(Eself) orelse
        al_truthy(Epic) orelse
        al_truthy(Ed1) orelse
        al_truthy(Ed2b) orelse
        al_truthy(Edsb) orelse
        al_truthy(Eu1) orelse
        al_truthy(Eu2)) of
        true -> "Self-test failed: XAO1/XAO7 round-trip error in cap test";
        false ->
            S1 = xal_serialize_xao1(Q1),
            S2ck = xal_serialize_xao1(Q2ck),
            Spic = xal_serialize_xao1(Qpic),
            case ((string_find(S1, "CAP_EXPORT log1 1\n", 0) < 0) orelse
                (string_find(S2ck, "CAP_CHECKED log1 1\n", 0) < 0) orelse
                (string_find(S2ck, "EFF_ESCAPE 1\n", 0) < 0) orelse
                (string_find(Spic, "PURE_IND_CALL 1\n", 0) < 0)) of
                true -> "Self-test failed: cap directive missing from XAO1 serialization";
                false ->
                    {values, _L1, ErrM} = xal_link_xao_objects([Q1, Q2m], "/dev/null", 0, 1),
                    {values, _L2, ErrB} = xal_link_xao_objects([Q1, Q2b], "/dev/null", 0, 1),
                    {values, _L3, ErrC} = xal_link_xao_objects([Q1, Q2c], "/dev/null", 0, 1),
                    {values, _L4, ErrC2} = xal_link_xao_objects([Q1, Q2c2], "/dev/null", 0, 1),
                    {values, _L5, ErrPic} = xal_link_xao_objects([Q2ck, Qpic], "/dev/null", 0, 1),
                    {values, _L6, ErrDynEsc} = xal_link_xao_objects([Qd1, Qd2b], "/dev/null", 0, 1),
                    {values, _L7, ErrDynSelf} = xal_link_xao_objects([Qdsb], "/dev/null", 0, 1),
                    ErrOk = xal_verify_cap_links(xal_idx_list([Q1, Q2k], 0, nil)),
                    ErrCok = xal_verify_cap_links(xal_idx_list([Q1, Q2ck], 0, nil)),
                    ErrSok = xal_verify_cap_links(xal_idx_list([Qself], 0, nil)),
                    ErrDynOk = xal_verify_cap_links(xal_idx_list([Qu1, Qu2], 0, nil)),
                    case (not (ErrM =:= "Link error: cross-unit capability mismatch for log1")) of
                        true -> ("Self-test failed: missing CAP_CHECKED not caught: " ++ case al_truthy(ErrM) of
    true -> ErrM;
    false -> "nil"
end);
                        false -> case (not (ErrB =:= "Link error: cross-unit capability mismatch for log1")) of
                            true -> ("Self-test failed: mismatched CAP_CHECKED not caught: " ++ case al_truthy(ErrB) of
    true -> ErrB;
    false -> "nil"
end);
                            false -> case (not (ErrC =:= "Link error: effectful function log1 cannot escape as closure across .xao2 without !dyn")) of
                                true -> ("Self-test failed: cap closure escape without !dyn not caught: " ++ case al_truthy(ErrC) of
    true -> ErrC;
    false -> "nil"
end);
                                false -> case (not (ErrC2 =:= "Link error: effectful function log1 cannot escape as closure across .xao2 without !dyn")) of
                                    true -> ("Self-test failed: cap closure escape CAP_CHECKED mismatch not caught: " ++ case al_truthy(ErrC2) of
    true -> ErrC2;
    false -> "nil"
end);
                                    false -> case (not (ErrPic =:= "Link error: cannot link pure dynamic closure call with escaping effectful closure")) of
                                        true -> ("Self-test failed: EFF_ESCAPE + PURE_IND_CALL not caught: " ++ case al_truthy(ErrPic) of
    true -> ErrPic;
    false -> "nil"
end);
                                        false -> case (not (al_truthy(ErrDynEsc) andalso (string_find(ErrDynEsc, "Link error", 0) >= 0))) of
                                            true -> ("Self-test failed: !dyn closure escape without EFF_ESCAPE not caught: " ++ case al_truthy(ErrDynEsc) of
    true -> ErrDynEsc;
    false -> "nil"
end);
                                            false -> case (not (al_truthy(ErrDynSelf) andalso (string_find(ErrDynSelf, "Link error", 0) >= 0))) of
                                                true -> ("Self-test failed: same-unit !dyn closure escape without EFF_ESCAPE not caught: " ++ case al_truthy(ErrDynSelf) of
    true -> ErrDynSelf;
    false -> "nil"
end);
                                                false -> case al_truthy(ErrOk) of
                                                    true -> ("Self-test failed: valid CAP_CHECKED rejected: " ++ ErrOk);
                                                    false -> case al_truthy(ErrCok) of
                                                        true -> ("Self-test failed: valid !dyn CAP_CHECKED closure rejected: " ++ ErrCok);
                                                        false -> case al_truthy(ErrSok) of
                                                            true -> ("Self-test failed: valid same-unit !dyn closure rejected: " ++ ErrSok);
                                                            false -> case al_truthy(ErrDynOk) of
                                                                true -> ("Self-test failed: valid EFF_ESCAPE + CAP_EXPORT !dyn(256) rejected: " ++ ErrDynOk);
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

%% Create a mode-0700 private temporary directory for linker self-tests.
% !caps: !exec
% -spec xal_mktemp_dir(string()) -> any().
xal_mktemp_dir(Pfx) ->
    Ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && chmod 700 \"$d\" && printf %s \"$d\"",
            "_",
            Pfx
        ],
        ""
    ),
    Rc = al_car(Ex),
    Out = al_car(al_cdr(Ex)),
    case ((Rc =:= 0) andalso (al_len(Out) > 0)) of
        true ->
            N = al_len(Out),
            Clean = case (al_at(Out, al_wrap((N - 1))) =:= 10) of
                true -> al_sub(Out, 0, al_wrap((N - 1)));
                false -> Out
            end,
            {values, Clean, nil};
        false -> {values, nil, "Failed to create private temporary directory"}
    end.

%% Recursively remove a temporary directory created during builds or self-tests.
% !caps: !exec
xal_rm_temp_dir(Dir) ->
    case (al_truthy(Dir) andalso (al_len(Dir) > 0)) of
        true ->
            _ = sys_exec(["/bin/rm", "-rf", "--", Dir], ""),
            nil;
        false -> nil
    end.

%% Reader parity: the dependency/signature scanner tokenizes |...|, strings and comments exactly like the compiler's reader.
%% Expected defuns come from builtin parse-lisp; the scanner must report the same (name . arity) set, keep scanning code
%% that follows tokens such as '|;| '|"| '|)|, and never leak comment/string/bar-token text into the symbol references.
%% Extract the expected public (name . arity) map from builtin parse-lisp output for reader-parity testing.
% -spec xal_rc_expected_defs(list(any()), xal_intmap()) -> xal_intmap().
xal_rc_expected_defs(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false -> case (al_pairp(al_car(Forms)) andalso
            is_atom(al_car(al_car(Forms))) andalso
            (al_str(al_car(al_car(Forms))) =:= "def") andalso
            al_pairp(al_cdr(al_car(Forms))) andalso
            al_pairp(al_cdr(al_cdr(al_car(Forms))))) of
            true -> Hdr = al_car(al_cdr(al_car(Forms))),
            Nm = case is_atom(Hdr) of
                true -> Hdr;
                false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr))) of
                    true -> al_car(Hdr);
                    false -> nil
                end
            end,
            case al_truthy(Nm) of
                true ->
                    xal_rc_expected_defs(
                        al_cdr(Forms),
                        al_put(Acc, al_str(Nm), al_len(al_car(al_cdr(al_cdr(al_car(Forms))))))
                    );
                false -> xal_rc_expected_defs(al_cdr(Forms), Acc)
            end;
            false -> xal_rc_expected_defs(al_cdr(Forms), Acc)
        end
    end.

%% Check that two defun arity maps agree on every key in ks.
% -spec xal_rc_map_same(xal_intmap(), xal_intmap(), xal_strlist()) -> boolean().
xal_rc_map_same(A, B, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false -> case (not (maps:is_key(al_car(Ks), B) andalso
            (al_map_get_or(A, al_car(Ks), -1) =:= al_map_get_or(B, al_car(Ks), -2)))) of
            true -> nil;
            false -> xal_rc_map_same(A, B, al_cdr(Ks))
        end
    end.

%% Assert that xal-scan-sigs extracts the exact same public defun arities as builtin parse-lisp on a sample.
% -spec xal_rc_check_text(string(), string()) -> any().
xal_rc_check_text(Label, Txt) ->
    R = al_try_parse_lisp(Txt),
    case (not (al_at(R, 0) =:= ok)) of
        true -> (Label ++ ": compiler reader rejects the sample: " ++ al_at(R, 1));
        false ->
            Want = xal_rc_expected_defs(al_at(R, 1), #{}),
            Sig = xal_scan_sigs(Txt),
            Got = al_at(Sig, 0),
            case ((al_len(Want) =:= al_len(Got)) andalso al_truthy(xal_rc_map_same(Want, Got, maps:keys(Want)))) of
                true -> nil;
                false -> (Label ++ ": scanner defuns " ++ format_sexp(maps:keys(Got)) ++ " differ from the compiler reader's " ++ format_sexp(maps:keys(Want)))
            end
    end.

%% Locate tests/reader_corpus.aln relative to the current directory or parent directory.
% !caps: !fs-ro
xal_rc_corpus_path() ->
    case (not al_null(sys_stat("tests/reader_corpus.aln"))) of
        true -> "tests/reader_corpus.aln";
        false -> case (not al_null(sys_stat("../tests/reader_corpus.aln"))) of
            true -> "../tests/reader_corpus.aln";
            false -> nil
        end
    end.

%% Self-test checking signature-scanner parity with the compiler's reader on |...| escapes, strings, comments, and reader_corpus.aln.
% !caps: (!fs-ro !try)
xal_st_reader_parity() ->
    S1 = bytes_concat(
        [
            "(def f1 (x) (+ x 1) '|;| (+ x 1000))\n",
            "(def |g h| (a b) '|\"| (zz a))\n",
            "(def f3 () '|)| (def-not 1))\n",
            "(def f4 (q) (ref-after |a b| |;| q))\n",
            "(def f5 () \"(def in-str (a) a) |\" ; (def in-comment () 1) |\n",
            "  (def |f 6| () 1))\n"
        ]
    ),
    E1 = xal_rc_check_text("sample", S1),
    Sig1 = xal_scan_sigs(S1),
    Refs1 = al_at(Sig1, 3),
    E2 = case (not (maps:is_key("zz", Refs1) andalso
        maps:is_key("def-not", Refs1) andalso
        maps:is_key("ref-after", Refs1) andalso
        maps:is_key("g h", Refs1))) of
        true -> "sample: code after |;| |\"| |)| tokens was not scanned as code";
        false -> case (maps:is_key("in-str", Refs1) orelse
            maps:is_key("in-comment", Refs1) orelse
            maps:is_key("|g h|", Refs1)) of
            true -> "sample: string/comment/bar-token text leaked into references";
            false -> nil
        end
    end,
    Cp = xal_rc_corpus_path(),
    E3 = case (Cp =:= nil orelse Cp =:= []) of
        true -> nil;
        false -> xal_rc_check_text("corpus", read_file(Cp))
    end,
    SbSrc = "#!/usr/bin/env alien-run ; (def in-shebang () 0) \"\n(def sb-f (x) (+ x 1))\n",
    E4 = xal_rc_check_text("shebang", SbSrc),
    SbRefs = al_at(xal_scan_sigs(SbSrc), 3),
    E5 = case (maps:is_key("in-shebang", SbRefs) orelse maps:is_key("alien-run", SbRefs)) of
        true -> "shebang: shebang line text leaked into references";
        false -> nil
    end,
    VecSrc = "'#(def fake1 (x) x)\n#(def fake2 (x) x)\n(def real-v (x) (fake1 x))\n",
    E6 = xal_rc_check_text("vec-lit-top", VecSrc),
    VtSym = ("a" ++ bytes_byte(11) ++ "b"),
    VtSrc = ("(def " ++ VtSym ++ " ((x i64)) -> i64 (+ x 1))\n"),
    E7 = xal_rc_check_text("vt-sym", VtSrc),
    GenSrc = "(def (gfn a) ((x a) (v (!vec a))) -> (!vec a) !io (print x) v)\n(def- (gpriv a) ((x a)) -> a x)\n",
    E8 = xal_rc_check_text("generic-def", GenSrc),
    Gsig = xal_scan_sigs(GenSrc),
    E9 = case (not (al_map_get_or(al_at(Gsig, 8), "gfn", 0) =:= 2)) of
        true -> "generic-def: (!vec a) uniqueness mask missing";
        false -> case (not (al_map_get_or(al_at(Gsig, 9), "gfn", 0) =:= 1)) of
            true -> "generic-def: !io capability mask missing";
            false -> case (not (xal_dup_defs_for_src(GenSrc) =:= [["gfn" | true], ["gpriv"]])) of
                true -> "generic-def: xal-dup-defs-for-src missed generic headers";
                false -> nil
            end
        end
    end,
    case (not (E1 =:= nil orelse E1 =:= [])) of
        true -> E1;
        false -> case (not (E2 =:= nil orelse E2 =:= [])) of
            true -> E2;
            false -> case (not (E3 =:= nil orelse E3 =:= [])) of
                true -> E3;
                false -> case (not (E4 =:= nil orelse E4 =:= [])) of
                    true -> E4;
                    false -> case (not (E5 =:= nil orelse E5 =:= [])) of
                        true -> E5;
                        false -> case (not (E6 =:= nil orelse E6 =:= [])) of
                            true -> E6;
                            false -> case (not (E7 =:= nil orelse E7 =:= [])) of
                                true -> E7;
                                false -> case (not (E8 =:= nil orelse E8 =:= [])) of
                                    true -> E8;
                                    false -> case (not (E9 =:= nil orelse E9 =:= [])) of
                                        true -> E9;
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

%% Execute the full XAO1/XAO7/ELF64 linker self-test, linking and running a synthetic x86-64 binary expecting exit code 42.
% !caps: (!fs !exec !actors !try)
xal_run_self_test() ->
    SigErr = xal_run_self_test_sigs(),
    case al_truthy(SigErr) of
        true -> {values, nil, SigErr};
        false ->
            UqErr = xal_st_uniq_link_checks(),
            case al_truthy(UqErr) of
                true -> {values, nil, UqErr};
                false ->
                    CapErr = xal_st_cap_link_checks(),
                    case al_truthy(CapErr) of
                        true -> {values, nil, CapErr};
                        false ->
                            RtText = xal_bytes_of([232, 0, 0, 0, 0, 232, 0, 0, 0, 0, 72, 137, 199, 184, 60, 0, 0, 0, 15, 5]),
                            RtCdata = bytes_concat([bytes_u64(10), bytes_u64(0)]),
                            MockRt = xal_build_obj(
                                "_runtime",
                                nil,
                                true,
                                RtText,
                                [["_start" | 0]],
                                [[1 | "xa_init_program"], [6 | "obj2_get_exit_code"]],
                                "",
                                nil,
                                "",
                                nil,
                                RtCdata,
                                [["rt_magic" | 0], ["rt_ptr_to_obj2" | 8]],
                                [[8 | "obj2_cval"]],
                                nil
                            ),
                            MockObj2 = xal_self_test_build_obj2(),
                            WireRt = xal_serialize_xao1(MockRt),
                            WireObj2 = xal_serialize_xao1(MockObj2),
                            case (string_find(WireRt, "MDATA_", 0) >= 0) of
                                true -> {values, nil, "Self-test failed: empty MDATA should be omitted in XAO1"};
                                false -> case ((string_find(WireObj2, "MDATA_LEN 8\n", 0) < 0) orelse
                                    (string_find(WireObj2, "MDATA_DEF xm_mut_accum 0\n", 0) < 0)) of
                                    true -> {values, nil, "Self-test failed: MDATA directives missing from XAO1"};
                                    false -> {values, PRt, E1} = xal_parse_xao1(WireRt),
                                    case al_truthy(E1) of
                                        true -> {values, nil, ("Self-test XAO1 parse rt: " ++ E1)};
                                        false ->
                                            {values, PObj2, E2} = xal_parse_xao1(WireObj2),
                                            case al_truthy(E2) of
                                                true -> {values, nil, ("Self-test XAO1 parse obj2: " ++ E2)};
                                                false -> case ((not al_truthy(al_at(PRt, 2))) orelse al_truthy(al_at(PObj2, 2))) of
                                                    true -> {values, nil, "Self-test failed: runtime detection mismatch"};
                                                    false -> {values, QRt, E3} = xal_decode_xao2(xal_encode_xao2(PRt)),
                                                    case al_truthy(E3) of
                                                        true -> {values, nil, ("Self-test XAO2 rt: " ++ E3)};
                                                        false ->
                                                            {values, QObj2, E4} = xal_decode_xao2(xal_encode_xao2(PObj2)),
                                                            case al_truthy(E4) of
                                                                true -> {values, nil, ("Self-test XAO2 obj2: " ++ E4)};
                                                                false ->
                                                                    {values, Td, TdErr} = xal_mktemp_dir("xa_xao_selftest"),
                                                                    case al_truthy(TdErr) of
                                                                        true -> {values, nil, TdErr};
                                                                        false ->
                                                                            ElfPath = xal_path_join(Td, "selftest_elf"),
                                                                            {values, Stats, Lerr} = xal_link_xao_objects([QRt, QObj2], ElfPath, 180224, 2),
                                                                            case al_truthy(Lerr) of
                                                                                true ->
                                                                                    xal_rm_temp_dir(Td),
                                                                                    {values, nil, ("Self-test link: " ++ Lerr)};
                                                                                false ->
                                                                                    St = sys_stat(ElfPath),
                                                                                    IsExec = case al_truthy(St) of true -> (not ((al_nth(2, St) band 64) =:= 0)); false -> nil end,
                                                                                    Exres = sys_exec([ElfPath], ""),
                                                                                    Rc = al_car(Exres),
                                                                                    xal_rm_temp_dir(Td),
                                                                                    case (not al_truthy(IsExec)) of
                                                                                        true -> {values, nil, "Self-test failed: output ELF64 not executable"};
                                                                                        false -> case (not (Rc =:= 42)) of
                                                                                            true -> {values, nil, ("Self-test ELF64 exited with " ++ al_str(Rc) ++ ", expected 42")};
                                                                                            false -> {values, Stats, nil}
                                                                                        end
                                                                                    end
                                                                            end
                                                                    end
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

%% Options vec (9 slots):
%% 0:manifest 1:out-elf 2:compiler 3:cache-dir 4:workers 5:bss-size 6:json 7:self-test 8:target
%% Parse alien-link CLI flags into the 9-slot options vector, validating target, worker count (0..64), and BSS size.
% -spec xal_parse_cli(xal_strlist(), list()) -> any().
xal_parse_cli(Args, Opts) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, Opts, nil};
        false ->
            Flag = al_car(Args),
            Rem = al_cdr(Args),
            case ((Flag =:= "--help") orelse (Flag =:= "-h")) of
                true -> {values, help, nil};
                false -> case (Flag =:= "--self-test") of
                    true -> xal_parse_cli(Rem, al_put(Opts, 7, true));
                    false -> case (Flag =:= "--json") of
                        true -> xal_parse_cli(Rem, al_put(Opts, 6, true));
                        false -> case (Flag =:= "--manifest") of
                            true -> case (Rem =:= nil orelse Rem =:= []) of
                                true -> {values, nil, "Missing value for --manifest"};
                                false -> xal_parse_cli(al_cdr(Rem), al_put(Opts, 0, al_car(Rem)))
                            end;
                            false -> case (Flag =:= "--out-elf") of
                                true -> case (Rem =:= nil orelse Rem =:= []) of
                                    true -> {values, nil, "Missing value for --out-elf"};
                                    false -> xal_parse_cli(al_cdr(Rem), al_put(Opts, 1, al_car(Rem)))
                                end;
                                false -> case (Flag =:= "--compiler") of
                                    true -> case (Rem =:= nil orelse Rem =:= []) of
                                        true -> {values, nil, "Missing value for --compiler"};
                                        false -> xal_parse_cli(al_cdr(Rem), al_put(Opts, 2, al_car(Rem)))
                                    end;
                                    false -> case (Flag =:= "--cache-dir") of
                                        true -> case (Rem =:= nil orelse Rem =:= []) of
                                            true -> {values, nil, "Missing value for --cache-dir"};
                                            false -> xal_parse_cli(al_cdr(Rem), al_put(Opts, 3, al_car(Rem)))
                                        end;
                                        false -> case (Flag =:= "--target") of
                                            true -> case (Rem =:= nil orelse Rem =:= []) of
                                                true -> {values, nil, "Missing value for --target"};
                                                false ->
                                                    Ntgt = xal_norm_target(al_car(Rem)),
                                                    case al_truthy(Ntgt) of
                                                        true -> xal_parse_cli(al_cdr(Rem), al_put(Opts, 8, Ntgt));
                                                        false -> {values, nil, ("Invalid --target (expected x86_64-linux, x86_64-linux-air, or aarch64-linux): " ++ al_car(Rem))}
                                                    end
                                            end;
                                            false -> case (Flag =:= "--backend") of
                                                true -> case (Rem =:= nil orelse Rem =:= []) of
                                                    true -> {values, nil, "Missing value for --backend"};
                                                    false ->
                                                        Be = al_car(Rem),
                                                        case ((Be =:= "elf") orelse (Be =:= "air-m4b")) of
                                                            true -> xal_parse_cli(
                                                                al_cdr(Rem),
                                                                case (al_len(Opts) > 9) of
                                                                    true -> al_put(Opts, 9, Be);
                                                                    false -> Opts
                                                                end
                                                            );
                                                            false -> case (Be =:= "air") of
                                                                true -> {values, nil, "Invalid --backend air (use --backend air-m4b for portable AIR XAO7 or --backend elf for legacy XAO)"};
                                                                false -> {values, nil, ("Invalid --backend (expected elf or air-m4b): " ++ Be)}
                                                            end
                                                        end
                                                end;
                                                false -> case (Flag =:= "--workers") of
                                                    true -> case (Rem =:= nil orelse Rem =:= []) of
                                                        true -> {values, nil, "Missing value for --workers"};
                                                        false ->
                                                            {values, W, Ok} = xal_parse_int_slice(al_car(Rem), 0, al_len(al_car(Rem))),
                                                            case (al_truthy(Ok) andalso (W >= 0) andalso (W =< 64)) of
                                                                true -> xal_parse_cli(al_cdr(Rem), al_put(Opts, 4, W));
                                                                false -> {values, nil, ("Invalid --workers (must be 0..64): " ++ al_car(Rem))}
                                                            end
                                                    end;
                                                    false -> case (Flag =:= "--bss-size") of
                                                        true -> case (Rem =:= nil orelse Rem =:= []) of
                                                            true -> {values, nil, "Missing value for --bss-size"};
                                                            false ->
                                                                {values, B, Ok_1} = xal_parse_int_slice(al_car(Rem), 0, al_len(al_car(Rem))),
                                                                case (al_truthy(Ok_1) andalso (B >= 0) andalso (B =< 268435456)) of
                                                                    true -> xal_parse_cli(al_cdr(Rem), al_put(Opts, 5, B));
                                                                    false -> {values, nil, ("Invalid --bss-size (must be 0..268435456): " ++ al_car(Rem))}
                                                                end
                                                        end;
                                                        false -> {values, nil, ("Unknown argument: " ++ Flag)}
                                                    end
                                                end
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

%% Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte for JSON escaping.
% -spec xalj_hex_nibble(integer()) -> string().
xalj_hex_nibble(V) ->
    case (V < 10) of
        true -> bytes_byte(al_wrap((48 + V)));
        false -> bytes_byte(al_wrap((87 + V)))
    end.

%% Escape a special or invalid byte into its JSON string escape sequence.
% -spec xalj_json_esc_char(integer()) -> string().
xalj_json_esc_char(Cc) ->
    case (Cc =:= 92) of
        true -> "\\\\";
        false -> case (Cc =:= 34) of
            true -> "\\\"";
            false -> case (Cc =:= 10) of
                true -> "\\n";
                false -> case (Cc =:= 13) of
                    true -> "\\r";
                    false -> case (Cc =:= 9) of
                        true -> "\\t";
                        false -> ("\\u00" ++ xalj_hex_nibble(((Cc bsr 4) band 15)) ++ xalj_hex_nibble((Cc band 15)))
                    end
                end
            end
        end
    end.

%% Check whether byte i is in bounds and within the UTF-8 continuation range [lo, hi].
% -spec xalj_cont_at_p(string(), integer(), integer(), integer(), integer()) -> boolean().
xalj_cont_at_p(S, I, N, Lo, Hi) ->
    ((I < N) andalso (al_at(S, I) >= Lo) andalso (al_at(S, I) =< Hi)).

%% Length (2..4) of the strictly valid UTF-8 sequence starting at i whose lead
%% byte is >= 128, or 0 when the bytes there are not valid UTF-8 (overlong,
%% surrogate, > U+10FFFF, truncated, lone continuation).
% -spec xalj_utf8_len(string(), integer(), integer()) -> integer().
xalj_utf8_len(S, I, N) ->
    C = al_at(S, I),
    case ((C >= 194) andalso (C =< 223)) of
        true -> case al_truthy(xalj_cont_at_p(S, al_wrap((I + 1)), N, 128, 191)) of
            true -> 2;
            false -> 0
        end;
        false -> case (C =:= 224) of
            true -> case (al_truthy(xalj_cont_at_p(S, al_wrap((I + 1)), N, 160, 191)) andalso
                al_truthy(xalj_cont_at_p(S, al_wrap((I + 2)), N, 128, 191))) of
                true -> 3;
                false -> 0
            end;
            false -> case (C =:= 237) of
                true -> case (al_truthy(xalj_cont_at_p(S, al_wrap((I + 1)), N, 128, 159)) andalso
                    al_truthy(xalj_cont_at_p(S, al_wrap((I + 2)), N, 128, 191))) of
                    true -> 3;
                    false -> 0
                end;
                false -> case ((C >= 225) andalso (C =< 239)) of
                    true -> case (al_truthy(xalj_cont_at_p(S, al_wrap((I + 1)), N, 128, 191)) andalso
                        al_truthy(xalj_cont_at_p(S, al_wrap((I + 2)), N, 128, 191))) of
                        true -> 3;
                        false -> 0
                    end;
                    false -> case (C =:= 240) of
                        true -> case (al_truthy(xalj_cont_at_p(S, al_wrap((I + 1)), N, 144, 191)) andalso
                            al_truthy(xalj_cont_at_p(S, al_wrap((I + 2)), N, 128, 191)) andalso
                            al_truthy(xalj_cont_at_p(S, al_wrap((I + 3)), N, 128, 191))) of
                            true -> 4;
                            false -> 0
                        end;
                        false -> case (C =:= 244) of
                            true -> case (al_truthy(xalj_cont_at_p(S, al_wrap((I + 1)), N, 128, 143)) andalso
                                al_truthy(xalj_cont_at_p(S, al_wrap((I + 2)), N, 128, 191)) andalso
                                al_truthy(xalj_cont_at_p(S, al_wrap((I + 3)), N, 128, 191))) of
                                true -> 4;
                                false -> 0
                            end;
                            false -> case ((C >= 241) andalso (C =< 243)) of
                                true -> case (al_truthy(xalj_cont_at_p(S, al_wrap((I + 1)), N, 128, 191)) andalso
                                    al_truthy(xalj_cont_at_p(S, al_wrap((I + 2)), N, 128, 191)) andalso
                                    al_truthy(xalj_cont_at_p(S, al_wrap((I + 3)), N, 128, 191))) of
                                    true -> 4;
                                    false -> 0
                                end;
                                false -> 0
                            end
                        end
                    end
                end
            end
        end
    end.

%% Valid UTF-8 passes through unchanged; every byte of an invalid sequence
%% becomes \u00XX; quote, backslash and controls are escaped.
% -spec xalj_json_esc_loop(string(), integer(), integer(), integer(), xal_strlist()) -> string().
xalj_json_esc_loop(S, I, N, Seg, Acc) ->
    case (I >= N) of
        true ->
            Acc2 = case (I > Seg) of
                true -> [al_sub(S, Seg, I) | Acc];
                false -> Acc
            end,
            bytes_concat(lists:reverse(Acc2));
        false ->
            Cc = al_at(S, I),
            case (Cc < 128) of
                true ->
                    case ((Cc =:= 34) orelse (Cc =:= 92) orelse (Cc < 32)) of
                        true ->
                            Acc2_1 = case (I > Seg) of
                                true -> [al_sub(S, Seg, I) | Acc];
                                false -> Acc
                            end,
                            xalj_json_esc_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), [xalj_json_esc_char(Cc) | Acc2_1]);
                        false -> xalj_json_esc_loop(S, al_wrap((I + 1)), N, Seg, Acc)
                    end;
                false ->
                    Ul = xalj_utf8_len(S, I, N),
                    case (Ul > 0) of
                        true -> xalj_json_esc_loop(S, al_wrap((I + Ul)), N, Seg, Acc);
                        false ->
                            Acc2_2 = case (I > Seg) of
                                true -> [al_sub(S, Seg, I) | Acc];
                                false -> Acc
                            end,
                            xalj_json_esc_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), [xalj_json_esc_char(Cc) | Acc2_2])
                    end
            end
    end.

%% Wrapper delegating JSON string escaping to the UTF-8-aware xalj-json-esc-loop.
% -spec xal_json_esc_loop(string(), integer(), integer(), xal_strlist()) -> string().
xal_json_esc_loop(S, I, N, Acc) ->
    xalj_json_esc_loop(S, I, N, I, Acc).

%% Format a string as a double-quoted JSON string literal.
% -spec xal_json_str(string()) -> string().
xal_json_str(S) ->
    bytes_concat(["\"", xal_json_esc_loop(S, 0, al_len(S), nil), "\""]).

%% Format a Lisp boolean as JSON 'true' or 'false'.
% -spec xal_json_bool(boolean()) -> string().
xal_json_bool(B) ->
    case al_truthy(B) of
        true -> "true";
        false -> "false"
    end.

%% Print pretty-printed JSON build statistics (cache hits/misses, stage timings, ELF sizes, and relocation counts).
% !caps: !io
% -spec xal_print_build_json(list()) -> any().
xal_print_build_json(St) ->
    print(
        bytes_concat(
            [
                "{\n",
                "  \"out_elf\": ",
                xal_json_str(al_at(St, 0)),
                ",\n",
                "  \"manifest\": ",
                xal_json_str(al_at(St, 1)),
                ",\n",
                "  \"compiler\": ",
                xal_json_str(al_at(St, 2)),
                ",\n",
                "  \"cache_dir\": ",
                xal_json_str(al_at(St, 3)),
                ",\n",
                "  \"total_objects\": ",
                al_str(al_at(St, 4)),
                ",\n",
                "  \"user_objects\": ",
                al_str(al_at(St, 5)),
                ",\n",
                "  \"include_stdlib\": ",
                xal_json_bool(al_at(St, 6)),
                ",\n",
                "  \"hits\": ",
                al_str(al_at(St, 7)),
                ",\n",
                "  \"misses\": ",
                al_str(al_at(St, 8)),
                ",\n",
                "  \"user_hits\": ",
                al_str(al_at(St, 9)),
                ",\n",
                "  \"user_misses\": ",
                al_str(al_at(St, 10)),
                ",\n",
                "  \"rt_hit\": ",
                xal_json_bool(al_at(St, 11)),
                ",\n",
                "  \"stdlib_hit\": ",
                xal_json_bool(al_at(St, 12)),
                ",\n",
                "  \"scan_ms\": ",
                xal_fmt_ms10(al_at(St, 13)),
                ",\n",
                "  \"compile_ms\": ",
                xal_fmt_ms10(al_at(St, 14)),
                ",\n",
                "  \"load_ms\": ",
                xal_fmt_ms10(al_at(St, 15)),
                ",\n",
                "  \"link_ms\": ",
                xal_fmt_ms10(al_at(St, 16)),
                ",\n",
                "  \"total_ms\": ",
                xal_fmt_ms10(al_at(St, 17)),
                ",\n",
                "  \"elf_bytes\": ",
                al_str(al_at(St, 18)),
                ",\n",
                "  \"code_bytes\": ",
                al_str(al_at(St, 19)),
                ",\n",
                "  \"data_bytes\": ",
                al_str(al_at(St, 20)),
                ",\n",
                "  \"symbols\": ",
                al_str(al_at(St, 21)),
                ",\n",
                "  \"exports\": ",
                al_str(al_at(St, 22)),
                ",\n",
                "  \"rel32\": ",
                al_str(al_at(St, 23)),
                ",\n",
                "  \"rel64\": ",
                al_str(al_at(St, 24)),
                "\n",
                "}"
            ]
        )
    ).

%% Print a concise single-line human-readable build summary with size, cache hits, and stage timings.
% !caps: !io
% -spec xal_print_build_text(list()) -> any().
xal_print_build_text(St) ->
    print(
        bytes_concat(
            [
                "Built ",
                al_at(St, 0),
                " (",
                al_str(al_at(St, 18)),
                " B, ",
                al_str(al_at(St, 5)),
                " engines, cache ",
                al_str(al_at(St, 7)),
                "/",
                al_str(al_at(St, 4)),
                " hits) in ",
                xal_fmt_ms10(al_at(St, 17)),
                " ms (scan=",
                xal_fmt_ms10(al_at(St, 13)),
                ", compile=",
                xal_fmt_ms10(al_at(St, 14)),
                ", load=",
                xal_fmt_ms10(al_at(St, 15)),
                ", link=",
                xal_fmt_ms10(al_at(St, 16)),
                ")"
            ]
        )
    ).

%% Self-test verifying XAO1 symbol escaping/unescaping (including empty \e and special bytes) across XAO7 round-trips.
xal_st_name_escape() ->
    Txt = ("XAO1 o_esc_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:a\\sb\\tc\\nd\\r\\\\e;\"|#:,é% 0\n" ++ "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nEXPORT a\\sb xclo:a\\sb @cdata+0 1\nEXPORT \\e xclo: @cdata+0 1\nEND\n"),
    {values, O1, E1} = xal_parse_xao1(Txt),
    case al_truthy(E1) of
        true -> ("name-escape parse: " ++ E1);
        false ->
            Defs = al_at(O1, 7),
            {values, Q1, D1} = xal_decode_xao2(xal_encode_xao2(O1)),
            case al_truthy(D1) of
                true -> ("name-escape XAO7 round trip: " ++ D1);
                false ->
                    S1 = xal_serialize_xao1(Q1),
                    case (string_find(S1, "TEXT_DEF xfn:a\\sb\\tc\\nd\\r\\\\e", 0) < 0) of
                        true -> "name-escape: serializer did not re-escape names";
                        false -> case (string_find(S1, "EXPORT \\e xclo: ", 0) < 0) of
                            true -> "name-escape: empty name not re-escaped";
                            false -> {values, O2, E2} = xal_parse_xao1(S1),
                            case (al_truthy(E2) orelse (not (al_at(O2, 7) =:= Defs))) of
                                true -> "name-escape: serialize/parse round trip differs";
                                false ->
                                    {values, _O3, E3} = xal_parse_xao1("XAO1 o_bad_\nTEXT_DEF xfn:a\\q 0\nEND\n"),
                                    case (E3 =:= nil orelse E3 =:= []) of
                                        true -> "name-escape: malformed escape accepted";
                                        false -> nil
                                    end
                            end
                        end
                    end
            end
    end.

%% Cache identity self-tests: SHA-256 keys, key sensitivity, old-format caches ignored, stale temp reaping
%% Check that a string is a 64-character lowercase hexadecimal SHA-256 digest.
% -spec xal_st_hex_ok_p(string()) -> boolean().
xal_st_hex_ok_p(H) ->
    ((al_len(H) =:= 64) andalso (H =:= string:lowercase(H))).

%% Self-test verifying SHA-256 content keys, manifest key sensitivity, length-prefixed multi-hashing, and bumped cache filenames.
xal_st_cache_checks_1() ->
    Fa = [al_vec([0, "m/a.aln", 1, 0, xal_hash16("(def f () 1)")])],
    Fb = [al_vec([0, "m/a.aln", 1, 0, xal_hash16("(def f () 2)")])],
    K1 = xal_manifest_key("ck", Fa),
    K2 = xal_manifest_key("ck", Fb),
    K3 = xal_manifest_key("ck2", Fa),
    case (not (xal_hash16("abc") =:= "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")) of
        true -> "cache self-test: xal-hash16 is not SHA-256";
        false -> case (not al_truthy(xal_st_hex_ok_p(K1))) of
            true -> "cache self-test: manifest key is not a 256-bit hex digest";
            false -> case (K1 =:= K2) of
                true -> "cache self-test: manifest key unchanged after a one-byte source change";
                false -> case (K1 =:= K3) of
                    true -> "cache self-test: manifest key ignores the compiler key";
                    false -> case (xal_hash16("(def f () 1)") =:= xal_hash16("(def f () 2)")) of
                        true -> "cache self-test: source hash ignores a one-byte change";
                        false -> case (xal_hash16_multi(["ab", "c"]) =:= xal_hash16_multi(["a", "bc"])) of
                            true -> "cache self-test: multi-key encoding is ambiguous";
                            false -> case (xal_plan_file_name() =:= "_plan_v1.bin") of
                                true -> "cache self-test: plan cache format not bumped";
                                false -> case (xal_sig_file_name() =:= "_sigs_v5.bin") of
                                    true -> "cache self-test: sig cache format not bumped";
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Self-test verifying private cache dir validation, stale .tmp_ reaping, legacy-format cleanup, and preservation of user files.
% !caps: (!fs !exec !try)
% -spec xal_st_cache_dir_checks(string()) -> any().
xal_st_cache_dir_checks(Td) ->
    OldT = xal_path_join(Td, ".tmp_mall_123.aln"),
    NewT = xal_path_join(Td, ".tmp_mall_456.aln"),
    Keep = xal_path_join(Td, "keep_x.xao2"),
    Oldp = xal_path_join(Td, "_plan_v1.bin"),
    Olds = xal_path_join(Td, "_sigs_v5.bin"),
    Oldo = xal_path_join(Td, "mod_0123456789abcdef.xao2"),
    Newo = xal_path_join(Td, ("mod_" ++ xal_hash16("k") ++ ".xao2")),
    W6 = al_try(fun() -> bytes_write_file("x", Oldo, 384) end),
    Look = xal_path_join(Td, "notes_0123456789abcdef.xao2"),
    Look2 = xal_path_join(Td, "_sigs_v3.bin"),
    Orph = xal_path_join(Td, "xif_0123456789abcdef.xif.mac"),
    Wl = al_try(fun() -> bytes_write_file("user", Look, 384) end),
    Wl2 = al_try(fun() -> bytes_write_file("user", Look2, 384) end),
    Wm = al_try(fun() -> bytes_write_file("m", Orph, 384) end),
    Wm1 = al_try(fun() -> bytes_write_file("m", (Oldp ++ ".mac"), 384) end),
    Wm2 = al_try(fun() -> bytes_write_file("m", (Olds ++ ".mac"), 384) end),
    Wm3 = al_try(fun() -> bytes_write_file("m", (Oldo ++ ".mac"), 384) end),
    W7 = al_try(fun() -> bytes_write_file("x", Newo, 384) end),
    Mk = xal_path_join(Td, ".alien-cache-marker"),
    W8 = al_try(fun() -> bytes_write_file("marker", Mk, 384) end),
    W1 = al_try(fun() -> bytes_write_file("x", OldT, 384) end),
    W2 = al_try(fun() -> bytes_write_file("x", NewT, 384) end),
    W3 = al_try(fun() -> bytes_write_file("x", Keep, 384) end),
    W4 = al_try(fun() -> bytes_write_file("XPL1garbage-garbage-garbage-garbage", Oldp, 384) end),
    W5 = al_try(fun() -> bytes_write_file("XSG6garbage", Olds, 384) end),
    _T = sys_exec(["/usr/bin/touch", "-d", "3 hours ago", OldT, Keep], ""),
    case (not ((al_at(W1, 0) =:= ok) andalso
        (al_at(W2, 0) =:= ok) andalso
        (al_at(W3, 0) =:= ok) andalso
        (al_at(W4, 0) =:= ok) andalso
        (al_at(W5, 0) =:= ok) andalso
        (al_at(W6, 0) =:= ok) andalso
        (al_at(W7, 0) =:= ok) andalso
        (al_at(W8, 0) =:= ok) andalso
        (al_at(Wl, 0) =:= ok) andalso
        (al_at(Wl2, 0) =:= ok) andalso
        (al_at(Wm, 0) =:= ok) andalso
        (al_at(Wm1, 0) =:= ok) andalso
        (al_at(Wm2, 0) =:= ok) andalso
        (al_at(Wm3, 0) =:= ok))) of
        true -> "cache self-test: cannot create fixtures";
        false -> case al_null(xal_prepare_cache_dir(Td)) of
            true -> "cache self-test: private cache dir rejected";
            false -> case al_truthy(sys_stat(OldT)) of
                true -> "cache self-test: stale .tmp_ file was not reaped";
                false -> case al_null(sys_stat(NewT)) of
                    true -> "cache self-test: fresh .tmp_ file was reaped";
                    false -> case al_null(sys_stat(Keep)) of
                        true -> "cache self-test: non-temp cache file was reaped";
                        false -> case al_truthy(sys_stat(Oldp)) of
                            true -> "cache self-test: old-format plan file was not removed";
                            false -> case al_truthy(sys_stat(Olds)) of
                                true -> "cache self-test: old-format sig file was not removed";
                                false -> case al_truthy(sys_stat(Oldo)) of
                                    true -> "cache self-test: old-format 16-hex object was not removed";
                                    false -> case al_truthy(sys_stat((Oldp ++ ".mac"))) of
                                        true -> "cache self-test: old-format plan sidecar was left behind";
                                        false -> case al_truthy(sys_stat((Olds ++ ".mac"))) of
                                            true -> "cache self-test: old-format sig sidecar was left behind";
                                            false -> case al_truthy(sys_stat((Oldo ++ ".mac"))) of
                                                true -> "cache self-test: old-format object sidecar was left behind";
                                                false -> case al_truthy(sys_stat(Orph)) of
                                                    true -> "cache self-test: orphan old-format sidecar was not removed";
                                                    false -> case al_null(sys_stat(Look)) of
                                                        true -> "cache self-test: look-alike user .xao2 without sidecar was deleted";
                                                        false -> case al_null(sys_stat(Look2)) of
                                                            true -> "cache self-test: look-alike user _sigs_v3.bin without sidecar was deleted";
                                                            false -> case al_null(sys_stat(Newo)) of
                                                                true -> "cache self-test: current-format 64-hex object was removed";
                                                                false -> case al_null(sys_stat(Mk)) of
                                                                    true -> "cache self-test: Makefile .alien-cache-marker was removed";
                                                                    false -> Key = "0123456789abcdef0123456789abcdef0123456789abcdef",
                                                                    Sg = al_try(fun() -> xal_load_sig_cache(Key, xal_path_join(Td, xal_sig_file_name())) end),
                                                                    Pl = al_try(fun() -> xal_try_load_plan(Key, xal_path_join(Td, xal_plan_file_name()), xal_hash16("m"), Td) end),
                                                                    case (not ((al_at(Sg, 0) =:= ok) andalso (xal_list_len(maps:keys(al_at(Sg, 1))) =:= 0))) of
                                                                        true -> "cache self-test: old-format sig cache was not ignored";
                                                                        false -> case (not (al_at(Pl, 0) =:= ok)) of
                                                                            true -> "cache self-test: old-format plan cache was not ignored";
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
    end.

%% A refused (group-writable or symlinked/traversal) cache dir must be left untouched: no reaping or subdir creation.
% !caps: (!io !fs !exec !try)
% -spec xal_st_refused_dir_check(string()) -> any().
xal_st_refused_dir_check(Td) ->
    Bad = xal_path_join(Td, "refused"),
    T1 = xal_path_join(Bad, ".tmp_old_1.aln"),
    O1 = xal_path_join(Bad, "_plan_v1.bin"),
    Victim = xal_path_join(Td, "refused_sym_victim"),
    Exsub = xal_path_join(Victim, "existing_sub"),
    Reald = xal_path_join(Td, "refused_real_dir"),
    Symc = xal_path_join(Td, "refused_sym_cache"),
    Dang = xal_path_join(Td, "refused_dang_sym"),
    _M = sys_exec(["/bin/mkdir", "-m", "770", Bad], ""),
    _Mv = sys_exec(["/bin/mkdir", "-m", "700", Victim], ""),
    _Me = sys_exec(["/bin/mkdir", "-m", "700", Exsub], ""),
    _Mr = sys_exec(["/bin/mkdir", "-m", "700", Reald], ""),
    _Ln = sys_exec(["/bin/ln", "-s", "--", Victim, Symc], ""),
    _Lnd = sys_exec(["/bin/ln", "-s", "--", xal_path_join(Victim, "nonexistent"), Dang], ""),
    W1 = al_try(fun() -> bytes_write_file("x", T1, 384) end),
    W2 = al_try(fun() -> bytes_write_file("x", O1, 384) end),
    _T = sys_exec(["/usr/bin/touch", "-d", "3 hours ago", T1], ""),
    _C = sys_exec(["/bin/chmod", "770", Bad], ""),
    Exe = al_car(sys_argv()),
    Comp = xal_path_join(Td, "refused_sym_fake_comp"),
    Src = xal_path_join(Td, "refused_sym_u.aln"),
    Man = xal_path_join(Td, "refused_sym_m.manifest"),
    Wc = al_try(fun() -> bytes_write_file("fake", Comp, 448) end),
    Ws = al_try(fun() -> bytes_write_file("(def main () 0)\n", Src, 384) end),
    Wm = al_try(fun() -> bytes_write_file((Src ++ "\n"), Man, 384) end),
    OutEx = xal_path_join(Td, "refused_sym_out.elf"),
    RCwd = sys_exec(
        [
            "/bin/sh",
            "-c",
            "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"",
            "_",
            Symc,
            Exe,
            "--manifest",
            Man,
            "--out-elf",
            OutEx,
            "--compiler",
            Comp,
            "--cache-dir",
            "rel_sub"
        ],
        ""
    ),
    RCwdEx = sys_exec(
        [
            "/bin/sh",
            "-c",
            "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"",
            "_",
            Symc,
            Exe,
            "--manifest",
            Man,
            "--out-elf",
            OutEx,
            "--compiler",
            Comp,
            "--cache-dir",
            "existing_sub"
        ],
        ""
    ),
    PfSym = begin
        {values, St, _D, _K, _S, _Si} = xal_preflight_build(xal_path_join(Symc, "existing_sub"), OutEx),
        St
    end,
    PfDot = begin
        {values, St_1, _D_1, _K_1, _S_1, _Si_1} = xal_preflight_build(xal_path_join(Td, "refused_real_dir/../refused_sym_cache/existing_sub"), OutEx),
        St_1
    end,
    case (not ((al_at(W1, 0) =:= ok) andalso
        (al_at(W2, 0) =:= ok) andalso
        (al_at(Wc, 0) =:= ok) andalso
        (al_at(Ws, 0) =:= ok) andalso
        (al_at(Wm, 0) =:= ok))) of
        true -> "refused-dir self-test: cannot create fixtures";
        false -> case al_truthy(xal_prepare_cache_dir(Bad)) of
            true -> "refused-dir self-test: group-writable cache dir was accepted";
            false -> case al_null(sys_stat(T1)) of
                true -> "refused-dir self-test: stale .tmp_ file deleted in a refused dir";
                false -> case al_null(sys_stat(O1)) of
                    true -> "refused-dir self-test: old-format file deleted in a refused dir";
                    false -> case al_truthy(xal_prepare_cache_dir(Symc)) of
                        true -> "refused-dir self-test: direct symlink cache dir was accepted";
                        false -> case al_truthy(xal_prepare_cache_dir(xal_path_join(Symc, "sub"))) of
                            true -> "refused-dir self-test: child of symlink cache dir was accepted";
                            false -> case al_truthy(xal_prepare_cache_dir(xal_path_join(Td, "refused_ghost/../refused_sym_cache/sub"))) of
                                true -> "refused-dir self-test: ghost/../sym_cache/sub traversal was accepted";
                                false -> case al_truthy(xal_prepare_cache_dir(xal_path_join(Td, "refused_ghost/../refused_sym_cache/.."))) of
                                    true -> "refused-dir self-test: ghost/../sym_cache/.. traversal was accepted";
                                    false -> case al_truthy(xal_prepare_cache_dir(xal_path_join(Td, "refused_ghost/../refused_dang_sym/.."))) of
                                        true -> "refused-dir self-test: ghost/../dang_sym/.. dangling symlink traversal was accepted";
                                        false -> case al_truthy(xal_prepare_cache_dir(xal_path_join(Td, "refused_ghost/../refused_dang_sym/../sub"))) of
                                            true -> "refused-dir self-test: ghost/../dang_sym/../sub dangling symlink traversal was accepted";
                                            false -> case (not (PfSym =:= 'bad-cache')) of
                                                true -> "refused-dir self-test: xal-preflight-build accepted existing 0700 dir under symlink parent";
                                                false -> case (not (PfDot =:= 'bad-cache')) of
                                                    true -> "refused-dir self-test: xal-preflight-build accepted real_dir/../sym_cache/existing_sub";
                                                    false -> case (al_car(RCwd) =:= 0) of
                                                        true -> "refused-dir self-test: relative --cache-dir in symlinked CWD was accepted";
                                                        false -> case (al_car(RCwdEx) =:= 0) of
                                                            true -> "refused-dir self-test: relative existing --cache-dir in symlinked CWD was accepted";
                                                            false -> case al_truthy(sys_stat(xal_path_join(Victim, "sub"))) of
                                                                true -> "refused-dir self-test: sub dir created inside symlink target";
                                                                false -> case al_truthy(sys_stat(xal_path_join(Victim, "rel_sub"))) of
                                                                    true -> "refused-dir self-test: rel_sub created inside symlink target via CWD";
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

%% Self-test assertion requiring xal-output-cache-alias to reject an aliased output path with the expected diagnostic.
% !caps: (!fs-ro !exec !try)
% -spec xal_st_alias_expect_hit(string(), string(), any(), any(), any(), any(), string()) -> any().
xal_st_alias_expect_hit(Label, Out, Cdir, Kfile, Pfile, Sdir, WantSub) ->
    {values, Hit, Err} = xal_output_cache_alias(Out, Cdir, Kfile, Pfile, Sdir),
    case al_truthy(Err) of
        true -> ("cache-alias self-test (" ++ Label ++ "): unexpected check error: " ++ Err);
        false -> case (Hit =:= nil orelse Hit =:= []) of
            true -> ("cache-alias self-test (" ++ Label ++ "): aliased output was accepted: " ++ Out);
            false -> case (string_find(Hit, WantSub, 0) < 0) of
                true -> ("cache-alias self-test (" ++ Label ++ "): expected '" ++ WantSub ++ "' in: " ++ Hit);
                false -> nil
            end
        end
    end.

%% Self-test assertion requiring xal-output-cache-alias to accept a valid non-aliasing output path.
% !caps: (!fs-ro !exec !try)
% -spec xal_st_alias_expect_ok(string(), string(), any(), any(), any(), any()) -> any().
xal_st_alias_expect_ok(Label, Out, Cdir, Kfile, Pfile, Sdir) ->
    {values, Hit, Err} = xal_output_cache_alias(Out, Cdir, Kfile, Pfile, Sdir),
    case al_truthy(Err) of
        true -> ("cache-alias self-test (" ++ Label ++ "): unexpected check error: " ++ Err);
        false -> case al_truthy(Hit) of
            true -> ("cache-alias self-test (" ++ Label ++ "): valid output rejected: " ++ Hit);
            false -> nil
        end
    end.

%% End-to-end CLI self-test asserting that alien-link rejects an aliased --out-elf before writing or staging.
% !caps: !exec
% -spec xal_st_cli_alias_reject(string(), string(), any(), string(), string(), string(), string(), string()) -> any().
xal_st_cli_alias_reject(Label, Exe, Kf, Man, Comp, Cdir, Out, WantSub) ->
    Cmd = case al_truthy(Kf) of
        true ->
            [
                "/usr/bin/env",
                ("ALIEN_XAO_KEY_FILE=" ++ Kf),
                Exe,
                "--manifest",
                Man,
                "--out-elf",
                Out,
                "--compiler",
                Comp,
                "--cache-dir",
                Cdir
            ];
        false -> [Exe, "--manifest", Man, "--out-elf", Out, "--compiler", Comp, "--cache-dir", Cdir]
    end,
    R = sys_exec(Cmd, ""),
    Comb = (al_car(al_cdr(R)) ++ al_nth(2, R)),
    case (al_car(R) =:= 0) of
        true -> ("cache-alias CLI (" ++ Label ++ "): accepted aliased --out-elf " ++ Out);
        false -> case (string_find(Comb, WantSub, 0) < 0) of
            true -> ("cache-alias CLI (" ++ Label ++ "): expected '" ++ WantSub ++ "', got: " ++ xal_tail_str(Comb, 200));
            false -> nil
        end
    end.

%% Comprehensive self-test covering cache-dir, key-file, plan-file, staging-dir, symlink, and input aliasing guards.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_st_cache_alias_checks(string()) -> any().
xal_st_cache_alias_checks(Td) ->
    Exe = al_car(sys_argv()),
    Cdir = xal_path_join(Td, "acache"),
    Cdir2 = xal_path_join(Td, "acache2"),
    CdirSym = xal_path_join(Td, "acache_sym"),
    Kdir = xal_path_join(Td, "akeys"),
    Kfile = xal_path_join(Kdir, "cache.key"),
    Sdir = xal_path_join(Td, ".alien-xao.fake"),
    Fhome = xal_path_join(Td, "fhome"),
    Defkey = xal_path_join(Fhome, ".config/alien/xao-cache.key"),
    Comp = xal_path_join(Td, "fake_comp"),
    Src = xal_path_join(Td, "u.aln"),
    Man = xal_path_join(Td, "m.manifest"),
    Plan = xal_path_join(Cdir, xal_plan_file_name()),
    SymCdir = xal_path_join(Td, "sym_cache"),
    SymPlan = xal_path_join(Td, "sym_plan"),
    SymNew = xal_path_join(Td, "sym_new"),
    SymKey = xal_path_join(Td, "sym_key"),
    SymIn = xal_path_join(Td, "sym_in"),
    SymDangIn = xal_path_join(Td, "sym_dang_in"),
    SymDir = xal_path_join(Td, "sym_dir"),
    OutInCache = xal_path_join(CdirSym, "out_link"),
    Setup = sys_exec(
        [
            "/bin/sh",
            "-c",
            ("set -eu; umask 077; " ++ "mkdir -m 700 -- \"$1\" \"$2\" \"$3\" \"$4\" \"$5\" \"$6\"; " ++ "printf '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef' > \"$7\"; chmod 600 -- \"$7\"; " ++ "ln -s -- \"$1\" \"$8\"; " ++ "ln -s -- \"$1/_plan_v2.bin\" \"$9\"; " ++ "ln -s -- \"$1/nonexistent.xao2\" \"${10}\"; " ++ "ln -s -- \"$7\" \"${11}\"; " ++ "ln -s -- \"${12}\" \"${13}\"; " ++ "ln -s -- \"${14}/not_yet.aln\" \"${15}\"; " ++ "ln -s -- \"${14}\" \"${16}\"; " ++ "ln -s -- \"${14}/safe_out\" \"${17}\""),
            "_",
            Cdir,
            Cdir2,
            CdirSym,
            Kdir,
            Sdir,
            Fhome,
            Kfile,
            SymCdir,
            SymPlan,
            SymNew,
            SymKey,
            Src,
            SymIn,
            Td,
            SymDangIn,
            SymDir,
            OutInCache
        ],
        ""
    ),
    Wc = al_try(fun() -> bytes_write_file("fake-compiler-bytes", Comp, 448) end),
    Ws = al_try(fun() -> bytes_write_file("(def xa-cli-main () 0)\n", Src, 384) end),
    Wm = al_try(fun() -> bytes_write_file((Src ++ "\n"), Man, 384) end),
    case (not ((al_car(Setup) =:= 0) andalso
        (al_at(Wc, 0) =:= ok) andalso
        (al_at(Ws, 0) =:= ok) andalso
        (al_at(Wm, 0) =:= ok))) of
        true -> "cache-alias self-test: cannot create fixtures";
        false ->
            case xal_st_alias_expect_hit("cache-dir", Cdir, Cdir, Kfile, Plan, Sdir, "cache directory") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xal_st_alias_expect_hit(
                        "cache-dir-slash",
                        (Cdir ++ "/"),
                        Cdir,
                        Kfile,
                        Plan,
                        Sdir,
                        "cache directory"
                    ) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xal_st_alias_expect_hit(
                                "cache-dir-dot",
                                xal_path_join(Cdir, "."),
                                Cdir,
                                Kfile,
                                Plan,
                                Sdir,
                                "cache directory"
                            ) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case xal_st_alias_expect_hit(
                                        "cache-dir-dotdot",
                                        xal_path_join(Cdir, ".."),
                                        Cdir,
                                        Kfile,
                                        Plan,
                                        Sdir,
                                        "cache directory"
                                    ) of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case xal_st_alias_expect_hit(
                                                "cache-dir-sub-dotdot2",
                                                xal_path_join(Cdir, "sub/../.."),
                                                Cdir,
                                                Kfile,
                                                Plan,
                                                Sdir,
                                                "cache directory"
                                            ) of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case xal_st_alias_expect_hit("cache-dir-sym", SymCdir, Cdir, Kfile, Plan, Sdir, "cache directory") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case xal_st_alias_expect_hit("key-file", Kfile, Cdir, Kfile, Plan, Sdir, "cache key file") of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    case xal_st_alias_expect_hit("key-sym", SymKey, Cdir, Kfile, Plan, Sdir, "cache key file") of
                                                                        AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                        _ ->
                                                                            case xal_st_alias_expect_hit("plan-missing", Plan, Cdir, Kfile, Plan, Sdir, "plan file") of
                                                                                AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                                _ ->
                                                                                    case xal_st_alias_expect_hit("plan-dangling-sym", SymPlan, Cdir, Kfile, Plan, Sdir, "plan file") of
                                                                                        AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                        _ ->
                                                                                            case xal_st_alias_expect_hit(
                                                                                                "cache-new-file",
                                                                                                xal_path_join(Cdir, "new.elf"),
                                                                                                Cdir,
                                                                                                Kfile,
                                                                                                Plan,
                                                                                                Sdir,
                                                                                                "cache directory"
                                                                                            ) of
                                                                                                AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                                _ ->
                                                                                                    case xal_st_alias_expect_hit(
                                                                                                        "cache-new-sub",
                                                                                                        xal_path_join(Cdir, "sub/new.elf"),
                                                                                                        Cdir,
                                                                                                        Kfile,
                                                                                                        Plan,
                                                                                                        Sdir,
                                                                                                        "cache directory"
                                                                                                    ) of
                                                                                                        AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                        _ ->
                                                                                                            case xal_st_alias_expect_hit(
                                                                                                                "cache-sym-new",
                                                                                                                xal_path_join(SymCdir, "new.elf"),
                                                                                                                Cdir,
                                                                                                                Kfile,
                                                                                                                Plan,
                                                                                                                Sdir,
                                                                                                                "cache directory"
                                                                                                            ) of
                                                                                                                AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                                _ ->
                                                                                                                    case xal_st_alias_expect_hit("cache-dangling-sym", SymNew, Cdir, Kfile, Plan, Sdir, "cache directory") of
                                                                                                                        AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                        _ ->
                                                                                                                            case xal_st_alias_expect_hit(
                                                                                                                                "cache-sym-pointing-out",
                                                                                                                                OutInCache,
                                                                                                                                CdirSym,
                                                                                                                                Kfile,
                                                                                                                                "",
                                                                                                                                Sdir,
                                                                                                                                "cache directory"
                                                                                                                            ) of
                                                                                                                                AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15;
                                                                                                                                _ ->
                                                                                                                                    case xal_st_alias_expect_hit(
                                                                                                                                        "cache-sym-pointing-out-slash",
                                                                                                                                        (OutInCache ++ "/"),
                                                                                                                                        CdirSym,
                                                                                                                                        Kfile,
                                                                                                                                        "",
                                                                                                                                        Sdir,
                                                                                                                                        "cache directory"
                                                                                                                                    ) of
                                                                                                                                        AlOr_16 when AlOr_16 =/= nil, AlOr_16 =/= false -> AlOr_16;
                                                                                                                                        _ ->
                                                                                                                                            case xal_st_alias_expect_hit("stage-dir", Sdir, Cdir, Kfile, Plan, Sdir, "staging directory") of
                                                                                                                                                AlOr_17 when AlOr_17 =/= nil, AlOr_17 =/= false -> AlOr_17;
                                                                                                                                                _ ->
                                                                                                                                                    case xal_st_alias_expect_hit(
                                                                                                                                                        "stage-file",
                                                                                                                                                        xal_path_join(Sdir, "compiler"),
                                                                                                                                                        Cdir,
                                                                                                                                                        Kfile,
                                                                                                                                                        Plan,
                                                                                                                                                        Sdir,
                                                                                                                                                        "staging directory"
                                                                                                                                                    ) of
                                                                                                                                                        AlOr_18 when AlOr_18 =/= nil, AlOr_18 =/= false -> AlOr_18;
                                                                                                                                                        _ ->
                                                                                                                                                            case xal_st_alias_expect_hit(
                                                                                                                                                                "stage-new",
                                                                                                                                                                xal_path_join(Sdir, "new.elf"),
                                                                                                                                                                Cdir,
                                                                                                                                                                Kfile,
                                                                                                                                                                Plan,
                                                                                                                                                                Sdir,
                                                                                                                                                                "staging directory"
                                                                                                                                                            ) of
                                                                                                                                                                AlOr_19 when AlOr_19 =/= nil, AlOr_19 =/= false -> AlOr_19;
                                                                                                                                                                _ ->
                                                                                                                                                                    case xal_st_alias_expect_ok("normal-new", xal_path_join(Td, "normal.elf"), Cdir, Kfile, Plan, Sdir) of
                                                                                                                                                                        AlOr_20 when AlOr_20 =/= nil, AlOr_20 =/= false -> AlOr_20;
                                                                                                                                                                        _ ->
                                                                                                                                                                            case xal_st_alias_expect_ok(
                                                                                                                                                                                "sibling-prefix",
                                                                                                                                                                                xal_path_join(Cdir2, "sibling.elf"),
                                                                                                                                                                                Cdir,
                                                                                                                                                                                Kfile,
                                                                                                                                                                                Plan,
                                                                                                                                                                                Sdir
                                                                                                                                                                            ) of
                                                                                                                                                                                AlOr_21 when AlOr_21 =/= nil, AlOr_21 =/= false -> AlOr_21;
                                                                                                                                                                                _ ->
                                                                                                                                                                                    case xal_st_alias_expect_ok(
                                                                                                                                                                                        "new-parent-dir",
                                                                                                                                                                                        xal_path_join(Td, "fresh_out/normal.elf"),
                                                                                                                                                                                        Cdir,
                                                                                                                                                                                        Kfile,
                                                                                                                                                                                        Plan,
                                                                                                                                                                                        Sdir
                                                                                                                                                                                    ) of
                                                                                                                                                                                        AlOr_22 when AlOr_22 =/= nil, AlOr_22 =/= false -> AlOr_22;
                                                                                                                                                                                        _ ->
                                                                                                                                                                                            case begin
                                                                                                                                                                                                {values, A1, E1} = xal_output_input_alias(SymIn, [Comp, Man, Src]),
                                                                                                                                                                                                {values, A2, E2} = xal_output_input_alias(SymDangIn, [xal_path_join(Td, "not_yet.aln")]),
                                                                                                                                                                                                {values, A3, E3} = xal_output_input_alias(xal_path_join(SymDir, "u.aln"), [Comp, Man, Src]),
                                                                                                                                                                                                {values, A4, E4} = xal_output_input_alias(xal_path_join(Td, "brand_new.elf"), [Comp, Man, Src]),
                                                                                                                                                                                                case (al_truthy(E1) orelse (not (A1 =:= Src))) of
                                                                                                                                                                                                    true -> "cache-alias self-test: symlink to input was not caught";
                                                                                                                                                                                                    false -> case (al_truthy(E2) orelse (A2 =:= nil orelse A2 =:= [])) of
                                                                                                                                                                                                        true -> "cache-alias self-test: dangling symlink to non-existent input was not caught";
                                                                                                                                                                                                        false -> case (al_truthy(E3) orelse (not (A3 =:= Src))) of
                                                                                                                                                                                                            true -> "cache-alias self-test: symlinked-dir path to input was not caught";
                                                                                                                                                                                                            false -> case (al_truthy(E4) orelse al_truthy(A4)) of
                                                                                                                                                                                                                true -> "cache-alias self-test: non-existent non-aliasing output falsely flagged";
                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                            end
                                                                                                                                                                                                        end
                                                                                                                                                                                                    end
                                                                                                                                                                                                end
                                                                                                                                                                                            end of
                                                                                                                                                                                                AlOr_23 when AlOr_23 =/= nil, AlOr_23 =/= false -> AlOr_23;
                                                                                                                                                                                                _ ->
                                                                                                                                                                                                    case begin
                                                                                                                                                                                                        LfPath = xal_path_join(Td, "line\nbreak.aln"),
                                                                                                                                                                                                        {values, Alias, Err} = xal_output_input_alias(LfPath, [Comp, LfPath, Src]),
                                                                                                                                                                                                        case (al_truthy(Err) orelse (not (Alias =:= LfPath))) of
                                                                                                                                                                                                            true -> "cache-alias self-test: input with a newline was not caught";
                                                                                                                                                                                                            false -> nil
                                                                                                                                                                                                        end
                                                                                                                                                                                                    end of
                                                                                                                                                                                                        AlOr_24 when AlOr_24 =/= nil, AlOr_24 =/= false -> AlOr_24;
                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                            case begin
                                                                                                                                                                                                                FakeComp = al_vec([Comp, "ck", Comp, "0123456789abcdef0123456789abcdef", "x86_64-linux", Kfile, Sdir]),
                                                                                                                                                                                                                {values, _S1, B1} = xal_build_manifest_private(Man, Plan, FakeComp, Cdir, [1 | 65536]),
                                                                                                                                                                                                                {values, _S2, B2} = xal_build_manifest_private(Man, SymPlan, FakeComp, Cdir, [1 | 65536]),
                                                                                                                                                                                                                {values, _S3, B3} = xal_build_manifest_private(Man, Kfile, FakeComp, Cdir, [1 | 65536]),
                                                                                                                                                                                                                {values, _S4, B4} = xal_build_manifest_private(Man, xal_path_join(Sdir, "new.elf"), FakeComp, Cdir, [1 | 65536]),
                                                                                                                                                                                                                case ((B1 =:= nil orelse B1 =:= []) orelse (string_find(B1, "plan file", 0) < 0)) of
                                                                                                                                                                                                                    true -> "cache-alias private: plan file not rejected";
                                                                                                                                                                                                                    false -> case ((B2 =:= nil orelse B2 =:= []) orelse (string_find(B2, "plan file", 0) < 0)) of
                                                                                                                                                                                                                        true -> "cache-alias private: dangling plan symlink not rejected";
                                                                                                                                                                                                                        false -> case ((B3 =:= nil orelse B3 =:= []) orelse (string_find(B3, "key file", 0) < 0)) of
                                                                                                                                                                                                                            true -> "cache-alias private: key file not rejected";
                                                                                                                                                                                                                            false -> case ((B4 =:= nil orelse B4 =:= []) orelse (string_find(B4, "staging directory", 0) < 0)) of
                                                                                                                                                                                                                                true -> "cache-alias private: staging path not rejected";
                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                        end
                                                                                                                                                                                                                    end
                                                                                                                                                                                                                end
                                                                                                                                                                                                            end of
                                                                                                                                                                                                                AlOr_25 when AlOr_25 =/= nil, AlOr_25 =/= false -> AlOr_25;
                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                    case xal_st_cli_alias_reject("cli-cdir", Exe, Kfile, Man, Comp, Cdir, Cdir, "XAO output aliases") of
                                                                                                                                                                                                                        AlOr_26 when AlOr_26 =/= nil, AlOr_26 =/= false -> AlOr_26;
                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                            case xal_st_cli_alias_reject("cli-key", Exe, Kfile, Man, Comp, Cdir, Kfile, "cache key file") of
                                                                                                                                                                                                                                AlOr_27 when AlOr_27 =/= nil, AlOr_27 =/= false -> AlOr_27;
                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                    case xal_st_cli_alias_reject("cli-sym-key", Exe, Kfile, Man, Comp, Cdir, SymKey, "cache key file") of
                                                                                                                                                                                                                                        AlOr_28 when AlOr_28 =/= nil, AlOr_28 =/= false -> AlOr_28;
                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                            case xal_st_cli_alias_reject("cli-plan", Exe, Kfile, Man, Comp, Cdir, Plan, "plan file") of
                                                                                                                                                                                                                                                AlOr_29 when AlOr_29 =/= nil, AlOr_29 =/= false -> AlOr_29;
                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                    case xal_st_cli_alias_reject("cli-sym-plan", Exe, Kfile, Man, Comp, Cdir, SymPlan, "plan file") of
                                                                                                                                                                                                                                                        AlOr_30 when AlOr_30 =/= nil, AlOr_30 =/= false -> AlOr_30;
                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                            case xal_st_cli_alias_reject("cli-sym-new", Exe, Kfile, Man, Comp, Cdir, SymNew, "cache directory") of
                                                                                                                                                                                                                                                                AlOr_31 when AlOr_31 =/= nil, AlOr_31 =/= false -> AlOr_31;
                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                    case xal_st_cli_alias_reject(
                                                                                                                                                                                                                                                                        "cli-sub-in-cache",
                                                                                                                                                                                                                                                                        Exe,
                                                                                                                                                                                                                                                                        Kfile,
                                                                                                                                                                                                                                                                        Man,
                                                                                                                                                                                                                                                                        Comp,
                                                                                                                                                                                                                                                                        Cdir,
                                                                                                                                                                                                                                                                        xal_path_join(Cdir, "sub/evil"),
                                                                                                                                                                                                                                                                        "cache directory"
                                                                                                                                                                                                                                                                    ) of
                                                                                                                                                                                                                                                                        AlOr_32 when AlOr_32 =/= nil, AlOr_32 =/= false -> AlOr_32;
                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                            case case al_truthy(sys_stat(xal_path_join(Cdir, "sub"))) of
                                                                                                                                                                                                                                                                                true -> "cache-alias CLI: staging created subdirectory inside cache-dir before rejecting --out-elf";
                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                            end of
                                                                                                                                                                                                                                                                                AlOr_33 when AlOr_33 =/= nil, AlOr_33 =/= false -> AlOr_33;
                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                    begin
                                                                                                                                                                                                                                                                                        Rd = sys_exec(
                                                                                                                                                                                                                                                                                            [
                                                                                                                                                                                                                                                                                                "/usr/bin/env",
                                                                                                                                                                                                                                                                                                "-u",
                                                                                                                                                                                                                                                                                                "ALIEN_XAO_KEY_FILE",
                                                                                                                                                                                                                                                                                                "-u",
                                                                                                                                                                                                                                                                                                "XDG_CONFIG_HOME",
                                                                                                                                                                                                                                                                                                ("HOME=" ++ Fhome),
                                                                                                                                                                                                                                                                                                Exe,
                                                                                                                                                                                                                                                                                                "--manifest",
                                                                                                                                                                                                                                                                                                Man,
                                                                                                                                                                                                                                                                                                "--out-elf",
                                                                                                                                                                                                                                                                                                Defkey,
                                                                                                                                                                                                                                                                                                "--compiler",
                                                                                                                                                                                                                                                                                                Comp,
                                                                                                                                                                                                                                                                                                "--cache-dir",
                                                                                                                                                                                                                                                                                                Cdir
                                                                                                                                                                                                                                                                                            ],
                                                                                                                                                                                                                                                                                            ""
                                                                                                                                                                                                                                                                                        ),
                                                                                                                                                                                                                                                                                        Comb = (al_car(al_cdr(Rd)) ++ al_nth(2, Rd)),
                                                                                                                                                                                                                                                                                        case (al_car(Rd) =:= 0) of
                                                                                                                                                                                                                                                                                            true -> "cache-alias CLI (default-key): accepted default key file as --out-elf";
                                                                                                                                                                                                                                                                                            false -> case (string_find(Comb, "cache key file", 0) < 0) of
                                                                                                                                                                                                                                                                                                true -> ("cache-alias CLI (default-key): expected 'cache key file', got: " ++ xal_tail_str(Comb, 200));
                                                                                                                                                                                                                                                                                                false -> case (not (read_file(Kfile) =:= "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")) of
                                                                                                                                                                                                                                                                                                    true -> "cache-alias CLI: key file content was modified";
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
                                                                                                    end
                                                                                            end
                                                                                    end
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

%% Orchestrate all cache identity, directory reaping, refused-dir, and output-aliasing self-tests in a temp directory.
% !caps: (!io !fs !exec !actors !try)
xal_st_cache_checks() ->
    E1 = xal_st_cache_checks_1(),
    case al_truthy(E1) of
        true -> E1;
        false ->
            {values, Td, TdErr} = xal_mktemp_dir("xa_xao_cachetest"),
            case al_truthy(TdErr) of
                true -> TdErr;
                false ->
                    E2a = xal_st_cache_dir_checks(Td),
                    E2b = case al_truthy(E2a) of
                        true -> E2a;
                        false -> xal_st_refused_dir_check(Td)
                    end,
                    E2 = case al_truthy(E2b) of
                        true -> E2b;
                        false -> xal_st_cache_alias_checks(Td)
                    end,
                    xal_rm_temp_dir(Td),
                    E2
            end
    end.

%% Self-test verifying AArch64 XAO1/XAO7 round-trips, arch flag bit 4, and rejection of malformed/duplicate ARCH and OOB defs.
xal_st_a64_xao6_and_parse() ->
    RtTxt = bytes_concat(
        [
            "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
            "TEXT_LEN 24\n",
            "TEXT_HEX 000000940000001401000090210000910000000000000000\n",
            "TEXT_DEF _start 0\n",
            "TEXT_REL_A64_CALL26 0 xa_init_program\n",
            "TEXT_REL_A64_JUMP26 4 obj2_fn\n",
            "TEXT_REL_A64_ADR21 8 rt_cval\n",
            "TEXT_REL_A64_ABS64 16 obj2_cval\n",
            "GDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 8\nCDATA_HEX 7b00000000000000\n",
            "CDATA_DEF rt_cval 0\nEND\n"
        ]
    ),
    {values, O1, E1} = xal_parse_xao1(RtTxt),
    case al_truthy(E1) of
        true -> ("a64 XAO1 parse failed: " ++ E1);
        false ->
            Enc = xal_encode_xao2(O1),
            {values, O2, E2} = xal_decode_xao2(Enc),
            case al_truthy(E2) of
                true -> ("a64 XAO7 decode failed: " ++ E2);
                false -> case ((xal_read_u32_at(Enc, 4) band 16) =:= 0) of
                    true -> "a64 XAO7 flags bit 4 (16) not set";
                    false -> case (not ((al_len(O2) =:= 25) andalso al_truthy(al_at(O2, 22)))) of
                        true -> "a64 XAO7 decode did not set slot 22 = t";
                        false -> Ser = xal_serialize_xao1(O2),
                        case (string_find(Ser, "ARCH aarch64\n", 0) < 0) of
                            true -> "a64 XAO1 serializer missing ARCH aarch64";
                            false -> case ((string_find(Ser, "TEXT_REL_A64_CALL26 0 ", 0) < 0) orelse
                                (string_find(Ser, "TEXT_REL_A64_JUMP26 4 ", 0) < 0) orelse
                                (string_find(Ser, "TEXT_REL_A64_ADR21 8 ", 0) < 0) orelse
                                (string_find(Ser, "TEXT_REL_A64_ABS64 16 ", 0) < 0)) of
                                true -> "a64 XAO1 serializer missing TEXT_REL_A64_* lines";
                                false -> {values, _B1, Eb1} = xal_parse_xao1("XAO1 o_bad_\nARCH sparc64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n"),
                                {values, _B2, Eb2} = xal_parse_xao1("XAO1 o_bad_\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nTEXT_REL_A64_CALL26 2 foo\nEND\n"),
                                {values, _B3, Eb3} = xal_parse_xao1("XAO1 o_bad_\nARCH aarch64\nTEXT_LEN 3\nTEXT_HEX 010203\nEND\n"),
                                {values, _B4, Eb4} = xal_parse_xao1("XAO1 o_dup_\nARCH aarch64\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n"),
                                {values, _B5, Eb5} = xal_parse_xao1("XAO1 o_dup2_\nARCH aarch64\nARCH x86_64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n"),
                                {values, _B6, Eb6} = xal_parse_xao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3909090\nTEXT_DEF o_bad_fn 10000\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
                                {values, _B7, Eb7} = xal_parse_xao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nGDATA_DEF o_bad_g 4096\nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
                                {values, _B8, Eb8} = xal_parse_xao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nGDATA_DEF o_bad_g 0\nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
                                case (Eb1 =:= nil orelse Eb1 =:= []) of
                                    true -> "unknown ARCH was not rejected";
                                    false -> case (Eb2 =:= nil orelse Eb2 =:= []) of
                                        true -> "unaligned TEXT_REL_A64_CALL26 was not rejected";
                                        false -> case (Eb3 =:= nil orelse Eb3 =:= []) of
                                            true -> "non-4B-aligned AArch64 .text was not rejected";
                                            false -> case ((Eb4 =:= nil orelse Eb4 =:= []) orelse
                                                (string_find(Eb4, "Duplicate ARCH directive in XAO1", 0) < 0)) of
                                                true -> "duplicate ARCH directive was not rejected";
                                                false -> case ((Eb5 =:= nil orelse Eb5 =:= []) orelse
                                                    (string_find(Eb5, "Duplicate ARCH directive in XAO1", 0) < 0)) of
                                                    true -> "conflicting ARCH directive was not rejected";
                                                    false -> case (Eb6 =:= nil orelse Eb6 =:= []) of
                                                        true -> "out-of-bounds private TEXT_DEF was not rejected";
                                                        false -> case (Eb7 =:= nil orelse Eb7 =:= []) of
                                                            true -> "out-of-bounds private GDATA_DEF was not rejected";
                                                            false -> case (Eb8 =:= nil orelse Eb8 =:= []) of
                                                                true -> "zero-length section GDATA_DEF was not rejected";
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
    end.

%% Self-test linking synthetic AArch64 objects and asserting EM_AARCH64 headers, 64 KiB alignment, and exact CALL26/JUMP26/ADR21/ABS64 encodings.
% !caps: (!fs !exec !actors !try)
xal_st_a64_link_and_relocs() ->
    RtTxt = bytes_concat(
        [
            "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
            "TEXT_LEN 24\n",
            "TEXT_HEX 000000940000001401000090210000910000000000000000\n",
            "TEXT_DEF _start 0\n",
            "TEXT_REL_A64_CALL26 0 xa_init_program\n",
            "TEXT_REL_A64_JUMP26 4 obj2_fn\n",
            "TEXT_REL_A64_ADR21 8 rt_cval\n",
            "TEXT_REL_A64_ABS64 16 obj2_cval\n",
            "GDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 8\nCDATA_HEX 7b00000000000000\n",
            "CDATA_DEF rt_cval 0\nEND\n"
        ]
    ),
    O2Txt = bytes_concat(
        [
            "XAO1 o_a64_\nARCH aarch64\nINIT init_a64\n",
            "TEXT_LEN 20\n",
            "TEXT_HEX c0035fd60200009042000091c0035fd61f2003d5\n",
            "TEXT_DEF init_a64 0\n",
            "TEXT_DEF obj2_fn 4\n",
            "TEXT_REL_A64_ADR21 4 o_a64_local_c\n",
            "GDATA_LEN 0\nGDATA_HEX \n",
            "CDATA_LEN 16\nCDATA_HEX 4d000000000000000000000000000000\n",
            "CDATA_DEF obj2_cval 0\n",
            "CDATA_DEF o_a64_local_c 8\n",
            "CDATA_REL64 8 obj2_fn\nEND\n"
        ]
    ),
    {values, P1, E1} = xal_parse_xao1(RtTxt),
    {values, P2, E2} = xal_parse_xao1(O2Txt),
    case (al_truthy(E1) orelse al_truthy(E2)) of
        true -> ("a64 link parse failed: " ++ case E1 of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> E2 end);
        false ->
            {values, Q1, D1} = xal_decode_xao2(xal_encode_xao2(P1)),
            {values, Q2, D2} = xal_decode_xao2(xal_encode_xao2(P2)),
            case (al_truthy(D1) orelse al_truthy(D2)) of
                true -> ("a64 link XAO7 failed: " ++ case D1 of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> D2 end);
                false ->
                    {values, Td, TdErr} = xal_mktemp_dir("xa_a64_linktest"),
                    case al_truthy(TdErr) of
                        true -> TdErr;
                        false ->
                            ElfPath = xal_path_join(Td, "a64_test.elf"),
                            {values, _Stats, Lerr} = xal_link_xao_objects([Q1, Q2], ElfPath, 65536, 2),
                            case al_truthy(Lerr) of
                                true ->
                                    xal_rm_temp_dir(Td),
                                    ("a64 link failed: " ++ Lerr);
                                false ->
                                    Elf = read_file(ElfPath),
                                    xal_rm_temp_dir(Td),
                                    Emach = ((xal_read_u32_at(Elf, 16) bsr 16) band 65535),
                                    P1Align = xal_read_u64_at(Elf, al_wrap((64 + 48))),
                                    P2Off = xal_read_u64_at(Elf, al_wrap((120 + 8))),
                                    P2Va = xal_read_u64_at(Elf, al_wrap((120 + 16))),
                                    P2Align = xal_read_u64_at(Elf, al_wrap((120 + 48))),
                                    WBl = xal_read_u32_at(Elf, 176),
                                    WB = xal_read_u32_at(Elf, 180),
                                    WAdrp = xal_read_u32_at(Elf, 184),
                                    WAdd = xal_read_u32_at(Elf, 188),
                                    VAbs64 = xal_read_u64_at(Elf, 192),
                                    WPad1 = xal_read_u32_at(Elf, 200),
                                    WLocAdrp = xal_read_u32_at(Elf, 212),
                                    WLocAdd = xal_read_u32_at(Elf, 216),
                                    WPad2 = xal_read_u32_at(Elf, 228),
                                    WInit0 = xal_read_u32_at(Elf, 240),
                                    WInit1 = xal_read_u32_at(Elf, 244),
                                    WInit2 = xal_read_u32_at(Elf, 248),
                                    WInit3 = xal_read_u32_at(Elf, 252),
                                    WInitBl = xal_read_u32_at(Elf, 256),
                                    WInit4 = xal_read_u32_at(Elf, 260),
                                    WInit5 = xal_read_u32_at(Elf, 264),
                                    WInit6 = xal_read_u32_at(Elf, 268),
                                    VCrel64 = xal_read_u64_at(Elf, 65552),
                                    case (not (Emach =:= 183)) of
                                        true -> ("a64 ELF64 e_machine expected 183, got " ++ al_str(Emach));
                                        false -> case (not ((P1Align =:= 65536) andalso
                                            (P2Align =:= 65536) andalso
                                            (P2Off =:= 65536) andalso
                                            (P2Va =:= 4259840))) of
                                            true -> "a64 ELF64 64KiB p_align/dataoff mismatch";
                                            false -> case (not ((WPad1 =:= 3573751839) andalso (WPad2 =:= 3573751839))) of
                                                true -> "a64 inter-object NOP padding mismatch";
                                                false -> case (not (WBl =:= 2483027984)) of
                                                    true -> ("a64 CALL26 mismatch: " ++ al_str(WBl));
                                                    false -> case (not (WB =:= 335544328)) of
                                                        true -> ("a64 JUMP26 mismatch: " ++ al_str(WB));
                                                        false -> case (not ((WAdrp =:= 2415919233) andalso (WAdd =:= 2432696353))) of
                                                            true -> "a64 external ADR21 mismatch";
                                                            false -> case (not (VAbs64 =:= 4259848)) of
                                                                true -> ("a64 ABS64 mismatch: " ++ al_str(VAbs64));
                                                                false -> case (not ((WLocAdrp =:= 2415919234) andalso (WLocAdd =:= 2432712770))) of
                                                                    true -> "a64 local ADR21 mismatch";
                                                                    false -> case (not ((WInit0 =:= 2847898621) andalso
                                                                        (WInit1 =:= 2432697341) andalso
                                                                        (WInit2 =:= 3506455551) andalso
                                                                        (WInit3 =:= 2835382271) andalso
                                                                        (WInitBl =:= 2550136820) andalso
                                                                        (WInit4 =:= 2432697279) andalso
                                                                        (WInit5 =:= 2831252477) andalso
                                                                        (WInit6 =:= 3596551104))) of
                                                                        true -> "a64 xa_init_program stub mismatch";
                                                                        false -> case (not (VCrel64 =:= 4194516)) of
                                                                            true -> "a64 CDATA_REL64 mismatch";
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
    end.

%% Self-test verifying mixed-arch link rejection, AArch64 x16 veneer deduplication/encoding, and x86-64/aarch64 cache isolation.
% !caps: (!fs !exec !actors !try)
xal_st_a64_veneer_and_guards() ->
    RtB = bytes_concat([bytes_u32(2483027968), bytes_u32(335544320), bytes_u32(2483027968), bytes_u32(3596551104)]),
    QRt = xal_build_obj_arch(
        "_runtime",
        nil,
        true,
        RtB,
        [["_start" | 0]],
        [[0 | "target_far"], [(al_wrap((1 bsl 29)) bor 4) | "target_far"], [8 | "target_near"]],
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil,
        true
    ),
    O2B = xal_repeat_chunk(bytes_u32(3596551104), 20, nil),
    QO2 = xal_build_obj_arch(
        "o_ven_",
        nil,
        nil,
        O2B,
        [["target_near" | 0], ["target_far" | 64]],
        nil,
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil,
        true
    ),
    QX64 = xal_build_obj(
        "_runtime",
        nil,
        true,
        xal_bytes_of([195]),
        [["_start" | 0]],
        nil,
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil
    ),
    {values, _Ms, Merr} = xal_link_xao_objects([QX64, QO2], "/dev/null", 0, 1),
    case (not (Merr =:= "Cannot link mixed x86-64 and aarch64 objects")) of
        true -> ("a64 mixed-arch guard mismatch: " ++ case Merr of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> "nil" end);
        false ->
            {values, Td, TdErr} = xal_mktemp_dir("xa_a64_veneer"),
            case al_truthy(TdErr) of
                true -> TdErr;
                false ->
                    ElfPath = xal_path_join(Td, "a64_ven.elf"),
                    {values, _St, Verr} = xal_link_xao_objects_with_thresh([QRt, QO2], ElfPath, 65536, 1, 64),
                    case al_truthy(Verr) of
                        true ->
                            xal_rm_temp_dir(Td),
                            ("a64 veneer link failed: " ++ Verr);
                        false ->
                            Elf = read_file(ElfPath),
                            xal_rm_temp_dir(Td),
                            Tva = 4194576,
                            WFarBl = xal_read_u32_at(Elf, 176),
                            WFarB = xal_read_u32_at(Elf, 180),
                            WNearBl = xal_read_u32_at(Elf, 184),
                            V0 = xal_read_u32_at(Elf, 192),
                            V1 = xal_read_u32_at(Elf, 196),
                            V2 = xal_read_u32_at(Elf, 200),
                            V3 = xal_read_u32_at(Elf, 204),
                            ExpV0 = (3531603984 bor al_wrap(((Tva band 65535) bsl 5))),
                            ExpV1 = (4070572048 bor al_wrap((((Tva bsr 16) band 65535) bsl 5))),
                            ExpV2 = (4072669200 bor al_wrap((((Tva bsr 32) band 65535) bsl 5))),
                            ExpV3 = 3592356352,
                            KX64 = xal_compiler_cache_key("x86_64-linux", "same"),
                            KAir = xal_compiler_cache_key("x86_64-linux-air", "same"),
                            KA64 = xal_compiler_cache_key("aarch64-linux", "same"),
                            FakeFs = [al_vec([0, "a.aln", 1, 0, xal_hash16("x")])],
                            {values, CliA64, CliErr1} = xal_parse_cli(
                                ["--target", "arm64-linux"],
                                al_vec(["", "", "", "", 4, 180224, nil, nil, "x86_64-linux", ""])
                            ),
                            {values, _CliBad, CliErr2} = xal_parse_cli(
                                ["--target", "riscv64-linux"],
                                al_vec(["", "", "", "", 4, 180224, nil, nil, "x86_64-linux", ""])
                            ),
                            {values, CliBe, CliErr3} = xal_parse_cli(
                                ["--backend", "air-m4b"],
                                al_vec(["", "", "", "", 4, 180224, nil, nil, "x86_64-linux", ""])
                            ),
                            {values, _CliBe2, CliErr4} = xal_parse_cli(
                                ["--backend", "bogus"],
                                al_vec(["", "", "", "", 4, 180224, nil, nil, "x86_64-linux", ""])
                            ),
                            {values, _CliBe3, CliErr5} = xal_parse_cli(
                                ["--backend", "air"],
                                al_vec(["", "", "", "", 4, 180224, nil, nil, "x86_64-linux", ""])
                            ),
                            case (not (WFarBl =:= 2483027972)) of
                                true -> ("a64 veneer bl mismatch: " ++ al_str(WFarBl));
                                false -> case (not (WFarB =:= 335544323)) of
                                    true -> ("a64 veneer b mismatch: " ++ al_str(WFarB));
                                    false -> case (not (WNearBl =:= 2483027974)) of
                                        true -> ("a64 near direct bl mismatch: " ++ al_str(WNearBl));
                                        false -> case (not ((V0 =:= ExpV0) andalso (V1 =:= ExpV1) andalso (V2 =:= ExpV2) andalso (V3 =:= ExpV3))) of
                                            true -> "a64 x16 veneer instruction words mismatch";
                                            false -> case (not (xal_read_u64_at(Elf, al_wrap((64 + 32))) =:= 316)) of
                                                true -> "a64 veneer island codeend / deduplication mismatch";
                                                false -> case ((KX64 =:= KA64) orelse (KX64 =:= KAir) orelse (KAir =:= KA64)) of
                                                    true -> "cache key collided between x86_64-linux, x86_64-linux-air, and aarch64-linux";
                                                    false -> case ((xal_plan_file_name_for("x86_64-linux") =:= xal_plan_file_name_for("aarch64-linux")) orelse
                                                        (xal_plan_file_name_for("x86_64-linux") =:= xal_plan_file_name_for("x86_64-linux-air")) orelse
                                                        (xal_plan_file_name_for("x86_64-linux-air") =:= xal_plan_file_name_for("aarch64-linux"))) of
                                                        true -> "plan file name collided across targets";
                                                        false -> case ((xal_sig_file_name_for("x86_64-linux") =:= xal_sig_file_name_for("aarch64-linux")) orelse
                                                            (xal_sig_file_name_for("x86_64-linux") =:= xal_sig_file_name_for("x86_64-linux-air")) orelse
                                                            (xal_sig_file_name_for("x86_64-linux-air") =:= xal_sig_file_name_for("aarch64-linux"))) of
                                                            true -> "sig file name collided across targets";
                                                            false -> case ((xal_manifest_key(KX64, FakeFs) =:= xal_manifest_key(KA64, FakeFs)) orelse
                                                                (xal_manifest_key(KX64, FakeFs) =:= xal_manifest_key(KAir, FakeFs))) of
                                                                true -> "manifest key collided across targets";
                                                                false -> case (al_truthy(CliErr1) orelse (not (al_at(CliA64, 8) =:= "aarch64-linux"))) of
                                                                    true -> "alien-link --target arm64-linux normalization failed";
                                                                    false -> case (CliErr2 =:= nil orelse CliErr2 =:= []) of
                                                                        true -> "alien-link invalid --target was not rejected";
                                                                        false -> case (al_truthy(CliErr3) orelse (not (al_at(CliBe, 9) =:= "air-m4b"))) of
                                                                            true -> "alien-link --backend air-m4b parsing failed";
                                                                            false -> case (CliErr4 =:= nil orelse CliErr4 =:= []) of
                                                                                true -> "alien-link invalid --backend was not rejected";
                                                                                false -> case (CliErr5 =:= nil orelse CliErr5 =:= []) of
                                                                                    true -> "alien-link --backend air was not rejected";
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

%% Self-test verifying forward AArch64 veneer island placement and rejection of invalid ADR21 templates or rd=31.
% !caps: (!fs !exec !actors !try)
xal_st_a64_fwd_veneer_and_guards() ->
    Thresh = 128,
    F0B = bytes_concat([bytes_u32(2483027968), bytes_u32(3596551104), bytes_u32(3573751839), bytes_u32(3573751839)]),
    QF0 = xal_build_obj_arch(
        "_runtime",
        nil,
        true,
        F0B,
        [["_start" | 0]],
        [[0 | "target_in_obj2"]],
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil,
        true
    ),
    F1B = xal_repeat_chunk(bytes_u32(3596551104), 40, nil),
    QF1 = xal_build_obj_arch("o_mid_", nil, nil, F1B, nil, nil, "", nil, "", nil, "", nil, nil, nil, true),
    F2B = xal_repeat_chunk(bytes_u32(3596551104), 4, nil),
    QF2 = xal_build_obj_arch(
        "o_end_",
        nil,
        nil,
        F2B,
        [["target_in_obj2" | 0]],
        nil,
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil,
        true
    ),
    {values, Td, TdErr} = xal_mktemp_dir("xa_a64_fwdven"),
    case al_truthy(TdErr) of
        true -> TdErr;
        false ->
            ElfPath = xal_path_join(Td, "a64_fwd.elf"),
            {values, _St, Ferr} = xal_link_xao_objects_with_thresh([QF0, QF1, QF2], ElfPath, 65536, 1, Thresh),
            case al_truthy(Ferr) of
                true ->
                    xal_rm_temp_dir(Td),
                    ("a64 forward veneer link failed: " ++ Ferr);
                false ->
                    Elf = read_file(ElfPath),
                    xal_rm_temp_dir(Td),
                    Pc = 4194480,
                    VeneerVa = 4194496,
                    Obj1Va = 4194512,
                    Tva = 4194672,
                    InitEndVa = 4194704,
                    WBl = xal_read_u32_at(Elf, 176),
                    V0 = xal_read_u32_at(Elf, 192),
                    V1 = xal_read_u32_at(Elf, 196),
                    V2 = xal_read_u32_at(Elf, 200),
                    V3 = xal_read_u32_at(Elf, 204),
                    ExpV0 = (3531603984 bor al_wrap(((Tva band 65535) bsl 5))),
                    ExpV1 = (4070572048 bor al_wrap((((Tva bsr 16) band 65535) bsl 5))),
                    ExpV2 = (4072669200 bor al_wrap((((Tva bsr 32) band 65535) bsl 5))),
                    ExpV3 = 3592356352,
                    BadNopTxt = bytes_concat(
                        [
                            "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
                            "TEXT_LEN 8\nTEXT_HEX 1f2003d51f2003d5\n",
                            "TEXT_DEF _start 0\nTEXT_REL_A64_ADR21 0 rt_c\n",
                            "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0100000000000000\n",
                            "CDATA_DEF rt_c 0\nEND\n"
                        ]
                    ),
                    BadXzrTxt = bytes_concat(
                        [
                            "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
                            "TEXT_LEN 8\nTEXT_HEX 1f000090ff030091\n",
                            "TEXT_DEF _start 0\nTEXT_REL_A64_ADR21 0 rt_c\n",
                            "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0100000000000000\n",
                            "CDATA_DEF rt_c 0\nEND\n"
                        ]
                    ),
                    RtagBad = al_try(fun() -> xal_a64_rel_tag(4) end),
                    {values, Onop, _E1} = xal_parse_xao1(BadNopTxt),
                    {values, Oxzr, _E2} = xal_parse_xao1(BadXzrTxt),
                    {values, _Sn, ErrNop} = xal_link_xao_objects([Onop], "/dev/null", 65536, 1),
                    {values, _Sx, ErrXzr} = xal_link_xao_objects([Oxzr], "/dev/null", 65536, 1),
                    case ((al_wrap((Tva - Pc)) < Thresh) orelse (al_wrap((InitEndVa - Pc)) =< Thresh)) of
                        true -> "a64 forward veneer test geometry invalid";
                        false -> case ((VeneerVa >= Obj1Va) orelse (al_wrap((VeneerVa - Pc)) >= Thresh)) of
                            true -> "a64 forward veneer placement invalid";
                            false -> case (not (WBl =:= 2483027972)) of
                                true -> ("a64 forward veneer bl mismatch: " ++ al_str(WBl));
                                false -> case (not ((V0 =:= ExpV0) andalso (V1 =:= ExpV1) andalso (V2 =:= ExpV2) andalso (V3 =:= ExpV3))) of
                                    true -> "a64 forward veneer x16 words mismatch";
                                    false -> case ((ErrNop =:= nil orelse ErrNop =:= []) orelse
                                        (string_find(ErrNop, "invalid AArch64 ADR21 template or rd=31", 0) < 0)) of
                                        true -> "a64 ADR21 NOP;NOP template was not rejected";
                                        false -> case ((ErrXzr =:= nil orelse ErrXzr =:= []) orelse
                                            (string_find(ErrXzr, "invalid AArch64 ADR21 template or rd=31", 0) < 0)) of
                                            true -> "a64 ADR21 rd=31 (XZR/SP) was not rejected";
                                            false -> case (not ((xal_norm_target("arm64-linux") =:= "aarch64-linux") andalso
                                                (xal_norm_target("x86-64-linux") =:= "x86_64-linux") andalso
                                                al_null(xal_norm_target("riscv64-linux")))) of
                                                true -> "xal-norm-target failed";
                                                false -> case (not (al_at(RtagBad, 0) =:= err)) of
                                                    true -> "xal-a64-rel-tag accepted invalid kind 4";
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

%% Self-test verifying xa_init_* -> rt_freeze_const_globals -> xa_top_* startup ordering on x86-64 and AArch64.
xal_st_init_freeze_top_order() ->
    XRt = xal_build_obj(
        "_runtime",
        nil,
        true,
        xal_bytes_of([195, 195]),
        [["_start" | 0], ["rt_freeze_const_globals" | 1]],
        nil,
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil
    ),
    XU1 = xal_build_obj(
        "u1",
        "xa_init_u1",
        nil,
        xal_bytes_of([195]),
        [["xa_init_u1" | 0]],
        nil,
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil
    ),
    XU2 = xal_build_obj(
        "u2",
        "xa_init_u2",
        nil,
        xal_bytes_of([195, 195]),
        [["xa_init_u2" | 0], ["xa_top_u2" | 1]],
        nil,
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil
    ),
    XU3 = xal_build_obj(
        "u3",
        "xa_init_u3",
        nil,
        xal_bytes_of([195, 195]),
        [["xa_init_u3" | 0], ["xa_top_u3" | 1]],
        nil,
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil
    ),
    ARet = bytes_u32(3596551104),
    ARet2 = bytes_concat([ARet, ARet]),
    ARt = xal_build_obj_arch(
        "_runtime",
        nil,
        true,
        ARet2,
        [["_start" | 0], ["rt_freeze_const_globals" | 4]],
        nil,
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil,
        true
    ),
    AU1 = xal_build_obj_arch(
        "u1",
        "xa_init_u1",
        nil,
        ARet,
        [["xa_init_u1" | 0]],
        nil,
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil,
        true
    ),
    AU2 = xal_build_obj_arch(
        "u2",
        "xa_init_u2",
        nil,
        ARet2,
        [["xa_init_u2" | 0], ["xa_top_u2" | 4]],
        nil,
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil,
        true
    ),
    AU3 = xal_build_obj_arch(
        "u3",
        "xa_init_u3",
        nil,
        ARet2,
        [["xa_init_u3" | 0], ["xa_top_u3" | 4]],
        nil,
        "",
        nil,
        "",
        nil,
        "",
        nil,
        nil,
        nil,
        true
    ),
    ExpFull = ["xa_init_u1", "xa_init_u2", "xa_init_u3", "rt_freeze_const_globals", "xa_top_u2", "xa_top_u3"],
    ExpNotop = ["xa_init_u1"],
    ExpNofreeze = ["xa_init_u2", "xa_top_u2"],
    Tx1 = xal_p1_layout_text(xal_idx_list([XRt, XU1, XU2, XU3], 0, nil), nil, 134217728),
    Tx2 = xal_p1_layout_text(xal_idx_list([XRt, XU1], 0, nil), nil, 134217728),
    Tx3 = xal_p1_layout_text(xal_idx_list([XU2], 0, nil), nil, 134217728),
    Ta1 = xal_p1_layout_text(xal_idx_list([ARt, AU1, AU2, AU3], 0, nil), true, 134217728),
    Ta2 = xal_p1_layout_text(xal_idx_list([ARt, AU1], 0, nil), true, 134217728),
    Ta3 = xal_p1_layout_text(xal_idx_list([AU2], 0, nil), true, 134217728),
    case (al_truthy(al_at(Tx1, 12)) orelse (not (al_at(Tx1, 1) =:= ExpFull))) of
        true -> "x64 init/freeze/top ordering mismatch";
        false -> case (al_truthy(al_at(Tx2, 12)) orelse (not (al_at(Tx2, 1) =:= ExpNotop))) of
            true -> "x64 no-top init list mismatch";
            false -> case (al_truthy(al_at(Tx3, 12)) orelse (not (al_at(Tx3, 1) =:= ExpNofreeze))) of
                true -> "x64 no-freeze init/top list mismatch";
                false -> case (al_truthy(al_at(Ta1, 12)) orelse (not (al_at(Ta1, 1) =:= ExpFull))) of
                    true -> "a64 init/freeze/top ordering mismatch";
                    false -> case (al_truthy(al_at(Ta2, 12)) orelse (not (al_at(Ta2, 1) =:= ExpNotop))) of
                        true -> "a64 no-top init list mismatch";
                        false -> case (al_truthy(al_at(Ta3, 12)) orelse (not (al_at(Ta3, 1) =:= ExpNofreeze))) of
                            true -> "a64 no-freeze init/top list mismatch";
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Verify a linked ELF64's xa_exports_table + BTBL + barrier layout at file offset exp-off for one architecture.
% -spec xal_st_check_btbl_elf(string(), integer(), integer(), integer(), integer(), string()) -> any().
xal_st_check_btbl_elf(Elf, ExpOff, Cva, RtVa, ObjBarVa, Tag) ->
    E0Cstr = xal_read_u64_at(Elf, ExpOff),
    E0Clo = xal_read_u64_at(Elf, al_wrap((ExpOff + 8))),
    E0Ar = xal_read_u64_at(Elf, al_wrap((ExpOff + 16))),
    T0Q0 = xal_read_u64_at(Elf, al_wrap((ExpOff + 24))),
    T0Q1 = xal_read_u64_at(Elf, al_wrap((ExpOff + 32))),
    T0Q2 = xal_read_u64_at(Elf, al_wrap((ExpOff + 40))),
    B0Q0 = xal_read_u64_at(Elf, al_wrap((ExpOff + 48))),
    B0Q1 = xal_read_u64_at(Elf, al_wrap((ExpOff + 56))),
    B0Q2 = xal_read_u64_at(Elf, al_wrap((ExpOff + 64))),
    B1Cstr = xal_read_u64_at(Elf, al_wrap((ExpOff + 72))),
    B1Clo = xal_read_u64_at(Elf, al_wrap((ExpOff + 80))),
    B2Cstr = xal_read_u64_at(Elf, al_wrap((ExpOff + 96))),
    B2Clo = xal_read_u64_at(Elf, al_wrap((ExpOff + 104))),
    B3Cstr = xal_read_u64_at(Elf, al_wrap((ExpOff + 120))),
    B3Clo = xal_read_u64_at(Elf, al_wrap((ExpOff + 128))),
    B4Q0 = xal_read_u64_at(Elf, al_wrap((ExpOff + 144))),
    B4Q1 = xal_read_u64_at(Elf, al_wrap((ExpOff + 152))),
    B4Q2 = xal_read_u64_at(Elf, al_wrap((ExpOff + 160))),
    EndQ0 = xal_read_u64_at(Elf, al_wrap((ExpOff + 168))),
    EndQ1 = xal_read_u64_at(Elf, al_wrap((ExpOff + 176))),
    EndQ2 = xal_read_u64_at(Elf, al_wrap((ExpOff + 184))),
    case (not ((E0Cstr =:= al_wrap((Cva + 72))) andalso (E0Clo =:= Cva) andalso (E0Ar =:= 1))) of
        true -> (Tag ++ ": public export entry mismatch");
        false -> case (not ((T0Q0 =:= 0) andalso (T0Q1 =:= 1112817986) andalso (T0Q2 =:= 0))) of
            true -> (Tag ++ ": BTBL sentinel terminator mismatch");
            false -> case (not ((B0Q0 =:= 1) andalso (B0Q1 =:= 0) andalso (B0Q2 =:= RtVa))) of
                true -> (Tag ++ ": runtime barrier entry mismatch");
                false -> case (not ((B1Cstr =:= al_wrap((Cva + 72))) andalso (B1Clo =:= Cva))) of
                    true -> (Tag ++ ": BTBL public entry mismatch");
                    false -> case (not ((B2Cstr =:= al_wrap((Cva + 80))) andalso (B2Clo =:= al_wrap((Cva + 24))))) of
                        true -> (Tag ++ ": BTBL private def- entry mismatch");
                        false -> case (not ((B3Cstr =:= al_wrap((Cva + 80))) andalso (B3Clo =:= al_wrap((Cva + 48))))) of
                            true -> (Tag ++ ": BTBL lifted-lambda entry mismatch");
                            false -> case (not ((B4Q0 =:= 1) andalso (B4Q1 =:= 0) andalso (B4Q2 =:= ObjBarVa))) of
                                true -> (Tag ++ ": object non-user barrier entry mismatch");
                                false -> case (not ((EndQ0 =:= 0) andalso (EndQ1 =:= 0) andalso (EndQ2 =:= 0))) of
                                    true -> (Tag ++ ": BTBL trailing zero terminator mismatch");
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Verify M1/M2 short-closure (< 16B) guards across XAO1 parse, lazy xclo:* link, binary XAO7 EXPORT, and valid slow BTBL.
% !caps: (!fs !exec !actors !try)
% -spec xal_st_btbl_short_clo_guards(list()) -> any().
xal_st_btbl_short_clo_guards(Rx1) ->
    {values, _S1, Es1} = xal_parse_xao1("XAO1 o_l_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:f 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF xclo:f 0\nCDATA_DEF o_l_xen_1 0\nEXPORT f xclo:f o_l_xen_1 0\nEND\n"),
    {values, _S2, Es2} = xal_parse_xao1("XAO1 o_l_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:f 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF xclo:f 0\nCDATA_DEF o_l_xen_1 0\nBTBL xclo:f o_l_xen_1\nEND\n"),
    {values, _S3, Es3} = xal_parse_xao1("XAO1 o_g_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:g 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6700000000000000\nCDATA_DEF glob_clo 0\nCDATA_DEF glob_str 0\nBTBL glob_clo glob_str\nEND\n"),
    {values, OaShort, EoaS} = xal_parse_xao1("XAO1 o_a_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nCDATA_DEF xclo:short_f 0\nEND\n"),
    {values, ObShort, EobS} = xal_parse_xao1("XAO1 o_b_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF o_b_xen_1 0\nBTBL xclo:short_f o_b_xen_1\nEND\n"),
    {values, OaOk, EoaOk} = xal_parse_xao1("XAO1 o_a_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 24\nCDATA_HEX 000000000000000000000000000000000000000000000000\nCDATA_DEF xclo:ext_f 0\nEND\n"),
    {values, ObOk, EobOk} = xal_parse_xao1("XAO1 o_b_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF o_b_xen_1 0\nBTBL xclo:ext_f o_b_xen_1\nEND\n"),
    case (Es1 =:= nil orelse Es1 =:= []) of
        true -> "short local EXPORT closure (< 16B) was not rejected at parse time";
        false -> case (Es2 =:= nil orelse Es2 =:= []) of
            true -> "short local BTBL xclo closure (< 16B) was not rejected at parse time";
            false -> case (Es3 =:= nil orelse Es3 =:= []) of
                true -> "short local BTBL global closure (< 16B) was not rejected at parse time";
                false -> case (al_truthy(EoaS) orelse al_truthy(EobS) orelse al_truthy(EoaOk) orelse al_truthy(EobOk)) of
                    true -> ("cross-object BTBL fixture parse failed: " ++ case EoaS of
    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
    _ ->
        case EobS of
            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
            _ ->
                case EoaOk of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> EobOk end
        end
end);
                    false -> XshortRes = al_try(fun() -> xal_link_xao_objects([Rx1, OaShort, ObShort], "/dev/null", 65536, 1) end),
                    BadExpBin = bytes_concat([bytes_u32(1), "f", bytes_u32(16), bytes_u32(0), bytes_u32(0)]),
                    OkBtBin = bytes_concat([bytes_u32(0), bytes_u32(0)]),
                    ObBinBase = al_put(al_put(al_put(xal_build_obj_full(
    "o_x_",
    nil,
    nil,
    xal_bytes_of([195]),
    nil,
    nil,
    "",
    nil,
    "",
    nil,
    xal_zeros(24),
    nil,
    nil,
    nil,
    nil,
    nil,
    nil
), 14, BadExpBin), 23, OkBtBin), 24, 1),
                    BinExpRes = al_try(fun() -> xal_link_xao_objects([Rx1, ObBinBase], "/dev/null", 65536, 1) end),
                    case (not (al_at(XshortRes, 0) =:= err)) of
                        true -> "cross-object 8B lazy xclo:* BTBL target was not rejected at link time";
                        false -> case (not (al_at(BinExpRes, 0) =:= err)) of
                            true -> "binary XAO7 8B local EXPORT closure alongside BTBL was not rejected at link time";
                            false -> {values, Td, TdErr} = xal_mktemp_dir("xa_btbl_slow"),
                            case al_truthy(TdErr) of
                                true -> TdErr;
                                false ->
                                    ElfP = xal_path_join(Td, "slow_bt.elf"),
                                    {values, _St, SlErr} = xal_link_xao_objects([Rx1, OaOk, ObOk], ElfP, 65536, 1),
                                    xal_rm_temp_dir(Td),
                                    case al_truthy(SlErr) of
                                        true -> ("valid cross-object lazy xclo:* BTBL slow link failed: " ++ SlErr);
                                        false -> nil
                                    end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Self-test verifying XAO7 BTBL + USER_TEXT_END round-trips, stale XAO6 rejection, and x86-64/AArch64 ELF64 BTBL layouts.
% !caps: (!fs !exec !actors !try)
xal_st_btbl_and_xao7() ->
    CdataHex = xal_hex_encode(bytes_concat([xal_zeros(72), "pub", xal_zeros(5), "prv", xal_zeros(5)])),
    RtX64Txt = "XAO1 _runtime\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUSER_TEXT_END 0\nEND\n",
    OX64Txt = bytes_concat(
        [
            "XAO1 o_bt_\nINIT init_bt\nTEXT_LEN 16\nTEXT_HEX c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3\n",
            "TEXT_DEF xfn:pub 0\nTEXT_DEF o_bt_xfn:prv 4\nTEXT_DEF o_bt_xlam_0 8\nTEXT_DEF init_bt 12\n",
            "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 88\nCDATA_HEX ",
            CdataHex,
            "\n",
            "CDATA_DEF xclo:pub 0\nCDATA_DEF o_bt_xclo:prv 24\nCDATA_DEF o_bt_xclo_lam_f2_0 48\n",
            "CDATA_DEF o_bt_xen_1 72\nCDATA_DEF o_bt_xen_2 80\n",
            "EXPORT pub xclo:pub o_bt_xen_1 1\n",
            "BTBL xclo:pub o_bt_xen_1\nBTBL o_bt_xclo:prv o_bt_xen_2\nBTBL o_bt_xclo_lam_f2_0 o_bt_xen_2\n",
            "USER_TEXT_END 12\nEND\n"
        ]
    ),
    RtA64Txt = "XAO1 _runtime\nARCH aarch64\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c0035fd6\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUSER_TEXT_END 0\nEND\n",
    OA64Txt = bytes_concat(
        [
            "XAO1 o_bt_\nARCH aarch64\nINIT init_bt\nTEXT_LEN 16\nTEXT_HEX c0035fd6c0035fd6c0035fd6c0035fd6\n",
            "TEXT_DEF xfn:pub 0\nTEXT_DEF o_bt_xfn:prv 4\nTEXT_DEF o_bt_xfn_lam_0 8\nTEXT_DEF init_bt 12\n",
            "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 88\nCDATA_HEX ",
            CdataHex,
            "\n",
            "CDATA_DEF xclo:pub 0\nCDATA_DEF o_bt_xclo:prv 24\nCDATA_DEF o_bt_xclo_lam_f2_0 48\n",
            "CDATA_DEF o_bt_xen_1 72\nCDATA_DEF o_bt_xen_2 80\n",
            "EXPORT pub xclo:pub o_bt_xen_1 1\n",
            "BTBL xclo:pub o_bt_xen_1\nBTBL o_bt_xclo:prv o_bt_xen_2\nBTBL o_bt_xclo_lam_f2_0 o_bt_xen_2\n",
            "USER_TEXT_END 12\nEND\n"
        ]
    ),
    StaleXao6 = bytes_concat(["XAO6", xal_zeros(88)]),
    DecStale = al_try(fun() -> xal_decode_xao2(StaleXao6) end),
    TruncBt = bytes_concat(["XAO7", xal_zeros(80), bytes_u32(4), bytes_u32(4294967295), bytes_u32(0)]),
    DecTruncBt = al_try(fun() -> xal_decode_xao2(TruncBt) end),
    case (not (al_at(DecStale, 0) =:= err)) of
        true -> "stale XAO6 magic was not rejected by XAO7 decoder";
        false -> case (not (al_at(DecTruncBt, 0) =:= err)) of
            true -> "truncated XAO7 btbl section was not rejected by decoder";
            false -> {values, _Bad1, Eb1} = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nUSER_TEXT_END 1\nUSER_TEXT_END 2\nEND\n"),
            {values, _Bad2, Eb2} = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nUSER_TEXT_END 8\nEND\n"),
            {values, _Bad3, Eb3} = xal_parse_xao1("XAO1 o_b_\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX c0035fd6\nUSER_TEXT_END 2\nEND\n"),
            {values, _Bad4, Eb4} = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 1\nTEXT_HEX c3\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nBTBL @cdata+999 @cdata+0\nEND\n"),
            {values, _Bad5, Eb5} = xal_parse_xao1("XAO1 o_b_\nTEXT_LEN 1\nTEXT_HEX c3\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nEXPORT f @cdata+4 @cdata+0 0\nEND\n"),
            case (Eb1 =:= nil orelse Eb1 =:= []) of
                true -> "duplicate USER_TEXT_END was not rejected";
                false -> case (Eb2 =:= nil orelse Eb2 =:= []) of
                    true -> "out-of-bounds USER_TEXT_END was not rejected";
                    false -> case (Eb3 =:= nil orelse Eb3 =:= []) of
                        true -> "unaligned AArch64 USER_TEXT_END was not rejected";
                        false -> case (Eb4 =:= nil orelse Eb4 =:= []) of
                            true -> "out-of-bounds BTBL @cdata offset was not rejected";
                            false -> case ((Eb5 =:= nil orelse Eb5 =:= []) orelse
                                (string_find(Eb5, "EXPORT @cdata offset out of range", 0) < 0)) of
                                true -> "out-of-bounds EXPORT @cdata offset was not rejected";
                                false -> {values, Rx1, Er1} = xal_parse_xao1(RtX64Txt),
                                {values, Ox1, Eo1} = xal_parse_xao1(OX64Txt),
                                {values, Ra1, Era1} = xal_parse_xao1(RtA64Txt),
                                {values, Oa1, Eoa1} = xal_parse_xao1(OA64Txt),
                                case (al_truthy(Er1) orelse al_truthy(Eo1) orelse al_truthy(Era1) orelse al_truthy(Eoa1)) of
                                    true ->
                                        ("btbl XAO1 parse failed: " ++ case Er1 of
    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
    _ ->
        case Eo1 of
            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
            _ ->
                case Era1 of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Eoa1 end
        end
end);
                                    false ->
                                        Gerr = xal_st_btbl_short_clo_guards(Rx1),
                                        case al_truthy(Gerr) of
                                            true -> Gerr;
                                            false ->
                                                Ex1 = xal_encode_xao2(Ox1),
                                                Ea1 = xal_encode_xao2(Oa1),
                                                {values, Dx1, Edx1} = xal_decode_xao2(Ex1),
                                                {values, Da1, Eda1} = xal_decode_xao2(Ea1),
                                                case (al_truthy(Edx1) orelse al_truthy(Eda1)) of
                                                    true -> ("btbl XAO7 decode failed: " ++ case Edx1 of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> Eda1 end);
                                                    false -> case ((not al_truthy(string_eq_at(Ex1, 0, "XAO7"))) orelse
                                                        (not al_truthy(string_eq_at(Ea1, 0, "XAO7")))) of
                                                        true -> "XAO7 magic missing from encoded object";
                                                        false -> case ((not (al_len(Dx1) =:= 25)) orelse
                                                            (not (al_at(Dx1, 24) =:= 12)) orelse
                                                            (al_len(al_at(Dx1, 23)) =:= 0)) of
                                                            true -> "x86-64 XAO7 BTBL/USER_TEXT_END decode mismatch";
                                                            false -> case ((not (al_len(Da1) =:= 25)) orelse
                                                                (not (al_at(Da1, 24) =:= 12)) orelse
                                                                (al_len(al_at(Da1, 23)) =:= 0)) of
                                                                true -> "a64 XAO7 BTBL/USER_TEXT_END decode mismatch";
                                                                false -> Sx1 = xal_serialize_xao1(Dx1),
                                                                Sa1 = xal_serialize_xao1(Da1),
                                                                case ((string_find(Sx1, "BTBL @cdata+24 @cdata+80\n", 0) < 0) orelse
                                                                    (string_find(Sx1, "USER_TEXT_END 12\n", 0) < 0) orelse
                                                                    (string_find(Sa1, "BTBL @cdata+48 @cdata+80\n", 0) < 0) orelse
                                                                    (string_find(Sa1, "USER_TEXT_END 12\n", 0) < 0)) of
                                                                    true -> "XAO1 serializer missing BTBL or USER_TEXT_END lines";
                                                                    false ->
                                                                        {values, Rx2, _Er2} = xal_parse_xao1(xal_serialize_xao1(Rx1)),
                                                                        {values, Ox2, Eo2} = xal_parse_xao1(Sx1),
                                                                        {values, Ra2, _Era2} = xal_parse_xao1(xal_serialize_xao1(Ra1)),
                                                                        {values, Oa2, Eoa2} = xal_parse_xao1(Sa1),
                                                                        case (al_truthy(Eo2) orelse al_truthy(Eoa2)) of
                                                                            true -> ("btbl XAO1 round-trip parse failed: " ++ case Eo2 of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> Eoa2 end);
                                                                            false ->
                                                                                {values, Td, TdErr} = xal_mktemp_dir("xa_btbl_test"),
                                                                                case al_truthy(TdErr) of
                                                                                    true -> TdErr;
                                                                                    false ->
                                                                                        ElfX64 = xal_path_join(Td, "bt_x64.elf"),
                                                                                        ElfA64 = xal_path_join(Td, "bt_a64.elf"),
                                                                                        {values, _S1, L1} = xal_link_xao_objects([Rx2, Ox2], ElfX64, 65536, 1),
                                                                                        {values, _S2, L2} = xal_link_xao_objects([Ra2, Oa2], ElfA64, 65536, 1),
                                                                                        case (al_truthy(L1) orelse al_truthy(L2)) of
                                                                                            true ->
                                                                                                xal_rm_temp_dir(Td),
                                                                                                ("btbl link failed: " ++ case L1 of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> L2 end);
                                                                                            false ->
                                                                                                Bx = read_file(ElfX64),
                                                                                                Ba = read_file(ElfA64),
                                                                                                xal_rm_temp_dir(Td),
                                                                                                Cx = xal_st_check_btbl_elf(Bx, 4184, 4198400, 4194480, 4194508, "x86-64 btbl"),
                                                                                                case al_truthy(Cx) of
                                                                                                    true -> Cx;
                                                                                                    false -> xal_st_check_btbl_elf(Ba, 65624, 4259840, 4194480, 4194508, "a64 btbl")
                                                                                                end
                                                                                        end
                                                                                end
                                                                        end
                                                                end
                                                            end
                                                        end
                                                    end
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

%% Run all AArch64, init-freeze-top, and XAO7/BTBL linker self-test suites in sequence.
% !caps: (!fs !exec !actors !try)
xal_st_a64_tests() ->
    E0 = xal_st_init_freeze_top_order(),
    E1 = case al_truthy(E0) of
        true -> E0;
        false -> xal_st_a64_xao6_and_parse()
    end,
    E2 = case al_truthy(E1) of
        true -> E1;
        false -> xal_st_a64_link_and_relocs()
    end,
    E3 = case al_truthy(E2) of
        true -> E2;
        false -> xal_st_a64_veneer_and_guards()
    end,
    E4 = case al_truthy(E3) of
        true -> E3;
        false -> xal_st_a64_fwd_veneer_and_guards()
    end,
    case al_truthy(E4) of
        true -> E4;
        false -> xal_st_btbl_and_xao7()
    end.

%% Run reader parity, XAO1 escaping, cache/alias security, AArch64, and end-to-end ELF64 linker self-tests.
% !caps: (!io !fs !exec !actors !try)
xal_run_self_test_all() ->
    Rerr = begin
        E0 = xal_st_reader_parity(),
        E1 = case (E0 =:= nil orelse E0 =:= []) of
            true -> xal_st_name_escape();
            false -> E0
        end,
        E2 = case (E1 =:= nil orelse E1 =:= []) of
            true -> xal_st_cache_checks();
            false -> E1
        end,
        case (E2 =:= nil orelse E2 =:= []) of
            true -> xal_st_a64_tests();
            false -> E2
        end
    end,
    case al_null(xal_rc_corpus_path()) of
        true -> print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
        false -> nil
    end,
    print(
        (case (Rerr =:= nil orelse Rerr =:= []) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ "linker reader parity (|...| strings comments vs compiler reader) + XAO1 name escaping + cache identity/reaping + AArch64 XAO7/BTBL/relocs/veneers" ++ case (Rerr =:= nil orelse Rerr =:= []) of
            true -> "";
            false -> (": " ++ Rerr)
        end)
    ),
    case al_truthy(Rerr) of
        true -> {values, nil, Rerr};
        false -> xal_run_self_test()
    end.

%% Return the single-line CLI usage string for alien-link.
% -spec xal_usage_line() -> string().
xal_usage_line() ->
    "Usage: alien-link --manifest <file> --out-elf <path> --compiler <path> [--cache-dir <dir>] [--target x86_64-linux|x86_64-linux-air|aarch64-linux] [--backend elf|air-m4b] [--workers 0..64] [--bss-size N] [--json] | --self-test | --help".

%% Check whether the leading CLI argument requests help (--help or -h).
% -spec xal_help_arg_p(xal_strlist()) -> boolean().
xal_help_arg_p(CliArgs) ->
    Arg0 = al_list_head_or(CliArgs, ""),
    ((Arg0 =:= "--help") orelse (Arg0 =:= "-h")).

%% Exported standalone alien-link entrypoint: parse CLI args, run --self-test or incremental manifest build, and print stats.
% !caps: (!io !fs !exec !actors !try)
% -spec xa_cli_main() -> integer().
xa_cli_main() ->
    Argv = sys_argv(),
    CliArgs = case (Argv =:= nil orelse Argv =:= []) of
        true -> nil;
        false -> al_cdr(Argv)
    end,
    case al_truthy(xal_help_arg_p(CliArgs)) of
        true ->
            print(xal_usage_line()),
            0;
        false ->
            {values, Opts, Perr} = xal_parse_cli(CliArgs, al_vec(["", "", "", "", 4, 180224, nil, nil, "x86_64-linux", ""])),
            case al_truthy(Perr) of
                true -> print(("ERROR: " ++ Perr)),
                1;
                false -> case (Opts =:= help) of
                    true -> print(xal_usage_line()),
                    0;
                    false -> case al_truthy(al_at(Opts, 7)) of
                        true -> {values, Stats, Serr} = xal_run_self_test_all(),
                        case al_truthy(Serr) of
                            true ->
                                print(("FAIL: " ++ Serr)),
                                1;
                            false ->
                                print(
                                    bytes_concat(
                                        [
                                            "[PASS] xa_xao_linker self-test: linked ELF64 (",
                                            al_str(al_at(Stats, 1)),
                                            " B, code=",
                                            al_str(al_at(Stats, 2)),
                                            " B, data=",
                                            al_str(al_at(Stats, 3)),
                                            " B, rel32=",
                                            al_str(al_at(Stats, 7)),
                                            ", rel64=",
                                            al_str(al_at(Stats, 8)),
                                            ", exports=",
                                            al_str(al_at(Stats, 6)),
                                            ") executed with exit code 42!"
                                        ]
                                    )
                                ),
                                0
                        end;
                        false -> Man = al_at(Opts, 0),
                        OutElf = al_at(Opts, 1),
                        Comp = al_at(Opts, 2),
                        Cdir0 = al_at(Opts, 3),
                        Workers = al_at(Opts, 4),
                        BssSz = al_at(Opts, 5),
                        AsJson = al_at(Opts, 6),
                        RawTarget = al_at(Opts, 8),
                        Be = case (al_len(Opts) > 9) of
                            true -> al_at(Opts, 9);
                            false -> ""
                        end,
                        BeConflict = (((Be =:= "elf") andalso
                                ((RawTarget =:= "aarch64-linux") orelse (RawTarget =:= "x86_64-linux-air"))) orelse
                            ((Be =:= "air-m4b") andalso (RawTarget =:= "aarch64-linux"))),
                        Target = case ((RawTarget =:= "x86_64-linux") andalso (Be =:= "air-m4b")) of
                            true -> "x86_64-linux-air";
                            false -> RawTarget
                        end,
                        case al_truthy(BeConflict) of
                            true -> print(("ERROR: --backend " ++ Be ++ " is incompatible with --target " ++ RawTarget)),
                            1;
                            false -> case ((Man =:= "") orelse (OutElf =:= "") orelse (Comp =:= "")) of
                                true -> print("ERROR: --manifest, --out-elf, and --compiler are required unless --self-test is set"),
                                1;
                                false -> Cdir = case (Cdir0 =:= "") of
                                    true -> xal_path_join(xal_path_dirname(OutElf), ".xao_cache");
                                    false -> Cdir0
                                end,
                                {values, St, Berr} = xal_build_manifest_target(Man, OutElf, Comp, Cdir, [Workers | BssSz], Target),
                                case al_truthy(Berr) of
                                    true ->
                                        print(("ERROR: " ++ Berr)),
                                        1;
                                    false ->
                                        case al_truthy(AsJson) of
                                            true -> xal_print_build_json(St);
                                            false -> xal_print_build_text(St)
                                        end,
                                        0
                                end
                            end
                        end
                    end
                end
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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    case K >= 0 andalso K < Len of
        true -> lists:nth(K + 1, L);
        false -> D
    end;
al_vec_get_or(_, _, _) -> erlang:error(badarg).

al_list_head_or(nil, D) -> D;
al_list_head_or([], D) -> D;
al_list_head_or([H | _], _) -> H;
al_list_head_or(_, _) -> erlang:error(badarg).

al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);
al_try_parse_lisp(_) -> erlang:error(badarg).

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

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


% [Alien pure view (erlang) | 292 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_sys_cxr_routine/3, xa_sys_tag_test/2, xa_sys_rev_copy_routine/3, xa_sys_ported_routines/0, xa_sys_registered_p/2, xa_sys_last_form/1, xa_sys_next_in_group/2, xa_sys_fall_ok/3, xa_sys_emit_registry/3, xa_sys_emit_group_live/2, xa_sys_emit_group/2, xa_sys_fn_onto/4, xa_rt_emit_pairs_sys_onto/1, xa_rt_emit_pairs_preds_onto/1, xa_rt_emit_eqb_depth_inc_onto/1, xa_rt_emit_eqb_ret_val_onto/3, xa_rt_emit_list_ops_onto/1, xa_rt_emit_eqb_strfuel_onto/2, xa_rt_emit_eqb_identity_onto/6, xa_rt_emit_eqb_self_onto/1, xa_rt_emit_hn_fuel_onto/2, xa_rt_emit_hn_sbmem_chk_onto/4, xa_rt_emit_has_nan_helpers_onto/1, xa_rt_emit_has_nan_onto/1, xa_rt_emit_append_equal_onto/1, xa_rt_emit_eqb_cross_152_elem_onto/1, xa_rt_emit_eqb_cross_120_elem_onto/1, xa_rt_emit_eqb_cross_struct_onto/3, xa_rt_emit_eqb_extra_onto/1, xa_rt_emit_eqb_pvec_disp_onto/1, xa_rt_emit_eqb_rawpvec_onto/3, xa_rt_emit_eqb_pvec_onto/1, xa_rt_emit_eqb_i64s_onto/1, xa_rt_emit_closures_apply_onto/1, xa_rt_emit_al_cnt_chk_onto/1, xa_rt_emit_al_nil_chk_onto/1, xa_rt_emit_ap_pfx_chk_onto/1, xa_rt_emit_ap_cnt_step_onto/1, xa_rt_emit_ap_nil_chk_onto/1, xa_rt_emit_apply_stk_chk_onto/2, xa_rt_emit_call_aligned_onto/2, xa_rt_emit_al_call_aligned_onto/1, xa_rt_emit_funcall_apply_unwind_onto/1, xa_rt_emit_cclo_xcap_onto/1, xa_rt_emit_apply_cap_onto/1, xa_rt_emit_unwind_chk_onto/1, xa_rt_emit_vec_cap_onto/1, xa_rt_emit_vset120_rem_onto/1, xa_rt_emit_fnv_init_r11_onto/1, xa_rt_emit_vh_imm_seed_onto/1, xa_rt_emit_bwf_nul_onto/1, xa_rt_emit_bwf_mode_onto/1, xa_rt_emit_fxsubv1_chk_onto/1, xa_rt_emit_fxsubv2_chk_onto/1, xa_rt_emit_i64vm_cap_onto/1, xa_rt_emit_vec_ops_onto/1, xa_rt_emit_f64s_vec_interop_onto/1, xa_rt_emit_i64s_vec_interop_onto/1, xa_rt_emit_i64s_val_unbox_onto/1, xa_rt_emit_i64s_vset_onto/1, xa_rt_emit_raws_vset_box_onto/4, xa_rt_emit_i64s_vset_box_onto/1, xa_rt_emit_vh_charge_onto/2, xa_rt_emit_map_hash_onto/1, xa_rt_emit_vh_raw_elems_onto/1, xa_rt_emit_vh_raws_struct_onto/3, xa_rt_emit_val_hash_extra_onto/1, xa_rt_emit_vh_pvec_disp_onto/1, xa_rt_emit_vh_pvec_kind_onto/6, xa_rt_emit_vh_pvec_onto/1, xa_rt_emit_vh_i64s_onto/1, xa_rt_emit_map_helpers_onto/1, xa_rt_emit_map_eq_body_onto/1, xa_rt_emit_hns_ret_onto/1, xa_rt_emit_hash_rsi_r9_onto/2, xa_rt_emit_eq_skip_rsi_onto/2, xa_rt_emit_hamt_step_onto/3, xa_rt_emit_coll_hdr_onto/3, xa_rt_emit_map_hit_onto/3, xa_rt_emit_map_miss_onto/3, xa_rt_emit_map_lookup_onto/4, xa_rt_emit_map_sym_lookup_onto/4, xa_rt_emit_map_find_onto/1, xa_rt_emit_map_put_onto/1, xa_rt_emit_fbip_rdx_added_onto/2, xa_rt_emit_fbip_slot_upd_onto/3, xa_rt_emit_fbip_own_chk_onto/4, xa_rt_emit_fbip_hnode_coll_onto/1, xa_rt_emit_fbip_hnode_put_onto/1, xa_rt_emit_fbip_map_onto/1, xa_rt_emit_map_del_onto/1, xa_rt_emit_mk_tail_sort_onto/1, xa_rt_emit_map_extra_onto/1, xa_rt_emit_map_ops_onto/1, xa_rt_emit_val_to_num_onto/1, xa_rt_emit_bytes_ops_onto/1, xa_rt_emit_bytes_patch_io_onto/1, xa_rt_emit_bytes_read_onto/1, xa_rt_emit_bytes_at_onto/1, xa_rt_emit_bytes_i64_at_onto/1, xa_rt_emit_bytes_scan_entry_onto/3, xa_rt_emit_lut_probe_ptr_onto/4, xa_rt_emit_lut_unroll4_onto/6, xa_rt_emit_bytes_scan_sb_onto/4, xa_rt_emit_sse_skip_ws_onto/1, xa_rt_emit_sse_scan_atom_onto/1, xa_rt_emit_sse_find_byte_onto/1, xa_rt_emit_sse_scan_ops_onto/1, xa_rt_emit_slice_core_onto/1, xa_rt_emit_slice_conv_eq_onto/1, xa_rt_emit_o2_range_prims_onto/1, xa_rt_emit_slice_ops_onto/1, xa_rt_range_strict_hdr_onto/3, xa_rt_emit_o2_range_strict_onto/1, xa_rt_emit_fvfl_chk_nil_onto/1, xa_rt_emit_fl_sb_route_onto/2, xa_rt_emit_fvfl_cnt_onto/3, xa_rt_emit_fvfl_big_onto/1, xa_rt_emit_f64vec_ops_onto/1, xa_rt_emit_f64vecp_onto/1, xa_rt_emit_eqb_f64v_onto/1, xa_rt_emit_vh_f64v_onto/1, xa_rt_emit_frame_teardown_onto/1, xa_rt_emit_par_chunk_bounds_onto/4, xa_rt_emit_par_call4_onto/4, xa_rt_emit_par_run4_det_onto/4, xa_rt_emit_par_fp_combine4_onto/2, xa_rt_emit_par_int_combine4_onto/2, xa_rt_emit_par_red_setup_onto/5, xa_rt_emit_ymm_zero4_onto/1, xa_rt_emit_ymm_red4_onto/2, xa_rt_emit_ymm_fold16_onto/3, xa_rt_emit_fvdot_avx_step/3, xa_rt_emit_f64vec_dot_avx_onto/2, xa_rt_emit_f64vec_dot_core_onto/3, xa_rt_emit_simd_fuel_onto/4, xa_rt_emit_f64vec_dot_onto/1, xa_rt_emit_f64vec_dot_sse_onto/3, xa_rt_emit_f64vec_dot_tail_onto/3, xa_rt_emit_i64vec_ops_onto/1, xa_rt_emit_i64fl_cnt_onto/4, xa_rt_emit_i64vec_ops2_onto/1, xa_rt_emit_i64vec_ops3_onto/1, xa_rt_emit_i64sum_big_onto/1, xa_rt_emit_i64sum_par_step_onto/2, xa_rt_emit_i64sum_par_add_onto/2, xa_rt_emit_i64sum_par_onto/1, xa_rt_emit_i64sum_parkern_onto/1, xa_rt_emit_f64vec_extra_onto/1, xa_rt_emit_f64vec_binop_onto/6, xa_rt_emit_fvbin_avx_step/5, xa_rt_emit_f64vec_binop_avx_onto/3, xa_rt_emit_f64vec_binop_core_onto/6, xa_rt_emit_f64vec_binop_body_onto/5, xa_rt_emit_f64vec_binop_parkern_onto/5, xa_rt_emit_f64vec_binop_loop_onto/5, xa_rt_emit_f64vec_scale_onto/1, xa_rt_emit_fvsc_avx_step/3, xa_rt_emit_f64vec_scale_avx_onto/4, xa_rt_emit_f64vec_scale_core_onto/5, xa_rt_emit_f64vec_scale_body_onto/1, xa_rt_emit_f64vec_scale_parkern_onto/1, xa_rt_emit_f64vec_scale_loop_onto/3, xa_rt_emit_fvsum_avx_step/3, xa_rt_emit_f64vec_sum_avx_onto/2, xa_rt_emit_f64vec_sum_core_onto/3, xa_rt_emit_f64vec_sum_onto/1, xa_rt_emit_f64vec_sum_sse_onto/3, xa_rt_emit_f64vec_sum_tail_onto/3, xa_rt_emit_f64vec_axpy_chk_onto/2, xa_rt_emit_f64vec_axpy_onto/1, xa_rt_emit_f64vec_axpy_body_onto/1, xa_rt_emit_f64vec_axpy_parkern_onto/1, xa_rt_emit_fvaxpy_avx_step/4, xa_rt_emit_fvaxpy_ld4_onto/6, xa_rt_emit_fvaxpy_adv_onto/2, xa_rt_emit_f64vec_axpy_avx_onto/4, xa_rt_emit_f64vec_axpy_core_onto/5, xa_rt_emit_f64vec_axpy_done_onto/3, xa_rt_emit_f64vec_axpy_loop_onto/3, xa_rt_emit_idx_bounds_r6_r1_onto/2, xa_rt_emit_fvset_unbox_onto/3, xa_rt_emit_f64vec_set_onto/1, xa_rt_emit_f64vec_set_alloc_onto/1, xa_rt_emit_nursery_chk_onto/4, xa_rt_emit_fbip_vecs_onto/1, xa_rt_emit_fbip_vec_set_onto/1, xa_rt_emit_fbip_f64s_onto/1, xa_rt_emit_fbip_axpy_onto/1, xa_rt_emit_builtin_clos_part4_onto/1, xa_rt_emit_builtin_clos_onto/1, xa_rt_emit_builtin_clos_part2_onto/1, xa_rt_emit_builtin_clos_part3_onto/1, xa_rt_jit_syms_core/0, xa_rt_jit_concat_rev/2, xa_rt_jit_all_syms/0, xa_rt_emit_jit_symstrs/3, xa_rt_emit_jit_syments/3, xa_rt_emit_jit_symtab_onto/1, xa_rt_emit_pvec_chk5_onto/4, xa_rt_emit_pvec_pred_len_onto/4, xa_rt_emit_pvec_make_fill_onto/3, xa_rt_emit_pvec_make_onto/7, xa_rt_emit_pvec_from_list_onto/7, xa_rt_emit_pvec_ref_onto/5, xa_rt_emit_pvec_set_onto/7, xa_rt_emit_pvec_add32_step_onto/7, xa_rt_emit_pvec_add32_core_onto/7, xa_rt_emit_pvec_add32_onto/8, xa_rt_emit_pvec_add32_parkern_onto/6, xa_rt_emit_f32sc_avx_step_onto/3, xa_rt_emit_f32vec_scale_core_onto/5, xa_rt_emit_f32vec_scale_onto/1, xa_rt_emit_f32vec_scale_parkern_onto/1, xa_rt_emit_ymm0_f64_hsum_onto/3, xa_rt_emit_f32dot_avx_step_onto/3, xa_rt_emit_f32vec_dot_core_onto/3, xa_rt_emit_f32vec_dot_onto/1, xa_rt_emit_f32sum_avx_step_onto/3, xa_rt_emit_f32vec_sum_core_onto/3, xa_rt_emit_f32vec_sum_onto/1, xa_rt_emit_i32vec_dot_core_onto/3, xa_rt_emit_i32vec_dot_par_onto/1, xa_rt_emit_i32vec_dot_onto/1, xa_rt_emit_i32vec_sum_core_onto/3, xa_rt_emit_i32vec_sum_onto/1, xa_rt_emit_u8vec_find_onto/1, xa_rt_emit_u8vec_sum_core_onto/3, xa_rt_emit_u8vec_sum_onto/1, xa_rt_emit_pvec_all_onto/1, xa_rt_emit_poly_pvec_r0_onto/4, xa_rt_emit_poly_len_onto/1, xa_rt_emit_poly_at_put_onto/1, xa_rt_emit_poly_conv_onto/1, xa_rt_emit_poly_ops_onto/1, xa_rt_emit_prims_all_onto/1, xa_rt_emit_all_code_onto/1, xa_rt_lut_has_p/2, xa_rt_lut_quad_loop/4, xa_rt_emit_lut256_loop/3, xa_rt_emit_lut256_onto/3, xa_rt_emit_sse_bcast16_onto/3, xa_rt_emit_prims_data_onto/1, xa_rt_emit_all_data_onto/1, xa_rt_emit_rtfix_fmt_onto/1, xa_rt_emit_rtfix_arity_onto/1, xa_rt_emit_apb_chk_list_onto/2, xa_rt_emit_apb_f64_seed_onto/5, xa_rt_emit_rtfix_apply_a_onto/1, xa_rt_emit_rtfix_apply_b_onto/1, xa_rt_emit_i64raw_ovf_onto/1, xa_rt_emit_rtfix_i64_stubs/2, xa_rt_emit_rtfix_stub_onto/4, xa_rt_emit_rtfix_stubs_onto/1, xa_rt_emit_rtfix_onto/1, xa_rt_emit_rtfix_data_onto/1, xa_rt_emit_rtfix_data_a_onto/1, xa_rt_ef_buf/2, xa_rt_ef_st/3, xa_rt_ef_ld/3, xa_sys_lowered_pairs/0, xa_sys_lowered_preds/0, xa_sys_lowered_length/0, xa_sys_lowered_member/0, xa_sys_lowered_sha_core/0, xa_sys_lowered_sha_builtins/0, xa_sys_lowered_list_bulk/0, xa_sys_lowered_reverse/0, xa_sys_lowered_fbip_reverse/0, xa_sys_lowered_nth_elt/0, xa_sys_lowered_vec_head/0, xa_sys_lowered_vec_ref/0, xa_sys_lowered_vec_lenp/0, xa_sys_lowered_nsec_env/0, xa_sys_lowered_nsec_cookie/0, xa_sys_lowered_nsec_mac/0, xa_sys_lowered_nsec_server_hs/0, xa_sys_lowered_nsec_client_hs/0, xa_sys_lowered_hs_slots/0, xa_sys_lowered_hs_rel/0, xa_sys_lowered_os_cold/0, xa_sys_lowered_ux_write_bounded/0, xa_sys_lowered_ux_write_close/0, xa_sys_lowered_f64_el/0, xa_sys_lowered_f64_ryu/0, xa_sys_lowered_steps/1, al_toplevel/0]).

%% Alien-S ports of runtime routines (were hand-written xa-asm; byte-identical, see xa-sys-selftest).
%% The routines are DATA in one registry: (name params body group). Emission goes through xa-sys-emit-group, and the
%% public xa-sys-fn-onto refuses unregistered names, so xa-sys-selftest machine-checks EVERY routine's
%% (extern ... nogc|fatal) claims. Local labels are NAME.<suffix>; the old hand routines kept global-looking
%% internal labels (rt_len_loop ...), which no other code referenced, so those internal names changed (the emitted
%% bytes did not): the oracle comparison is rename-aware (xa-sys-eq-mod-labels).
%% Builds an Alien-S registry entry for a two-step pair accessor (caar/cadr/cdar/cddr) via call + tail-call.
xa_sys_cxr_routine(Lbl, F1, F2) ->
    [Lbl, [[p, rdi]], [[result, rax], [call, F1], [set, rdi, rax], ['tail-call', F2]], "pairs"].

%% Builds an Alien-S predicate routine testing whether the low 3-bit value tag matches a given tag constant.
xa_sys_tag_test(Nm, Imm) ->
    [Nm, nil, [[result, rax], [set, rax, rdi], ['and', rax, 7], [cmp, rax, Imm], ['jump-if', eq, "rt_ret_t"], [jump, "rt_ret_nil"]], "preds"].

%% the list-copy slow path shared (as text) by reverse and fbip-reverse: cons the elements of rdi onto an accumulator
%% INIT is the accumulator setup: ((set rax 7)) for rt_rev_slow; rt_frev_copy is entered with rax = nil already
xa_sys_rev_copy_routine(Nm, Group, Init) ->
    [Nm, nil, ([[result, rax]] ++ [['may-gc']] ++ [[extern, "rt_sandbox_tick", nogc]] ++ [[prologue, 5, 0]] ++ [[store64, rbp, -40, rdi]] ++ Init ++ [[store64, rbp, -48, rax]] ++ [[loop, [call, "rt_sandbox_tick"], [set, r8, [load64, rbp, -40]], [set, rcx, r8], ['and', rcx, 7], ['break-if', [ne, rcx, 1]], [set, rdi, [load64, r8, 7]], [set, rdx, [load64, r8, 15]], [store64, rbp, -40, rdx], [set, rsi, [load64, rbp, -48]], [call, "rt_b_cons"], [store64, rbp, -48, rax]]] ++ [[set, rax, [load64, rbp, -48]]] ++ [[epilogue]]), Group].

%% Master Alien-S routine registry of (name params body group) entries across pairs, preds, lists, vecs, SHA-256,
%% distributed actor auth/handshake, OS cold paths, Unix sockets, and Eisel-Lemire/Ryu float routines.
xa_sys_ported_routines() ->
    [["rt_b_cons", [[a, rdi], [b, rsi]], [[result, rax], [clobbers, 'heap-ptr'], ['may-gc'], [set, rax, 'heap-ptr'], [add, rax, 24], [cmp, rax, 'heap-limit'], ['jump-if', ugt, "rt_cons_slow"], [set, rcx, 6152], [store64, 'heap-ptr', 0, rcx], [store64, 'heap-ptr', 8, a], [store64, 'heap-ptr', 16, b], [set, rax, [lea, 'heap-ptr', 1]], [add, 'heap-ptr', 24], [ret]], "pairs"], ["rt_cons_slow", [[a, rdi], [b, rsi]], [[result, rax], ['may-gc'], [prologue, 5, 0], [store64, rbp, -40, a], [store64, rbp, -48, b], [set, rdi, 24], [call, "rt_alloc"], [set, rcx, 6152], [store64, rax, 0, rcx], [set, a, [load64, rbp, -40]], [set, b, [load64, rbp, -48]], [store64, rax, 8, a], [store64, rax, 16, b], [add, rax, 1], [epilogue]], "pairs"], ["rt_b_car", [[p, rdi]], [[result, rax], [cmp, p, 7], ['jump-if', eq, "rt_ret_nil"], [set, rax, p], ['and', rax, 7], [cmp, rax, 1], ['jump-if', ne, "rt_err_pair"], [set, rax, [load64, p, 7]], [ret]], "pairs"], ["rt_b_cdr", [[p, rdi]], [[result, rax], [cmp, p, 7], ['jump-if', eq, "rt_ret_nil"], [set, rax, p], ['and', rax, 7], [cmp, rax, 1], ['jump-if', ne, "rt_err_pair"], [set, rax, [load64, p, 15]], [ret]], "pairs"], ["rt_ret_nil", nil, [[result, rax], [set, rax, 7], [ret]], "pairs"], ["rt_ret_t", nil, [[result, rax], [set, rax, ['sym-val', "rt_val_t"]], [ret]], "pairs"], ["rt_err_pair", nil, [[set, rdi, [sym, "rt_msg_not_pair"]], ['tail-call', "rt_fatal"]], "pairs"], xa_sys_cxr_routine("rt_b_cadr", "rt_b_cdr", "rt_b_car"), xa_sys_cxr_routine("rt_b_cddr", "rt_b_cdr", "rt_b_cdr"), xa_sys_cxr_routine("rt_b_caar", "rt_b_car", "rt_b_car"), xa_sys_cxr_routine("rt_b_cdar", "rt_b_car", "rt_b_cdr"), ["rt_b_null", nil, [[result, rax], [entry, "rt_b_not"], [cmp, rdi, 7], ['jump-if', eq, "rt_ret_t"], [jump, "rt_ret_nil"]], "preds"], xa_sys_tag_test("rt_b_pairp", 1), xa_sys_tag_test("rt_b_symbolp", 3), xa_sys_tag_test("rt_b_stringp", 2), ["rt_b_numberp", nil, [[result, rax], [test, rdi, 7], ['jump-if', eq, "rt_ret_t"], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 6], ['jump-if', eq, "rt_ret_t"], [jump, "rt_ret_nil"]], "preds"], xa_sys_tag_test("rt_b_functionp", 4), ["rt_b_eq", nil, [[result, rax], [cmp, rdi, rsi], ['jump-if', eq, "rt_ret_t"], [jump, "rt_ret_nil"]], "preds"], ["rt_b_length", [[v, rdi]], [[result, rax], [extern, "rt_sandbox_tick", nogc], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_b_length.chkvec"], [set, rax, [load64, rdi, 6]], [shl, rax, 3], [ret], [label, "rt_b_length.chkvec"], [cmp, rax, 5], ['jump-if', ne, "rt_b_length.lst"], [set, rax, [load64, rdi, -5]], ['and', rax, 248], [cmp, rax, 104], ['jump-if', eq, "rt_b_length.boxed"], [cmp, rax, 120], ['jump-if', eq, "rt_b_length.raw"], [cmp, rax, 152], ['jump-if', ne, "rt_b_length.lst"], [label, "rt_b_length.raw"], [set, rax, [load64, rdi, -5]], [shr, rax, 8], [sub, rax, 8], [ret], [label, "rt_b_length.boxed"], [set, rax, [load64, rdi, 3]], [shl, rax, 3], [ret], [label, "rt_b_length.lst"], [set, rax, 0], [label, "rt_b_length.loop"], [set, rcx, rdi], ['and', rcx, 7], [cmp, rcx, 1], ['jump-if', ne, "rt_b_length.done"], [add, rax, 8], [test, rax, 504], ['jump-if', ne, "rt_b_length.ntk"], [set, rdx, rax], [call, "rt_sandbox_tick"], [set, rax, rdx], [label, "rt_b_length.ntk"], [set, rdi, [load64, rdi, 15]], [jump, "rt_b_length.loop"], [label, "rt_b_length.done"], [ret]], "length"], ["rt_b_member", [[x, rdi], [l, rsi]], [[result, rax], ['may-gc'], [extern, "rt_sandbox_tick", nogc], [extern, "rt_equal_bool", gc], [label, "rt_b_member.loop"], [call, "rt_sandbox_tick"], [set, rcx, rsi], ['and', rcx, 7], [cmp, rcx, 1], ['jump-if', ne, "rt_ret_nil"], [set, r9, [load64, rsi, 7]], [cmp, rdi, r9], ['jump-if', ne, "rt_b_member.cmp"], [set, rcx, rdi], ['and', rcx, 7], [cmp, rcx, 1], ['jump-if', eq, "rt_b_member.cmp"], [cmp, rcx, 5], ['jump-if', ne, "rt_b_member.hit"], [set, rcx, [load64, rdi, -5]], ['and', rcx, 248], [cmp, rcx, 216], ['jump-if', eq, "rt_b_member.cmp"], [cmp, rcx, 56], ['jump-if', eq, "rt_b_member.cmp"], [cmp, rcx, 88], ['jump-if', eq, "rt_b_member.cmp"], [cmp, rcx, 120], ['jump-if', eq, "rt_b_member.cmp"], [cmp, rcx, 104], ['jump-if', eq, "rt_b_member.cmp"], [cmp, rcx, 168], ['jump-if', ne, "rt_b_member.hit"], [label, "rt_b_member.cmp"], [push, rdi], [push, rsi], [set, rsi, r9], [call, "rt_equal_bool"], [pop, rsi], [pop, rdi], [cmp, rax, 0], ['jump-if', eq, "rt_b_member.next"], [label, "rt_b_member.hit"], [set, rax, rsi], [ret], [label, "rt_b_member.next"], [set, rsi, [load64, rsi, 15]], [jump, "rt_b_member.loop"]], "member"], ["rt_nsec_sha_init", nil, [[set, rsi, [sym, "rt_nsec_sha_h0"]], [set, rcx, 0], [label, "rt_nsec_sha_init.si_l"], [set, rax, [load64x, rsi, rcx]], [store64x, rdi, rcx, rax], [add, rcx, 1], [cmp, rcx, 8], ['jump-if', lt, "rt_nsec_sha_init.si_l"], [set, rax, 0], [store64, rdi, 128, rax], [store64, rdi, 136, rax], [ret]], "sha-core"], ["rt_nsec_sha_block_scalar", nil, [['frame-enter', 640], [store64, rbp, -592, rdi], [store64, rbp, -600, rsi], [set, r9, 0], [set, r8, [lea, rbp, -576]], [label, "rt_nsec_sha_block_scalar.sb_cp"], [set, rax, [load64x, rdi, r9]], [store64x, r8, r9, rax], [add, r9, 1], [cmp, r9, 8], ['jump-if', lt, "rt_nsec_sha_block_scalar.sb_cp"], [set, r8, [lea, rbp, -512]], [set, r9, 0], [label, "rt_nsec_sha_block_scalar.sb_w1"], [set, rdx, r9], [shl, rdx, 2], [set, rcx, [load64, rbp, -600]], [add, rcx, rdx], [set, rax, [load32, rcx, 0]], [bswap32, rax], [store64x, r8, r9, rax], [add, r9, 1], [cmp, r9, 16], ['jump-if', lt, "rt_nsec_sha_block_scalar.sb_w1"], [label, "rt_nsec_sha_block_scalar.sb_w2"], [set, rcx, r9], [sub, rcx, 15], [set, rsi, [load64x, r8, rcx]], [set, rax, rsi], [ror32, rax, 7], [set, rcx, rsi], [ror32, rcx, 18], ['xor', rax, rcx], [set, rcx, rsi], [shr, rcx, 3], ['xor', rax, rcx], [set, rcx, r9], [sub, rcx, 2], [set, rsi, [load64x, r8, rcx]], [set, rdi, rsi], [ror32, rdi, 17], [set, rcx, rsi], [ror32, rcx, 19], ['xor', rdi, rcx], [set, rcx, rsi], [shr, rcx, 10], ['xor', rdi, rcx], [add, rax, rdi], [set, rcx, r9], [sub, rcx, 7], [set, rdx, [load64x, r8, rcx]], [add, rax, rdx], [set, rcx, r9], [sub, rcx, 16], [set, rdx, [load64x, r8, rcx]], [add, rax, rdx], [mov32, rax, rax], [store64x, r8, r9, rax], [add, r9, 1], [cmp, r9, 64], ['jump-if', lt, "rt_nsec_sha_block_scalar.sb_w2"], [set, r10, [sym, "rt_nsec_sha_k"]], [set, r9, 0], [label, "rt_nsec_sha_block_scalar.sb_r"], [set, rsi, [load64, rbp, -544]], [set, rax, rsi], [ror32, rax, 6], [set, rcx, rsi], [ror32, rcx, 11], ['xor', rax, rcx], [set, rcx, rsi], [ror32, rcx, 25], ['xor', rax, rcx], [set, rdx, [load64, rbp, -536]], [set, rcx, [load64, rbp, -528]], ['xor', rdx, rcx], ['and', rdx, rsi], ['xor', rdx, rcx], [add, rax, rdx], [set, rdx, [load64, rbp, -520]], [add, rax, rdx], [set, rdx, [load64x, r10, r9]], [add, rax, rdx], [set, rdx, [load64x, r8, r9]], [add, rax, rdx], [mov32, rax, rax], [store64, rbp, -584, rax], [set, rsi, [load64, rbp, -576]], [set, rax, rsi], [ror32, rax, 2], [set, rcx, rsi], [ror32, rcx, 13], ['xor', rax, rcx], [set, rcx, rsi], [ror32, rcx, 22], ['xor', rax, rcx], [set, rdx, [load64, rbp, -568]], [set, rcx, [load64, rbp, -560]], [set, rdi, rsi], ['and', rdi, rdx], ['or', rsi, rdx], ['and', rsi, rcx], ['or', rdi, rsi], [add, rax, rdi], [set, rcx, [load64, rbp, -584]], [set, rsi, rax], [add, rsi, rcx], [mov32, rsi, rsi], [set, rdx, [load64, rbp, -552]], [add, rdx, rcx], [mov32, rdx, rdx], [set, rax, [load64, rbp, -528]], [store64, rbp, -520, rax], [set, rax, [load64, rbp, -536]], [store64, rbp, -528, rax], [set, rax, [load64, rbp, -544]], [store64, rbp, -536, rax], [store64, rbp, -544, rdx], [set, rax, [load64, rbp, -560]], [store64, rbp, -552, rax], [set, rax, [load64, rbp, -568]], [store64, rbp, -560, rax], [set, rax, [load64, rbp, -576]], [store64, rbp, -568, rax], [store64, rbp, -576, rsi], [add, r9, 1], [cmp, r9, 64], ['jump-if', lt, "rt_nsec_sha_block_scalar.sb_r"], [set, rdi, [load64, rbp, -592]], [set, r8, [lea, rbp, -576]], [set, r9, 0], [label, "rt_nsec_sha_block_scalar.sb_fin"], [set, rax, [load64x, rdi, r9]], [set, rdx, [load64x, r8, r9]], [add, rax, rdx], [mov32, rax, rax], [store64x, rdi, r9, rax], [add, r9, 1], [cmp, r9, 8], ['jump-if', lt, "rt_nsec_sha_block_scalar.sb_fin"], ['frame-leave']], "sha-core"], ["rt_nsec_sha_update", nil, [[extern, "rt_nsec_sha_block", nogc], ['frame-enter', 48], [store64, rbp, -8, rdi], [store64, rbp, -16, rsi], [store64, rbp, -24, rdx], [set, rax, [load64, rdi, 128]], [add, rax, rdx], [store64, rdi, 128, rax], [label, "rt_nsec_sha_update.su_loop"], [set, rdx, [load64, rbp, -24]], [cmp, rdx, 0], ['jump-if', eq, "rt_nsec_sha_update.su_done"], [set, rdi, [load64, rbp, -8]], [set, rcx, [load64, rdi, 136]], [set, rsi, [load64, rbp, -16]], [cmp, rcx, 0], ['jump-if', ne, "rt_nsec_sha_update.su_buffered"], [cmp, rdx, 64], ['jump-if', ult, "rt_nsec_sha_update.su_buffered"], [set, rax, [lea, rsi, 64]], [sub, rdx, 64], [store64, rbp, -16, rax], [store64, rbp, -24, rdx], [call, "rt_nsec_sha_block"], [jump, "rt_nsec_sha_update.su_loop"], [label, "rt_nsec_sha_update.su_buffered"], [set, rax, 64], [sub, rax, rcx], [cmp, rdx, rax], ['jump-if', uge, "rt_nsec_sha_update.su_nok"], [set, rax, rdx], [label, "rt_nsec_sha_update.su_nok"], [set, r8, [lea, rdi, 64]], [add, r8, rcx], [set, r9, rax], [set, r10, 0], [label, "rt_nsec_sha_update.su_cp"], [cmp, r10, r9], ['jump-if', uge, "rt_nsec_sha_update.su_cpd"], [set, rdx, [load8x, rsi, r10]], [store8x, r8, r10, rdx], [add, r10, 1], [jump, "rt_nsec_sha_update.su_cp"], [label, "rt_nsec_sha_update.su_cpd"], [set, rdi, [load64, rbp, -8]], [set, rcx, [load64, rdi, 136]], [add, rcx, r9], [store64, rdi, 136, rcx], [set, rsi, [load64, rbp, -16]], [add, rsi, r9], [store64, rbp, -16, rsi], [set, rdx, [load64, rbp, -24]], [sub, rdx, r9], [store64, rbp, -24, rdx], [cmp, rcx, 64], ['jump-if', ne, "rt_nsec_sha_update.su_loop"], [set, rsi, [lea, rdi, 64]], [call, "rt_nsec_sha_block"], [set, rdi, [load64, rbp, -8]], [set, rax, 0], [store64, rdi, 136, rax], [jump, "rt_nsec_sha_update.su_loop"], [label, "rt_nsec_sha_update.su_done"], ['frame-leave']], "sha-core"], ["rt_nsec_sha_final", nil, [[extern, "rt_nsec_sha_block", nogc], ['frame-enter', 16], [store64, rbp, -8, rdi], [store64, rbp, -16, rsi], [set, rsi, [lea, rdi, 64]], [set, rcx, [load64, rdi, 136]], [set, rax, 128], [store8x, rsi, rcx, rax], [add, rcx, 1], [set, r9, [lea, rsi, 56]], [cmp, rcx, 56], ['jump-if', ule, "rt_nsec_sha_final.sf_pad"], [set, r9, [lea, rsi, 64]], [label, "rt_nsec_sha_final.sf_pad"], [set, r8, rsi], [add, r8, rcx], [set, r10, [lea, r9, -8]], [set, rax, 0], [label, "rt_nsec_sha_final.sf_zero_words"], [cmp, r8, r10], ['jump-if', ugt, "rt_nsec_sha_final.sf_zero_bytes"], [store64, r8, 0, rax], [add, r8, 8], [jump, "rt_nsec_sha_final.sf_zero_words"], [label, "rt_nsec_sha_final.sf_zero_bytes"], [cmp, r8, r9], ['jump-if', uge, "rt_nsec_sha_final.sf_zero_done"], [store8, r8, 0, rax], [add, r8, 1], [jump, "rt_nsec_sha_final.sf_zero_bytes"], [label, "rt_nsec_sha_final.sf_zero_done"], [set, rcx, [lea, rsi, 56]], [cmp, r9, rcx], ['jump-if', eq, "rt_nsec_sha_final.sf_len"], [call, "rt_nsec_sha_block"], [set, rdi, [load64, rbp, -8]], [set, rsi, [lea, rdi, 64]], [set, rcx, 0], [set, r9, [lea, rsi, 56]], [jump, "rt_nsec_sha_final.sf_pad"], [label, "rt_nsec_sha_final.sf_len"], [set, rax, [load64, rdi, 128]], [shl, rax, 3], [set, rcx, rax], [shr, rcx, 32], [bswap32, rcx], [bswap32, rax], [store32, rsi, 56, rcx], [store32, rsi, 60, rax], [call, "rt_nsec_sha_block"], [set, rdi, [load64, rbp, -8]], [set, r8, [load64, rbp, -16]], [set, r9, 0], [label, "rt_nsec_sha_final.sf_out"], [set, rax, [load64x, rdi, r9]], [set, rcx, r9], [shl, rcx, 2], [add, rcx, r8], [bswap32, rax], [store32, rcx, 0, rax], [add, r9, 1], [cmp, r9, 8], ['jump-if', lt, "rt_nsec_sha_final.sf_out"], ['frame-leave']], "sha-core"], ["rt_nsec_hmac", nil, [[extern, "rt_nsec_sha_final", nogc], [extern, "rt_nsec_sha_init", nogc], [extern, "rt_nsec_sha_update", nogc], ['frame-enter', 352], [store64, rbp, -312, rdi], [store64, rbp, -320, rsi], [store64, rbp, -328, rdx], [store64, rbp, -336, rcx], [store64, rbp, -344, r8], [set, rax, 0], [set, r9, [lea, rbp, -208]], [set, r10, 0], [label, "rt_nsec_hmac.hm_z"], [store64x, r9, r10, rax], [add, r10, 1], [cmp, r10, 8], ['jump-if', lt, "rt_nsec_hmac.hm_z"], [set, rsi, [load64, rbp, -320]], [cmp, rsi, 64], ['jump-if', le, "rt_nsec_hmac.hm_short"], [set, rdi, [lea, rbp, -144]], [call, "rt_nsec_sha_init"], [set, rdi, [lea, rbp, -144]], [set, rsi, [load64, rbp, -312]], [set, rdx, [load64, rbp, -320]], [call, "rt_nsec_sha_update"], [set, rdi, [lea, rbp, -144]], [set, rsi, [lea, rbp, -208]], [call, "rt_nsec_sha_final"], [jump, "rt_nsec_hmac.hm_pad"], [label, "rt_nsec_hmac.hm_short"], [set, rdi, [load64, rbp, -312]], [set, rsi, [load64, rbp, -320]], [set, r8, [lea, rbp, -208]], [set, r10, 0], [label, "rt_nsec_hmac.hm_cp"], [cmp, r10, rsi], ['jump-if', uge, "rt_nsec_hmac.hm_pad"], [set, rdx, [load8x, rdi, r10]], [store8x, r8, r10, rdx], [add, r10, 1], [jump, "rt_nsec_hmac.hm_cp"], [label, "rt_nsec_hmac.hm_pad"], [set, r8, [lea, rbp, -208]], [set, r9, [lea, rbp, -272]], [set, r10, 0], [label, "rt_nsec_hmac.hm_ip"], [set, rax, [load8x, r8, r10]], ['xor', rax, 54], [store8x, r9, r10, rax], [add, r10, 1], [cmp, r10, 64], ['jump-if', lt, "rt_nsec_hmac.hm_ip"], [set, rdi, [lea, rbp, -144]], [call, "rt_nsec_sha_init"], [set, rdi, [lea, rbp, -144]], [set, rsi, [lea, rbp, -272]], [set, rdx, 64], [call, "rt_nsec_sha_update"], [set, rdi, [lea, rbp, -144]], [set, rsi, [load64, rbp, -328]], [set, rdx, [load64, rbp, -336]], [call, "rt_nsec_sha_update"], [set, rdi, [lea, rbp, -144]], [set, rsi, [lea, rbp, -304]], [call, "rt_nsec_sha_final"], [set, r8, [lea, rbp, -208]], [set, r9, [lea, rbp, -272]], [set, r10, 0], [label, "rt_nsec_hmac.hm_op"], [set, rax, [load8x, r8, r10]], ['xor', rax, 92], [store8x, r9, r10, rax], [add, r10, 1], [cmp, r10, 64], ['jump-if', lt, "rt_nsec_hmac.hm_op"], [set, rdi, [lea, rbp, -144]], [call, "rt_nsec_sha_init"], [set, rdi, [lea, rbp, -144]], [set, rsi, [lea, rbp, -272]], [set, rdx, 64], [call, "rt_nsec_sha_update"], [set, rdi, [lea, rbp, -144]], [set, rsi, [lea, rbp, -304]], [set, rdx, 32], [call, "rt_nsec_sha_update"], [set, rdi, [lea, rbp, -144]], [set, rsi, [load64, rbp, -344]], [call, "rt_nsec_sha_final"], ['frame-leave']], "sha-core"], ["rt_nsec_ct_eq", nil, [[set, rax, 0], [label, "rt_nsec_ct_eq.ce_l"], [cmp, rdx, 0], ['jump-if', eq, "rt_nsec_ct_eq.ce_d"], [set, rcx, [load8, rdi, 0]], [set, r8, [load8, rsi, 0]], ['xor', rcx, r8], ['or', rax, rcx], [add, rdi, 1], [add, rsi, 1], [sub, rdx, 1], [jump, "rt_nsec_ct_eq.ce_l"], [label, "rt_nsec_ct_eq.ce_d"], [cmp, rax, 0], ['jump-if', ne, "rt_nsec_ct_eq.ce_ne"], [set, rax, 1], [ret], [label, "rt_nsec_ct_eq.ce_ne"], [set, rax, 0], [ret]], "sha-core"], ["rt_b_sha256", nil, [['may-gc'], [extern, "rt_nsec_bs1_ok", gc], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_bytes_notstr"], [set, rax, [tls, 320]], [cmp, rax, 2], ['jump-if', ne, "rt_nsec_bs1_ok"], [set, rcx, [load64, rdi, 6]], [shr, rcx, 6], [add, rcx, 1], [set, rax, [tls, 328]], [sub, rax, rcx], ['tls-store', 328, rax], ['jump-if', lt, "rt_sandbox_fuel_err"], ['falls-into', "rt_nsec_bs1_ok"]], "sha-builtins"], ["rt_nsec_bs1_ok", nil, [['may-gc'], [extern, "rt_nsec_sha_final", nogc], [extern, "rt_nsec_sha_init", nogc], [extern, "rt_nsec_sha_update", nogc], [prologue, 4, 16], [store64, rbp, -40, rdi], [set, rdi, 56], [call, "rt_alloc"], [set, rdx, 14352], [store64, rax, 0, rdx], [set, rdx, 32], [store64, rax, 8, rdx], [set, rdx, 0], [store64, rax, 48, rdx], [store64, rbp, -48, rax], [alloca, 160, rdi], [store64, rbp, -56, rdi], [call, "rt_nsec_sha_init"], [set, rdi, [load64, rbp, -56]], [set, rax, [load64, rbp, -40]], [set, rsi, [lea, rax, 14]], [set, rdx, [load64, rax, 6]], [call, "rt_nsec_sha_update"], [set, rdi, [load64, rbp, -56]], [set, rsi, [load64, rbp, -48]], [add, rsi, 16], [call, "rt_nsec_sha_final"], [set, rax, [load64, rbp, -48]], [add, rax, 2], [epilogue]], "sha-builtins"], ["rt_b_hmac_sha256", nil, [['may-gc'], [extern, "rt_nsec_bs2_ok", gc], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_bytes_notstr"], [set, rax, rsi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_bytes_notstr"], [set, rax, [tls, 320]], [cmp, rax, 2], ['jump-if', ne, "rt_nsec_bs2_ok"], [set, rcx, [load64, rdi, 6]], [set, rdx, [load64, rsi, 6]], [add, rcx, rdx], [shr, rcx, 6], [add, rcx, 1], [set, rax, [tls, 328]], [sub, rax, rcx], ['tls-store', 328, rax], ['jump-if', lt, "rt_sandbox_fuel_err"], ['falls-into', "rt_nsec_bs2_ok"]], "sha-builtins"], ["rt_nsec_bs2_ok", nil, [['may-gc'], [extern, "rt_nsec_hmac", nogc], [prologue, 5, 16], [store64, rbp, -40, rdi], [store64, rbp, -48, rsi], [set, rdi, 56], [call, "rt_alloc"], [set, rdx, 14352], [store64, rax, 0, rdx], [set, rdx, 32], [store64, rax, 8, rdx], [set, rdx, 0], [store64, rax, 48, rdx], [store64, rbp, -56, rax], [set, rax, [load64, rbp, -40]], [set, rdi, [lea, rax, 14]], [set, rsi, [load64, rax, 6]], [set, rax, [load64, rbp, -48]], [set, rdx, [lea, rax, 14]], [set, rcx, [load64, rax, 6]], [set, r8, [load64, rbp, -56]], [add, r8, 16], [call, "rt_nsec_hmac"], [set, rax, [load64, rbp, -56]], [add, rax, 2], [epilogue]], "sha-builtins"], ["rt_b_list", nil, [[result, rax], [clobbers, 'heap-ptr'], ['may-gc'], [extern, "rt_bl_slow", gc], [cmp, rdi, 0], ['jump-if', le, "rt_ret_nil"], [cmp, rdi, 33554432], ['jump-if', ugt, "rt_prim_oob"], [raw, ['imul-rri', 8, 7, 24]], [set, r9, 'heap-ptr'], [add, r9, r8], [cmp, r9, 'heap-limit'], ['jump-if', ugt, "rt_bl_slow"], [set, rax, [lea, 'heap-ptr', 1]], [set, r10, 'heap-ptr'], [set, 'heap-ptr', r9], [set, r11, 6152], [set, rcx, 0], [set, rdx, rdi], [sub, rdx, 1], [label, "rt_b_list.fast"], [store64, r10, 0, r11], [set, r8, [load64x, rsi, rcx]], [store64, r10, 8, r8], [cmp, rcx, rdx], ['jump-if', eq, "rt_b_list.last"], [set, r9, [lea, r10, 25]], [store64, r10, 16, r9], [add, r10, 24], [add, rcx, 1], [jump, "rt_b_list.fast"], [label, "rt_b_list.last"], [set, r9, 7], [store64, r10, 16, r9], [ret]], "list-bulk"], ["rt_bl_slow", nil, [[result, rax], ['may-gc'], [prologue, 4, 16], [store64, rbp, -48, rdi], [store64, rbp, -56, rsi], [set, rax, 7], [store64, rbp, -40, rax], [loop, [set, rcx, [load64, rbp, -48]], ['break-if', [le, rcx, 0]], [sub, rcx, 1], [store64, rbp, -48, rcx], [set, r8, [load64, rbp, -56]], [set, rdi, [load64x, r8, rcx]], [set, rsi, [load64, rbp, -40]], [call, "rt_b_cons"], [store64, rbp, -40, rax]], [set, rax, [load64, rbp, -40]], [epilogue]], "list-bulk"], ["rt_b_reverse", nil, [[result, rax], [clobbers, 'heap-ptr'], ['may-gc'], [extern, "rt_rev_slow", gc], [set, rax, [tls, 320]], [cmp, rax, 2], ['jump-if', eq, "rt_rev_slow"], [set, r8, rdi], [set, r9, 0], [loop, [set, rcx, r8], ['and', rcx, 7], ['break-if', [ne, rcx, 1]], [add, r9, 1], [set, r8, [load64, r8, 15]]], [cmp, r9, 0], ['jump-if', eq, "rt_ret_nil"], [cmp, r9, 33554432], ['jump-if', ugt, "rt_rev_slow"], [raw, ['imul-rri', 8, 9, 24]], [set, r10, 'heap-ptr'], [add, r10, r8], [cmp, r10, 'heap-limit'], ['jump-if', ugt, "rt_rev_slow"], [set, rdx, 'heap-ptr'], [set, 'heap-ptr', r10], [set, r11, 6152], [set, rax, 7], [label, "rt_b_reverse.fast"], [set, rcx, [load64, rdi, 7]], [set, rdi, [load64, rdi, 15]], [store64, rdx, 0, r11], [store64, rdx, 8, rcx], [store64, rdx, 16, rax], [set, rax, [lea, rdx, 1]], [add, rdx, 24], [sub, r9, 1], ['jump-if', ne, "rt_b_reverse.fast"], [ret]], "reverse"], xa_sys_rev_copy_routine("rt_rev_slow", "reverse", [[set, rax, 7]]), ["rt_fbip_reverse", nil, [[result, rax], ['may-gc'], [extern, "rt_rev_slow", gc], [extern, "rt_frev_copy", gc], [set, rax, [tls, 320]], [cmp, rax, 2], ['jump-if', eq, "rt_rev_slow"], [set, rax, 7], [set, r8, [tls, 16]], [set, r10, [tls, 65488]], [cmp, r8, r10], [cmov, ult, r8, r10], [set, r9, [tls, 24]], [loop, [set, rcx, rdi], ['and', rcx, 7], ['break-if', [ne, rcx, 1]], [set, r10, [lea, rdi, -1]], [cmp, r10, r8], ['jump-if', ult, "rt_frev_copy"], [cmp, r10, r9], ['jump-if', uge, "rt_frev_copy"], [set, rcx, [load64, rdi, 15]], [store64, rdi, 15, rax], [set, rax, rdi], [set, rdi, rcx]], [ret]], "fbip-reverse"], xa_sys_rev_copy_routine("rt_frev_copy", "fbip-reverse", nil), ["rt_b_nth", nil, [[result, rax], [extern, "rt_err_not_num", fatal], [extern, "rt_sandbox_tick", nogc], [test, rdi, 7], ['jump-if', ne, "rt_err_not_num"], [sar, rdi, 3], [cmp, rdi, 0], ['jump-if', lt, "rt_ret_nil"], [label, "rt_b_nth.loop"], [set, rcx, rsi], ['and', rcx, 7], [cmp, rcx, 1], ['jump-if', ne, "rt_ret_nil"], [cmp, rdi, 0], ['jump-if', eq, "rt_b_nth.hit"], [test, rdi, 63], ['jump-if', ne, "rt_b_nth.ntk"], [call, "rt_sandbox_tick"], [label, "rt_b_nth.ntk"], [sub, rdi, 1], [set, rsi, [load64, rsi, 15]], [jump, "rt_b_nth.loop"], [label, "rt_b_nth.hit"], [set, rax, [load64, rsi, 7]], [ret]], "nth-elt"], ["rt_b_elt", nil, [[result, rax], ['may-gc'], [extern, "rt_err_not_num", fatal], [extern, "rt_b_string_ref", gc], [extern, "rt_b_vec_ref", gc], [extern, "rt_b_nth", nogc], [test, rsi, 7], ['jump-if', ne, "rt_err_not_num"], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', eq, "rt_b_string_ref"], [cmp, rax, 5], ['jump-if', ne, "rt_b_elt.lst"], [set, rax, [load64, rdi, -5]], ['and', rax, 248], [cmp, rax, 104], ['jump-if', eq, "rt_b_vec_ref"], [label, "rt_b_elt.lst"], [set, rax, rdi], [set, rdi, rsi], [set, rsi, rax], [jump, "rt_b_nth"]], "nth-elt"], ["rt_prim_oob", nil, [[set, rdi, [sym, "rt_msg_oob"]], ['tail-call', "rt_fatal"]], "vec-head"], ["rt_vec_rem_chk", nil, [[result, rax], ['may-gc'], [extern, "rt_rem_slot", gc], [set, r8, [tls, 16]], [cmp, rdi, r8], ['jump-if', ult, "rt_vec_rem_chk.tenured"], [set, r8, [tls, 24]], [cmp, rdi, r8], ['jump-if', ult, "rt_vec_rem_chk.done"], [label, "rt_vec_rem_chk.tenured"], [push, rdi], [set, rcx, [load64, rdi, 8]], [set, r8, [lea, rdi, 16]], [shl, rcx, 3], [add, rcx, r8], [while, [ult, r8, rcx], [push, r8], [push, rcx], [set, rdi, r8], [set, rsi, [load64, r8, 0]], [call, "rt_rem_slot"], [pop, rcx], [pop, r8], [add, r8, 8]], [pop, rdi], [label, "rt_vec_rem_chk.done"], [set, rax, [lea, rdi, 5]], [ret]], "vec-head"], ["rt_b_vec_ref", nil, [[result, rax], ['may-gc'], [extern, "rt_err_vref_bad", gc], [extern, "rt_vref_f64s", gc], [extern, "rt_vref_i64s", gc], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 5], ['jump-if', ne, "rt_err_vref_bad"], [set, rax, [load64, rdi, -5]], ['and', rax, 248], [cmp, rax, 104], ['jump-if', eq, "rt_b_vec_ref.k104"], [cmp, rax, 120], ['jump-if', eq, "rt_vref_f64s"], [cmp, rax, 152], ['jump-if', eq, "rt_vref_i64s"], [jump, "rt_err_vref_bad"], [label, "rt_b_vec_ref.k104"], [test, rsi, 7], ['jump-if', ne, "rt_prim_oob"], [sar, rsi, 3], [set, rcx, [load64, rdi, 3]], ['if', [lt, rsi, 0], [then, [add, rsi, rcx]]], [cmp, rsi, 0], ['jump-if', lt, "rt_prim_oob"], [cmp, rsi, rcx], ['jump-if', ge, "rt_prim_oob"], [set, r8, [lea, rdi, 11]], [set, rax, [load64x, r8, rsi]], [ret]], "vec-ref"], ["rt_b_vec_len", nil, [[result, rax], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 5], ['jump-if', ne, "rt_prim_oob"], [set, rax, [load64, rdi, -5]], ['and', rax, 248], [cmp, rax, 104], ['jump-if', eq, "rt_b_vec_len.k104"], [cmp, rax, 120], ['jump-if', eq, "rt_b_vec_len.raws"], [cmp, rax, 152], ['jump-if', ne, "rt_prim_oob"], [label, "rt_b_vec_len.raws"], [set, rax, [load64, rdi, -5]], [shr, rax, 8], [sub, rax, 8], [ret], [label, "rt_b_vec_len.k104"], [set, rax, [load64, rdi, 3]], [shl, rax, 3], [ret]], "vec-lenp"], ["rt_b_vecp", nil, [[result, rax], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 5], ['jump-if', ne, "rt_ret_nil"], [set, rax, [load64, rdi, -5]], ['and', rax, 248], [cmp, rax, 104], ['jump-if', eq, "rt_ret_t"], [cmp, rax, 120], ['jump-if', eq, "rt_ret_t"], [cmp, rax, 152], ['jump-if', eq, "rt_ret_t"], [jump, "rt_ret_nil"]], "vec-lenp"], ["rt_nsec_env_get", nil, [[set, r8, ['sym-val', "rt_cli_envp"]], [cmp, r8, 0], ['jump-if', eq, "rt_nsec_env_get.env_none"], [label, "rt_nsec_env_get.env_next"], [set, r9, [load64, r8, 0]], [cmp, r9, 0], ['jump-if', eq, "rt_nsec_env_get.env_none"], [add, r8, 8], [set, r10, rdi], [set, r11, rsi], [label, "rt_nsec_env_get.env_cmp"], [cmp, r11, 0], ['jump-if', eq, "rt_nsec_env_get.env_hit"], [set, rax, [load8, r9, 0]], [set, rdx, [load8, r10, 0]], [cmp, rax, rdx], ['jump-if', ne, "rt_nsec_env_get.env_next"], [add, r9, 1], [add, r10, 1], [sub, r11, 1], [jump, "rt_nsec_env_get.env_cmp"], [label, "rt_nsec_env_get.env_hit"], [set, rax, r9], [set, rdx, 0], [label, "rt_nsec_env_get.env_len"], [set, rcx, [load8, r9, 0]], [cmp, rcx, 0], ['jump-if', eq, "rt_nsec_env_get.env_done"], [add, r9, 1], [add, rdx, 1], [jump, "rt_nsec_env_get.env_len"], [label, "rt_nsec_env_get.env_done"], [ret], [label, "rt_nsec_env_get.env_none"], [set, rax, 0], [set, rdx, 0], [ret]], "nsec-env"], ["rt_nsec_cookie", nil, [[extern, "rt_nsec_env_get", nogc], [set, rdi, [sym, "rt_nsec_ck_key"]], [set, rsi, 18], [call, "rt_nsec_env_get"], [cmp, rax, 0], ['jump-if', eq, "rt_nsec_cookie.ck_bad"], [cmp, rdx, 16], ['jump-if', lt, "rt_nsec_cookie.ck_bad"], [cmp, rdx, 256], ['jump-if', gt, "rt_nsec_cookie.ck_bad"], [ret], [label, "rt_nsec_cookie.ck_bad"], [set, rax, 0], [set, rdx, 0], [ret]], "nsec-cookie"], ["rt_nsec_cookie_req", nil, [[extern, "rt_nsec_cookie", nogc], [call, "rt_nsec_cookie"], [cmp, rax, 0], ['jump-if', eq, "rt_nsec_cookie_req.ck_fatal"], [ret], [label, "rt_nsec_cookie_req.ck_fatal"], [set, rdi, [sym, "rt_nsec_msg_ck"]], [jump, "rt_fatal"]], "nsec-cookie"], ["rt_nsec_bind_addr", nil, [[extern, "rt_nsec_env_get", nogc], [extern, "rt_parse_ipv4", nogc], [set, rdi, [sym, "rt_nsec_bind_key"]], [set, rsi, 16], [call, "rt_nsec_env_get"], [cmp, rax, 0], ['jump-if', eq, "rt_nsec_bind_addr.ba_def"], [set, rdi, rax], [set, rsi, rdx], [call, "rt_parse_ipv4"], [cmp, rax, 0], ['jump-if', lt, "rt_nsec_bind_addr.ba_bad"], [ret], [label, "rt_nsec_bind_addr.ba_def"], [set, rax, 16777343], [ret], [label, "rt_nsec_bind_addr.ba_bad"], [set, rdi, [sym, "rt_nsec_msg_bind"]], [jump, "rt_fatal"]], "nsec-cookie"], ["rt_nsec_mac", nil, [[extern, "rt_nsec_cookie", nogc], [extern, "rt_nsec_hmac", nogc], ['frame-enter', 112], [store64, rbp, -96, rcx], [set, rax, [load64, rdi, 0]], [store64, rbp, -80, rax], [set, rax, [load64, rsi, 0]], [store64, rbp, -72, rax], [set, rax, [load64, rsi, 8]], [store64, rbp, -64, rax], [set, rax, [load64, rsi, 16]], [store64, rbp, -56, rax], [set, rax, [load64, rsi, 24]], [store64, rbp, -48, rax], [set, rax, [load64, rdx, 0]], [store64, rbp, -40, rax], [set, rax, [load64, rdx, 8]], [store64, rbp, -32, rax], [set, rax, [load64, rdx, 16]], [store64, rbp, -24, rax], [set, rax, [load64, rdx, 24]], [store64, rbp, -16, rax], [call, "rt_nsec_cookie"], [cmp, rax, 0], ['jump-if', eq, "rt_nsec_mac.mac_f"], [set, rdi, rax], [set, rsi, rdx], [set, rdx, [lea, rbp, -80]], [set, rcx, 72], [set, r8, [load64, rbp, -96]], [call, "rt_nsec_hmac"], [set, rax, 1], ['frame-leave'], [label, "rt_nsec_mac.mac_f"], [set, rax, 0], ['frame-leave']], "nsec-mac"], ["rt_nsec_server_hs", nil, [[extern, "rt_nsec_cookie", nogc], [extern, "rt_write_all", nogc], [extern, "rt_nsec_mac", nogc], [extern, "rt_nsec_ct_eq", nogc], [extern, "rt_hs_rel", nogc], ['frame-enter', 224], [store64, rbp, -8, rdi], [set, rax, 5], [store64, rbp, -32, rax], [set, rax, 0], [store64, rbp, -24, rax], [set, rdi, [load64, rbp, -8]], [set, rsi, 1], [set, rdx, 20], [set, r10, [lea, rbp, -32]], [set, r8, 16], [set, rax, 54], [syscall], [cmp, rax, 0], ['jump-if', ne, "rt_nsec_server_hs.shs_f"], [call, "rt_nsec_cookie"], [cmp, rax, 0], ['jump-if', eq, "rt_nsec_server_hs.shs_f"], [set, rax, ['sym-val', "rt_nsec_magic"]], [store64, rbp, -80, rax], [set, rdi, [lea, rbp, -72]], [set, rsi, 32], [set, rdx, 0], [set, rax, 318], [syscall], [cmp, rax, 32], ['jump-if', ne, "rt_nsec_server_hs.shs_f"], [set, rdi, [load64, rbp, -8]], [set, rsi, [lea, rbp, -80]], [set, rdx, 40], [call, "rt_write_all"], [cmp, rax, 0], ['jump-if', ne, "rt_nsec_server_hs.shs_f"], [set, rdi, [load64, rbp, -8]], [set, rsi, [lea, rbp, -144]], [set, rdx, 64], [set, r10, 256], [set, r8, 0], [set, r9, 0], [label, "rt_nsec_server_hs.shs_rd"], [set, rax, 45], [syscall], [cmp, rax, -4], ['jump-if', eq, "rt_nsec_server_hs.shs_rd"], [cmp, rax, 64], ['jump-if', ne, "rt_nsec_server_hs.shs_f"], [set, rdi, [sym, "rt_nsec_lbl_c"]], [set, rsi, [lea, rbp, -72]], [set, rdx, [lea, rbp, -144]], [set, rcx, [lea, rbp, -176]], [call, "rt_nsec_mac"], [cmp, rax, 1], ['jump-if', ne, "rt_nsec_server_hs.shs_f"], [set, rdi, [lea, rbp, -176]], [set, rsi, [lea, rbp, -112]], [set, rdx, 32], [call, "rt_nsec_ct_eq"], [cmp, rax, 1], ['jump-if', ne, "rt_nsec_server_hs.shs_f"], [set, rdi, [sym, "rt_nsec_lbl_s"]], [set, rsi, [lea, rbp, -144]], [set, rdx, [lea, rbp, -72]], [set, rcx, [lea, rbp, -208]], [call, "rt_nsec_mac"], [cmp, rax, 1], ['jump-if', ne, "rt_nsec_server_hs.shs_f"], [set, rdi, [load64, rbp, -8]], [call, "rt_hs_rel"], [cmp, rax, 0], ['jump-if', eq, "rt_nsec_server_hs.shs_f"], [set, r8, [sym, "rt_tcp_conn_cnt"]], [set, rcx, 1], ['lock-xadd', r8, 0, rcx], [cmp, rcx, 128], ['jump-if', uge, "rt_nsec_server_hs.shs_cap"], [set, rdi, [load64, rbp, -8]], [set, rsi, [lea, rbp, -208]], [set, rdx, 32], [call, "rt_write_all"], [cmp, rax, 0], ['jump-if', ne, "rt_nsec_server_hs.shs_fd"], [set, rax, 30], [store64, rbp, -32, rax], [set, rax, 0], [store64, rbp, -24, rax], [set, rdi, [load64, rbp, -8]], [set, rsi, 1], [set, rdx, 20], [set, r10, [lea, rbp, -32]], [set, r8, 16], [set, rax, 54], [syscall], [cmp, rax, 0], ['jump-if', ne, "rt_nsec_server_hs.shs_fd"], [set, rax, 1], ['frame-leave'], [label, "rt_nsec_server_hs.shs_cap"], [set, r8, [sym, "rt_tcp_conn_cnt"]], [set, rcx, -1], ['lock-xadd', r8, 0, rcx], [set, rdi, [load64, rbp, -8]], [set, rsi, [sym, "rt_nsec_magic"]], [set, rdx, 8], [call, "rt_write_all"], [jump, "rt_nsec_server_hs.shs_f"], [label, "rt_nsec_server_hs.shs_fd"], [set, r8, [sym, "rt_tcp_conn_cnt"]], [set, rcx, -1], ['lock-xadd', r8, 0, rcx], [label, "rt_nsec_server_hs.shs_f"], [set, rax, 0], ['frame-leave']], "nsec-server-hs"], ["rt_nsec_client_hs", nil, [[extern, "rt_nsec_cookie", nogc], [extern, "rt_nsec_mac", nogc], [extern, "rt_write_all", nogc], [extern, "rt_nsec_ct_eq", nogc], ['frame-enter', 224], [store64, rbp, -8, rdi], [set, rax, 5], [store64, rbp, -32, rax], [set, rax, 0], [store64, rbp, -24, rax], [set, rdi, [load64, rbp, -8]], [set, rsi, 1], [set, rdx, 20], [set, r10, [lea, rbp, -32]], [set, r8, 16], [set, rax, 54], [syscall], [cmp, rax, 0], ['jump-if', ne, "rt_nsec_client_hs.chs_f"], [call, "rt_nsec_cookie"], [cmp, rax, 0], ['jump-if', eq, "rt_nsec_client_hs.chs_f"], [set, rdi, [load64, rbp, -8]], [set, rsi, [lea, rbp, -80]], [set, rdx, 40], [set, r10, 256], [set, r8, 0], [set, r9, 0], [label, "rt_nsec_client_hs.chs_rd1"], [set, rax, 45], [syscall], [cmp, rax, -4], ['jump-if', eq, "rt_nsec_client_hs.chs_rd1"], [cmp, rax, 40], ['jump-if', ne, "rt_nsec_client_hs.chs_ng"], [set, rax, [load64, rbp, -80]], [set, rcx, ['sym-val', "rt_nsec_magic"]], [cmp, rax, rcx], ['jump-if', ne, "rt_nsec_client_hs.chs_f"], [set, rdi, [lea, rbp, -144]], [set, rsi, 32], [set, rdx, 0], [set, rax, 318], [syscall], [cmp, rax, 32], ['jump-if', ne, "rt_nsec_client_hs.chs_f"], [set, rdi, [sym, "rt_nsec_lbl_c"]], [set, rsi, [lea, rbp, -72]], [set, rdx, [lea, rbp, -144]], [set, rcx, [lea, rbp, -112]], [call, "rt_nsec_mac"], [cmp, rax, 1], ['jump-if', ne, "rt_nsec_client_hs.chs_f"], [set, rdi, [load64, rbp, -8]], [set, rsi, [lea, rbp, -144]], [set, rdx, 64], [call, "rt_write_all"], [cmp, rax, 0], ['jump-if', ne, "rt_nsec_client_hs.chs_f"], [set, rdi, [load64, rbp, -8]], [set, rsi, [lea, rbp, -208]], [set, rdx, 32], [set, r10, 256], [set, r8, 0], [set, r9, 0], [label, "rt_nsec_client_hs.chs_rd2"], [set, rax, 45], [syscall], [cmp, rax, -4], ['jump-if', eq, "rt_nsec_client_hs.chs_rd2"], [cmp, rax, 32], ['jump-if', ne, "rt_nsec_client_hs.chs_r2"], [set, rdi, [sym, "rt_nsec_lbl_s"]], [set, rsi, [lea, rbp, -144]], [set, rdx, [lea, rbp, -72]], [set, rcx, [lea, rbp, -176]], [call, "rt_nsec_mac"], [cmp, rax, 1], ['jump-if', ne, "rt_nsec_client_hs.chs_f"], [set, rdi, [lea, rbp, -176]], [set, rsi, [lea, rbp, -208]], [set, rdx, 32], [call, "rt_nsec_ct_eq"], [cmp, rax, 1], ['jump-if', ne, "rt_nsec_client_hs.chs_f"], [set, rax, 0], [store64, rbp, -32, rax], [set, rax, 0], [store64, rbp, -24, rax], [set, rdi, [load64, rbp, -8]], [set, rsi, 1], [set, rdx, 20], [set, r10, [lea, rbp, -32]], [set, r8, 16], [set, rax, 54], [syscall], [cmp, rax, 0], ['jump-if', ne, "rt_nsec_client_hs.chs_f"], [set, rax, 1], ['frame-leave'], [label, "rt_nsec_client_hs.chs_ng"], [cmp, rax, 0], ['jump-if', eq, "rt_nsec_client_hs.chs_c2"], ['jump-if', gt, "rt_nsec_client_hs.chs_c4"], [cmp, rax, -11], ['jump-if', eq, "rt_nsec_client_hs.chs_c3"], [set, rax, 5], ['frame-leave'], [label, "rt_nsec_client_hs.chs_c2"], [set, rax, 2], ['frame-leave'], [label, "rt_nsec_client_hs.chs_c3"], [set, rax, 3], ['frame-leave'], [label, "rt_nsec_client_hs.chs_c4"], [set, rax, 4], ['frame-leave'], [label, "rt_nsec_client_hs.chs_r2"], [cmp, rax, 0], ['jump-if', le, "rt_nsec_client_hs.chs_f"], [set, rax, 2], ['frame-leave'], [label, "rt_nsec_client_hs.chs_f"], [set, rax, 0], ['frame-leave']], "nsec-client-hs"], ["rt_hs_reg", nil, [[set, r8, [sym, "rt_hs_slots"]], [set, r9, 0], [label, "rt_hs_reg.scan"], [cmp, r9, 32], ['jump-if', ge, "rt_hs_reg.ev"], [set, r10, r9], [shl, r10, 3], [add, r10, r8], [set, rax, [load64, r10, 0]], [cmp, rax, 0], ['jump-if', ne, "rt_hs_reg.nx"], [set, rcx, [lea, rdi, 1]], ['lock-cmpxchg', r10, 0, rcx], ['jump-if', eq, "rt_hs_reg.ok"], [label, "rt_hs_reg.nx"], [add, r9, 1], [jump, "rt_hs_reg.scan"], [label, "rt_hs_reg.ok"], [set, rax, 1], [ret], [label, "rt_hs_reg.ev"], [set, r10, [sym, "rt_hs_next"]], [set, rcx, 1], ['lock-xadd', r10, 0, rcx], ['and', rcx, 31], [set, r9, rcx], [set, rdx, 0], [label, "rt_hs_reg.evl"], [cmp, rdx, 32], ['jump-if', ge, "rt_hs_reg.fail"], [set, r10, r9], [shl, r10, 3], [add, r10, r8], [set, rax, [load64, r10, 0]], [cmp, rax, 0], ['jump-if', eq, "rt_hs_reg"], [set, rcx, 1], [shl, rcx, 40], [cmp, rax, rcx], ['jump-if', uge, "rt_hs_reg.evn"], ['or', rcx, rax], ['lock-cmpxchg', r10, 0, rcx], ['jump-if', ne, "rt_hs_reg.evr"], [push, rdi], [push, rdx], [set, rdi, rax], [sub, rdi, 1], [set, rsi, 2], [set, rax, 48], [syscall], [pop, rdx], [pop, rdi], [set, rax, [load64, r10, 0]], [set, rcx, rax], [set, rsi, 1], [shl, rsi, 40], [add, rcx, rsi], ['lock-cmpxchg', r10, 0, rcx], [set, r9, 100000], [label, "rt_hs_reg.wt"], [set, rax, [load64, r10, 0]], [cmp, rax, 0], ['jump-if', eq, "rt_hs_reg.fr"], [set, rax, 24], [syscall], [sub, r9, 1], ['jump-if', ne, "rt_hs_reg.wt"], [label, "rt_hs_reg.fail"], [set, rax, 0], [ret], [label, "rt_hs_reg.fr"], [set, rcx, [lea, rdi, 1]], [set, rax, 0], ['lock-cmpxchg', r10, 0, rcx], ['jump-if', ne, "rt_hs_reg"], [set, rax, 1], [ret], [label, "rt_hs_reg.evr"], [add, rdx, 1], [jump, "rt_hs_reg.evl"], [label, "rt_hs_reg.evn"], [add, r9, 1], ['and', r9, 31], [add, rdx, 1], [jump, "rt_hs_reg.evl"]], "hs-slots"], ["rt_hs_rel", nil, [[set, r8, [sym, "rt_hs_slots"]], [set, r9, 0], [label, "rt_hs_rel.s"], [cmp, r9, 32], ['jump-if', ge, "rt_hs_rel.nf"], [set, r10, r9], [shl, r10, 3], [add, r10, r8], [set, rax, [load64, r10, 0]], [label, "rt_hs_rel.ex"], [set, rcx, [lea, rdi, 1]], [cmp, rax, rcx], ['jump-if', eq, "rt_hs_rel.hs"], [set, rdx, 1], [shl, rdx, 40], ['or', rdx, rcx], [cmp, rax, rdx], ['jump-if', eq, "rt_hs_rel.ev"], [set, rdx, 1], [shl, rdx, 41], ['or', rdx, rcx], [cmp, rax, rdx], ['jump-if', eq, "rt_hs_rel.dn"], [add, r9, 1], [jump, "rt_hs_rel.s"], [label, "rt_hs_rel.hs"], [set, rdx, 0], ['lock-cmpxchg', r10, 0, rdx], ['jump-if', ne, "rt_hs_rel.ex"], [set, rax, 1], [ret], [label, "rt_hs_rel.ev"], [set, rax, 24], [syscall], [set, rax, [load64, r10, 0]], [jump, "rt_hs_rel.ex"], [label, "rt_hs_rel.dn"], [set, rdx, 0], ['lock-xchg', r10, 0, rdx], [label, "rt_hs_rel.nf"], [set, rax, 0], [ret]], "hs-rel"], ["rt_os_notstr", nil, [[result, rax], [set, rdi, [sym, "rt_msg_not_str"]], [jump, "rt_fatal"]], "os-cold"], ["rt_b_sys_argv", nil, [[result, rax], ['may-gc'], [extern, "rt_sb_chk_cap", nogc], [extern, "rt_str_from_cstr", gc], [set, rcx, 1], [call, "rt_sb_chk_cap"], [prologue, 4, 24], [set, rcx, ['sym-val', "rt_cli_argc"]], [sub, rcx, 1], [store64, rbp, -48, rcx], [label, "rt_b_sys_argv.loop"], [set, rcx, [load64, rbp, -48]], [cmp, rcx, 0], ['jump-if', lt, "rt_b_sys_argv.done"], [set, r9, ['sym-val', "rt_cli_argv"]], [set, rdi, [load64x, r9, rcx]], [call, "rt_str_from_cstr"], [set, rdi, rax], [set, rsi, [load64, rbp, -40]], [call, "rt_b_cons"], [store64, rbp, -40, rax], [set, rcx, [load64, rbp, -48]], [sub, rcx, 1], [store64, rbp, -48, rcx], [jump, "rt_b_sys_argv.loop"], [label, "rt_b_sys_argv.done"], [set, rax, [load64, rbp, -40]], [epilogue]], "os-cold"], ["rt_b_sys_stat", nil, [[result, rax], ['may-gc'], [extern, "rt_sb_chk_cap", nogc], [extern, "rt_check_no_nul", nogc], [extern, "rt_i64_to_val", gc], [set, rcx, 2], [call, "rt_sb_chk_cap"], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_os_notstr"], [prologue, 4, 168], [call, "rt_check_no_nul"], [set, rdi, [lea, rdi, 14]], [set, rsi, [lea, rbp, -208]], [set, rax, 4], [syscall], [cmp, rax, 0], ['jump-if', ge, "rt_b_sys_stat.ok"], [cmp, rax, -2], ['jump-if', eq, "rt_b_sys_stat.nil"], [cmp, rax, -20], ['jump-if', eq, "rt_b_sys_stat.nil"], [cmp, rax, -36], ['jump-if', eq, "rt_b_sys_stat.nil"], [jump, "rt_io_err"], [label, "rt_b_sys_stat.ok"], [set, r8, [lea, rbp, -184]], [set, r9, 0], [set, rcx, [load32x, r8, r9]], [set, rdx, rcx], ['and', rdx, 61440], [set, rdi, 7], [cmp, rdx, 16384], ['jump-if', ne, "rt_b_sys_stat.notdir"], [set, rdi, ['sym-val', "rt_val_t"]], [label, "rt_b_sys_stat.notdir"], [set, rsi, 7], [call, "rt_b_cons"], [store64, rbp, -40, rax], [set, r8, [lea, rbp, -184]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [shl, rdi, 3], [set, rsi, [load64, rbp, -40]], [call, "rt_b_cons"], [store64, rbp, -40, rax], [set, rdi, [load64, rbp, -120]], [call, "rt_i64_to_val"], [set, rdi, rax], [set, rsi, [load64, rbp, -40]], [call, "rt_b_cons"], [store64, rbp, -40, rax], [set, rdi, [load64, rbp, -160]], [call, "rt_i64_to_val"], [set, rdi, rax], [set, rsi, [load64, rbp, -40]], [call, "rt_b_cons"], [epilogue], [label, "rt_b_sys_stat.nil"], [set, rax, 7], [epilogue]], "os-cold"], ["rt_b_sys_mkdir", nil, [[result, rax], [extern, "rt_sb_chk_cap", nogc], [extern, "rt_check_no_nul", nogc], [set, rcx, 4], [call, "rt_sb_chk_cap"], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_os_notstr"], [call, "rt_check_no_nul"], [set, rdi, [lea, rdi, 14]], [set, rsi, 493], [set, rax, 83], [syscall], [cmp, rax, 0], ['jump-if', eq, "rt_ret_t"], [cmp, rax, -17], ['jump-if', eq, "rt_ret_t"], [jump, "rt_ret_nil"]], "os-cold"], ["rt_b_sys_rename", nil, [[result, rax], [extern, "rt_sb_chk_cap", nogc], [extern, "rt_check_no_nul", nogc], [set, rcx, 4], [call, "rt_sb_chk_cap"], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_os_notstr"], [set, rax, rsi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_os_notstr"], [call, "rt_check_no_nul"], [push, rdi], [set, rdi, rsi], [call, "rt_check_no_nul"], [pop, rdi], [set, rdi, [lea, rdi, 14]], [set, rsi, [lea, rsi, 14]], [set, rax, 82], [syscall], [cmp, rax, 0], ['jump-if', eq, "rt_ret_t"], [jump, "rt_ret_nil"]], "os-cold"], ["rt_b_sys_unlink", nil, [[result, rax], [extern, "rt_sb_chk_cap", nogc], [extern, "rt_check_no_nul", nogc], [set, rcx, 4], [call, "rt_sb_chk_cap"], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_os_notstr"], [call, "rt_check_no_nul"], [set, rdi, [lea, rdi, 14]], [set, rax, 87], [syscall], [cmp, rax, 0], ['jump-if', eq, "rt_ret_t"], [jump, "rt_ret_nil"]], "os-cold"], ["rt_b_sys_time_ns", nil, [[result, rax], ['may-gc'], [extern, "rt_sb_chk_cap", nogc], [extern, "rt_u64_to_val", gc], [set, rcx, 1], [call, "rt_sb_chk_cap"], [prologue, 3, 16], [set, rdi, 1], [set, rsi, [lea, rbp, -48]], [set, rax, 228], [syscall], [set, rdi, [load64, rbp, -48]], [set, rcx, 1000000000], [mul, rdi, rcx], [set, rdx, [load64, rbp, -40]], [add, rdi, rdx], [call, "rt_u64_to_val"], [epilogue]], "os-cold"], ["rt_b_sys_readdir", nil, [[result, rax], ['may-gc'], [extern, "rt_sb_chk_cap", nogc], [extern, "rt_check_no_nul", nogc], [extern, "rt_str_from_cstr", gc], [set, rcx, 2], [call, "rt_sb_chk_cap"], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_os_notstr"], [prologue, 4, 4120], [call, "rt_check_no_nul"], [set, rdi, [lea, rdi, 14]], [set, rsi, 589824], [set, rdx, 0], [set, rax, 2], [syscall], [cmp, rax, 0], ['jump-if', lt, "rt_b_sys_readdir.fail"], [store64, rbp, -48, rax], [set, r8, rax], [add, r8, 1], ['tls-store', 65520, r8], [label, "rt_b_sys_readdir.outer"], [set, rdi, [load64, rbp, -48]], [set, rsi, [lea, rbp, -4160]], [set, rdx, 4096], [set, rax, 217], [syscall], [cmp, rax, 0], ['jump-if', le, "rt_b_sys_readdir.close"], [store64, rbp, -56, rax], [set, rax, 0], [store64, rbp, -64, rax], [label, "rt_b_sys_readdir.inner"], [set, r8, [load64, rbp, -64]], [set, r9, [load64, rbp, -56]], [cmp, r8, r9], ['jump-if', ge, "rt_b_sys_readdir.outer"], [set, r10, [lea, rbp, -4160]], [add, r10, r8], [set, rcx, [load8, r10, 16]], [set, rdx, [load8, r10, 17]], [shl, rdx, 8], ['or', rcx, rdx], [cmp, rcx, 0], ['jump-if', le, "rt_b_sys_readdir.outer"], [add, r8, rcx], [store64, rbp, -64, r8], [set, rdi, [lea, r10, 19]], [set, rax, [load8, rdi, 0]], [cmp, rax, 46], ['jump-if', ne, "rt_b_sys_readdir.add"], [set, rax, [load8, rdi, 1]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_readdir.inner"], [cmp, rax, 46], ['jump-if', ne, "rt_b_sys_readdir.add"], [set, rax, [load8, rdi, 2]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_readdir.inner"], [label, "rt_b_sys_readdir.add"], [call, "rt_str_from_cstr"], [set, rdi, rax], [set, rsi, [load64, rbp, -40]], [call, "rt_b_cons"], [store64, rbp, -40, rax], [jump, "rt_b_sys_readdir.inner"], [label, "rt_b_sys_readdir.close"], [set, r8, 0], ['tls-store', 65520, r8], [set, rdi, [load64, rbp, -48]], [set, rax, 3], [syscall], [set, rax, [load64, rbp, -40]], [epilogue], [label, "rt_b_sys_readdir.fail"], [set, rax, 7], [epilogue]], "os-cold"], ["rt_os_close_gt2", nil, [[result, rax], [cmp, rdi, 2], ['jump-if', le, "rt_os_close_gt2.ret"], [set, rax, 3], [syscall], [label, "rt_os_close_gt2.ret"], [ret]], "os-cold"], ["rt_os_mmap_buf", nil, [[result, rax], [set, rsi, rdi], [set, rdi, 0], [set, rdx, 3], [set, r10, 34], [set, r8, -1], [set, r9, 0], [set, rax, 9], [syscall], [ret]], "os-cold"], ["rt_os_grow_buf", nil, [[result, rax], [extern, "rt_memcpy_fast", nogc], [prologue, 3, 48], [store64, rbp, -40, rdi], [store64, rbp, -48, rsi], [store64, rbp, -56, rdx], [shl, rdx, 1], [store64, rbp, -72, rdx], [set, rdi, rdx], [cmp, rdi, 0], ['jump-if', le, "rt_os_grow_buf.fail"], [set, rax, [tls, 320]], [cmp, rax, 2], ['jump-if', ne, "rt_os_grow_buf.sbok"], [set, r10, r12], [set, r11, [tls, 408]], [sub, r10, r11], [set, r11, [tls, 336]], [cmp, r10, r11], ['jump-if', ugt, "rt_os_grow_buf.sbfail"], [sub, r11, r10], [cmp, rdi, r11], ['jump-if', ugt, "rt_os_grow_buf.sbfail"], [cmp, rcx, r11], ['jump-if', ugt, "rt_os_grow_buf.sbfail"], [set, rax, rdi], [add, rax, rcx], [cmp, rax, r11], ['jump-if', ugt, "rt_os_grow_buf.sbfail"], [label, "rt_os_grow_buf.sbok"], [set, rsi, rdi], [set, rax, 9], [set, rdi, 0], [set, rdx, 3], [set, r10, 34], [set, r8, -1], [set, r9, 0], [syscall], [cmp, rax, 0], ['jump-if', gt, "rt_os_grow_buf.ok"], [label, "rt_os_grow_buf.fail"], [set, rax, -1], [epilogue], [label, "rt_os_grow_buf.sbfail"], [set, rax, -2], [epilogue], [label, "rt_os_grow_buf.ok"], [store64, rbp, -64, rax], [set, rdi, rax], [set, rsi, [load64, rbp, -40]], [set, rcx, [load64, rbp, -48]], [call, "rt_memcpy_fast"], [set, rdi, [load64, rbp, -40]], [set, rsi, [load64, rbp, -56]], [set, rax, 11], [syscall], [set, rax, [load64, rbp, -64]], [set, rdx, [load64, rbp, -72]], [epilogue]], "os-cold"], ["rt_sexec_try_pfx", nil, [[result, rax], [set, r8, rdx], [set, r9, rdi], [label, "rt_sexec_try_pfx.l1"], [set, rax, [load8, r9, 0]], [cmp, rax, 0], ['jump-if', eq, "rt_sexec_try_pfx.l2"], [store8, r8, 0, rax], [add, r9, 1], [add, r8, 1], [jump, "rt_sexec_try_pfx.l1"], [label, "rt_sexec_try_pfx.l2"], [set, rax, [load8, rsi, 0]], [store8, r8, 0, rax], [cmp, rax, 0], ['jump-if', eq, "rt_sexec_try_pfx.go"], [add, rsi, 1], [add, r8, 1], [jump, "rt_sexec_try_pfx.l2"], [label, "rt_sexec_try_pfx.go"], [set, rdi, rdx], [set, rsi, rcx], [set, rdx, ['sym-val', "rt_cli_envp"]], [set, rax, 59], [syscall], [ret]], "os-cold"], ["rt_b_sys_exec", nil, [[result, rax], ['may-gc'], [extern, "rt_sb_chk_cap", nogc], [extern, "rt_check_no_nul", nogc], [extern, "rt_os_close_gt2", nogc], [extern, "rt_sexec_try_pfx", nogc], [extern, "rt_os_mmap_buf", nogc], [extern, "rt_os_grow_buf", nogc], [extern, "rt_str_from_buf", gc], [set, rcx, 8], [call, "rt_sb_chk_cap"], [set, rax, rsi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_os_notstr"], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 1], ['jump-if', ne, "rt_err_pair"], [prologue, 6, 2712], [store64, rbp, -40, rsi], [set, r8, [lea, rbp, -2768]], [set, r9, 0], [label, "rt_b_sys_exec.avloop"], [set, rax, rdi], ['and', rax, 7], [cmp, rax, 1], ['jump-if', ne, "rt_b_sys_exec.avend"], [cmp, r9, 256], ['jump-if', ge, "rt_prim_oob"], [set, r10, [load64, rdi, 7]], [set, rax, r10], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_os_notstr"], [push, rdi], [push, r8], [push, r9], [set, rdi, r10], [call, "rt_check_no_nul"], [pop, r9], [pop, r8], [pop, rdi], [set, r10, [lea, r10, 14]], [store64x, r8, r9, r10], [add, r9, 1], [set, rdi, [load64, rdi, 15]], [jump, "rt_b_sys_exec.avloop"], [label, "rt_b_sys_exec.avend"], [cmp, rdi, 7], ['jump-if', ne, "rt_err_pair"], [set, r10, 0], [store64x, r8, r9, r10], [set, rdi, [lea, rbp, -64]], [set, rsi, 524288], [set, rax, 293], [syscall], [cmp, rax, 0], ['jump-if', lt, "rt_io_err"], [set, rdi, [lea, rbp, -72]], [set, rsi, 524288], [set, rax, 293], [syscall], [cmp, rax, 0], ['jump-if', lt, "rt_b_sys_exec.err_p1"], [set, rdi, [lea, rbp, -80]], [set, rsi, 524288], [set, rax, 293], [syscall], [cmp, rax, 0], ['jump-if', lt, "rt_b_sys_exec.err_p2"], [set, rax, 57], [syscall], [cmp, rax, 0], ['jump-if', lt, "rt_b_sys_exec.err_p3"], [cmp, rax, 0], ['jump-if', ne, "rt_b_sys_exec.parent"], [set, r8, [lea, rbp, -64]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rsi, 0], [set, rax, 33], [syscall], [set, r8, [lea, rbp, -72]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [set, rsi, 1], [set, rax, 33], [syscall], [set, r8, [lea, rbp, -80]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [set, rsi, 2], [set, rax, 33], [syscall], [set, r8, [lea, rbp, -64]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [call, "rt_os_close_gt2"], [set, r8, [lea, rbp, -64]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [call, "rt_os_close_gt2"], [set, r8, [lea, rbp, -72]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [call, "rt_os_close_gt2"], [set, r8, [lea, rbp, -72]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [call, "rt_os_close_gt2"], [set, r8, [lea, rbp, -80]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [call, "rt_os_close_gt2"], [set, r8, [lea, rbp, -80]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [call, "rt_os_close_gt2"], [set, rax, 0], [store64, rbp, -216, rax], [store64, rbp, -208, rax], [store64, rbp, -200, rax], [store64, rbp, -192, rax], [set, rdi, 13], [set, rsi, [lea, rbp, -216]], [set, rdx, 0], [set, r10, 8], [set, rax, 13], [syscall], [set, rdi, 25], [set, rsi, [lea, rbp, -216]], [set, rdx, 0], [set, r10, 8], [set, rax, 13], [syscall], [set, r8, [load64, rbp, -2768]], [set, r9, 0], [label, "rt_b_sys_exec.slash"], [set, rax, [load8x, r8, r9]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.path"], [cmp, rax, 47], ['jump-if', eq, "rt_b_sys_exec.verbatim"], [add, r9, 1], [cmp, r9, 480], ['jump-if', gt, "rt_b_sys_exec.cdie"], [jump, "rt_b_sys_exec.slash"], [label, "rt_b_sys_exec.verbatim"], [set, rdi, [load64, rbp, -2768]], [set, rsi, [lea, rbp, -2768]], [set, rdx, ['sym-val', "rt_cli_envp"]], [set, rax, 59], [syscall], [jump, "rt_b_sys_exec.cdie"], [label, "rt_b_sys_exec.path"], [cmp, r9, 0], ['jump-if', eq, "rt_b_sys_exec.cdie"], [set, rdi, [sym, "rt_cstr_pfx_usrbin"]], [set, rsi, [load64, rbp, -2768]], [set, rdx, [lea, rbp, -696]], [set, rcx, [lea, rbp, -2768]], [call, "rt_sexec_try_pfx"], [set, rdi, [sym, "rt_cstr_pfx_bin"]], [set, rsi, [load64, rbp, -2768]], [set, rdx, [lea, rbp, -696]], [set, rcx, [lea, rbp, -2768]], [call, "rt_sexec_try_pfx"], [set, rdi, [sym, "rt_cstr_pfx_usrlocbin"]], [set, rsi, [load64, rbp, -2768]], [set, rdx, [lea, rbp, -696]], [set, rcx, [lea, rbp, -2768]], [call, "rt_sexec_try_pfx"], [label, "rt_b_sys_exec.cdie"], [set, r8, [load64, rbp, -2768]], [set, r9, 0], [set, r10, 0], [label, "rt_b_sys_exec.nl"], [set, rax, [load8x, r8, r9]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.nl_done"], [cmp, rax, 47], ['jump-if', ne, "rt_b_sys_exec.nlc"], [set, r10, 1], [label, "rt_b_sys_exec.nlc"], [add, r9, 1], [jump, "rt_b_sys_exec.nl"], [label, "rt_b_sys_exec.nl_done"], [set, rdi, 2], [set, rsi, [sym, "rt_msg_sexec_pre"]], [set, rdx, 26], [set, rax, 1], [syscall], [set, rdi, 2], [set, rsi, r8], [set, rdx, r9], [set, rax, 1], [syscall], [cmp, r10, 0], ['jump-if', eq, "rt_b_sys_exec.hint"], [set, rsi, [sym, "rt_msg_sexec_post2"]], [set, rdx, 2], [jump, "rt_b_sys_exec.dgw"], [label, "rt_b_sys_exec.hint"], [set, rsi, [sym, "rt_msg_sexec_post"]], [set, rdx, 89], [label, "rt_b_sys_exec.dgw"], [set, rdi, 2], [set, rax, 1], [syscall], [set, rdi, 127], [set, rax, 231], [syscall], [label, "rt_b_sys_exec.err_p3"], [set, r8, [lea, rbp, -80]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [set, r8, [lea, rbp, -80]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [label, "rt_b_sys_exec.err_p2"], [set, r8, [lea, rbp, -72]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [set, r8, [lea, rbp, -72]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [label, "rt_b_sys_exec.err_p1"], [set, r8, [lea, rbp, -64]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [set, r8, [lea, rbp, -64]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [jump, "rt_io_err"], [label, "rt_b_sys_exec.parent"], [store64, rbp, -88, rax], [set, r8, [lea, rbp, -64]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [set, r8, [lea, rbp, -72]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [set, r8, [lea, rbp, -80]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [set, r8, [load64, rbp, -40]], [set, r9, [load64, r8, 6]], [store64, rbp, -248, r9], [set, rax, 0], [store64, rbp, -240, rax], [cmp, r9, 0], ['jump-if', le, "rt_b_sys_exec.in_empty"], [set, r10, [lea, rbp, -64]], [set, r11, 1], [set, rdi, [load32x, r10, r11]], [set, rsi, 4], [set, rdx, 2048], [set, rax, 72], [syscall], [set, rax, 1], [store64, rbp, -232, rax], [jump, "rt_b_sys_exec.alloc_io"], [label, "rt_b_sys_exec.in_empty"], [set, r10, [lea, rbp, -64]], [set, r11, 1], [set, rdi, [load32x, r10, r11]], [set, rax, 3], [syscall], [set, rax, 0], [store64, rbp, -232, rax], [label, "rt_b_sys_exec.alloc_io"], [set, rax, 1], [store64, rbp, -152, rax], [store64, rbp, -160, rax], [set, rax, 0], [store64, rbp, -104, rax], [store64, rbp, -112, rax], [store64, rbp, -120, rax], [store64, rbp, -128, rax], [store64, rbp, -136, rax], [store64, rbp, -144, rax], [set, rdi, 65536], [call, "rt_os_mmap_buf"], [cmp, rax, 0], ['jump-if', le, "rt_b_sys_exec.alloc_err"], [store64, rbp, -104, rax], [set, rax, 65536], [store64, rbp, -120, rax], [set, rdi, 65536], [call, "rt_os_mmap_buf"], [cmp, rax, 0], ['jump-if', le, "rt_b_sys_exec.alloc_err"], [store64, rbp, -128, rax], [set, rax, 65536], [store64, rbp, -144, rax], [jump, "rt_b_sys_exec.poll"], [label, "rt_b_sys_exec.alloc_err"], [set, rax, -1], [jump, "rt_b_sys_exec.grow_err"], [label, "rt_b_sys_exec.poll"], [set, rax, [load64, rbp, -152]], [set, rcx, [load64, rbp, -160]], ['or', rax, rcx], [set, rcx, [load64, rbp, -232]], ['or', rax, rcx], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.wait"], [set, r8, [lea, rbp, -224]], [set, rax, [load64, rbp, -152]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.p0_cl"], [set, r10, [lea, rbp, -72]], [set, r9, 0], [set, rax, [load32x, r10, r9]], [store32x, r8, r9, rax], [set, r9, 1], [set, rax, 1], [store32x, r8, r9, rax], [jump, "rt_b_sys_exec.p1_set"], [label, "rt_b_sys_exec.p0_cl"], [set, r9, 0], [set, rax, -1], [store32x, r8, r9, rax], [set, r9, 1], [set, rax, 0], [store32x, r8, r9, rax], [label, "rt_b_sys_exec.p1_set"], [set, rax, [load64, rbp, -160]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.p1_cl"], [set, r10, [lea, rbp, -80]], [set, r9, 0], [set, rax, [load32x, r10, r9]], [set, r9, 2], [store32x, r8, r9, rax], [set, r9, 3], [set, rax, 1], [store32x, r8, r9, rax], [jump, "rt_b_sys_exec.p2_set"], [label, "rt_b_sys_exec.p1_cl"], [set, r9, 2], [set, rax, -1], [store32x, r8, r9, rax], [set, r9, 3], [set, rax, 0], [store32x, r8, r9, rax], [label, "rt_b_sys_exec.p2_set"], [set, rax, [load64, rbp, -232]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.p2_cl"], [set, r10, [lea, rbp, -64]], [set, r9, 1], [set, rax, [load32x, r10, r9]], [set, r9, 4], [store32x, r8, r9, rax], [set, r9, 5], [set, rax, 4], [store32x, r8, r9, rax], [jump, "rt_b_sys_exec.dopoll"], [label, "rt_b_sys_exec.p2_cl"], [set, r9, 4], [set, rax, -1], [store32x, r8, r9, rax], [set, r9, 5], [set, rax, 0], [store32x, r8, r9, rax], [label, "rt_b_sys_exec.dopoll"], [set, rdi, [lea, rbp, -224]], [set, rsi, 3], [set, rdx, -1], [set, rax, 7], [syscall], [cmp, rax, -4], ['jump-if', eq, "rt_b_sys_exec.poll"], [cmp, rax, 0], ['jump-if', lt, "rt_b_sys_exec.pabort"], [set, rax, [load64, rbp, -232]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.chk_out"], [set, r8, [lea, rbp, -224]], [set, r9, 5], [set, rax, [load32x, r8, r9]], [shr, rax, 16], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.chk_out"], [set, rdx, [load64, rbp, -248]], [set, rcx, [load64, rbp, -240]], [sub, rdx, rcx], [cmp, rdx, 0], ['jump-if', le, "rt_b_sys_exec.cl_in"], [set, rsi, [load64, rbp, -40]], [set, rsi, [lea, rsi, 14]], [add, rsi, rcx], [set, r10, [lea, rbp, -64]], [set, r11, 1], [set, rdi, [load32x, r10, r11]], [set, rax, 1], [syscall], [cmp, rax, -4], ['jump-if', eq, "rt_b_sys_exec.chk_out"], [cmp, rax, -11], ['jump-if', eq, "rt_b_sys_exec.chk_out"], [cmp, rax, 0], ['jump-if', le, "rt_b_sys_exec.cl_in"], [set, rcx, [load64, rbp, -240]], [add, rcx, rax], [store64, rbp, -240, rcx], [set, rdx, [load64, rbp, -248]], [cmp, rcx, rdx], ['jump-if', ult, "rt_b_sys_exec.chk_out"], [label, "rt_b_sys_exec.cl_in"], [set, r10, [lea, rbp, -64]], [set, r11, 1], [set, rdi, [load32x, r10, r11]], [set, rax, 3], [syscall], [set, rax, 0], [store64, rbp, -232, rax], [label, "rt_b_sys_exec.chk_out"], [set, rax, [load64, rbp, -152]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.chk_err"], [set, r8, [lea, rbp, -224]], [set, r9, 1], [set, rax, [load32x, r8, r9]], [shr, rax, 16], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.chk_err"], [set, r8, [load64, rbp, -112]], [add, r8, 4096], [set, r9, [load64, rbp, -120]], [cmp, r8, r9], ['jump-if', ule, "rt_b_sys_exec.rd_out"], [set, rdi, [load64, rbp, -104]], [set, rsi, [load64, rbp, -112]], [set, rdx, [load64, rbp, -120]], [set, rcx, [load64, rbp, -144]], [call, "rt_os_grow_buf"], [cmp, rax, 0], ['jump-if', le, "rt_b_sys_exec.grow_err"], [store64, rbp, -104, rax], [store64, rbp, -120, rdx], [label, "rt_b_sys_exec.rd_out"], [set, r8, [lea, rbp, -72]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rsi, [load64, rbp, -104]], [set, r8, [load64, rbp, -112]], [add, rsi, r8], [set, rdx, 4096], [set, rax, 0], [syscall], [cmp, rax, -4], ['jump-if', eq, "rt_b_sys_exec.chk_err"], [cmp, rax, 0], ['jump-if', le, "rt_b_sys_exec.cl_out"], [set, r8, [load64, rbp, -112]], [add, r8, rax], [store64, rbp, -112, r8], [jump, "rt_b_sys_exec.chk_err"], [label, "rt_b_sys_exec.cl_out"], [set, r8, [lea, rbp, -72]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [set, rax, 0], [store64, rbp, -152, rax], [label, "rt_b_sys_exec.chk_err"], [set, rax, [load64, rbp, -160]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.poll"], [set, r8, [lea, rbp, -224]], [set, r9, 3], [set, rax, [load32x, r8, r9]], [shr, rax, 16], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.poll"], [set, r8, [load64, rbp, -136]], [add, r8, 4096], [set, r9, [load64, rbp, -144]], [cmp, r8, r9], ['jump-if', ule, "rt_b_sys_exec.rd_err"], [set, rdi, [load64, rbp, -128]], [set, rsi, [load64, rbp, -136]], [set, rdx, [load64, rbp, -144]], [set, rcx, [load64, rbp, -120]], [call, "rt_os_grow_buf"], [cmp, rax, 0], ['jump-if', le, "rt_b_sys_exec.grow_err"], [store64, rbp, -128, rax], [store64, rbp, -144, rdx], [label, "rt_b_sys_exec.rd_err"], [set, r8, [lea, rbp, -80]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rsi, [load64, rbp, -128]], [set, r8, [load64, rbp, -136]], [add, rsi, r8], [set, rdx, 4096], [set, rax, 0], [syscall], [cmp, rax, -4], ['jump-if', eq, "rt_b_sys_exec.poll"], [cmp, rax, 0], ['jump-if', le, "rt_b_sys_exec.cl_err"], [set, r8, [load64, rbp, -136]], [add, r8, rax], [store64, rbp, -136, r8], [jump, "rt_b_sys_exec.poll"], [label, "rt_b_sys_exec.cl_err"], [set, r8, [lea, rbp, -80]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [set, rax, 0], [store64, rbp, -160, rax], [jump, "rt_b_sys_exec.poll"], [label, "rt_b_sys_exec.grow_err"], [store64, rbp, -168, rax], [set, rax, [load64, rbp, -232]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.c1"], [set, r8, [lea, rbp, -64]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [label, "rt_b_sys_exec.c1"], [set, rax, [load64, rbp, -152]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.c2"], [set, r8, [lea, rbp, -72]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [label, "rt_b_sys_exec.c2"], [set, rax, [load64, rbp, -160]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.kill"], [set, r8, [lea, rbp, -80]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [label, "rt_b_sys_exec.kill"], [set, rdi, [load64, rbp, -88]], [set, rsi, 9], [set, rax, 62], [syscall], [label, "rt_b_sys_exec.w4"], [set, rdi, [load64, rbp, -88]], [set, rsi, [lea, rbp, -96]], [set, rdx, 0], [set, r10, 0], [set, rax, 61], [syscall], [cmp, rax, -4], ['jump-if', eq, "rt_b_sys_exec.w4"], [set, rdi, [load64, rbp, -104]], [cmp, rdi, 0], ['jump-if', eq, "rt_b_sys_exec.u1"], [set, rsi, [load64, rbp, -120]], [set, rax, 11], [syscall], [label, "rt_b_sys_exec.u1"], [set, rdi, [load64, rbp, -128]], [cmp, rdi, 0], ['jump-if', eq, "rt_b_sys_exec.u2"], [set, rsi, [load64, rbp, -144]], [set, rax, 11], [syscall], [label, "rt_b_sys_exec.u2"], [set, rax, [load64, rbp, -168]], [cmp, rax, -2], ['jump-if', eq, "rt_sandbox_mem_err"], [jump, "rt_io_err"], [label, "rt_b_sys_exec.pabort"], [set, rax, [load64, rbp, -232]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.pa0"], [set, r8, [lea, rbp, -64]], [set, r9, 1], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [label, "rt_b_sys_exec.pa0"], [set, rax, [load64, rbp, -152]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.pa2"], [set, r8, [lea, rbp, -72]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [label, "rt_b_sys_exec.pa2"], [set, rax, [load64, rbp, -160]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.wait"], [set, r8, [lea, rbp, -80]], [set, r9, 0], [set, rdi, [load32x, r8, r9]], [set, rax, 3], [syscall], [label, "rt_b_sys_exec.wait"], [set, rax, 0], [store64, rbp, -96, rax], [label, "rt_b_sys_exec.sexec_w4"], [set, rdi, [load64, rbp, -88]], [set, rsi, [lea, rbp, -96]], [set, rdx, 0], [set, r10, 0], [set, rax, 61], [syscall], [cmp, rax, -4], ['jump-if', eq, "rt_b_sys_exec.sexec_w4"], [set, r8, [lea, rbp, -96]], [set, r9, 0], [set, rax, [load32x, r8, r9]], [set, rcx, rax], ['and', rcx, 127], [cmp, rcx, 0], ['jump-if', ne, "rt_b_sys_exec.sig"], [shr, rax, 8], ['and', rax, 255], [jump, "rt_b_sys_exec.rcok"], [label, "rt_b_sys_exec.sig"], [set, rax, rcx], [neg, rax], [label, "rt_b_sys_exec.rcok"], [store64, rbp, -168, rax], [set, rax, [tls, 504]], [cmp, rax, 0], ['jump-if', eq, "rt_b_sys_exec.stkok"], [add, rax, 512], [cmp, rsp, rax], ['jump-if', ule, "rt_b_sys_exec.fin_stk"], [label, "rt_b_sys_exec.stkok"], [set, r8, [load64, rbp, -112]], [cmp, r8, 536870880], ['jump-if', ugt, "rt_b_sys_exec.fin_oob"], [set, r9, [load64, rbp, -136]], [cmp, r9, 536870880], ['jump-if', ugt, "rt_b_sys_exec.fin_oob"], [set, rax, [tls, 320]], [cmp, rax, 2], ['jump-if', ne, "rt_b_sys_exec.mkstrs"], [add, r8, r9], [add, r8, 256], [set, r10, r12], [set, r11, [tls, 408]], [sub, r10, r11], [set, r11, [tls, 336]], [cmp, r10, r11], ['jump-if', ugt, "rt_b_sys_exec.fin_oom"], [sub, r11, r10], [cmp, r8, r11], ['jump-if', ule, "rt_b_sys_exec.mkstrs"], [label, "rt_b_sys_exec.fin_oom"], [set, r8, [sym, "rt_sandbox_mem_err"]], [jump, "rt_b_sys_exec.fin_unmap"], [label, "rt_b_sys_exec.fin_stk"], [set, r8, [sym, "rt_sb_stack_err"]], [jump, "rt_b_sys_exec.fin_unmap"], [label, "rt_b_sys_exec.fin_oob"], [set, r8, [sym, "rt_prim_oob"]], [label, "rt_b_sys_exec.fin_unmap"], [store64, rbp, -168, r8], [set, rdi, [load64, rbp, -104]], [set, rsi, [load64, rbp, -120]], [set, rax, 11], [syscall], [set, rdi, [load64, rbp, -128]], [set, rsi, [load64, rbp, -144]], [set, rax, 11], [syscall], [set, r11, [load64, rbp, -168]], ['jump-r', r11, fatal], [label, "rt_b_sys_exec.mkstrs"], [set, rax, [load64, rbp, -136]], [cmp, rax, 0], ['jump-if', ne, "rt_b_sys_exec.m_out"], [set, rdi, [load64, rbp, -128]], [set, rsi, [load64, rbp, -144]], [set, rax, 11], [syscall], [set, rax, 0], [store64, rbp, -128, rax], [store64, rbp, -144, rax], [label, "rt_b_sys_exec.m_out"], [set, rdi, [load64, rbp, -104]], ['tls-store', 88, rdi], [set, r8, [load64, rbp, -120]], ['tls-store', 312, r8], [set, rsi, [load64, rbp, -112]], [call, "rt_str_from_buf"], [store64, rbp, -48, rax], [set, r8, 0], ['tls-store', 88, r8], ['tls-store', 312, r8], [set, rdi, [load64, rbp, -104]], [set, rsi, [load64, rbp, -120]], [set, rax, 11], [syscall], [set, rdi, [load64, rbp, -128]], [cmp, rdi, 0], ['jump-if', ne, "rt_b_sys_exec.m_err"], [set, rax, ['sym-val', "rt_val_empty_str"]], [store64, rbp, -56, rax], [jump, "rt_b_sys_exec.m_done"], [label, "rt_b_sys_exec.m_err"], ['tls-store', 88, rdi], [set, r8, [load64, rbp, -144]], ['tls-store', 312, r8], [set, rsi, [load64, rbp, -136]], [call, "rt_str_from_buf"], [store64, rbp, -56, rax], [set, r8, 0], ['tls-store', 88, r8], ['tls-store', 312, r8], [set, rdi, [load64, rbp, -128]], [set, rsi, [load64, rbp, -144]], [set, rax, 11], [syscall], [label, "rt_b_sys_exec.m_done"], [set, rdi, [load64, rbp, -56]], [set, rsi, 7], [call, "rt_b_cons"], [set, rdi, [load64, rbp, -48]], [set, rsi, rax], [call, "rt_b_cons"], [set, rdi, [load64, rbp, -168]], [shl, rdi, 3], [set, rsi, rax], [call, "rt_b_cons"], [epilogue]], "os-cold"], ["rt_b_unix_write_bounded", nil, [[result, rax], [extern, "rt_ux_sb_chk", nogc], [extern, "rt_ux_fd_pin", nogc], [extern, "rt_ux_now_ns", nogc], [extern, "rt_ux_time_left", nogc], [extern, "rt_ux_poll_with_timeout", nogc], [extern, "rt_ux_release_line", nogc], [call, "rt_ux_sb_chk"], [set, rax, rdi], ['or', rax, rdx], [test, rax, 7], ['jump-if', ne, "rt_ux_notnum"], [set, rax, rsi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_os_notstr"], [sar, rdi, 3], [sar, rdx, 3], [cmp, rdx, 1], ['jump-if', lt, "rt_prim_oob"], [cmp, rdx, 60000], ['jump-if', gt, "rt_prim_oob"], [mul, rdx, 1000000], [prologue, 3, 72], [store64, rbp, -80, rdx], [call, "rt_ux_fd_pin"], [cmp, rax, 0], ['jump-if', lt, "rt_b_unix_write_bounded.nil"], [store64, rbp, -40, rax], [set, r8, 17179869184], ['or', r8, rax], [store64, rbp, -88, r8], [set, rdx, [load64, rsi, 6]], [store64, rbp, -64, rdx], [set, rsi, [lea, rsi, 14]], [store64, rbp, -48, rsi], [call, "rt_ux_now_ns"], [cmp, rax, 0], ['jump-if', lt, "rt_b_unix_write_bounded.close"], [set, rdx, [load64, rbp, -80]], [add, rax, rdx], ['jump-if', ovf, "rt_b_unix_write_bounded.close"], [store64, rbp, -80, rax], [label, "rt_b_unix_write_bounded.loop"], [call, "rt_ux_time_left"], [cmp, rax, 0], ['jump-if', le, "rt_b_unix_write_bounded.close"], [set, rdx, [load64, rbp, -64]], [cmp, rdx, 0], ['jump-if', eq, "rt_b_unix_write_bounded.ok"], [set, rdi, [load64, rbp, -40]], [set, rsi, [load64, rbp, -48]], [set, r10, 16448], [set, r8, 0], [set, r9, 0], [set, rax, 44], [syscall], [cmp, rax, -4], ['jump-if', eq, "rt_b_unix_write_bounded.loop"], [cmp, rax, -11], ['jump-if', eq, "rt_b_unix_write_bounded.poll"], [cmp, rax, 0], ['jump-if', le, "rt_b_unix_write_bounded.close"], [set, rcx, [load64, rbp, -48]], [add, rcx, rax], [store64, rbp, -48, rcx], [set, rdx, [load64, rbp, -64]], [sub, rdx, rax], [store64, rbp, -64, rdx], ['jump-if', eq, "rt_b_unix_write_bounded.ok"], [jump, "rt_b_unix_write_bounded.loop"], [label, "rt_b_unix_write_bounded.poll"], [call, "rt_ux_time_left"], [cmp, rax, 0], ['jump-if', le, "rt_b_unix_write_bounded.close"], [call, "rt_ux_poll_with_timeout"], [cmp, rax, -4], ['jump-if', eq, "rt_b_unix_write_bounded.loop"], [cmp, rax, 0], ['jump-if', gt, "rt_b_unix_write_bounded.loop"], [label, "rt_b_unix_write_bounded.close"], [call, "rt_ux_release_line"], [label, "rt_b_unix_write_bounded.nil"], [set, rax, 7], [epilogue], [label, "rt_b_unix_write_bounded.ok"], [call, "rt_ux_release_line"], [set, rax, ['sym-val', "rt_val_t"]], [epilogue]], "ux-write-bounded"], ["rt_b_unix_write", nil, [[result, rax], [extern, "rt_ux_sb_chk", nogc], [extern, "rt_ux_fd_pin", nogc], [call, "rt_ux_sb_chk"], [test, rdi, 7], ['jump-if', ne, "rt_ux_notnum"], [set, rax, rsi], ['and', rax, 7], [cmp, rax, 2], ['jump-if', ne, "rt_os_notstr"], [sar, rdi, 3], [call, "rt_ux_fd_pin"], [cmp, rax, 0], ['jump-if', lt, "rt_ret_nil"], [set, rdi, rax], [set, rdx, [load64, rsi, 6]], [set, rsi, [lea, rsi, 14]], [label, "rt_b_unix_write.loop"], [cmp, rdx, 0], ['jump-if', le, "rt_b_unix_write.ok"], [set, r10, 16384], [set, r8, 0], [set, r9, 0], [set, rax, 44], [syscall], [cmp, rax, -4], ['jump-if', eq, "rt_b_unix_write.loop"], [cmp, rax, 0], ['jump-if', le, "rt_b_unix_write.failed"], [add, rsi, rax], [sub, rdx, rax], [jump, "rt_b_unix_write.loop"], [label, "rt_b_unix_write.ok"], [set, rax, 3], [syscall], [jump, "rt_ret_t"], [label, "rt_b_unix_write.failed"], [set, rax, 3], [syscall], [jump, "rt_ret_nil"]], "ux-write-close"], ["rt_b_unix_close", nil, [[result, rax], [extern, "rt_ux_sb_chk", nogc], [extern, "rt_ux_fd_remove", nogc], [call, "rt_ux_sb_chk"], [test, rdi, 7], ['jump-if', ne, "rt_ux_notnum"], [sar, rdi, 3], [call, "rt_ux_fd_remove"], [cmp, rax, 0], ['jump-if', lt, "rt_ret_nil"], [set, rdi, rax], [set, rax, 3], [syscall], [jump, "rt_ret_t"]], "ux-write-close"], ["rt_el_scan", nil, [['caller-frame', -224, -88], [extern, "ry_ent", nogc], [extern, "rt_sandbox_tick", nogc], [set, rsi, [load64, rdi, 6]], [set, rdi, [lea, rdi, 14]], [add, rsi, rdi], [set, r11, 0], [label, "rt_el_scan.ws"], [cmp, rdi, rsi], ['jump-if', uge, "rt_el_scan.fail"], [set, rax, [load8, rdi, 0]], [cmp, rax, 32], ['jump-if', eq, "rt_el_scan.wsn"], [cmp, rax, 10], ['jump-if', eq, "rt_el_scan.wsn"], [cmp, rax, 9], ['jump-if', eq, "rt_el_scan.wsn"], [cmp, rax, 13], ['jump-if', ne, "rt_el_scan.sign"], [label, "rt_el_scan.wsn"], [add, rdi, 1], [jump, "rt_el_scan.ws"], [label, "rt_el_scan.sign"], [cmp, rax, 45], ['jump-if', ne, "rt_el_scan.plus"], [set, r11, 1], [add, rdi, 1], [jump, "rt_el_scan.dig0"], [label, "rt_el_scan.plus"], [cmp, rax, 43], ['jump-if', ne, "rt_el_scan.dig0"], [add, rdi, 1], [label, "rt_el_scan.dig0"], [store64, rbp, -88, r11], [set, r8, 0], [set, r9, 0], [set, r10, 0], [set, rcx, 0], [set, r11, 0], [label, "rt_el_scan.il"], [call, "rt_sandbox_tick"], [cmp, rdi, rsi], ['jump-if', uge, "rt_el_scan.exp0"], [set, rax, [load8, rdi, 0]], [sub, rax, 48], [cmp, rax, 9], ['jump-if', ugt, "rt_el_scan.dot"], [call, "rt_el_scan.dg"], [add, rdi, 1], [jump, "rt_el_scan.il"], [label, "rt_el_scan.dot"], [set, rax, [load8, rdi, 0]], [cmp, rax, 46], ['jump-if', ne, "rt_el_scan.exp0"], [add, rdi, 1], [label, "rt_el_scan.fl"], [call, "rt_sandbox_tick"], [cmp, rdi, rsi], ['jump-if', uge, "rt_el_scan.exp0"], [set, rax, [load8, rdi, 0]], [sub, rax, 48], [cmp, rax, 9], ['jump-if', ugt, "rt_el_scan.exp0"], [add, rcx, 1], [call, "rt_el_scan.dg"], [add, rdi, 1], [jump, "rt_el_scan.fl"], [label, "rt_el_scan.exp0"], [set, rdx, 0], [cmp, rdi, rsi], ['jump-if', uge, "rt_el_scan.expdone"], [set, rax, [load8, rdi, 0]], [cmp, rax, 101], ['jump-if', eq, "rt_el_scan.expgo"], [cmp, rax, 69], ['jump-if', ne, "rt_el_scan.expdone"], [label, "rt_el_scan.expgo"], [add, rdi, 1], [set, r9, 0], [cmp, rdi, rsi], ['jump-if', uge, "rt_el_scan.expdone"], [set, rax, [load8, rdi, 0]], [cmp, rax, 45], ['jump-if', ne, "rt_el_scan.ep"], [set, r9, 1], [add, rdi, 1], [jump, "rt_el_scan.el"], [label, "rt_el_scan.ep"], [cmp, rax, 43], ['jump-if', ne, "rt_el_scan.el"], [add, rdi, 1], [label, "rt_el_scan.el"], [cmp, rdi, rsi], ['jump-if', uge, "rt_el_scan.exd"], [set, rax, [load8, rdi, 0]], [sub, rax, 48], [cmp, rax, 9], ['jump-if', ugt, "rt_el_scan.exd"], [cmp, rdx, 1000000], ['jump-if', gt, "rt_el_scan.fail"], [mul, rdx, 10], [add, rdx, rax], [add, rdi, 1], [jump, "rt_el_scan.el"], [label, "rt_el_scan.exd"], [test, r9, r9], ['jump-if', eq, "rt_el_scan.expdone"], [neg, rdx], [label, "rt_el_scan.expdone"], [sub, rdx, rcx], [add, rdx, r10], [test, r8, r8], ['jump-if', eq, "rt_el_scan.fail"], [cmp, rdx, 308], ['jump-if', gt, "rt_el_scan.inf"], [cmp, rdx, -342], ['jump-if', lt, "rt_el_scan.zero"], [set, rcx, rdx], [set, rdi, r8], [store64, rbp, -96, r11], [store64, rbp, -104, rcx], [store64, rbp, -112, rdi], [call, "rt_el_scan.core"], [cmp, rax, -1], ['jump-if', eq, "rt_el_scan.fail"], [set, rdx, [load64, rbp, -96]], [test, rdx, rdx], ['jump-if', eq, "rt_el_scan.sapply"], [store64, rbp, -120, rax], [set, rdi, [load64, rbp, -112]], [add, rdi, 1], [set, rcx, [load64, rbp, -104]], [call, "rt_el_scan.core"], [set, rdx, [load64, rbp, -120]], [cmp, rax, rdx], ['jump-if', ne, "rt_el_scan.fail"], [label, "rt_el_scan.sapply"], [set, rdx, [load64, rbp, -88]], [test, rdx, rdx], ['jump-if', eq, "rt_el_scan.ret"], [set, rdx, -9223372036854775808], ['or', rax, rdx], [label, "rt_el_scan.ret"], [ret], [label, "rt_el_scan.inf"], [set, rax, 9218868437227405312], [jump, "rt_el_scan.sapply"], [label, "rt_el_scan.zero"], [set, rax, 0], [jump, "rt_el_scan.sapply"], [label, "rt_el_scan.fail"], [set, rax, -1], [ret], [label, "rt_el_scan.dg"], [test, r9, r9], ['jump-if', ne, "rt_el_scan.dg1"], [test, rax, rax], ['jump-if', eq, "rt_el_scan.dgr"], [label, "rt_el_scan.dg1"], [cmp, r9, 19], ['jump-if', uge, "rt_el_scan.dgd"], [mul, r8, 10], [add, r8, rax], [add, r9, 1], [ret], [label, "rt_el_scan.dgd"], [add, r10, 1], [test, rax, rax], ['jump-if', eq, "rt_el_scan.dgr"], [set, r11, 1], [label, "rt_el_scan.dgr"], [ret], [label, "rt_el_scan.core"], [set, rax, rdi], [set, r10, 0], [set, rdx, rax], [shr, rdx, 32], [test, rdx, rdx], ['jump-if', ne, "rt_el_scan.ec1"], [shl, rax, 32], [add, r10, 32], [label, "rt_el_scan.ec1"], [set, rdx, rax], [shr, rdx, 48], [test, rdx, rdx], ['jump-if', ne, "rt_el_scan.ec2"], [shl, rax, 16], [add, r10, 16], [label, "rt_el_scan.ec2"], [set, rdx, rax], [shr, rdx, 56], [test, rdx, rdx], ['jump-if', ne, "rt_el_scan.ec3"], [shl, rax, 8], [add, r10, 8], [label, "rt_el_scan.ec3"], [set, rdx, rax], [shr, rdx, 60], [test, rdx, rdx], ['jump-if', ne, "rt_el_scan.ec4"], [shl, rax, 4], [add, r10, 4], [label, "rt_el_scan.ec4"], [set, rdx, rax], [shr, rdx, 62], [test, rdx, rdx], ['jump-if', ne, "rt_el_scan.ec5"], [shl, rax, 2], [add, r10, 2], [label, "rt_el_scan.ec5"], [set, rdx, rax], [shr, rdx, 63], [test, rdx, rdx], ['jump-if', ne, "rt_el_scan.ec6"], [shl, rax, 1], [add, r10, 1], [label, "rt_el_scan.ec6"], [store64, rbp, -128, rax], [test, rcx, rcx], ['jump-if', sign, "rt_el_scan.ec_neg"], [set, rdx, rcx], [mul, rdx, 1217359], [shr, rdx, 19], [add, rdx, 1], [add, rdx, rcx], [sub, rdx, r10], [add, rdx, 10], [store64, rbp, -144, rdx], [set, rdx, 0], [set, r11, [lea, rbp, -224]], [call, "ry_ent"], [jump, "rt_el_scan.ec_have"], [label, "rt_el_scan.ec_neg"], [neg, rcx], [set, rdx, rcx], [mul, rdx, 1217359], [shr, rdx, 19], [add, rdx, 1], [set, rax, 11], [sub, rax, r10], [sub, rax, rcx], [sub, rax, rdx], [store64, rbp, -144, rax], [set, rdx, 1], [set, r11, [lea, rbp, -224]], [call, "ry_ent"], [label, "rt_el_scan.ec_have"], [set, r8, [load64, rsi, 0]], [set, r9, [load64, rsi, 8]], [set, r11, r8], [shr, r11, 61], [shl, r9, 3], ['or', r9, r11], [shl, r8, 3], [set, rdi, [load64, rbp, -128]], [set, rax, rdi], ['mul-wide', r9], [set, r10, rax], [set, r11, rdx], [set, rax, rdi], ['mul-wide', r8], [set, r8, 0], [add, r10, rdx], [adc, r11, r8], [set, rax, r11], ['and', rax, 511], [cmp, rax, 511], ['jump-if', ne, "rt_el_scan.ec_c0"], [cmp, r10, -16], ['jump-if', uge, "rt_el_scan.ec_fail"], [label, "rt_el_scan.ec_c0"], [test, rax, rax], ['jump-if', ne, "rt_el_scan.ec_c1"], [cmp, r10, 16], ['jump-if', ult, "rt_el_scan.ec_fail"], [label, "rt_el_scan.ec_c1"], [set, rdx, r11], [shr, rdx, 63], [set, r8, [load64, rbp, -144]], [add, r8, rdx], [add, r8, 1075], [cmp, r8, 0], ['jump-if', le, "rt_el_scan.ec_sub"], [set, rcx, rdx], [add, rcx, 9], [set, rax, r11], ['shr-cl', rax], [set, rcx, rax], ['and', rcx, 1], [add, rax, rcx], [shr, rax, 1], [set, rcx, rax], [shr, rcx, 53], [test, rcx, rcx], ['jump-if', eq, "rt_el_scan.ec_nov"], [shr, rax, 1], [add, r8, 1], [label, "rt_el_scan.ec_nov"], [cmp, r8, 2047], ['jump-if', ge, "rt_el_scan.ec_inf"], [set, rdx, 4503599627370495], ['and', rax, rdx], [shl, r8, 52], ['or', rax, r8], [ret], [label, "rt_el_scan.ec_sub"], [set, rcx, 2], [sub, rcx, r8], [cmp, rcx, 54], ['jump-if', ugt, "rt_el_scan.ec_fail"], [set, r9, rcx], [add, rcx, 9], [set, rax, 1], ['shl-cl', rax], [sub, rax, 1], [set, rsi, r11], ['and', rsi, rax], [cmp, rsi, rax], ['jump-if', ne, "rt_el_scan.ec_s1"], [cmp, r10, -16], ['jump-if', uge, "rt_el_scan.ec_fail"], [label, "rt_el_scan.ec_s1"], [test, rsi, rsi], ['jump-if', ne, "rt_el_scan.ec_s2"], [cmp, r10, 16], ['jump-if', ult, "rt_el_scan.ec_fail"], [label, "rt_el_scan.ec_s2"], [set, rcx, r9], [add, rcx, 8], [add, rcx, rdx], [set, rax, r11], ['shr-cl', rax], [set, rcx, rax], ['and', rcx, 1], [add, rax, rcx], [shr, rax, 1], [ret], [label, "rt_el_scan.ec_inf"], [set, rax, 9218868437227405312], [ret], [label, "rt_el_scan.ec_fail"], [set, rax, -1], [ret]], "f64-el"], ["rt_ryu", nil, [['caller-frame', -464, -160], [extern, "ry_ent", nogc], [store64, rbp, -280, r8], [set, rax, rdi], [shr, rax, 52], [set, rcx, rdi], [set, rdx, 4503599627370495], ['and', rcx, rdx], [test, rax, rax], ['jump-if', ne, "rt_ryu.norm"], [set, r9, rcx], [set, r10, -1076], [jump, "rt_ryu.dec2"], [label, "rt_ryu.norm"], [set, r9, rcx], [set, rdx, 4503599627370496], ['or', r9, rdx], [set, r10, [lea, rax, -1077]], [label, "rt_ryu.dec2"], [set, r11, 1], [test, rcx, rcx], ['jump-if', ne, "rt_ryu.mm"], [cmp, rax, 1], ['jump-if', ule, "rt_ryu.mm"], [set, r11, 0], [label, "rt_ryu.mm"], [store64, rbp, -160, r9], [store64, rbp, -168, r10], [store64, rbp, -176, r11], [set, rax, r9], ['and', rax, 1], ['xor', rax, 1], [store64, rbp, -184, rax], [set, rax, 0], [store64, rbp, -216, rax], [store64, rbp, -224, rax], [set, rax, [load64, rbp, -168]], [test, rax, rax], ['jump-if', sign, "rt_ryu.neg"], [set, rcx, rax], [mul, rcx, 78913], [shr, rcx, 18], [cmp, rax, 3], ['jump-if', ule, "rt_ryu.p1"], [sub, rcx, 1], [label, "rt_ryu.p1"], [store64, rbp, -232, rcx], [store64, rbp, -264, rcx], [set, rdx, rcx], [mul, rdx, 1217359], [shr, rdx, 19], [add, rdx, 125], [sub, rdx, rax], [add, rdx, rcx], [sub, rdx, 64], [store64, rbp, -272, rdx], [set, rdx, 1], [set, r11, [lea, rbp, -464]], [call, "ry_ent"], [call, "rt_ryu.ms3"], [set, rcx, [load64, rbp, -264]], [cmp, rcx, 21], ['jump-if', ugt, "rt_ryu.digits"], [set, rax, [load64, rbp, -160]], [shl, rax, 2], [store64, rbp, -288, rax], [set, rdx, 0], [set, r9, 5], ['div', r9], [test, rdx, rdx], ['jump-if', ne, "rt_ryu.p_nz"], [set, rdi, [load64, rbp, -288]], [set, rsi, rcx], [call, "rt_ryu.mp5"], [store64, rbp, -224, rax], [jump, "rt_ryu.digits"], [label, "rt_ryu.p_nz"], [set, rax, [load64, rbp, -184]], [test, rax, rax], ['jump-if', eq, "rt_ryu.p_nacc"], [set, rdi, [load64, rbp, -288]], [sub, rdi, 1], [set, rax, [load64, rbp, -176]], [sub, rdi, rax], [set, rsi, [load64, rbp, -264]], [call, "rt_ryu.mp5"], [store64, rbp, -216, rax], [jump, "rt_ryu.digits"], [label, "rt_ryu.p_nacc"], [set, rdi, [load64, rbp, -288]], [add, rdi, 2], [set, rsi, [load64, rbp, -264]], [call, "rt_ryu.mp5"], [set, rcx, [load64, rbp, -200]], [sub, rcx, rax], [store64, rbp, -200, rcx], [jump, "rt_ryu.digits"], [label, "rt_ryu.neg"], [neg, rax], [set, rcx, rax], [mul, rcx, 732923], [shr, rcx, 20], [cmp, rax, 1], ['jump-if', ule, "rt_ryu.n1"], [sub, rcx, 1], [label, "rt_ryu.n1"], [set, rdx, rcx], [sub, rdx, rax], [store64, rbp, -232, rdx], [store64, rbp, -264, rcx], [set, rdx, rax], [sub, rdx, rcx], [set, rsi, rdx], [mul, rsi, 1217359], [shr, rsi, 19], [set, rax, rcx], [sub, rax, rsi], [add, rax, 124], [sub, rax, 64], [store64, rbp, -272, rax], [set, rcx, rdx], [set, rdx, 0], [set, r11, [lea, rbp, -464]], [call, "ry_ent"], [call, "rt_ryu.ms3"], [set, rcx, [load64, rbp, -264]], [cmp, rcx, 1], ['jump-if', ugt, "rt_ryu.n_big"], [set, rax, 1], [store64, rbp, -224, rax], [set, rax, [load64, rbp, -184]], [test, rax, rax], ['jump-if', eq, "rt_ryu.n_nacc"], [set, rax, [load64, rbp, -176]], [store64, rbp, -216, rax], [jump, "rt_ryu.digits"], [label, "rt_ryu.n_nacc"], [set, rax, [load64, rbp, -200]], [sub, rax, 1], [store64, rbp, -200, rax], [jump, "rt_ryu.digits"], [label, "rt_ryu.n_big"], [cmp, rcx, 63], ['jump-if', uge, "rt_ryu.digits"], [set, rax, [load64, rbp, -160]], [shl, rax, 2], [set, rdx, 1], ['shl-cl', rdx], [sub, rdx, 1], ['and', rax, rdx], [test, rax, rax], ['jump-if', ne, "rt_ryu.digits"], [set, rax, 1], [store64, rbp, -224, rax], [label, "rt_ryu.digits"], [set, rsi, [load64, rbp, -192]], [set, rdi, [load64, rbp, -200]], [set, rcx, [load64, rbp, -208]], [set, r8, 0], [set, r10, 0], [set, rax, [load64, rbp, -216]], [set, rdx, [load64, rbp, -224]], ['or', rax, rdx], ['jump-if', ne, "rt_ryu.general"], [set, rax, rdi], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [set, r11, rax], [set, rax, rcx], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [cmp, r11, rax], ['jump-if', ule, "rt_ryu.c10"], [set, rax, rsi], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [mul3, rdx, rax, 100], [set, r10, rsi], [sub, r10, rdx], [cmp, r10, 50], ['jump-if', ult, "rt_ryu.c_r0"], [set, r10, 1], [jump, "rt_ryu.c_r1"], [label, "rt_ryu.c_r0"], [set, r10, 0], [label, "rt_ryu.c_r1"], [set, rsi, rax], [set, rdi, r11], [set, rax, rcx], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [set, rcx, rax], [add, r8, 2], [label, "rt_ryu.c10"], [set, rax, rdi], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [set, r11, rax], [set, rax, rcx], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [cmp, r11, rax], ['jump-if', ule, "rt_ryu.cdone"], [set, rdi, r11], [set, rcx, rax], [set, rax, rsi], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [mul3, rdx, rax, 10], [set, r10, rsi], [sub, r10, rdx], [cmp, r10, 5], ['jump-if', ult, "rt_ryu.c_a0"], [set, r10, 1], [jump, "rt_ryu.c_a1"], [label, "rt_ryu.c_a0"], [set, r10, 0], [label, "rt_ryu.c_a1"], [set, rsi, rax], [add, r8, 1], [jump, "rt_ryu.c10"], [label, "rt_ryu.cdone"], [set, rax, rsi], [cmp, rsi, rcx], ['jump-if', eq, "rt_ryu.c_inc"], [test, r10, r10], ['jump-if', eq, "rt_ryu.cfin"], [label, "rt_ryu.c_inc"], [add, rax, 1], [label, "rt_ryu.cfin"], [store64, rbp, -256, rax], [store64, rbp, -240, r8], [jump, "rt_ryu.emit"], [label, "rt_ryu.general"], [set, r10, 0], [label, "rt_ryu.g1"], [set, rax, rdi], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [set, r11, rax], [set, rax, rcx], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [cmp, r11, rax], ['jump-if', ule, "rt_ryu.g2"], [mul3, rdx, rax, 10], [set, r9, rcx], [sub, r9, rdx], [test, r9, r9], ['jump-if', eq, "rt_ryu.g1a"], [set, rdx, 0], [store64, rbp, -216, rdx], [label, "rt_ryu.g1a"], [test, r10, r10], ['jump-if', eq, "rt_ryu.g1b"], [set, rdx, 0], [store64, rbp, -224, rdx], [label, "rt_ryu.g1b"], [set, rdi, r11], [set, rcx, rax], [set, rax, rsi], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [mul3, rdx, rax, 10], [set, r10, rsi], [sub, r10, rdx], [set, rsi, rax], [add, r8, 1], [jump, "rt_ryu.g1"], [label, "rt_ryu.g2"], [set, rax, [load64, rbp, -216]], [test, rax, rax], ['jump-if', eq, "rt_ryu.g3"], [label, "rt_ryu.g2l"], [set, rax, rcx], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [mul3, rdx, rax, 10], [set, r9, rcx], [sub, r9, rdx], [test, r9, r9], ['jump-if', ne, "rt_ryu.g3"], [test, r10, r10], ['jump-if', eq, "rt_ryu.g2a"], [set, rdx, 0], [store64, rbp, -224, rdx], [label, "rt_ryu.g2a"], [set, rcx, rax], [set, rax, rdi], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [set, rdi, rax], [set, rax, rsi], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [mul3, rdx, rax, 10], [set, r10, rsi], [sub, r10, rdx], [set, rsi, rax], [add, r8, 1], [jump, "rt_ryu.g2l"], [label, "rt_ryu.g3"], [set, rax, [load64, rbp, -224]], [test, rax, rax], ['jump-if', eq, "rt_ryu.g4"], [cmp, r10, 5], ['jump-if', ne, "rt_ryu.g4"], [set, rax, rsi], ['and', rax, 1], [test, rax, rax], ['jump-if', ne, "rt_ryu.g4"], [set, r10, 4], [label, "rt_ryu.g4"], [set, rax, rsi], [cmp, rsi, rcx], ['jump-if', ne, "rt_ryu.g5"], [set, rdx, [load64, rbp, -184]], [test, rdx, rdx], ['jump-if', eq, "rt_ryu.ginc"], [set, rdx, [load64, rbp, -216]], [test, rdx, rdx], ['jump-if', eq, "rt_ryu.ginc"], [label, "rt_ryu.g5"], [cmp, r10, 5], ['jump-if', ult, "rt_ryu.gfin"], [label, "rt_ryu.ginc"], [add, rax, 1], [label, "rt_ryu.gfin"], [store64, rbp, -256, rax], [store64, rbp, -240, r8], [label, "rt_ryu.emit"], [set, rax, [load64, rbp, -256]], [call, "rt_ryu.utoa"], [store64, rbp, -312, rsi], [store64, rbp, -320, rcx], [set, rax, [load64, rbp, -232]], [set, rdx, [load64, rbp, -240]], [add, rax, rdx], [add, rax, rcx], [sub, rax, 1], [store64, rbp, -328, rax], [set, r8, [load64, rbp, -280]], [cmp, rax, -4], ['jump-if', lt, "rt_ryu.sci"], [cmp, rax, 14], ['jump-if', gt, "rt_ryu.sci"], [test, rax, rax], ['jump-if', sign, "rt_ryu.small"], [add, rax, 1], [store64, rbp, -392, rax], [cmp, rcx, rax], ['jump-if', ule, "rt_ryu.nofrac"], [set, rsi, [load64, rbp, -312]], [set, rcx, rax], [call, "rt_ryu.copy"], [set, rax, 46], [store8, r8, 0, rax], [add, r8, 1], [set, rax, [load64, rbp, -392]], [set, rsi, [load64, rbp, -312]], [add, rsi, rax], [set, rcx, [load64, rbp, -320]], [sub, rcx, rax], [call, "rt_ryu.copy"], [jump, "rt_ryu.done"], [label, "rt_ryu.nofrac"], [set, rsi, [load64, rbp, -312]], [set, rcx, [load64, rbp, -320]], [call, "rt_ryu.copy"], [set, rcx, [load64, rbp, -392]], [set, rax, [load64, rbp, -320]], [sub, rcx, rax], [call, "rt_ryu.zeros"], [set, rax, 46], [store8, r8, 0, rax], [set, rax, 48], [store8, r8, 1, rax], [add, r8, 2], [jump, "rt_ryu.done"], [label, "rt_ryu.small"], [set, rax, 48], [store8, r8, 0, rax], [set, rax, 46], [store8, r8, 1, rax], [add, r8, 2], [set, rcx, [load64, rbp, -328]], [neg, rcx], [sub, rcx, 1], [call, "rt_ryu.zeros"], [set, rsi, [load64, rbp, -312]], [set, rcx, [load64, rbp, -320]], [call, "rt_ryu.copy"], [jump, "rt_ryu.done"], [label, "rt_ryu.sci"], [set, rsi, [load64, rbp, -312]], [set, rcx, 1], [call, "rt_ryu.copy"], [set, rax, 46], [store8, r8, 0, rax], [add, r8, 1], [set, rcx, [load64, rbp, -320]], [cmp, rcx, 1], ['jump-if', ule, "rt_ryu.sci0"], [sub, rcx, 1], [set, rsi, [load64, rbp, -312]], [add, rsi, 1], [call, "rt_ryu.copy"], [jump, "rt_ryu.sci_e"], [label, "rt_ryu.sci0"], [set, rax, 48], [store8, r8, 0, rax], [add, r8, 1], [label, "rt_ryu.sci_e"], [set, rax, 101], [store8, r8, 0, rax], [add, r8, 1], [set, rax, [load64, rbp, -328]], [set, rdx, 43], [test, rax, rax], ['jump-if', nosign, "rt_ryu.sci_s"], [neg, rax], [set, rdx, 45], [label, "rt_ryu.sci_s"], [store8, r8, 0, rdx], [add, r8, 1], [call, "rt_ryu.utoa"], [call, "rt_ryu.copy"], [label, "rt_ryu.done"], [ret], [label, "rt_ryu.utoa"], [set, rsi, [lea, rbp, -336]], [label, "rt_ryu.utl"], [set, r11, rax], [set, r9, -3689348814741910323], ['mul-wide', r9], [shr, rdx, 3], [set, rax, rdx], [mul3, rdx, rax, 10], [sub, r11, rdx], [add, r11, 48], [sub, rsi, 1], [store8, rsi, 0, r11], [test, rax, rax], ['jump-if', ne, "rt_ryu.utl"], [set, rcx, [lea, rbp, -336]], [sub, rcx, rsi], [ret], [label, "rt_ryu.copy"], [set, rdi, r8], ['rep-movsb'], [set, r8, rdi], [ret], [label, "rt_ryu.zeros"], [test, rcx, rcx], ['jump-if', eq, "rt_ryu.zret"], [set, rax, 48], [label, "rt_ryu.zl"], [store8, r8, 0, rax], [add, r8, 1], [sub, rcx, 1], ['jump-if', ne, "rt_ryu.zl"], [label, "rt_ryu.zret"], [ret], [label, "rt_ryu.mp5"], [set, r9, 5], [label, "rt_ryu.mp5l"], [test, rsi, rsi], ['jump-if', eq, "rt_ryu.mp5y"], [set, rax, rdi], [set, rdx, 0], ['div', r9], [test, rdx, rdx], ['jump-if', ne, "rt_ryu.mp5n"], [set, rdi, rax], [sub, rsi, 1], [jump, "rt_ryu.mp5l"], [label, "rt_ryu.mp5y"], [set, rax, 1], [ret], [label, "rt_ryu.mp5n"], [set, rax, 0], [ret], [label, "rt_ryu.ms3"], [store64, rbp, -400, rsi], [set, rdi, [load64, rbp, -160]], [shl, rdi, 2], [set, rcx, [load64, rbp, -272]], [call, "rt_ryu.ms"], [store64, rbp, -192, rax], [set, rdi, [load64, rbp, -160]], [shl, rdi, 2], [add, rdi, 2], [set, rsi, [load64, rbp, -400]], [set, rcx, [load64, rbp, -272]], [call, "rt_ryu.ms"], [store64, rbp, -200, rax], [set, rdi, [load64, rbp, -160]], [shl, rdi, 2], [sub, rdi, 1], [set, rax, [load64, rbp, -176]], [sub, rdi, rax], [set, rsi, [load64, rbp, -400]], [set, rcx, [load64, rbp, -272]], [call, "rt_ryu.ms"], [store64, rbp, -208, rax], [ret], [label, "rt_ryu.ms"], [set, r10, 0], [set, rax, rdi], [set, r8, [load64, rsi, 0]], ['mul-wide', r8], [set, r9, rdx], [set, rax, rdi], [set, r8, [load64, rsi, 8]], ['mul-wide', r8], [add, rax, r9], [adc, rdx, r10], ['shr-cl', rax], ['xor', rcx, 63], [shl, rdx, 1], ['shl-cl', rdx], ['or', rax, rdx], [ret], [entry, "ry_ent"], [test, rdx, rdx], ['jump-if', ne, "rt_ryu.ent_i"], [set, rax, rcx], [mul, rax, 2521], [shr, rax, 16], [mul3, rdx, rax, 26], [set, r8, rcx], [sub, r8, rdx], [set, r9, [sym, "rt_ryu_bsp"]], [set, r10, rax], [shl, r10, 4], [add, r9, r10], [test, r8, r8], ['jump-if', ne, "rt_ryu.ent_p1"], [set, rax, [load64, r9, 0]], [store64, r11, 0, rax], [set, rax, [load64, r9, 8]], [store64, r11, 8, rax], [set, rsi, r11], [ret], [label, "rt_ryu.ent_p1"], [set, rax, rcx], [mul, rax, 1217359], [shr, rax, 19], [mul, rdx, 1217359], [shr, rdx, 19], [sub, rax, rdx], [push, rax], [set, rdx, 0], [store64, r11, 16, rdx], [set, rax, [sym, "rt_ryu_csp"]], [jump, "rt_ryu.ent_c"], [label, "rt_ryu.ent_i"], [set, rax, rcx], [add, rax, 25], [mul, rax, 2521], [shr, rax, 16], [mul3, rdx, rax, 26], [set, r8, rdx], [sub, r8, rcx], [set, r9, [sym, "rt_ryu_binv"]], [set, r10, rax], [shl, r10, 4], [add, r9, r10], [test, r8, r8], ['jump-if', ne, "rt_ryu.ent_i1"], [set, rax, [load64, r9, 0]], [store64, r11, 0, rax], [set, rax, [load64, r9, 8]], [store64, r11, 8, rax], [set, rsi, r11], [ret], [label, "rt_ryu.ent_i1"], [set, rax, rdx], [mul, rax, 1217359], [shr, rax, 19], [set, rdx, rcx], [mul, rdx, 1217359], [shr, rdx, 19], [sub, rax, rdx], [push, rax], [set, rax, [load64, r9, 0]], [set, rdx, [load64, r9, 8]], [set, rdi, 0], [sub, rax, 1], [sbb, rdx, rdi], [store64, r11, 0, rax], [store64, r11, 8, rdx], [set, r9, r11], [set, rdx, 1], [store64, r11, 16, rdx], [set, rax, [sym, "rt_ryu_cinv"]], [label, "rt_ryu.ent_c"], [set, r10, rcx], [shr, r10, 5], [shl, r10, 3], [add, r10, rax], [set, r10, [load64, r10, 0]], [set, rdx, rcx], ['and', rdx, 31], [shl, rdx, 1], [set, rcx, rdx], ['shr-cl', r10], ['and', r10, 3], [set, rdx, [load64, r11, 16]], [add, r10, rdx], [set, rax, r8], [set, rsi, 1], [label, "rt_ryu.ent_l"], [mul, rsi, 5], [sub, rax, 1], ['jump-if', ne, "rt_ryu.ent_l"], [set, rax, rsi], [set, rcx, [load64, r9, 0]], ['mul-wide', rcx], [set, r8, rax], [set, rdi, rdx], [set, rax, rsi], [set, rcx, [load64, r9, 8]], ['mul-wide', rcx], [set, r9, rax], [set, rsi, rdx], [pop, rcx], [set, rax, r8], ['shr-cl', rax], [set, rdx, rdi], ['shr-cl', rdi], [shl, rdx, 1], ['xor', rcx, 63], ['shl-cl', rdx], ['or', rax, rdx], [set, rdx, r9], [shl, rdx, 1], ['shl-cl', rdx], [shl, rsi, 1], ['shl-cl', rsi], ['xor', rcx, 63], ['shr-cl', r9], ['or', rsi, r9], [add, rax, rdx], [adc, rdi, rsi], [set, r9, 0], [add, rax, r10], [adc, rdi, r9], [store64, r11, 0, rax], [store64, r11, 8, rdi], [set, rsi, r11], [ret]], "f64-ryu"]].

%% Checks whether a routine name is registered in the Alien-S ported-routines table.
xa_sys_registered_p(Nm, Rs) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Rs)) =:= Nm) of
            true -> true;
            false -> xa_sys_registered_p(Nm, al_cdr(Rs))
        end
    end.

%% Returns the final form of an Alien-S routine body to inspect for a trailing (falls-into ...) directive.
xa_sys_last_form(Xs) ->
    case al_null(al_cdr(Xs)) of
        true -> al_car(Xs);
        false -> xa_sys_last_form(al_cdr(Xs))
    end.

%% Finds the next registry entry belonging to the same emission group to verify fallthrough adjacency.
xa_sys_next_in_group(Rs, Group) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> nil;
        false -> case (al_nth(3, al_car(Rs)) =:= Group) of
            true -> al_car(Rs);
            false -> xa_sys_next_in_group(al_cdr(Rs), Group)
        end
    end.

%% a routine ending in (falls-into "X") must be followed in its group by the routine X
xa_sys_fall_ok(R, Rs, Group) ->
    Lf = xa_sys_last_form(al_nth(2, R)),
    case (xa_sys_head(Lf) =:= "falls-into") of
        true ->
            Nx = xa_sys_next_in_group(Rs, Group),
            ((not (Nx =:= nil orelse Nx =:= [])) andalso (al_nth(0, Nx) =:= al_nth(1, Lf)));
        false -> true
    end.

%% Emits every Alien-S routine in a named group in registry order after validating any (falls-into ...) targets.
xa_sys_emit_registry(Rs, Group, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> Acc;
        false -> case (al_nth(3, al_car(Rs)) =:= Group) of
            true -> case al_truthy(xa_sys_fall_ok(al_car(Rs), al_cdr(Rs), Group)) of
                true -> xa_sys_emit_registry(al_cdr(Rs), Group, xa_sys_emit_routine(al_nth(0, al_car(Rs)), al_nth(1, al_car(Rs)), al_nth(2, al_car(Rs)), Acc));
                false -> error(("xa-sys registry: " ++ al_nth(0, al_car(Rs)) ++ " falls into a routine that does not follow it"))
            end;
            false -> xa_sys_emit_registry(al_cdr(Rs), Group, Acc)
        end
    end.

%% LIVE lowering: emit every registered routine of GROUP (in registry order) onto ACC through the full Alien-S frontend
%% (lint, ABI, label checks). Used by the selftest and as the fallback of xa-sys-emit-group.
xa_sys_emit_group_live(Group, Acc) ->
    xa_sys_emit_registry(xa_sys_ported_routines(), Group, Acc).

%% The shipped compiler does not re-run the frontend on every compile: it emits the PRE-LOWERED instruction list of
%% GROUP (xa-sys-lowered-steps, the generated region at the end of this file, produced by
%% `sh tests/alien_s_gen_lowered.sh` = `make lowered`). tests/alien_s_selftest.aln asserts, for EVERY registry group,
%% that this list equals the live lowering above (so nothing is lost: the lint runs over every registered routine
%% there) and that no registered group lacks lowered data. A group without lowered data falls back to live lowering.
xa_sys_emit_group(Group, Acc) ->
    L = xa_sys_lowered_steps(Group),
    case (L =:= nil orelse L =:= []) of
        true -> xa_sys_emit_group_live(Group, Acc);
        false -> xa_sys_revapp(L, Acc)
    end.

%% the public entry point: refuses routines that are not in the registry, so no routine escapes the selftest's
%% extern verification (tests of the frontend itself use xa-sys-emit-routine)
xa_sys_fn_onto(Name, Params, Body, Acc) ->
    case al_truthy(xa_sys_registered_p(Name, xa_sys_ported_routines())) of
        true -> xa_sys_emit_routine(Name, Params, Body, Acc);
        false -> error(("xa-sys-fn-onto: routine " ++ al_str(Name) ++ " is not in xa-sys-ported-routines"))
    end.

%% Emits the pre-lowered Alien-S "pairs" group (cons/car/cdr/cxr routines) onto the instruction stream.
xa_rt_emit_pairs_sys_onto(Acc) ->
    xa_sys_emit_group("pairs", Acc).

%% Emits the Alien-S "pairs" and "preds" runtime routine groups onto the instruction stream.
xa_rt_emit_pairs_preds_onto(Acc) ->
    xa_asm(Acc, xa_rt_emit_pairs_sys_onto(), xa_sys_emit_group("preds")).

%% Emits the rt_equal_bool fast flat entry (skipping TLS depth inc/dec and rt_sandbox_tick for identity, tag
%% mismatch, flat atoms, and non-recursive strings) followed by the recursive depth guard (cap 512 in gs:[440]).
xa_rt_emit_eqb_depth_inc_onto(Acc) ->
    xa_asm(Acc, label("rt_equal_bool"), cmp_rr(7, 6), jcc("ne", "rt_eqb_fdiff"), mov_rr(1, 7), and_ri(1, 7), cmp_ri(1, 1), jcc("e", "rt_eqb_slow_ent"), cmp_ri(1, 5), jcc("e", "rt_eqb_slow_ent"), label("rt_eqb_fyes"), mov_ri(0, 1), ret(), label("rt_eqb_fdiff"), mov_rr(1, 7), and_ri(1, 7), mov_rr(2, 6), and_ri(2, 7), cmp_rr(1, 2), jcc("ne", "rt_eqb_fno"), cmp_ri(1, 2), jcc("e", "rt_eqb_fstr"), cmp_ri(1, 1), jcc("e", "rt_eqb_slow_ent"), cmp_ri(1, 5), jcc("e", "rt_eqb_slow_ent"), cmp_ri(1, 6), jcc("e", "rt_eqb_slow_ent"), label("rt_eqb_fno"), mov_ri(0, 0), ret(), label("rt_eqb_fstr"), mov_rm(8, 7, 6), mov_rm(9, 6, 6), cmp_rr(8, 9), jcc("ne", "rt_eqb_fno"), lea_rm(7, 7, 14), lea_rm(6, 6, 14), xa_rt_emit_eqb_strfuel_onto("rt_eqb_fsfok"), cmp_ri(8, 8), jcc("b", "rt_eqb_fstr_lt8"), cmp_ri(8, 16), jcc("a", "rt_eqb_fstr16_lp"), mov_rm(0, 7, 0), mov_rm(11, 6, 0), xor_rr(0, 11), add_rr(7, 8), add_rr(6, 8), mov_rm(1, 7, -8), mov_rm(2, 6, -8), xor_rr(1, 2), or_rr(0, 1), jcc("ne", "rt_eqb_fno"), mov_ri(0, 1), ret(), label("rt_eqb_fstr16_lp"), movdqu_xm(0, 7, 0), movdqu_xm(1, 6, 0), pcmpeqb_xx(0, 1), pmovmskb_rx(0, 0), cmp_ri(0, 65535), jcc("ne", "rt_eqb_fno"), add_ri(7, 16), add_ri(6, 16), sub_ri(8, 16), cmp_ri(8, 16), jcc("a", "rt_eqb_fstr16_lp"), add_rr(7, 8), add_rr(6, 8), movdqu_xm(0, 7, -16), movdqu_xm(1, 6, -16), pcmpeqb_xx(0, 1), pmovmskb_rx(0, 0), cmp_ri(0, 65535), jcc("ne", "rt_eqb_fno"), mov_ri(0, 1), ret(), label("rt_eqb_fstr_lt8"), cmp_ri(8, 4), jcc("b", "rt_eqb_fstr1"), mov_rm32(0, 7, 0), mov_rm32(11, 6, 0), xor_rr(0, 11), add_rr(7, 8), add_rr(6, 8), mov_rm32(1, 7, -4), mov_rm32(2, 6, -4), xor_rr(1, 2), or_rr(0, 1), jcc("ne", "rt_eqb_fno"), mov_ri(0, 1), ret(), label("rt_eqb_fstr1"), cmp_ri(8, 0), jcc("e", "rt_eqb_fyes"), movzx_rm8(0, 7, 0), movzx_rm8(11, 6, 0), xor_rr(0, 11), mov_rr(10, 8), shr_ri(10, 1), movzx_rx8(1, 7, 10), movzx_rx8(2, 6, 10), xor_rr(1, 2), or_rr(0, 1), add_rr(7, 8), add_rr(6, 8), movzx_rm8(1, 7, -1), movzx_rm8(2, 6, -1), xor_rr(1, 2), or_rr(0, 1), jcc("ne", "rt_eqb_fno"), mov_ri(0, 1), ret(), label("rt_eqb_slow_ent"), mov_rgs(0, 440), add_ri(0, 1), cmp_ri(0, 512), jcc("be", "rt_eqb_dok"), mov_ri(0, 0), mov_gsr(440, 0), jmp("rt_err_depth"), label("rt_eqb_dok"), mov_gsr(440, 0)).

%% Emits the rt_equal_bool return sequence decrementing the TLS depth counter in gs:[440] and loading 0 or 1.
xa_rt_emit_eqb_ret_val_onto(Lbl, Val, Acc) ->
    xa_asm(Acc, mov_rgs(1, 440), cmp_ri(1, 0), jcc("le", Lbl), sub_ri(1, 1), mov_gsr(440, 1), label(Lbl), mov_ri(0, Val)).

%% Emits list runtime groups (list-bulk, reverse, fbip-reverse, length, nth-elt) plus append, equal, assoc, and member.
xa_rt_emit_list_ops_onto(Acc) ->
    xa_asm(Acc, xa_sys_emit_group("list-bulk"), xa_sys_emit_group("reverse"), xa_sys_emit_group("fbip-reverse"), xa_sys_emit_group("length"), xa_sys_emit_group("nth-elt"), fun xa_rt_emit_append_equal_onto/1).

%% Charges sandbox fuel proportional to string/slice byte length (len/64 + 1) during structural equality checks.
xa_rt_emit_eqb_strfuel_onto(Oklbl, Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", Oklbl), mov_rr(10, 8), shr_ri(10, 6), add_ri(10, 1), mov_rgs(0, 328), sub_rr(0, 10), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label(Oklbl)).

%% Short-circuits equal tagged values except IEEE float objects (216/56/88/120) and containers (pair/vec/map) that may contain NaN.
xa_rt_emit_eqb_identity_onto(A, B, Scratch, Yes, Compare, Acc) ->
    xa_asm(Acc, cmp_rr(A, B), jcc("ne", Compare), mov_rr(Scratch, A), and_ri(Scratch, 7), cmp_ri(Scratch, 1), jcc("e", Compare), cmp_ri(Scratch, 5), jcc("ne", Yes), mov_rm(Scratch, A, -5), and_ri(Scratch, 248), cmp_ri(Scratch, 216), jcc("e", Compare), cmp_ri(Scratch, 56), jcc("e", Compare), cmp_ri(Scratch, 88), jcc("e", Compare), cmp_ri(Scratch, 120), jcc("e", Compare), cmp_ri(Scratch, 104), jcc("e", Compare), cmp_ri(Scratch, 168), jcc("ne", Yes), label(Compare)).

%% Dispatches identical operands in rt_eqb_loop: NaN-free values return yes, IEEE floats compare normally, and containers call DAG-safe rt_has_nan.
xa_rt_emit_eqb_self_onto(Acc) ->
    xa_asm(Acc, cmp_rr(7, 6), jcc("ne", "rt_eqb_tags"), mov_rr(1, 7), and_ri(1, 7), cmp_ri(1, 1), jcc("e", "rt_eqb_self_cont"), cmp_ri(1, 5), jcc("ne", "rt_eqb_yes"), mov_rm(1, 7, -5), and_ri(1, 248), cmp_ri(1, 216), jcc("e", "rt_eqb_tags"), cmp_ri(1, 56), jcc("e", "rt_eqb_tags"), cmp_ri(1, 88), jcc("e", "rt_eqb_tags"), cmp_ri(1, 120), jcc("e", "rt_eqb_tags"), cmp_ri(1, 104), jcc("e", "rt_eqb_self_cont"), cmp_ri(1, 168), jcc("ne", "rt_eqb_yes"), label("rt_eqb_self_cont"), call("rt_has_nan"), cmp_ri(0, 0), jcc("e", "rt_eqb_yes"), jmp("rt_eqb_no"), label("rt_eqb_tags")).

%% Charges sandbox fuel by r10 ticks inside rt_has_nan (when gs:[320] == 2), jumping to cleanup on underflow.
xa_rt_emit_hn_fuel_onto(Oklbl, Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", Oklbl), mov_rgs(0, 328), sub_rr(0, 10), mov_gsr(328, 0), jcc("l", "rt_hn_err_fuel"), label(Oklbl)).

%% Enforces the sandbox memory quota before rt_has_nan's anon mmap on the peak simultaneous mapping: new_bytes (r6)
%% plus the sibling buffer at [rbp+other_off] plus the old table at [rbp+self_off], which stays mapped until the rehash
%% or copy finishes (inline 64-entry buffers count 0).
xa_rt_emit_hn_sbmem_chk_onto(Pfx, OtherOff, SelfOff, Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", (Pfx ++ "_mmap")), mov_rm(10, 5, OtherOff), mov_ri(11, 0), cmp_ri(10, 64), jcc("e", (Pfx ++ "_obok")), mov_rr(11, 10), shl_ri(11, 3), label((Pfx ++ "_obok")), add_rr(11, 6), mov_rm(10, 5, SelfOff), cmp_ri(10, 64), jcc("e", (Pfx ++ "_sbok")), shl_ri(10, 3), add_rr(11, 10), label((Pfx ++ "_sbok")), cmp_ri(11, 67108864), jcc("a", "rt_hn_vg_sbmem"), mov_ri(1, 0), mov_rgs(8, 408), cmp_rr(12, 8), jcc("be", (Pfx ++ "_usedok")), mov_rr(1, 12), sub_rr(1, 8), label((Pfx ++ "_usedok")), mov_rgs(2, 336), cmp_rr(1, 2), jcc("a", "rt_hn_vg_sbmem"), sub_rr(2, 1), cmp_rr(11, 2), jcc("a", "rt_hn_vg_sbmem"), label((Pfx ++ "_mmap"))).

%% Emits rt_has_nan internal helpers: rt_hn_cand (child NaN/container filter), rt_hn_vgrow (visited rehash), and rt_hn_spush (worklist grow).
xa_rt_emit_has_nan_helpers_onto(Acc) ->
    xa_asm(Acc, label("rt_hn_cand"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 1), jcc("e", "rt_hnc_push"), cmp_ri(0, 5), jcc("ne", "rt_hnc_skip"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 216), jcc("e", "rt_hnc_f64"), cmp_ri(0, 104), jcc("e", "rt_hnc_push"), cmp_ri(0, 168), jcc("e", "rt_hnc_push"), cmp_ri(0, 232), jcc("e", "rt_hnc_push"), cmp_ri(0, 56), jcc("e", "rt_hnc_push"), cmp_ri(0, 88), jcc("e", "rt_hnc_push"), cmp_ri(0, 120), jcc("e", "rt_hnc_push"), label("rt_hnc_skip"), mov_ri(0, 0), ret(), label("rt_hnc_push"), mov_ri(0, 1), ret(), label("rt_hnc_f64"), movsd_xm(0, 7, 3), ucomisd_xx(0, 0), jcc("b", "rt_hnc_nan"), mov_ri(0, 0), ret(), label("rt_hnc_nan"), mov_ri(0, 2), ret(), label("rt_hn_vgrow"), mov_rm(9, 5, -48), cmp_ri(9, 67108864), jcc("ae", "rt_hn_vg_oom"), cmp_ri(9, 64), jcc("ne", "rt_hn_vg_dbl"), mov_ri(6, 512), jmp("rt_hn_vg_capok"), label("rt_hn_vg_dbl"), mov_rr(6, 9), shl_ri(6, 1), label("rt_hn_vg_capok"), shl_ri(6, 3), xa_rt_emit_hn_sbmem_chk_onto("rt_hn_vg", -72, -48), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("e", "rt_hn_vg_oom"), cmp_ri(0, -4096), jcc("a", "rt_hn_vg_oom"), mov_rr(6, 0), mov_rm(7, 5, -40), mov_rm(8, 5, -48), cmp_ri(8, 64), jcc("ne", "rt_hn_vg_nc2"), mov_ri(9, 512), jmp("rt_hn_vg_ncok"), label("rt_hn_vg_nc2"), mov_rr(9, 8), shl_ri(9, 1), label("rt_hn_vg_ncok"), mov_rr(10, 9), sub_ri(10, 1), mov_ri(11, 0), label("rt_hn_vg_rloop"), cmp_rr(11, 8), jcc("ae", "rt_hn_vg_rdone"), mov_rx64(2, 7, 11), cmp_ri(2, 0), jcc("e", "rt_hn_vg_rnext"), mov_rr(0, 2), shr_ri(0, 3), mov_rr(1, 0), shr_ri(1, 30), xor_rr(0, 1), mov_ri(1, 11400714819323198485), imul_rr(0, 1), and_rr(0, 10), label("rt_hn_vg_rprobe"), mov_rx64(1, 6, 0), cmp_ri(1, 0), jcc("e", "rt_hn_vg_rins"), add_ri(0, 1), and_rr(0, 10), jmp("rt_hn_vg_rprobe"), label("rt_hn_vg_rins"), mov_xr64(6, 0, 2), label("rt_hn_vg_rnext"), add_ri(11, 1), jmp("rt_hn_vg_rloop"), label("rt_hn_vg_rdone"), mov_mr(5, -40, 6), mov_mr(5, -48, 9), cmp_ri(8, 64), jcc("e", "rt_hn_vg_ret0"), mov_rr(6, 8), shl_ri(6, 3), mov_ri(0, 11), syscall(), label("rt_hn_vg_ret0"), mov_ri(0, 0), ret(), label("rt_hn_vg_oom"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_hn_vg_sbmem"), mov_ri(0, 4), ret(), label("rt_hn_vg_sbmem"), mov_ri(0, 3), ret(), label("rt_hn_spush"), mov_rm(8, 5, -80), mov_rm(9, 5, -72), cmp_rr(8, 9), jcc("ae", "rt_hn_sgrow"), mov_rm(10, 5, -64), mov_xr64(10, 8, 7), add_ri(8, 1), mov_mr(5, -80, 8), mov_ri(0, 0), ret(), label("rt_hn_sgrow"), mov_mr(5, -88, 7), cmp_ri(9, 67108864), jcc("ae", "rt_hn_vg_oom"), cmp_ri(9, 64), jcc("ne", "rt_hn_sg_dbl"), mov_ri(6, 512), jmp("rt_hn_sg_capok"), label("rt_hn_sg_dbl"), mov_rr(6, 9), shl_ri(6, 1), label("rt_hn_sg_capok"), shl_ri(6, 3), xa_rt_emit_hn_sbmem_chk_onto("rt_hn_sg", -48, -72), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("e", "rt_hn_vg_oom"), cmp_ri(0, -4096), jcc("a", "rt_hn_vg_oom"), mov_rr(6, 0), mov_rm(7, 5, -64), mov_rm(8, 5, -72), mov_rm(10, 5, -80), mov_ri(11, 0), label("rt_hn_sg_cp"), cmp_rr(11, 10), jcc("ae", "rt_hn_sg_cpdone"), mov_rx64(2, 7, 11), mov_xr64(6, 11, 2), add_ri(11, 1), jmp("rt_hn_sg_cp"), label("rt_hn_sg_cpdone"), cmp_ri(8, 64), jcc("ne", "rt_hn_sg_nc2"), mov_ri(9, 512), jmp("rt_hn_sg_ncok"), label("rt_hn_sg_nc2"), mov_rr(9, 8), shl_ri(9, 1), label("rt_hn_sg_ncok"), mov_mr(5, -64, 6), mov_mr(5, -72, 9), cmp_ri(8, 64), jcc("e", "rt_hn_sg_store"), mov_rr(6, 8), shl_ri(6, 3), mov_ri(0, 11), syscall(), label("rt_hn_sg_store"), mov_rm(7, 5, -88), mov_rm(8, 5, -80), mov_rm(10, 5, -64), mov_xr64(10, 8, 7), add_ri(8, 1), mov_mr(5, -80, 8), mov_ri(0, 0), ret()).

%% Emits DAG/cycle-safe O(|V|) rt_has_nan(rdi) returning 1 iff a container transitively contains any IEEE NaN, else 0.
xa_rt_emit_has_nan_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_has_nan_helpers_onto/1, label("rt_has_nan"), mov_rgs(0, 504), cmp_ri(0, 0), jcc("e", "rt_hn_stkok"), lea_rm(1, 4, -1152), cmp_rr(1, 0), jcc("be", "rt_sb_stack_err"), label("rt_hn_stkok"), xa_rt_pro_with(3, 1088), mov_rr(3, 7), lea_rm(8, 5, -608), mov_mr(5, -40, 8), mov_ri(9, 64), mov_mr(5, -48, 9), mov_ri(0, 0), mov_mr(5, -56, 0), lea_rm(10, 5, -1120), mov_mr(5, -64, 10), mov_mr(5, -72, 9), mov_mr(5, -80, 0), mov_mr(5, -96, 0), mov_ri(1, 0), label("rt_hn_zloop"), cmp_ri(1, 64), jcc("ae", "rt_hn_main"), mov_xr64(8, 1, 0), add_ri(1, 1), jmp("rt_hn_zloop"), label("rt_hn_skip"), mov_ri(3, 0), label("rt_hn_main"), cmp_ri(3, 0), jcc("ne", "rt_hn_have_cur"), mov_rm(1, 5, -80), cmp_ri(1, 0), jcc("e", "rt_hn_done"), sub_ri(1, 1), mov_mr(5, -80, 1), mov_rm(8, 5, -64), mov_rx64(3, 8, 1), label("rt_hn_have_cur"), mov_ri(10, 1), xa_rt_emit_hn_fuel_onto("rt_hn_fok1"), mov_rm(8, 5, -40), mov_rm(9, 5, -48), mov_rr(10, 9), sub_ri(10, 1), mov_rr(0, 3), shr_ri(0, 3), mov_rr(1, 0), shr_ri(1, 30), xor_rr(0, 1), mov_ri(1, 11400714819323198485), imul_rr(0, 1), and_rr(0, 10), label("rt_hn_vprobe"), mov_rx64(1, 8, 0), cmp_rr(1, 3), jcc("e", "rt_hn_skip"), cmp_ri(1, 0), jcc("e", "rt_hn_vins"), add_ri(0, 1), and_rr(0, 10), jmp("rt_hn_vprobe"), label("rt_hn_vins"), mov_rm(11, 5, -56), mov_rr(2, 11), shl_ri(2, 1), cmp_rr(2, 9), jcc("b", "rt_hn_vstore"), call("rt_hn_vgrow"), cmp_ri(0, 0), jcc("ne", "rt_hn_err_code"), mov_rm(8, 5, -40), mov_rm(9, 5, -48), mov_rr(10, 9), sub_ri(10, 1), mov_rr(0, 3), shr_ri(0, 3), mov_rr(1, 0), shr_ri(1, 30), xor_rr(0, 1), mov_ri(1, 11400714819323198485), imul_rr(0, 1), and_rr(0, 10), label("rt_hn_vprobe2"), mov_rx64(1, 8, 0), cmp_ri(1, 0), jcc("e", "rt_hn_vstore2"), add_ri(0, 1), and_rr(0, 10), jmp("rt_hn_vprobe2"), label("rt_hn_vstore2"), mov_rm(11, 5, -56), label("rt_hn_vstore"), mov_xr64(8, 0, 3), add_ri(11, 1), mov_mr(5, -56, 11), mov_rr(0, 3), and_ri(0, 7), cmp_ri(0, 1), jcc("e", "rt_hn_pair"), cmp_ri(0, 5), jcc("ne", "rt_hn_skip"), mov_rm(8, 3, -5), mov_rr(9, 8), and_ri(9, 248), cmp_ri(9, 216), jcc("e", "rt_hn_f64"), cmp_ri(9, 56), jcc("e", "rt_hn_f64v"), cmp_ri(9, 88), jcc("e", "rt_hn_f32v"), cmp_ri(9, 120), jcc("e", "rt_hn_f64s"), cmp_ri(9, 168), jcc("e", "rt_hn_map"), cmp_ri(9, 104), jcc("e", "rt_hn_vec"), cmp_ri(9, 232), jcc("e", "rt_hn_hnode"), jmp("rt_hn_skip"), label("rt_hn_pair"), mov_rm(7, 3, 7), call("rt_hn_cand"), cmp_ri(0, 2), jcc("e", "rt_hn_found"), cmp_ri(0, 1), jcc("ne", "rt_hn_pair_cdr"), call("rt_hn_spush"), cmp_ri(0, 0), jcc("ne", "rt_hn_err_code"), label("rt_hn_pair_cdr"), mov_rm(7, 3, 15), call("rt_hn_cand"), cmp_ri(0, 2), jcc("e", "rt_hn_found"), cmp_ri(0, 1), jcc("ne", "rt_hn_skip"), mov_rr(3, 7), jmp("rt_hn_have_cur"), label("rt_hn_f64"), movsd_xm(0, 3, 3), ucomisd_xx(0, 0), jcc("b", "rt_hn_found"), jmp("rt_hn_skip"), label("rt_hn_f64v"), mov_rm(15, 3, 3), mov_rr(10, 15), shr_ri(10, 3), add_ri(10, 1), xa_rt_emit_hn_fuel_onto("rt_hn_f64v_fok"), lea_rm(14, 3, 11), label("rt_hn_f64v_loop"), cmp_ri(15, 0), jcc("le", "rt_hn_skip"), movsd_xm(0, 14, 0), ucomisd_xx(0, 0), jcc("b", "rt_hn_found"), add_ri(14, 8), sub_ri(15, 1), jmp("rt_hn_f64v_loop"), label("rt_hn_f32v"), mov_rm(15, 3, 3), mov_rr(10, 15), shr_ri(10, 3), add_ri(10, 1), xa_rt_emit_hn_fuel_onto("rt_hn_f32v_fok"), lea_rm(14, 3, 11), label("rt_hn_f32v_loop"), cmp_ri(15, 0), jcc("le", "rt_hn_skip"), movss_xm(0, 14, 0), cvtss2sd_xx(0, 0), ucomisd_xx(0, 0), jcc("b", "rt_hn_found"), add_ri(14, 4), sub_ri(15, 1), jmp("rt_hn_f32v_loop"), label("rt_hn_f64s"), mov_rr(15, 8), shr_ri(15, 8), sub_ri(15, 16), shr_ri(15, 3), mov_rr(10, 15), shr_ri(10, 3), add_ri(10, 1), xa_rt_emit_hn_fuel_onto("rt_hn_f64s_fok"), mov_rm(7, 3, 3), call("rt_hn_cand"), cmp_ri(0, 2), jcc("e", "rt_hn_found"), cmp_ri(0, 1), jcc("ne", "rt_hn_f64s_raw"), call("rt_hn_spush"), cmp_ri(0, 0), jcc("ne", "rt_hn_err_code"), label("rt_hn_f64s_raw"), lea_rm(14, 3, 11), jmp("rt_hn_f64v_loop"), label("rt_hn_map"), mov_rm(0, 3, 3), cmp_ri(0, 0), jcc("le", "rt_hn_skip"), mov_rm(7, 3, 11), cmp_ri(7, 7), jcc("e", "rt_hn_skip"), mov_rr(3, 7), jmp("rt_hn_have_cur"), label("rt_hn_vec"), mov_rm(15, 3, 3), jmp("rt_hn_bx_start"), label("rt_hn_hnode"), mov_rr(15, 8), shr_ri(15, 8), sub_ri(15, 16), shr_ri(15, 3), label("rt_hn_bx_start"), mov_rr(10, 15), add_ri(10, 1), xa_rt_emit_hn_fuel_onto("rt_hn_bx_fok"), lea_rm(14, 3, 11), label("rt_hn_bx_loop"), cmp_ri(15, 0), jcc("le", "rt_hn_skip"), mov_rm(7, 14, 0), add_ri(14, 8), sub_ri(15, 1), call("rt_hn_cand"), cmp_ri(0, 2), jcc("e", "rt_hn_found"), cmp_ri(0, 1), jcc("ne", "rt_hn_bx_loop"), call("rt_hn_spush"), cmp_ri(0, 0), jcc("ne", "rt_hn_err_code"), jmp("rt_hn_bx_loop"), label("rt_hn_found"), mov_ri(0, 1), mov_mr(5, -96, 0), jmp("rt_hn_done"), label("rt_hn_err_fuel"), mov_ri(0, 2), mov_mr(5, -96, 0), jmp("rt_hn_done"), label("rt_hn_err_code"), mov_mr(5, -96, 0), label("rt_hn_done"), mov_rm(8, 5, -48), cmp_ri(8, 64), jcc("e", "rt_hn_unmap_s"), mov_rm(7, 5, -40), mov_rr(6, 8), shl_ri(6, 3), mov_ri(0, 11), syscall(), label("rt_hn_unmap_s"), mov_rm(8, 5, -72), cmp_ri(8, 64), jcc("e", "rt_hn_exit"), mov_rm(7, 5, -64), mov_rr(6, 8), shl_ri(6, 3), mov_ri(0, 11), syscall(), label("rt_hn_exit"), mov_rm(0, 5, -96), cmp_ri(0, 1), jcc("be", "rt_hn_ret"), mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5), cmp_ri(0, 2), jcc("e", "rt_sandbox_fuel_err"), cmp_ri(0, 3), jcc("e", "rt_sandbox_mem_err"), jmp("rt_gc_oom"), label("rt_hn_ret"), 'xa-rt-epi-onto').

%% Emits rt_b_append, structural rt_equal_bool/rt_b_equal (strings, pairs, vecs, maps, slices, f64, bigints), rt_b_assoc, and member.
xa_rt_emit_append_equal_onto(Acc) ->
    xa_asm(Acc, label("rt_b_append"), cmp_ri(7, 0), jcc("le", "rt_ret_nil"), xa_rt_pro_with(5, 16), sub_ri(7, 1), mov_rx64(0, 6, 7), mov_mr(5, -40, 0), mov_mr(5, -56, 7), mov_mr(5, -64, 6), label("rt_app_outer"), mov_rm(1, 5, -56), cmp_ri(1, 0), jcc("le", "rt_app_done"), sub_ri(1, 1), mov_mr(5, -56, 1), mov_rm(8, 5, -64), mov_rx64(7, 8, 1), call("rt_b_reverse"), mov_mr(5, -48, 0), label("rt_app_in"), mov_rm(8, 5, -48), mov_rr(1, 8), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_app_outer"), mov_rm(7, 8, 7), mov_rm(2, 8, 15), mov_mr(5, -48, 2), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), jmp("rt_app_in"), label("rt_app_done"), mov_rm(0, 5, -40), 'xa-rt-epi-onto', fun xa_rt_emit_eqb_depth_inc_onto/1, label("rt_eqb_loop"), call("rt_sandbox_tick"), fun xa_rt_emit_eqb_self_onto/1, mov_rr(1, 7), and_ri(1, 7), mov_rr(2, 6), and_ri(2, 7), cmp_ri(1, 2), jcc("ne", "rt_eqb_chkpair"), cmp_ri(2, 2), jcc("ne", "rt_eqb_no"), mov_rm(8, 7, 6), mov_rm(9, 6, 6), cmp_rr(8, 9), jcc("ne", "rt_eqb_no"), lea_rm(7, 7, 14), lea_rm(6, 6, 14), xa_rt_emit_eqb_strfuel_onto("rt_eqb_sfok1"), label("rt_eqb_str8"), cmp_ri(8, 8), jcc("b", "rt_eqb_str_lt8"), label("rt_eqb_str8_lp"), mov_rm(0, 7, 0), mov_rm(11, 6, 0), cmp_rr(0, 11), jcc("ne", "rt_eqb_no"), add_ri(7, 8), add_ri(6, 8), sub_ri(8, 8), cmp_ri(8, 8), jcc("ae", "rt_eqb_str8_lp"), cmp_ri(8, 0), jcc("e", "rt_eqb_yes"), add_rr(7, 8), add_rr(6, 8), mov_rm(0, 7, -8), mov_rm(11, 6, -8), cmp_rr(0, 11), jcc("ne", "rt_eqb_no"), jmp("rt_eqb_yes"), label("rt_eqb_str_lt8"), cmp_ri(8, 4), jcc("b", "rt_eqb_str1"), mov_rm32(0, 7, 0), mov_rm32(11, 6, 0), cmp_rr(0, 11), jcc("ne", "rt_eqb_no"), add_rr(7, 8), add_rr(6, 8), mov_rm32(0, 7, -4), mov_rm32(11, 6, -4), cmp_rr(0, 11), jcc("ne", "rt_eqb_no"), jmp("rt_eqb_yes"), label("rt_eqb_str1"), mov_ri(10, 0), label("rt_eqb_str"), cmp_rr(10, 8), jcc("ae", "rt_eqb_yes"), movzx_rx8(0, 7, 10), movzx_rx8(11, 6, 10), cmp_rr(0, 11), jcc("ne", "rt_eqb_no"), add_ri(10, 1), jmp("rt_eqb_str"), label("rt_eqb_chkpair"), cmp_ri(1, 1), jcc("ne", "rt_eqb_chkvec"), cmp_ri(2, 1), jcc("ne", "rt_eqb_no"), mov_rm(8, 7, 7), mov_rm(9, 6, 7), xa_rt_emit_eqb_identity_onto(8, 9, 1, "rt_eqb_cdr", "rt_eqb_car"), push(7), push(6), mov_rr(7, 8), mov_rr(6, 9), call("rt_equal_bool"), pop(6), pop(7), cmp_ri(0, 0), jcc("e", "rt_eqb_no"), label("rt_eqb_cdr"), mov_rm(7, 7, 15), mov_rm(6, 6, 15), jmp("rt_eqb_loop"), label("rt_eqb_chkvec"), cmp_ri(1, 5), jcc("ne", "rt_eqb_chkbig"), cmp_ri(2, 5), jcc("ne", "rt_eqb_no"), mov_rm(8, 7, -5), and_ri(8, 248), mov_rm(9, 6, -5), and_ri(9, 248), cmp_rr(8, 9), jcc("ne", "rt_eqb_cross"), cmp_ri(8, 72), jcc("e", "rt_eqb_pid"), cmp_ri(8, 168), jcc("e", "rt_eqb_map"), cmp_ri(8, 200), jcc("e", "rt_eqb_slice"), cmp_ri(8, 216), jcc("e", "rt_eqb_f64"), cmp_ri(8, 120), jcc("e", "rt_eqb_f64s"), cmp_ri(8, 136), jcc("e", "rt_eqb_i64v"), cmp_ri(8, 56), jcc("e", "rt_eqb_f64v"), cmp_ri(8, 152), jcc("e", "rt_eqb_i64s"), cmp_ri(8, 176), jcc("e", "rt_eqb_no"), fun xa_rt_emit_eqb_pvec_disp_onto/1, cmp_ri(8, 104), jcc("ne", "rt_eqb_no"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), cmp_rr(8, 9), jcc("ne", "rt_eqb_no"), lea_rm(7, 7, 11), lea_rm(6, 6, 11), mov_ri(1, 0), label("rt_eqb_vloop"), call("rt_sandbox_tick"), cmp_rr(1, 8), jcc("ae", "rt_eqb_yes"), mov_rx64(9, 7, 1), mov_rx64(10, 6, 1), xa_rt_emit_eqb_identity_onto(9, 10, 0, "rt_eqb_vnext", "rt_eqb_vchild"), push(7), push(6), push(1), push(8), mov_rr(7, 9), mov_rr(6, 10), call("rt_equal_bool"), pop(8), pop(1), pop(6), pop(7), cmp_ri(0, 0), jcc("e", "rt_eqb_no"), label("rt_eqb_vnext"), add_ri(1, 1), jmp("rt_eqb_vloop"), label("rt_eqb_pid"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), cmp_rr(8, 9), jcc("e", "rt_eqb_yes"), jmp("rt_eqb_no"), label("rt_eqb_map"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), cmp_rr(8, 9), jcc("ne", "rt_eqb_no"), cmp_ri(8, 0), jcc("e", "rt_eqb_yes"), jmp("rt_map_equal_bool"), label("rt_eqb_slice"), mov_rm(8, 7, 19), mov_rm(9, 6, 19), cmp_rr(8, 9), jcc("ne", "rt_eqb_no"), mov_rm(1, 7, 11), mov_rm(7, 7, 3), lea_rm(7, 7, 14), add_rr(7, 1), mov_rm(2, 6, 11), mov_rm(6, 6, 3), lea_rm(6, 6, 14), add_rr(6, 2), xa_rt_emit_eqb_strfuel_onto("rt_eqb_sfok2"), jmp("rt_eqb_str8"), label("rt_eqb_f64"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), movq_xr(0, 8), movq_xr(1, 9), ucomisd_xx(0, 1), jcc("ne", "rt_eqb_no"), jcc("b", "rt_eqb_no"), jmp("rt_eqb_yes"), fun xa_rt_emit_eqb_extra_onto/1, label("rt_eqb_chkbig"), cmp_ri(1, 6), jcc("ne", "rt_eqb_no"), cmp_ri(2, 6), jcc("ne", "rt_eqb_no"), call("rt_cmp"), cmp_ri(0, 0), jcc("e", "rt_eqb_yes"), label("rt_eqb_no"), xa_rt_emit_eqb_ret_val_onto("rt_eqb_r0_no", 0), ret(), label("rt_eqb_yes"), xa_rt_emit_eqb_ret_val_onto("rt_eqb_r0_yes", 1), ret(), label("rt_b_equal"), call("rt_equal_bool"), cmp_ri(0, 0), jcc("ne", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_assoc"), label("rt_ass_loop"), call("rt_sandbox_tick"), mov_rr(1, 6), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_ret_nil"), mov_rm(8, 6, 7), mov_rr(1, 8), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_ass_next"), mov_rm(9, 8, 7), xa_rt_emit_eqb_identity_onto(7, 9, 1, "rt_ass_hit", "rt_ass_cmp"), push(7), push(6), push(8), mov_rr(6, 9), call("rt_equal_bool"), pop(8), pop(6), pop(7), cmp_ri(0, 0), jcc("e", "rt_ass_next"), label("rt_ass_hit"), mov_rr(0, 8), ret(), label("rt_ass_next"), mov_rm(6, 6, 15), jmp("rt_ass_loop"), xa_sys_emit_group("member"), fun xa_rt_emit_has_nan_onto/1).

%% Emits element comparison between a raw i64 struct slot (subtag 152) and a boxed fixnum/2-limb BigInt in a generic vec.
xa_rt_emit_eqb_cross_152_elem_onto(Acc) ->
    xa_asm(Acc, test_ri(10, 7), jcc("ne", "rt_eqb_c152_big"), sar_ri(10, 3), cmp_rr(9, 10), jcc("ne", "rt_eqb_no"), jmp("rt_eqb_152_104_next"), label("rt_eqb_c152_big"), mov_rr(11, 10), and_ri(11, 7), cmp_ri(11, 6), jcc("ne", "rt_eqb_no"), mov_rm(11, 10, 10), cmp_ri(11, 2), jcc("a", "rt_eqb_no"), mov_ri(0, 0), cmp_ri(11, 0), jcc("le", "rt_eqb_c152_bsign"), lea_rm(2, 10, 18), push(11), mov_ri(11, 0), mov_rx32(0, 2, 11), pop(11), cmp_ri(11, 1), jcc("e", "rt_eqb_c152_bsign"), mov_ri(11, 1), mov_rx32(2, 2, 11), shl_ri(2, 32), or_rr(0, 2), label("rt_eqb_c152_bsign"), mov_rm(11, 10, 2), cmp_ri(11, 0), jcc("l", "rt_eqb_c152_bneg"), cmp_ri(9, 0), jcc("l", "rt_eqb_no"), cmp_rr(9, 0), jcc("ne", "rt_eqb_no"), jmp("rt_eqb_152_104_next"), label("rt_eqb_c152_bneg"), cmp_ri(9, 0), jcc("ge", "rt_eqb_no"), neg_r(9), cmp_rr(9, 0), jcc("ne", "rt_eqb_no")).

%% Emits element comparison between a raw f64 struct slot (subtag 120) and a boxed f64 (subtag 216) in a generic vec.
xa_rt_emit_eqb_cross_120_elem_onto(Acc) ->
    xa_asm(Acc, mov_rr(11, 10), and_ri(11, 7), cmp_ri(11, 5), jcc("ne", "rt_eqb_no"), mov_rm(11, 10, -5), and_ri(11, 248), cmp_ri(11, 216), jcc("ne", "rt_eqb_no"), mov_rm(10, 10, 3), movq_xr(0, 9), movq_xr(1, 10), ucomisd_xx(0, 1), jcc("ne", "rt_eqb_no"), jcc("b", "rt_eqb_no")).

%% Emits cross-representation structural equality between a specialized unboxed struct (152/120) and a boxed vec (104).
xa_rt_emit_eqb_cross_struct_onto(Lbl, Is152, Acc) ->
    Buf = xa_asm(Acc, label(Lbl)),
    Buf_1 = xa_asm(Buf, mov_rm(8, 7, -5)),
    Buf_2 = xa_asm(Buf_1, shr_ri(8, 8)),
    Buf_3 = xa_asm(Buf_2, sub_ri(8, 8)),
    Buf_4 = xa_asm(Buf_3, shr_ri(8, 3)),
    Buf_5 = xa_asm(Buf_4, mov_rm(9, 6, 3)),
    Buf_6 = xa_asm(Buf_5, cmp_rr(8, 9)),
    Buf_7 = xa_asm(Buf_6, jcc("ne", "rt_eqb_no")),
    Buf_8 = xa_asm(Buf_7, mov_rm(10, 7, 3)),
    Buf_9 = xa_asm(Buf_8, mov_rm(11, 6, 11)),
    Buf_10 = xa_asm(Buf_9, cmp_rr(10, 11)),
    Buf_11 = xa_asm(Buf_10, jcc("e", (Lbl ++ "_vstart"))),
    Buf_12 = xa_asm(Buf_11, push(7)),
    Buf_13 = xa_asm(Buf_12, push(6)),
    Buf_14 = xa_asm(Buf_13, push(8)),
    Buf_15 = xa_asm(Buf_14, mov_rr(7, 10)),
    Buf_16 = xa_asm(Buf_15, mov_rr(6, 11)),
    Buf_17 = xa_asm(Buf_16, call("rt_equal_bool")),
    Buf_18 = xa_asm(Buf_17, pop(8)),
    Buf_19 = xa_asm(Buf_18, pop(6)),
    Buf_20 = xa_asm(Buf_19, pop(7)),
    Buf_21 = xa_asm(Buf_20, cmp_ri(0, 0)),
    Buf_22 = xa_asm(Buf_21, jcc("e", "rt_eqb_no")),
    Buf_23 = xa_asm(Buf_22, label((Lbl ++ "_vstart"))),
    Buf_24 = xa_asm(Buf_23, mov_ri(1, 1)),
    Buf_25 = xa_asm(Buf_24, label((Lbl ++ "_loop"))),
    Buf_26 = xa_asm(Buf_25, cmp_rr(1, 8)),
    Buf_27 = xa_asm(Buf_26, jcc("ae", "rt_eqb_yes")),
    Buf_28 = xa_asm(Buf_27, lea_rm(10, 7, 3)),
    Buf_29 = xa_asm(Buf_28, mov_rx64(9, 10, 1)),
    Buf_30 = xa_asm(Buf_29, lea_rm(11, 6, 11)),
    Buf_31 = xa_asm(Buf_30, mov_rx64(10, 11, 1)),
    xa_asm(case (Is152 == 1) of
    true -> xa_rt_emit_eqb_cross_152_elem_onto(Buf_31);
    false -> xa_rt_emit_eqb_cross_120_elem_onto(Buf_31)
end, label((Lbl ++ "_next")), add_ri(1, 1), jmp((Lbl ++ "_loop"))).

%% Emits structural equality handlers for cross-representation structs, unboxed f64/i64 structs, i64-vecs, and packed vecs.
xa_rt_emit_eqb_extra_onto(Acc) ->
    xa_asm(Acc, label("rt_eqb_cross"), cmp_ri(8, 152), jcc("ne", "rt_eqb_cx_a104"), cmp_ri(9, 104), jcc("e", "rt_eqb_152_104"), jmp("rt_eqb_no"), label("rt_eqb_cx_a104"), cmp_ri(8, 104), jcc("ne", "rt_eqb_cx_a120"), cmp_ri(9, 152), jcc("ne", "rt_eqb_cx_b120"), mov_rr(10, 7), mov_rr(7, 6), mov_rr(6, 10), jmp("rt_eqb_152_104"), label("rt_eqb_cx_b120"), cmp_ri(9, 120), jcc("ne", "rt_eqb_no"), mov_rr(10, 7), mov_rr(7, 6), mov_rr(6, 10), jmp("rt_eqb_120_104"), label("rt_eqb_cx_a120"), cmp_ri(8, 120), jcc("ne", "rt_eqb_no"), cmp_ri(9, 104), jcc("e", "rt_eqb_120_104"), jmp("rt_eqb_no"), xa_rt_emit_eqb_cross_struct_onto("rt_eqb_152_104", 1), xa_rt_emit_eqb_cross_struct_onto("rt_eqb_120_104", 0), label("rt_eqb_f64s"), mov_rm(8, 7, -5), mov_rm(9, 6, -5), cmp_rr(8, 9), jcc("ne", "rt_eqb_no"), mov_rm(0, 7, 3), mov_rm(1, 6, 3), cmp_rr(0, 1), jcc("e", "rt_eqb_f64s_vals"), push(7), push(6), push(8), mov_rr(7, 0), mov_rr(6, 1), call("rt_equal_bool"), pop(8), pop(6), pop(7), cmp_ri(0, 0), jcc("e", "rt_eqb_no"), label("rt_eqb_f64s_vals"), shr_ri(8, 8), sub_ri(8, 16), shr_ri(8, 3), lea_rm(7, 7, 11), lea_rm(6, 6, 11), mov_ri(1, 0), label("rt_eqb_f64s_loop"), cmp_rr(1, 8), jcc("ae", "rt_eqb_yes"), mov_rx64(9, 7, 1), mov_rx64(10, 6, 1), movq_xr(0, 9), movq_xr(1, 10), ucomisd_xx(0, 1), jcc("ne", "rt_eqb_no"), jcc("b", "rt_eqb_no"), add_ri(1, 1), jmp("rt_eqb_f64s_loop"), label("rt_eqb_i64v"), mov_rm(8, 7, -5), mov_rm(9, 6, -5), cmp_rr(8, 9), jcc("ne", "rt_eqb_no"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), cmp_rr(8, 9), jcc("ne", "rt_eqb_no"), lea_rm(7, 7, 11), lea_rm(6, 6, 11), mov_ri(1, 0), label("rt_i64v_eq_loop"), cmp_rr(1, 8), jcc("ae", "rt_eqb_yes"), mov_rx64(9, 7, 1), mov_rx64(10, 6, 1), cmp_rr(9, 10), jcc("ne", "rt_eqb_no"), add_ri(1, 1), jmp("rt_i64v_eq_loop"), fun xa_rt_emit_eqb_i64s_onto/1).

%% Dispatches tag-5 subtags 88 (f32-vec), 184 (i32-vec), and 248 (u8-vec) to their equality loops.
xa_rt_emit_eqb_pvec_disp_onto(Acc) ->
    xa_asm(Acc, cmp_ri(8, 88), jcc("e", "rt_eqb_f32v"), cmp_ri(8, 184), jcc("e", "rt_eqb_i32v"), cmp_ri(8, 248), jcc("e", "rt_eqb_u8v")).

%% Emits length-checked raw byte-equality dispatch for i32-vec and u8-vec by reusing the 8-byte string loop.
xa_rt_emit_eqb_rawpvec_onto(Lbl, Shift, Acc) ->
    Buf = xa_asm(Acc, label(Lbl)),
    Buf_1 = xa_asm(Buf, mov_rm(8, 7, 3)),
    Buf_2 = xa_asm(Buf_1, mov_rm(9, 6, 3)),
    Buf_3 = xa_asm(Buf_2, cmp_rr(8, 9)),
    Buf_4 = xa_asm(Buf_3, jcc("ne", "rt_eqb_no")),
    xa_asm(case (Shift > 0) of
    true -> xa_asm(Buf_4, shl_ri(8, Shift));
    false -> Buf_4
end, lea_rm(7, 7, 11), lea_rm(6, 6, 11), jmp("rt_eqb_str8")).

%% Emits equality loops for i32-vec, u8-vec, and IEEE-754 f32-vec (rejecting NaN, treating -0.0 == +0.0).
xa_rt_emit_eqb_pvec_onto(Acc) ->
    xa_asm(Acc, xa_rt_emit_eqb_rawpvec_onto("rt_eqb_i32v", 2), xa_rt_emit_eqb_rawpvec_onto("rt_eqb_u8v", 0), label("rt_eqb_f32v"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), cmp_rr(8, 9), jcc("ne", "rt_eqb_no"), xa_rt_emit_simd_fuel_onto(8, 1, "rt_eqbf32_fok"), lea_rm(7, 7, 11), lea_rm(6, 6, 11), label("rt_eqb_f32v_loop"), cmp_ri(8, 0), jcc("e", "rt_eqb_yes"), movss_xm(0, 7, 0), cvtss2sd_xx(0, 0), movss_xm(1, 6, 0), cvtss2sd_xx(1, 1), ucomisd_xx(0, 1), jcc("ne", "rt_eqb_no"), jcc("b", "rt_eqb_no"), add_ri(7, 4), add_ri(6, 4), sub_ri(8, 1), jmp("rt_eqb_f32v_loop")).

%% Chains f64-vec/packed-vec equality with raw all-i64 struct (subtag 152) structural equality.
xa_rt_emit_eqb_i64s_onto(Acc) ->
    xa_asm(xa_rt_emit_eqb_pvec_onto(xa_rt_emit_eqb_f64v_onto(Acc)), label("rt_eqb_i64s"), mov_rm(8, 7, -5), mov_rm(9, 6, -5), cmp_rr(8, 9), jcc("ne", "rt_eqb_no"), mov_rm(0, 7, 3), mov_rm(1, 6, 3), cmp_rr(0, 1), jcc("e", "rt_eqb_i64s_vals"), push(7), push(6), push(8), mov_rr(7, 0), mov_rr(6, 1), call("rt_equal_bool"), pop(8), pop(6), pop(7), cmp_ri(0, 0), jcc("e", "rt_eqb_no"), label("rt_eqb_i64s_vals"), shr_ri(8, 8), sub_ri(8, 16), shr_ri(8, 3), lea_rm(7, 7, 11), lea_rm(6, 6, 11), mov_ri(1, 0), label("rt_eqb_i64s_loop"), cmp_rr(1, 8), jcc("ae", "rt_eqb_yes"), mov_rx64(9, 7, 1), mov_rx64(10, 6, 1), cmp_rr(9, 10), jcc("ne", "rt_eqb_no"), add_ri(1, 1), jmp("rt_eqb_i64s_loop")).

%% Emits mutable cell/closure allocators (rt_alloc_cell, rt_alloc_clo), indirect rt_call_clo dispatch, and funcall/apply/unwind.
xa_rt_emit_closures_apply_onto(Acc) ->
    xa_asm(Acc, label("rt_alloc_cell"), xa_rt_pro_with(4, 0), mov_mr(5, -40, 7), mov_ri(7, 16), call("rt_alloc"), mov_ri(1, 4136), mov_mr(0, 0, 1), mov_rm(7, 5, -40), mov_mr(0, 8, 7), add_ri(0, 5), 'xa-rt-epi-onto', label("rt_alloc_clo"), xa_rt_pro_with(4, 32), mov_mr(5, -40, 1), mov_mr(5, -48, 7), mov_mr(5, -56, 6), mov_mr(5, -64, 2), mov_rr(7, 2), shl_ri(7, 3), add_ri(7, 40), mov_mr(5, -72, 7), call("rt_alloc"), mov_rm(2, 5, -72), shl_ri(2, 8), or_ri(2, 32), mov_mr(0, 0, 2), mov_rm(1, 5, -48), mov_mr(0, 8, 1), mov_rm(1, 5, -56), mov_mr(0, 16, 1), mov_rm(8, 5, -64), mov_mr(0, 24, 8), mov_rm(1, 5, -40), mov_mr(0, 32, 1), mov_ri(1, 0), mov_ri(2, 7), lea_rm(9, 0, 40), label("rt_aclo_init"), cmp_rr(1, 8), jcc("ae", "rt_aclo_done"), mov_xr64(9, 1, 2), add_ri(1, 1), jmp("rt_aclo_init"), label("rt_aclo_done"), add_ri(0, 4), 'xa-rt-epi-onto', label("rt_call_clo"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 4), jcc("ne", "rt_err_notfn"), mov_rr(10, 7), mov_rm(11, 10, 4), mov_rm(0, 10, 12), cmp_ri(0, -1), jcc("ne", "rt_cclo_fixed"), mov_rr(7, 6), mov_rr(6, 2), jmp_r(11), label("rt_cclo_fixed"), cmp_rr(0, 6), jcc("ne", "rt_err_arity_clo"), cmp_ri(6, 6), jcc("le", "rt_cclo_regs"), mov_rgs(8, 0), add_ri(8, 512), mov_rr(1, 6), fun xa_rt_emit_cclo_xcap_onto/1, mov_gsr(200, 1), mov_ri(9, 0), label("rt_cclo_xloop"), cmp_rr(9, 1), jcc("ae", "rt_cclo_regs"), mov_rr(0, 9), add_ri(0, 6), mov_rx64(7, 2, 0), mov_xr64(8, 9, 7), add_ri(9, 1), jmp("rt_cclo_xloop"), label("rt_cclo_regs"), mov_rr(0, 2), cmp_ri(6, 1), jcc("l", "rt_cclo_go"), mov_rm(7, 0, 0), cmp_ri(6, 2), jcc("l", "rt_cclo_go"), mov_rr(1, 6), mov_rm(6, 0, 8), cmp_ri(1, 3), jcc("l", "rt_cclo_go"), mov_rm(2, 0, 16), cmp_ri(1, 4), jcc("l", "rt_cclo_go"), cmp_ri(1, 5), jcc("l", "rt_cclo_4"), mov_rm(8, 0, 32), cmp_ri(1, 6), jcc("l", "rt_cclo_4"), mov_rm(9, 0, 40), label("rt_cclo_4"), mov_rm(1, 0, 24), label("rt_cclo_go"), jmp_r(11), label("rt_err_notfn"), lea_rip(7, "rt_msg_not_fn"), jmp("rt_fatal"), label("rt_err_arity"), lea_rip(7, "rt_msg_arity"), jmp("rt_fatal"), 'xa-air-rt-emit-tail-guard-x64-onto', fun xa_rt_emit_funcall_apply_unwind_onto/1).

%% Increments the rt_apply_list argument counter and diverts to the streaming rt_ap_big path above 1030 args.
xa_rt_emit_al_cnt_chk_onto(Acc) ->
    xa_asm(Acc, add_ri(8, 1), cmp_ri(8, 1030), jcc("a", "rt_al_big")).

%% Verifies the argument list passed to rt_apply_list is nil-terminated, trapping via rt_al_notlist on dotted lists.
xa_rt_emit_al_nil_chk_onto(Acc) ->
    Buf = xa_asm(Acc, cmp_ri(9, 7)),
    xa_asm(Buf, jcc("ne", "rt_al_notlist")).

%% Checks whether explicit prefix arguments to rt_b_apply already exceed the 1030-arg stack spill cap.
xa_rt_emit_ap_pfx_chk_onto(Acc) ->
    xa_asm(Acc, sub_ri(10, 2), cmp_ri(10, 1030), jcc("a", "rt_ap_big")).

%% Charges a sandbox tick per tail-list element in rt_b_apply and diverts to rt_ap_big above 1030 total args.
xa_rt_emit_ap_cnt_step_onto(Acc) ->
    xa_asm(Acc, call("rt_sandbox_tick"), add_ri(8, 1), cmp_ri(8, 1030), jcc("a", "rt_ap_big")).

%% Verifies the trailing list argument to rt_b_apply ends in nil, trapping via rt_ap_notlist otherwise.
xa_rt_emit_ap_nil_chk_onto(Acc) ->
    Buf = xa_asm(Acc, cmp_ri(2, 7)),
    xa_asm(Buf, jcc("ne", "rt_ap_notlist")).

%% Checks the TLS stack guard limit (gs:[504]) before dynamically allocating an apply argument array on the stack.
xa_rt_emit_apply_stk_chk_onto(Oklbl, Acc) ->
    xa_asm(Acc, mov_rgs(1, 504), cmp_ri(1, 0), jcc("e", Oklbl), add_rr(1, 0), add_ri(1, 32), cmp_rr(4, 1), jcc("be", "rt_sb_stack_err"), label(Oklbl)).

%% Ensures 16-byte stack alignment before invoking rt_call_clo from a dynamic stack-allocated argument buffer.
xa_rt_emit_call_aligned_onto(Lbl, Acc) ->
    xa_asm(Acc, mov_rr(0, 4), test_ri(0, 15), jcc("e", Lbl), sub_ri(4, 8), label(Lbl), call("rt_call_clo")).

%% Emits the 16-byte aligned rt_call_clo invocation for rt_apply_list.
xa_rt_emit_al_call_aligned_onto(Acc) ->
    xa_rt_emit_call_aligned_onto("rt_al_aligned", Acc).

%% Emits rt_b_funcall, rt_apply_list, rt_b_apply (with MV frame adjustment), and catch-return rt_unwind_return (with arena unwind).
xa_rt_emit_funcall_apply_unwind_onto(Acc) ->
    xa_asm(Acc, label("rt_b_funcall"), cmp_ri(7, 1), jcc("l", "rt_err_funcall_few"), mov_rr(2, 6), add_ri(2, 8), mov_rr(0, 7), sub_ri(0, 1), mov_rm(7, 6, 0), mov_rr(6, 0), jmp("rt_call_clo"), label("rt_apply_list"), xa_rt_pro_with(4, 0), mov_mr(5, -40, 7), mov_ri(8, 0), mov_rr(9, 6), label("rt_al_cnt"), mov_rr(1, 9), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_al_alloc"), fun xa_rt_emit_al_cnt_chk_onto/1, mov_rm(9, 9, 15), jmp("rt_al_cnt"), label("rt_al_alloc"), fun xa_rt_emit_al_nil_chk_onto/1, fun xa_rt_emit_apply_cap_onto/1, shl_ri(0, 3), xa_rt_emit_apply_stk_chk_onto("rt_al_stkok"), sub_rr(4, 0), mov_rr(0, 8), add_ri(0, 4), mov_mr(5, -8, 0), mov_ri(1, 0), mov_rr(9, 6), label("rt_al_fill"), cmp_rr(1, 8), jcc("ae", "rt_al_go"), mov_rm(0, 9, 7), mov_xr64(4, 1, 0), mov_rm(9, 9, 15), add_ri(1, 1), jmp("rt_al_fill"), label("rt_al_go"), mov_rm(7, 5, -40), mov_rr(6, 8), mov_rr(2, 4), fun xa_rt_emit_al_call_aligned_onto/1, 'xa-rt-epi-onto', label("rt_b_apply"), cmp_ri(7, 2), jcc("l", "rt_err_apply_few"), xa_rt_pro_with(4, 0), mov_rm(0, 6, 0), mov_mr(5, -40, 0), mov_rr(10, 7), mov_rr(11, 7), sub_ri(11, 1), mov_rx64(9, 6, 11), fun xa_rt_emit_ap_pfx_chk_onto/1, mov_rr(8, 10), mov_rr(2, 9), label("rt_ap_cnt"), mov_rr(1, 2), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_ap_alloc"), fun xa_rt_emit_ap_cnt_step_onto/1, mov_rm(2, 2, 15), jmp("rt_ap_cnt"), label("rt_ap_alloc"), fun xa_rt_emit_ap_nil_chk_onto/1, fun xa_rt_emit_apply_cap_onto/1, shl_ri(0, 3), xa_rt_emit_apply_stk_chk_onto("rt_ap_stkok"), sub_rr(4, 0), mov_rr(0, 8), add_ri(0, 4), mov_mr(5, -8, 0), mov_ri(1, 0), label("rt_ap_pfx"), cmp_rr(1, 10), jcc("ae", "rt_ap_tail"), mov_rr(2, 1), add_ri(2, 1), mov_rx64(0, 6, 2), mov_xr64(4, 1, 0), add_ri(1, 1), jmp("rt_ap_pfx"), label("rt_ap_tail"), cmp_rr(1, 8), jcc("ae", "rt_ap_go"), mov_rm(0, 9, 7), mov_xr64(4, 1, 0), mov_rm(9, 9, 15), add_ri(1, 1), jmp("rt_ap_tail"), label("rt_ap_go"), mov_rm(7, 5, -40), mov_rr(6, 8), mov_rr(2, 4), xa_rt_emit_call_aligned_onto("rt_ap_aligned"), mov_rgs(9, 224), cmp_rr(9, 4), jcc("ne", "rt_ap_nomv"), lea_rm(9, 5, 16), mov_gsr(224, 9), label("rt_ap_nomv"), 'xa-rt-epi-onto', label("rt_unwind_return"), fun xa_rt_emit_unwind_chk_onto/1, mov_rgs(0, 65496), cmp_ri(0, 0), jcc("e", "rt_ur_noarena"), push(7), push(9), push(2), push(1), push(8), mov_rr(10, 4), and_ri(4, -16), push(10), sub_ri(4, 8), mov_rm(7, 9, 8), mov_rr(6, 9), call("rt_arena_unwind_to"), add_ri(4, 8), pop(10), mov_rr(4, 10), pop(8), pop(1), pop(2), pop(9), pop(7), label("rt_ur_noarena"), mov_rm(10, 9, 0), mov_gsr(208, 10), mov_rm(5, 9, 8), mov_rm(4, 9, 16), mov_rm(11, 9, 24), mov_rr(0, 7), jmp_r(11)).

%% Bounds extra closure arguments (>6) copied into the TLS overflow area to at most 1024 entries.
xa_rt_emit_cclo_xcap_onto(Acc) ->
    xa_asm(Acc, sub_ri(1, 6), cmp_ri(1, 1024), jcc("a", "rt_err_arity")).

%% Guards the total argument count in rt_apply_list/rt_b_apply against the 1030-argument stack limit.
xa_rt_emit_apply_cap_onto(Acc) ->
    xa_asm(Acc, cmp_ri(8, 1030), jcc("a", "rt_ap_pfx_lim"), mov_rr(0, 8)).

%% Loads the active catch frame from gs:[208] and traps to rt_bad_ret if catch-return has no enclosing handler.
xa_rt_emit_unwind_chk_onto(Acc) ->
    xa_asm(Acc, mov_rgs(9, 208), cmp_ri(9, 0), jcc("e", "rt_bad_ret")).

%% Emits the rt_b_vec entry label and caps vector length at 33,554,432 elements.
xa_rt_emit_vec_cap_onto(Acc) ->
    xa_asm(Acc, label("rt_b_vec"), cmp_ri(7, 33554432), jcc("a", "rt_prim_oob")).

%% Records the tag field of a copied raw-f64 struct into the GC remembered set before returning the tagged pointer.
xa_rt_emit_vset120_rem_onto(Acc) ->
    xa_asm(Acc, push(0), lea_rm(7, 0, 8), mov_rm(6, 0, 8), call("rt_rem_slot"), pop(0), add_ri(0, 5)).

%% Initializes the 64-bit FNV-1a offset basis in rax XORed with the per-process randomized rt_hash_seed.
xa_rt_emit_fnv_init_r11_onto(Acc) ->
    xa_asm(Acc, mov_ri(0, -3750763034362895579), mov_rrip(11, "rt_hash_seed"), xor_rr(0, 11)).

%% Seeds immediate/identity hashing by XORing the input word in rdi with rt_hash_seed into rax.
xa_rt_emit_vh_imm_seed_onto(Acc) ->
    xa_asm(Acc, mov_rr(0, 7), mov_rrip(8, "rt_hash_seed"), xor_rr(0, 8)).

%% Rejects interior NUL bytes in the bytes-write-file path before entering the 5-root GC prologue.
xa_rt_emit_bwf_nul_onto(Acc) ->
    xa_asm(Acc, push(7), mov_rr(7, 6), call("rt_check_no_nul"), pop(7), xa_rt_pro_with(5, 16)).

%% Packs the POSIX file mode with the bit-16 flag instructing rt_write_cstr_file to apply the caller-supplied mode.
xa_rt_emit_bwf_mode_onto(Acc) ->
    Buf = xa_asm(Acc, mov_rr(1, 2)),
    xa_asm(Buf, or_ri(1, 65536)).

%% Validates the single argument of unary variadic fx- is a fixnum before negating it.
xa_rt_emit_fxsubv1_chk_onto(Acc) ->
    xa_asm(Acc, mov_rm(0, 6, 0), test_ri(0, 7), jcc("ne", "rt_err_not_num")).

%% Validates both arguments of binary variadic fx- are fixnums using a combined tag test.
xa_rt_emit_fxsubv2_chk_onto(Acc) ->
    xa_asm(Acc, mov_rm(1, 6, 8), mov_rr(8, 0), or_rr(8, 1), test_ri(8, 7), jcc("ne", "rt_err_not_num")).

%% Rejects negative or >33,554,432 sizes in rt_b_i64_vec_make via rt_err_vsz_i64.
xa_rt_emit_i64vm_cap_onto(Acc) ->
    xa_asm(Acc, jcc("l", "rt_err_vsz_i64"), cmp_ri(7, 33554432), jcc("a", "rt_err_vsz_i64")).

%% Emits flat vector allocation (rt_b_vec), vec-ref, copy-on-write vec-set (dispatching 104/120/152), vec-len/vecp, and raw-struct interop.
xa_rt_emit_vec_ops_onto(Acc) ->
    xa_asm(Acc, xa_sys_emit_group("vec-head"), fun xa_rt_emit_vec_cap_onto/1, mov_rr(8, 7), shl_ri(8, 3), add_ri(8, 16), mov_rr(10, 12), add_rr(10, 8), cmp_rr(10, 13), jcc("a", "rt_bvec_slow"), mov_rr(0, 12), mov_rr(12, 10), shl_ri(8, 8), or_ri(8, 104), mov_mr(0, 0, 8), mov_mr(0, 8, 7), mov_rr(1, 7), lea_rm(7, 0, 16), rep_movsq(), add_ri(0, 5), ret(), label("rt_bvec_slow"), xa_rt_pro_with(3, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_rr(0, 7), shl_ri(0, 3), add_ri(0, 16), mov_mr(5, -56, 0), mov_rr(7, 0), call("rt_alloc"), mov_rm(2, 5, -56), shl_ri(2, 8), or_ri(2, 104), mov_mr(0, 0, 2), mov_rm(1, 5, -40), mov_mr(0, 8, 1), lea_rm(7, 0, 16), mov_rm(6, 5, -48), rep_movsq(), mov_rr(7, 0), call("rt_vec_rem_chk"), 'xa-rt-epi-onto', xa_sys_emit_group("vec-ref"), label("rt_b_vec_set"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_vset_bad"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("e", "rt_vset_104"), cmp_ri(0, 120), jcc("e", "rt_vset_f64s"), cmp_ri(0, 152), jcc("e", "rt_vset_i64s"), jmp("rt_err_vset_bad"), label("rt_vset_104"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rm(1, 7, 3), cmp_ri(6, 0), jcc("ge", "rt_vset_pos"), add_rr(6, 1), label("rt_vset_pos"), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), xa_rt_pro_with(5, 16), mov_mr(5, -40, 7), mov_mr(5, -48, 2), mov_mr(5, -56, 6), mov_mr(5, -64, 1), mov_rr(7, 1), shl_ri(7, 3), add_ri(7, 16), call("rt_alloc"), mov_rm(6, 5, -40), sub_ri(6, 5), mov_rr(7, 0), mov_rm(1, 5, -64), add_ri(1, 2), rep_movsq(), mov_rm(2, 5, -48), mov_rm(6, 5, -56), lea_rm(8, 0, 16), mov_xr64(8, 6, 2), mov_rr(7, 0), call("rt_vec_rem_chk"), 'xa-rt-epi-onto', xa_sys_emit_group("vec-lenp"), fun xa_rt_emit_f64s_vec_interop_onto/1).

%% Emits vec-ref/vec-set interop for unboxed all-f64 structs (subtag 120), preserving raw layout or widening to a boxed vec.
xa_rt_emit_f64s_vec_interop_onto(Acc) ->
    xa_asm(Acc, label("rt_vref_f64s"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rm(1, 7, -5), shr_ri(1, 8), sub_ri(1, 8), shr_ri(1, 3), cmp_ri(6, 0), jcc("ge", "rt_vref120_pos"), add_rr(6, 1), label("rt_vref120_pos"), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), cmp_ri(6, 0), jcc("ne", "rt_vref120_f"), mov_rm(0, 7, 3), ret(), label("rt_vref120_f"), lea_rm(8, 7, 3), mov_rx64(2, 8, 6), jmp("rt_f64vec_box_r2"), label("rt_vset_f64s"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rm(8, 7, -5), shr_ri(8, 8), mov_rr(1, 8), sub_ri(1, 8), shr_ri(1, 3), cmp_ri(6, 0), jcc("ge", "rt_vset120_pos"), add_rr(6, 1), label("rt_vset120_pos"), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), cmp_ri(6, 0), jcc("e", "rt_vset120_box"), mov_rr(0, 2), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_vset120_box"), mov_rm(0, 2, -5), and_ri(0, 248), cmp_ri(0, 216), jcc("ne", "rt_vset120_box"), label("rt_vset120_alloc"), xa_rt_pro_with(5, 16), mov_mr(5, -40, 7), mov_mr(5, -48, 2), mov_mr(5, -56, 6), mov_mr(5, -64, 8), mov_rr(7, 8), call("rt_alloc"), mov_rm(6, 5, -40), sub_ri(6, 5), mov_rr(7, 0), mov_rm(1, 5, -64), shr_ri(1, 3), rep_movsq(), mov_rm(6, 5, -56), mov_rm(2, 5, -48), cmp_ri(6, 0), jcc("ne", "rt_vset120_f"), lea_rm(7, 0, 8), mov_rr(6, 2), push(0), call("rt_rem_slot"), pop(0), add_ri(0, 5), 'xa-rt-epi-onto', label("rt_vset120_f"), mov_rm(2, 2, 3), lea_rm(8, 0, 8), mov_xr64(8, 6, 2), fun xa_rt_emit_vset120_rem_onto/1, 'xa-rt-epi-onto', fun xa_rt_emit_i64s_vec_interop_onto/1).

%% Emits vec-ref interop for unboxed all-i64 structs (subtag 152) and chains its vec-set emitter.
xa_rt_emit_i64s_vec_interop_onto(Acc) ->
    xa_asm(Acc, label("rt_vref_i64s"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rm(1, 7, -5), shr_ri(1, 8), sub_ri(1, 8), shr_ri(1, 3), cmp_ri(6, 0), jcc("ge", "rt_vref152_pos"), add_rr(6, 1), label("rt_vref152_pos"), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), cmp_ri(6, 0), jcc("ne", "rt_vref152_i"), mov_rm(0, 7, 3), ret(), label("rt_vref152_i"), lea_rm(8, 7, 3), mov_rx64(7, 8, 6), jmp("rt_i64_to_val"), fun xa_rt_emit_i64s_vset_onto/1).

%% Unboxes a fixnum or signed 64-bit BigInt into raw i64 (r9) for subtag-152 struct updates, falling back to boxing if out of range.
xa_rt_emit_i64s_val_unbox_onto(Acc) ->
    xa_asm(Acc, test_ri(2, 7), jcc("ne", "rt_vset152_chkbig"), mov_rr(9, 2), sar_ri(9, 3), jmp("rt_vset152_raw"), label("rt_vset152_chkbig"), mov_rr(0, 2), and_ri(0, 7), cmp_ri(0, 6), jcc("ne", "rt_vset152_box"), mov_rm(10, 2, 10), cmp_ri(10, 2), jcc("a", "rt_vset152_box"), mov_ri(9, 0), cmp_ri(10, 0), jcc("le", "rt_vset152_raw"), lea_rm(11, 2, 18), mov_ri(0, 0), mov_rx32(9, 11, 0), cmp_ri(10, 1), jcc("e", "rt_vset152_bsign"), mov_ri(0, 1), mov_rx32(0, 11, 0), shl_ri(0, 32), or_rr(9, 0), label("rt_vset152_bsign"), mov_rm(10, 2, 2), cmp_ri(10, 0), jcc("l", "rt_vset152_bneg"), cmp_ri(9, 0), jcc("l", "rt_vset152_box"), jmp("rt_vset152_raw"), label("rt_vset152_bneg"), mov_ri(0, 1), shl_ri(0, 63), cmp_rr(9, 0), jcc("a", "rt_vset152_box"), neg_r(9), label("rt_vset152_raw")).

%% Emits copy-on-write vec-set for unboxed all-i64 structs (subtag 152), widening to a boxed vec when storing a non-i64 value.
xa_rt_emit_i64s_vset_onto(Acc) ->
    xa_asm(Acc, label("rt_vset_i64s"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rm(8, 7, -5), shr_ri(8, 8), mov_rr(1, 8), sub_ri(1, 8), shr_ri(1, 3), cmp_ri(6, 0), jcc("ge", "rt_vset152_pos"), add_rr(6, 1), label("rt_vset152_pos"), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), cmp_ri(6, 0), jcc("e", "rt_vset152_box"), fun xa_rt_emit_i64s_val_unbox_onto/1, xa_rt_pro_with(4, 40), mov_mr(5, -40, 7), mov_mr(5, -48, 9), mov_mr(5, -56, 6), mov_mr(5, -64, 8), mov_rr(7, 8), call("rt_alloc"), mov_rm(6, 5, -40), sub_ri(6, 5), mov_rr(7, 0), mov_rm(1, 5, -64), shr_ri(1, 3), rep_movsq(), mov_rm(1, 5, -56), mov_rm(2, 5, -48), lea_rm(8, 0, 8), mov_xr64(8, 1, 2), push(0), lea_rm(7, 0, 8), mov_rm(6, 0, 8), call("rt_rem_slot"), pop(0), add_ri(0, 5), 'xa-rt-epi-onto', fun xa_rt_emit_i64s_vset_box_onto/1).

%% Emits the widening slow path converting an unboxed f64/i64 struct into a boxed vec (subtag 104) with GC write-barrier updates.
xa_rt_emit_raws_vset_box_onto(Pfx, BoxFn, ArgReg, Acc) ->
    xa_asm(Acc, label((Pfx ++ "_box")), xa_rt_pro_with(6, 24), mov_mr(5, -40, 7), mov_mr(5, -48, 2), mov_mr(5, -64, 6), mov_mr(5, -72, 1), mov_rr(7, 1), shl_ri(7, 3), add_ri(7, 16), mov_mr(5, -80, 7), call("rt_alloc"), mov_rm(2, 5, -80), shl_ri(2, 8), or_ri(2, 104), mov_mr(0, 0, 2), mov_rm(1, 5, -72), mov_mr(0, 8, 1), lea_rm(8, 0, 16), mov_ri(9, 0), mov_ri(10, 7), label((Pfx ++ "_zloop")), cmp_rr(9, 1), jcc("ae", (Pfx ++ "_zdone")), mov_xr64(8, 9, 10), add_ri(9, 1), jmp((Pfx ++ "_zloop")), label((Pfx ++ "_zdone")), lea_rm(2, 0, 5), mov_mr(5, -56, 2), mov_rm(8, 5, -40), mov_rm(6, 8, 3), mov_rm(9, 5, -56), lea_rm(7, 9, 11), call("rt_rem_slot"), mov_ri(9, 1), mov_mr(5, -80, 9), label((Pfx ++ "_bloop")), mov_rm(9, 5, -80), mov_rm(1, 5, -72), cmp_rr(9, 1), jcc("ae", (Pfx ++ "_ovw")), mov_rm(10, 5, -64), cmp_rr(9, 10), jcc("e", (Pfx ++ "_bnext")), mov_rm(8, 5, -40), lea_rm(10, 8, 3), mov_rx64(ArgReg, 10, 9), call(BoxFn), mov_rm(9, 5, -80), shl_ri(9, 3), mov_rm(10, 5, -56), lea_rm(7, 10, 11), add_rr(7, 9), mov_rr(6, 0), call("rt_rem_slot"), label((Pfx ++ "_bnext")), mov_rm(9, 5, -80), add_ri(9, 1), mov_mr(5, -80, 9), jmp((Pfx ++ "_bloop")), label((Pfx ++ "_ovw")), mov_rm(9, 5, -64), shl_ri(9, 3), mov_rm(10, 5, -56), lea_rm(7, 10, 11), add_rr(7, 9), mov_rm(6, 5, -48), call("rt_rem_slot"), mov_rm(0, 5, -56), 'xa-rt-epi-onto').

%% Instantiates the boxed-vec widening slow paths for both subtag-120 (f64) and subtag-152 (i64) structs.
xa_rt_emit_i64s_vset_box_onto(Acc) ->
    Buf = xa_rt_emit_raws_vset_box_onto("rt_vset120", "rt_f64vec_box_r2", 2, Acc),
    xa_rt_emit_raws_vset_box_onto("rt_vset152", "rt_i64_to_val", 7, Buf).

%% Charges sandbox fuel proportional to byte/limb length (n/64 + 1) inside structural value hashing.
xa_rt_emit_vh_charge_onto(Oklbl, Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", Oklbl), mov_rr(8, 9), shr_ri(8, 6), add_ri(8, 1), mov_rgs(0, 328), sub_rr(0, 8), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label(Oklbl)).

%% Emits GC-stable structural hashing (rt_val_hash / rt_val_hash_d) across symbols, strings, numbers, pairs, vecs, maps, slices, and f64.
xa_rt_emit_map_hash_onto(Acc) ->
    xa_asm(Acc, label("rt_val_hash"), mov_rr(1, 7), and_ri(1, 7), cmp_ri(1, 2), jcc("ne", "rt_vh_full"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_vh_str_body"), label("rt_vh_full"), mov_ri(6, 16), label("rt_val_hash_d"), call("rt_sandbox_tick"), mov_rr(1, 7), and_ri(1, 7), cmp_ri(1, 3), jcc("ne", "rt_vh_chkstr"), mov_rm(0, 7, 13), ret(), label("rt_vh_chkstr"), cmp_ri(1, 2), jcc("ne", "rt_vh_chkfix"), mov_rm(9, 7, 6), xa_rt_emit_vh_charge_onto("rt_vh_sfok"), label("rt_vh_str_body"), mov_rrip(11, "rt_hash_seed"), mov_rm(9, 7, 6), lea_rm(10, 7, 14), label("rt_vh_sloop"), mov_rr(8, 11), mov_ri(0, -1800455987208640293), imul_rr(8, 0), mov_rr(0, 11), shr_ri(0, 31), xor_rr(8, 0), mov_ri(0, -7046029254386353131), xor_rr(8, 0), cmp_ri(9, 16), jcc("a", "rt_vh_sgt16"), cmp_ri(9, 8), jcc("be", "rt_vh_sle8"), mov_rm(0, 10, 0), add_rr(10, 9), mov_rm(2, 10, -8), label("rt_vh_wyfin"), xor_rr(0, 11), xor_rr(2, 8), mul_r(2), xor_rr(0, 11), xor_rr(0, 9), xor_rr(2, 8), mul_r(2), xor_rr(0, 2), ret(), label("rt_vh_sle8"), cmp_ri(9, 4), jcc("b", "rt_vh_slt4"), mov_rm32(0, 10, 0), add_rr(10, 9), mov_rm32(2, 10, -4), jmp("rt_vh_wyfin"), label("rt_vh_slt4"), cmp_ri(9, 0), jcc("e", "rt_vh_szero"), movzx_rm8(0, 10, 0), shl_ri(0, 16), mov_rr(1, 9), shr_ri(1, 1), movzx_rx8(2, 10, 1), shl_ri(2, 8), or_rr(0, 2), add_rr(10, 9), movzx_rm8(2, 10, -1), or_rr(0, 2), xor_rr(2, 2), jmp("rt_vh_wyfin"), label("rt_vh_szero"), xor_rr(0, 0), xor_rr(2, 2), jmp("rt_vh_wyfin"), label("rt_vh_sgt16"), mov_rr(1, 9), label("rt_vh_s16_lp"), mov_rm(0, 10, 0), mov_rm(2, 10, 8), xor_rr(0, 11), xor_rr(2, 8), mul_r(2), xor_rr(0, 2), xor_rr(11, 0), add_ri(10, 16), sub_ri(9, 16), cmp_ri(9, 16), jcc("a", "rt_vh_s16_lp"), add_rr(10, 9), mov_rm(0, 10, -16), mov_rm(2, 10, -8), mov_rr(9, 1), jmp("rt_vh_wyfin"), label("rt_vh_chkfix"), cmp_ri(1, 0), jcc("e", "rt_vh_imm"), cmp_ri(1, 7), jcc("e", "rt_vh_imm"), cmp_ri(1, 1), jcc("e", "rt_vh_pair"), cmp_ri(1, 5), jcc("e", "rt_vh_tag5"), cmp_ri(1, 6), jcc("e", "rt_vh_big"), cmp_ri(1, 4), jcc("ne", "rt_vh_imm"), mov_rm(7, 7, 4), label("rt_vh_imm"), fun xa_rt_emit_vh_imm_seed_onto/1, mov_rr(2, 0), shr_ri(2, 3), xor_rr(0, 2), mov_ri(8, 1099511628211), imul_rr(0, 8), mov_rr(2, 0), shr_ri(2, 33), xor_rr(0, 2), imul_rr(0, 8), mov_rr(2, 0), shr_ri(2, 29), xor_rr(0, 2), label("rt_vh_ret"), ret(), label("rt_vh_big"), mov_rm(9, 7, 10), xa_rt_emit_vh_charge_onto("rt_vh_bfok"), fun xa_rt_emit_fnv_init_r11_onto/1, mov_ri(8, 1099511628211), mov_rm(2, 7, 2), xor_rr(0, 2), imul_rr(0, 8), mov_rm(9, 7, 10), xor_rr(0, 9), imul_rr(0, 8), lea_rm(10, 7, 18), mov_ri(1, 0), label("rt_vh_bloop"), cmp_rr(1, 9), jcc("ae", "rt_vh_ret"), mov_rx32(2, 10, 1), xor_rr(0, 2), imul_rr(0, 8), add_ri(1, 1), jmp("rt_vh_bloop"), label("rt_vh_pair"), cmp_ri(6, 0), jcc("le", "rt_vh_dlim"), sub_ri(6, 1), push(7), push(6), mov_rm(7, 7, 7), call("rt_val_hash_d"), pop(6), pop(7), push(0), mov_rm(7, 7, 15), call("rt_val_hash_d"), pop(2), mov_ri(8, 1099511628211), mov_ri(9, -7046029254386353131), xor_rr(2, 9), imul_rr(2, 8), xor_rr(0, 2), imul_rr(0, 8), ret(), label("rt_vh_dlim"), fun xa_rt_emit_fnv_init_r11_onto/1, ret(), label("rt_vh_tag5"), mov_rm(8, 7, -5), and_ri(8, 248), cmp_ri(8, 72), jcc("e", "rt_vh_pid"), cmp_ri(8, 168), jcc("e", "rt_vh_map"), cmp_ri(8, 200), jcc("e", "rt_vh_slice"), cmp_ri(8, 216), jcc("e", "rt_vh_f64"), cmp_ri(8, 120), jcc("e", "rt_vh_f64s"), cmp_ri(8, 136), jcc("e", "rt_vh_i64v"), cmp_ri(8, 56), jcc("e", "rt_vh_f64v"), cmp_ri(8, 152), jcc("e", "rt_vh_i64s"), cmp_ri(8, 176), jcc("e", "rt_vh_future"), fun xa_rt_emit_vh_pvec_disp_onto/1, cmp_ri(8, 104), jcc("ne", "rt_vh_tag5_identity"), cmp_ri(6, 0), jcc("le", "rt_vh_dlim"), sub_ri(6, 1), mov_rm(9, 7, 3), fun xa_rt_emit_fnv_init_r11_onto/1, xor_rr(0, 9), mov_ri(8, 1099511628211), imul_rr(0, 8), mov_ri(1, 0), label("rt_vh_vloop"), cmp_rr(1, 9), jcc("ae", "rt_vh_ret"), cmp_ri(1, 32), jcc("ae", "rt_vh_ret"), push(7), push(6), push(1), push(9), push(0), lea_rm(10, 7, 11), mov_rx64(7, 10, 1), call("rt_val_hash_d"), pop(2), pop(9), pop(1), pop(6), pop(7), mov_ri(8, 1099511628211), xor_rr(2, 0), imul_rr(2, 8), mov_rr(0, 2), add_ri(1, 1), jmp("rt_vh_vloop"), label("rt_vh_tag5_identity"), mov_rr(7, 8), jmp("rt_vh_imm"), label("rt_vh_pid"), mov_rm(7, 7, 3), jmp("rt_vh_imm"), label("rt_vh_future"), mov_ri(7, 45061), jmp("rt_vh_imm"), label("rt_vh_slice"), mov_rm(9, 7, 19), xa_rt_emit_vh_charge_onto("rt_vh_slfok"), mov_rrip(11, "rt_hash_seed"), mov_rm(9, 7, 19), mov_rm(1, 7, 11), mov_rm(10, 7, 3), lea_rm(10, 10, 14), add_rr(10, 1), jmp("rt_vh_sloop"), label("rt_vh_f64"), mov_rm(7, 7, 3), mov_rr(2, 7), shl_ri(2, 1), cmp_ri(2, 0), jcc("ne", "rt_vh_imm"), mov_ri(7, 0), jmp("rt_vh_imm"), label("rt_vh_map"), cmp_ri(6, 0), jcc("le", "rt_vh_dlim"), sub_ri(6, 1), mov_rm(0, 7, 3), mov_ri(8, 1099511628211), imul_rr(0, 8), mov_ri(8, -7046029254386353131), xor_rr(0, 8), mov_rm(7, 7, 11), cmp_ri(7, 7), jcc("e", "rt_vh_ret"), mov_rr(2, 0), label("rt_hnode_hash_acc"), mov_rm(8, 7, -5), shr_ri(8, 8), sub_ri(8, 16), shr_ri(8, 3), mov_ri(9, 0), label("rt_vhm_loop"), call("rt_sandbox_tick"), cmp_rr(9, 8), jcc("ae", "rt_vhm_done"), lea_rm(10, 7, 11), mov_rx64(11, 10, 9), mov_rr(1, 11), and_ri(1, 7), cmp_ri(1, 1), jcc("e", "rt_vhm_pair"), push(7), push(6), push(8), push(9), mov_rr(7, 11), call("rt_hnode_hash_acc"), mov_rr(2, 0), pop(9), pop(8), pop(6), pop(7), jmp("rt_vhm_next"), label("rt_vhm_pair"), push(7), push(6), push(2), push(8), push(9), push(11), mov_rm(7, 11, 7), call("rt_val_hash_d"), mov_rm(11, 4, 0), mov_rm(6, 4, 32), push(0), mov_rm(7, 11, 15), call("rt_val_hash_d"), pop(1), pop(11), pop(9), pop(8), pop(2), pop(6), pop(7), mov_ri(10, 1099511628211), imul_rr(1, 10), xor_rr(1, 0), imul_rr(1, 10), add_rr(2, 1), label("rt_vhm_next"), add_ri(9, 1), jmp("rt_vhm_loop"), label("rt_vhm_done"), mov_rr(0, 2), ret(), fun xa_rt_emit_val_hash_extra_onto/1).

%% Emits raw f64 (normalizing -0.0 to +0.0) and raw i64 (matching fixnum/2-limb BigInt hash) element hashers for unboxed structs.
xa_rt_emit_vh_raw_elems_onto(Acc) ->
    xa_asm(Acc, label("rt_vh_raw_f64"), mov_rr(2, 7), shl_ri(2, 1), cmp_ri(2, 0), jcc("ne", "rt_vh_imm"), mov_ri(7, 0), jmp("rt_vh_imm"), label("rt_vh_raw_i64"), mov_ri(0, 1152921504606846975), cmp_rr(7, 0), jcc("g", "rt_vh_ri64_big"), mov_ri(0, -1152921504606846976), cmp_rr(7, 0), jcc("l", "rt_vh_ri64_big"), shl_ri(7, 3), jmp("rt_vh_imm"), label("rt_vh_ri64_big"), mov_ri(9, 1), cmp_ri(7, 0), jcc("ge", "rt_vh_ri64_pos"), mov_ri(9, -1), neg_r(7), label("rt_vh_ri64_pos"), fun xa_rt_emit_fnv_init_r11_onto/1, mov_ri(8, 1099511628211), xor_rr(0, 9), imul_rr(0, 8), xor_ri(0, 2), imul_rr(0, 8), mov_rr32(10, 7), xor_rr(0, 10), imul_rr(0, 8), shr_ri(7, 32), xor_rr(0, 7), imul_rr(0, 8), ret()).

%% Emits structural hashing for unboxed structs (120/152) matching the boxed-vec hash so cross-representation keys collide consistently.
xa_rt_emit_vh_raws_struct_onto(Lbl, ElemFn, Acc) ->
    xa_asm(Acc, label(Lbl), cmp_ri(6, 0), jcc("le", "rt_vh_dlim"), sub_ri(6, 1), mov_rm(9, 7, -5), shr_ri(9, 8), sub_ri(9, 8), shr_ri(9, 3), fun xa_rt_emit_fnv_init_r11_onto/1, xor_rr(0, 9), mov_ri(8, 1099511628211), imul_rr(0, 8), cmp_ri(9, 0), jcc("le", "rt_vh_ret"), push(7), push(6), push(9), push(0), mov_rm(7, 7, 3), call("rt_val_hash_d"), pop(2), pop(9), pop(6), pop(7), mov_ri(8, 1099511628211), xor_rr(2, 0), imul_rr(2, 8), mov_rr(0, 2), mov_ri(1, 1), label((Lbl ++ "_loop")), cmp_rr(1, 9), jcc("ae", "rt_vh_ret"), cmp_ri(1, 32), jcc("ae", "rt_vh_ret"), push(7), push(6), push(1), push(9), push(0), lea_rm(10, 7, 3), mov_rx64(7, 10, 1), call(ElemFn), pop(2), pop(9), pop(1), pop(6), pop(7), mov_ri(8, 1099511628211), xor_rr(2, 0), imul_rr(2, 8), mov_rr(0, 2), add_ri(1, 1), jmp((Lbl ++ "_loop"))).

%% Emits value hashers for i64-vec, raw struct elements, f64-vec, and remaining packed vector types.
xa_rt_emit_val_hash_extra_onto(Acc) ->
    xa_asm(Acc, label("rt_vh_i64v"), mov_rm(9, 7, 3), 'xa-rt-emit-fnv-init-onto', xor_rr(0, 9), mov_ri(8, 1099511628211), imul_rr(0, 8), lea_rm(10, 7, 11), mov_ri(1, 0), label("rt_vh_i64_loop"), cmp_rr(1, 9), jcc("ae", "rt_vh_ret"), cmp_ri(1, 32), jcc("ae", "rt_vh_ret"), mov_rx64(2, 10, 1), xor_rr(0, 2), imul_rr(0, 8), add_ri(1, 1), jmp("rt_vh_i64_loop"), fun xa_rt_emit_vh_raw_elems_onto/1, fun xa_rt_emit_vh_f64v_onto/1, fun xa_rt_emit_vh_i64s_onto/1).

%% Dispatches tag-5 subtags 88 (f32-vec), 184 (i32-vec), and 248 (u8-vec) inside rt_val_hash_d.
xa_rt_emit_vh_pvec_disp_onto(Acc) ->
    xa_asm(Acc, cmp_ri(8, 88), jcc("e", "rt_vh_f32v"), cmp_ri(8, 184), jcc("e", "rt_vh_i32v"), cmp_ri(8, 248), jcc("e", "rt_vh_u8v")).

%% Emits a salted, 32-element-capped FNV-1a hash loop for u8-vec, i32-vec, or -0.0-normalized f32-vec.
xa_rt_emit_vh_pvec_kind_onto(Lbl, LoopLbl, NormLbl, Salt, Kind, Acc) ->
    Buf = xa_asm(Acc, label(Lbl)),
    Buf_1 = xa_asm(Buf, mov_rm(9, 7, 3)),
    Buf_2 = xa_rt_emit_fnv_init_onto(Buf_1),
    Buf_3 = xa_asm(Buf_2, mov_ri(8, 1099511628211)),
    Buf_4 = xa_asm(Buf_3, xor_ri(0, Salt)),
    Buf_5 = xa_asm(Buf_4, imul_rr(0, 8)),
    Buf_6 = xa_asm(Buf_5, xor_rr(0, 9)),
    Buf_7 = xa_asm(Buf_6, imul_rr(0, 8)),
    Buf_8 = xa_asm(Buf_7, lea_rm(10, 7, 11)),
    Buf_9 = xa_asm(Buf_8, mov_ri(1, 0)),
    Buf_10 = xa_asm(Buf_9, label(LoopLbl)),
    Buf_11 = xa_asm(Buf_10, cmp_rr(1, 9)),
    Buf_12 = xa_asm(Buf_11, jcc("ae", "rt_vh_ret")),
    Buf_13 = xa_asm(Buf_12, cmp_ri(1, 32)),
    Buf_14 = xa_asm(Buf_13, jcc("ae", "rt_vh_ret")),
    xa_asm(case (Kind =:= 0) of
    true -> xa_asm(Buf_14, movzx_rx8(2, 10, 1));
    false -> case (Kind =:= 1) of
        true -> xa_asm(Buf_14, movsxd_rx32(2, 10, 1));
        false -> xa_asm(Buf_14, mov_rx32(2, 10, 1), mov_rr(11, 2), shl_ri(11, 33), cmp_ri(11, 0), jcc("ne", NormLbl), mov_ri(2, 0), label(NormLbl))
    end
end, xor_rr(0, 2), imul_rr(0, 8), add_ri(1, 1), jmp(LoopLbl)).

%% Instantiates value hashers for packed f32-vec, i32-vec, and u8-vec.
xa_rt_emit_vh_pvec_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_vh_pvec_kind_onto("rt_vh_f32v", "rt_vh_f32_loop", "rt_vh_f32_nz", 88, 2, _Th1),
    _Th3 = xa_rt_emit_vh_pvec_kind_onto("rt_vh_i32v", "rt_vh_i32_loop", "", 184, 1, _Th2),
    xa_rt_emit_vh_pvec_kind_onto("rt_vh_u8v", "rt_vh_u8_loop", "", 248, 0, _Th3).

%% Emits struct hashers for raw f64/i64 structs (120/152) and chains packed-vector hashers.
xa_rt_emit_vh_i64s_onto(Acc) ->
    Buf = xa_rt_emit_vh_raws_struct_onto("rt_vh_f64s", "rt_vh_raw_f64", Acc),
    xa_rt_emit_vh_pvec_onto(xa_rt_emit_vh_raws_struct_onto("rt_vh_i64s", "rt_vh_raw_i64", Buf)).

%% Emits persistent 32-way HAMT primitives: rt_hnode_finish (old-gen remset), map/hnode constructors, replace/insert/remove, and merge2.
xa_rt_emit_map_helpers_onto(Acc) ->
    xa_asm(Acc, label("rt_err_not_map"), lea_rip(7, "rt_msg_not_map"), jmp("rt_fatal"), label("rt_hnode_finish"), mov_rgs(8, 16), cmp_rr(7, 8), jcc("b", "rt_hnf_ten"), mov_rgs(8, 24), cmp_rr(7, 8), jcc("b", "rt_hnf_done"), label("rt_hnf_ten"), push(7), mov_rm(1, 7, 0), shr_ri(1, 8), add_rr(1, 7), lea_rm(8, 7, 16), label("rt_hnf_loop"), cmp_rr(8, 1), jcc("ae", "rt_hnf_pop"), push(8), push(1), mov_rr(7, 8), mov_rm(6, 8, 0), call("rt_rem_slot"), pop(1), pop(8), add_ri(8, 8), jmp("rt_hnf_loop"), label("rt_hnf_pop"), pop(7), label("rt_hnf_done"), lea_rm(0, 7, 5), ret(), label("rt_map_alloc"), lea_rm(10, 12, 24), cmp_rr(10, 13), jcc("a", "rt_ma_slow"), mov_rr(0, 12), mov_rr(12, 10), mov_ri(1, 6312), mov_mr(0, 0, 1), mov_mr(0, 8, 7), mov_mr(0, 16, 6), add_ri(0, 5), ret(), label("rt_ma_slow"), xa_rt_pro_with(4, 16), mov_mr(5, -40, 6), mov_mr(5, -48, 7), mov_ri(7, 24), call("rt_alloc"), mov_ri(1, 6312), mov_mr(0, 0, 1), mov_rm(1, 5, -48), mov_mr(0, 8, 1), mov_rm(6, 5, -40), mov_mr(0, 16, 6), add_ri(0, 5), 'xa-rt-epi-onto', label("rt_hnode_mk1"), lea_rm(10, 12, 24), cmp_rr(10, 13), jcc("a", "rt_hmk1_slow"), mov_rr(0, 12), mov_rr(12, 10), mov_ri(1, 6376), mov_mr(0, 0, 1), mov_mr(0, 8, 7), mov_mr(0, 16, 6), add_ri(0, 5), ret(), label("rt_hmk1_slow"), xa_rt_pro_with(4, 16), mov_mr(5, -40, 6), mov_mr(5, -48, 7), mov_ri(7, 24), call("rt_alloc"), mov_ri(1, 6376), mov_mr(0, 0, 1), mov_rm(1, 5, -48), mov_mr(0, 8, 1), mov_rm(6, 5, -40), mov_mr(0, 16, 6), mov_rr(7, 0), call("rt_hnode_finish"), 'xa-rt-epi-onto', label("rt_hnode_mk2"), lea_rm(10, 12, 32), cmp_rr(10, 13), jcc("a", "rt_hmk2_slow"), mov_rr(0, 12), mov_rr(12, 10), mov_ri(1, 8424), mov_mr(0, 0, 1), mov_mr(0, 8, 7), mov_mr(0, 16, 6), mov_mr(0, 24, 2), add_ri(0, 5), ret(), label("rt_hmk2_slow"), xa_rt_pro_with(5, 16), mov_mr(5, -40, 6), mov_mr(5, -48, 2), mov_mr(5, -56, 7), mov_ri(7, 32), call("rt_alloc"), mov_ri(1, 8424), mov_mr(0, 0, 1), mov_rm(1, 5, -56), mov_mr(0, 8, 1), mov_rm(6, 5, -40), mov_mr(0, 16, 6), mov_rm(2, 5, -48), mov_mr(0, 24, 2), mov_rr(7, 0), call("rt_hnode_finish"), 'xa-rt-epi-onto', label("rt_hnode_replace"), mov_rm(8, 7, -5), shr_ri(8, 8), mov_rr(10, 12), add_rr(10, 8), cmp_rr(10, 13), jcc("a", "rt_hnr_slow"), mov_rr(0, 12), mov_rr(12, 10), lea_rm(11, 7, -5), mov_rr(9, 0), label("rt_hnr_flp"), mov_rm(1, 11, 0), mov_mr(9, 0, 1), add_ri(11, 8), add_ri(9, 8), sub_ri(8, 8), jcc("ne", "rt_hnr_flp"), lea_rm(8, 0, 16), mov_xr64(8, 6, 2), add_ri(0, 5), ret(), label("rt_hnr_slow"), xa_rt_pro_with(5, 16), mov_mr(5, -40, 7), mov_mr(5, -48, 2), mov_mr(5, -56, 6), mov_rm(7, 7, -5), shr_ri(7, 8), mov_mr(5, -64, 7), call("rt_alloc"), mov_rm(6, 5, -40), sub_ri(6, 5), mov_rr(7, 0), mov_rm(1, 5, -64), shr_ri(1, 3), rep_movsq(), mov_rm(2, 5, -48), mov_rm(1, 5, -56), lea_rm(8, 0, 16), mov_xr64(8, 1, 2), mov_rr(7, 0), call("rt_hnode_finish"), 'xa-rt-epi-onto', label("rt_hnode_insert"), mov_rm(8, 7, -5), shr_ri(8, 8), lea_rm(9, 8, 8), mov_rr(10, 12), add_rr(10, 9), cmp_rr(10, 13), jcc("a", "rt_hni_slow"), mov_rr(0, 12), mov_rr(12, 10), shl_ri(9, 8), or_ri(9, 232), mov_mr(0, 0, 9), mov_mr(0, 8, 1), sub_ri(8, 16), shr_ri(8, 3), sub_rr(8, 6), lea_rm(11, 7, 11), lea_rm(10, 0, 16), cmp_ri(6, 0), jcc("e", "rt_hni_fmid"), label("rt_hni_fpre"), mov_rm(9, 11, 0), mov_mr(10, 0, 9), add_ri(11, 8), add_ri(10, 8), sub_ri(6, 1), jcc("ne", "rt_hni_fpre"), label("rt_hni_fmid"), mov_mr(10, 0, 2), add_ri(10, 8), cmp_ri(8, 0), jcc("e", "rt_hni_fdone"), label("rt_hni_fsuf"), mov_rm(9, 11, 0), mov_mr(10, 0, 9), add_ri(11, 8), add_ri(10, 8), sub_ri(8, 1), jcc("ne", "rt_hni_fsuf"), label("rt_hni_fdone"), add_ri(0, 5), ret(), label("rt_hni_slow"), xa_rt_pro_with(5, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 2), mov_mr(5, -56, 6), mov_mr(5, -64, 1), mov_rm(8, 7, -5), shr_ri(8, 8), mov_rr(9, 8), sub_ri(9, 16), shr_ri(9, 3), mov_mr(5, -72, 9), add_ri(8, 8), mov_mr(5, -80, 8), mov_rr(7, 8), call("rt_alloc"), mov_rm(2, 5, -80), shl_ri(2, 8), or_ri(2, 232), mov_mr(0, 0, 2), mov_rm(2, 5, -64), mov_mr(0, 8, 2), mov_rm(8, 5, -40), lea_rm(6, 8, 11), lea_rm(7, 0, 16), mov_rm(1, 5, -56), rep_movsq(), mov_rm(2, 5, -48), mov_mr(7, 0, 2), add_ri(7, 8), mov_rm(1, 5, -72), mov_rm(9, 5, -56), sub_rr(1, 9), rep_movsq(), mov_rr(7, 0), call("rt_hnode_finish"), 'xa-rt-epi-onto', label("rt_hnode_remove"), xa_rt_pro_with(4, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 2), mov_rm(8, 7, -5), shr_ri(8, 8), mov_rr(9, 8), sub_ri(9, 16), shr_ri(9, 3), mov_mr(5, -64, 9), sub_ri(8, 8), mov_mr(5, -72, 8), mov_rr(7, 8), call("rt_alloc"), mov_rm(2, 5, -72), shl_ri(2, 8), or_ri(2, 232), mov_mr(0, 0, 2), mov_rm(2, 5, -56), mov_mr(0, 8, 2), mov_rm(8, 5, -40), lea_rm(6, 8, 11), lea_rm(7, 0, 16), mov_rm(1, 5, -48), rep_movsq(), add_ri(6, 8), mov_rm(1, 5, -64), mov_rm(9, 5, -48), sub_rr(1, 9), sub_ri(1, 1), rep_movsq(), mov_rr(7, 0), call("rt_hnode_finish"), 'xa-rt-epi-onto', label("rt_hnode_merge2"), xa_rt_pro_with(5, 48), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 2), mov_mr(5, -64, 1), mov_mr(5, -72, 8), cmp_ri(8, 65), jcc("l", "rt_hm2_trie"), mov_ri(7, 4294967296), mov_rm(6, 5, -40), mov_rm(2, 5, -48), call("rt_hnode_mk2"), 'xa-rt-epi-onto', label("rt_hm2_trie"), mov_rr(0, 2), mov_rr(1, 8), shr_rcl(0), and_ri(0, 31), mov_rm(9, 5, -64), shr_rcl(9), and_ri(9, 31), cmp_rr(0, 9), jcc("ne", "rt_hm2_diff"), mov_mr(5, -80, 0), mov_rm(7, 5, -40), mov_rm(6, 5, -48), mov_rm(2, 5, -56), mov_rm(1, 5, -64), mov_rm(8, 5, -72), add_ri(8, 5), call("rt_hnode_merge2"), mov_rm(1, 5, -80), mov_ri(7, 1), shl_rcl(7), mov_rr(6, 0), call("rt_hnode_mk1"), 'xa-rt-epi-onto', label("rt_hm2_diff"), mov_rr(1, 0), mov_ri(10, 1), shl_rcl(10), mov_rr(1, 9), mov_ri(11, 1), shl_rcl(11), or_rr(10, 11), mov_rr(7, 10), cmp_rr(0, 9), jcc("g", "rt_hm2_swap"), mov_rm(6, 5, -40), mov_rm(2, 5, -48), jmp("rt_hm2_mk2"), label("rt_hm2_swap"), mov_rm(6, 5, -48), mov_rm(2, 5, -40), label("rt_hm2_mk2"), call("rt_hnode_mk2"), 'xa-rt-epi-onto').

%% Finishes equal-length HAMT map equality by testing whether map A's root hnode is a key/value subset of map B.
xa_rt_emit_map_eq_body_onto(Acc) ->
    xa_asm(Acc, mov_rm(7, 7, 11), call("rt_hnode_subset"), cmp_ri(0, 0), jcc("ne", "rt_eqb_yes"), jmp("rt_eqb_no")).

%% Emits the loop-back jump and boolean 1/0 return tails for rt_hnode_subset.
xa_rt_emit_hns_ret_onto(Acc) ->
    xa_asm(Acc, jmp("rt_hsub_loop"), label("rt_hns_yes"), mov_ri(0, 1), ret(), label("rt_hns_no"), mov_ri(0, 0), ret()).

%% Computes the hash of lookup key rsi into r9 with inline fast paths for symbols, strings, and fixnums, falling back to rt_val_hash.
xa_rt_emit_hash_rsi_r9_onto(Pfx, Acc) ->
    xa_asm(Acc, mov_rr(1, 6), and_ri(1, 7), cmp_ri(1, 3), jcc("ne", (Pfx ++ "_hstr")), mov_rm(9, 6, 13), jmp((Pfx ++ "_hdone")), label((Pfx ++ "_hstr")), cmp_ri(1, 2), jcc("ne", (Pfx ++ "_hfix")), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", (Pfx ++ "_hslow")), push(8), mov_rrip(11, "rt_hash_seed"), mov_rm(9, 6, 6), lea_rm(10, 6, 14), call("rt_vh_sloop"), pop(8), mov_rr(9, 0), jmp((Pfx ++ "_hdone")), label((Pfx ++ "_hfix")), cmp_ri(1, 0), jcc("ne", (Pfx ++ "_hslow")), mov_rr(0, 6), mov_rrip(10, "rt_hash_seed"), xor_rr(0, 10), mov_rr(2, 0), shr_ri(2, 3), xor_rr(0, 2), mov_ri(10, 1099511628211), imul_rr(0, 10), mov_rr(2, 0), shr_ri(2, 33), xor_rr(0, 2), imul_rr(0, 10), mov_rr(2, 0), shr_ri(2, 29), xor_rr(0, 2), mov_rr(9, 0), jmp((Pfx ++ "_hdone")), label((Pfx ++ "_hslow")), push(8), push(6), mov_rr(7, 6), call("rt_val_hash"), pop(6), pop(8), mov_rr(9, 0), label((Pfx ++ "_hdone"))).

%% Short-circuits structural rt_equal_bool when a non-identical key in rsi is a fixnum or interned symbol.
xa_rt_emit_eq_skip_rsi_onto(MissLbl, Acc) ->
    xa_asm(Acc, mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 0), jcc("e", MissLbl), cmp_ri(0, 3), jcc("e", MissLbl)).

%% Emits one bitmap-indexed 5-bit HAMT trie descent step using popcnt, branching on collision nodes, misses, or leaf pairs.
xa_rt_emit_hamt_step_onto(Pfx, MissLbl, Acc) ->
    xa_asm(Acc, label((Pfx ++ "_loop")), mov_rm(11, 8, 3), test_rr(11, 10), jcc("ne", (Pfx ++ "_coll")), mov_rr(1, 9), and_ri(1, 31), mov_ri(2, 1), shl_rcl(2), test_rr(11, 2), jcc("e", MissLbl), sub_ri(2, 1), and_rr(2, 11), popcnt_rr(2, 2), lea_rm(0, 8, 11), mov_rx64(2, 0, 2), mov_rr(8, 2), shr_ri(9, 5), test_ri(2, 4), jcc("ne", (Pfx ++ "_loop"))).

%% Emits the linear scan prologue over a HAMT hash-collision bucket node (bitmap bit 32 set).
xa_rt_emit_coll_hdr_onto(Pfx, MissLbl, Acc) ->
    xa_asm(Acc, label((Pfx ++ "_coll")), mov_rm(9, 8, -5), shr_ri(9, 8), sub_ri(9, 16), shr_ri(9, 3), lea_rm(8, 8, 11), mov_ri(10, 0), label((Pfx ++ "_cloop")), cmp_rr(10, 9), jcc("ae", MissLbl), mov_rx64(2, 8, 10)).

%% Emits the lookup hit return sequence yielding the raw pair, mapped value, or rt_val_t depending on mode.
xa_rt_emit_map_hit_onto(HitLbl, Mode, Acc) ->
    Buf = xa_asm(Acc, label(HitLbl)),
    Buf_1 = case (Mode =:= "pair") of
        true -> xa_asm(Buf, mov_rr(0, 2));
        false -> case (Mode =:= "get") of
            true -> xa_asm(Buf, mov_rm(0, 2, 15));
            false -> xa_asm(Buf, mov_rrip(0, "rt_val_t"))
        end
    end,
    xa_asm(Buf_1, ret()).

%% Emits the lookup miss return sequence yielding 0 (internal pair find) or tagged nil (7).
xa_rt_emit_map_miss_onto(MissLbl, Mode, Acc) ->
    xa_asm(Acc, label(MissLbl), mov_ri(0, case (Mode =:= "pair") of
    true -> 0;
    false -> 7
end), ret()).

%% Emits a complete HAMT lookup routine (pair, get, or has) with trie descent, equality checks, and collision-bucket scan.
xa_rt_emit_map_lookup_onto(Lbl, Pfx, Mode, Acc) ->
    HitLbl = (Pfx ++ "_hit"),
    MissLbl = (Pfx ++ "_miss"),
    xa_asm(Acc, label(Lbl), mov_rm(8, 7, 11), cmp_ri(8, 7), jcc("e", MissLbl), xa_rt_emit_hash_rsi_r9_onto(Pfx), mov_ri(10, 4294967296), xa_rt_emit_hamt_step_onto(Pfx, MissLbl), label((Pfx ++ "_leaf")), mov_rm(7, 2, 7), xa_rt_emit_eqb_identity_onto(7, 6, 0, HitLbl, (Pfx ++ "_lcmp")), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", (Pfx ++ "_lnotstr")), mov_rr(1, 7), and_ri(1, 7), cmp_ri(1, 2), jcc("ne", MissLbl), mov_rm(8, 7, 6), mov_rm(9, 6, 6), cmp_rr(8, 9), jcc("ne", MissLbl), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", (Pfx ++ "_lcall_eqb")), lea_rm(7, 7, 14), lea_rm(6, 6, 14), cmp_ri(8, 8), jcc("b", (Pfx ++ "_lslt8")), cmp_ri(8, 16), jcc("a", (Pfx ++ "_ls16")), mov_rm(0, 7, 0), mov_rm(11, 6, 0), xor_rr(0, 11), add_rr(7, 8), add_rr(6, 8), mov_rm(1, 7, -8), mov_rm(9, 6, -8), xor_rr(1, 9), or_rr(0, 1), jcc("e", HitLbl), jmp(MissLbl), label((Pfx ++ "_ls16")), movdqu_xm(0, 7, 0), movdqu_xm(1, 6, 0), pcmpeqb_xx(0, 1), pmovmskb_rx(0, 0), cmp_ri(0, 65535), jcc("ne", MissLbl), add_ri(7, 16), add_ri(6, 16), sub_ri(8, 16), cmp_ri(8, 16), jcc("a", (Pfx ++ "_ls16")), add_rr(7, 8), add_rr(6, 8), movdqu_xm(0, 7, -16), movdqu_xm(1, 6, -16), pcmpeqb_xx(0, 1), pmovmskb_rx(0, 0), cmp_ri(0, 65535), jcc("e", HitLbl), jmp(MissLbl), label((Pfx ++ "_lslt8")), cmp_ri(8, 4), jcc("b", (Pfx ++ "_ls1")), mov_rm32(0, 7, 0), mov_rm32(11, 6, 0), xor_rr(0, 11), add_rr(7, 8), add_rr(6, 8), mov_rm32(1, 7, -4), mov_rm32(9, 6, -4), xor_rr(1, 9), or_rr(0, 1), jcc("e", HitLbl), jmp(MissLbl), label((Pfx ++ "_ls1")), cmp_ri(8, 0), jcc("e", HitLbl), movzx_rm8(0, 7, 0), movzx_rm8(11, 6, 0), xor_rr(0, 11), mov_rr(10, 8), shr_ri(10, 1), movzx_rx8(1, 7, 10), movzx_rx8(9, 6, 10), xor_rr(1, 9), or_rr(0, 1), add_rr(7, 8), add_rr(6, 8), movzx_rm8(1, 7, -1), movzx_rm8(9, 6, -1), xor_rr(1, 9), or_rr(0, 1), jcc("e", HitLbl), jmp(MissLbl), label((Pfx ++ "_lnotstr")), cmp_ri(0, 0), jcc("e", MissLbl), cmp_ri(0, 3), jcc("e", MissLbl), label((Pfx ++ "_lcall_eqb")), push(2), call("rt_equal_bool"), pop(2), cmp_ri(0, 0), jcc("ne", HitLbl), jmp(MissLbl), xa_rt_emit_coll_hdr_onto(Pfx, MissLbl), mov_rm(7, 2, 7), xa_rt_emit_eqb_identity_onto(7, 6, 0, HitLbl, (Pfx ++ "_ccmp")), xa_rt_emit_eq_skip_rsi_onto((Pfx ++ "_cnext")), push(8), push(9), push(10), push(2), push(6), call("rt_equal_bool"), pop(6), pop(2), pop(10), pop(9), pop(8), cmp_ri(0, 0), jcc("ne", HitLbl), label((Pfx ++ "_cnext")), add_ri(10, 1), call("rt_sandbox_tick"), jmp((Pfx ++ "_cloop")), xa_rt_emit_map_hit_onto(HitLbl, Mode), xa_rt_emit_map_miss_onto(MissLbl, Mode)).

%% Emits a specialized symbol-key HAMT lookup using the symbol's cached hash and pointer-identity comparisons only.
xa_rt_emit_map_sym_lookup_onto(Lbl, Pfx, Mode, Acc) ->
    HitLbl = (Pfx ++ "_hit"),
    MissLbl = (Pfx ++ "_miss"),
    xa_asm(Acc, label(Lbl), mov_rm(8, 7, 11), cmp_ri(8, 7), jcc("e", MissLbl), mov_rm(9, 6, 13), mov_ri(10, 4294967296), xa_rt_emit_hamt_step_onto(Pfx, MissLbl), label((Pfx ++ "_leaf")), mov_rm(0, 2, 7), cmp_rr(0, 6), jcc("ne", MissLbl), xa_rt_emit_map_hit_onto(HitLbl, Mode), xa_rt_emit_coll_hdr_onto(Pfx, MissLbl), mov_rm(0, 2, 7), cmp_rr(0, 6), jcc("e", HitLbl), add_ri(10, 1), call("rt_sandbox_tick"), jmp((Pfx ++ "_cloop")), xa_rt_emit_map_miss_onto(MissLbl, Mode)).

%% Emits rt_map_find_pair, rt_map_equal_bool/rt_hnode_subset, make-map, mapp, map-len, map-get/has, and symbol-specialized lookups.
xa_rt_emit_map_find_onto(Acc) ->
    xa_asm(Acc, xa_rt_emit_map_lookup_onto("rt_map_find_pair", "rt_mfp", "pair"), label("rt_map_equal_bool"), fun xa_rt_emit_map_eq_body_onto/1, label("rt_hnode_subset"), mov_rm(8, 7, -5), shr_ri(8, 8), sub_ri(8, 16), shr_ri(8, 3), mov_ri(9, 0), label("rt_hsub_loop"), call("rt_sandbox_tick"), cmp_rr(9, 8), jcc("ae", "rt_hns_yes"), lea_rm(10, 7, 11), mov_rx64(11, 10, 9), mov_rr(1, 11), and_ri(1, 7), cmp_ri(1, 1), jcc("e", "rt_hsub_pair"), push(7), push(6), push(8), push(9), mov_rr(7, 11), call("rt_hnode_subset"), pop(9), pop(8), pop(6), pop(7), cmp_ri(0, 0), jcc("e", "rt_hns_no"), jmp("rt_hsub_next"), label("rt_hsub_pair"), push(7), push(6), push(8), push(9), push(11), mov_rr(7, 6), mov_rm(6, 11, 7), call("rt_map_find_pair"), pop(11), pop(9), pop(8), pop(6), pop(7), cmp_ri(0, 0), jcc("e", "rt_hns_no"), mov_rm(10, 11, 15), mov_rm(0, 0, 15), xa_rt_emit_eqb_identity_onto(10, 0, 1, "rt_hsub_next", "rt_hsub_value"), push(7), push(6), push(8), push(9), mov_rr(7, 10), mov_rr(6, 0), call("rt_equal_bool"), pop(9), pop(8), pop(6), pop(7), cmp_ri(0, 0), jcc("e", "rt_hns_no"), label("rt_hsub_next"), add_ri(9, 1), fun xa_rt_emit_hns_ret_onto/1, label("rt_b_make_map"), mov_rrip(0, "rt_val_empty_map"), ret(), label("rt_b_mapp"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_ret_nil"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_map_len"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_not_map"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("ne", "rt_err_not_map"), mov_rm(0, 7, 3), shl_ri(0, 3), ret(), label("rt_b_map_get"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_not_map"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("ne", "rt_err_not_map"), xa_rt_emit_map_lookup_onto("rt_b_map_get_raw", "rt_mgr", "get"), label("rt_b_map_has"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_not_map"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("ne", "rt_err_not_map"), xa_rt_emit_map_lookup_onto("rt_b_map_has_raw", "rt_mhr", "has"), xa_rt_emit_map_sym_lookup_onto("rt_b_map_get_sym_raw", "rt_mgsy", "get"), xa_rt_emit_map_sym_lookup_onto("rt_b_map_has_sym_raw", "rt_mhsy", "has")).

%% Emits persistent HAMT insertion (rt_hnode_put and rt_b_map_put) handling bitmap expansion, leaf splits, and collision buckets.
xa_rt_emit_map_put_onto(Acc) ->
    xa_asm(Acc, label("rt_hnode_put"), xa_rt_pro_with(7, 48), mov_mr(5, -40, 7), mov_mr(5, -48, 1), mov_mr(5, -56, 8), mov_mr(5, -72, 6), mov_mr(5, -80, 2), mov_rm(11, 7, 3), mov_mr(5, -88, 11), mov_ri(0, 4294967296), test_rr(11, 0), jcc("ne", "rt_hp_coll"), mov_rr(0, 6), mov_rr(1, 2), shr_rcl(0), and_ri(0, 31), mov_rr(1, 0), mov_ri(9, 1), shl_rcl(9), mov_mr(5, -96, 9), mov_rr(10, 9), sub_ri(10, 1), and_rr(10, 11), popcnt_rr(10, 10), mov_mr(5, -104, 10), test_rr(11, 9), jcc("e", "rt_hp_absent"), lea_rm(8, 7, 11), mov_rx64(9, 8, 10), test_ri(9, 4), jcc("ne", "rt_hp_child"), mov_mr(5, -64, 9), mov_rm(7, 9, 7), mov_rm(6, 5, -48), xa_rt_emit_eqb_identity_onto(7, 6, 0, "rt_hp_leaf_upd", "rt_hp_lcmp"), call("rt_equal_bool"), cmp_ri(0, 0), jcc("ne", "rt_hp_leaf_upd"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), call("rt_b_cons"), mov_mr(5, -48, 0), mov_rm(8, 5, -64), mov_rm(7, 8, 7), call("rt_val_hash"), mov_rm(7, 5, -64), mov_rm(6, 5, -48), mov_rr(2, 0), mov_rm(1, 5, -72), mov_rm(8, 5, -80), add_ri(8, 5), call("rt_hnode_merge2"), mov_rm(7, 5, -40), mov_rm(6, 5, -104), mov_rr(2, 0), call("rt_hnode_replace"), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_hp_absent"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), call("rt_b_cons"), mov_rm(7, 5, -40), mov_rm(6, 5, -104), mov_rr(2, 0), mov_rm(1, 5, -88), mov_rm(8, 5, -96), or_rr(1, 8), call("rt_hnode_insert"), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_hp_leaf_upd"), mov_rm(8, 5, -64), mov_rm(9, 8, 15), mov_rm(6, 5, -56), cmp_rr(9, 6), jcc("e", "rt_hp_noop"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), call("rt_b_cons"), mov_rm(7, 5, -40), mov_rm(6, 5, -104), mov_rr(2, 0), call("rt_hnode_replace"), mov_ri(2, 0), 'xa-rt-epi-onto', label("rt_hp_noop"), mov_rm(0, 5, -40), mov_ri(2, 0), 'xa-rt-epi-onto', label("rt_hp_child"), mov_mr(5, -64, 9), mov_rr(7, 9), mov_rm(6, 5, -72), mov_rm(2, 5, -80), add_ri(2, 5), mov_rm(1, 5, -48), mov_rm(8, 5, -56), call("rt_hnode_put"), mov_rm(9, 5, -64), cmp_rr(0, 9), jcc("e", "rt_hp_noop"), mov_mr(5, -112, 2), mov_rm(7, 5, -40), mov_rm(6, 5, -104), mov_rr(2, 0), call("rt_hnode_replace"), mov_rm(2, 5, -112), 'xa-rt-epi-onto', label("rt_hp_coll"), mov_rm(0, 7, -5), shr_ri(0, 8), sub_ri(0, 16), shr_ri(0, 3), mov_mr(5, -112, 0), mov_ri(0, 0), mov_mr(5, -104, 0), label("rt_hp_cloop"), mov_rm(8, 5, -104), mov_rm(9, 5, -112), cmp_rr(8, 9), jcc("ae", "rt_hp_capp"), mov_rm(10, 5, -40), lea_rm(11, 10, 11), mov_rx64(11, 11, 8), mov_mr(5, -64, 11), mov_rm(7, 11, 7), mov_rm(6, 5, -48), xa_rt_emit_eqb_identity_onto(7, 6, 0, "rt_hp_leaf_upd", "rt_hp_ccmp"), call("rt_equal_bool"), cmp_ri(0, 0), jcc("ne", "rt_hp_leaf_upd"), mov_rm(8, 5, -104), add_ri(8, 1), mov_mr(5, -104, 8), jmp("rt_hp_cloop"), label("rt_hp_capp"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), call("rt_b_cons"), mov_rm(7, 5, -40), mov_rm(6, 5, -112), mov_rr(2, 0), mov_ri(1, 4294967296), call("rt_hnode_insert"), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_b_map_put"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_not_map"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("ne", "rt_err_not_map"), xa_rt_pro_with(6, 16), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 2), xa_rt_emit_hash_rsi_r9_onto("rt_mp"), mov_mr(5, -64, 9), mov_rm(8, 5, -40), mov_rm(7, 8, 11), cmp_ri(7, 7), jcc("ne", "rt_mp_nonempty"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), call("rt_b_cons"), mov_rm(1, 5, -64), and_ri(1, 31), mov_ri(7, 1), shl_rcl(7), mov_rr(6, 0), call("rt_hnode_mk1"), mov_ri(7, 1), mov_rr(6, 0), call("rt_map_alloc"), 'xa-rt-epi-onto', label("rt_mp_nonempty"), mov_rm(6, 5, -64), mov_ri(2, 0), mov_rm(1, 5, -48), mov_rm(8, 5, -56), call("rt_hnode_put"), mov_rm(8, 5, -40), mov_rm(9, 8, 11), cmp_rr(0, 9), jcc("ne", "rt_mp_alloc_new"), mov_rr(0, 8), 'xa-rt-epi-onto', label("rt_mp_alloc_new"), mov_rm(7, 8, 3), add_rr(7, 2), mov_rr(6, 0), call("rt_map_alloc"), 'xa-rt-epi-onto').

%% Sets rdx to the count-delta flag (0, 1, or spilled child delta) returned alongside the updated hnode in FBIP put.
xa_rt_emit_fbip_rdx_added_onto(AddedMode, Acc) ->
    case (AddedMode == 2) of
        true -> xa_asm(Acc, mov_rm(2, 5, -112));
        false -> xa_asm(Acc, mov_ri(2, AddedMode))
    end.

%% Mutates a nursery hnode slot in place for FBIP map-put, falling back to persistent rt_hnode_replace for tenured nodes
%% or nodes older than the map handle (xa-rt-emit-fbip-own-chk-onto).
xa_rt_emit_fbip_slot_upd_onto(SlowLbl, AddedMode, Acc) ->
    xa_asm(Acc, mov_rm(7, 5, -40), xa_rt_emit_fbip_own_chk_onto(7, -5, SlowLbl), mov_rm(10, 5, -104), lea_rm(8, 7, 11), mov_xr64(8, 10, 0), mov_rr(0, 7), xa_rt_emit_fbip_rdx_added_onto(AddedMode), 'xa-rt-epi-onto', label(SlowLbl), mov_rm(6, 5, -104), mov_rr(2, 0), call("rt_hnode_replace"), xa_rt_emit_fbip_rdx_added_onto(AddedMode), 'xa-rt-epi-onto').

%% In-place eligibility of a HAMT node / leaf pair inside rt_fbip_hnode_put: the nursery check plus "allocated after the
%% map handle" (address >= own_lo = handle + 1, kept at [rbp-120]), so a subtree a persistent map-put still shares with an
%% older live map is copied, never mutated (R2-10). r11 holds the object address after the check.
xa_rt_emit_fbip_own_chk_onto(Vreg, NegTag, Fallback, Acc) ->
    xa_asm(Acc, xa_rt_emit_nursery_chk_onto(Vreg, NegTag, Fallback), mov_rm(10, 5, -120), cmp_rr(11, 10), jcc("b", Fallback)).

%% Emits the collision-bucket insertion/update path for rt_fbip_hnode_put.
xa_rt_emit_fbip_hnode_coll_onto(Acc) ->
    xa_asm(Acc, label("rt_fhp_coll"), mov_rm(0, 7, -5), shr_ri(0, 8), sub_ri(0, 16), shr_ri(0, 3), mov_mr(5, -112, 0), mov_ri(0, 0), mov_mr(5, -104, 0), label("rt_fhp_cloop"), mov_rm(8, 5, -104), mov_rm(9, 5, -112), cmp_rr(8, 9), jcc("ae", "rt_fhp_capp"), mov_rm(10, 5, -40), lea_rm(11, 10, 11), mov_rx64(11, 11, 8), mov_mr(5, -64, 11), mov_rm(7, 11, 7), mov_rm(6, 5, -48), xa_rt_emit_eqb_identity_onto(7, 6, 0, "rt_fhp_leaf_upd", "rt_fhp_ccmp"), xa_rt_emit_eq_skip_rsi_onto("rt_fhp_cnext"), call("rt_equal_bool"), cmp_ri(0, 0), jcc("ne", "rt_fhp_leaf_upd"), label("rt_fhp_cnext"), mov_rm(8, 5, -104), add_ri(8, 1), mov_mr(5, -104, 8), jmp("rt_fhp_cloop"), label("rt_fhp_capp"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), call("rt_b_cons"), mov_rm(7, 5, -40), mov_rm(6, 5, -112), mov_rr(2, 0), mov_ri(1, 4294967296), call("rt_hnode_insert"), mov_ri(2, 1), 'xa-rt-epi-onto').

%% Emits nursery-in-place FBIP HAMT node insertion (rt_fbip_hnode_put), mutating nursery pairs/nodes allocated after the map
%% handle (own_lo in r9, saved at [rbp-120]) and copying tenured or older ones.
xa_rt_emit_fbip_hnode_put_onto(Acc) ->
    xa_asm(Acc, label("rt_fbip_hnode_put"), xa_rt_pro_with(7, 64), mov_mr(5, -120, 9), mov_mr(5, -40, 7), mov_mr(5, -48, 1), mov_mr(5, -56, 8), mov_mr(5, -72, 6), mov_mr(5, -80, 2), mov_rm(11, 7, 3), mov_mr(5, -88, 11), mov_ri(0, 4294967296), test_rr(11, 0), jcc("ne", "rt_fhp_coll"), mov_rr(0, 6), mov_rr(1, 2), shr_rcl(0), and_ri(0, 31), mov_rr(1, 0), mov_ri(9, 1), shl_rcl(9), mov_mr(5, -96, 9), mov_rr(10, 9), sub_ri(10, 1), and_rr(10, 11), popcnt_rr(10, 10), mov_mr(5, -104, 10), test_rr(11, 9), jcc("e", "rt_fhp_absent"), lea_rm(8, 7, 11), mov_rx64(9, 8, 10), test_ri(9, 4), jcc("ne", "rt_fhp_child"), mov_mr(5, -64, 9), mov_rm(7, 9, 7), mov_rm(6, 5, -48), xa_rt_emit_eqb_identity_onto(7, 6, 0, "rt_fhp_leaf_upd", "rt_fhp_lcmp"), xa_rt_emit_eq_skip_rsi_onto("rt_fhp_leaf_coll"), call("rt_equal_bool"), cmp_ri(0, 0), jcc("ne", "rt_fhp_leaf_upd"), label("rt_fhp_leaf_coll"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), call("rt_b_cons"), mov_mr(5, -48, 0), mov_rm(8, 5, -64), mov_rm(7, 8, 7), call("rt_val_hash"), mov_rm(7, 5, -64), mov_rm(6, 5, -48), mov_rr(2, 0), mov_rm(1, 5, -72), mov_rm(8, 5, -80), add_ri(8, 5), call("rt_hnode_merge2"), xa_rt_emit_fbip_slot_upd_onto("rt_fhp_mrg_slow", 1), label("rt_fhp_absent"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), call("rt_b_cons"), mov_rm(7, 5, -40), mov_rm(6, 5, -104), mov_rr(2, 0), mov_rm(1, 5, -88), mov_rm(8, 5, -96), or_rr(1, 8), call("rt_hnode_insert"), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_fhp_leaf_upd"), mov_rm(8, 5, -64), mov_rm(9, 8, 15), mov_rm(6, 5, -56), cmp_rr(9, 6), jcc("e", "rt_fhp_noop"), xa_rt_emit_fbip_own_chk_onto(8, -1, "rt_fhp_leaf_old"), mov_rm(7, 5, -48), mov_rm(9, 8, 7), cmp_rr(9, 7), jcc("e", "rt_fhp_leaf_kdone"), mov_mr(8, 7, 7), label("rt_fhp_leaf_kdone"), mov_mr(8, 15, 6), mov_rm(0, 5, -40), mov_ri(2, 0), 'xa-rt-epi-onto', label("rt_fhp_leaf_old"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), call("rt_b_cons"), xa_rt_emit_fbip_slot_upd_onto("rt_fhp_lupd_slow", 0), label("rt_fhp_noop"), mov_rm(0, 5, -40), mov_ri(2, 0), 'xa-rt-epi-onto', label("rt_fhp_child"), mov_mr(5, -64, 9), mov_rr(7, 9), mov_rm(6, 5, -72), mov_rm(2, 5, -80), add_ri(2, 5), mov_rm(1, 5, -48), mov_rm(8, 5, -56), mov_rm(9, 5, -120), call("rt_fbip_hnode_put"), mov_rm(9, 5, -64), cmp_rr(0, 9), jcc("e", "rt_fhp_keep_added"), mov_mr(5, -112, 2), xa_rt_emit_fbip_slot_upd_onto("rt_fhp_crepl_slow", 2), label("rt_fhp_keep_added"), mov_rm(0, 5, -40), 'xa-rt-epi-onto', fun xa_rt_emit_fbip_hnode_coll_onto/1).

%% Emits rt_fbip_map_put (and its hnode helper), updating uniquely owned nursery map headers in place when safe. A handle
%% outside the mutable nursery window (tenured, or a with-arena result evacuated to old-gen while the subtrees it shares
%% with an older map stay in the nursery) or a sandboxed call takes persistent rt_b_map_put; otherwise own_lo (r9) =
%% handle address + 1, so only HAMT objects allocated after the handle are mutated (R2-10).
xa_rt_emit_fbip_map_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_fbip_hnode_put_onto/1, label("rt_fbip_map_put"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_not_map"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("ne", "rt_err_not_map"), xa_rt_emit_nursery_chk_onto(7, -5, "rt_b_map_put"), xa_rt_pro_with(6, 16), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 2), xa_rt_emit_hash_rsi_r9_onto("rt_fmp"), mov_mr(5, -64, 9), mov_rm(8, 5, -40), mov_rm(7, 8, 11), cmp_ri(7, 7), jcc("ne", "rt_fmp_nonempty"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), call("rt_b_cons"), mov_rm(1, 5, -64), and_ri(1, 31), mov_ri(7, 1), shl_rcl(7), mov_rr(6, 0), call("rt_hnode_mk1"), mov_rm(8, 5, -40), xa_rt_emit_nursery_chk_onto(8, -5, "rt_fmp_empty_alloc"), mov_rm(9, 8, 3), add_ri(9, 1), mov_mr(8, 3, 9), mov_mr(8, 11, 0), mov_rr(0, 8), 'xa-rt-epi-onto', label("rt_fmp_empty_alloc"), mov_ri(7, 1), mov_rr(6, 0), call("rt_map_alloc"), 'xa-rt-epi-onto', label("rt_fmp_nonempty"), lea_rm(9, 8, -4), mov_rm(6, 5, -64), mov_ri(2, 0), mov_rm(1, 5, -48), mov_rm(8, 5, -56), call("rt_fbip_hnode_put"), mov_rm(8, 5, -40), mov_rm(9, 8, 11), cmp_rr(0, 9), jcc("ne", "rt_fmp_root_changed"), cmp_ri(2, 0), jcc("e", "rt_fmp_noop"), label("rt_fmp_root_changed"), xa_rt_emit_nursery_chk_onto(8, -5, "rt_fmp_alloc_new"), mov_rm(9, 8, 3), add_rr(9, 2), mov_mr(8, 3, 9), mov_mr(8, 11, 0), mov_rr(0, 8), 'xa-rt-epi-onto', label("rt_fmp_alloc_new"), mov_rm(7, 8, 3), add_rr(7, 2), mov_rr(6, 0), call("rt_map_alloc"), 'xa-rt-epi-onto', label("rt_fmp_noop"), mov_rr(0, 8), 'xa-rt-epi-onto').

%% Emits persistent HAMT deletion (rt_hnode_del, rt_b_map_del with singleton collapse) and sorted rt_b_map_keys/rt_hnode_keys.
xa_rt_emit_map_del_onto(Acc) ->
    xa_asm(Acc, label("rt_hnode_del"), xa_rt_pro_with(5, 48), mov_mr(5, -40, 7), mov_mr(5, -48, 1), mov_mr(5, -56, 6), mov_mr(5, -64, 2), mov_rm(11, 7, 3), mov_mr(5, -72, 11), mov_rm(8, 7, -5), shr_ri(8, 8), sub_ri(8, 16), shr_ri(8, 3), mov_mr(5, -96, 8), mov_ri(0, 4294967296), test_rr(11, 0), jcc("ne", "rt_hd_coll"), mov_rr(0, 6), mov_rr(1, 2), shr_rcl(0), and_ri(0, 31), mov_rr(1, 0), mov_ri(9, 1), shl_rcl(9), mov_mr(5, -80, 9), test_rr(11, 9), jcc("e", "rt_hd_notfound"), mov_rr(10, 9), sub_ri(10, 1), and_rr(10, 11), popcnt_rr(10, 10), mov_mr(5, -88, 10), lea_rm(8, 7, 11), mov_rx64(9, 8, 10), mov_rr(0, 9), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_hd_child"), mov_rm(7, 9, 7), mov_rm(6, 5, -48), xa_rt_emit_eqb_identity_onto(7, 6, 0, "rt_hd_drop_slot", "rt_hd_lcmp"), call("rt_equal_bool"), cmp_ri(0, 0), jcc("ne", "rt_hd_drop_slot"), label("rt_hd_notfound"), mov_rm(0, 5, -40), mov_ri(2, 0), 'xa-rt-epi-onto', label("rt_hd_drop_slot"), mov_rm(0, 5, -96), cmp_ri(0, 1), jcc("ne", "rt_hd_chk2"), mov_ri(0, 7), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_hd_chk2"), cmp_ri(0, 2), jcc("ne", "rt_hd_do_remove"), mov_rm(0, 5, -64), cmp_ri(0, 0), jcc("le", "rt_hd_do_remove"), mov_rm(9, 5, -88), mov_ri(8, 1), sub_rr(8, 9), mov_rm(10, 5, -40), lea_rm(11, 10, 11), mov_rx64(0, 11, 8), mov_rr(1, 0), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_hd_do_remove"), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_hd_do_remove"), mov_rm(7, 5, -40), mov_rm(6, 5, -88), mov_rm(2, 5, -72), mov_rm(1, 5, -80), xor_rr(2, 1), call("rt_hnode_remove"), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_hd_child"), mov_rr(7, 9), mov_rm(6, 5, -56), mov_rm(2, 5, -64), add_ri(2, 5), mov_rm(1, 5, -48), call("rt_hnode_del"), cmp_ri(2, 0), jcc("e", "rt_hd_notfound"), cmp_ri(0, 7), jcc("e", "rt_hd_drop_slot"), mov_rr(8, 0), and_ri(8, 7), cmp_ri(8, 1), jcc("ne", "rt_hd_ch_rep"), mov_rm(8, 5, -96), cmp_ri(8, 1), jcc("ne", "rt_hd_ch_rep"), mov_rm(8, 5, -64), cmp_ri(8, 0), jcc("le", "rt_hd_ch_rep"), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_hd_ch_rep"), mov_rr(2, 0), mov_rm(7, 5, -40), mov_rm(6, 5, -88), call("rt_hnode_replace"), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_hd_coll"), mov_ri(0, 0), mov_mr(5, -88, 0), label("rt_hd_cloop"), mov_rm(8, 5, -88), mov_rm(9, 5, -96), cmp_rr(8, 9), jcc("ae", "rt_hd_notfound"), mov_rm(10, 5, -40), lea_rm(11, 10, 11), mov_rx64(11, 11, 8), mov_rm(7, 11, 7), mov_rm(6, 5, -48), xa_rt_emit_eqb_identity_onto(7, 6, 0, "rt_hd_chit", "rt_hd_ccmp"), call("rt_equal_bool"), cmp_ri(0, 0), jcc("ne", "rt_hd_chit"), mov_rm(8, 5, -88), add_ri(8, 1), mov_mr(5, -88, 8), jmp("rt_hd_cloop"), label("rt_hd_chit"), mov_rm(9, 5, -96), cmp_ri(9, 1), jcc("ne", "rt_hd_c2"), mov_ri(0, 7), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_hd_c2"), cmp_ri(9, 2), jcc("ne", "rt_hd_cgt2"), mov_rm(8, 5, -88), mov_ri(9, 1), sub_rr(9, 8), mov_rm(10, 5, -40), lea_rm(11, 10, 11), mov_rx64(0, 11, 9), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_hd_cgt2"), mov_rm(7, 5, -40), mov_rm(6, 5, -88), mov_ri(2, 4294967296), call("rt_hnode_remove"), mov_ri(2, 1), 'xa-rt-epi-onto', label("rt_b_map_del"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_not_map"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("ne", "rt_err_not_map"), mov_rm(8, 7, 11), cmp_ri(8, 7), jcc("ne", "rt_md_go"), mov_rr(0, 7), ret(), label("rt_md_go"), xa_rt_pro_with(5, 0), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_rr(7, 6), call("rt_val_hash"), mov_rm(8, 5, -40), mov_rm(7, 8, 11), mov_rr(6, 0), mov_ri(2, 0), mov_rm(1, 5, -48), call("rt_hnode_del"), cmp_ri(2, 0), jcc("e", "rt_md_ret_same"), mov_rm(8, 5, -40), mov_rm(7, 8, 3), sub_ri(7, 1), cmp_ri(7, 0), jcc("le", "rt_md_ret_empty"), mov_rr(6, 0), call("rt_map_alloc"), 'xa-rt-epi-onto', label("rt_md_ret_same"), mov_rm(0, 5, -40), 'xa-rt-epi-onto', label("rt_md_ret_empty"), mov_rrip(0, "rt_val_empty_map"), 'xa-rt-epi-onto', label("rt_b_map_keys"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_not_map"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("ne", "rt_err_not_map"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_mk_nochg"), mov_rm(8, 7, 3), mov_ri(9, 4), imul_rr(8, 9), mov_rgs(0, 328), sub_rr(0, 8), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_mk_nochg"), mov_rm(7, 7, 11), cmp_ri(7, 7), jcc("e", "rt_ret_nil"), xa_rt_pro_with(4, 0), mov_ri(6, 7), call("rt_hnode_keys"), mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5), mov_rr(7, 0), fun xa_rt_emit_mk_tail_sort_onto/1, label("rt_hnode_keys"), xa_rt_pro_with(5, 16), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_rm(8, 7, -5), shr_ri(8, 8), sub_ri(8, 16), shr_ri(8, 3), mov_mr(5, -64, 8), mov_ri(8, 0), mov_mr(5, -56, 8), label("rt_hk_loop"), mov_rm(8, 5, -56), mov_rm(9, 5, -64), cmp_rr(8, 9), jcc("ae", "rt_hk_done"), mov_rm(10, 5, -40), lea_rm(11, 10, 11), mov_rx64(7, 11, 8), add_ri(8, 1), mov_mr(5, -56, 8), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 1), jcc("e", "rt_hk_pair"), mov_rm(6, 5, -48), call("rt_hnode_keys"), mov_mr(5, -48, 0), jmp("rt_hk_loop"), label("rt_hk_pair"), mov_rm(7, 7, 7), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), jmp("rt_hk_loop"), label("rt_hk_done"), mov_rm(0, 5, -48), 'xa-rt-epi-onto').

%% Tail-dispatch map-keys sort: inside a sandbox (gs:[320] == 2) jump to the sandbox's own
%% fuel-metered & stack-guarded xa-std-sort-keys (installed in gs:[xa-rt-tls-sortkeys-off] by xa_init_program).
xa_rt_emit_mk_tail_sort_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_mk_host_sort"), mov_rgs(0, xa_rt_tls_sortkeys_off()), cmp_ri(0, 0), jcc("e", "rt_mk_host_sort"), jmp_r(0), label("rt_mk_host_sort"), jmp("xfn___xa_sort_keys")).

%% Emits rt_b_map_from_pairs and rt_b_map_merge (with recursive rt_hnode_merge_into).
xa_rt_emit_map_extra_onto(Acc) ->
    xa_asm(Acc, label("rt_b_map_from_pairs"), xa_rt_pro_with(5, 0), mov_mr(5, -40, 7), mov_rrip(0, "rt_val_empty_map"), mov_mr(5, -48, 0), label("rt_mfpr_loop"), mov_rm(8, 5, -40), mov_rr(1, 8), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_mfpr_done"), mov_rm(9, 8, 7), mov_rm(10, 8, 15), mov_mr(5, -40, 10), mov_rr(1, 9), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_err_pair"), mov_rm(6, 9, 7), mov_rm(2, 9, 15), mov_rm(7, 5, -48), call("rt_b_map_put"), mov_mr(5, -48, 0), jmp("rt_mfpr_loop"), label("rt_mfpr_done"), mov_rm(0, 5, -48), 'xa-rt-epi-onto', label("rt_b_map_merge"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_not_map"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("ne", "rt_err_not_map"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_not_map"), mov_rm(0, 6, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("ne", "rt_err_not_map"), mov_rm(8, 7, 11), cmp_ri(8, 7), jcc("ne", "rt_mm_chk2"), mov_rr(0, 6), ret(), label("rt_mm_chk2"), mov_rm(8, 6, 11), cmp_ri(8, 7), jcc("ne", "rt_mm_go"), mov_rr(0, 7), ret(), label("rt_mm_go"), mov_rr(6, 7), mov_rr(7, 8), label("rt_hnode_merge_into"), xa_rt_pro_with(5, 16), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_rm(8, 7, -5), shr_ri(8, 8), sub_ri(8, 16), shr_ri(8, 3), mov_mr(5, -64, 8), mov_ri(8, 0), mov_mr(5, -56, 8), label("rt_hmrg_loop"), mov_rm(8, 5, -56), mov_rm(9, 5, -64), cmp_rr(8, 9), jcc("ae", "rt_hmrg_done"), mov_rm(10, 5, -40), lea_rm(11, 10, 11), mov_rx64(7, 11, 8), add_ri(8, 1), mov_mr(5, -56, 8), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 1), jcc("e", "rt_hmrg_pair"), mov_rm(6, 5, -48), call("rt_hnode_merge_into"), mov_mr(5, -48, 0), jmp("rt_hmrg_loop"), label("rt_hmrg_pair"), mov_rm(6, 7, 7), mov_rm(2, 7, 15), mov_rm(7, 5, -48), call("rt_b_map_put"), mov_mr(5, -48, 0), jmp("rt_hmrg_loop"), label("rt_hmrg_done"), mov_rm(0, 5, -48), 'xa-rt-epi-onto').

%% Emits the complete persistent 32-way HAMT map subsystem (hashing, helpers, lookup, put, FBIP put, del/keys, from-pairs/merge).
xa_rt_emit_map_ops_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_map_hash_onto(_Th1),
    _Th3 = xa_rt_emit_map_helpers_onto(_Th2),
    _Th4 = xa_rt_emit_map_find_onto(_Th3),
    _Th5 = xa_rt_emit_map_put_onto(_Th4),
    _Th6 = xa_rt_emit_fbip_map_onto(_Th5),
    _Th7 = xa_rt_emit_map_del_onto(_Th6),
    xa_rt_emit_map_extra_onto(_Th7).

%% Emits the common signed, unsigned, raw-struct, and packed i64-vec integer unboxer.
%% r10 selects the range and overflow diagnostic: 0=i64(oob), 1=u64(oob), 2=raw-struct(i64raw_ovf), 4=i64-vec(not_num).
xa_rt_emit_val_to_num_onto(Acc) ->
    xa_asm(Acc, label("rt_i64vec_to_raw"), test_ri(7, 7), jcc("e", "rt_v2i_fix"), mov_ri(10, 4), jmp("rt_v2n_big"), label("rt_val_to_i64"), test_ri(7, 7), jcc("ne", "rt_v2i_big"), label("rt_v2i_fix"), mov_rr(0, 7), sar_ri(0, 3), ret(), label("rt_v2i_big"), mov_ri(10, 0), jmp("rt_v2n_big"), label("rt_val_to_raw_i64"), test_ri(7, 7), jcc("ne", "rt_v2raw_big"), mov_rr(0, 7), sar_ri(0, 3), ret(), label("rt_v2raw_big"), mov_ri(10, 2), jmp("rt_v2n_big"), label("rt_val_to_u64"), test_ri(7, 7), jcc("ne", "rt_v2u_big"), cmp_ri(7, 0), jcc("l", "rt_prim_oob"), mov_rr(0, 7), sar_ri(0, 3), ret(), label("rt_v2u_big"), mov_ri(10, 1), label("rt_v2n_big"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 6), jcc("ne", "rt_v2u_err"), mov_rm(1, 7, 10), cmp_ri(1, 2), jcc("a", "rt_v2n_ovf"), mov_ri(0, 0), cmp_ri(1, 0), jcc("le", "rt_v2n_sign"), lea_rm(8, 7, 18), mov_ri(9, 0), mov_rx32(0, 8, 9), cmp_ri(1, 1), jcc("e", "rt_v2n_sign"), mov_ri(9, 1), mov_rx32(2, 8, 9), shl_ri(2, 32), or_rr(0, 2), label("rt_v2n_sign"), mov_rm(1, 7, 2), cmp_ri(1, 0), jcc("l", "rt_v2n_neg"), cmp_ri(10, 1), jcc("e", "rt_v2u_ret"), test_rr(0, 0), jcc("s", "rt_v2n_ovf"), ret(), label("rt_v2n_neg"), cmp_ri(10, 1), jcc("e", "rt_v2n_ovf"), mov_ri(2, 1), shl_ri(2, 63), cmp_rr(0, 2), jcc("a", "rt_v2n_ovf"), neg_r(0), label("rt_v2u_ret"), ret(), label("rt_v2n_ovf"), cmp_ri(10, 2), jcc("e", "rt_err_i64raw_ovf"), cmp_ri(10, 4), jcc("e", "rt_v2u_err"), jmp("rt_prim_oob"), label("rt_v2u_err"), lea_rip(7, "rt_msg_not_num"), jmp("rt_fatal")).

%% Emits numeric unboxing helpers and bytes constructors (bytes-byte via static 256-entry table, bytes-u32, bytes-u64, bytes-concat).
xa_rt_emit_bytes_ops_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_val_to_num_onto/1, label("rt_bytes_notstr"), lea_rip(7, "rt_msg_not_str"), jmp("rt_fatal"), label("rt_b_bytes_byte"), test_ri(7, 7), jcc("ne", "rt_bb_big"), sar_ri(7, 3), jmp("rt_bb_go"), label("rt_bb_big"), call("rt_val_to_u64"), mov_rr(7, 0), label("rt_bb_go"), and_ri(7, 255), lea_rip(8, "xa_bss_base"), add_ri(8, 33280), mov_rx64(0, 8, 7), ret(), label("rt_b_bytes_u32"), test_ri(7, 7), jcc("ne", "rt_bu32_big"), mov_rr(2, 7), sar_ri(2, 3), jmp("rt_bu32_go"), label("rt_bu32_big"), call("rt_val_to_u64"), mov_rr(2, 0), label("rt_bu32_go"), xa_rt_pro_with(3, 16), mov_mr(5, -40, 2), mov_ri(7, 24), call("rt_alloc"), mov_ri(1, 6160), mov_mr(0, 0, 1), mov_ri(1, 4), mov_mr(0, 8, 1), mov_rm(2, 5, -40), shl_ri(2, 32), shr_ri(2, 32), mov_mr(0, 16, 2), add_ri(0, 2), 'xa-rt-epi-onto', label("rt_b_bytes_u64"), test_ri(7, 7), jcc("ne", "rt_bu64_big"), mov_rr(2, 7), sar_ri(2, 3), jmp("rt_bu64_go"), label("rt_bu64_big"), call("rt_val_to_u64"), mov_rr(2, 0), label("rt_bu64_go"), xa_rt_pro_with(3, 16), mov_mr(5, -40, 2), mov_ri(7, 32), call("rt_alloc"), mov_ri(1, 8208), mov_mr(0, 0, 1), mov_ri(1, 8), mov_mr(0, 8, 1), mov_rm(2, 5, -40), mov_mr(0, 16, 2), mov_ri(1, 0), mov_mr(0, 24, 1), add_ri(0, 2), 'xa-rt-epi-onto', label("rt_b_bytes_concat"), mov_rrip(6, "rt_val_empty_str"), jmp("rt_b_string_join"), fun xa_rt_emit_bytes_patch_io_onto/1).

%% Emits copy-on-write bytes-patch-u32, capability-checked bytes-write-file, variadic fx-sub, and chains byte readers.
xa_rt_emit_bytes_patch_io_onto(Acc) ->
    xa_asm(Acc, label("rt_b_bytes_patch_u32"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_bytes_notstr"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), mov_rm(1, 7, 6), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), mov_rr(8, 6), add_ri(8, 4), cmp_rr(8, 1), jcc("g", "rt_prim_oob"), test_ri(2, 7), jcc("ne", "rt_bp32_big"), sar_ri(2, 3), jmp("rt_bp32_go"), label("rt_bp32_big"), push(7), push(6), mov_rr(7, 2), call("rt_val_to_u64"), mov_rr(2, 0), pop(6), pop(7), label("rt_bp32_go"), xa_rt_pro_with(4, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 2), mov_rm(1, 7, 6), mov_mr(5, -64, 1), xa_rt_emit_str_fuel_onto(1, 8, "rt_bp32_sbok"), mov_rr(7, 1), add_ri(7, 24), and_ri(7, -8), mov_mr(5, -72, 7), call("rt_alloc"), mov_rm(2, 5, -72), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(1, 5, -64), mov_mr(0, 8, 1), mov_rm(8, 5, -40), lea_rm(7, 0, 16), lea_rm(6, 8, 14), call("rt_memcpy_fast"), mov_ri(2, 0), mov_mr8(7, 0, 2), mov_rm(8, 5, -48), mov_rm(2, 5, -56), lea_rm(11, 0, 16), add_rr(11, 8), mov_mr8(11, 0, 2), shr_ri(2, 8), mov_mr8(11, 1, 2), shr_ri(2, 8), mov_mr8(11, 2, 2), shr_ri(2, 8), mov_mr8(11, 3, 2), add_ri(0, 2), 'xa-rt-epi-onto', label("rt_b_bytes_write_file"), mov_ri(1, 4), call("rt_sb_chk_cap"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_bytes_notstr"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_bytes_notstr"), test_ri(2, 7), jcc("ne", "rt_prim_oob"), fun xa_rt_emit_bwf_nul_onto/1, mov_mr(5, -40, 7), mov_mr(5, -48, 6), sar_ri(2, 3), mov_mr(5, -56, 2), fun xa_rt_emit_bwf_mode_onto/1, mov_rr(8, 7), lea_rm(7, 6, 14), lea_rm(6, 8, 14), mov_rm(2, 8, 6), call("rt_write_cstr_file"), mov_rm(8, 5, -48), lea_rm(7, 8, 14), mov_rm(6, 5, -56), mov_ri(0, 90), mov_ri(0, 0), mov_rrip(0, "rt_val_t"), 'xa-rt-epi-onto', label("rt_b_fx_sub_v"), cmp_ri(7, 1), jcc("ne", "rt_fxsubv_2"), fun xa_rt_emit_fxsubv1_chk_onto/1, neg_r(0), ret(), label("rt_fxsubv_2"), cmp_ri(7, 2), jcc("ne", "rt_err_arity"), mov_rm(0, 6, 0), fun xa_rt_emit_fxsubv2_chk_onto/1, sub_rr(0, 1), ret(), fun xa_rt_emit_bytes_read_onto/1).

%% Emits raw integer boxers (rt_u64_to_val, rt_i64_to_val promoting out-of-fixnum values to 2-limb BigInts) and byte readers.
xa_rt_emit_bytes_read_onto(Acc) ->
    xa_asm(Acc, label("rt_u64_to_val"), mov_ri(11, 1152921504606846975), cmp_rr(7, 11), jcc("a", "rt_u64_big"), mov_rr(0, 7), shl_ri(0, 3), ret(), label("rt_u64_big"), xa_rt_pro_with(3, 16), mov_mr(5, -40, 7), mov_ri(7, 2), mov_ri(6, 1), call("rt_alloc_big"), lea_rm(8, 0, 18), mov_rm(1, 5, -40), mov_ri(2, 0), mov_xr32(8, 2, 1), shr_ri(1, 32), mov_ri(2, 1), mov_xr32(8, 2, 1), 'xa-rt-epi-onto', label("rt_i64_to_val"), mov_ri(11, 1152921504606846975), cmp_rr(7, 11), jcc("g", "rt_u64_big"), mov_ri(11, -1152921504606846976), cmp_rr(7, 11), jcc("l", "rt_i64_big_neg"), mov_rr(0, 7), shl_ri(0, 3), ret(), label("rt_i64_big_neg"), xa_rt_pro_with(3, 16), neg_r(7), mov_mr(5, -40, 7), mov_ri(7, 2), mov_ri(6, -1), call("rt_alloc_big"), lea_rm(8, 0, 18), mov_rm(1, 5, -40), mov_ri(2, 0), mov_xr32(8, 2, 1), shr_ri(1, 32), mov_ri(2, 1), mov_xr32(8, 2, 1), 'xa-rt-epi-onto', fun xa_rt_emit_bytes_at_onto/1).

%% Emits bounds-checked little-endian rt_b_bytes_u32_at and rt_b_bytes_u64_at readers over Alien byte strings.
xa_rt_emit_bytes_at_onto(Acc) ->
    xa_asm(Acc, label("rt_b_bytes_u32_at"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_bytes_notstr"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), mov_rm(1, 7, 6), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), mov_rr(8, 1), sub_rr(8, 6), cmp_ri(8, 4), jcc("l", "rt_prim_oob"), lea_rm(8, 7, 14), add_rr(8, 6), mov_ri(9, 0), mov_rx32(0, 8, 9), shl_ri(0, 3), ret(), label("rt_b_bytes_u64_at"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_bytes_notstr"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), mov_rm(1, 7, 6), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), mov_rr(8, 1), sub_rr(8, 6), cmp_ri(8, 8), jcc("l", "rt_prim_oob"), lea_rm(8, 7, 14), add_rr(8, 6), mov_rm(7, 8, 0), jmp("rt_u64_to_val")).

%% Emits bounds-checked little-endian signed 64-bit reader rt_b_bytes_i64_at.
xa_rt_emit_bytes_i64_at_onto(Acc) ->
    xa_asm(Acc, label("rt_b_bytes_i64_at"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_bytes_notstr"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), mov_rm(1, 7, 6), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), mov_rr(8, 1), sub_rr(8, 6), cmp_ri(8, 8), jcc("l", "rt_prim_oob"), lea_rm(8, 7, 14), add_rr(8, 6), mov_rm(7, 8, 0), jmp("rt_i64_to_val")).

%% Emits shared argument validation for byte scanners (string tag check, fixnum start index clamped at 0, length bound).
xa_rt_emit_bytes_scan_entry_onto(PosLbl, RetLenLbl, Acc) ->
    xa_asm(Acc, mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_bytes_notstr"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), cmp_ri(6, 0), jcc("ge", PosLbl), mov_ri(6, 0), label(PosLbl), mov_rm(8, 7, 6), cmp_rr(6, 8), jcc("ge", RetLenLbl), lea_rm(7, 7, 14)).

%% Probes one byte at [r11+disp] against a 256-byte classification LUT in r10 and branches on match/mismatch.
xa_rt_emit_lut_probe_ptr_onto(Disp, Cc, HitLbl, Acc) ->
    xa_asm(Acc, movzx_rm8(0, 11, Disp), movzx_rx8(0, 10, 0), cmp_ri(0, 0), jcc(Cc, HitLbl)).

%% Unrolls four consecutive byte LUT probes at offsets 0..3 for fast scalar scanning and SSE tails.
xa_rt_emit_lut_unroll4_onto(Cc, Hit0, Hit1, Hit2, Hit3, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_lut_probe_ptr_onto(0, Cc, Hit0, _Th1),
    _Th3 = xa_rt_emit_lut_probe_ptr_onto(1, Cc, Hit1, _Th2),
    _Th4 = xa_rt_emit_lut_probe_ptr_onto(2, Cc, Hit2, _Th3),
    xa_rt_emit_lut_probe_ptr_onto(3, Cc, Hit3, _Th4).

%% Emits bounded sandbox-metered byte LUT scanner for bytes-skip-ws and bytes-scan-atom (1 fuel per 64 scanned bytes).
xa_rt_emit_bytes_scan_sb_onto(Pfx, LutLbl, HitCc, Acc) ->
    xa_asm(Acc, label((Pfx ++ "_sb")), mov_rgs(9, 328), cmp_ri(9, 0), jcc("le", (Pfx ++ "_sb_oom")), mov_rr(1, 8), cmp_ri(9, 1048576), jcc("g", (Pfx ++ "_sb_limok")), mov_rr(11, 9), shl_ri(11, 6), add_rr(11, 6), cmp_rr(11, 8), jcc("ae", (Pfx ++ "_sb_limok")), mov_rr(1, 11), label((Pfx ++ "_sb_limok")), lea_rip(10, LutLbl), mov_rr(11, 6), label((Pfx ++ "_sb_lp")), cmp_rr(11, 1), jcc("ae", (Pfx ++ "_sb_end")), movzx_rx8(0, 7, 11), movzx_rx8(0, 10, 0), cmp_ri(0, 0), jcc(HitCc, (Pfx ++ "_sb_hit")), add_ri(11, 1), jmp((Pfx ++ "_sb_lp")), label((Pfx ++ "_sb_end")), cmp_rr(1, 8), jcc("b", (Pfx ++ "_sb_oom")), label((Pfx ++ "_sb_hit")), mov_rr(2, 11), sub_rr(2, 6), shr_ri(2, 6), add_ri(2, 1), mov_rgs(0, 328), sub_rr(0, 2), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), mov_rr(0, 11), shl_ri(0, 3), ret(), label((Pfx ++ "_sb_oom")), mov_ri(0, -1), mov_gsr(328, 0), jmp("rt_sandbox_fuel_err")).

%% Emits SSE2-accelerated rt_b_bytes_skip_ws comparing 16 bytes at a time against space/tab/LF/CR with 4x LUT tail.
xa_rt_emit_sse_skip_ws_onto(Acc) ->
    xa_asm(Acc, label("rt_b_bytes_skip_ws"), xa_rt_emit_bytes_scan_entry_onto("rt_bsw_pos_ok", "rt_bsw_ret_len"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_bsw_sb"), lea_rip(10, "rt_lut_ws_256"), movzx_rx8(0, 7, 6), movzx_rx8(0, 10, 0), cmp_ri(0, 0), jcc("e", "rt_bsw_ret_pos"), add_ri(6, 1), mov_rr(9, 8), sub_rr(9, 6), cmp_ri(9, 16), jcc("l", "rt_bsw_tail"), mov_rr(11, 7), add_rr(11, 6), xa_rt_emit_lut_probe_ptr_onto(0, "e", "rt_bsw_hit_ptr"), xa_rt_emit_lut_probe_ptr_onto(1, "e", "rt_bsw_hit1"), xa_rt_emit_lut_probe_ptr_onto(2, "e", "rt_bsw_hit2"), add_ri(11, 3), mov_rr(9, 7), add_rr(9, 8), mov_rr(1, 9), sub_rr(1, 11), cmp_ri(1, 16), jcc("l", "rt_bsw_tail_ptr"), lea_rip(1, "rt_sse_ws_sp"), movdqu_xm(1, 1, 0), movdqu_xm(2, 1, 16), movdqu_xm(3, 1, 32), movdqu_xm(4, 1, 48), sub_ri(9, 16), label("rt_bsw_sse"), cmp_rr(11, 9), jcc("a", "rt_bsw_sse_end"), movdqu_xm(0, 11, 0), movdqa_xx(5, 0), movdqa_xx(6, 0), movdqa_xx(7, 0), pcmpeqb_xx(0, 1), pcmpeqb_xx(5, 2), por_xx(0, 5), pcmpeqb_xx(6, 3), por_xx(0, 6), pcmpeqb_xx(7, 4), por_xx(0, 7), pmovmskb_rx(0, 0), xor_ri(0, 65535), jcc("ne", "rt_bsw_hit"), add_ri(11, 16), jmp("rt_bsw_sse"), label("rt_bsw_hit"), bsf_rr(0, 0), add_rr(11, 0), label("rt_bsw_hit_ptr"), sub_rr(11, 7), mov_rr(0, 11), shl_ri(0, 3), ret(), label("rt_bsw_hit1"), sub_rr(11, 7), lea_rm(0, 11, 1), shl_ri(0, 3), ret(), label("rt_bsw_hit2"), sub_rr(11, 7), lea_rm(0, 11, 2), shl_ri(0, 3), ret(), label("rt_bsw_hit3"), sub_rr(11, 7), lea_rm(0, 11, 3), shl_ri(0, 3), ret(), label("rt_bsw_sse_end"), add_ri(9, 16), jmp("rt_bsw_tail_ptr"), label("rt_bsw_tail"), mov_rr(11, 7), add_rr(11, 6), mov_rr(9, 7), add_rr(9, 8), label("rt_bsw_tail_ptr"), lea_rm(1, 9, -4), label("rt_bsw_tail4"), cmp_rr(11, 1), jcc("a", "rt_bsw_tail1"), xa_rt_emit_lut_unroll4_onto("e", "rt_bsw_hit_ptr", "rt_bsw_hit1", "rt_bsw_hit2", "rt_bsw_hit3"), add_ri(11, 4), jmp("rt_bsw_tail4"), label("rt_bsw_tail1"), cmp_rr(11, 9), jcc("ae", "rt_bsw_ret_len"), xa_rt_emit_lut_probe_ptr_onto(0, "e", "rt_bsw_hit_ptr"), add_ri(11, 1), jmp("rt_bsw_tail1"), label("rt_bsw_ret_pos"), mov_rr(0, 6), shl_ri(0, 3), ret(), label("rt_bsw_ret_len"), call("rt_sandbox_tick"), mov_rr(0, 8), shl_ri(0, 3), ret(), xa_rt_emit_bytes_scan_sb_onto("rt_bsw", "rt_lut_ws_256", "e")).

%% Emits 4x-unrolled LUT scanner rt_b_bytes_scan_atom advancing to the next S-expression delimiter byte.
xa_rt_emit_sse_scan_atom_onto(Acc) ->
    xa_asm(Acc, label("rt_b_bytes_scan_atom"), xa_rt_emit_bytes_scan_entry_onto("rt_scanat_pos_ok", "rt_scanat_ret_len"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_scanat_sb"), lea_rip(10, "rt_lut_delim_256"), mov_rr(11, 7), add_rr(11, 6), mov_rr(9, 7), add_rr(9, 8), lea_rm(1, 9, -4), label("rt_scanat_loop4"), cmp_rr(11, 1), jcc("a", "rt_scanat_tail1"), xa_rt_emit_lut_unroll4_onto("ne", "rt_scanat_hit_ptr", "rt_scanat_hit1", "rt_scanat_hit2", "rt_scanat_hit3"), add_ri(11, 4), jmp("rt_scanat_loop4"), label("rt_scanat_tail1"), cmp_rr(11, 9), jcc("ae", "rt_scanat_ret_len"), xa_rt_emit_lut_probe_ptr_onto(0, "ne", "rt_scanat_hit_ptr"), add_ri(11, 1), jmp("rt_scanat_tail1"), label("rt_scanat_hit1"), sub_rr(11, 7), lea_rm(0, 11, 1), shl_ri(0, 3), ret(), label("rt_scanat_hit2"), sub_rr(11, 7), lea_rm(0, 11, 2), shl_ri(0, 3), ret(), label("rt_scanat_hit3"), sub_rr(11, 7), lea_rm(0, 11, 3), shl_ri(0, 3), ret(), label("rt_scanat_hit_ptr"), sub_rr(11, 7), mov_rr(0, 11), shl_ri(0, 3), ret(), label("rt_scanat_ret_len"), call("rt_sandbox_tick"), mov_rr(0, 8), shl_ri(0, 3), ret(), xa_rt_emit_bytes_scan_sb_onto("rt_scanat", "rt_lut_delim_256", "ne")).

%% Emits SSE2 pcmpeqb/pmovmskb byte search rt_b_bytes_find_byte (32B unrolled + overlap tail) and typed _raw entry returning offset or -1.
xa_rt_emit_sse_find_byte_onto(Acc) ->
    xa_asm(Acc, label("rt_b_bytes_find_byte"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_bytes_notstr"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), test_ri(2, 7), jcc("ne", "rt_prim_oob"), label("rt_b_bytes_find_byte_raw"), sar_ri(6, 3), cmp_ri(6, 0), jcc("ge", "rt_bfb_pos_ok"), mov_ri(6, 0), label("rt_bfb_pos_ok"), mov_rm(8, 7, 6), cmp_rr(6, 8), jcc("ge", "rt_bfb_miss"), sar_ri(2, 3), and_ri(2, 255), lea_rm(7, 7, 14), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_bfb_sb"), label("rt_bfb_unsb_go"), cmp_ri(8, 16), jcc("l", "rt_bfb_tail"), mov_ri(11, 72340172838076673), mov_rr(0, 2), imul_rr(0, 11), movq_xr(1, 0), punpcklqdq_xx(1, 1), mov_rr(10, 7), add_rr(10, 6), mov_rr(11, 7), add_rr(11, 8), lea_rm(9, 11, -32), label("rt_bfb_sse32"), cmp_rr(10, 9), jcc("a", "rt_bfb_sse16"), movdqu_xm(0, 10, 0), pcmpeqb_xx(0, 1), pmovmskb_rx(0, 0), movdqu_xm(0, 10, 16), pcmpeqb_xx(0, 1), pmovmskb_rx(1, 0), shl_ri(1, 16), or_rr(0, 1), jcc("ne", "rt_bfb_hit"), add_ri(10, 32), jmp("rt_bfb_sse32"), label("rt_bfb_sse16"), lea_rm(9, 11, -16), cmp_rr(10, 9), jcc("a", "rt_bfb_ovf"), movdqu_xm(0, 10, 0), pcmpeqb_xx(0, 1), pmovmskb_rx(0, 0), cmp_ri(0, 0), jcc("ne", "rt_bfb_hit"), add_ri(10, 16), label("rt_bfb_ovf"), cmp_rr(10, 11), jcc("ae", "rt_bfb_miss_unsb"), movdqu_xm(0, 9, 0), pcmpeqb_xx(0, 1), pmovmskb_rx(0, 0), mov_rr(1, 10), sub_rr(1, 9), shr_rcl(0), cmp_ri(0, 0), jcc("ne", "rt_bfb_hit"), jmp("rt_bfb_miss_unsb"), label("rt_bfb_hit"), bsf_rr(0, 0), add_rr(10, 0), sub_rr(10, 7), mov_rr(0, 10), shl_ri(0, 3), ret(), label("rt_bfb_tail"), cmp_rr(6, 8), jcc("ae", "rt_bfb_miss_unsb"), movzx_rx8(0, 7, 6), cmp_rr(0, 2), jcc("e", "rt_bfb_ret_pos"), add_ri(6, 1), jmp("rt_bfb_tail"), label("rt_bfb_ret_pos"), mov_rr(0, 6), shl_ri(0, 3), ret(), label("rt_bfb_miss"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_bfb_miss_unsb"), call("rt_sandbox_tick"), label("rt_bfb_miss_unsb"), mov_ri(0, -8), ret(), label("rt_bfb_sb"), mov_rgs(9, 328), cmp_ri(9, 0), jcc("le", "rt_bfb_sb_oom"), mov_rr(1, 8), cmp_ri(9, 1048576), jcc("g", "rt_bfb_sb_limok"), mov_rr(11, 9), shl_ri(11, 6), add_rr(11, 6), cmp_rr(11, 8), jcc("ae", "rt_bfb_sb_limok"), mov_rr(1, 11), label("rt_bfb_sb_limok"), mov_rr(11, 6), label("rt_bfb_sb_lp"), cmp_rr(11, 1), jcc("ae", "rt_bfb_sb_end"), movzx_rx8(0, 7, 11), cmp_rr(0, 2), jcc("e", "rt_bfb_sb_hit"), add_ri(11, 1), jmp("rt_bfb_sb_lp"), label("rt_bfb_sb_end"), cmp_rr(1, 8), jcc("b", "rt_bfb_sb_oom"), mov_rr(10, 8), sub_rr(10, 6), shr_ri(10, 6), add_ri(10, 1), mov_rgs(0, 328), sub_rr(0, 10), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), mov_ri(0, -8), ret(), label("rt_bfb_sb_hit"), mov_rr(10, 11), sub_rr(10, 6), shr_ri(10, 6), add_ri(10, 1), mov_rgs(0, 328), sub_rr(0, 10), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), mov_rr(0, 11), shl_ri(0, 3), ret(), label("rt_bfb_sb_oom"), mov_ri(0, -1), mov_gsr(328, 0), jmp("rt_sandbox_fuel_err")).

%% Emits bytes-i64-at together with the SSE2/LUT byte scanning primitives (skip-ws, scan-atom, find-byte).
xa_rt_emit_sse_scan_ops_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_bytes_i64_at_onto(_Th1),
    _Th3 = xa_rt_emit_sse_skip_ws_onto(_Th2),
    _Th4 = xa_rt_emit_sse_scan_atom_onto(_Th3),
    xa_rt_emit_sse_find_byte_onto(_Th4).

%% Emits zero-copy string slice creation (rt_b_slice with nursery fast path), slicep, slice-len, and slice-ref.
xa_rt_emit_slice_core_onto(Acc) ->
    xa_asm(Acc, label("rt_b_slice"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), test_ri(2, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), sar_ri(2, 3), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_sl_tag5"), mov_ri(8, 0), mov_rm(9, 7, 6), jmp("rt_sl_chk"), label("rt_sl_tag5"), cmp_ri(0, 5), jcc("ne", "rt_bytes_notstr"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_bytes_notstr"), mov_rm(8, 7, 11), mov_rm(9, 7, 19), mov_rm(7, 7, 3), label("rt_sl_chk"), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 2), jcc("g", "rt_prim_oob"), cmp_rr(2, 9), jcc("g", "rt_prim_oob"), add_rr(8, 6), sub_rr(2, 6), mov_rr(0, 12), add_ri(0, 32), cmp_rr(0, 13), jcc("a", "rt_sl_slow"), mov_ri(1, 8392), mov_mr(12, 0, 1), mov_mr(12, 8, 7), mov_mr(12, 16, 8), mov_mr(12, 24, 2), lea_rm(0, 12, 5), add_ri(12, 32), ret(), label("rt_sl_slow"), xa_rt_pro_with(4, 16), mov_mr(5, -40, 7), mov_mr(5, -48, 8), mov_mr(5, -56, 2), mov_ri(7, 32), call("rt_alloc"), mov_ri(1, 8392), mov_mr(0, 0, 1), mov_rm(7, 5, -40), mov_mr(0, 8, 7), mov_rm(8, 5, -48), mov_mr(0, 16, 8), mov_rm(2, 5, -56), mov_mr(0, 24, 2), add_ri(0, 5), 'xa-rt-epi-onto', label("rt_b_slicep"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_ret_nil"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_slice_len"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_prim_oob"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_prim_oob"), mov_rm(0, 7, 19), shl_ri(0, 3), ret(), label("rt_b_slice_ref"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_prim_oob"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_prim_oob"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rm(1, 7, 19), cmp_ri(6, 0), jcc("ge", "rt_slref_pos"), add_rr(6, 1), label("rt_slref_pos"), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), mov_rm(8, 7, 3), mov_rm(9, 7, 11), lea_rm(8, 8, 14), add_rr(8, 9), movzx_rx8(0, 8, 6), shl_ri(0, 3), ret()).

%% Emits slice materialization (slice->string with 0/1-byte fast paths, slice->symbol) and 8-byte-stride slice-eq.
xa_rt_emit_slice_conv_eq_onto(Acc) ->
    xa_asm(Acc, label("rt_b_slice_to_string"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_prim_oob"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_prim_oob"), mov_rm(1, 7, 19), cmp_ri(1, 0), jcc("ne", "rt_sl2s_chk1"), mov_rrip(0, "rt_val_empty_str"), ret(), label("rt_sl2s_chk1"), cmp_ri(1, 1), jcc("ne", "rt_sl2s_alloc"), mov_rm(8, 7, 3), mov_rm(9, 7, 11), lea_rm(8, 8, 14), movzx_rx8(1, 8, 9), lea_rip(2, "xa_bss_base"), add_ri(2, 33280), mov_rx64(0, 2, 1), ret(), label("rt_sl2s_alloc"), xa_rt_pro_with(4, 16), mov_mr(5, -40, 7), mov_mr(5, -56, 1), mov_rr(7, 1), add_ri(7, 24), and_ri(7, -8), mov_mr(5, -48, 7), call("rt_alloc"), mov_rm(2, 5, -48), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(1, 5, -56), mov_mr(0, 8, 1), mov_rm(8, 5, -40), mov_rm(6, 8, 3), mov_rm(9, 8, 11), lea_rm(6, 6, 14), add_rr(6, 9), lea_rm(7, 0, 16), call("rt_memcpy_fast"), mov_ri(2, 0), mov_mr8(7, 0, 2), add_ri(0, 2), 'xa-rt-epi-onto', label("rt_b_slice_to_symbol"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_prim_oob"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_prim_oob"), mov_rm(8, 7, 3), mov_rm(9, 7, 11), mov_rm(6, 7, 19), lea_rm(7, 8, 14), add_rr(7, 9), jmp("rt_intern_buf"), label("rt_b_slice_eq"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_sleq_a5"), mov_rm(8, 7, 6), lea_rm(7, 7, 14), jmp("rt_sleq_b"), label("rt_sleq_a5"), cmp_ri(0, 5), jcc("ne", "rt_bytes_notstr"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_bytes_notstr"), mov_rm(8, 7, 19), mov_rm(1, 7, 11), mov_rm(7, 7, 3), lea_rm(7, 7, 14), add_rr(7, 1), label("rt_sleq_b"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_sleq_b5"), mov_rm(9, 6, 6), lea_rm(6, 6, 14), jmp("rt_sleq_cmp"), label("rt_sleq_b5"), cmp_ri(0, 5), jcc("ne", "rt_bytes_notstr"), mov_rm(0, 6, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_bytes_notstr"), mov_rm(9, 6, 19), mov_rm(1, 6, 11), mov_rm(6, 6, 3), lea_rm(6, 6, 14), add_rr(6, 1), label("rt_sleq_cmp"), cmp_rr(8, 9), jcc("ne", "rt_ret_nil"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_sleq_peq"), mov_rr(10, 8), shr_ri(10, 6), add_ri(10, 1), mov_rgs(0, 328), sub_rr(0, 10), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_sleq_peq"), cmp_rr(7, 6), jcc("e", "rt_ret_t"), label("rt_sleq_cmp_bytes"), cmp_ri(8, 32), jcc("b", "rt_sleq_q"), sub_ri(4, 32), movupd_mx(4, 0, 0), movupd_mx(4, 16, 1), label("rt_sleq_sse32"), cmp_ri(8, 32), jcc("b", "rt_sleq_sse16"), movdqu_xm(0, 7, 0), movdqu_xm(1, 6, 0), pcmpeqb_xx(0, 1), pmovmskb_rx(0, 0), movdqu_xm(0, 7, 16), movdqu_xm(1, 6, 16), pcmpeqb_xx(0, 1), pmovmskb_rx(1, 0), and_rr(0, 1), cmp_ri(0, 65535), jcc("ne", "rt_sleq_sse_nil"), add_ri(7, 32), add_ri(6, 32), sub_ri(8, 32), jmp("rt_sleq_sse32"), label("rt_sleq_sse16"), cmp_ri(8, 16), jcc("b", "rt_sleq_sse_done"), movdqu_xm(0, 7, 0), movdqu_xm(1, 6, 0), pcmpeqb_xx(0, 1), pmovmskb_rx(0, 0), cmp_ri(0, 65535), jcc("ne", "rt_sleq_sse_nil"), add_ri(7, 16), add_ri(6, 16), sub_ri(8, 16), label("rt_sleq_sse_done"), movupd_xm(0, 4, 0), movupd_xm(1, 4, 16), add_ri(4, 32), label("rt_sleq_q"), cmp_ri(8, 8), jcc("b", "rt_sleq_d4"), mov_rm(0, 7, 0), mov_rm(11, 6, 0), cmp_rr(0, 11), jcc("ne", "rt_ret_nil"), add_ri(7, 8), add_ri(6, 8), sub_ri(8, 8), jmp("rt_sleq_q"), label("rt_sleq_sse_nil"), movupd_xm(0, 4, 0), movupd_xm(1, 4, 16), add_ri(4, 32), jmp("rt_ret_nil"), label("rt_sleq_d4"), cmp_ri(8, 4), jcc("b", "rt_sleq_b1"), mov_rm32(0, 7, 0), mov_rm32(11, 6, 0), cmp_rr(0, 11), jcc("ne", "rt_ret_nil"), add_ri(7, 4), add_ri(6, 4), sub_ri(8, 4), label("rt_sleq_b1"), mov_ri(10, 0), label("rt_sleq_bl"), cmp_rr(10, 8), jcc("ae", "rt_ret_t"), movzx_rx8(0, 7, 10), movzx_rx8(11, 6, 10), cmp_rr(0, 11), jcc("ne", "rt_ret_nil"), add_ri(10, 1), jmp("rt_sleq_bl")).

%% Emits -O2 slice-deforested range primitives (rt_str_range_to_sym, rt_map_get_str_range, rt_str_range_eq) avoiding slice allocation.
xa_rt_emit_o2_range_prims_onto(Acc) ->
    xa_asm(Acc, label("rt_str_range_to_sym"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), test_ri(2, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), sar_ri(2, 3), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_sr2s_tag5"), mov_rm(9, 7, 6), cmp_rr(2, 9), jcc("a", "rt_prim_oob"), cmp_rr(6, 2), jcc("a", "rt_prim_oob"), lea_rm(7, 7, 14), add_rr(7, 6), sub_rr(2, 6), mov_rr(6, 2), jmp("rt_intern_buf"), label("rt_sr2s_tag5"), cmp_ri(0, 5), jcc("ne", "rt_bytes_notstr"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_bytes_notstr"), mov_rm(8, 7, 11), mov_rm(9, 7, 19), mov_rm(7, 7, 3), cmp_rr(2, 9), jcc("a", "rt_prim_oob"), cmp_rr(6, 2), jcc("a", "rt_prim_oob"), lea_rm(7, 7, 14), add_rr(7, 8), add_rr(7, 6), sub_rr(2, 6), mov_rr(6, 2), jmp("rt_intern_buf"), label("rt_map_get_str_range"), test_ri(2, 7), jcc("ne", "rt_prim_oob"), test_ri(1, 7), jcc("ne", "rt_prim_oob"), sar_ri(2, 3), sar_ri(1, 3), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_mgsr_s5"), mov_ri(8, 0), mov_rm(9, 6, 6), jmp("rt_mgsr_schk"), label("rt_mgsr_s5"), cmp_ri(0, 5), jcc("ne", "rt_bytes_notstr"), mov_rm(0, 6, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_bytes_notstr"), mov_rm(8, 6, 11), mov_rm(9, 6, 19), mov_rm(6, 6, 3), label("rt_mgsr_schk"), cmp_ri(2, 0), jcc("l", "rt_prim_oob"), cmp_rr(2, 1), jcc("g", "rt_prim_oob"), cmp_rr(1, 9), jcc("g", "rt_prim_oob"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_not_map"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("ne", "rt_err_not_map"), lea_rm(6, 6, 14), add_rr(6, 8), add_rr(6, 2), sub_rr(1, 2), mov_rm(8, 7, 11), cmp_ri(8, 7), jcc("e", "rt_ret_nil"), mov_rr(7, 6), mov_rr(6, 1), push(8), mov_rrip(11, "rt_hash_seed"), mov_rr(9, 6), mov_rr(10, 7), call("rt_vh_sloop"), pop(8), mov_rr(9, 0), mov_ri(10, 0), label("rt_mgsr_loop"), mov_rm(11, 8, 3), mov_ri(0, 4294967296), test_rr(11, 0), jcc("ne", "rt_mgsr_coll"), mov_rr(0, 9), mov_rr(1, 10), shr_rcl(0), and_ri(0, 31), mov_rr(1, 0), mov_ri(2, 1), shl_rcl(2), test_rr(11, 2), jcc("e", "rt_ret_nil"), sub_ri(2, 1), and_rr(2, 11), popcnt_rr(2, 2), lea_rm(0, 8, 11), mov_rx64(2, 0, 2), mov_rr(8, 2), add_ri(10, 5), test_ri(2, 4), jcc("ne", "rt_mgsr_loop"), label("rt_mgsr_leaf"), mov_rm(0, 2, 7), mov_rr(1, 0), and_ri(1, 7), cmp_ri(1, 5), jcc("ne", "rt_ret_nil"), mov_rm(1, 0, -5), and_ri(1, 248), cmp_ri(1, 200), jcc("ne", "rt_ret_nil"), mov_rm(1, 0, 19), cmp_rr(1, 6), jcc("ne", "rt_ret_nil"), mov_rm(1, 0, 11), mov_rm(0, 0, 3), lea_rm(0, 0, 14), add_rr(0, 1), label("rt_mgsr_lcmp"), cmp_rr(7, 0), jcc("e", "rt_mgsr_lhit"), label("rt_mgsr_lq"), cmp_ri(6, 8), jcc("b", "rt_mgsr_lb1"), mov_rm(8, 7, 0), mov_rm(9, 0, 0), cmp_rr(8, 9), jcc("ne", "rt_ret_nil"), add_ri(7, 8), add_ri(0, 8), sub_ri(6, 8), jmp("rt_mgsr_lq"), label("rt_mgsr_lb1"), mov_ri(10, 0), label("rt_mgsr_lbl"), cmp_rr(10, 6), jcc("ae", "rt_mgsr_lhit"), movzx_rx8(8, 7, 10), movzx_rx8(9, 0, 10), cmp_rr(8, 9), jcc("ne", "rt_ret_nil"), add_ri(10, 1), jmp("rt_mgsr_lbl"), label("rt_mgsr_lhit"), mov_rm(0, 2, 15), ret(), label("rt_mgsr_coll"), mov_rm(9, 8, -5), shr_ri(9, 8), sub_ri(9, 16), shr_ri(9, 3), lea_rm(8, 8, 11), mov_ri(10, 0), label("rt_mgsr_cloop"), cmp_rr(10, 9), jcc("ae", "rt_ret_nil"), mov_rx64(2, 8, 10), mov_rm(0, 2, 7), mov_rr(1, 0), and_ri(1, 7), cmp_ri(1, 5), jcc("ne", "rt_mgsr_cnext"), mov_rm(1, 0, -5), and_ri(1, 248), cmp_ri(1, 200), jcc("ne", "rt_mgsr_cnext"), mov_rm(1, 0, 19), cmp_rr(1, 6), jcc("ne", "rt_mgsr_cnext"), mov_rm(1, 0, 11), mov_rm(0, 0, 3), lea_rm(0, 0, 14), add_rr(0, 1), label("rt_mgsr_ccmp"), cmp_rr(7, 0), jcc("e", "rt_mgsr_chit_val"), push(8), mov_ri(1, 0), label("rt_mgsr_cbloop"), cmp_rr(1, 6), jcc("ae", "rt_mgsr_chit"), movzx_rx8(8, 7, 1), movzx_rx8(11, 0, 1), cmp_rr(8, 11), jcc("ne", "rt_mgsr_cmiss"), add_ri(1, 1), jmp("rt_mgsr_cbloop"), label("rt_mgsr_cmiss"), pop(8), label("rt_mgsr_cnext"), add_ri(10, 1), call("rt_sandbox_tick"), jmp("rt_mgsr_cloop"), label("rt_mgsr_chit"), pop(8), label("rt_mgsr_chit_val"), mov_rm(0, 2, 15), ret(), label("rt_str_range_eq"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), test_ri(2, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), sar_ri(2, 3), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_sreq_s5"), mov_ri(8, 0), mov_rm(9, 7, 6), jmp("rt_sreq_schk"), label("rt_sreq_s5"), cmp_ri(0, 5), jcc("ne", "rt_bytes_notstr"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_bytes_notstr"), mov_rm(8, 7, 11), mov_rm(9, 7, 19), mov_rm(7, 7, 3), label("rt_sreq_schk"), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 2), jcc("g", "rt_prim_oob"), cmp_rr(2, 9), jcc("g", "rt_prim_oob"), lea_rm(7, 7, 14), add_rr(7, 8), add_rr(7, 6), sub_rr(2, 6), mov_rr(8, 2), mov_rr(0, 1), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_sreq_b5"), mov_rm(9, 1, 6), lea_rm(6, 1, 14), jmp("rt_sleq_cmp"), label("rt_sreq_b5"), cmp_ri(0, 5), jcc("ne", "rt_bytes_notstr"), mov_rm(0, 1, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_bytes_notstr"), mov_rm(9, 1, 19), mov_rm(10, 1, 11), mov_rm(6, 1, 3), lea_rm(6, 6, 14), add_rr(6, 10), jmp("rt_sleq_cmp")).

%% Emits the complete string slice and -O2 deforested range-primitive subsystem.
xa_rt_emit_slice_ops_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_slice_core_onto(_Th1),
    _Th3 = xa_rt_emit_slice_conv_eq_onto(_Th2),
    _Th4 = xa_rt_emit_o2_range_prims_onto(_Th3),
    xa_rt_emit_o2_range_strict_onto(_Th4).

%% D3: strict -O2 range primitives. Same index/type/bounds contract as rt_b_slice (0 <= i <= j <= len, fixnum
%% indices, string-or-slice source) so the -O2 slice-deforestation rewrites keep -O1 error behaviour.
%% rt_slice_chk(s i j) -> nil (check only); rt_str_range_to_str(s i j) -> fresh string (bounds-checked substring).
xa_rt_range_strict_hdr_onto(Lt5, Lchk, Buf) ->
    xa_asm(Buf, test_ri(6, 7), jcc("ne", "rt_prim_oob"), test_ri(2, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), sar_ri(2, 3), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", Lt5), mov_ri(8, 0), mov_rm(9, 7, 6), jmp(Lchk), label(Lt5), cmp_ri(0, 5), jcc("ne", "rt_bytes_notstr"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_bytes_notstr"), mov_rm(8, 7, 11), mov_rm(9, 7, 19), mov_rm(7, 7, 3), label(Lchk), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 2), jcc("g", "rt_prim_oob"), cmp_rr(2, 9), jcc("g", "rt_prim_oob")).

%% Emits strict -O2 bounds-checking slice-deforestation helpers rt_slice_chk and rt_str_range_to_str.
xa_rt_emit_o2_range_strict_onto(Acc) ->
    xa_asm(Acc, label("rt_slice_chk"), xa_rt_range_strict_hdr_onto("rt_slchk_t5", "rt_slchk_c"), mov_ri(0, 7), ret(), label("rt_str_range_to_str"), xa_rt_range_strict_hdr_onto("rt_sr2str_t5", "rt_sr2str_c"), add_rr(6, 8), add_rr(2, 8), shl_ri(6, 3), shl_ri(2, 3), jmp("rt_b_substring")).

%% Verifies the list traversed by rt_b_f64_vec_from_list is properly nil-terminated before allocating.
xa_rt_emit_fvfl_chk_nil_onto(Acc) ->
    xa_asm(Acc, cmp_ri(8, 7), jcc("ne", "rt_err_pair"), cmp_ri(9, 0)).

%% Routes an i64/f64-vec-from-list count walk to its fuel-ticking copy only inside a Tier-1 sandbox (gs:[320] == 2), so
%% unsandboxed walks run the unmetered loop. Clobbers rax.
xa_rt_emit_fl_sb_route_onto(Sblbl, Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", Sblbl)).

%% Emits one rt_b_f64_vec_from_list count walk (cells in r9) exiting to rt_fvfl_cnt_done; the sandboxed copy (tick 1)
%% calls rt_sandbox_tick once per visited cell (n+1 ticks, like the packed-vector from-list builtins).
xa_rt_emit_fvfl_cnt_onto(Cnt, Tick, Acc) ->
    Buf = case (Tick =:= 1) of
        true -> xa_asm(Acc, label(Cnt), call("rt_sandbox_tick"));
        false -> xa_asm(Acc, label(Cnt))
    end,
    xa_asm(Buf, mov_rr(1, 8), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_fvfl_cnt_done"), add_ri(9, 1), mov_rm(8, 8, 15), jmp(Cnt)).

%% BigInt (tag 6) element in rcx for the rt_fvfl_fill loop: rt_f64_unbox's non-allocating round-to-nearest-even
%% conversion (the one f64-vec-set uses), saving the raw vector, cursor, dest and count registers around it.
xa_rt_emit_fvfl_big_onto(Acc) ->
    xa_asm(Acc, label("rt_fvfl_big"), cmp_ri(2, 6), jcc("ne", "rt_err_f64_r1"), push(0), push(8), push(9), push(10), mov_rr(7, 1), call("rt_f64_unbox"), pop(10), pop(9), pop(8), pop(0), movq_rx(2, 0), jmp("rt_fvfl_store")).

%% Emits f64-vec-from-list (one sandbox tick per counted cell; fixnum, f64 and BigInt elements), f64-vec-len, f64-vec-ref,
%% inline f64 boxing (rt_f64vec_box_r2), f64-vecp, and f64-vec-dot.
xa_rt_emit_f64vec_ops_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f64_vec_from_list"), mov_rr(8, 7), mov_ri(9, 0), xa_rt_emit_fl_sb_route_onto("rt_fvfl_scnt"), xa_rt_emit_fvfl_cnt_onto("rt_fvfl_cnt", 0), xa_rt_emit_fvfl_cnt_onto("rt_fvfl_scnt", 1), label("rt_fvfl_cnt_done"), fun xa_rt_emit_fvfl_chk_nil_onto/1, label("rt_fvfl_alloc"), xa_rt_pro_with(4, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 9), mov_rr(1, 9), shl_ri(1, 3), mov_mr(5, -56, 1), mov_rr(7, 1), add_ri(7, 16), mov_mr(5, -64, 7), call("rt_alloc"), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 56), mov_mr(0, 0, 2), mov_rm(1, 5, -48), mov_mr(0, 8, 1), mov_rm(8, 5, -40), lea_rm(9, 0, 16), mov_rm(10, 5, -48), label("rt_fvfl_fill"), cmp_ri(10, 0), jcc("le", "rt_fvfl_done"), mov_rm(1, 8, 7), mov_rm(8, 8, 15), test_ri(1, 7), jcc("e", "rt_fvfl_fix"), mov_rr(2, 1), and_ri(2, 7), cmp_ri(2, 5), jcc("ne", "rt_fvfl_big"), mov_rm(2, 1, -5), and_ri(2, 248), cmp_ri(2, 216), jcc("ne", "rt_err_f64_r1"), mov_rm(2, 1, 3), jmp("rt_fvfl_store"), label("rt_fvfl_fix"), sar_ri(1, 3), cvtsi2sd_xr(0, 1), movq_rx(2, 0), label("rt_fvfl_store"), mov_mr(9, 0, 2), add_ri(9, 8), sub_ri(10, 1), jmp("rt_fvfl_fill"), fun xa_rt_emit_fvfl_big_onto/1, label("rt_fvfl_done"), add_ri(0, 5), 'xa-rt-epi-onto', label("rt_b_f64_vec_len"), xa_rt_emit_pvec_chk5_onto(7, 56, "rt_err_f64v_r7"), mov_rm(0, 7, 3), shl_ri(0, 3), ret(), label("rt_b_f64_vec_ref"), xa_rt_emit_pvec_chk5_onto(7, 56, "rt_err_f64v_r7"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), mov_rm(1, 7, 3), sar_ri(6, 3), xa_rt_emit_idx_bounds_r6_r1_onto("rt_fvref_pos"), lea_rm(8, 7, 11), mov_rx64(2, 8, 6), label("rt_f64vec_box_r2"), mov_rr(0, 12), add_ri(0, 16), cmp_rr(0, 13), jcc("a", "rt_f64vec_box_slow"), mov_ri(1, 4312), mov_mr(12, 0, 1), mov_mr(12, 8, 2), lea_rm(0, 12, 5), add_ri(12, 16), ret(), label("rt_f64vec_box_slow"), xa_rt_pro_with(3, 16), mov_mr(5, -40, 2), mov_ri(7, 16), call("rt_alloc"), mov_ri(1, 4312), mov_mr(0, 0, 1), mov_rm(2, 5, -40), mov_mr(0, 8, 2), add_ri(0, 5), 'xa-rt-epi-onto', fun xa_rt_emit_f64vecp_onto/1, fun xa_rt_emit_f64vec_dot_onto/1).

%% Emits the rt_b_f64_vecp predicate testing tag 5 with subtag 56.
xa_rt_emit_f64vecp_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f64_vecp"), xa_rt_emit_pvec_chk5_onto(7, 56, "rt_ret_nil"), jmp("rt_ret_t")).

%% Emits element-wise IEEE-754 equality for packed f64-vec with sandbox fuel charging.
xa_rt_emit_eqb_f64v_onto(Acc) ->
    xa_asm(Acc, label("rt_eqb_f64v"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), cmp_rr(8, 9), jcc("ne", "rt_eqb_no"), mov_rr(10, 8), shl_ri(10, 3), xa_rt_emit_simd_fuel_onto(10, 1, "rt_eqbf64_fok"), lea_rm(7, 7, 11), lea_rm(6, 6, 11), label("rt_eqb_f64v_loop"), cmp_ri(8, 0), jcc("e", "rt_eqb_yes"), movsd_xm(0, 7, 0), movsd_xm(1, 6, 0), ucomisd_xx(0, 1), jcc("ne", "rt_eqb_no"), jcc("b", "rt_eqb_no"), add_ri(7, 8), add_ri(6, 8), sub_ri(8, 1), jmp("rt_eqb_f64v_loop")).

%% Emits salted FNV-1a structural hashing for f64-vec (capped at 32 elements, normalizing -0.0 to +0.0).
xa_rt_emit_vh_f64v_onto(Acc) ->
    xa_asm(Acc, label("rt_vh_f64v"), mov_rm(9, 7, 3), 'xa-rt-emit-fnv-init-onto', mov_ri(8, 1099511628211), xor_ri(0, 56), imul_rr(0, 8), xor_rr(0, 9), imul_rr(0, 8), lea_rm(10, 7, 11), mov_ri(1, 0), label("rt_vh_f64v_loop"), cmp_rr(1, 9), jcc("ae", "rt_vh_ret"), cmp_ri(1, 32), jcc("ae", "rt_vh_ret"), mov_rx64(2, 10, 1), mov_rr(11, 2), shl_ri(11, 1), cmp_ri(11, 0), jcc("ne", "rt_vh_f64v_nz"), mov_ri(2, 0), label("rt_vh_f64v_nz"), xor_rr(0, 2), imul_rr(0, 8), add_ri(1, 1), jmp("rt_vh_f64v_loop")).

%% Restores callee-saved registers (r15, r14, rbx) and tears down a standard runtime stack frame before a tail jump.
xa_rt_emit_frame_teardown_onto(Acc) ->
    xa_asm(Acc, mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5)).

%% Computes 64-byte-aligned quarter-chunk [start, end) byte bounds for one of 4 parallel SIMD worker slices.
xa_rt_emit_par_chunk_bounds_onto(LblLast, LblGo, TotalOff, Acc) ->
    xa_asm(Acc, mov_rm(10, 7, TotalOff), mov_rr(0, 10), shr_ri(0, 2), and_ri(0, -64), mov_rr(8, 6), imul_rr(8, 0), cmp_ri(6, 3), jcc("e", LblLast), mov_rr(9, 8), add_rr(9, 0), jmp(LblGo), label(LblLast), mov_rr(9, 10), label(LblGo), mov_rr(10, 9), sub_rr(10, 8)).

%% Dispatches a 4-way parallel AVX2/SIMD worker kernel via rt_pool_run_avx2, branching to done on pool execution.
xa_rt_emit_par_call4_onto(KernLbl, DoneLbl, Off, Acc) ->
    xa_asm(Acc, lea_rip(7, KernLbl), mov_ri(6, 4), lea_rm(2, 5, Off), call("rt_pool_run_avx2"), cmp_ri(0, 0), jcc("ne", DoneLbl)).

%% Runs a 4-chunk reduction kernel in parallel via the pool or deterministically inline on 4 chunks to preserve FP associativity.
xa_rt_emit_par_run4_det_onto(KernLbl, LoopLbl, DoneLbl, Acc) ->
    xa_asm(Acc, xa_rt_pro_with(3, 64), mov_mr(5, -96, 7), mov_mr(5, -88, 6), mov_mr(5, -80, 8), xa_rt_emit_par_call4_onto(KernLbl, DoneLbl, -96), xor_rr(14, 14), lea_rm(15, 5, -96), label(LoopLbl), mov_rr(7, 15), mov_rr(6, 14), mov_ri(2, 4), call(KernLbl), add_ri(14, 1), cmp_ri(14, 4), jcc("b", LoopLbl), label(DoneLbl)).

%% Deterministically combines 4 partial f64 sums as (s0+s1)+(s2+s3) and tail-jumps to the f64 boxer.
xa_rt_emit_par_fp_combine4_onto(IsF64Box, Acc) ->
    Buf = xa_asm(Acc, movsd_xm(0, 5, -64)),
    Buf_1 = xa_asm(Buf, movsd_xm(1, 5, -56)),
    Buf_2 = xa_asm(Buf_1, addsd_xx(0, 1)),
    Buf_3 = xa_asm(Buf_2, movsd_xm(2, 5, -48)),
    Buf_4 = xa_asm(Buf_3, movsd_xm(3, 5, -40)),
    Buf_5 = xa_asm(Buf_4, addsd_xx(2, 3)),
    Buf_6 = xa_asm(Buf_5, addsd_xx(0, 2)),
    case al_truthy(IsF64Box) of
        true ->
            Buf2 = xa_rt_emit_frame_teardown_onto(Buf_6),
            xa_asm(Buf2, jmp("rt_f64_box"));
        false -> xa_asm(Buf_6, movq_rx(2, 0), fun xa_rt_emit_frame_teardown_onto/1, jmp("rt_f64vec_box_r2"))
    end.

%% Sums 4 partial i64 chunk results and returns either a boxed i64 value or tagged fixnum.
xa_rt_emit_par_int_combine4_onto(IsI64ToVal, Acc) ->
    Buf = xa_asm(Acc, mov_rm(0, 5, -64)),
    Buf_1 = xa_asm(Buf, mov_rm(1, 5, -56)),
    Buf_2 = xa_asm(Buf_1, add_rr(0, 1)),
    Buf_3 = xa_asm(Buf_2, mov_rm(2, 5, -48)),
    Buf_4 = xa_asm(Buf_3, add_rr(0, 2)),
    Buf_5 = xa_asm(Buf_4, mov_rm(8, 5, -40)),
    Buf_6 = xa_asm(Buf_5, add_rr(0, 8)),
    case al_truthy(IsI64ToVal) of
        true -> xa_asm(Buf_6, mov_rr(7, 0), fun xa_rt_emit_frame_teardown_onto/1, jmp("rt_i64_to_val"));
        false -> xa_asm(Buf_6, shl_ri(0, 3), fun xa_rt_emit_frame_teardown_onto/1, ret())
    end.

%% Sets up input slice pointers, end pointer, and per-worker partial-result slot pointer for a 4-way parallel reduction kernel.
xa_rt_emit_par_red_setup_onto(IsBin, PushRcx, LblLast, LblGo, Acc) ->
    Buf = xa_rt_emit_par_chunk_bounds_onto(LblLast, LblGo, 16, Acc),
    Buf_1 = xa_asm(Buf, lea_rm(1, 7, 32)),
    Buf_2 = xa_asm(Buf_1, shl_ri(6, 3)),
    Buf_3 = xa_asm(Buf_2, add_rr(1, 6)),
    Buf_4 = case al_truthy(PushRcx) of
        true -> xa_asm(Buf_3, push(1));
        false -> Buf_3
    end,
    xa_asm(case al_truthy(IsBin) of
    true -> xa_asm(Buf_4, mov_rm(6, 7, 8), add_rr(6, 8));
    false -> Buf_4
end, mov_rm(7, 7, 0), add_rr(9, 7), add_rr(7, 8), mov_rr(8, 10)).

%% Zeroes four YMM accumulators (ymm0..ymm3) for 4x-unrolled AVX2 reductions.
xa_rt_emit_ymm_zero4_onto(Acc) ->
    xa_asm(Acc, vpxor_yyy(0, 0, 0), vpxor_yyy(1, 1, 1), vpxor_yyy(2, 2, 2), vpxor_yyy(3, 3, 3)).

%% Pairwise reduces four YMM f64 accumulators into ymm0 as (ymm0+ymm1)+(ymm2+ymm3).
xa_rt_emit_ymm_red4_onto(RedLbl, Acc) ->
    xa_asm(Acc, label(RedLbl), vaddpd_yyy(0, 0, 1), vaddpd_yyy(2, 2, 3), vaddpd_yyy(0, 0, 2)).

%% Folds ymm0's upper/lower 128-bit lanes into xmm0, executes vzeroupper, and jumps to the SSE2 16-byte tail.
xa_rt_emit_ymm_fold16_onto(DoneLbl, Tail16Lbl, Acc) ->
    xa_asm(Acc, label(DoneLbl), vextractf128_xyi(1, 0, 1), vzeroupper(), addpd_xx(0, 1), jmp(Tail16Lbl)).

%% Emits one 4-wide f64 AVX2/FMA multiply-accumulate step (vfmadd231pd) at byte offset off.
xa_rt_emit_fvdot_avx_step(Accreg, Off, Acc) ->
    xa_asm(Acc, vmovupd_ym(4, 7, Off), vmovupd_ym(5, 6, Off), vfmadd231pd_yyy(Accreg, 4, 5)).

%% Emits the 128-byte-unrolled AVX2+FMA f64 dot-product loop plus 32-byte cleanup and fold to SSE2.
xa_rt_emit_f64vec_dot_avx_onto(Pfx, Acc) ->
    xa_asm(Acc, fun xa_rt_emit_ymm_zero4_onto/1, mov_rr(10, 8), and_ri(10, -128), mov_rr(11, 7), add_rr(11, 10), label((Pfx ++ "_avx_loop128")), cmp_rr(7, 11), jcc("ae", (Pfx ++ "_avx_red4")), xa_rt_emit_fvdot_avx_step(0, 0), xa_rt_emit_fvdot_avx_step(1, 32), xa_rt_emit_fvdot_avx_step(2, 64), xa_rt_emit_fvdot_avx_step(3, 96), add_ri(7, 128), add_ri(6, 128), jmp((Pfx ++ "_avx_loop128")), xa_rt_emit_ymm_red4_onto((Pfx ++ "_avx_red4")), label((Pfx ++ "_avx_loop32")), lea_rm(10, 7, 32), cmp_rr(10, 9), jcc("a", (Pfx ++ "_avx_done")), xa_rt_emit_fvdot_avx_step(0, 0), add_ri(7, 32), add_ri(6, 32), jmp((Pfx ++ "_avx_loop32")), xa_rt_emit_ymm_fold16_onto((Pfx ++ "_avx_done"), (Pfx ++ "_loop16"))).

%% Dispatches f64 dot-product chunks to AVX2+FMA (when rt_has_avx2_fma and >=32B) or SSE2.
xa_rt_emit_f64vec_dot_core_onto(Pfx, IsKern, Acc) ->
    xa_asm(Acc, cmp_ri(8, 32), jcc("b", (Pfx ++ "_sse2")), mov_rrip(0, "rt_has_avx2_fma"), cmp_ri(0, 0), jcc("e", (Pfx ++ "_sse2")), xa_rt_emit_f64vec_dot_avx_onto(Pfx), xa_rt_emit_f64vec_dot_sse_onto(Pfx, IsKern)).

%% Charges sandbox fuel proportional to SIMD vector size (n/64 + 1) when executing inside a sandbox. Traps only when
%% the charge exceeds the remaining fuel (result < 0), like rt_sandbox_tick and the portable rt_w1d_sb_charge.
xa_rt_emit_simd_fuel_onto(Lreg, Sreg, Oklbl, Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", Oklbl), mov_rr(Sreg, Lreg), shr_ri(Sreg, 6), add_ri(Sreg, 1), mov_rgs(0, 328), sub_rr(0, Sreg), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label(Oklbl)).

%% Emits rt_b_f64_vec_dot with length/type validation, sandbox fuel, 128 KiB 4-way parallel threshold, and worker kernel.
xa_rt_emit_f64vec_dot_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f64_vec_dot"), xa_rt_emit_pvec_chk5_onto(7, 56, "rt_err_f64v_r7"), xa_rt_emit_pvec_chk5_onto(6, 56, "rt_err_f64v_r6"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), cmp_rr(8, 9), jcc("ne", "rt_prim_oob"), shl_ri(8, 3), xa_rt_emit_simd_fuel_onto(8, 10, "rt_fvdot_sbok"), lea_rm(7, 7, 11), lea_rm(6, 6, 11), cmp_ri(8, 131072), jcc("ae", "rt_fvdot_par"), mov_rr(9, 7), add_rr(9, 8), xa_rt_emit_f64vec_dot_core_onto("rt_fvdot", nil), label("rt_fvdot_par"), xa_rt_emit_par_run4_det_onto("rt_fvdot_parkern", "rt_fvdot_pfb", "rt_fvdot_pdone"), xa_rt_emit_par_fp_combine4_onto(nil), label("rt_fvdot_parkern"), xa_rt_emit_par_red_setup_onto(true, nil, "rt_fvdotk_last", "rt_fvdotk_go"), xa_rt_emit_f64vec_dot_core_onto("rt_fvdotk", true)).

%% Emits the 64-byte-unrolled 4-accumulator SSE2 f64 dot-product loop.
xa_rt_emit_f64vec_dot_sse_onto(Pfx, IsKern, Acc) ->
    xa_asm(Acc, label((Pfx ++ "_sse2")), mov_ri(0, 0), movq_xr(0, 0), movq_xr(1, 0), movq_xr(2, 0), movq_xr(3, 0), mov_rr(10, 8), and_ri(10, -64), mov_rr(11, 7), add_rr(11, 10), label((Pfx ++ "_loop64")), cmp_rr(7, 11), jcc("ae", (Pfx ++ "_red4")), movupd_xm(4, 7, 0), movupd_xm(5, 6, 0), mulpd_xx(4, 5), addpd_xx(0, 4), movupd_xm(4, 7, 16), movupd_xm(5, 6, 16), mulpd_xx(4, 5), addpd_xx(1, 4), movupd_xm(4, 7, 32), movupd_xm(5, 6, 32), mulpd_xx(4, 5), addpd_xx(2, 4), movupd_xm(4, 7, 48), movupd_xm(5, 6, 48), mulpd_xx(4, 5), addpd_xx(3, 4), add_ri(7, 64), add_ri(6, 64), jmp((Pfx ++ "_loop64")), xa_rt_emit_f64vec_dot_tail_onto(Pfx, IsKern)).

%% Reduces the 4 SSE2 dot accumulators, processes remaining 16B/8B elements, and stores or boxes the f64 result.
xa_rt_emit_f64vec_dot_tail_onto(Pfx, IsKern, Acc) ->
    Buf = xa_asm(Acc, label((Pfx ++ "_red4"))),
    Buf_1 = xa_asm(Buf, addpd_xx(0, 1)),
    Buf_2 = xa_asm(Buf_1, addpd_xx(2, 3)),
    Buf_3 = xa_asm(Buf_2, addpd_xx(0, 2)),
    Buf_4 = xa_asm(Buf_3, label((Pfx ++ "_loop16"))),
    Buf_5 = xa_asm(Buf_4, lea_rm(10, 7, 16)),
    Buf_6 = xa_asm(Buf_5, cmp_rr(10, 9)),
    Buf_7 = xa_asm(Buf_6, jcc("a", (Pfx ++ "_hsum"))),
    Buf_8 = xa_asm(Buf_7, movupd_xm(4, 7, 0)),
    Buf_9 = xa_asm(Buf_8, movupd_xm(5, 6, 0)),
    Buf_10 = xa_asm(Buf_9, mulpd_xx(4, 5)),
    Buf_11 = xa_asm(Buf_10, addpd_xx(0, 4)),
    Buf_12 = xa_asm(Buf_11, add_ri(7, 16)),
    Buf_13 = xa_asm(Buf_12, add_ri(6, 16)),
    Buf_14 = xa_asm(Buf_13, jmp((Pfx ++ "_loop16"))),
    Buf_15 = xa_asm(Buf_14, label((Pfx ++ "_hsum"))),
    Buf_16 = xa_asm(Buf_15, unpckhpd_xx(1, 0)),
    Buf_17 = xa_asm(Buf_16, unpckhpd_xx(1, 1)),
    Buf_18 = xa_asm(Buf_17, addsd_xx(0, 1)),
    Buf_19 = xa_asm(Buf_18, cmp_rr(7, 9)),
    Buf_20 = xa_asm(Buf_19, jcc("ae", (Pfx ++ "_box"))),
    Buf_21 = xa_asm(Buf_20, movsd_xm(4, 7, 0)),
    Buf_22 = xa_asm(Buf_21, movsd_xm(5, 6, 0)),
    Buf_23 = xa_asm(Buf_22, mulsd_xx(4, 5)),
    Buf_24 = xa_asm(Buf_23, addsd_xx(0, 4)),
    Buf_25 = xa_asm(Buf_24, label((Pfx ++ "_box"))),
    case al_truthy(IsKern) of
        true ->
            Buf2 = xa_asm(Buf_25, movsd_mx(1, 0, 0)),
            xa_asm(Buf2, ret());
        false ->
            Buf2_1 = xa_asm(Buf_25, movq_rx(2, 0)),
            xa_asm(Buf2_1, jmp("rt_f64vec_box_r2"))
    end.

%% Emits i64-vecp, i64-vec-len, and i64-vec-make (subtag 136, capped at 33,554,432 elements, SIMD-proportional sandbox fuel)
%% and chains ops2.
xa_rt_emit_i64vec_ops_onto(Acc) ->
    xa_asm(Acc, label("rt_b_i64_vecp"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_ret_nil"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 136), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_i64_vec_len"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_i64v_r7"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 136), jcc("ne", "rt_err_i64v_r7"), mov_rm(0, 7, 3), shl_ri(0, 3), ret(), label("rt_b_i64_vec_make"), test_ri(7, 7), jcc("ne", "rt_prim_oob"), sar_ri(7, 3), cmp_ri(7, 0), fun xa_rt_emit_i64vm_cap_onto/1, xa_rt_emit_simd_fuel_onto(7, 9, "rt_i64vm_fok"), test_ri(6, 7), jcc("ne", "rt_i64vm_slow"), mov_rr(8, 7), shl_ri(8, 3), add_ri(8, 16), mov_rr(0, 12), add_rr(0, 8), cmp_rr(0, 13), jcc("a", "rt_i64vm_slow"), sar_ri(6, 3), mov_rr(10, 12), mov_rr(12, 0), mov_rr(2, 8), shl_ri(2, 8), or_ri(2, 136), mov_mr(10, 0, 2), mov_mr(10, 8, 7), mov_rr(0, 10), mov_rr(1, 7), mov_rr(2, 6), lea_rm(8, 0, 16), label("rt_i64vm_ff32"), cmp_ri(1, 4), jcc("b", "rt_i64vm_ff1"), mov_mr(8, 0, 2), mov_mr(8, 8, 2), mov_mr(8, 16, 2), mov_mr(8, 24, 2), add_ri(8, 32), sub_ri(1, 4), jmp("rt_i64vm_ff32"), label("rt_i64vm_ff1"), cmp_ri(1, 0), jcc("e", "rt_i64vm_fret"), mov_mr(8, 0, 2), add_ri(8, 8), sub_ri(1, 1), jmp("rt_i64vm_ff1"), label("rt_i64vm_fret"), add_ri(0, 5), ret(), label("rt_i64vm_slow"), xa_rt_pro_with(3, 32), mov_mr(5, -40, 7), mov_rr(7, 6), call("rt_i64vec_to_raw"), mov_mr(5, -48, 0), mov_rm(7, 5, -40), shl_ri(7, 3), add_ri(7, 16), mov_mr(5, -56, 7), call("rt_alloc"), mov_rm(2, 5, -56), shl_ri(2, 8), or_ri(2, 136), mov_mr(0, 0, 2), mov_rm(1, 5, -40), mov_mr(0, 8, 1), mov_rm(2, 5, -48), lea_rm(8, 0, 16), label("rt_i64vm_s32"), cmp_ri(1, 4), jcc("b", "rt_i64vm_s1"), mov_mr(8, 0, 2), mov_mr(8, 8, 2), mov_mr(8, 16, 2), mov_mr(8, 24, 2), add_ri(8, 32), sub_ri(1, 4), jmp("rt_i64vm_s32"), label("rt_i64vm_s1"), cmp_ri(1, 0), jcc("e", "rt_i64vm_done"), mov_mr(8, 0, 2), add_ri(8, 8), sub_ri(1, 1), jmp("rt_i64vm_s1"), label("rt_i64vm_done"), add_ri(0, 5), 'xa-rt-epi-onto', fun xa_rt_emit_i64vec_ops2_onto/1).

%% Emits one rt_b_i64_vec_from_list count walk (cells in r9, range-checking BigInt elements before allocating) exiting to
%% rt_i64fl_cdone; the sandboxed copy (tick 1) calls rt_sandbox_tick once per visited cell (n+1 ticks).
xa_rt_emit_i64fl_cnt_onto(Cnt, Next, Tick, Acc) ->
    Buf = case (Tick =:= 1) of
        true -> xa_asm(Acc, label(Cnt), call("rt_sandbox_tick"));
        false -> xa_asm(Acc, label(Cnt))
    end,
    xa_asm(Buf, mov_rr(1, 8), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_i64fl_cdone"), mov_rm(2, 8, 7), test_ri(2, 7), jcc("e", Next), push(7), push(8), push(9), mov_rr(7, 2), call("rt_i64vec_to_raw"), pop(9), pop(8), pop(7), mov_ri(10, 1), label(Next), add_ri(9, 1), mov_rm(8, 8, 15), jmp(Cnt)).

%% Emits rt_b_i64_vec_from_list, validating proper lists of signed 64-bit integers before allocation (one sandbox tick per
%% counted cell, like the packed-vector from-list builtins), with a frameless nursery fast path for all-fixnum lists.
xa_rt_emit_i64vec_ops2_onto(Acc) ->
    xa_asm(Acc, label("rt_b_i64_vec_from_list"), mov_rr(8, 7), mov_ri(9, 0), mov_ri(10, 0), xa_rt_emit_fl_sb_route_onto("rt_i64fl_scnt"), xa_rt_emit_i64fl_cnt_onto("rt_i64fl_cnt", "rt_i64fl_cnext", 0), xa_rt_emit_i64fl_cnt_onto("rt_i64fl_scnt", "rt_i64fl_scnext", 1), label("rt_i64fl_cdone"), cmp_ri(8, 7), jcc("ne", "rt_err_pair"), cmp_ri(10, 0), jcc("ne", "rt_i64fl_slow"), cmp_ri(9, 33554432), jcc("a", "rt_i64fl_slow"), mov_rr(1, 9), shl_ri(1, 3), add_ri(1, 16), mov_rr(11, 12), add_rr(11, 1), cmp_rr(11, 13), jcc("a", "rt_i64fl_slow"), mov_rr(0, 12), mov_rr(12, 11), shl_ri(1, 8), or_ri(1, 136), mov_mr(0, 0, 1), mov_mr(0, 8, 9), lea_rm(11, 0, 16), mov_rr(8, 7), cmp_ri(9, 0), jcc("e", "rt_i64fl_fdone"), label("rt_i64fl_ffill"), mov_rm(2, 8, 7), sar_ri(2, 3), mov_mr(11, 0, 2), add_ri(11, 8), mov_rm(8, 8, 15), sub_ri(9, 1), jcc("ne", "rt_i64fl_ffill"), label("rt_i64fl_fdone"), add_ri(0, 5), ret(), label("rt_i64fl_slow"), xa_rt_pro_with(5, 16), mov_mr(5, -40, 7), mov_mr(5, -56, 9), mov_rr(7, 9), shl_ri(7, 3), add_ri(7, 16), mov_mr(5, -64, 7), call("rt_alloc"), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 136), mov_mr(0, 0, 2), mov_rm(1, 5, -56), mov_mr(0, 8, 1), mov_rm(8, 5, -40), lea_rm(9, 0, 16), label("rt_i64fl_fill"), mov_rr(1, 8), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_i64fl_done"), mov_rm(2, 8, 7), test_ri(2, 7), jcc("ne", "rt_i64fl_big"), sar_ri(2, 3), label("rt_i64fl_store"), mov_mr(9, 0, 2), add_ri(9, 8), mov_rm(8, 8, 15), jmp("rt_i64fl_fill"), label("rt_i64fl_big"), sub_ri(4, 8), push(0), push(8), push(9), mov_rr(7, 2), call("rt_i64vec_to_raw"), mov_rr(2, 0), pop(9), pop(8), pop(0), add_ri(4, 8), jmp("rt_i64fl_store"), label("rt_i64fl_done"), add_ri(0, 5), 'xa-rt-epi-onto', fun xa_rt_emit_i64vec_ops3_onto/1).

%% Emits i64-vec-ref, fuel-charged copy-on-write i64-vec-set, and overflow-checked/parallel i64-vec-sum (promoting to BigInt
%% on overflow).
xa_rt_emit_i64vec_ops3_onto(Acc) ->
    xa_asm(Acc, label("rt_b_i64_vec_ref"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_i64v_r7"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 136), jcc("ne", "rt_err_i64v_r7"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rm(1, 7, 3), cmp_ri(6, 0), jcc("ge", "rt_i64ref_pos"), add_rr(6, 1), label("rt_i64ref_pos"), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), lea_rm(8, 7, 11), mov_rx64(7, 8, 6), jmp("rt_i64_to_val"), label("rt_b_i64_vec_set"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_i64v_r7"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 136), jcc("ne", "rt_err_i64v_r7"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rm(1, 7, 3), cmp_ri(6, 0), jcc("ge", "rt_i64set_pos"), add_rr(6, 1), label("rt_i64set_pos"), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 1), jcc("ge", "rt_prim_oob"), xa_rt_pro_with(4, 24), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -64, 1), mov_rr(7, 2), call("rt_i64vec_to_raw"), mov_mr(5, -56, 0), mov_rm(7, 5, -64), xa_rt_emit_simd_fuel_onto(7, 9, "rt_i64set_fok"), shl_ri(7, 3), add_ri(7, 16), call("rt_alloc"), mov_rm(6, 5, -40), sub_ri(6, 5), mov_rr(7, 0), mov_rm(1, 5, -64), add_ri(1, 2), rep_movsq(), mov_rm(6, 5, -48), mov_rm(2, 5, -56), lea_rm(8, 0, 16), mov_xr64(8, 6, 2), add_ri(0, 5), 'xa-rt-epi-onto', label("rt_b_i64_vec_sum"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_i64v_r7"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 136), jcc("ne", "rt_err_i64v_r7"), mov_rm(1, 7, 3), xa_rt_emit_simd_fuel_onto(1, 8, "rt_i64sum_sbok"), cmp_ri(1, 16384), jcc("ae", "rt_i64sum_par"), lea_rm(8, 7, 11), xor_rr(0, 0), xor_rr(9, 9), label("rt_i64sum_loop"), cmp_rr(9, 1), jcc("ae", "rt_i64sum_done"), mov_rx64(2, 8, 9), add_rr(0, 2), jcc("o", "rt_i64sum_big"), add_ri(9, 1), jmp("rt_i64sum_loop"), label("rt_i64sum_done"), mov_rr(7, 0), jmp("rt_i64_to_val"), fun xa_rt_emit_i64sum_big_onto/1).

%% Emits the BigInt overflow fallback loop for rt_b_i64_vec_sum and chains its 4-way parallel path.
xa_rt_emit_i64sum_big_onto(Acc) ->
    xa_asm(Acc, label("rt_i64sum_big"), sub_rr(0, 2), label("rt_i64sum_big_go"), xa_rt_pro_with(5, 32), mov_mr(5, -40, 7), mov_mr(5, -56, 9), mov_mr(5, -64, 1), mov_rr(7, 0), call("rt_i64_to_val"), mov_mr(5, -48, 0), label("rt_i64sum_bloop"), call("rt_sandbox_tick"), mov_rm(9, 5, -56), mov_rm(1, 5, -64), cmp_rr(9, 1), jcc("ae", "rt_i64sum_bdone"), mov_rm(8, 5, -40), lea_rm(8, 8, 11), mov_rx64(7, 8, 9), call("rt_i64_to_val"), mov_rm(7, 5, -48), mov_rr(6, 0), call("rt_add2"), mov_mr(5, -48, 0), mov_rm(9, 5, -56), add_ri(9, 1), mov_mr(5, -56, 9), jmp("rt_i64sum_bloop"), label("rt_i64sum_bdone"), mov_rm(0, 5, -48), 'xa-rt-epi-onto', fun xa_rt_emit_i64sum_par_onto/1).

%% Loads and adds one i64 element inside the parallel i64-vec-sum worker, flagging overflow to the parent.
xa_rt_emit_i64sum_par_step_onto(Off, Acc) ->
    xa_asm(Acc, mov_rm(2, 7, Off), add_rr(0, 2), jcc("o", "rt_i64sk_ovf")).

%% Adds one parallel chunk's i64 partial sum into rax, falling back to BigInt summation on signed overflow.
xa_rt_emit_i64sum_par_add_onto(Off, Acc) ->
    xa_asm(Acc, mov_rm(2, 5, Off), add_rr(0, 2), jcc("o", "rt_i64sum_pbig")).

%% Emits the 4-way parallel dispatcher and overflow-checked reduction combiner for rt_b_i64_vec_sum.
xa_rt_emit_i64sum_par_onto(Acc) ->
    xa_asm(Acc, label("rt_i64sum_par"), xa_rt_pro_with(4, 88), mov_mr(5, -40, 7), mov_mr(5, -48, 1), lea_rm(8, 7, 11), mov_mr(5, -128, 8), mov_rr(2, 1), shl_ri(2, 3), mov_mr(5, -120, 2), xor_rr(0, 0), mov_mr(5, -80, 0), mov_mr(5, -72, 0), mov_mr(5, -64, 0), mov_mr(5, -56, 0), xa_rt_emit_par_call4_onto("rt_i64sum_parkern", "rt_i64sum_pdone", -128), mov_rm(7, 5, -40), mov_rm(1, 5, -48), lea_rm(8, 7, 11), fun xa_rt_emit_frame_teardown_onto/1, xor_rr(0, 0), xor_rr(9, 9), jmp("rt_i64sum_loop"), label("rt_i64sum_pdone"), mov_rm(2, 5, -80), mov_rm(10, 5, -72), or_rr(2, 10), mov_rm(10, 5, -64), or_rr(2, 10), mov_rm(10, 5, -56), or_rr(2, 10), cmp_ri(2, 0), jcc("ne", "rt_i64sum_pbig"), mov_rm(0, 5, -112), xa_rt_emit_i64sum_par_add_onto(-104), xa_rt_emit_i64sum_par_add_onto(-96), xa_rt_emit_i64sum_par_add_onto(-88), mov_rr(7, 0), fun xa_rt_emit_frame_teardown_onto/1, jmp("rt_i64_to_val"), label("rt_i64sum_pbig"), mov_rm(7, 5, -40), mov_rm(1, 5, -48), fun xa_rt_emit_frame_teardown_onto/1, xor_rr(0, 0), xor_rr(9, 9), jmp("rt_i64sum_big_go"), fun xa_rt_emit_i64sum_parkern_onto/1).

%% Emits the 4x-unrolled parallel worker kernel for i64-vec-sum with per-chunk signed overflow flags.
xa_rt_emit_i64sum_parkern_onto(Acc) ->
    xa_asm(Acc, label("rt_i64sum_parkern"), xa_rt_emit_par_chunk_bounds_onto("rt_i64sk_last", "rt_i64sk_go", 8), mov_rr(1, 6), shl_ri(1, 3), add_rr(1, 7), add_ri(1, 16), mov_rm(7, 7, 0), add_rr(9, 7), add_rr(7, 8), xor_rr(0, 0), label("rt_i64sk_loop32"), lea_rm(10, 7, 32), cmp_rr(10, 9), jcc("a", "rt_i64sk_tail"), xa_rt_emit_i64sum_par_step_onto(0), xa_rt_emit_i64sum_par_step_onto(8), xa_rt_emit_i64sum_par_step_onto(16), xa_rt_emit_i64sum_par_step_onto(24), add_ri(7, 32), jmp("rt_i64sk_loop32"), label("rt_i64sk_tail"), cmp_rr(7, 9), jcc("ae", "rt_i64sk_done"), xa_rt_emit_i64sum_par_step_onto(0), add_ri(7, 8), jmp("rt_i64sk_tail"), label("rt_i64sk_done"), mov_mr(1, 0, 0), ret(), label("rt_i64sk_ovf"), mov_ri(2, 1), mov_mr(1, 32, 2), ret()).

%% Emits element-wise f64-vec-add/mul, scale, sum, axpy, set, and FBIP in-place vector mutators.
xa_rt_emit_f64vec_extra_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_f64vec_binop_onto("rt_b_f64_vec_add", "rt_fvadd", "vaddpd-yyy", "addpd-xx", "addsd-xx", _Th1),
    _Th3 = xa_rt_emit_f64vec_binop_onto("rt_b_f64_vec_mul", "rt_fvmul", "vmulpd-yyy", "mulpd-xx", "mulsd-xx", _Th2),
    _Th4 = xa_rt_emit_f64vec_scale_onto(_Th3),
    _Th5 = xa_rt_emit_f64vec_sum_onto(_Th4),
    _Th6 = xa_rt_emit_f64vec_axpy_onto(_Th5),
    _Th7 = xa_rt_emit_f64vec_set_onto(_Th6),
    xa_rt_emit_fbip_vecs_onto(_Th7).

%% Emits a validated element-wise f64-vec binary op (add or mul) with equal-length checks and sandbox fuel.
xa_rt_emit_f64vec_binop_onto(Flbl, Pfx, Ypdop, Pdop, Sdop, Acc) ->
    xa_asm(Acc, label(Flbl), xa_rt_emit_pvec_chk5_onto(7, 56, "rt_err_f64v_r7"), xa_rt_emit_pvec_chk5_onto(6, 56, "rt_err_f64v_r6"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), cmp_rr(8, 9), jcc("ne", "rt_prim_oob"), shl_ri(8, 3), xa_rt_emit_simd_fuel_onto(8, 10, (Pfx ++ "_sbok")), xa_rt_emit_f64vec_binop_body_onto(Pfx, Ypdop, Pdop, Sdop)).

%% Emits one 4-wide f64 AVX2 load-op-store step at byte offset off.
xa_rt_emit_fvbin_avx_step(Y0, Y1, Off, Ypdop, Acc) ->
    xa_asm(Acc, vmovupd_ym(Y0, 7, Off), vmovupd_ym(Y1, 6, Off), xa_op3(Ypdop, Y0, Y0, Y1), vmovupd_my(9, Off, Y0)).

%% Emits the 64B/32B AVX2 loop for element-wise f64-vec binary ops followed by vzeroupper.
xa_rt_emit_f64vec_binop_avx_onto(Pfx, Ypdop, Acc) ->
    xa_asm(Acc, mov_rr(11, 10), and_ri(11, -64), add_rr(11, 9), label((Pfx ++ "_avx_loop64")), cmp_rr(9, 11), jcc("ae", (Pfx ++ "_avx_loop32")), xa_rt_emit_fvbin_avx_step(0, 1, 0, Ypdop), xa_rt_emit_fvbin_avx_step(2, 3, 32, Ypdop), add_ri(7, 64), add_ri(6, 64), add_ri(9, 64), jmp((Pfx ++ "_avx_loop64")), label((Pfx ++ "_avx_loop32")), lea_rm(10, 9, 32), cmp_rr(10, 8), jcc("a", (Pfx ++ "_avx_done")), xa_rt_emit_fvbin_avx_step(0, 1, 0, Ypdop), add_ri(7, 32), add_ri(6, 32), add_ri(9, 32), label((Pfx ++ "_avx_done")), vzeroupper(), jmp((Pfx ++ "_loop16"))).

%% Dispatches element-wise f64-vec binary chunks to AVX2 or SSE2 based on size and rt_has_avx2_fma.
xa_rt_emit_f64vec_binop_core_onto(Pfx, Ypdop, Pdop, Sdop, IsKern, Acc) ->
    xa_asm(Acc, cmp_ri(10, 32), jcc("b", (Pfx ++ "_sse2")), mov_rrip(2, "rt_has_avx2_fma"), cmp_ri(2, 0), jcc("e", (Pfx ++ "_sse2")), xa_rt_emit_f64vec_binop_avx_onto(Pfx, Ypdop), label((Pfx ++ "_sse2")), and_ri(10, -32), mov_rr(11, 9), add_rr(11, 10), xa_rt_emit_f64vec_binop_loop_onto(Pfx, Pdop, Sdop, IsKern)).

%% Allocates the output f64-vec and runs element-wise add/mul either via 4-way parallel dispatch (>=128 KiB) or sequentially.
xa_rt_emit_f64vec_binop_body_onto(Pfx, Ypdop, Pdop, Sdop, Acc) ->
    xa_asm(Acc, label((Pfx ++ "_go")), xa_rt_pro_with(5, 64), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 8), mov_rr(7, 8), add_ri(7, 16), mov_mr(5, -64, 7), call("rt_alloc"), mov_rr(14, 0), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 56), mov_mr(14, 0, 2), mov_rm(8, 5, -56), mov_rr(1, 8), shr_ri(1, 3), mov_mr(14, 8, 1), lea_rm(9, 14, 16), mov_rm(7, 5, -40), lea_rm(7, 7, 11), mov_rm(6, 5, -48), lea_rm(6, 6, 11), mov_rr(10, 8), cmp_ri(10, 131072), jcc("b", (Pfx ++ "_seq")), mov_mr(5, -112, 7), mov_mr(5, -104, 6), mov_mr(5, -96, 9), mov_mr(5, -88, 10), xa_rt_emit_par_call4_onto((Pfx ++ "_parkern"), (Pfx ++ "_done"), -112), mov_rm(7, 5, -112), mov_rm(6, 5, -104), mov_rm(9, 5, -96), mov_rm(10, 5, -88), label((Pfx ++ "_seq")), mov_rr(8, 9), add_rr(8, 10), xa_rt_emit_f64vec_binop_core_onto(Pfx, Ypdop, Pdop, Sdop, nil), xa_rt_emit_f64vec_binop_parkern_onto(Pfx, Ypdop, Pdop, Sdop)).

%% Emits the 4-way parallel chunk worker kernel for element-wise f64-vec binary ops.
xa_rt_emit_f64vec_binop_parkern_onto(Pfx, Ypdop, Pdop, Sdop, Acc) ->
    Kpfx = (Pfx ++ "k"),
    xa_asm(Acc, label((Pfx ++ "_parkern")), xa_rt_emit_par_chunk_bounds_onto((Kpfx ++ "_last"), (Kpfx ++ "_go"), 24), mov_rr(1, 7), mov_rm(7, 1, 0), add_rr(7, 8), mov_rm(6, 1, 8), add_rr(6, 8), mov_rm(9, 1, 16), add_rr(9, 8), mov_rr(8, 9), add_rr(8, 10), xa_rt_emit_f64vec_binop_core_onto(Kpfx, Ypdop, Pdop, Sdop, true)).

%% Emits the SSE2 32B/16B and scalar 8B tail loop for element-wise f64-vec binary ops.
xa_rt_emit_f64vec_binop_loop_onto(Pfx, Pdop, Sdop, IsKern, Acc) ->
    Buf = xa_asm(Acc, label((Pfx ++ "_loop32"))),
    Buf_1 = xa_asm(Buf, cmp_rr(9, 11)),
    Buf_2 = xa_asm(Buf_1, jcc("ae", (Pfx ++ "_loop16"))),
    Buf_3 = xa_asm(Buf_2, movupd_xm(0, 7, 0)),
    Buf_4 = xa_asm(Buf_3, movupd_xm(1, 6, 0)),
    Buf_5 = xa_op2(Pdop, 0, 1, Buf_4),
    Buf_6 = xa_asm(Buf_5, movupd_mx(9, 0, 0)),
    Buf_7 = xa_asm(Buf_6, movupd_xm(2, 7, 16)),
    Buf_8 = xa_asm(Buf_7, movupd_xm(3, 6, 16)),
    Buf_9 = xa_op2(Pdop, 2, 3, Buf_8),
    Buf_10 = xa_asm(Buf_9, movupd_mx(9, 16, 2)),
    Buf_11 = xa_asm(Buf_10, add_ri(7, 32)),
    Buf_12 = xa_asm(Buf_11, add_ri(6, 32)),
    Buf_13 = xa_asm(Buf_12, add_ri(9, 32)),
    Buf_14 = xa_asm(Buf_13, jmp((Pfx ++ "_loop32"))),
    Buf_15 = xa_asm(Buf_14, label((Pfx ++ "_loop16"))),
    Buf_16 = xa_asm(Buf_15, lea_rm(10, 9, 16)),
    Buf_17 = xa_asm(Buf_16, cmp_rr(10, 8)),
    Buf_18 = xa_asm(Buf_17, jcc("a", (Pfx ++ "_tail8"))),
    Buf_19 = xa_asm(Buf_18, movupd_xm(0, 7, 0)),
    Buf_20 = xa_asm(Buf_19, movupd_xm(1, 6, 0)),
    Buf_21 = xa_op2(Pdop, 0, 1, Buf_20),
    Buf_22 = xa_asm(Buf_21, movupd_mx(9, 0, 0)),
    Buf_23 = xa_asm(Buf_22, add_ri(7, 16)),
    Buf_24 = xa_asm(Buf_23, add_ri(6, 16)),
    Buf_25 = xa_asm(Buf_24, add_ri(9, 16)),
    Buf_26 = xa_asm(Buf_25, label((Pfx ++ "_tail8"))),
    Buf_27 = xa_asm(Buf_26, cmp_rr(9, 8)),
    Buf_28 = xa_asm(Buf_27, jcc("ae", (Pfx ++ "_done"))),
    Buf_29 = xa_asm(Buf_28, movsd_xm(0, 7, 0)),
    Buf_30 = xa_asm(Buf_29, movsd_xm(1, 6, 0)),
    Buf_31 = xa_op2(Sdop, 0, 1, Buf_30),
    Buf_32 = xa_asm(Buf_31, movsd_mx(9, 0, 0)),
    Buf_33 = xa_asm(Buf_32, label((Pfx ++ "_done"))),
    case al_truthy(IsKern) of
        true -> xa_asm(Buf_33, ret());
        false -> xa_asm(Buf_33, mov_rr(0, 14), add_ri(0, 5), 'xa-rt-epi-onto')
    end.

%% Emits rt_b_f64_vec_scale validating the f64-vec and boxed f64 scalar before charging fuel and scaling.
xa_rt_emit_f64vec_scale_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f64_vec_scale"), xa_rt_emit_pvec_chk5_onto(7, 56, "rt_err_f64v_r7"), mov_rm(8, 7, 3), shl_ri(8, 3), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_f64_r6"), mov_rm(0, 6, -5), and_ri(0, 248), cmp_ri(0, 216), jcc("ne", "rt_err_f64_r6"), xa_rt_emit_simd_fuel_onto(8, 10, "rt_fvsc_sbok"), fun xa_rt_emit_f64vec_scale_body_onto/1).

%% Emits one 4-wide f64 AVX2 scale step multiplying [rdi+off] by broadcast ymm1 into [r9+off].
xa_rt_emit_fvsc_avx_step(Yreg, Off, Acc) ->
    xa_asm(Acc, vmovupd_ym(Yreg, 7, Off), vmulpd_yyy(Yreg, Yreg, 1), vmovupd_my(9, Off, Yreg)).

%% Broadcasts the f64 scalar into ymm1 and runs the 64B/32B AVX2 f64-vec scaling loops.
xa_rt_emit_f64vec_scale_avx_onto(Pfx, Sbase, Sdisp, Acc) ->
    xa_asm(Acc, vbroadcastsd_ym(1, Sbase, Sdisp), mov_rr(11, 10), and_ri(11, -64), add_rr(11, 9), label((Pfx ++ "_avx_loop64")), cmp_rr(9, 11), jcc("ae", (Pfx ++ "_avx_loop32")), xa_rt_emit_fvsc_avx_step(0, 0), xa_rt_emit_fvsc_avx_step(2, 32), add_ri(7, 64), add_ri(9, 64), jmp((Pfx ++ "_avx_loop64")), label((Pfx ++ "_avx_loop32")), lea_rm(10, 9, 32), cmp_rr(10, 8), jcc("a", (Pfx ++ "_avx_done")), xa_rt_emit_fvsc_avx_step(0, 0), add_ri(7, 32), add_ri(9, 32), label((Pfx ++ "_avx_done")), vzeroupper(), jmp((Pfx ++ "_loop16"))).

%% Dispatches f64-vec scaling chunks to AVX2 or SSE2 based on byte count and CPU capability.
xa_rt_emit_f64vec_scale_core_onto(Pfx, Sbase, Sdisp, IsKern, Acc) ->
    xa_asm(Acc, cmp_ri(10, 32), jcc("b", (Pfx ++ "_sse2")), mov_rrip(2, "rt_has_avx2_fma"), cmp_ri(2, 0), jcc("e", (Pfx ++ "_sse2")), xa_rt_emit_f64vec_scale_avx_onto(Pfx, Sbase, Sdisp), label((Pfx ++ "_sse2")), movsd_xm(1, Sbase, Sdisp), unpcklpd_xx(1, 1), and_ri(10, -32), mov_rr(11, 9), add_rr(11, 10), xa_rt_emit_f64vec_scale_loop_onto(Pfx, IsKern)).

%% Allocates the scaled output f64-vec and executes scaling in 4-way parallel (>=128 KiB) or sequentially.
xa_rt_emit_f64vec_scale_body_onto(Acc) ->
    xa_asm(Acc, label("rt_fvsc_go"), xa_rt_pro_with(5, 64), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 8), mov_rr(7, 8), add_ri(7, 16), mov_mr(5, -64, 7), call("rt_alloc"), mov_rr(14, 0), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 56), mov_mr(14, 0, 2), mov_rm(8, 5, -56), mov_rr(1, 8), shr_ri(1, 3), mov_mr(14, 8, 1), lea_rm(9, 14, 16), mov_rm(6, 5, -48), mov_rm(7, 5, -40), lea_rm(7, 7, 11), mov_rr(10, 8), cmp_ri(10, 131072), jcc("b", "rt_fvsc_seq"), mov_mr(5, -112, 7), mov_mr(5, -104, 9), mov_rm(2, 6, 3), mov_mr(5, -96, 2), mov_mr(5, -88, 10), xa_rt_emit_par_call4_onto("rt_fvsc_parkern", "rt_fvsc_done", -112), mov_rm(6, 5, -48), mov_rm(7, 5, -112), mov_rm(9, 5, -104), mov_rm(10, 5, -88), label("rt_fvsc_seq"), mov_rr(8, 9), add_rr(8, 10), xa_rt_emit_f64vec_scale_core_onto("rt_fvsc", 6, 3, nil), fun xa_rt_emit_f64vec_scale_parkern_onto/1).

%% Emits the 4-way parallel chunk worker kernel for rt_b_f64_vec_scale.
xa_rt_emit_f64vec_scale_parkern_onto(Acc) ->
    xa_asm(Acc, label("rt_fvsc_parkern"), xa_rt_emit_par_chunk_bounds_onto("rt_fvsck_last", "rt_fvsck_go", 24), lea_rm(6, 7, 16), mov_rm(9, 7, 8), add_rr(9, 8), mov_rm(7, 7, 0), add_rr(7, 8), mov_rr(8, 9), add_rr(8, 10), xa_rt_emit_f64vec_scale_core_onto("rt_fvsck", 6, 0, true)).

%% Emits the SSE2 32B/16B and scalar 8B tail loop for f64-vec scaling.
xa_rt_emit_f64vec_scale_loop_onto(Pfx, IsKern, Acc) ->
    Buf = xa_asm(Acc, label((Pfx ++ "_loop32"))),
    Buf_1 = xa_asm(Buf, cmp_rr(9, 11)),
    Buf_2 = xa_asm(Buf_1, jcc("ae", (Pfx ++ "_loop16"))),
    Buf_3 = xa_asm(Buf_2, movupd_xm(0, 7, 0)),
    Buf_4 = xa_asm(Buf_3, mulpd_xx(0, 1)),
    Buf_5 = xa_asm(Buf_4, movupd_mx(9, 0, 0)),
    Buf_6 = xa_asm(Buf_5, movupd_xm(2, 7, 16)),
    Buf_7 = xa_asm(Buf_6, mulpd_xx(2, 1)),
    Buf_8 = xa_asm(Buf_7, movupd_mx(9, 16, 2)),
    Buf_9 = xa_asm(Buf_8, add_ri(7, 32)),
    Buf_10 = xa_asm(Buf_9, add_ri(9, 32)),
    Buf_11 = xa_asm(Buf_10, jmp((Pfx ++ "_loop32"))),
    Buf_12 = xa_asm(Buf_11, label((Pfx ++ "_loop16"))),
    Buf_13 = xa_asm(Buf_12, lea_rm(10, 9, 16)),
    Buf_14 = xa_asm(Buf_13, cmp_rr(10, 8)),
    Buf_15 = xa_asm(Buf_14, jcc("a", (Pfx ++ "_tail8"))),
    Buf_16 = xa_asm(Buf_15, movupd_xm(0, 7, 0)),
    Buf_17 = xa_asm(Buf_16, mulpd_xx(0, 1)),
    Buf_18 = xa_asm(Buf_17, movupd_mx(9, 0, 0)),
    Buf_19 = xa_asm(Buf_18, add_ri(7, 16)),
    Buf_20 = xa_asm(Buf_19, add_ri(9, 16)),
    Buf_21 = xa_asm(Buf_20, label((Pfx ++ "_tail8"))),
    Buf_22 = xa_asm(Buf_21, cmp_rr(9, 8)),
    Buf_23 = xa_asm(Buf_22, jcc("ae", (Pfx ++ "_done"))),
    Buf_24 = xa_asm(Buf_23, movsd_xm(0, 7, 0)),
    Buf_25 = xa_asm(Buf_24, mulsd_xx(0, 1)),
    Buf_26 = xa_asm(Buf_25, movsd_mx(9, 0, 0)),
    Buf_27 = xa_asm(Buf_26, label((Pfx ++ "_done"))),
    case al_truthy(IsKern) of
        true -> xa_asm(Buf_27, ret());
        false -> xa_asm(Buf_27, mov_rr(0, 14), add_ri(0, 5), 'xa-rt-epi-onto')
    end.

%% Emits one 4-wide f64 AVX2 load-and-accumulate step into the given YMM accumulator.
xa_rt_emit_fvsum_avx_step(Accreg, Off, Acc) ->
    Buf = xa_asm(Acc, vmovupd_ym(4, 7, Off)),
    xa_asm(Buf, vaddpd_yyy(Accreg, Accreg, 4)).

%% Emits the 128B-unrolled 4-accumulator AVX2 f64-vec sum loop with 32B cleanup and fold to SSE2.
xa_rt_emit_f64vec_sum_avx_onto(Pfx, Acc) ->
    xa_asm(Acc, fun xa_rt_emit_ymm_zero4_onto/1, mov_rr(10, 8), and_ri(10, -128), mov_rr(11, 7), add_rr(11, 10), label((Pfx ++ "_avx_loop128")), cmp_rr(7, 11), jcc("ae", (Pfx ++ "_avx_red4")), xa_rt_emit_fvsum_avx_step(0, 0), xa_rt_emit_fvsum_avx_step(1, 32), xa_rt_emit_fvsum_avx_step(2, 64), xa_rt_emit_fvsum_avx_step(3, 96), add_ri(7, 128), jmp((Pfx ++ "_avx_loop128")), xa_rt_emit_ymm_red4_onto((Pfx ++ "_avx_red4")), label((Pfx ++ "_avx_loop32")), lea_rm(10, 7, 32), cmp_rr(10, 9), jcc("a", (Pfx ++ "_avx_done")), xa_rt_emit_fvsum_avx_step(0, 0), add_ri(7, 32), jmp((Pfx ++ "_avx_loop32")), xa_rt_emit_ymm_fold16_onto((Pfx ++ "_avx_done"), (Pfx ++ "_loop16"))).

%% Dispatches f64-vec sum chunks to AVX2 or SSE2 based on size and rt_has_avx2_fma.
xa_rt_emit_f64vec_sum_core_onto(Pfx, IsKern, Acc) ->
    xa_asm(Acc, cmp_ri(8, 32), jcc("b", (Pfx ++ "_sse2")), mov_rrip(0, "rt_has_avx2_fma"), cmp_ri(0, 0), jcc("e", (Pfx ++ "_sse2")), xa_rt_emit_f64vec_sum_avx_onto(Pfx), xa_rt_emit_f64vec_sum_sse_onto(Pfx, IsKern)).

%% Emits rt_b_f64_vec_sum with validation, fuel charging, 128 KiB 4-way parallel reduction, and worker kernel.
xa_rt_emit_f64vec_sum_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f64_vec_sum"), xa_rt_emit_pvec_chk5_onto(7, 56, "rt_err_f64v_r7"), mov_rm(8, 7, 3), shl_ri(8, 3), xa_rt_emit_simd_fuel_onto(8, 10, "rt_fvsum_sbok"), lea_rm(7, 7, 11), cmp_ri(8, 131072), jcc("ae", "rt_fvsum_par"), mov_rr(9, 7), add_rr(9, 8), xa_rt_emit_f64vec_sum_core_onto("rt_fvsum", nil), label("rt_fvsum_par"), xa_rt_emit_par_run4_det_onto("rt_fvsum_parkern", "rt_fvsum_pfb", "rt_fvsum_pdone"), xa_rt_emit_par_fp_combine4_onto(nil), label("rt_fvsum_parkern"), xa_rt_emit_par_red_setup_onto(nil, nil, "rt_fvsumk_last", "rt_fvsumk_go"), xa_rt_emit_f64vec_sum_core_onto("rt_fvsumk", true)).

%% Emits the 64B-unrolled 4-accumulator SSE2 f64-vec sum loop.
xa_rt_emit_f64vec_sum_sse_onto(Pfx, IsKern, Acc) ->
    xa_asm(Acc, label((Pfx ++ "_sse2")), mov_ri(0, 0), movq_xr(0, 0), movq_xr(1, 0), movq_xr(2, 0), movq_xr(3, 0), mov_rr(10, 8), and_ri(10, -64), mov_rr(11, 7), add_rr(11, 10), label((Pfx ++ "_loop64")), cmp_rr(7, 11), jcc("ae", (Pfx ++ "_red4")), movupd_xm(4, 7, 0), addpd_xx(0, 4), movupd_xm(4, 7, 16), addpd_xx(1, 4), movupd_xm(4, 7, 32), addpd_xx(2, 4), movupd_xm(4, 7, 48), addpd_xx(3, 4), add_ri(7, 64), jmp((Pfx ++ "_loop64")), xa_rt_emit_f64vec_sum_tail_onto(Pfx, IsKern)).

%% Reduces the 4 SSE2 sum accumulators, finishes 16B/8B tails, and writes partial sum or boxes the final f64.
xa_rt_emit_f64vec_sum_tail_onto(Pfx, IsKern, Acc) ->
    Buf = xa_asm(Acc, label((Pfx ++ "_red4"))),
    Buf_1 = xa_asm(Buf, addpd_xx(0, 1)),
    Buf_2 = xa_asm(Buf_1, addpd_xx(2, 3)),
    Buf_3 = xa_asm(Buf_2, addpd_xx(0, 2)),
    Buf_4 = xa_asm(Buf_3, label((Pfx ++ "_loop16"))),
    Buf_5 = xa_asm(Buf_4, lea_rm(10, 7, 16)),
    Buf_6 = xa_asm(Buf_5, cmp_rr(10, 9)),
    Buf_7 = xa_asm(Buf_6, jcc("a", (Pfx ++ "_hsum"))),
    Buf_8 = xa_asm(Buf_7, movupd_xm(4, 7, 0)),
    Buf_9 = xa_asm(Buf_8, addpd_xx(0, 4)),
    Buf_10 = xa_asm(Buf_9, add_ri(7, 16)),
    Buf_11 = xa_asm(Buf_10, jmp((Pfx ++ "_loop16"))),
    Buf_12 = xa_asm(Buf_11, label((Pfx ++ "_hsum"))),
    Buf_13 = xa_asm(Buf_12, unpckhpd_xx(1, 0)),
    Buf_14 = xa_asm(Buf_13, unpckhpd_xx(1, 1)),
    Buf_15 = xa_asm(Buf_14, addsd_xx(0, 1)),
    Buf_16 = xa_asm(Buf_15, cmp_rr(7, 9)),
    Buf_17 = xa_asm(Buf_16, jcc("ae", (Pfx ++ "_box"))),
    Buf_18 = xa_asm(Buf_17, movsd_xm(4, 7, 0)),
    Buf_19 = xa_asm(Buf_18, addsd_xx(0, 4)),
    Buf_20 = xa_asm(Buf_19, label((Pfx ++ "_box"))),
    case al_truthy(IsKern) of
        true ->
            Buf2 = xa_asm(Buf_20, movsd_mx(1, 0, 0)),
            xa_asm(Buf2, ret());
        false ->
            Buf2_1 = xa_asm(Buf_20, movq_rx(2, 0)),
            xa_asm(Buf2_1, jmp("rt_f64vec_box_r2"))
    end.

%% Validates (a, x, y) types and equal vector lengths for f64-vec-axpy and computes payload byte count in r8.
xa_rt_emit_f64vec_axpy_chk_onto(GoLbl, Acc) ->
    Buf = xa_asm(Acc, mov_rr(0, 7)),
    Buf_1 = xa_asm(Buf, and_ri(0, 7)),
    Buf_2 = xa_asm(Buf_1, cmp_ri(0, 5)),
    Buf_3 = xa_asm(Buf_2, jcc("ne", "rt_err_f64_r7")),
    Buf_4 = xa_asm(Buf_3, mov_rm(0, 7, -5)),
    Buf_5 = xa_asm(Buf_4, and_ri(0, 248)),
    Buf_6 = xa_asm(Buf_5, cmp_ri(0, 216)),
    Buf_7 = xa_asm(Buf_6, jcc("ne", "rt_err_f64_r7")),
    Buf_8 = xa_rt_emit_pvec_chk5_onto(6, 56, "rt_err_f64v_r6", Buf_7),
    Buf_9 = xa_rt_emit_pvec_chk5_onto(2, 56, "rt_err_f64v_r2", Buf_8),
    Buf_10 = xa_asm(Buf_9, mov_rm(8, 6, 3)),
    Buf_11 = xa_asm(Buf_10, mov_rm(9, 2, 3)),
    Buf_12 = xa_asm(Buf_11, cmp_rr(8, 9)),
    Buf_13 = xa_asm(Buf_12, jcc("ne", "rt_prim_oob")),
    Buf_14 = xa_asm(Buf_13, shl_ri(8, 3)),
    Buf_14.

%% Emits persistent rt_b_f64_vec_axpy computing a*x + y into a freshly allocated f64-vec.
xa_rt_emit_f64vec_axpy_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f64_vec_axpy"), xa_rt_emit_f64vec_axpy_chk_onto("rt_fvaxpy_go"), fun xa_rt_emit_f64vec_axpy_body_onto/1).

%% Charges fuel, allocates the result f64-vec, and executes a*x + y in 4-way parallel (>=128 KiB) or sequentially.
xa_rt_emit_f64vec_axpy_body_onto(Acc) ->
    xa_asm(Acc, label("rt_fvaxpy_go"), xa_rt_emit_simd_fuel_onto(8, 10, "rt_fvaxpy_sbok"), xa_rt_pro_with(6, 56), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 2), mov_mr(5, -64, 8), mov_rr(7, 8), add_ri(7, 16), mov_mr(5, -72, 7), call("rt_alloc"), mov_rr(14, 0), mov_rm(2, 5, -72), shl_ri(2, 8), or_ri(2, 56), mov_mr(14, 0, 2), mov_rm(8, 5, -64), mov_rr(1, 8), shr_ri(1, 3), mov_mr(14, 8, 1), lea_rm(9, 14, 16), mov_rm(1, 5, -40), mov_rm(7, 5, -48), lea_rm(7, 7, 11), mov_rm(6, 5, -56), lea_rm(6, 6, 11), mov_rr(10, 8), cmp_ri(10, 131072), jcc("b", "rt_fvaxpy_seq"), mov_mr(5, -112, 7), mov_mr(5, -104, 6), mov_mr(5, -96, 9), mov_rm(2, 1, 3), mov_mr(5, -88, 2), mov_mr(5, -80, 10), xa_rt_emit_par_call4_onto("rt_fvaxpy_parkern", "rt_fvaxpy_done", -112), mov_rm(1, 5, -40), mov_rm(7, 5, -112), mov_rm(6, 5, -104), mov_rm(9, 5, -96), mov_rm(10, 5, -80), label("rt_fvaxpy_seq"), mov_rr(8, 9), add_rr(8, 10), xa_rt_emit_f64vec_axpy_core_onto("rt_fvaxpy", 1, 3, true), fun xa_rt_emit_f64vec_axpy_parkern_onto/1).

%% Emits the 4-way parallel chunk worker kernel shared by persistent and FBIP f64-vec-axpy.
xa_rt_emit_f64vec_axpy_parkern_onto(Acc) ->
    xa_asm(Acc, label("rt_fvaxpy_parkern"), xa_rt_emit_par_chunk_bounds_onto("rt_fvaxpyk_last", "rt_fvaxpyk_go", 32), lea_rm(1, 7, 24), mov_rm(6, 7, 8), add_rr(6, 8), mov_rm(9, 7, 16), add_rr(9, 8), mov_rm(7, 7, 0), add_rr(7, 8), mov_rr(8, 9), add_rr(8, 10), xa_rt_emit_f64vec_axpy_core_onto("rt_fvaxpyk", 1, 0, nil)).

%% Emits one 4-wide AVX2/FMA a*x + y step (vfmadd231pd) at byte offset off.
xa_rt_emit_fvaxpy_avx_step(Y0, Y1, Off, Acc) ->
    xa_asm(Acc, vmovupd_ym(Y0, 6, Off), vmovupd_ym(Y1, 7, Off), vfmadd231pd_yyy(Y0, 2, Y1), vmovupd_my(9, Off, Y0)).

%% Loads four consecutive 32-byte YMM vectors (128 bytes) from base for 4x-unrolled AVX2 axpy.
xa_rt_emit_fvaxpy_ld4_onto(Base, R0, R1, R2, R3, Acc) ->
    xa_asm(Acc, vmovupd_ym(R0, Base, 0), vmovupd_ym(R1, Base, 32), vmovupd_ym(R2, Base, 64), vmovupd_ym(R3, Base, 96)).

%% Advances the x (rdi), y (rsi), and output (r9) pointers together by step bytes.
xa_rt_emit_fvaxpy_adv_onto(Step, Acc) ->
    xa_asm(Acc, add_ri(7, Step), add_ri(6, Step), add_ri(9, Step)).

%% Broadcasts scalar a into ymm2 and runs 128B/32B AVX2+FMA axpy loops before vzeroupper.
xa_rt_emit_f64vec_axpy_avx_onto(Pfx, Abase, Adisp, Acc) ->
    xa_asm(Acc, vbroadcastsd_ym(2, Abase, Adisp), mov_rr(11, 10), and_ri(11, -128), add_rr(11, 9), label((Pfx ++ "_avx_loop128")), cmp_rr(9, 11), jcc("ae", (Pfx ++ "_avx_loop32")), xa_rt_emit_fvaxpy_ld4_onto(6, 0, 3, 5, 7), xa_rt_emit_fvaxpy_ld4_onto(7, 1, 4, 6, 8), vfmadd231pd_yyy(0, 2, 1), vfmadd231pd_yyy(3, 2, 4), vfmadd231pd_yyy(5, 2, 6), vfmadd231pd_yyy(7, 2, 8), vmovupd_my(9, 0, 0), vmovupd_my(9, 32, 3), vmovupd_my(9, 64, 5), vmovupd_my(9, 96, 7), xa_rt_emit_fvaxpy_adv_onto(128), jmp((Pfx ++ "_avx_loop128")), label((Pfx ++ "_avx_loop32")), lea_rm(10, 9, 32), cmp_rr(10, 8), jcc("a", (Pfx ++ "_avx_done")), xa_rt_emit_fvaxpy_avx_step(0, 1, 0), xa_rt_emit_fvaxpy_adv_onto(32), jmp((Pfx ++ "_avx_loop32")), label((Pfx ++ "_avx_done")), vzeroupper(), jmp((Pfx ++ "_loop16"))).

%% Dispatches f64-vec axpy chunks to AVX2+FMA or SSE2 based on byte count and CPU support.
xa_rt_emit_f64vec_axpy_core_onto(Pfx, Abase, Adisp, IsEpi, Acc) ->
    xa_asm(Acc, cmp_ri(10, 32), jcc("b", (Pfx ++ "_sse2")), mov_rrip(2, "rt_has_avx2_fma"), cmp_ri(2, 0), jcc("e", (Pfx ++ "_sse2")), xa_rt_emit_f64vec_axpy_avx_onto(Pfx, Abase, Adisp), label((Pfx ++ "_sse2")), movsd_xm(2, Abase, Adisp), unpcklpd_xx(2, 2), and_ri(10, -32), mov_rr(11, 9), add_rr(11, 10), xa_rt_emit_f64vec_axpy_loop_onto(Pfx, IsEpi)).

%% Emits the axpy exit path returning either the newly allocated tagged vector (with epilogue) or plain ret.
xa_rt_emit_f64vec_axpy_done_onto(Pfx, IsEpi, Acc) ->
    Buf = xa_asm(Acc, label((Pfx ++ "_done"))),
    case al_truthy(IsEpi) of
        true -> xa_asm(Buf, mov_rr(0, 14), add_ri(0, 5), 'xa-rt-epi-onto');
        false -> xa_asm(Buf, ret())
    end.

%% Emits the SSE2 32B/16B and scalar 8B tail loop for f64-vec axpy.
xa_rt_emit_f64vec_axpy_loop_onto(Pfx, IsEpi, Acc) ->
    xa_asm(Acc, label((Pfx ++ "_loop32")), cmp_rr(9, 11), jcc("ae", (Pfx ++ "_loop16")), movupd_xm(0, 7, 0), mulpd_xx(0, 2), movupd_xm(1, 6, 0), addpd_xx(0, 1), movupd_mx(9, 0, 0), movupd_xm(3, 7, 16), mulpd_xx(3, 2), movupd_xm(4, 6, 16), addpd_xx(3, 4), movupd_mx(9, 16, 3), add_ri(7, 32), add_ri(6, 32), add_ri(9, 32), jmp((Pfx ++ "_loop32")), label((Pfx ++ "_loop16")), lea_rm(10, 9, 16), cmp_rr(10, 8), jcc("a", (Pfx ++ "_tail8")), movupd_xm(0, 7, 0), mulpd_xx(0, 2), movupd_xm(1, 6, 0), addpd_xx(0, 1), movupd_mx(9, 0, 0), add_ri(7, 16), add_ri(6, 16), add_ri(9, 16), label((Pfx ++ "_tail8")), cmp_rr(9, 8), jcc("ae", (Pfx ++ "_done")), movsd_xm(0, 7, 0), mulsd_xx(0, 2), movsd_xm(1, 6, 0), addsd_xx(0, 1), movsd_mx(9, 0, 0), xa_rt_emit_f64vec_axpy_done_onto(Pfx, IsEpi)).

%% Resolves negative Python-style indexing (idx += len) and traps to rt_prim_oob if outside [0, len).
xa_rt_emit_idx_bounds_r6_r1_onto(PosLbl, Acc) ->
    xa_asm(Acc, cmp_ri(6, 0), jcc("ge", PosLbl), add_rr(6, 1), label(PosLbl), cmp_ri(6, 0), jcc("l", "rt_prim_oob"), cmp_rr(6, 1), jcc("ge", "rt_prim_oob")).

%% Unboxes a fixnum, boxed f64, or BigInt element value in rdx into raw IEEE-754 bits in dstreg.
xa_rt_emit_fvset_unbox_onto(Dstreg, Pfx, Acc) ->
    Altreg = case (Dstreg =:= 8) of
        true -> 9;
        false -> 8
    end,
    xa_asm(Acc, test_ri(2, 7), jcc("e", (Pfx ++ "_fix")), mov_rr(0, 2), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", (Pfx ++ "_big")), mov_rm(0, 2, -5), and_ri(0, 248), cmp_ri(0, 216), jcc("ne", "rt_err_f64_r2"), mov_rm(Dstreg, 2, 3), jmp((Pfx ++ "_ok")), label((Pfx ++ "_big")), cmp_ri(0, 6), jcc("ne", "rt_err_f64_r2"), push(7), push(6), push(Altreg), mov_rr(7, 2), call("rt_f64_unbox"), pop(Altreg), pop(6), pop(7), movq_rx(Dstreg, 0), jmp((Pfx ++ "_ok")), label((Pfx ++ "_fix")), sar_ri(2, 3), cvtsi2sd_xr(0, 2), movq_rx(Dstreg, 0), label((Pfx ++ "_ok"))).

%% Emits persistent copy-on-write rt_b_f64_vec_set validating vector, index bounds, and numeric value.
xa_rt_emit_f64vec_set_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f64_vec_set"), xa_rt_emit_pvec_chk5_onto(7, 56, "rt_err_f64v_r7"), mov_rm(8, 7, 3), shl_ri(8, 3), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rr(1, 8), shr_ri(1, 3), xa_rt_emit_idx_bounds_r6_r1_onto("rt_fvset_pos"), xa_rt_emit_fvset_unbox_onto(2, "rt_fvset_u"), fun xa_rt_emit_f64vec_set_alloc_onto/1).

%% Allocates and copies an f64-vec with rep movsq, patching one element at the validated index.
%% Charges proportional sandbox fuel (elements/64 + 1) before allocating, like the packed-vector setters.
xa_rt_emit_f64vec_set_alloc_onto(Acc) ->
    xa_asm(Acc, xa_rt_pro_with(4, 40), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 2), mov_mr(5, -64, 8), mov_rr(1, 8), shr_ri(1, 3), xa_rt_emit_simd_fuel_onto(1, 9, "rt_fvset_fok"), mov_rr(7, 8), add_ri(7, 16), mov_mr(5, -72, 7), call("rt_alloc"), mov_rm(2, 5, -72), shl_ri(2, 8), or_ri(2, 56), mov_mr(0, 0, 2), mov_rm(8, 5, -64), mov_rr(1, 8), shr_ri(1, 3), mov_mr(0, 8, 1), lea_rm(7, 0, 16), mov_rm(6, 5, -40), lea_rm(6, 6, 11), rep_movsq(), mov_rm(6, 5, -48), mov_rm(2, 5, -56), lea_rm(8, 0, 16), mov_xr64(8, 6, 2), add_ri(0, 5), 'xa-rt-epi-onto').

%% Verifies a tagged heap object lies in the active nursery (above the arena watermark gs:[65488]) so FBIP in-place mutation is GC-safe.
%% Every legacy FBIP in-place path goes through this check, so it also refuses while sandboxed (gs:[320] == 2): xa-jit-sandbox
%% shares the host nursery and must never mutate a host-owned collection in place (R2-10).
xa_rt_emit_nursery_chk_onto(Vreg, NegTag, Fallback, Acc) ->
    xa_asm(Acc, mov_rgs(10, 320), cmp_ri(10, 2), jcc("e", Fallback), mov_rgs(10, 16), mov_rgs(11, 65488), cmp_rr(10, 11), cmovcc("b", 10, 11), lea_rm(11, Vreg, NegTag), cmp_rr(11, 10), jcc("b", Fallback), mov_rgs(10, 24), cmp_rr(11, 10), jcc("ae", Fallback)).

%% Emits nursery-in-place rt_fbip_i64_vec_set (falling back to copy-on-write if tenured) and chains other FBIP vector ops.
xa_rt_emit_fbip_vecs_onto(Acc) ->
    xa_asm(Acc, label("rt_fbip_i64_vec_set"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_i64v_r7"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 136), jcc("ne", "rt_err_i64v_r7"), xa_rt_emit_nursery_chk_onto(7, -5, "rt_b_i64_vec_set"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rm(1, 7, 3), xa_rt_emit_idx_bounds_r6_r1_onto("rt_fbip_i64s_pos"), push(7), mov_rr(7, 2), call("rt_i64vec_to_raw"), pop(7), lea_rm(8, 7, 11), mov_xr64(8, 6, 0), mov_rr(0, 7), ret(), fun xa_rt_emit_fbip_vec_set_onto/1).

%% Emits nursery-in-place rt_fbip_vec_set for boxed flat vectors (subtag 104), avoiding write-barrier hazards on tenured objects.
xa_rt_emit_fbip_vec_set_onto(Acc) ->
    xa_asm(Acc, label("rt_fbip_vec_set"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_prim_oob"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("ne", "rt_b_vec_set"), xa_rt_emit_nursery_chk_onto(7, -5, "rt_b_vec_set"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rm(1, 7, 3), xa_rt_emit_idx_bounds_r6_r1_onto("rt_fbip_vs_pos"), lea_rm(8, 7, 11), mov_xr64(8, 6, 2), mov_rr(0, 7), ret(), fun xa_rt_emit_fbip_f64s_onto/1).

%% Emits nursery-in-place rt_fbip_f64_vec_set with fallback to rt_b_f64_vec_set for tenured vectors.
xa_rt_emit_fbip_f64s_onto(Acc) ->
    xa_asm(Acc, label("rt_fbip_f64_vec_set"), xa_rt_emit_pvec_chk5_onto(7, 56, "rt_err_f64v_r7"), mov_rm(8, 7, 3), shl_ri(8, 3), xa_rt_emit_nursery_chk_onto(7, -5, "rt_b_f64_vec_set"), test_ri(6, 7), jcc("ne", "rt_prim_oob"), sar_ri(6, 3), mov_rr(1, 8), shr_ri(1, 3), xa_rt_emit_idx_bounds_r6_r1_onto("rt_fbip_fvs_pos"), xa_rt_emit_fvset_unbox_onto(8, "rt_fbip_fvs_u"), lea_rm(9, 7, 11), mov_xr64(9, 6, 8), mov_rr(0, 7), ret(), fun xa_rt_emit_fbip_axpy_onto/1).

%% Emits nursery-in-place rt_fbip_f64_vec_axpy overwriting y in place (sequential or 4-way parallel) when y is in the nursery.
xa_rt_emit_fbip_axpy_onto(Acc) ->
    xa_asm(Acc, label("rt_fbip_f64_vec_axpy"), xa_rt_emit_f64vec_axpy_chk_onto("rt_fbip_fvaxpy_chk"), label("rt_fbip_fvaxpy_chk"), xa_rt_emit_nursery_chk_onto(2, -5, "rt_b_f64_vec_axpy"), xa_rt_emit_simd_fuel_onto(8, 10, "rt_fbip_fvaxpy_sbok"), cmp_ri(8, 131072), jcc("ae", "rt_fbip_fvaxpy_par"), label("rt_fbip_fvaxpy_seq"), mov_rr(0, 2), mov_rr(1, 7), lea_rm(7, 6, 11), lea_rm(6, 2, 11), mov_rr(9, 6), mov_rr(10, 8), add_rr(8, 9), xa_rt_emit_f64vec_axpy_core_onto("rt_fbip_fvaxpy", 1, 3, nil), label("rt_fbip_fvaxpy_par"), xa_rt_pro_with(3, 48), mov_rr(14, 2), mov_rr(15, 7), mov_mr(5, -40, 6), lea_rm(10, 6, 11), mov_mr(5, -80, 10), lea_rm(11, 2, 11), mov_mr(5, -72, 11), mov_mr(5, -64, 11), mov_rm(10, 7, 3), mov_mr(5, -56, 10), mov_mr(5, -48, 8), xa_rt_emit_par_call4_onto("rt_fvaxpy_parkern", "rt_fbip_fvaxpy_pdone", -80), mov_rr(2, 14), mov_rr(7, 15), mov_rm(6, 5, -40), mov_rm(8, 5, -48), fun xa_rt_emit_frame_teardown_onto/1, jmp("rt_fbip_fvaxpy_seq"), label("rt_fbip_fvaxpy_pdone"), mov_rr(0, 14), 'xa-rt-epi-onto').

%% Macro helper expanding one (suffix arity [target-label]) spec into a threaded xa-rt-data-bclo emitter call.
% local
xa_rt_bclo_step(Spec) ->
    case is_atom(Spec) of
        true -> Spec;
        false -> case ((is_list(Spec) andalso Spec =/= []) andalso is_list(al_car(Spec)) andalso al_pairp(al_cdr(Spec)) andalso is_number(al_car(al_cdr(Spec)))) of
            true -> Sfx = al_car(Spec),
            Arity = al_car(al_cdr(Spec)),
            Tl = al_cdr(al_cdr(Spec)),
            Flbl = case ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl)) andalso is_list(al_car(Tl))) of
                true -> al_car(Tl);
                false -> case (Tl =:= nil orelse Tl =:= []) of
                    true -> ("rt_b_" ++ Sfx);
                    false -> error(("xa-rt-bclo-chain: bad spec for " ++ Sfx))
                end
            end,
            ['xa-rt-data-bclo', ("rt_clo_" ++ Sfx), Flbl, Arity];
            false -> error("xa-rt-bclo-chain: invalid entry")
        end
    end.

%% Macro helper mapping a list of builtin closure specs into ordered threading steps.
% local
xa_rt_bclo_steps(Specs, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_rt_bclo_steps(al_cdr(Specs), [xa_rt_bclo_step(al_car(Specs)) | Acc])
    end.

%% Macro generating a ->> chain of xa-rt-data-bclo emissions from compact builtin closure specifications.
% @macro
xa_rt_bclo_chain(Acc, Specs) ->
    ['->>' | [Acc | xa_rt_bclo_steps(Specs, nil)]].

%% Emits static builtin closure descriptors for packed f32/i32/u8 vectors and parallel/future combinators.
xa_rt_emit_builtin_clos_part4_onto(Acc) ->
    xa_rt_bclo_chain(Acc, ("f32_vec_make")(2), ("f32_vec_from_list")(1), ("f32_vecp")(1), ("f64_vecp")(1), ("f32_vec_len")(1), ("f32_vec_ref")(2), ("f32_vec_set")(3), ("f32_vec_dot")(2), ("f32_vec_add")(2), ("f32_vec_scale")(2), ("f32_vec_sum")(1), ("i32_vec_make")(2), ("i32_vec_from_list")(1), ("i32_vecp")(1), ("i32_vec_len")(1), ("i32_vec_ref")(2), ("i32_vec_set")(3), ("i32_vec_add")(2), ("i32_vec_dot")(2), ("i32_vec_sum")(1), ("u8_vec_make")(2), ("u8_vec_from_list")(1), ("u8_vecp")(1), ("u8_vec_len")(1), ("u8_vec_ref")(2), ("u8_vec_set")(3), ("u8_vec_find")(3), ("u8_vec_sum")(1), ("pmap_vec")(2), ("pfold")(4), ("par_run")(1), ("future")(1), ("force")(1), ("futurep")(1)).

%% Entry emitter for all static first-class builtin closure objects (core list, numeric, string, HOF, I/O, and chained parts 2..4).
xa_rt_emit_builtin_clos_onto(Acc) ->
    xa_rt_bclo_chain(Acc, ("cons")(2), ("car")(1), ("cdr")(1), ("cadr")(1), ("cddr")(1), ("caar")(1), ("cdar")(1), ("list")(-1), ("null")(1), ("not")(1), ("pairp")(1), ("symbolp")(1), ("stringp")(1), ("numberp")(1), ("functionp")(1), ("eq")(2), ("equal")(2), ("append")(-1), ("reverse")(1), ("length")(1), ("nth")(2), ("elt")(2), ("assoc")(2), ("member")(2), ("add")(-1), ("sub")(-1), ("mul")(-1), ("div")(2, "rt_div2"), ("mod")(2, "rt_mod2"), ("lt")(2), ("gt")(2), ("le")(2), ("ge")(2), ("num_eq")(2), ("string_length")(1), ("string_ref")(2), ("substring")(3), ("string_append")(-1), ("string_downcase")(1), ("char_code")(1), ("string_to_symbol")(1), ("symbol_to_string")(1), ("string_to_number")(1), ("number_to_string")(1), ("funcall")(-1), ("apply")(-1), ("read_file")(1), ("write_file")(2), ("write_stdout")(1), ("read_line")(0), ("cli_args")(0), ("format_sexp")(1), ("format_program")(1), ("parse_lisp")(1), ("print")(-1), ("print_err")(-1), ("xa_try")(1), ("error")(-1), fun xa_rt_emit_builtin_clos_part2_onto/1).

%% Emits static builtin closure descriptors for vectors, maps, bytes, actors, fx* ops, OS syscalls, JIT, and Unix sockets.
xa_rt_emit_builtin_clos_part2_onto(Acc) ->
    xa_rt_bclo_chain(Acc, ("vec")(-1), ("vec_ref")(2), ("vec_set")(3), ("vec_len")(1), ("vecp")(1), ("make_map")(0), ("map_get")(2), ("map_put")(3), ("map_has")(2), ("map_del")(2), ("map_len")(1), ("map_keys")(1), ("mapp")(1), ("bytes_byte")(1), ("bytes_u32")(1), ("bytes_u64")(1), ("bytes_concat")(1), ("bytes_patch_u32")(3), ("bytes_write_file")(3), ("spawn")(2), ("self")(0), ("pidp")(1), ("send")(2), ("recv")(0), ("recv_timeout")(1), ("recv_mbox_raw")(1), ("recv_deadline")(1), ("recv_stash_put")(1), ("recv_stash_take")(0), ("monitor")(1), ("node_listen")(2), ("node_connect")(3), ("make_pid")(2), ("char_code_at")(2), ("string_eq_at")(3), ("string_find")(3), ("string_join")(2), ("xa_jit_call")(3), ("xa_jit_sandbox")(-1), ("fx_add")(2), ("fx_sub")(-1, "rt_b_fx_sub_v"), ("fx_mul")(2), ("fx_div")(2), ("fx_mod")(2), ("fx_lt")(2), ("fx_gt")(2), ("fx_le")(2), ("fx_ge")(2), ("fx_eq")(2), ("fxand")(2), ("fxor")(2), ("fxxor")(2), ("fxshl")(2), ("fxshr")(2), ("sys_argv")(0), ("sys_stat")(1), ("sys_lstat")(1), ("sys_readlink")(1), ("sys_getcwd")(0), ("append_file")(2), ("sys_mkdir")(1), ("sys_rename")(2), ("sys_unlink")(1), ("sys_time_ns")(0), ("sys_readdir")(1), ("sys_exec")(2), ("proc_spawn")(1), ("proc_write")(2), ("proc_read_line")(1), ("proc_wait")(1), ("bytes_u32_at")(2), ("bytes_u64_at")(2), ("mmap_file")(1), ("f64_vec_axpy")(3), ("xa_jit_sandbox_stats")(-1), ("unix_listen")(1), ("unix_accept")(1), ("unix_connect")(1), ("unix_read_line_bounded")(3), ("unix_read_line")(1), ("unix_write_bounded")(3), ("unix_write")(2), ("unix_close")(1), ("write_elf_raw")(2), fun xa_rt_emit_builtin_clos_part3_onto/1).

%% Emits static builtin closure descriptors for byte scanners, slices, f64/i64 vecs, pmap, and polymorphic len/at/put/str/sym/int.
xa_rt_emit_builtin_clos_part3_onto(Acc) ->
    xa_rt_bclo_chain(Acc, ("bytes_skip_ws")(2), ("bytes_scan_atom")(2), ("bytes_find_byte")(3), ("bytes_i64_at")(2), ("slice")(3), ("slicep")(1), ("slice_len")(1), ("slice_ref")(2), ("slice_to_string")(1), ("slice_to_symbol")(1), ("slice_eq")(2), ("map_from_pairs")(1), ("map_merge")(2), ("f64_vec_from_list")(1), ("f64_vec_len")(1), ("f64_vec_ref")(2), ("f64_vec_dot")(2), ("f64")(1), ("f64_to_int")(1), ("f64_to_str")(1), ("f64p")(1), ("f64_add")(2), ("f64_sub")(2), ("f64_mul")(2), ("f64_div")(2), ("f64_sqrt")(1), ("f64_lt")(2), ("f64_gt")(2), ("f64_eq")(2), ("pmap")(2), ("len")(1), ("at")(2), ("put")(3), ("str")(1), ("sym")(1), ("int")(1), ("i64_vecp")(1), ("i64_vec_len")(1), ("i64_vec_make")(2), ("i64_vec_from_list")(1), ("i64_vec_ref")(2), ("i64_vec_set")(3), ("i64_vec_sum")(1), ("f64_vec_add")(2), ("f64_vec_mul")(2), ("f64_vec_scale")(2), ("f64_vec_sum")(1), ("f64_vec_set")(3), fun xa_rt_emit_builtin_clos_part4_onto/1).

%% Macro helper expanding (:range pfx lo hi) into sequential numbered runtime symbol names.
% local
xa_rt_jit_range(Pfx, Lo, Hi, Acc) ->
    case (Lo > Hi) of
        true -> Acc;
        false -> xa_rt_jit_range(Pfx, al_wrap((Lo + 1)), Hi, [(Pfx ++ al_str(Lo)) | Acc])
    end.

%% Macro helper converting mixed literal strings and (:range ...) specs into a quoted (list ...) form.
% local
xa_rt_jit_exp_list(Specs, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> [list | lists:reverse(Acc)];
        false ->
            S = al_car(Specs),
            case is_list(S) of
                true -> xa_rt_jit_exp_list(al_cdr(Specs), [S | Acc]);
                false -> case ((is_list(S) andalso S =/= []) andalso is_atom(al_car(S)) andalso (string:lowercase(al_str(al_car(S))) =:= ":range") andalso al_pairp(al_cdr(S)) andalso is_list(al_nth(1, S)) andalso al_pairp(al_cdr(al_cdr(S))) andalso is_number(al_nth(2, S)) andalso al_pairp(al_cdr(al_cdr(al_cdr(S)))) andalso is_number(al_nth(3, S)) andalso al_null(al_cdr(al_cdr(al_cdr(al_cdr(S)))))) of
                    true -> xa_rt_jit_exp_list(al_cdr(Specs), xa_rt_jit_range(al_nth(1, S), al_nth(2, S), al_nth(3, S), Acc));
                    false -> error("xa-rt-jit-sym-list: invalid entry")
                end
            end
    end.

%% Macro expanding a compact symbol-name and :range specification into a runtime list expression.
% @macro
xa_rt_jit_sym_list(Specs) ->
    xa_rt_jit_exp_list(Specs, nil).

%% Macro helper splitting builtin suffix specs into parallel rt_b_* function and rt_clo_* closure symbol lists.
% local
xa_rt_jit_bc_split(Specs, Bacc, Cacc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> [[list | lists:reverse(Bacc)] | [list | lists:reverse(Cacc)]];
        false ->
            S = al_car(Specs),
            case is_list(S) of
                true -> xa_rt_jit_bc_split(al_cdr(Specs), [("rt_b_" ++ S) | Bacc], [("rt_clo_" ++ S) | Cacc]);
                false -> case ((is_list(S) andalso S =/= []) andalso is_atom(al_car(S)) andalso al_pairp(al_cdr(S)) andalso is_list(al_car(al_cdr(S))) andalso al_null(al_cdr(al_cdr(S)))) of
                    true -> Tag = string:lowercase(al_str(al_car(S))),
                    Nm = al_car(al_cdr(S)),
                    case (Tag =:= ":b") of
                        true -> xa_rt_jit_bc_split(al_cdr(Specs), [("rt_b_" ++ Nm) | Bacc], Cacc);
                        false -> case (Tag =:= ":c") of
                            true -> xa_rt_jit_bc_split(al_cdr(Specs), Bacc, [("rt_clo_" ++ Nm) | Cacc]);
                            false -> case (Tag =:= ":b-raw") of
                                true -> xa_rt_jit_bc_split(al_cdr(Specs), [Nm | Bacc], Cacc);
                                false -> case (Tag =:= ":c-raw") of
                                    true -> xa_rt_jit_bc_split(al_cdr(Specs), Bacc, [Nm | Cacc]);
                                    false -> error(("xa-rt-def-jit-bc-group: unknown tag " ++ Tag))
                                end
                            end
                        end
                    end;
                    false -> error("xa-rt-def-jit-bc-group: invalid entry")
                end
            end
    end.

%% Macro defining a pair of thunks returning rt_b_* and rt_clo_* JIT export symbol lists.
% @macro
xa_rt_def_jit_bc_group(Bname, Cname, Specs) ->
    Bc = xa_rt_jit_bc_split(Specs, nil, nil),
    [progn, [def, Bname, nil, al_car(Bc)], [def, Cname, nil, al_cdr(Bc)]].

%% Macro helper prepending a fixed prefix (rt_b_ or rt_clo_) to each suffix string in a list.
% local
xa_rt_jit_cat_pfx(Pfx, Sfxs, Acc) ->
    case (Sfxs =:= nil orelse Sfxs =:= []) of
        true -> Acc;
        false -> xa_rt_jit_cat_pfx(Pfx, al_cdr(Sfxs), [(Pfx ++ al_car(Sfxs)) | Acc])
    end.

%% Macro defining a single thunk returning both rt_b_* and rt_clo_* JIT symbol names for a suffix list.
% @macro
xa_rt_def_jit_bc_cat(Name, Sfxs) ->
    Acc1 = xa_rt_jit_cat_pfx("rt_b_", Sfxs, nil),
    Acc2 = xa_rt_jit_cat_pfx("rt_clo_", Sfxs, Acc1),
    [def, Name, nil, [list | lists:reverse(Acc2)]].

%% Returns the core non-builtin runtime, allocator, GC, sandbox, error-stub, stdlib, and FBIP symbols exported to JIT code.
xa_rt_jit_syms_core() ->
    xa_rt_jit_sym_list("xa_bss_base", "rt_val_t", "rt_val_empty_str", "rt_val_empty_map", "rt_alloc", "rt_cons_slow", "rt_alloc_cell", "rt_sandbox_fuel_err", "rt_sandbox_mem_err", "rt_sandbox_tick", "rt_sb_stack_err", "rt_sandbox_stack_err", "rt_sb_cap_err", "rt_sb_chk_cap", "rt_cell_set", "rt_rem_slot", "rt_memcpy_fast", "rt_alloc_clo", "rt_call_clo", "rt_tail_guard", "rt_tail_guard_chk", "rt_unwind_return", "rt_intern_buf", "rt_cstr_to_num", "rt_add2", "rt_sub2", "rt_mul2", "rt_div2", "rt_mod2", "rt_neg", "rt_cmp", "rt_cmp_i", "rt_equal_bool", "rt_str_append2", "rt_parse_lisp", "rt_parse_lisp_val", "rt_val_to_i64", "rt_val_to_raw_i64", "rt_i64_to_val", "rt_f64_box_slow", "rt_map_get_str_range", "rt_str_range_eq", "rt_str_range_to_sym", "rt_b_write_elf_raw", "rt_clo_write_elf_raw", "rt_err_type", a__range("rt_err_i64_r", 0, 7), "rt_err_i64raw_ovf", a__range("rt_err_i64_r", 8, 15), "rt_bytes_notstr", "rt_ux_notnum", "rt_str_range_to_str", "rt_slice_chk", "rt_err_unbound", "rt_err_not_num", "rt_prim_oob", "rt_err_arity", "rt_err_catch_depth", "rt_err_arena_depth", "rt_arena_enter", "rt_arena_exit", "rt_arena_exit_mv", "rt_arena_unwind_to", "rt_f64_xmm0_to_int", "rt_f64_to_str_raw", "rt_b_print_err", "rt_clo_print_err", "rt_b_xa_try", "rt_clo_xa_try", "xfn___xa_parse_lisp", "xfn___xa_format_sexp", "xfn___xa_format_program", "xfn___xa_sort_keys", "xfn___xa_f64_parse", "rt_has_avx2_fma", "rt_has_sha_ni", "rt_pool_run_avx2", "rt_b_f64_vec_set", "rt_clo_f64_vec_set", "rt_fbip_i64_vec_set", "rt_fbip_vec_set", "rt_fbip_f64_vec_set", "rt_fbip_f32_vec_set", "rt_fbip_i32_vec_set", "rt_fbip_u8_vec_set", "rt_fbip_f64_vec_axpy", "rt_fbip_map_put", "rt_fbip_reverse", "rt_b_bytes_find_byte_raw").

%% Tail-recursively concatenates reversed lists of JIT symbol names into one flat list.
xa_rt_jit_concat_rev(Revlists, Acc) ->
    case (Revlists =:= nil orelse Revlists =:= []) of
        true -> Acc;
        false -> xa_rt_jit_concat_rev(al_cdr(Revlists), xa_append_fast(al_car(Revlists), Acc))
    end.

%% Assembles the complete ordered list of runtime symbols published in the binary's rt_jit_symtab.
xa_rt_jit_all_syms() ->
    xa_rt_jit_concat_rev(lists:reverse([xa_rt_jit_syms_core(), xa_rt_jit_syms_b1(), xa_rt_jit_syms_b2(), xa_rt_jit_syms_b3(), xa_rt_jit_syms_b4(), xa_rt_jit_syms_b5(), xa_rt_jit_syms_b6(), xa_rt_jit_syms_c1(), xa_rt_jit_syms_c2(), xa_rt_jit_syms_c3(), xa_rt_jit_syms_c4(), xa_rt_jit_syms_c5(), xa_rt_jit_syms_c6(), xa_rt_jit_syms_par()]), nil).

%% Emits NUL-terminated C-string labels (rt_js_<idx>) for every name in the JIT symbol table.
xa_rt_emit_jit_symstrs(Syms, Idx, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false ->
            Lbl = ("rt_js_" ++ al_str(Idx)),
            Buf = xa_rt_data_cstr(Lbl, al_car(Syms), Acc),
            xa_rt_emit_jit_symstrs(al_cdr(Syms), (Idx + 1), Buf)
    end.

%% Emits (name-cstr-ptr, symbol-addr) 16-byte table entries terminated by a (0, 0) sentinel.
xa_rt_emit_jit_syments(Syms, Idx, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> xa_asm(Acc, quad_data(0), quad_data(0));
        false ->
            Lbl = ("rt_js_" ++ al_str(Idx)),
            xa_asm(Acc, quad_label(Lbl), quad_label(al_car(Syms)), xa_rt_emit_jit_syments(al_cdr(Syms), (Idx + 1)))
    end.

%% Emits the complete static rt_jit_symtab lookup table used by W^X JIT linking to resolve host runtime symbols.
xa_rt_emit_jit_symtab_onto(Acc) ->
    Syms = xa_rt_jit_all_syms(),
    xa_asm(Acc, xa_rt_emit_jit_symstrs(Syms, 0), label("rt_jit_symtab"), xa_rt_emit_jit_syments(Syms, 0)).

%% Validates a register holds a tag-5 heap pointer with the expected packed-vector subtag, trapping on mismatch.
xa_rt_emit_pvec_chk5_onto(Reg, Subtag, ErrLbl, Acc) ->
    Elbl = case (ErrLbl =:= "rt_prim_oob") of
        true -> ("rt_err_pv" ++ al_str(Subtag) ++ "_r" ++ al_str(Reg));
        false -> ErrLbl
    end,
    xa_asm(Acc, mov_rr(0, Reg), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", Elbl), mov_rm(0, Reg, -5), and_ri(0, 248), cmp_ri(0, Subtag), jcc("ne", Elbl)).

%% Emits the type predicate and length accessor pair for a packed vector subtag (f32-vec, i32-vec, or u8-vec).
xa_rt_emit_pvec_pred_len_onto(PredLbl, LenLbl, Subtag, Acc) ->
    xa_asm(Acc, label(PredLbl), xa_rt_emit_pvec_chk5_onto(7, Subtag, "rt_ret_nil"), jmp("rt_ret_t"), label(LenLbl), xa_rt_emit_pvec_chk5_onto(7, Subtag, "rt_prim_oob"), mov_rm(0, 7, 3), shl_ri(0, 3), ret()).

%% Broadcasts a 32-bit or 8-bit fill value across 64-bit qwords and fills a newly allocated packed vector.
xa_rt_emit_pvec_make_fill_onto(Pfx, Shift, Acc) ->
    case (Shift =:= 2) of
        true -> xa_asm(Acc, shl_ri(2, 32), shr_ri(2, 32), mov_rr(9, 2), shl_ri(9, 32), or_rr(2, 9), label((Pfx ++ "_qloop")), cmp_ri(1, 2), jcc("b", (Pfx ++ "_tail")), mov_mr(8, 0, 2), add_ri(8, 8), sub_ri(1, 2), jmp((Pfx ++ "_qloop")), label((Pfx ++ "_tail")), cmp_ri(1, 0), jcc("e", (Pfx ++ "_done")), mov_ri(9, 0), mov_xr32(8, 9, 2));
        false -> xa_asm(Acc, mov_ri(9, 72340172838076673), imul_rr(2, 9), label((Pfx ++ "_qloop")), cmp_ri(1, 8), jcc("b", (Pfx ++ "_tail")), mov_mr(8, 0, 2), add_ri(8, 8), sub_ri(1, 8), jmp((Pfx ++ "_qloop")), label((Pfx ++ "_tail")), cmp_ri(1, 0), jcc("e", (Pfx ++ "_done")), mov_ri(9, 0), mov_xr8(8, 9, 2), add_ri(8, 1), sub_ri(1, 1), jmp((Pfx ++ "_tail")))
    end.

%% Emits a size-capped, fuel-charged packed-vector constructor (f32/i32/u8-vec-make) with zeroed trailing padding.
xa_rt_emit_pvec_make_onto(Flbl, Pfx, Subtag, Maxn, Shift, ConvFn, Acc) ->
    Buf = xa_asm(Acc, label(Flbl)),
    Buf_1 = xa_asm(Buf, test_ri(7, 7)),
    Buf_2 = xa_asm(Buf_1, jcc("ne", "rt_err_not_num")),
    Buf_3 = xa_asm(Buf_2, sar_ri(7, 3)),
    Buf_4 = xa_asm(Buf_3, cmp_ri(7, 0)),
    Buf_5 = xa_asm(Buf_4, jcc("l", (Pfx ++ "_badsz"))),
    Buf_6 = xa_asm(Buf_5, cmp_ri(7, Maxn)),
    Buf_7 = xa_asm(Buf_6, jcc("g", (Pfx ++ "_badsz"))),
    Buf_8 = xa_rt_emit_simd_fuel_onto(7, 9, (Pfx ++ "_fok"), Buf_7),
    Buf_9 = xa_asm(Buf_8, mov_rr(8, 7)),
    xa_asm(case (Shift > 0) of
    true -> xa_asm(Buf_9, shl_ri(8, Shift));
    false -> Buf_9
end, add_ri(8, 23), and_ri(8, -8), xa_rt_pro_with(3, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 8), mov_rr(7, 6), call(ConvFn), mov_mr(5, -56, 0), mov_rm(7, 5, -48), call("rt_alloc"), mov_rm(2, 5, -48), shl_ri(2, 8), or_ri(2, Subtag), mov_mr(0, 0, 2), mov_rm(1, 5, -40), mov_mr(0, 8, 1), cmp_ri(1, 0), jcc("e", (Pfx ++ "_done")), mov_rm(8, 5, -48), add_rr(8, 0), mov_ri(9, 0), mov_mr(8, -8, 9), lea_rm(8, 0, 16), mov_rm(2, 5, -56), xa_rt_emit_pvec_make_fill_onto(Pfx, Shift), label((Pfx ++ "_done")), add_ri(0, 5), 'xa-rt-epi-onto', label((Pfx ++ "_badsz")), mov_ri(6, Maxn), jmp("rt_err_vec_size")).

%% Emits a packed-vector constructor from a proper Lisp list, validating element types via conv_fn.
xa_rt_emit_pvec_from_list_onto(Flbl, Pfx, Subtag, Maxn, Shift, ConvFn, Acc) ->
    Buf = xa_asm(Acc, label(Flbl)),
    Buf_1 = xa_asm(Buf, mov_rr(8, 7)),
    Buf_2 = xa_asm(Buf_1, mov_ri(9, 0)),
    Buf_3 = xa_asm(Buf_2, label((Pfx ++ "_cnt")), call("rt_sandbox_tick")),
    Buf_4 = xa_asm(Buf_3, mov_rr(1, 8)),
    Buf_5 = xa_asm(Buf_4, and_ri(1, 7)),
    Buf_6 = xa_asm(Buf_5, cmp_ri(1, 1)),
    Buf_7 = xa_asm(Buf_6, jcc("ne", (Pfx ++ "_cdone"))),
    Buf_8 = xa_asm(Buf_7, add_ri(9, 1)),
    Buf_9 = xa_asm(Buf_8, cmp_ri(9, Maxn)),
    Buf_10 = xa_asm(Buf_9, jcc("a", "rt_prim_oob")),
    Buf_11 = xa_asm(Buf_10, mov_rm(8, 8, 15)),
    Buf_12 = xa_asm(Buf_11, jmp((Pfx ++ "_cnt"))),
    Buf_13 = xa_asm(Buf_12, label((Pfx ++ "_cdone"))),
    Buf_14 = xa_asm(Buf_13, cmp_ri(8, 7)),
    Buf_15 = xa_asm(Buf_14, jcc("ne", "rt_err_pair")),
    Buf_16 = xa_asm(Buf_15, mov_rr(10, 9)),
    Buf_17 = case (Shift > 0) of
        true -> xa_asm(Buf_16, shl_ri(10, Shift));
        false -> Buf_16
    end,
    Buf_18 = xa_asm(Buf_17, add_ri(10, 23)),
    Buf_19 = xa_asm(Buf_18, and_ri(10, -8)),
    Buf_20 = xa_rt_pro_with(4, 24, Buf_19),
    Buf_21 = xa_asm(Buf_20, mov_mr(5, -40, 7)),
    Buf_22 = xa_asm(Buf_21, mov_mr(5, -48, 9)),
    Buf_23 = xa_asm(Buf_22, mov_mr(5, -56, 10)),
    Buf_24 = xa_asm(Buf_23, mov_rr(7, 10)),
    Buf_25 = xa_asm(Buf_24, call("rt_alloc")),
    Buf_26 = xa_asm(Buf_25, mov_rr(14, 0)),
    Buf_27 = xa_asm(Buf_26, mov_rm(2, 5, -56)),
    Buf_28 = xa_asm(Buf_27, mov_rr(8, 14)),
    Buf_29 = xa_asm(Buf_28, add_rr(8, 2)),
    Buf_30 = xa_asm(Buf_29, shl_ri(2, 8)),
    Buf_31 = xa_asm(Buf_30, or_ri(2, Subtag)),
    Buf_32 = xa_asm(Buf_31, mov_mr(14, 0, 2)),
    Buf_33 = xa_asm(Buf_32, mov_rm(1, 5, -48)),
    Buf_34 = xa_asm(Buf_33, mov_mr(14, 8, 1)),
    Buf_35 = xa_asm(Buf_34, cmp_ri(1, 0)),
    Buf_36 = xa_asm(Buf_35, jcc("e", (Pfx ++ "_done"))),
    Buf_37 = xa_asm(Buf_36, mov_ri(9, 0)),
    Buf_38 = xa_asm(Buf_37, mov_mr(8, -8, 9)),
    Buf_39 = xa_asm(Buf_38, lea_rm(3, 14, 16)),
    Buf_40 = xa_asm(Buf_39, mov_rm(15, 5, -40)),
    Buf_41 = xa_asm(Buf_40, label((Pfx ++ "_fill"))),
    Buf_42 = xa_asm(Buf_41, mov_rr(1, 15)),
    Buf_43 = xa_asm(Buf_42, and_ri(1, 7)),
    Buf_44 = xa_asm(Buf_43, cmp_ri(1, 1)),
    Buf_45 = xa_asm(Buf_44, jcc("ne", (Pfx ++ "_done"))),
    Buf_46 = xa_asm(Buf_45, mov_rm(7, 15, 7)),
    Buf_47 = xa_asm(Buf_46, call(ConvFn)),
    Buf_48 = xa_asm(Buf_47, mov_ri(9, 0)),
    xa_asm(case (Shift =:= 2) of
    true -> xa_asm(Buf_48, mov_xr32(3, 9, 0), add_ri(3, 4));
    false -> xa_asm(Buf_48, mov_xr8(3, 9, 0), add_ri(3, 1))
end, mov_rm(15, 15, 15), jmp((Pfx ++ "_fill")), label((Pfx ++ "_done")), mov_rr(0, 14), add_ri(0, 5), 'xa-rt-epi-onto').

%% Emits bounds-checked element lookup for f32-vec (promoted/boxed to f64), i32-vec (sign-extended fixnum), or u8-vec.
xa_rt_emit_pvec_ref_onto(Flbl, Pfx, Subtag, Kind, Acc) ->
    Buf = xa_asm(Acc, label(Flbl)),
    Buf_1 = xa_rt_emit_pvec_chk5_onto(7, Subtag, "rt_prim_oob", Buf),
    Buf_2 = xa_asm(Buf_1, test_ri(6, 7)),
    Buf_3 = xa_asm(Buf_2, jcc("ne", "rt_prim_oob")),
    Buf_4 = xa_asm(Buf_3, sar_ri(6, 3)),
    Buf_5 = xa_asm(Buf_4, mov_rm(1, 7, 3)),
    Buf_6 = xa_rt_emit_idx_bounds_r6_r1_onto((Pfx ++ "_pos"), Buf_5),
    Buf_7 = xa_asm(Buf_6, lea_rm(8, 7, 11)),
    case (Kind =:= 0) of
        true -> xa_asm(Buf_7, shl_ri(6, 2), add_rr(8, 6), movss_xm(0, 8, 0), cvtss2sd_xx(0, 0), jmp("rt_f64_box"));
        false -> case (Kind =:= 1) of
            true -> xa_asm(Buf_7, movsxd_rx32(0, 8, 6), shl_ri(0, 3), ret());
            false -> xa_asm(Buf_7, movzx_rx8(0, 8, 6), shl_ri(0, 3), ret())
        end
    end.

%% Emits both the nursery-in-place FBIP mutator and persistent copy-on-write setter for f32-vec, i32-vec, or u8-vec.
xa_rt_emit_pvec_set_onto(Flbl, FbipLbl, Pfx, Subtag, Shift, ConvFn, Acc) ->
    Buf = xa_asm(Acc, label(FbipLbl)),
    Buf_1 = xa_rt_emit_pvec_chk5_onto(7, Subtag, "rt_prim_oob", Buf),
    Buf_2 = xa_rt_emit_nursery_chk_onto(7, -5, Flbl, Buf_1),
    Buf_3 = xa_asm(Buf_2, test_ri(6, 7)),
    Buf_4 = xa_asm(Buf_3, jcc("ne", "rt_prim_oob")),
    Buf_5 = xa_asm(Buf_4, sar_ri(6, 3)),
    Buf_6 = xa_asm(Buf_5, mov_rm(1, 7, 3)),
    Buf_7 = xa_rt_emit_idx_bounds_r6_r1_onto((Pfx ++ "_fpos"), Buf_6),
    Buf_8 = xa_asm(Buf_7, push(7)),
    Buf_9 = xa_asm(Buf_8, push(6)),
    Buf_10 = xa_asm(Buf_9, push(3)),
    Buf_11 = xa_asm(Buf_10, mov_rr(7, 2)),
    Buf_12 = xa_asm(Buf_11, call(ConvFn)),
    Buf_13 = xa_asm(Buf_12, pop(3)),
    Buf_14 = xa_asm(Buf_13, pop(6)),
    Buf_15 = xa_asm(Buf_14, pop(7)),
    Buf_16 = xa_asm(Buf_15, lea_rm(8, 7, 11)),
    Buf_17 = case (Shift =:= 2) of
        true -> xa_asm(Buf_16, mov_xr32(8, 6, 0));
        false -> xa_asm(Buf_16, mov_xr8(8, 6, 0))
    end,
    Buf_18 = xa_asm(Buf_17, mov_rr(0, 7)),
    Buf_19 = xa_asm(Buf_18, ret()),
    Buf_20 = xa_asm(Buf_19, label(Flbl)),
    Buf_21 = xa_rt_emit_pvec_chk5_onto(7, Subtag, "rt_prim_oob", Buf_20),
    Buf_22 = xa_asm(Buf_21, test_ri(6, 7)),
    Buf_23 = xa_asm(Buf_22, jcc("ne", "rt_prim_oob")),
    Buf_24 = xa_asm(Buf_23, sar_ri(6, 3)),
    Buf_25 = xa_asm(Buf_24, mov_rm(1, 7, 3)),
    Buf_26 = xa_rt_emit_idx_bounds_r6_r1_onto((Pfx ++ "_cpos"), Buf_25),
    Buf_27 = xa_asm(Buf_26, push(7)),
    Buf_28 = xa_asm(Buf_27, push(6)),
    Buf_29 = xa_asm(Buf_28, push(1)),
    Buf_30 = xa_asm(Buf_29, mov_rr(7, 2)),
    Buf_31 = xa_asm(Buf_30, call(ConvFn)),
    Buf_32 = xa_asm(Buf_31, pop(1)),
    Buf_33 = xa_asm(Buf_32, pop(6)),
    Buf_34 = xa_asm(Buf_33, pop(7)),
    Buf_35 = xa_asm(Buf_34, mov_rr(8, 1)),
    Buf_36 = case (Shift > 0) of
        true -> xa_asm(Buf_35, shl_ri(8, Shift));
        false -> Buf_35
    end,
    Buf_37 = xa_asm(Buf_36, add_ri(8, 23)),
    Buf_38 = xa_asm(Buf_37, and_ri(8, -8)),
    Buf_39 = xa_rt_pro_with(4, 24, Buf_38),
    Buf_40 = xa_asm(Buf_39, mov_mr(5, -40, 7)),
    Buf_41 = xa_asm(Buf_40, mov_mr(5, -48, 6)),
    Buf_42 = xa_asm(Buf_41, mov_mr(5, -56, 0)),
    Buf_43 = xa_asm(Buf_42, mov_mr(5, -64, 8)),
    Buf_44 = xa_asm(xa_rt_emit_simd_fuel_onto(1, 9, (Pfx ++ "_fok"), Buf_43), mov_rr(7, 8)),
    Buf_45 = xa_asm(Buf_44, call("rt_alloc")),
    Buf_46 = xa_asm(Buf_45, mov_rm(6, 5, -40)),
    Buf_47 = xa_asm(Buf_46, sub_ri(6, 5)),
    Buf_48 = xa_asm(Buf_47, mov_rr(7, 0)),
    Buf_49 = xa_asm(Buf_48, mov_rm(1, 5, -64)),
    Buf_50 = xa_asm(Buf_49, shr_ri(1, 3)),
    Buf_51 = xa_asm(Buf_50, rep_movsq()),
    Buf_52 = xa_asm(Buf_51, mov_rm(6, 5, -48)),
    Buf_53 = xa_asm(Buf_52, mov_rm(2, 5, -56)),
    Buf_54 = xa_asm(Buf_53, lea_rm(8, 0, 16)),
    xa_asm(case (Shift =:= 2) of
    true -> xa_asm(Buf_54, mov_xr32(8, 6, 2));
    false -> xa_asm(Buf_54, mov_xr8(8, 6, 2))
end, add_ri(0, 5), 'xa-rt-epi-onto').

%% Emits one 8-wide 32-bit AVX2 load-add-store step (f32 or i32) at byte offset off.
xa_rt_emit_pvec_add32_step_onto(Y0, Y1, Off, Yload, Yop, Ystore, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_op3(Yload, Y0, 7, Off, _Th1),
    _Th3 = xa_op3(Yload, Y1, 6, Off, _Th2),
    _Th4 = xa_op3(Yop, Y0, Y0, Y1, _Th3),
    xa_op3(Ystore, 9, Off, Y0, _Th4).

%% Emits the AVX2 64B/32B loop plus scalar 4B tail for element-wise f32-vec-add or wrapping i32-vec-add.
xa_rt_emit_pvec_add32_core_onto(Pfx, Yload, Yop, Ystore, IsF32, IsKern, Acc) ->
    Buf = xa_asm(Acc, cmp_ri(10, 32)),
    Buf_1 = xa_asm(Buf, jcc("b", (Pfx ++ "_tail"))),
    Buf_2 = xa_asm(Buf_1, mov_rrip(2, "rt_has_avx2_fma")),
    Buf_3 = xa_asm(Buf_2, cmp_ri(2, 0)),
    Buf_4 = xa_asm(Buf_3, jcc("e", (Pfx ++ "_tail"))),
    Buf_5 = xa_asm(Buf_4, and_ri(10, -64)),
    Buf_6 = xa_asm(Buf_5, mov_rr(11, 9)),
    Buf_7 = xa_asm(Buf_6, add_rr(11, 10)),
    Buf_8 = xa_asm(Buf_7, label((Pfx ++ "_avx64"))),
    Buf_9 = xa_asm(Buf_8, cmp_rr(9, 11)),
    Buf_10 = xa_asm(Buf_9, jcc("ae", (Pfx ++ "_avx32"))),
    Buf_11 = xa_rt_emit_pvec_add32_step_onto(0, 1, 0, Yload, Yop, Ystore, Buf_10),
    Buf_12 = xa_rt_emit_pvec_add32_step_onto(2, 3, 32, Yload, Yop, Ystore, Buf_11),
    Buf_13 = xa_asm(Buf_12, add_ri(7, 64)),
    Buf_14 = xa_asm(Buf_13, add_ri(6, 64)),
    Buf_15 = xa_asm(Buf_14, add_ri(9, 64)),
    Buf_16 = xa_asm(Buf_15, jmp((Pfx ++ "_avx64"))),
    Buf_17 = xa_asm(Buf_16, label((Pfx ++ "_avx32"))),
    Buf_18 = xa_asm(Buf_17, lea_rm(10, 9, 32)),
    Buf_19 = xa_asm(Buf_18, cmp_rr(10, 8)),
    Buf_20 = xa_asm(Buf_19, jcc("a", (Pfx ++ "_avxdone"))),
    Buf_21 = xa_rt_emit_pvec_add32_step_onto(0, 1, 0, Yload, Yop, Ystore, Buf_20),
    Buf_22 = xa_asm(Buf_21, add_ri(7, 32)),
    Buf_23 = xa_asm(Buf_22, add_ri(6, 32)),
    Buf_24 = xa_asm(Buf_23, add_ri(9, 32)),
    Buf_25 = xa_asm(Buf_24, jmp((Pfx ++ "_avx32"))),
    Buf_26 = xa_asm(Buf_25, label((Pfx ++ "_avxdone"))),
    Buf_27 = xa_asm(Buf_26, vzeroupper()),
    Buf_28 = xa_asm(Buf_27, label((Pfx ++ "_tail"))),
    Buf_29 = xa_asm(Buf_28, cmp_rr(9, 8)),
    Buf_30 = xa_asm(Buf_29, jcc("ae", (Pfx ++ "_done"))),
    Buf_31 = case al_truthy(IsF32) of
        true -> xa_asm(Buf_30, movss_xm(0, 7, 0), movss_xm(1, 6, 0), addss_xx(0, 1), movss_mx(9, 0, 0));
        false -> xa_asm(Buf_30, mov_ri(1, 0), movsxd_rx32(0, 7, 1), movsxd_rx32(2, 6, 1), add_rr(0, 2), mov_xr32(9, 1, 0))
    end,
    Buf_32 = xa_asm(Buf_31, add_ri(7, 4)),
    Buf_33 = xa_asm(Buf_32, add_ri(6, 4)),
    Buf_34 = xa_asm(Buf_33, add_ri(9, 4)),
    Buf_35 = xa_asm(Buf_34, jmp((Pfx ++ "_tail"))),
    Buf_36 = xa_asm(Buf_35, label((Pfx ++ "_done"))),
    case al_truthy(IsKern) of
        true -> xa_asm(Buf_36, ret());
        false -> xa_asm(Buf_36, mov_rr(0, 14), add_ri(0, 5), 'xa-rt-epi-onto')
    end.

%% Emits validated element-wise f32-vec-add or i32-vec-add with 128 KiB 4-way parallel dispatch and length-mismatch trap.
xa_rt_emit_pvec_add32_onto(Flbl, Pfx, Subtag, Yload, Yop, Ystore, IsF32, Acc) ->
    xa_asm(Acc, label(Flbl), xa_rt_emit_pvec_chk5_onto(7, Subtag, "rt_prim_oob"), xa_rt_emit_pvec_chk5_onto(6, Subtag, "rt_prim_oob"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), cmp_rr(8, 9), jcc("ne", (Pfx ++ "_lenerr")), xa_rt_emit_simd_fuel_onto(8, 11, (Pfx ++ "_fok")), mov_rr(10, 8), shl_ri(10, 2), add_ri(10, 23), and_ri(10, -8), xa_rt_pro_with(5, 64), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 8), mov_mr(5, -64, 10), mov_rr(7, 10), call("rt_alloc"), mov_rr(14, 0), mov_rm(2, 5, -64), mov_rr(11, 14), add_rr(11, 2), shl_ri(2, 8), or_ri(2, Subtag), mov_mr(14, 0, 2), mov_rm(1, 5, -56), mov_mr(14, 8, 1), cmp_ri(1, 0), jcc("e", (Pfx ++ "_done")), mov_ri(2, 0), mov_mr(11, -8, 2), mov_rm(7, 5, -40), lea_rm(7, 7, 11), mov_rm(6, 5, -48), lea_rm(6, 6, 11), lea_rm(9, 14, 16), mov_rr(10, 1), shl_ri(10, 2), cmp_ri(10, 131072), jcc("b", (Pfx ++ "_seq")), mov_mr(5, -112, 7), mov_mr(5, -104, 6), mov_mr(5, -96, 9), mov_mr(5, -88, 10), xa_rt_emit_par_call4_onto((Pfx ++ "_parkern"), (Pfx ++ "_done"), -112), mov_rm(7, 5, -112), mov_rm(6, 5, -104), mov_rm(9, 5, -96), mov_rm(10, 5, -88), label((Pfx ++ "_seq")), mov_rr(8, 9), add_rr(8, 10), xa_rt_emit_pvec_add32_core_onto(Pfx, Yload, Yop, Ystore, IsF32, nil), xa_rt_emit_pvec_add32_parkern_onto(Pfx, Yload, Yop, Ystore, IsF32), xa_op1("label", (Pfx ++ "_lenerr")), xa_op2("lea-rip", 7, case al_truthy(IsF32) of
    true -> "rt_msg_f32add_len";
    false -> "rt_msg_i32add_len"
end), xa_op1("jmp", "rt_fatal")).

%% Emits the 4-way parallel chunk worker kernel for element-wise 32-bit vector addition.
xa_rt_emit_pvec_add32_parkern_onto(Pfx, Yload, Yop, Ystore, IsF32, Acc) ->
    Kpfx = (Pfx ++ "k"),
    xa_asm(Acc, label((Pfx ++ "_parkern")), xa_rt_emit_par_chunk_bounds_onto((Kpfx ++ "_last"), (Kpfx ++ "_go"), 24), mov_rr(1, 7), mov_rm(7, 1, 0), add_rr(7, 8), mov_rm(6, 1, 8), add_rr(6, 8), mov_rm(9, 1, 16), add_rr(9, 8), mov_rr(8, 9), add_rr(8, 10), xa_rt_emit_pvec_add32_core_onto(Kpfx, Yload, Yop, Ystore, IsF32, true)).

%% Emits one 8-wide f32 AVX2 scale step multiplying [rdi+off] by broadcast ymm1 into [r9+off].
xa_rt_emit_f32sc_avx_step_onto(Yreg, Off, Acc) ->
    xa_asm(Acc, vmovups_ym(Yreg, 7, Off), vmulps_yyy(Yreg, Yreg, 1), vmovups_my(9, Off, Yreg)).

%% Emits the AVX2 64B/32B and scalar SSE tail loops for scaling an f32-vec by a float32 scalar.
xa_rt_emit_f32vec_scale_core_onto(Pfx, Sbase, Sdisp, IsKern, Acc) ->
    Buf = xa_asm(Acc, cmp_ri(10, 32)),
    Buf_1 = xa_asm(Buf, jcc("b", (Pfx ++ "_sse"))),
    Buf_2 = xa_asm(Buf_1, mov_rrip(2, "rt_has_avx2_fma")),
    Buf_3 = xa_asm(Buf_2, cmp_ri(2, 0)),
    Buf_4 = xa_asm(Buf_3, jcc("e", (Pfx ++ "_sse"))),
    Buf_5 = xa_asm(Buf_4, vbroadcastss_ym(1, Sbase, Sdisp)),
    Buf_6 = xa_asm(Buf_5, and_ri(10, -64)),
    Buf_7 = xa_asm(Buf_6, mov_rr(11, 9)),
    Buf_8 = xa_asm(Buf_7, add_rr(11, 10)),
    Buf_9 = xa_asm(Buf_8, label((Pfx ++ "_avx64"))),
    Buf_10 = xa_asm(Buf_9, cmp_rr(9, 11)),
    Buf_11 = xa_asm(Buf_10, jcc("ae", (Pfx ++ "_avx32"))),
    Buf_12 = xa_rt_emit_f32sc_avx_step_onto(0, 0, Buf_11),
    Buf_13 = xa_rt_emit_f32sc_avx_step_onto(2, 32, Buf_12),
    Buf_14 = xa_asm(Buf_13, add_ri(7, 64)),
    Buf_15 = xa_asm(Buf_14, add_ri(9, 64)),
    Buf_16 = xa_asm(Buf_15, jmp((Pfx ++ "_avx64"))),
    Buf_17 = xa_asm(Buf_16, label((Pfx ++ "_avx32"))),
    Buf_18 = xa_asm(Buf_17, lea_rm(10, 9, 32)),
    Buf_19 = xa_asm(Buf_18, cmp_rr(10, 8)),
    Buf_20 = xa_asm(Buf_19, jcc("a", (Pfx ++ "_avxdone"))),
    Buf_21 = xa_rt_emit_f32sc_avx_step_onto(0, 0, Buf_20),
    Buf_22 = xa_asm(Buf_21, add_ri(7, 32)),
    Buf_23 = xa_asm(Buf_22, add_ri(9, 32)),
    Buf_24 = xa_asm(Buf_23, jmp((Pfx ++ "_avx32"))),
    Buf_25 = xa_asm(Buf_24, label((Pfx ++ "_avxdone"))),
    Buf_26 = xa_asm(Buf_25, vzeroupper()),
    Buf_27 = xa_asm(Buf_26, label((Pfx ++ "_sse"))),
    Buf_28 = xa_asm(Buf_27, movss_xm(1, Sbase, Sdisp)),
    Buf_29 = xa_asm(Buf_28, label((Pfx ++ "_tail"))),
    Buf_30 = xa_asm(Buf_29, cmp_rr(9, 8)),
    Buf_31 = xa_asm(Buf_30, jcc("ae", (Pfx ++ "_done"))),
    Buf_32 = xa_asm(Buf_31, movss_xm(0, 7, 0)),
    Buf_33 = xa_asm(Buf_32, mulss_xx(0, 1)),
    Buf_34 = xa_asm(Buf_33, movss_mx(9, 0, 0)),
    Buf_35 = xa_asm(Buf_34, add_ri(7, 4)),
    Buf_36 = xa_asm(Buf_35, add_ri(9, 4)),
    Buf_37 = xa_asm(Buf_36, jmp((Pfx ++ "_tail"))),
    Buf_38 = xa_asm(Buf_37, label((Pfx ++ "_done"))),
    case al_truthy(IsKern) of
        true -> xa_asm(Buf_38, ret());
        false -> xa_asm(Buf_38, mov_rr(0, 14), add_ri(0, 5), 'xa-rt-epi-onto')
    end.

%% Emits rt_b_f32_vec_scale with f32 scalar conversion, fuel charging, and 128 KiB 4-way parallel dispatch.
xa_rt_emit_f32vec_scale_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f32_vec_scale"), xa_rt_emit_pvec_chk5_onto(7, 88, "rt_prim_oob"), push(7), push(3), mov_rr(7, 6), call("rt_val_to_f32_bits"), pop(3), pop(7), mov_rm(8, 7, 3), mov_rr(9, 8), shl_ri(9, 2), add_ri(9, 23), and_ri(9, -8), xa_rt_pro_with(4, 56), mov_mr(5, -40, 7), mov_mr(5, -48, 8), mov_mr(5, -56, 9), mov_mr(5, -64, 0), xa_rt_emit_simd_fuel_onto(8, 10, "rt_f32sc_fok"), mov_rr(7, 9), call("rt_alloc"), mov_rr(14, 0), mov_rm(2, 5, -56), mov_rr(11, 14), add_rr(11, 2), shl_ri(2, 8), or_ri(2, 88), mov_mr(14, 0, 2), mov_rm(1, 5, -48), mov_mr(14, 8, 1), cmp_ri(1, 0), jcc("e", "rt_f32sc_done"), mov_ri(2, 0), mov_mr(11, -8, 2), mov_rm(7, 5, -40), lea_rm(7, 7, 11), lea_rm(9, 14, 16), mov_rr(10, 1), shl_ri(10, 2), cmp_ri(10, 131072), jcc("b", "rt_f32sc_seq"), mov_mr(5, -96, 7), mov_mr(5, -88, 9), mov_mr(5, -80, 10), mov_rm(2, 5, -64), mov_mr(5, -72, 2), xa_rt_emit_par_call4_onto("rt_f32sc_parkern", "rt_f32sc_done", -96), mov_rm(7, 5, -96), mov_rm(9, 5, -88), mov_rm(10, 5, -80), label("rt_f32sc_seq"), mov_rr(8, 9), add_rr(8, 10), xa_rt_emit_f32vec_scale_core_onto("rt_f32sc", 5, -64, nil), fun xa_rt_emit_f32vec_scale_parkern_onto/1).

%% Emits the 4-way parallel chunk worker kernel for rt_b_f32_vec_scale.
xa_rt_emit_f32vec_scale_parkern_onto(Acc) ->
    xa_asm(Acc, label("rt_f32sc_parkern"), xa_rt_emit_par_chunk_bounds_onto("rt_f32sck_last", "rt_f32sck_go", 16), lea_rm(1, 7, 24), mov_rm(9, 7, 8), add_rr(9, 8), mov_rm(7, 7, 0), add_rr(7, 8), mov_rr(8, 9), add_rr(8, 10), xa_rt_emit_f32vec_scale_core_onto("rt_f32sck", 1, 0, true)).

%% Spills ymm0's 4 widened f64 lanes onto the stack, executes vzeroupper, and sums them sequentially into xmm0.
xa_rt_emit_ymm0_f64_hsum_onto(Pfx, TailLbl, Acc) ->
    xa_asm(Acc, label((Pfx ++ "_hsum")), sub_ri(4, 32), vmovupd_my(4, 0, 0), vzeroupper(), xor_rr(0, 0), movq_xr(0, 0), mov_rr(11, 4), lea_rm(10, 4, 32), label((Pfx ++ "_hloop")), cmp_rr(11, 10), jcc("ae", (Pfx ++ "_hdone")), movsd_xm(4, 11, 0), addsd_xx(0, 4), add_ri(11, 8), jmp((Pfx ++ "_hloop")), label((Pfx ++ "_hdone")), add_ri(4, 32), jmp(TailLbl)).

%% Widens 4 f32 elements from each input to f64 (vcvtps2pd) and accumulates via vfmadd231pd for exact double precision.
xa_rt_emit_f32dot_avx_step_onto(Accreg, Off, Acc) ->
    xa_asm(Acc, vcvtps2pd_ym(4, 7, Off), vcvtps2pd_ym(5, 6, Off), vfmadd231pd_yyy(Accreg, 4, 5)).

%% Emits the widened-to-f64 AVX2+FMA and scalar SSE dot-product loops for packed f32-vec.
xa_rt_emit_f32vec_dot_core_onto(Pfx, IsKern, Acc) ->
    Buf = xa_asm(Acc, cmp_ri(8, 32)),
    Buf_1 = xa_asm(Buf, jcc("b", (Pfx ++ "_sse"))),
    Buf_2 = xa_asm(Buf_1, mov_rrip(0, "rt_has_avx2_fma")),
    Buf_3 = xa_asm(Buf_2, cmp_ri(0, 0)),
    Buf_4 = xa_asm(Buf_3, jcc("e", (Pfx ++ "_sse"))),
    Buf_5 = xa_rt_emit_ymm_zero4_onto(Buf_4),
    Buf_6 = xa_asm(Buf_5, mov_rr(10, 8)),
    Buf_7 = xa_asm(Buf_6, and_ri(10, -64)),
    Buf_8 = xa_asm(Buf_7, mov_rr(11, 7)),
    Buf_9 = xa_asm(Buf_8, add_rr(11, 10)),
    Buf_10 = xa_asm(Buf_9, label((Pfx ++ "_avx128"))),
    Buf_11 = xa_asm(Buf_10, cmp_rr(7, 11)),
    Buf_12 = xa_asm(Buf_11, jcc("ae", (Pfx ++ "_red4"))),
    Buf_13 = xa_rt_emit_f32dot_avx_step_onto(0, 0, Buf_12),
    Buf_14 = xa_rt_emit_f32dot_avx_step_onto(1, 16, Buf_13),
    Buf_15 = xa_rt_emit_f32dot_avx_step_onto(2, 32, Buf_14),
    Buf_16 = xa_rt_emit_f32dot_avx_step_onto(3, 48, Buf_15),
    Buf_17 = xa_asm(Buf_16, add_ri(7, 64)),
    Buf_18 = xa_asm(Buf_17, add_ri(6, 64)),
    Buf_19 = xa_asm(Buf_18, jmp((Pfx ++ "_avx128"))),
    Buf_20 = xa_asm(Buf_19, label((Pfx ++ "_red4"))),
    Buf_21 = xa_asm(Buf_20, vaddpd_yyy(0, 0, 1)),
    Buf_22 = xa_asm(Buf_21, vaddpd_yyy(2, 2, 3)),
    Buf_23 = xa_asm(Buf_22, vaddpd_yyy(0, 0, 2)),
    Buf_24 = xa_asm(Buf_23, label((Pfx ++ "_avx32"))),
    Buf_25 = xa_asm(Buf_24, lea_rm(10, 7, 16)),
    Buf_26 = xa_asm(Buf_25, cmp_rr(10, 9)),
    Buf_27 = xa_asm(Buf_26, jcc("a", (Pfx ++ "_hsum"))),
    Buf_28 = xa_rt_emit_f32dot_avx_step_onto(0, 0, Buf_27),
    Buf_29 = xa_asm(Buf_28, add_ri(7, 16)),
    Buf_30 = xa_asm(Buf_29, add_ri(6, 16)),
    Buf_31 = xa_asm(Buf_30, jmp((Pfx ++ "_avx32"))),
    Buf_32 = xa_rt_emit_ymm0_f64_hsum_onto(Pfx, (Pfx ++ "_tail"), Buf_31),
    Buf_33 = xa_asm(Buf_32, label((Pfx ++ "_sse"))),
    Buf_34 = xa_asm(Buf_33, xor_rr(0, 0)),
    Buf_35 = xa_asm(Buf_34, movq_xr(0, 0)),
    Buf_36 = xa_asm(Buf_35, label((Pfx ++ "_tail"))),
    Buf_37 = xa_asm(Buf_36, cmp_rr(7, 9)),
    Buf_38 = xa_asm(Buf_37, jcc("ae", (Pfx ++ "_box"))),
    Buf_39 = xa_asm(Buf_38, movss_xm(4, 7, 0)),
    Buf_40 = xa_asm(Buf_39, cvtss2sd_xx(4, 4)),
    Buf_41 = xa_asm(Buf_40, movss_xm(5, 6, 0)),
    Buf_42 = xa_asm(Buf_41, cvtss2sd_xx(5, 5)),
    Buf_43 = xa_asm(Buf_42, mulsd_xx(4, 5)),
    Buf_44 = xa_asm(Buf_43, addsd_xx(0, 4)),
    Buf_45 = xa_asm(Buf_44, add_ri(7, 4)),
    Buf_46 = xa_asm(Buf_45, add_ri(6, 4)),
    Buf_47 = xa_asm(Buf_46, jmp((Pfx ++ "_tail"))),
    Buf_48 = xa_asm(Buf_47, label((Pfx ++ "_box"))),
    case al_truthy(IsKern) of
        true ->
            Buf2 = xa_asm(Buf_48, movsd_mx(1, 0, 0)),
            xa_asm(Buf2, ret());
        false -> xa_asm(Buf_48, jmp("rt_f64_box"))
    end.

%% Emits rt_b_f32_vec_dot with length checks, fuel, deterministic 4-way parallel reduction (>=128 KiB), and worker kernel.
xa_rt_emit_f32vec_dot_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f32_vec_dot"), xa_rt_emit_pvec_chk5_onto(7, 88, "rt_prim_oob"), xa_rt_emit_pvec_chk5_onto(6, 88, "rt_prim_oob"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), cmp_rr(8, 9), jcc("ne", "rt_prim_oob"), xa_rt_emit_simd_fuel_onto(8, 10, "rt_f32d_fok"), lea_rm(7, 7, 11), lea_rm(6, 6, 11), shl_ri(8, 2), cmp_ri(8, 131072), jcc("ae", "rt_f32d_par"), mov_rr(9, 7), add_rr(9, 8), xa_rt_emit_f32vec_dot_core_onto("rt_f32d", nil), label("rt_f32d_par"), xa_rt_emit_par_run4_det_onto("rt_f32d_parkern", "rt_f32d_pfb", "rt_f32d_pdone"), xa_rt_emit_par_fp_combine4_onto(true), label("rt_f32d_parkern"), xa_rt_emit_par_red_setup_onto(true, nil, "rt_f32dk_last", "rt_f32dk_go"), xa_rt_emit_f32vec_dot_core_onto("rt_f32dk", true)).

%% Widens 4 f32 elements to f64 (vcvtps2pd) and adds them into a YMM double-precision accumulator.
xa_rt_emit_f32sum_avx_step_onto(Accreg, Off, Acc) ->
    Buf = xa_asm(Acc, vcvtps2pd_ym(4, 7, Off)),
    xa_asm(Buf, vaddpd_yyy(Accreg, Accreg, 4)).

%% Emits the widened-to-f64 AVX2 and scalar SSE summation loops for packed f32-vec.
xa_rt_emit_f32vec_sum_core_onto(Pfx, IsKern, Acc) ->
    Buf = xa_asm(Acc, cmp_ri(8, 32)),
    Buf_1 = xa_asm(Buf, jcc("b", (Pfx ++ "_sse"))),
    Buf_2 = xa_asm(Buf_1, mov_rrip(0, "rt_has_avx2_fma")),
    Buf_3 = xa_asm(Buf_2, cmp_ri(0, 0)),
    Buf_4 = xa_asm(Buf_3, jcc("e", (Pfx ++ "_sse"))),
    Buf_5 = xa_rt_emit_ymm_zero4_onto(Buf_4),
    Buf_6 = xa_asm(Buf_5, mov_rr(10, 8)),
    Buf_7 = xa_asm(Buf_6, and_ri(10, -64)),
    Buf_8 = xa_asm(Buf_7, mov_rr(11, 7)),
    Buf_9 = xa_asm(Buf_8, add_rr(11, 10)),
    Buf_10 = xa_asm(Buf_9, label((Pfx ++ "_avx128"))),
    Buf_11 = xa_asm(Buf_10, cmp_rr(7, 11)),
    Buf_12 = xa_asm(Buf_11, jcc("ae", (Pfx ++ "_red4"))),
    Buf_13 = xa_rt_emit_f32sum_avx_step_onto(0, 0, Buf_12),
    Buf_14 = xa_rt_emit_f32sum_avx_step_onto(1, 16, Buf_13),
    Buf_15 = xa_rt_emit_f32sum_avx_step_onto(2, 32, Buf_14),
    Buf_16 = xa_rt_emit_f32sum_avx_step_onto(3, 48, Buf_15),
    Buf_17 = xa_asm(Buf_16, add_ri(7, 64)),
    Buf_18 = xa_asm(Buf_17, jmp((Pfx ++ "_avx128"))),
    Buf_19 = xa_asm(Buf_18, label((Pfx ++ "_red4"))),
    Buf_20 = xa_asm(Buf_19, vaddpd_yyy(0, 0, 1)),
    Buf_21 = xa_asm(Buf_20, vaddpd_yyy(2, 2, 3)),
    Buf_22 = xa_asm(Buf_21, vaddpd_yyy(0, 0, 2)),
    Buf_23 = xa_asm(Buf_22, label((Pfx ++ "_avx32"))),
    Buf_24 = xa_asm(Buf_23, lea_rm(10, 7, 16)),
    Buf_25 = xa_asm(Buf_24, cmp_rr(10, 9)),
    Buf_26 = xa_asm(Buf_25, jcc("a", (Pfx ++ "_hsum"))),
    Buf_27 = xa_rt_emit_f32sum_avx_step_onto(0, 0, Buf_26),
    Buf_28 = xa_asm(Buf_27, add_ri(7, 16)),
    Buf_29 = xa_asm(Buf_28, jmp((Pfx ++ "_avx32"))),
    Buf_30 = xa_rt_emit_ymm0_f64_hsum_onto(Pfx, (Pfx ++ "_tail"), Buf_29),
    Buf_31 = xa_asm(Buf_30, label((Pfx ++ "_sse"))),
    Buf_32 = xa_asm(Buf_31, xor_rr(0, 0)),
    Buf_33 = xa_asm(Buf_32, movq_xr(0, 0)),
    Buf_34 = xa_asm(Buf_33, label((Pfx ++ "_tail"))),
    Buf_35 = xa_asm(Buf_34, cmp_rr(7, 9)),
    Buf_36 = xa_asm(Buf_35, jcc("ae", (Pfx ++ "_box"))),
    Buf_37 = xa_asm(Buf_36, movss_xm(4, 7, 0)),
    Buf_38 = xa_asm(Buf_37, cvtss2sd_xx(4, 4)),
    Buf_39 = xa_asm(Buf_38, addsd_xx(0, 4)),
    Buf_40 = xa_asm(Buf_39, add_ri(7, 4)),
    Buf_41 = xa_asm(Buf_40, jmp((Pfx ++ "_tail"))),
    Buf_42 = xa_asm(Buf_41, label((Pfx ++ "_box"))),
    case al_truthy(IsKern) of
        true ->
            Buf2 = xa_asm(Buf_42, movsd_mx(1, 0, 0)),
            xa_asm(Buf2, ret());
        false -> xa_asm(Buf_42, jmp("rt_f64_box"))
    end.

%% Emits rt_b_f32_vec_sum with fuel charging, deterministic 4-way parallel reduction (>=128 KiB), and worker kernel.
xa_rt_emit_f32vec_sum_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f32_vec_sum"), xa_rt_emit_pvec_chk5_onto(7, 88, "rt_prim_oob"), mov_rm(8, 7, 3), xa_rt_emit_simd_fuel_onto(8, 10, "rt_f32s_fok"), lea_rm(7, 7, 11), shl_ri(8, 2), cmp_ri(8, 131072), jcc("ae", "rt_f32s_par"), mov_rr(9, 7), add_rr(9, 8), xa_rt_emit_f32vec_sum_core_onto("rt_f32s", nil), label("rt_f32s_par"), xa_rt_emit_par_run4_det_onto("rt_f32s_parkern", "rt_f32s_pfb", "rt_f32s_pdone"), xa_rt_emit_par_fp_combine4_onto(true), label("rt_f32s_parkern"), xa_rt_emit_par_red_setup_onto(nil, nil, "rt_f32sk_last", "rt_f32sk_go"), xa_rt_emit_f32vec_sum_core_onto("rt_f32sk", true)).

%% Emits an exact signed 128-bit (rax:r11) multiply-accumulate loop for i32-vec-dot so large dot products never overflow.
xa_rt_emit_i32vec_dot_core_onto(Pfx, IsKern, Acc) ->
    Buf = xa_asm(Acc, xor_rr(0, 0)),
    Buf_1 = xa_asm(Buf, xor_rr(11, 11)),
    Buf_2 = xa_asm(Buf_1, mov_ri(1, 0)),
    Buf_3 = xa_asm(Buf_2, label((Pfx ++ "_tloop"))),
    Buf_4 = xa_asm(Buf_3, cmp_rr(7, 9)),
    Buf_5 = xa_asm(Buf_4, jcc("ae", (Pfx ++ "_done"))),
    Buf_6 = xa_asm(Buf_5, movsxd_rx32(2, 7, 1)),
    Buf_7 = xa_asm(Buf_6, movsxd_rx32(10, 6, 1)),
    Buf_8 = xa_asm(Buf_7, imul_rr(2, 10)),
    Buf_9 = xa_asm(Buf_8, mov_rr(10, 2)),
    Buf_10 = xa_asm(Buf_9, sar_ri(10, 63)),
    Buf_11 = xa_asm(Buf_10, add_rr(0, 2)),
    Buf_12 = xa_asm(Buf_11, adc_rr(11, 10)),
    Buf_13 = xa_asm(Buf_12, add_ri(7, 4)),
    Buf_14 = xa_asm(Buf_13, add_ri(6, 4)),
    Buf_15 = xa_asm(Buf_14, jmp((Pfx ++ "_tloop"))),
    case al_truthy(IsKern) of
        true -> xa_asm(Buf_15, label((Pfx ++ "_done")), pop(1), mov_mr(1, 0, 0), mov_mr(1, 8, 11), ret());
        false -> Buf_15
    end.

%% Emits the 4-way parallel dispatcher, 128-bit partial-sum combiner, and worker kernel for i32-vec-dot.
xa_rt_emit_i32vec_dot_par_onto(Acc) ->
    xa_asm(Acc, label("rt_i32d_par"), xa_rt_pro_with(3, 96), mov_mr(5, -128, 7), mov_mr(5, -120, 6), mov_mr(5, -112, 8), xa_rt_emit_par_call4_onto("rt_i32d_parkern", "rt_i32d_pdone", -128), xor_rr(14, 14), lea_rm(15, 5, -128), label("rt_i32d_pfb"), mov_rr(7, 15), mov_rr(6, 14), mov_ri(2, 4), call("rt_i32d_parkern"), add_ri(14, 1), cmp_ri(14, 4), jcc("b", "rt_i32d_pfb"), label("rt_i32d_pdone"), mov_rm(0, 5, -96), mov_rm(11, 5, -88), mov_rm(2, 5, -80), mov_rm(10, 5, -72), add_rr(0, 2), adc_rr(11, 10), mov_rm(2, 5, -64), mov_rm(10, 5, -56), add_rr(0, 2), adc_rr(11, 10), mov_rm(2, 5, -48), mov_rm(10, 5, -40), add_rr(0, 2), adc_rr(11, 10), fun xa_rt_emit_frame_teardown_onto/1, jmp("rt_i32d_done"), label("rt_i32d_parkern"), xa_rt_emit_par_chunk_bounds_onto("rt_i32dk_last", "rt_i32dk_go", 16), lea_rm(1, 7, 32), shl_ri(6, 4), add_rr(1, 6), push(1), mov_rm(6, 7, 8), add_rr(6, 8), mov_rm(7, 7, 0), add_rr(9, 7), add_rr(7, 8), xa_rt_emit_i32vec_dot_core_onto("rt_i32dk", true)).

%% Emits rt_b_i32_vec_dot returning a fixnum/i64 or exact 2..4-limb BigInt when the 128-bit accumulator exceeds i64.
xa_rt_emit_i32vec_dot_onto(Acc) ->
    xa_asm(Acc, label("rt_b_i32_vec_dot"), xa_rt_emit_pvec_chk5_onto(7, 184, "rt_prim_oob"), xa_rt_emit_pvec_chk5_onto(6, 184, "rt_prim_oob"), mov_rm(8, 7, 3), mov_rm(9, 6, 3), cmp_rr(8, 9), jcc("ne", "rt_prim_oob"), xa_rt_emit_simd_fuel_onto(8, 10, "rt_i32d_fok"), lea_rm(7, 7, 11), lea_rm(6, 6, 11), shl_ri(8, 2), cmp_ri(8, 131072), jcc("ae", "rt_i32d_par"), mov_rr(9, 7), add_rr(9, 8), xa_rt_emit_i32vec_dot_core_onto("rt_i32d", nil), label("rt_i32d_done"), mov_rr(2, 0), sar_ri(2, 63), cmp_rr(2, 11), jcc("ne", "rt_i32d_big"), mov_rr(7, 0), jmp("rt_i64_to_val"), label("rt_i32d_big"), xa_rt_pro_with(3, 16), mov_ri(6, 1), cmp_ri(11, 0), jcc("ge", "rt_i32d_mag"), not_r(11), not_r(0), mov_ri(2, 0), add_ri(0, 1), adc_rr(11, 2), mov_ri(6, -1), label("rt_i32d_mag"), mov_mr(5, -40, 0), mov_mr(5, -48, 11), mov_ri(7, 2), cmp_ri(11, 0), jcc("e", "rt_i32d_nl"), mov_ri(7, 3), shr_ri(11, 32), cmp_ri(11, 0), jcc("e", "rt_i32d_nl"), mov_ri(7, 4), label("rt_i32d_nl"), call("rt_alloc_big"), lea_rm(8, 0, 18), mov_rm(1, 5, -40), mov_rm(10, 5, -48), mov_ri(2, 0), mov_xr32(8, 2, 1), shr_ri(1, 32), mov_ri(2, 1), mov_xr32(8, 2, 1), cmp_ri(10, 0), jcc("e", "rt_i32d_ret"), mov_ri(2, 2), mov_xr32(8, 2, 10), shr_ri(10, 32), cmp_ri(10, 0), jcc("e", "rt_i32d_ret"), mov_ri(2, 3), mov_xr32(8, 2, 10), label("rt_i32d_ret"), 'xa-rt-epi-onto', fun xa_rt_emit_i32vec_dot_par_onto/1).

%% Emits the 4x-unrolled sign-extending i64 accumulator loop for i32-vec-sum.
xa_rt_emit_i32vec_sum_core_onto(Pfx, IsKern, Acc) ->
    Buf = xa_asm(Acc, xor_rr(9, 9)),
    Buf_1 = xa_asm(Buf, mov_ri(1, 0)),
    Buf_2 = xa_asm(Buf_1, mov_ri(2, 1)),
    Buf_3 = xa_asm(Buf_2, mov_ri(10, 2)),
    Buf_4 = xa_asm(Buf_3, mov_ri(11, 3)),
    Buf_5 = xa_asm(Buf_4, label((Pfx ++ "_loop4"))),
    Buf_6 = xa_asm(Buf_5, cmp_ri(8, 4)),
    Buf_7 = xa_asm(Buf_6, jcc("b", (Pfx ++ "_tail"))),
    Buf_8 = xa_asm(Buf_7, movsxd_rx32(0, 7, 1)),
    Buf_9 = xa_asm(Buf_8, add_rr(9, 0)),
    Buf_10 = xa_asm(Buf_9, movsxd_rx32(0, 7, 2)),
    Buf_11 = xa_asm(Buf_10, add_rr(9, 0)),
    Buf_12 = xa_asm(Buf_11, movsxd_rx32(0, 7, 10)),
    Buf_13 = xa_asm(Buf_12, add_rr(9, 0)),
    Buf_14 = xa_asm(Buf_13, movsxd_rx32(0, 7, 11)),
    Buf_15 = xa_asm(Buf_14, add_rr(9, 0)),
    Buf_16 = xa_asm(Buf_15, add_ri(7, 16)),
    Buf_17 = xa_asm(Buf_16, sub_ri(8, 4)),
    Buf_18 = xa_asm(Buf_17, jmp((Pfx ++ "_loop4"))),
    Buf_19 = xa_asm(Buf_18, label((Pfx ++ "_tail"))),
    Buf_20 = xa_asm(Buf_19, cmp_ri(8, 0)),
    Buf_21 = xa_asm(Buf_20, jcc("e", (Pfx ++ "_done"))),
    Buf_22 = xa_asm(Buf_21, movsxd_rx32(0, 7, 1)),
    Buf_23 = xa_asm(Buf_22, add_rr(9, 0)),
    Buf_24 = xa_asm(Buf_23, add_ri(7, 4)),
    Buf_25 = xa_asm(Buf_24, sub_ri(8, 1)),
    Buf_26 = xa_asm(Buf_25, jmp((Pfx ++ "_tail"))),
    Buf_27 = xa_asm(Buf_26, label((Pfx ++ "_done"))),
    case al_truthy(IsKern) of
        true -> xa_asm(Buf_27, pop(1), mov_mr(1, 0, 9), ret());
        false ->
            Buf2 = xa_asm(Buf_27, mov_rr(7, 9)),
            xa_asm(Buf2, jmp("rt_i64_to_val"))
    end.

%% Emits rt_b_i32_vec_sum with fuel charging and 4-way parallel reduction above 32,768 elements.
xa_rt_emit_i32vec_sum_onto(Acc) ->
    xa_asm(Acc, label("rt_b_i32_vec_sum"), xa_rt_emit_pvec_chk5_onto(7, 184, "rt_prim_oob"), mov_rm(8, 7, 3), xa_rt_emit_simd_fuel_onto(8, 10, "rt_i32s_fok"), lea_rm(7, 7, 11), cmp_ri(8, 32768), jcc("ae", "rt_i32s_par"), xa_rt_emit_i32vec_sum_core_onto("rt_i32s", nil), label("rt_i32s_par"), shl_ri(8, 2), xa_rt_emit_par_run4_det_onto("rt_i32s_parkern", "rt_i32s_pfb", "rt_i32s_pdone"), xa_rt_emit_par_int_combine4_onto(true), label("rt_i32s_parkern"), xa_rt_emit_par_red_setup_onto(nil, true, "rt_i32sk_last", "rt_i32sk_go"), shr_ri(8, 2), xa_rt_emit_i32vec_sum_core_onto("rt_i32sk", true)).

%% Emits AVX2 32-byte-stride (vpcmpeqb/vpmovmskb) and scalar byte search rt_b_u8_vec_find returning index or -1.
xa_rt_emit_u8vec_find_onto(Acc) ->
    xa_asm(Acc, label("rt_b_u8_vec_find"), xa_rt_emit_pvec_chk5_onto(7, 248, "rt_prim_oob"), push(7), push(2), push(3), mov_rr(7, 6), call("rt_val_to_u8"), pop(3), pop(2), pop(7), mov_rr(11, 0), test_ri(2, 7), jcc("ne", "rt_prim_oob"), sar_ri(2, 3), mov_rm(8, 7, 3), cmp_ri(2, 0), jcc("l", "rt_prim_oob"), cmp_rr(2, 8), jcc("g", "rt_prim_oob"), lea_rm(7, 7, 11), mov_rr(9, 7), add_rr(9, 8), mov_rr(10, 7), add_rr(10, 2), mov_rr(1, 8), sub_rr(1, 2), cmp_ri(1, 0), jcc("le", "rt_u8f_miss"), xa_rt_emit_simd_fuel_onto(1, 2, "rt_u8f_fok"), cmp_ri(1, 32), jcc("b", "rt_u8f_scalar"), mov_rrip(0, "rt_has_avx2_fma"), cmp_ri(0, 0), jcc("e", "rt_u8f_scalar"), movq_xr(1, 11), vpbroadcastb_yx(1, 1), sub_ri(9, 32), label("rt_u8f_avx"), cmp_rr(10, 9), jcc("a", "rt_u8f_avxend"), vmovdqu_ym(0, 10, 0), vpcmpeqb_yyy(0, 0, 1), vpmovmskb_ry(0, 0), cmp_ri(0, 0), jcc("ne", "rt_u8f_avxhit"), add_ri(10, 32), jmp("rt_u8f_avx"), label("rt_u8f_avxhit"), vzeroupper(), bsf_rr(0, 0), add_rr(10, 0), jmp("rt_u8f_hit"), label("rt_u8f_avxend"), vzeroupper(), add_ri(9, 32), label("rt_u8f_scalar"), cmp_rr(10, 9), jcc("ae", "rt_u8f_miss"), movzx_rm8(0, 10, 0), cmp_rr(0, 11), jcc("e", "rt_u8f_hit"), add_ri(10, 1), jmp("rt_u8f_scalar"), label("rt_u8f_hit"), sub_rr(10, 7), mov_rr(0, 10), shl_ri(0, 3), ret(), label("rt_u8f_miss"), mov_ri(0, -8), ret()).

%% Emits the 4x-unrolled zero-extending byte summation loop for u8-vec-sum.
xa_rt_emit_u8vec_sum_core_onto(Pfx, IsKern, Acc) ->
    Buf = xa_asm(Acc, xor_rr(0, 0)),
    Buf_1 = xa_asm(Buf, label((Pfx ++ "_loop4"))),
    Buf_2 = xa_asm(Buf_1, cmp_ri(8, 4)),
    Buf_3 = xa_asm(Buf_2, jcc("b", (Pfx ++ "_tail"))),
    Buf_4 = xa_asm(Buf_3, movzx_rm8(1, 7, 0)),
    Buf_5 = xa_asm(Buf_4, add_rr(0, 1)),
    Buf_6 = xa_asm(Buf_5, movzx_rm8(2, 7, 1)),
    Buf_7 = xa_asm(Buf_6, add_rr(0, 2)),
    Buf_8 = xa_asm(Buf_7, movzx_rm8(9, 7, 2)),
    Buf_9 = xa_asm(Buf_8, add_rr(0, 9)),
    Buf_10 = xa_asm(Buf_9, movzx_rm8(10, 7, 3)),
    Buf_11 = xa_asm(Buf_10, add_rr(0, 10)),
    Buf_12 = xa_asm(Buf_11, add_ri(7, 4)),
    Buf_13 = xa_asm(Buf_12, sub_ri(8, 4)),
    Buf_14 = xa_asm(Buf_13, jmp((Pfx ++ "_loop4"))),
    Buf_15 = xa_asm(Buf_14, label((Pfx ++ "_tail"))),
    Buf_16 = xa_asm(Buf_15, cmp_ri(8, 0)),
    Buf_17 = xa_asm(Buf_16, jcc("e", (Pfx ++ "_done"))),
    Buf_18 = xa_asm(Buf_17, movzx_rm8(1, 7, 0)),
    Buf_19 = xa_asm(Buf_18, add_rr(0, 1)),
    Buf_20 = xa_asm(Buf_19, add_ri(7, 1)),
    Buf_21 = xa_asm(Buf_20, sub_ri(8, 1)),
    Buf_22 = xa_asm(Buf_21, jmp((Pfx ++ "_tail"))),
    Buf_23 = xa_asm(Buf_22, label((Pfx ++ "_done"))),
    case al_truthy(IsKern) of
        true -> xa_asm(Buf_23, pop(1), mov_mr(1, 0, 0), ret());
        false ->
            Buf2 = xa_asm(Buf_23, shl_ri(0, 3)),
            xa_asm(Buf2, ret())
    end.

%% Emits rt_b_u8_vec_sum with fuel charging and 4-way parallel reduction above 131,072 bytes.
xa_rt_emit_u8vec_sum_onto(Acc) ->
    xa_asm(Acc, label("rt_b_u8_vec_sum"), xa_rt_emit_pvec_chk5_onto(7, 248, "rt_prim_oob"), mov_rm(8, 7, 3), xa_rt_emit_simd_fuel_onto(8, 10, "rt_u8s_fok"), lea_rm(7, 7, 11), cmp_ri(8, 131072), jcc("ae", "rt_u8s_par"), xa_rt_emit_u8vec_sum_core_onto("rt_u8s", nil), label("rt_u8s_par"), xa_rt_emit_par_run4_det_onto("rt_u8s_parkern", "rt_u8s_pfb", "rt_u8s_pdone"), xa_rt_emit_par_int_combine4_onto(nil), label("rt_u8s_parkern"), xa_rt_emit_par_red_setup_onto(nil, true, "rt_u8sk_last", "rt_u8sk_go"), xa_rt_emit_u8vec_sum_core_onto("rt_u8sk", true)).

%% Emits all packed f32-vec, i32-vec, and u8-vec primitives (predicates, constructors, ref/set/FBIP, SIMD arithmetic, reductions).
xa_rt_emit_pvec_all_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_pvec_pred_len_onto("rt_b_f32_vecp", "rt_b_f32_vec_len", 88, _Th1),
    _Th3 = xa_rt_emit_pvec_pred_len_onto("rt_b_i32_vecp", "rt_b_i32_vec_len", 184, _Th2),
    _Th4 = xa_rt_emit_pvec_pred_len_onto("rt_b_u8_vecp", "rt_b_u8_vec_len", 248, _Th3),
    _Th5 = xa_rt_emit_pvec_make_onto("rt_b_f32_vec_make", "rt_pvf32m", 88, 134217724, 2, "rt_val_to_f32_bits", _Th4),
    _Th6 = xa_rt_emit_pvec_make_onto("rt_b_i32_vec_make", "rt_pvi32m", 184, 134217724, 2, "rt_val_to_i32", _Th5),
    _Th7 = xa_rt_emit_pvec_make_onto("rt_b_u8_vec_make", "rt_pvu8m", 248, 268435456, 0, "rt_val_to_u8", _Th6),
    _Th8 = xa_rt_emit_pvec_from_list_onto("rt_b_f32_vec_from_list", "rt_pvf32fl", 88, 134217724, 2, "rt_val_to_f32_bits", _Th7),
    _Th9 = xa_rt_emit_pvec_from_list_onto("rt_b_i32_vec_from_list", "rt_pvi32fl", 184, 134217724, 2, "rt_val_to_i32", _Th8),
    _Th10 = xa_rt_emit_pvec_from_list_onto("rt_b_u8_vec_from_list", "rt_pvu8fl", 248, 268435456, 0, "rt_val_to_u8", _Th9),
    _Th11 = xa_rt_emit_pvec_ref_onto("rt_b_f32_vec_ref", "rt_pvf32r", 88, 0, _Th10),
    _Th12 = xa_rt_emit_pvec_ref_onto("rt_b_i32_vec_ref", "rt_pvi32r", 184, 1, _Th11),
    _Th13 = xa_rt_emit_pvec_ref_onto("rt_b_u8_vec_ref", "rt_pvu8r", 248, 2, _Th12),
    _Th14 = xa_rt_emit_pvec_set_onto("rt_b_f32_vec_set", "rt_fbip_f32_vec_set", "rt_pvf32w", 88, 2, "rt_val_to_f32_bits", _Th13),
    _Th15 = xa_rt_emit_pvec_set_onto("rt_b_i32_vec_set", "rt_fbip_i32_vec_set", "rt_pvi32w", 184, 2, "rt_val_to_i32", _Th14),
    _Th16 = xa_rt_emit_pvec_set_onto("rt_b_u8_vec_set", "rt_fbip_u8_vec_set", "rt_pvu8w", 248, 0, "rt_val_to_u8", _Th15),
    _Th17 = xa_rt_emit_pvec_add32_onto("rt_b_f32_vec_add", "rt_f32add", 88, "vmovups-ym", "vaddps-yyy", "vmovups-my", true, _Th16),
    _Th18 = xa_rt_emit_pvec_add32_onto("rt_b_i32_vec_add", "rt_i32add", 184, "vmovdqu-ym", "vpaddd-yyy", "vmovdqu-my", nil, _Th17),
    _Th19 = xa_rt_emit_f32vec_scale_onto(_Th18),
    _Th20 = xa_rt_emit_f32vec_dot_onto(_Th19),
    _Th21 = xa_rt_emit_f32vec_sum_onto(_Th20),
    _Th22 = xa_rt_emit_i32vec_dot_onto(_Th21),
    _Th23 = xa_rt_emit_i32vec_sum_onto(_Th22),
    _Th24 = xa_rt_emit_u8vec_find_onto(_Th23),
    xa_rt_emit_u8vec_sum_onto(_Th24).

%% Dispatches tag-5 subtags 88 (f32-vec), 184 (i32-vec), and 248 (u8-vec) in rax for polymorphic len/at/put.
xa_rt_emit_poly_pvec_r0_onto(L88, L184, L248, Acc) ->
    xa_asm(Acc, cmp_ri(0, 88), jcc("e", L88), cmp_ri(0, 184), jcc("e", L184), cmp_ri(0, 248), jcc("e", L248)).

%% Emits polymorphic rt_b_len supporting nil, strings, lists, vecs, maps, typed vecs, raw structs, and slices.
xa_rt_emit_poly_len_onto(Acc) ->
    xa_asm(Acc, label("rt_b_len"), cmp_ri(7, 7), jcc("ne", "rt_poly_len_chk"), xor_rr(0, 0), ret(), label("rt_poly_len_chk"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_poly_len_pair"), mov_rm(0, 7, 6), shl_ri(0, 3), ret(), label("rt_poly_len_pair"), cmp_ri(0, 1), jcc("e", "rt_b_length"), cmp_ri(0, 5), jcc("ne", "rt_err_len_bad"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("e", "rt_poly_len_vm"), cmp_ri(0, 168), jcc("e", "rt_poly_len_vm"), cmp_ri(0, 136), jcc("e", "rt_poly_len_vm"), xa_rt_emit_poly_pvec_r0_onto("rt_poly_len_vm", "rt_poly_len_vm", "rt_poly_len_vm"), cmp_ri(0, 56), jcc("e", "rt_poly_len_vm"), cmp_ri(0, 120), jcc("e", "rt_poly_len_f64s"), cmp_ri(0, 152), jcc("e", "rt_poly_len_f64s"), cmp_ri(0, 200), jcc("ne", "rt_err_len_bad"), mov_rm(0, 7, 19), shl_ri(0, 3), ret(), label("rt_poly_len_f64s"), mov_rm(0, 7, -5), shr_ri(0, 8), sub_ri(0, 8), ret(), label("rt_poly_len_vm"), mov_rm(0, 7, 3), shl_ri(0, 3), ret()).

%% Emits polymorphic rt_b_at (indexing strings/lists/vecs/typed vecs/slices) and rt_b_put (updating vecs/typed vecs/maps).
xa_rt_emit_poly_at_put_onto(Acc) ->
    xa_asm(Acc, label("rt_b_at"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_poly_at_non5"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("e", "rt_b_vec_ref"), cmp_ri(0, 120), jcc("e", "rt_b_vec_ref"), cmp_ri(0, 152), jcc("e", "rt_b_vec_ref"), cmp_ri(0, 136), jcc("e", "rt_b_i64_vec_ref"), xa_rt_emit_poly_pvec_r0_onto("rt_b_f32_vec_ref", "rt_b_i32_vec_ref", "rt_b_u8_vec_ref"), cmp_ri(0, 56), jcc("e", "rt_b_f64_vec_ref"), cmp_ri(0, 200), jcc("e", "rt_b_slice_ref"), jmp("rt_err_at_bad"), label("rt_poly_at_non5"), cmp_ri(0, 2), jcc("e", "rt_b_char_code_at"), cmp_ri(0, 1), jcc("e", "rt_poly_at_list"), cmp_ri(7, 7), jcc("ne", "rt_err_at_bad"), label("rt_poly_at_list"), mov_rr(0, 7), mov_rr(7, 6), mov_rr(6, 0), jmp("rt_b_nth"), label("rt_b_put"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_put_bad"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 168), jcc("e", "rt_b_map_put"), cmp_ri(0, 104), jcc("e", "rt_b_vec_set"), cmp_ri(0, 120), jcc("e", "rt_b_vec_set"), cmp_ri(0, 152), jcc("e", "rt_b_vec_set"), cmp_ri(0, 136), jcc("e", "rt_b_i64_vec_set"), xa_rt_emit_poly_pvec_r0_onto("rt_b_f32_vec_set", "rt_b_i32_vec_set", "rt_b_u8_vec_set"), cmp_ri(0, 56), jcc("e", "rt_b_f64_vec_set"), jmp("rt_err_put_bad")).

%% Emits polymorphic coercion builtins rt_b_str, rt_b_sym, and rt_b_int dispatching by runtime value tag.
xa_rt_emit_poly_conv_onto(Acc) ->
    xa_asm(Acc, label("rt_b_str"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_poly_str_chk"), mov_rr(0, 7), ret(), label("rt_poly_str_chk"), cmp_ri(0, 0), jcc("e", "rt_b_number_to_string"), cmp_ri(0, 6), jcc("e", "rt_b_number_to_string"), cmp_ri(0, 3), jcc("e", "rt_b_symbol_to_string"), cmp_ri(0, 5), jcc("ne", "rt_b_format_sexp"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("e", "rt_b_slice_to_string"), cmp_ri(0, 216), jcc("e", "rt_b_f64_to_str"), jmp("rt_b_format_sexp"), label("rt_b_sym"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 3), jcc("ne", "rt_poly_sym_chk"), mov_rr(0, 7), ret(), label("rt_poly_sym_chk"), cmp_ri(0, 2), jcc("e", "rt_b_string_to_symbol"), cmp_ri(0, 5), jcc("ne", "rt_err_sym_bad"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("e", "rt_b_slice_to_symbol"), jmp("rt_err_sym_bad"), label("rt_b_int"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 0), jcc("e", "rt_poly_int_id"), cmp_ri(0, 6), jcc("e", "rt_poly_int_id"), cmp_ri(0, 2), jcc("e", "rt_b_string_to_number"), cmp_ri(0, 5), jcc("ne", "rt_err_int_bad"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 216), jcc("e", "rt_b_f64_to_int"), jmp("rt_err_int_bad"), label("rt_poly_int_id"), mov_rr(0, 7), ret()).

%% Emits the polymorphic collection and conversion builtins (len, at, put, str, sym, int).
xa_rt_emit_poly_ops_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_poly_len_onto(_Th1),
    _Th3 = xa_rt_emit_poly_at_put_onto(_Th2),
    xa_rt_emit_poly_conv_onto(_Th3).

%% Top-level code emitter aggregating all primitive runtime groups (pairs, lists, closures, vecs, maps, bytes, slices, SIMD vecs, poly, rtfix).
xa_rt_emit_prims_all_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_pairs_preds_onto(_Th1),
    _Th3 = xa_rt_emit_list_ops_onto(_Th2),
    _Th4 = xa_rt_emit_closures_apply_onto(_Th3),
    _Th5 = xa_rt_emit_vec_ops_onto(_Th4),
    _Th6 = xa_rt_emit_map_ops_onto(_Th5),
    _Th7 = xa_rt_emit_bytes_ops_onto(_Th6),
    _Th8 = xa_rt_emit_sse_scan_ops_onto(_Th7),
    _Th9 = xa_rt_emit_slice_ops_onto(_Th8),
    _Th10 = xa_rt_emit_f64vec_ops_onto(_Th9),
    _Th11 = xa_rt_emit_f64vec_extra_onto(_Th10),
    _Th12 = xa_rt_emit_i64vec_ops_onto(_Th11),
    _Th13 = xa_rt_emit_pvec_all_onto(_Th12),
    _Th14 = xa_rt_emit_poly_ops_onto(_Th13),
    xa_rt_emit_rtfix_onto(_Th14).

%% Emits the entire legacy x86-64 runtime code section across GC/IO, primitives, actors/sandbox, and numerics.
xa_rt_emit_all_code_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_gcio_all_onto(_Th1),
    _Th3 = xa_rt_emit_prims_all_onto(_Th2),
    _Th4 = xa_rt_emit_actors_all_onto(_Th3),
    xa_rt_emit_num_all_onto(_Th4).

%% Stage-0 membership helper used when packing static 256-byte scanner lookup tables into 64-bit qwords.
xa_rt_lut_has_p(B, Vals) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> nil;
        false -> case (B =:= al_car(Vals)) of
            true -> true;
            false -> xa_rt_lut_has_p(B, al_cdr(Vals))
        end
    end.

%% Packs 8 consecutive byte-table 0/1 flags into one little-endian 64-bit qword.
xa_rt_lut_quad_loop(Base, K, Acc, Vals) ->
    case (K < 0) of
        true -> Acc;
        false ->
            Bit = case al_truthy(xa_rt_lut_has_p((Base + K), Vals)) of
                true -> 1;
                false -> 0
            end,
            xa_rt_lut_quad_loop(Base, (K - 1), ((Acc * 256) + Bit), Vals)
    end.

%% Emits 32 consecutive qwords (256 bytes) forming a static byte classification table.
xa_rt_emit_lut256_loop(Q, Vals, Acc) ->
    case (Q =:= 32) of
        true -> Acc;
        false ->
            Qv = xa_rt_lut_quad_loop((Q * 8), 7, 0, Vals),
            xa_rt_emit_lut256_loop((Q + 1), Vals, xa_asm(Acc, quad_data(Qv)))
    end.

%% Emits an 8-byte-aligned 256-byte byte-classification LUT at the given label.
xa_rt_emit_lut256_onto(Lbl, Vals, Acc) ->
    xa_asm(Acc, align8(), label(Lbl), xa_rt_emit_lut256_loop(0, Vals)).

%% Emits a 16-byte SSE2 constant repeating a pre-broadcast 8-byte pattern twice.
xa_rt_emit_sse_bcast16_onto(Lbl, Qval, Acc) ->
    xa_asm(Acc, label(Lbl), quad_data(Qval), quad_data(Qval)).

%% Emits static rodata for byte scanners: whitespace/delimiter 256-byte LUTs and 16-byte SSE2 whitespace masks.
xa_rt_emit_prims_data_onto(Acc) ->
    xa_asm(Acc, xa_rt_emit_lut256_onto("rt_lut_ws_256", [9, 10, 13, 32]), xa_rt_emit_lut256_onto("rt_lut_delim_256", [9, 10, 13, 32, 34, 39, 40, 41, 44, 59, 96]), align8(), label("rt_sse_ws_sp"), ascii("                "), xa_rt_emit_sse_bcast16_onto("rt_sse_ws_tab", 651061555542690057), xa_rt_emit_sse_bcast16_onto("rt_sse_ws_nl", 723401728380766730), xa_rt_emit_sse_bcast16_onto("rt_sse_ws_cr", 940422246894996749)).

%% Emits the entire legacy x86-64 runtime rodata section (scalars, scanner LUTs, closures, JIT symtab, net, rtfix, Ryu tables).
xa_rt_emit_all_data_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_data_scalars_onto(_Th1),
    _Th3 = xa_rt_emit_prims_data_onto(_Th2),
    _Th4 = xa_rt_act_emit_iso_rodata_onto(_Th3),
    _Th5 = xa_rt_emit_builtin_clos_onto(_Th4),
    _Th6 = xa_rt_emit_jit_symtab_onto(_Th5),
    _Th7 = xa_rt_act_emit_net_data_onto(_Th6),
    _Th8 = xa_rt_emit_rtfix_data_onto(_Th7),
    xa_rt_emit_ryu_data_onto(_Th8).

%% Emits rich runtime error formatters (TLS message builder, decimal u64, type-name lookup, expectations, and closure export-name scan).
xa_rt_emit_rtfix_fmt_onto(Acc) ->
    xa_asm(Acc, label("rt_ef_cat"), mov_rr(10, 7), mov_rr(7, 6), call("rt_cstr_len"), mov_rr(1, 0), cmp_ri(1, 200), jcc("be", "rt_efc_ok"), mov_ri(1, 200), label("rt_efc_ok"), mov_rr(7, 10), rep_movsb(), ret(), label("rt_ef_u64"), mov_rr(0, 6), mov_rgs(10, 0), add_ri(10, 2048), mov_rr(11, 10), label("rt_efu_loop"), mov_ri(2, 0), mov_ri(1, 10), div_r(1), add_ri(2, 48), sub_ri(10, 1), mov_mr8(10, 0, 2), cmp_ri(0, 0), jcc("ne", "rt_efu_loop"), mov_rr(1, 11), sub_rr(1, 10), mov_rr(6, 10), rep_movsb(), ret(), label("rt_ef_type"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 0), jcc("e", "rt_eft_int"), cmp_ri(0, 6), jcc("e", "rt_eft_int"), cmp_ri(0, 1), jcc("e", "rt_eft_pair"), cmp_ri(0, 2), jcc("e", "rt_eft_str"), cmp_ri(0, 3), jcc("e", "rt_eft_sym"), cmp_ri(0, 4), jcc("e", "rt_eft_fn"), cmp_ri(0, 5), jcc("e", "rt_eft_box"), lea_rip(6, "rt_tn_nil"), jmp("rt_ef_cat"), label("rt_eft_int"), lea_rip(6, "rt_tn_int"), jmp("rt_ef_cat"), label("rt_eft_pair"), lea_rip(6, "rt_tn_pair"), jmp("rt_ef_cat"), label("rt_eft_str"), lea_rip(6, "rt_tn_str"), jmp("rt_ef_cat"), label("rt_eft_sym"), lea_rip(6, "rt_tn_sym"), jmp("rt_ef_cat"), label("rt_eft_fn"), lea_rip(6, "rt_tn_fn"), jmp("rt_ef_cat"), label("rt_eft_box"), mov_rm(0, 6, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("e", "rt_eft_vec"), cmp_ri(0, 88), jcc("e", "rt_eft_f32v"), cmp_ri(0, 136), jcc("e", "rt_eft_i64v"), cmp_ri(0, 168), jcc("e", "rt_eft_map"), cmp_ri(0, 184), jcc("e", "rt_eft_i32v"), cmp_ri(0, 200), jcc("e", "rt_eft_slice"), cmp_ri(0, 216), jcc("e", "rt_eft_f64"), cmp_ri(0, 248), jcc("e", "rt_eft_u8v"), cmp_ri(0, 56), jcc("e", "rt_eft_f64v"), cmp_ri(0, 72), jcc("e", "rt_eft_pid"), cmp_ri(0, 120), jcc("e", "rt_eft_struct"), cmp_ri(0, 152), jcc("e", "rt_eft_struct"), lea_rip(6, "rt_tn_obj"), jmp("rt_ef_cat"), label("rt_eft_vec"), lea_rip(6, "rt_tn_vec"), jmp("rt_ef_cat"), label("rt_eft_f32v"), lea_rip(6, "rt_tn_f32v"), jmp("rt_ef_cat"), label("rt_eft_i64v"), lea_rip(6, "rt_tn_i64v"), jmp("rt_ef_cat"), label("rt_eft_map"), lea_rip(6, "rt_tn_map"), jmp("rt_ef_cat"), label("rt_eft_i32v"), lea_rip(6, "rt_tn_i32v"), jmp("rt_ef_cat"), label("rt_eft_slice"), lea_rip(6, "rt_tn_slice"), jmp("rt_ef_cat"), label("rt_eft_f64"), lea_rip(6, "rt_tn_f64"), jmp("rt_ef_cat"), label("rt_eft_u8v"), lea_rip(6, "rt_tn_u8v"), jmp("rt_ef_cat"), label("rt_eft_f64v"), lea_rip(6, "rt_tn_f64v"), jmp("rt_ef_cat"), label("rt_eft_pid"), lea_rip(6, "rt_tn_pid"), jmp("rt_ef_cat"), label("rt_eft_struct"), lea_rip(6, "rt_tn_struct"), jmp("rt_ef_cat"), label("rt_ef_fin"), mov_ri(0, 10), mov_mr8(7, 0, 0), mov_ri(0, 0), mov_mr8(7, 1, 0), xa_rt_ef_buf(7), jmp("rt_fatal"), label("rt_err_expects"), mov_rr(9, 6), mov_rr(6, 7), xa_rt_ef_buf(7), call("rt_ef_cat"), mov_rr(6, 9), call("rt_ef_type"), jmp("rt_ef_fin"), label("rt_err_vec_size"), mov_rr(9, 6), xa_rt_ef_buf(7), lea_rip(6, "rt_efs_vsz1"), call("rt_ef_cat"), mov_rr(6, 9), call("rt_ef_u64"), lea_rip(6, "rt_efs_vsz2"), call("rt_ef_cat"), jmp("rt_ef_fin"), label("rt_err_vsz_i64"), mov_ri(6, 33554432), jmp("rt_err_vec_size"), fun xa_rt_emit_i64raw_ovf_onto/1, label("rt_err_i64_val"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 6), jcc("ne", "rt_ei64_gen"), lea_rip(7, "rt_efs_i64ovf"), jmp("rt_fatal"), label("rt_ei64_gen"), lea_rip(7, "rt_efs_i64ty"), jmp("rt_err_expects"), label("rt_err_f64_val"), lea_rip(7, "rt_efs_f64"), jmp("rt_err_expects"), label("rt_err_f64v_val"), lea_rip(7, "rt_efs_f64v"), jmp("rt_err_expects"), label("rt_err_len_bad"), mov_rr(6, 7), lea_rip(7, "rt_efs_len"), jmp("rt_err_expects"), label("rt_err_at_bad"), mov_rr(6, 7), lea_rip(7, "rt_efs_at"), jmp("rt_err_expects"), label("rt_err_put_bad"), mov_rr(6, 7), lea_rip(7, "rt_efs_put"), jmp("rt_err_expects"), label("rt_err_int_bad"), mov_rr(6, 7), lea_rip(7, "rt_efs_int"), jmp("rt_err_expects"), label("rt_err_sym_bad"), mov_rr(6, 7), lea_rip(7, "rt_efs_sym"), jmp("rt_err_expects"), label("rt_err_vref_bad"), mov_rr(6, 7), lea_rip(7, "rt_efs_vref"), jmp("rt_err_expects"), label("rt_err_vset_bad"), mov_rr(6, 7), lea_rip(7, "rt_efs_vset"), jmp("rt_err_expects"), label("rt_err_nojit"), lea_rip(7, "rt_efs_nojit"), jmp("rt_fatal"), label("rt_err_str_big"), lea_rip(7, "rt_efs_strbig"), jmp("rt_fatal"), label("rt_apb_notlist"), lea_rip(7, "rt_efs_aplist"), jmp("rt_err_expects"), label("rt_al_notlist"), mov_rr(6, 9), jmp("rt_apb_notlist"), label("rt_ap_notlist"), mov_rr(6, 2), jmp("rt_apb_notlist"), label("rt_ap_pfx_lim"), mov_rm(7, 5, -40), jmp("rt_err_apply_limit"), label("rt_clo_name"), mov_ri(10, 0), lea_rip(8, "xa_exports_table"), label("rt_cn_scan"), mov_rm(0, 8, 0), cmp_ri(0, 0), jcc("e", "rt_cn_miss"), mov_rm(9, 8, 8), add_ri(9, 4), cmp_rr(9, 7), jcc("e", "rt_cn_hit"), add_ri(8, 24), jmp("rt_cn_scan"), label("rt_cn_miss"), cmp_ri(10, 0), jcc("ne", "rt_cn_none"), mov_ri(10, 1), mov_rgs(8, 296), cmp_ri(8, 0), jcc("ne", "rt_cn_scan"), label("rt_cn_none"), mov_ri(0, 0), label("rt_cn_hit"), ret()).

%% Emits human-readable arity mismatch and >1030-arg apply-limit diagnostic formatters using TLS scratch slots.
xa_rt_emit_rtfix_arity_onto(Acc) ->
    xa_asm(Acc, label("rt_ef_arity_clo"), xa_rt_ef_st(2, 6), xa_rt_ef_st(3, 2), xa_rt_ef_st(1, 1), call("rt_clo_name"), xa_rt_ef_st(0, 0), jmp("rt_ef_arity_msg"), label("rt_ef_arity_nm"), xa_rt_ef_st(2, 6), xa_rt_ef_st(3, 2), xa_rt_ef_st(1, 1), xa_rt_ef_st(0, 7), label("rt_ef_arity_msg"), xa_rt_ef_buf(7), lea_rip(6, "rt_efs_arpfx"), call("rt_ef_cat"), xa_rt_ef_ld(6, 0), cmp_ri(6, 0), jcc("ne", "rt_efa_nm"), lea_rip(6, "rt_efs_fn"), label("rt_efa_nm"), call("rt_ef_cat"), lea_rip(6, "rt_efs_expects"), call("rt_ef_cat"), xa_rt_ef_ld(0, 1), cmp_ri(0, 0), jcc("e", "rt_efa_exact"), lea_rip(6, "rt_efs_atleast"), call("rt_ef_cat"), label("rt_efa_exact"), xa_rt_ef_ld(6, 2), call("rt_ef_u64"), lea_rip(6, "rt_efs_arg"), call("rt_ef_cat"), xa_rt_ef_ld(0, 2), cmp_ri(0, 1), jcc("e", "rt_efa_sing"), lea_rip(6, "rt_efs_s"), call("rt_ef_cat"), label("rt_efa_sing"), lea_rip(6, "rt_efs_got"), call("rt_ef_cat"), xa_rt_ef_ld(6, 3), call("rt_ef_u64"), jmp("rt_ef_fin"), label("rt_err_arity_clo"), mov_rr(2, 6), mov_rr(6, 0), mov_ri(1, 0), jmp("rt_ef_arity_clo"), label("rt_err_funcall_few"), mov_rr(2, 7), mov_ri(6, 1), mov_ri(1, 1), lea_rip(7, "rt_efs_n_funcall"), jmp("rt_ef_arity_nm"), label("rt_err_apply_few"), mov_rr(2, 7), mov_ri(6, 2), mov_ri(1, 1), lea_rip(7, "rt_efs_n_apply"), jmp("rt_ef_arity_nm"), label("rt_err_apply_limit"), call("rt_clo_name"), mov_rr(9, 0), xa_rt_ef_buf(7), lea_rip(6, "rt_efs_aplim1"), call("rt_ef_cat"), mov_rr(6, 9), cmp_ri(6, 0), jcc("ne", "rt_eal_nm"), lea_rip(6, "rt_efs_fn"), label("rt_eal_nm"), call("rt_ef_cat"), lea_rip(6, "rt_efs_aplim2"), call("rt_ef_cat"), jmp("rt_ef_fin")).

%% Walks and validates that the assembled argument list in rt_apply_big_core is a proper nil-terminated list.
xa_rt_emit_apb_chk_list_onto(Sfx, Acc) ->
    xa_asm(Acc, mov_rm(8, 5, -48), label(("rt_apb_cl_" ++ Sfx)), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", ("rt_apb_cd_" ++ Sfx)), call("rt_sandbox_tick"), mov_rm(8, 8, 15), jmp(("rt_apb_cl_" ++ Sfx)), label(("rt_apb_cd_" ++ Sfx)), cmp_ri(8, 7), jcc("ne", "rt_apb_vbad")).

%% Streaming >1030-arg apply of + / *: when the list starts with two boxed f64, charge fuel for both and fold the whole
%% list as f64 with op_lbl (accumulator [rbp-56]), raising alien-eval's "expected an f64 value, got <type>" for a later
%% non-f64 element; otherwise fall through to the exact loop at exact_lbl (R2-11).
xa_rt_emit_apb_f64_seed_onto(ExactLbl, FloopLbl, FtailLbl, OpLbl, Acc) ->
    xa_asm(Acc, mov_rm(8, 5, -48), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", ExactLbl), mov_rm(9, 8, 15), mov_rr(0, 9), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", ExactLbl), mov_rm(7, 8, 7), mov_rm(6, 9, 7), call("rt_f64_both"), jcc("ne", ExactLbl), call("rt_sandbox_tick"), call("rt_sandbox_tick"), mov_rm(8, 5, -48), mov_rm(9, 8, 15), mov_rm(7, 8, 7), mov_rm(6, 9, 7), mov_rm(1, 9, 15), mov_mr(5, -48, 1), call(OpLbl), mov_mr(5, -56, 0), label(FloopLbl), mov_rm(6, 5, -48), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", FtailLbl), call("rt_sandbox_tick"), mov_rm(0, 5, -48), mov_rm(6, 0, 7), mov_rm(1, 0, 15), mov_mr(5, -48, 1), mov_rm(7, 5, -56), call("rt_f64_both"), jcc("ne", "rt_err_f64_r6"), call(OpLbl), mov_mr(5, -56, 0), jmp(FloopLbl), label(FtailLbl), cmp_ri(6, 7), jcc("ne", "rt_apb_notlist"), mov_rm(0, 5, -56), 'xa-rt-epi-onto').

%% Emits the >1030-arg streaming apply dispatcher (rt_apply_big_core) plus streaming +, *, and list handlers.
xa_rt_emit_rtfix_apply_a_onto(Acc) ->
    xa_asm(Acc, label("rt_ap_big"), mov_rm(7, 5, -40), mov_rr(2, 10), mov_rr(1, 9), call("rt_apply_big_core"), jmp("rt_ap_nomv"), label("rt_al_big"), mov_rm(7, 5, -40), mov_rr(1, 6), mov_ri(2, 0), mov_ri(6, 0), call("rt_apply_big_core"), 'xa-rt-epi-onto', label("rt_apply_big_core"), xa_rt_pro_with(8, 0), mov_mr(5, -40, 7), mov_mr(5, -48, 1), mov_mr(5, -64, 6), mov_rr(0, 2), shl_ri(0, 3), mov_mr(5, -72, 0), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 4), jcc("ne", "rt_apb_notfn"), mov_rm(11, 7, 4), lea_rip(8, "rt_b_add"), cmp_rr(11, 8), jcc("e", "rt_apb_k1"), lea_rip(8, "rt_b_mul"), cmp_rr(11, 8), jcc("e", "rt_apb_k2"), lea_rip(8, "rt_b_list"), cmp_rr(11, 8), jcc("e", "rt_apb_k3"), lea_rip(8, "rt_b_vec"), cmp_rr(11, 8), jcc("e", "rt_apb_k4"), lea_rip(8, "rt_b_append"), cmp_rr(11, 8), jcc("e", "rt_apb_k5"), lea_rip(8, "rt_b_string_append"), cmp_rr(11, 8), jcc("e", "rt_apb_k6"), mov_rm(7, 5, -40), jmp("rt_err_apply_limit"), label("rt_apb_notfn"), jmp("rt_err_notfn"), label("rt_apb_k1"), mov_ri(9, 8), jmp("rt_apb_kd"), label("rt_apb_k2"), mov_ri(9, 16), jmp("rt_apb_kd"), label("rt_apb_k3"), mov_ri(9, 24), jmp("rt_apb_kd"), label("rt_apb_k4"), mov_ri(9, 32), jmp("rt_apb_kd"), label("rt_apb_k5"), mov_ri(9, 40), jmp("rt_apb_kd"), label("rt_apb_k6"), mov_ri(9, 48), label("rt_apb_kd"), mov_mr(5, -56, 9), label("rt_apb_pl"), mov_rm(0, 5, -72), cmp_ri(0, 0), jcc("e", "rt_apb_pd"), sub_ri(0, 8), mov_mr(5, -72, 0), sar_ri(0, 3), add_ri(0, 1), mov_rm(1, 5, -64), mov_rx64(7, 1, 0), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), call("rt_sandbox_tick"), jmp("rt_apb_pl"), label("rt_apb_pd"), mov_rm(0, 5, -56), cmp_ri(0, 8), jcc("e", "rt_apb_add"), cmp_ri(0, 16), jcc("e", "rt_apb_mul"), cmp_ri(0, 24), jcc("e", "rt_apb_list"), cmp_ri(0, 32), jcc("e", "rt_apb_vec"), cmp_ri(0, 40), jcc("e", "rt_apb_app"), jmp("rt_apb_sapp"), label("rt_apb_list"), xa_rt_emit_apb_chk_list_onto("l"), mov_rm(7, 5, -48), call("rt_b_reverse"), mov_rr(7, 0), call("rt_b_reverse"), 'xa-rt-epi-onto', label("rt_apb_add"), mov_ri(0, 0), mov_mr(5, -56, 0), xa_rt_emit_apb_chk_list_onto("ad"), xa_rt_emit_apb_f64_seed_onto("rt_apb_addl", "rt_apb_addf", "rt_apb_addft", "rt_add2"), label("rt_apb_addl"), mov_rm(6, 5, -48), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_apb_addt"), call("rt_sandbox_tick"), mov_rm(0, 5, -48), mov_rm(6, 0, 7), mov_rm(1, 0, 15), mov_mr(5, -48, 1), mov_rm(7, 5, -56), call("rt_add2"), mov_mr(5, -56, 0), jmp("rt_apb_addl"), label("rt_apb_addt"), cmp_ri(6, 7), jcc("ne", "rt_apb_notlist"), mov_rm(0, 5, -56), 'xa-rt-epi-onto', label("rt_apb_mul"), mov_ri(0, 8), mov_mr(5, -56, 0), xa_rt_emit_apb_chk_list_onto("mu"), xa_rt_emit_apb_f64_seed_onto("rt_apb_mull", "rt_apb_mulf", "rt_apb_mulft", "rt_mul2"), label("rt_apb_mull"), mov_rm(6, 5, -48), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_apb_mult"), call("rt_sandbox_tick"), mov_rm(0, 5, -48), mov_rm(6, 0, 7), mov_rm(1, 0, 15), mov_mr(5, -48, 1), mov_rm(7, 5, -56), call("rt_mul2"), mov_mr(5, -56, 0), jmp("rt_apb_mull"), label("rt_apb_mult"), cmp_ri(6, 7), jcc("ne", "rt_apb_notlist"), mov_rm(0, 5, -56), 'xa-rt-epi-onto').

%% Emits the >1030-arg streaming apply handlers for vec, append, and string-append (with 64 MiB string limit).
xa_rt_emit_rtfix_apply_b_onto(Acc) ->
    xa_asm(Acc, label("rt_apb_vec"), mov_rm(8, 5, -48), mov_ri(9, 0), label("rt_apb_vl"), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_apb_vd"), call("rt_sandbox_tick"), mov_rm(8, 8, 15), add_ri(9, 1), jmp("rt_apb_vl"), label("rt_apb_vd"), cmp_ri(8, 7), jcc("ne", "rt_apb_vbad"), cmp_ri(9, 33554432), jcc("a", "rt_apb_vsz"), mov_rr(0, 9), shl_ri(0, 3), mov_mr(5, -56, 0), mov_rr(7, 9), shl_ri(7, 3), add_ri(7, 16), mov_mr(5, -64, 7), call("rt_alloc"), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 104), mov_mr(0, 0, 2), mov_rm(1, 5, -56), sar_ri(1, 3), mov_mr(0, 8, 1), lea_rm(7, 0, 16), mov_rm(8, 5, -48), label("rt_apb_vf"), mov_rr(2, 8), and_ri(2, 7), cmp_ri(2, 1), jcc("ne", "rt_apb_vfd"), mov_rm(6, 8, 7), mov_mr(7, 0, 6), add_ri(7, 8), mov_rm(8, 8, 15), jmp("rt_apb_vf"), label("rt_apb_vfd"), mov_rr(7, 0), call("rt_vec_rem_chk"), 'xa-rt-epi-onto', label("rt_apb_vbad"), mov_rr(6, 8), jmp("rt_apb_notlist"), label("rt_apb_vsz"), mov_ri(6, 33554432), jmp("rt_err_vec_size"), label("rt_apb_app"), xa_rt_emit_apb_chk_list_onto("a"), mov_rm(7, 5, -48), call("rt_b_reverse"), mov_mr(5, -48, 0), mov_rr(1, 0), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_apb_aret"), mov_rm(1, 0, 7), mov_mr(5, -56, 1), mov_rm(1, 0, 15), mov_mr(5, -48, 1), label("rt_apb_al"), mov_rm(0, 5, -48), mov_rr(1, 0), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_apb_aret"), call("rt_sandbox_tick"), mov_rm(0, 5, -48), mov_rm(1, 0, 15), mov_mr(5, -48, 1), mov_rm(7, 0, 7), cmp_ri(7, 7), jcc("e", "rt_apb_al"), mov_rr(1, 7), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_apb_abad"), call("rt_b_reverse"), mov_mr(5, -64, 0), label("rt_apb_cl"), mov_rm(0, 5, -64), mov_rr(1, 0), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_apb_al"), mov_rm(7, 0, 7), mov_rm(1, 0, 15), mov_mr(5, -64, 1), mov_rm(6, 5, -56), call("rt_b_cons"), mov_mr(5, -56, 0), jmp("rt_apb_cl"), label("rt_apb_aret"), mov_rm(0, 5, -56), 'xa-rt-epi-onto', label("rt_apb_abad"), mov_rr(6, 7), lea_rip(7, "rt_efs_append"), jmp("rt_err_expects"), label("rt_apb_sapp"), mov_rm(8, 5, -48), mov_ri(9, 0), label("rt_apb_sl"), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_apb_sd"), call("rt_sandbox_tick"), mov_rm(1, 8, 7), mov_rr(0, 1), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_apb_sbad"), mov_rm(0, 1, 6), add_rr(9, 0), cmp_ri(9, 67108864), jcc("a", "rt_err_str_big"), mov_rm(8, 8, 15), jmp("rt_apb_sl"), label("rt_apb_sd"), cmp_ri(8, 7), jcc("ne", "rt_apb_vbad"), cmp_ri(9, 0), jcc("ne", "rt_apb_sdo"), mov_rrip(0, "rt_val_empty_str"), 'xa-rt-epi-onto', label("rt_apb_sdo"), mov_rr(0, 9), shl_ri(0, 3), mov_mr(5, -56, 0), mov_rr(7, 9), add_ri(7, 24), and_ri(7, -8), mov_mr(5, -64, 7), call("rt_alloc"), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 16), mov_mr(0, 0, 2), mov_rm(2, 5, -56), sar_ri(2, 3), mov_mr(0, 8, 2), lea_rm(7, 0, 16), mov_rm(8, 5, -48), label("rt_apb_sf"), mov_rr(2, 8), and_ri(2, 7), cmp_ri(2, 1), jcc("ne", "rt_apb_sfd"), mov_rm(11, 8, 7), mov_rm(1, 11, 6), lea_rm(6, 11, 14), call("rt_memcpy_fast"), mov_rm(8, 8, 15), jmp("rt_apb_sf"), label("rt_apb_sfd"), mov_ri(2, 0), mov_mr8(7, 0, 2), add_ri(0, 2), 'xa-rt-epi-onto', label("rt_apb_sbad"), mov_rr(6, 1), lea_rip(7, "rt_efs_sapp"), jmp("rt_err_expects")).

%% Raw all-i64 struct constructor/updater: bignum outside the 64-bit range (message only; jumped to from the param guard).
xa_rt_emit_i64raw_ovf_onto(Acc) ->
    xa_asm(Acc, label("rt_err_i64raw_ovf"), lea_rip(7, "rt_efs_i64raw"), jmp("rt_fatal")).

%% Generates register-specific i64 type/overflow trap stubs (rt_err_i64_r0..r15) forwarding the offending register to rt_err_i64_val.
xa_rt_emit_rtfix_i64_stubs(N, Acc) ->
    case (N > 15) of
        true -> Acc;
        false ->
            Buf = xa_asm(Acc, label(("rt_err_i64_r" ++ al_str(N)))),
            xa_asm(case (N =:= 6) of
    true -> Buf;
    false -> xa_asm(Buf, mov_rr(6, N))
end, jmp("rt_err_i64_val"), xa_rt_emit_rtfix_i64_stubs((N + 1)))
    end.

%% Emits a compact register-forwarding error stub invoking rt_err_expects with a fixed expectation prefix.
xa_rt_emit_rtfix_stub_onto(Lbl, Reg, Pfx, Acc) ->
    Buf = xa_asm(Acc, label(Lbl)),
    xa_asm(case (Reg =:= 6) of
    true -> Buf;
    false -> xa_asm(Buf, mov_rr(6, Reg))
end, lea_rip(7, Pfx), jmp("rt_err_expects")).

%% Emits all register-specific f64 and packed-vector type-error trap stubs.
xa_rt_emit_rtfix_stubs_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_rtfix_stub_onto("rt_err_f64_r1", 1, "rt_efs_f64", _Th1),
    _Th3 = xa_rt_emit_rtfix_stub_onto("rt_err_f64_r2", 2, "rt_efs_f64", _Th2),
    _Th4 = xa_rt_emit_rtfix_stub_onto("rt_err_f64_r6", 6, "rt_efs_f64", _Th3),
    _Th5 = xa_rt_emit_rtfix_stub_onto("rt_err_f64_r7", 7, "rt_efs_f64", _Th4),
    _Th6 = xa_rt_emit_rtfix_stub_onto("rt_err_f64v_r6", 6, "rt_efs_f64v", _Th5),
    _Th7 = xa_rt_emit_rtfix_stub_onto("rt_err_f64v_r7", 7, "rt_efs_f64v", _Th6),
    _Th8 = xa_rt_emit_rtfix_stub_onto("rt_err_f64v_r2", 2, "rt_efs_f64v", _Th7),
    _Th9 = xa_rt_emit_rtfix_stub_onto("rt_err_pv88_r6", 6, "rt_efs_pv88", _Th8),
    _Th10 = xa_rt_emit_rtfix_stub_onto("rt_err_pv88_r7", 7, "rt_efs_pv88", _Th9),
    _Th11 = xa_rt_emit_rtfix_stub_onto("rt_err_pv184_r6", 6, "rt_efs_pv184", _Th10),
    _Th12 = xa_rt_emit_rtfix_stub_onto("rt_err_pv184_r7", 7, "rt_efs_pv184", _Th11),
    _Th13 = xa_rt_emit_rtfix_stub_onto("rt_err_pv248_r6", 6, "rt_efs_pv248", _Th12),
    _Th14 = xa_rt_emit_rtfix_stub_onto("rt_err_i64v_r7", 7, "rt_efs_i64v", _Th13),
    xa_rt_emit_rtfix_stub_onto("rt_err_pv248_r7", 7, "rt_efs_pv248", _Th14).

%% Emits the complete rtfix subsystem: rich error formatters, arity diagnostics, >1030-arg streaming apply, and trap stubs.
xa_rt_emit_rtfix_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_rtfix_fmt_onto(_Th1),
    _Th3 = xa_rt_emit_rtfix_arity_onto(_Th2),
    _Th4 = xa_rt_emit_rtfix_apply_a_onto(_Th3),
    _Th5 = xa_rt_emit_rtfix_apply_b_onto(_Th4),
    _Th6 = xa_rt_emit_rtfix_stubs_onto(_Th5),
    xa_rt_emit_rtfix_i64_stubs(0, _Th6).

%% Entry wrapper emitting static error and type-name C strings for the rtfix diagnostic subsystem.
xa_rt_emit_rtfix_data_onto(Acc) ->
    xa_rt_emit_rtfix_data_a_onto(Acc).

%% Emits all NUL-terminated type names, expectation prefixes, arity fragments, and overflow/OOM error strings.
xa_rt_emit_rtfix_data_a_onto(Acc) ->
    xa_asm(Acc, align8(), align8(), align8(), align8(), align8(), align8(), xa_rt_data_cstr("rt_msg_init_oom", "Out of memory: cannot map the GC heap (try a smaller --gc-size)\n"), xa_rt_data_cstr("rt_tn_nil", "nil"), xa_rt_data_cstr("rt_tn_int", "integer"), xa_rt_data_cstr("rt_tn_pair", "pair"), xa_rt_data_cstr("rt_tn_str", "string"), xa_rt_data_cstr("rt_tn_sym", "symbol"), xa_rt_data_cstr("rt_tn_fn", "function"), xa_rt_data_cstr("rt_tn_obj", "object"), xa_rt_data_cstr("rt_tn_vec", "vec"), xa_rt_data_cstr("rt_tn_f32v", "f32-vec"), xa_rt_data_cstr("rt_tn_i64v", "i64-vec"), xa_rt_data_cstr("rt_tn_map", "map"), xa_rt_data_cstr("rt_tn_i32v", "i32-vec"), xa_rt_data_cstr("rt_tn_slice", "slice"), xa_rt_data_cstr("rt_tn_f64", "f64"), xa_rt_data_cstr("rt_tn_u8v", "u8-vec"), xa_rt_data_cstr("rt_tn_f64v", "f64-vec"), xa_rt_data_cstr("rt_tn_pid", "pid"), xa_rt_data_cstr("rt_tn_struct", "struct"), xa_rt_data_cstr("rt_efs_len", "len expects str, vec, map, slice, or list, got "), xa_rt_data_cstr("rt_efs_at", "at expects str, list, vec, typed vec, or slice, got "), xa_rt_data_cstr("rt_efs_put", "put expects vec, typed vec, f64-vec, or map, got "), xa_rt_data_cstr("rt_efs_int", "int expects integer, str, or f64, got "), xa_rt_data_cstr("rt_efs_sym", "sym expects str, sym, or slice, got "), xa_rt_data_cstr("rt_efs_vref", "vec-ref expects vec, got "), xa_rt_data_cstr("rt_efs_vset", "vec-set expects vec, got "), xa_rt_data_cstr("rt_efs_f64", "expected an f64 value, got "), xa_rt_data_cstr("rt_efs_f64v", "f64-vec operation expects an f64-vec, got "), xa_rt_data_cstr("rt_efs_pv88", "f32-vec operation expects an f32-vec, got "), xa_rt_data_cstr("rt_efs_pv184", "i32-vec operation expects an i32-vec, got "), xa_rt_data_cstr("rt_efs_pv248", "u8-vec operation expects a u8-vec, got "), xa_rt_data_cstr("rt_efs_i64v", "i64-vec operation expects an i64-vec, got "), xa_rt_data_cstr("rt_efs_i64ty", "Type error: expected i64, got "), xa_rt_data_cstr("rt_efs_i64ovf", "i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\n"), xa_rt_data_cstr("rt_efs_i64raw", "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\n"), xa_rt_data_cstr("rt_efs_vsz1", "Vector size out of range (valid sizes are 0 to "), xa_rt_data_cstr("rt_efs_vsz2", " elements)"), xa_rt_data_cstr("rt_efs_nojit", "JIT compiler is not available in this binary (xa-jit-call needs the embedded compiler)\n"), xa_rt_data_cstr("rt_efs_strbig", "String length limit exceeded (limit 67108864 bytes)\n"), xa_rt_data_cstr("rt_efs_aplist", "apply expects a proper list as its last argument, got "), xa_rt_data_cstr("rt_efs_append", "append expects lists, got "), xa_rt_data_cstr("rt_efs_sapp", "string-append expects strings, got "), xa_rt_data_cstr("rt_efs_arpfx", "Arity mismatch: "), xa_rt_data_cstr("rt_efs_fn", "function"), xa_rt_data_cstr("rt_efs_expects", " expects "), xa_rt_data_cstr("rt_efs_atleast", "at least "), xa_rt_data_cstr("rt_efs_arg", " argument"), xa_rt_data_cstr("rt_efs_s", "s"), xa_rt_data_cstr("rt_efs_got", ", got "), xa_rt_data_cstr("rt_efs_n_funcall", "funcall"), xa_rt_data_cstr("rt_efs_n_apply", "apply"), xa_rt_data_cstr("rt_efs_aplim1", "Arity mismatch: apply of "), xa_rt_data_cstr("rt_efs_aplim2", " with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)")).

%% Error-message scratch is per-thread in TLS past the 64 KiB core (see the layout table in xa_rt_gc_io.aln): 1024-byte
%% message buffer at gs:[0]+xa-rt-tls-errbuf-off and scratch words at gs:[xa-rt-tls-efw-off + 8n].
xa_rt_ef_buf(Reg, Buf) ->
    xa_asm(Buf, mov_rgs(Reg, 0), add_ri(Reg, xa_rt_tls_errbuf_off())).

%% Stores a scratch register into TLS error-formatter word slot n at gs:[xa-rt-tls-efw-off + 8n].
xa_rt_ef_st(N, Reg, Buf) ->
    xa_asm(Buf, mov_gsr((xa_rt_tls_efw_off() + (N * 8)), Reg)).

%% Loads TLS error-formatter scratch word slot n from gs:[xa-rt-tls-efw-off + 8n] into reg.
xa_rt_ef_ld(Reg, N, Buf) ->
    xa_asm(Buf, mov_rgs(Reg, (xa_rt_tls_efw_off() + (N * 8)))).

xa_sys_lowered_pairs() ->
    [[0, "rt_b_cons"], [1, 0, 12], [11, 0, 24], [22, 0, 13], [5, "a", "rt_cons_slow"], [4, 1, 6152], [3, 12, 0, 1], [3, 12, 8, 7], [3, 12, 16, 6], [14, 0, 12, 1], [11, 12, 24], [21], [0, "rt_cons_slow"], [18, 5], [1, 5, 4], [20, 5], [18, 3], [18, 14], [18, 15], [20, 7], [20, 7], [3, 5, -40, 7], [3, 5, -48, 6], [4, 7, 24], [9, "rt_alloc"], [4, 1, 6152], [3, 0, 0, 1], [2, 7, 5, -40], [2, 6, 5, -48], [3, 0, 8, 7], [3, 0, 16, 6], [11, 0, 1], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_b_car"], [10, 7, 7], [5, "e", "rt_ret_nil"], [1, 0, 7], [31, 0, 7], [10, 0, 1], [5, "ne", "rt_err_pair"], [2, 0, 7, 7], [21], [0, "rt_b_cdr"], [10, 7, 7], [5, "e", "rt_ret_nil"], [1, 0, 7], [31, 0, 7], [10, 0, 1], [5, "ne", "rt_err_pair"], [2, 0, 7, 15], [21], [0, "rt_ret_nil"], [4, 0, 7], [21], [0, "rt_ret_t"], [16, 0, "rt_val_t"], [21], [0, "rt_err_pair"], [15, 7, "rt_msg_not_pair"], [7, "rt_fatal"], [0, "rt_b_cadr"], [9, "rt_b_cdr"], [1, 7, 0], [7, "rt_b_car"], [0, "rt_b_cddr"], [9, "rt_b_cdr"], [1, 7, 0], [7, "rt_b_cdr"], [0, "rt_b_caar"], [9, "rt_b_car"], [1, 7, 0], [7, "rt_b_car"], [0, "rt_b_cdar"], [9, "rt_b_car"], [1, 7, 0], [7, "rt_b_cdr"]].

xa_sys_lowered_preds() ->
    [[0, "rt_b_null"], [0, "rt_b_not"], [10, 7, 7], [5, "e", "rt_ret_t"], [7, "rt_ret_nil"], [0, "rt_b_pairp"], [1, 0, 7], [31, 0, 7], [10, 0, 1], [5, "e", "rt_ret_t"], [7, "rt_ret_nil"], [0, "rt_b_symbolp"], [1, 0, 7], [31, 0, 7], [10, 0, 3], [5, "e", "rt_ret_t"], [7, "rt_ret_nil"], [0, "rt_b_stringp"], [1, 0, 7], [31, 0, 7], [10, 0, 2], [5, "e", "rt_ret_t"], [7, "rt_ret_nil"], [0, "rt_b_numberp"], [13, 7, 7], [5, "e", "rt_ret_t"], [1, 0, 7], [31, 0, 7], [10, 0, 6], [5, "e", "rt_ret_t"], [7, "rt_ret_nil"], [0, "rt_b_functionp"], [1, 0, 7], [31, 0, 7], [10, 0, 4], [5, "e", "rt_ret_t"], [7, "rt_ret_nil"], [0, "rt_b_eq"], [22, 7, 6], [5, "e", "rt_ret_t"], [7, "rt_ret_nil"]].

xa_sys_lowered_length() ->
    [[0, "rt_b_length"], [1, 0, 7], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_b_length.chkvec"], [2, 0, 7, 6], [34, 0, 3], [21], [0, "rt_b_length.chkvec"], [10, 0, 5], [5, "ne", "rt_b_length.lst"], [2, 0, 7, -5], [31, 0, 248], [10, 0, 104], [5, "e", "rt_b_length.boxed"], [10, 0, 120], [5, "e", "rt_b_length.raw"], [10, 0, 152], [5, "ne", "rt_b_length.lst"], [0, "rt_b_length.raw"], [2, 0, 7, -5], [35, 0, 8], [12, 0, 8], [21], [0, "rt_b_length.boxed"], [2, 0, 7, 3], [34, 0, 3], [21], [0, "rt_b_length.lst"], [4, 0, 0], [0, "rt_b_length.loop"], [1, 1, 7], [31, 1, 7], [10, 1, 1], [5, "ne", "rt_b_length.done"], [11, 0, 8], [13, 0, 504], [5, "ne", "rt_b_length.ntk"], [1, 2, 0], [9, "rt_sandbox_tick"], [1, 0, 2], [0, "rt_b_length.ntk"], [2, 7, 7, 15], [7, "rt_b_length.loop"], [0, "rt_b_length.done"], [21]].

xa_sys_lowered_member() ->
    [[0, "rt_b_member"], [0, "rt_b_member.loop"], [9, "rt_sandbox_tick"], [1, 1, 6], [31, 1, 7], [10, 1, 1], [5, "ne", "rt_ret_nil"], [2, 9, 6, 7], [22, 7, 9], [5, "ne", "rt_b_member.cmp"], [1, 1, 7], [31, 1, 7], [10, 1, 1], [5, "e", "rt_b_member.cmp"], [10, 1, 5], [5, "ne", "rt_b_member.hit"], [2, 1, 7, -5], [31, 1, 248], [10, 1, 216], [5, "e", "rt_b_member.cmp"], [10, 1, 56], [5, "e", "rt_b_member.cmp"], [10, 1, 88], [5, "e", "rt_b_member.cmp"], [10, 1, 120], [5, "e", "rt_b_member.cmp"], [10, 1, 104], [5, "e", "rt_b_member.cmp"], [10, 1, 168], [5, "ne", "rt_b_member.hit"], [0, "rt_b_member.cmp"], [18, 7], [18, 6], [1, 6, 9], [9, "rt_equal_bool"], [19, 6], [19, 7], [10, 0, 0], [5, "e", "rt_b_member.next"], [0, "rt_b_member.hit"], [1, 0, 6], [21], [0, "rt_b_member.next"], [2, 6, 6, 15], [7, "rt_b_member.loop"]].

xa_sys_lowered_sha_core() ->
    [[0, "rt_nsec_sha_init"], [15, 6, "rt_nsec_sha_h0"], [4, 1, 0], [0, "rt_nsec_sha_init.si_l"], [44, 0, 6, 1], [45, 7, 1, 0], [11, 1, 1], [10, 1, 8], [5, "l", "rt_nsec_sha_init.si_l"], [4, 0, 0], [3, 7, 128, 0], [3, 7, 136, 0], [21], [0, "rt_nsec_sha_block_scalar"], [18, 5], [1, 5, 4], [12, 4, 640], [3, 5, -592, 7], [3, 5, -600, 6], [4, 9, 0], [14, 8, 5, -576], [0, "rt_nsec_sha_block_scalar.sb_cp"], [44, 0, 7, 9], [45, 8, 9, 0], [11, 9, 1], [10, 9, 8], [5, "l", "rt_nsec_sha_block_scalar.sb_cp"], [14, 8, 5, -512], [4, 9, 0], [0, "rt_nsec_sha_block_scalar.sb_w1"], [1, 2, 9], [34, 2, 2], [2, 1, 5, -600], [23, 1, 2], [135, 0, 1, 0], [138, 0], [45, 8, 9, 0], [11, 9, 1], [10, 9, 16], [5, "l", "rt_nsec_sha_block_scalar.sb_w1"], [0, "rt_nsec_sha_block_scalar.sb_w2"], [1, 1, 9], [12, 1, 15], [44, 6, 8, 1], [1, 0, 6], [137, 0, 7], [1, 1, 6], [137, 1, 18], [27, 0, 1], [1, 1, 6], [35, 1, 3], [27, 0, 1], [1, 1, 9], [12, 1, 2], [44, 6, 8, 1], [1, 7, 6], [137, 7, 17], [1, 1, 6], [137, 1, 19], [27, 7, 1], [1, 1, 6], [35, 1, 10], [27, 7, 1], [23, 0, 7], [1, 1, 9], [12, 1, 7], [44, 2, 8, 1], [23, 0, 2], [1, 1, 9], [12, 1, 16], [44, 2, 8, 1], [23, 0, 2], [56, 0, 0], [45, 8, 9, 0], [11, 9, 1], [10, 9, 64], [5, "l", "rt_nsec_sha_block_scalar.sb_w2"], [15, 10, "rt_nsec_sha_k"], [4, 9, 0], [0, "rt_nsec_sha_block_scalar.sb_r"], [2, 6, 5, -544], [1, 0, 6], [137, 0, 6], [1, 1, 6], [137, 1, 11], [27, 0, 1], [1, 1, 6], [137, 1, 25], [27, 0, 1], [2, 2, 5, -536], [2, 1, 5, -528], [27, 2, 1], [26, 2, 6], [27, 2, 1], [23, 0, 2], [2, 2, 5, -520], [23, 0, 2], [44, 2, 10, 9], [23, 0, 2], [44, 2, 8, 9], [23, 0, 2], [56, 0, 0], [3, 5, -584, 0], [2, 6, 5, -576], [1, 0, 6], [137, 0, 2], [1, 1, 6], [137, 1, 13], [27, 0, 1], [1, 1, 6], [137, 1, 22], [27, 0, 1], [2, 2, 5, -568], [2, 1, 5, -560], [1, 7, 6], [26, 7, 2], [25, 6, 2], [26, 6, 1], [25, 7, 6], [23, 0, 7], [2, 1, 5, -584], [1, 6, 0], [23, 6, 1], [56, 6, 6], [2, 2, 5, -552], [23, 2, 1], [56, 2, 2], [2, 0, 5, -528], [3, 5, -520, 0], [2, 0, 5, -536], [3, 5, -528, 0], [2, 0, 5, -544], [3, 5, -536, 0], [3, 5, -544, 2], [2, 0, 5, -560], [3, 5, -552, 0], [2, 0, 5, -568], [3, 5, -560, 0], [2, 0, 5, -576], [3, 5, -568, 0], [3, 5, -576, 6], [11, 9, 1], [10, 9, 64], [5, "l", "rt_nsec_sha_block_scalar.sb_r"], [2, 7, 5, -592], [14, 8, 5, -576], [4, 9, 0], [0, "rt_nsec_sha_block_scalar.sb_fin"], [44, 0, 7, 9], [44, 2, 8, 9], [23, 0, 2], [56, 0, 0], [45, 7, 9, 0], [11, 9, 1], [10, 9, 8], [5, "l", "rt_nsec_sha_block_scalar.sb_fin"], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_sha_update"], [18, 5], [1, 5, 4], [12, 4, 48], [3, 5, -8, 7], [3, 5, -16, 6], [3, 5, -24, 2], [2, 0, 7, 128], [23, 0, 2], [3, 7, 128, 0], [0, "rt_nsec_sha_update.su_loop"], [2, 2, 5, -24], [10, 2, 0], [5, "e", "rt_nsec_sha_update.su_done"], [2, 7, 5, -8], [2, 1, 7, 136], [2, 6, 5, -16], [10, 1, 0], [5, "ne", "rt_nsec_sha_update.su_buffered"], [10, 2, 64], [5, "b", "rt_nsec_sha_update.su_buffered"], [14, 0, 6, 64], [12, 2, 64], [3, 5, -16, 0], [3, 5, -24, 2], [9, "rt_nsec_sha_block"], [7, "rt_nsec_sha_update.su_loop"], [0, "rt_nsec_sha_update.su_buffered"], [4, 0, 64], [24, 0, 1], [22, 2, 0], [5, "ae", "rt_nsec_sha_update.su_nok"], [1, 0, 2], [0, "rt_nsec_sha_update.su_nok"], [14, 8, 7, 64], [23, 8, 1], [1, 9, 0], [4, 10, 0], [0, "rt_nsec_sha_update.su_cp"], [22, 10, 9], [5, "ae", "rt_nsec_sha_update.su_cpd"], [40, 2, 6, 10], [41, 8, 10, 2], [11, 10, 1], [7, "rt_nsec_sha_update.su_cp"], [0, "rt_nsec_sha_update.su_cpd"], [2, 7, 5, -8], [2, 1, 7, 136], [23, 1, 9], [3, 7, 136, 1], [2, 6, 5, -16], [23, 6, 9], [3, 5, -16, 6], [2, 2, 5, -24], [24, 2, 9], [3, 5, -24, 2], [10, 1, 64], [5, "ne", "rt_nsec_sha_update.su_loop"], [14, 6, 7, 64], [9, "rt_nsec_sha_block"], [2, 7, 5, -8], [4, 0, 0], [3, 7, 136, 0], [7, "rt_nsec_sha_update.su_loop"], [0, "rt_nsec_sha_update.su_done"], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_sha_final"], [18, 5], [1, 5, 4], [12, 4, 16], [3, 5, -8, 7], [3, 5, -16, 6], [14, 6, 7, 64], [2, 1, 7, 136], [4, 0, 128], [41, 6, 1, 0], [11, 1, 1], [14, 9, 6, 56], [10, 1, 56], [5, "be", "rt_nsec_sha_final.sf_pad"], [14, 9, 6, 64], [0, "rt_nsec_sha_final.sf_pad"], [1, 8, 6], [23, 8, 1], [14, 10, 9, -8], [4, 0, 0], [0, "rt_nsec_sha_final.sf_zero_words"], [22, 8, 10], [5, "a", "rt_nsec_sha_final.sf_zero_bytes"], [3, 8, 0, 0], [11, 8, 8], [7, "rt_nsec_sha_final.sf_zero_words"], [0, "rt_nsec_sha_final.sf_zero_bytes"], [22, 8, 9], [5, "ae", "rt_nsec_sha_final.sf_zero_done"], [39, 8, 0, 0], [11, 8, 1], [7, "rt_nsec_sha_final.sf_zero_bytes"], [0, "rt_nsec_sha_final.sf_zero_done"], [14, 1, 6, 56], [22, 9, 1], [5, "e", "rt_nsec_sha_final.sf_len"], [9, "rt_nsec_sha_block"], [2, 7, 5, -8], [14, 6, 7, 64], [4, 1, 0], [14, 9, 6, 56], [7, "rt_nsec_sha_final.sf_pad"], [0, "rt_nsec_sha_final.sf_len"], [2, 0, 7, 128], [34, 0, 3], [1, 1, 0], [35, 1, 32], [138, 1], [138, 0], [136, 6, 56, 1], [136, 6, 60, 0], [9, "rt_nsec_sha_block"], [2, 7, 5, -8], [2, 8, 5, -16], [4, 9, 0], [0, "rt_nsec_sha_final.sf_out"], [44, 0, 7, 9], [1, 1, 9], [34, 1, 2], [23, 1, 8], [138, 0], [136, 1, 0, 0], [11, 9, 1], [10, 9, 8], [5, "l", "rt_nsec_sha_final.sf_out"], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_hmac"], [18, 5], [1, 5, 4], [12, 4, 352], [3, 5, -312, 7], [3, 5, -320, 6], [3, 5, -328, 2], [3, 5, -336, 1], [3, 5, -344, 8], [4, 0, 0], [14, 9, 5, -208], [4, 10, 0], [0, "rt_nsec_hmac.hm_z"], [45, 9, 10, 0], [11, 10, 1], [10, 10, 8], [5, "l", "rt_nsec_hmac.hm_z"], [2, 6, 5, -320], [10, 6, 64], [5, "le", "rt_nsec_hmac.hm_short"], [14, 7, 5, -144], [9, "rt_nsec_sha_init"], [14, 7, 5, -144], [2, 6, 5, -312], [2, 2, 5, -320], [9, "rt_nsec_sha_update"], [14, 7, 5, -144], [14, 6, 5, -208], [9, "rt_nsec_sha_final"], [7, "rt_nsec_hmac.hm_pad"], [0, "rt_nsec_hmac.hm_short"], [2, 7, 5, -312], [2, 6, 5, -320], [14, 8, 5, -208], [4, 10, 0], [0, "rt_nsec_hmac.hm_cp"], [22, 10, 6], [5, "ae", "rt_nsec_hmac.hm_pad"], [40, 2, 7, 10], [41, 8, 10, 2], [11, 10, 1], [7, "rt_nsec_hmac.hm_cp"], [0, "rt_nsec_hmac.hm_pad"], [14, 8, 5, -208], [14, 9, 5, -272], [4, 10, 0], [0, "rt_nsec_hmac.hm_ip"], [40, 0, 8, 10], [33, 0, 54], [41, 9, 10, 0], [11, 10, 1], [10, 10, 64], [5, "l", "rt_nsec_hmac.hm_ip"], [14, 7, 5, -144], [9, "rt_nsec_sha_init"], [14, 7, 5, -144], [14, 6, 5, -272], [4, 2, 64], [9, "rt_nsec_sha_update"], [14, 7, 5, -144], [2, 6, 5, -328], [2, 2, 5, -336], [9, "rt_nsec_sha_update"], [14, 7, 5, -144], [14, 6, 5, -304], [9, "rt_nsec_sha_final"], [14, 8, 5, -208], [14, 9, 5, -272], [4, 10, 0], [0, "rt_nsec_hmac.hm_op"], [40, 0, 8, 10], [33, 0, 92], [41, 9, 10, 0], [11, 10, 1], [10, 10, 64], [5, "l", "rt_nsec_hmac.hm_op"], [14, 7, 5, -144], [9, "rt_nsec_sha_init"], [14, 7, 5, -144], [14, 6, 5, -272], [4, 2, 64], [9, "rt_nsec_sha_update"], [14, 7, 5, -144], [14, 6, 5, -304], [4, 2, 32], [9, "rt_nsec_sha_update"], [14, 7, 5, -144], [2, 6, 5, -344], [9, "rt_nsec_sha_final"], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_ct_eq"], [4, 0, 0], [0, "rt_nsec_ct_eq.ce_l"], [10, 2, 0], [5, "e", "rt_nsec_ct_eq.ce_d"], [38, 1, 7, 0], [38, 8, 6, 0], [27, 1, 8], [25, 0, 1], [11, 7, 1], [11, 6, 1], [12, 2, 1], [7, "rt_nsec_ct_eq.ce_l"], [0, "rt_nsec_ct_eq.ce_d"], [10, 0, 0], [5, "ne", "rt_nsec_ct_eq.ce_ne"], [4, 0, 1], [21], [0, "rt_nsec_ct_eq.ce_ne"], [4, 0, 0], [21]].

xa_sys_lowered_sha_builtins() ->
    [[0, "rt_b_sha256"], [1, 0, 7], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_bytes_notstr"], [70, 0, 320], [10, 0, 2], [5, "ne", "rt_nsec_bs1_ok"], [2, 1, 7, 6], [35, 1, 6], [11, 1, 1], [70, 0, 328], [24, 0, 1], [71, 328, 0], [5, "l", "rt_sandbox_fuel_err"], [0, "rt_nsec_bs1_ok"], [18, 5], [1, 5, 4], [20, 4], [18, 3], [18, 14], [18, 15], [20, 7], [12, 4, 16], [3, 5, -40, 7], [4, 7, 56], [9, "rt_alloc"], [4, 2, 14352], [3, 0, 0, 2], [4, 2, 32], [3, 0, 8, 2], [4, 2, 0], [3, 0, 48, 2], [3, 5, -48, 0], [12, 4, 160], [1, 7, 4], [3, 5, -56, 7], [9, "rt_nsec_sha_init"], [2, 7, 5, -56], [2, 0, 5, -40], [14, 6, 0, 14], [2, 2, 0, 6], [9, "rt_nsec_sha_update"], [2, 7, 5, -56], [2, 6, 5, -48], [11, 6, 16], [9, "rt_nsec_sha_final"], [2, 0, 5, -48], [11, 0, 2], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_b_hmac_sha256"], [1, 0, 7], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_bytes_notstr"], [1, 0, 6], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_bytes_notstr"], [70, 0, 320], [10, 0, 2], [5, "ne", "rt_nsec_bs2_ok"], [2, 1, 7, 6], [2, 2, 6, 6], [23, 1, 2], [35, 1, 6], [11, 1, 1], [70, 0, 328], [24, 0, 1], [71, 328, 0], [5, "l", "rt_sandbox_fuel_err"], [0, "rt_nsec_bs2_ok"], [18, 5], [1, 5, 4], [20, 5], [18, 3], [18, 14], [18, 15], [20, 7], [20, 7], [12, 4, 16], [3, 5, -40, 7], [3, 5, -48, 6], [4, 7, 56], [9, "rt_alloc"], [4, 2, 14352], [3, 0, 0, 2], [4, 2, 32], [3, 0, 8, 2], [4, 2, 0], [3, 0, 48, 2], [3, 5, -56, 0], [2, 0, 5, -40], [14, 7, 0, 14], [2, 6, 0, 6], [2, 0, 5, -48], [14, 2, 0, 14], [2, 1, 0, 6], [2, 8, 5, -56], [11, 8, 16], [9, "rt_nsec_hmac"], [2, 0, 5, -56], [11, 0, 2], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]].

xa_sys_lowered_list_bulk() ->
    [[0, "rt_b_list"], [10, 7, 0], [5, "le", "rt_ret_nil"], [10, 7, 33554432], [5, "a", "rt_prim_oob"], [77, 8, 7, 24], [1, 9, 12], [23, 9, 8], [22, 9, 13], [5, "a", "rt_bl_slow"], [14, 0, 12, 1], [1, 10, 12], [1, 12, 9], [4, 11, 6152], [4, 1, 0], [1, 2, 7], [12, 2, 1], [0, "rt_b_list.fast"], [3, 10, 0, 11], [44, 8, 6, 1], [3, 10, 8, 8], [22, 1, 2], [5, "e", "rt_b_list.last"], [14, 9, 10, 25], [3, 10, 16, 9], [11, 10, 24], [11, 1, 1], [7, "rt_b_list.fast"], [0, "rt_b_list.last"], [4, 9, 7], [3, 10, 16, 9], [21], [0, "rt_bl_slow"], [18, 5], [1, 5, 4], [20, 4], [18, 3], [18, 14], [18, 15], [20, 7], [12, 4, 16], [3, 5, -48, 7], [3, 5, -56, 6], [4, 0, 7], [3, 5, -40, 0], [0, "rt_bl_slow.L0"], [2, 1, 5, -48], [10, 1, 0], [5, "le", "rt_bl_slow.L1"], [12, 1, 1], [3, 5, -48, 1], [2, 8, 5, -56], [44, 7, 8, 1], [2, 6, 5, -40], [9, "rt_b_cons"], [3, 5, -40, 0], [7, "rt_bl_slow.L0"], [0, "rt_bl_slow.L1"], [2, 0, 5, -40], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]].

xa_sys_lowered_reverse() ->
    [[0, "rt_b_reverse"], [70, 0, 320], [10, 0, 2], [5, "e", "rt_rev_slow"], [1, 8, 7], [4, 9, 0], [0, "rt_b_reverse.L0"], [1, 1, 8], [31, 1, 7], [10, 1, 1], [5, "ne", "rt_b_reverse.L1"], [11, 9, 1], [2, 8, 8, 15], [7, "rt_b_reverse.L0"], [0, "rt_b_reverse.L1"], [10, 9, 0], [5, "e", "rt_ret_nil"], [10, 9, 33554432], [5, "a", "rt_rev_slow"], [77, 8, 9, 24], [1, 10, 12], [23, 10, 8], [22, 10, 13], [5, "a", "rt_rev_slow"], [1, 2, 12], [1, 12, 10], [4, 11, 6152], [4, 0, 7], [0, "rt_b_reverse.fast"], [2, 1, 7, 7], [2, 7, 7, 15], [3, 2, 0, 11], [3, 2, 8, 1], [3, 2, 16, 0], [14, 0, 2, 1], [11, 2, 24], [12, 9, 1], [5, "ne", "rt_b_reverse.fast"], [21], [0, "rt_rev_slow"], [18, 5], [1, 5, 4], [20, 5], [18, 3], [18, 14], [18, 15], [20, 7], [20, 7], [3, 5, -40, 7], [4, 0, 7], [3, 5, -48, 0], [0, "rt_rev_slow.L0"], [9, "rt_sandbox_tick"], [2, 8, 5, -40], [1, 1, 8], [31, 1, 7], [10, 1, 1], [5, "ne", "rt_rev_slow.L1"], [2, 7, 8, 7], [2, 2, 8, 15], [3, 5, -40, 2], [2, 6, 5, -48], [9, "rt_b_cons"], [3, 5, -48, 0], [7, "rt_rev_slow.L0"], [0, "rt_rev_slow.L1"], [2, 0, 5, -48], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]].

xa_sys_lowered_fbip_reverse() ->
    [[0, "rt_fbip_reverse"], [70, 0, 320], [10, 0, 2], [5, "e", "rt_rev_slow"], [4, 0, 7], [70, 8, 16], [70, 10, 65488], [22, 8, 10], [76, "b", 8, 10], [70, 9, 24], [0, "rt_fbip_reverse.L0"], [1, 1, 7], [31, 1, 7], [10, 1, 1], [5, "ne", "rt_fbip_reverse.L1"], [14, 10, 7, -1], [22, 10, 8], [5, "b", "rt_frev_copy"], [22, 10, 9], [5, "ae", "rt_frev_copy"], [2, 1, 7, 15], [3, 7, 15, 0], [1, 0, 7], [1, 7, 1], [7, "rt_fbip_reverse.L0"], [0, "rt_fbip_reverse.L1"], [21], [0, "rt_frev_copy"], [18, 5], [1, 5, 4], [20, 5], [18, 3], [18, 14], [18, 15], [20, 7], [20, 7], [3, 5, -40, 7], [3, 5, -48, 0], [0, "rt_frev_copy.L0"], [9, "rt_sandbox_tick"], [2, 8, 5, -40], [1, 1, 8], [31, 1, 7], [10, 1, 1], [5, "ne", "rt_frev_copy.L1"], [2, 7, 8, 7], [2, 2, 8, 15], [3, 5, -40, 2], [2, 6, 5, -48], [9, "rt_b_cons"], [3, 5, -48, 0], [7, "rt_frev_copy.L0"], [0, "rt_frev_copy.L1"], [2, 0, 5, -48], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]].

xa_sys_lowered_nth_elt() ->
    [[0, "rt_b_nth"], [13, 7, 7], [5, "ne", "rt_err_not_num"], [36, 7, 3], [10, 7, 0], [5, "l", "rt_ret_nil"], [0, "rt_b_nth.loop"], [1, 1, 6], [31, 1, 7], [10, 1, 1], [5, "ne", "rt_ret_nil"], [10, 7, 0], [5, "e", "rt_b_nth.hit"], [13, 7, 63], [5, "ne", "rt_b_nth.ntk"], [9, "rt_sandbox_tick"], [0, "rt_b_nth.ntk"], [12, 7, 1], [2, 6, 6, 15], [7, "rt_b_nth.loop"], [0, "rt_b_nth.hit"], [2, 0, 6, 7], [21], [0, "rt_b_elt"], [13, 6, 7], [5, "ne", "rt_err_not_num"], [1, 0, 7], [31, 0, 7], [10, 0, 2], [5, "e", "rt_b_string_ref"], [10, 0, 5], [5, "ne", "rt_b_elt.lst"], [2, 0, 7, -5], [31, 0, 248], [10, 0, 104], [5, "e", "rt_b_vec_ref"], [0, "rt_b_elt.lst"], [1, 0, 7], [1, 7, 6], [1, 6, 0], [7, "rt_b_nth"]].

xa_sys_lowered_vec_head() ->
    [[0, "rt_prim_oob"], [15, 7, "rt_msg_oob"], [7, "rt_fatal"], [0, "rt_vec_rem_chk"], [70, 8, 16], [22, 7, 8], [5, "b", "rt_vec_rem_chk.tenured"], [70, 8, 24], [22, 7, 8], [5, "b", "rt_vec_rem_chk.done"], [0, "rt_vec_rem_chk.tenured"], [18, 7], [2, 1, 7, 8], [14, 8, 7, 16], [34, 1, 3], [23, 1, 8], [0, "rt_vec_rem_chk.L0"], [22, 8, 1], [5, "ae", "rt_vec_rem_chk.L1"], [18, 8], [18, 1], [1, 7, 8], [2, 6, 8, 0], [9, "rt_rem_slot"], [19, 1], [19, 8], [11, 8, 8], [7, "rt_vec_rem_chk.L0"], [0, "rt_vec_rem_chk.L1"], [19, 7], [0, "rt_vec_rem_chk.done"], [14, 0, 7, 5], [21]].

xa_sys_lowered_vec_ref() ->
    [[0, "rt_b_vec_ref"], [1, 0, 7], [31, 0, 7], [10, 0, 5], [5, "ne", "rt_err_vref_bad"], [2, 0, 7, -5], [31, 0, 248], [10, 0, 104], [5, "e", "rt_b_vec_ref.k104"], [10, 0, 120], [5, "e", "rt_vref_f64s"], [10, 0, 152], [5, "e", "rt_vref_i64s"], [7, "rt_err_vref_bad"], [0, "rt_b_vec_ref.k104"], [13, 6, 7], [5, "ne", "rt_prim_oob"], [36, 6, 3], [2, 1, 7, 3], [10, 6, 0], [5, "ge", "rt_b_vec_ref.L0"], [23, 6, 1], [0, "rt_b_vec_ref.L0"], [10, 6, 0], [5, "l", "rt_prim_oob"], [22, 6, 1], [5, "ge", "rt_prim_oob"], [14, 8, 7, 11], [44, 0, 8, 6], [21]].

xa_sys_lowered_vec_lenp() ->
    [[0, "rt_b_vec_len"], [1, 0, 7], [31, 0, 7], [10, 0, 5], [5, "ne", "rt_prim_oob"], [2, 0, 7, -5], [31, 0, 248], [10, 0, 104], [5, "e", "rt_b_vec_len.k104"], [10, 0, 120], [5, "e", "rt_b_vec_len.raws"], [10, 0, 152], [5, "ne", "rt_prim_oob"], [0, "rt_b_vec_len.raws"], [2, 0, 7, -5], [35, 0, 8], [12, 0, 8], [21], [0, "rt_b_vec_len.k104"], [2, 0, 7, 3], [34, 0, 3], [21], [0, "rt_b_vecp"], [1, 0, 7], [31, 0, 7], [10, 0, 5], [5, "ne", "rt_ret_nil"], [2, 0, 7, -5], [31, 0, 248], [10, 0, 104], [5, "e", "rt_ret_t"], [10, 0, 120], [5, "e", "rt_ret_t"], [10, 0, 152], [5, "e", "rt_ret_t"], [7, "rt_ret_nil"]].

xa_sys_lowered_nsec_env() ->
    [[0, "rt_nsec_env_get"], [16, 8, "rt_cli_envp"], [10, 8, 0], [5, "e", "rt_nsec_env_get.env_none"], [0, "rt_nsec_env_get.env_next"], [2, 9, 8, 0], [10, 9, 0], [5, "e", "rt_nsec_env_get.env_none"], [11, 8, 8], [1, 10, 7], [1, 11, 6], [0, "rt_nsec_env_get.env_cmp"], [10, 11, 0], [5, "e", "rt_nsec_env_get.env_hit"], [38, 0, 9, 0], [38, 2, 10, 0], [22, 0, 2], [5, "ne", "rt_nsec_env_get.env_next"], [11, 9, 1], [11, 10, 1], [12, 11, 1], [7, "rt_nsec_env_get.env_cmp"], [0, "rt_nsec_env_get.env_hit"], [1, 0, 9], [4, 2, 0], [0, "rt_nsec_env_get.env_len"], [38, 1, 9, 0], [10, 1, 0], [5, "e", "rt_nsec_env_get.env_done"], [11, 9, 1], [11, 2, 1], [7, "rt_nsec_env_get.env_len"], [0, "rt_nsec_env_get.env_done"], [21], [0, "rt_nsec_env_get.env_none"], [4, 0, 0], [4, 2, 0], [21]].

xa_sys_lowered_nsec_cookie() ->
    [[0, "rt_nsec_cookie"], [15, 7, "rt_nsec_ck_key"], [4, 6, 18], [9, "rt_nsec_env_get"], [10, 0, 0], [5, "e", "rt_nsec_cookie.ck_bad"], [10, 2, 16], [5, "l", "rt_nsec_cookie.ck_bad"], [10, 2, 256], [5, "g", "rt_nsec_cookie.ck_bad"], [21], [0, "rt_nsec_cookie.ck_bad"], [4, 0, 0], [4, 2, 0], [21], [0, "rt_nsec_cookie_req"], [9, "rt_nsec_cookie"], [10, 0, 0], [5, "e", "rt_nsec_cookie_req.ck_fatal"], [21], [0, "rt_nsec_cookie_req.ck_fatal"], [15, 7, "rt_nsec_msg_ck"], [7, "rt_fatal"], [0, "rt_nsec_bind_addr"], [15, 7, "rt_nsec_bind_key"], [4, 6, 16], [9, "rt_nsec_env_get"], [10, 0, 0], [5, "e", "rt_nsec_bind_addr.ba_def"], [1, 7, 0], [1, 6, 2], [9, "rt_parse_ipv4"], [10, 0, 0], [5, "l", "rt_nsec_bind_addr.ba_bad"], [21], [0, "rt_nsec_bind_addr.ba_def"], [4, 0, 16777343], [21], [0, "rt_nsec_bind_addr.ba_bad"], [15, 7, "rt_nsec_msg_bind"], [7, "rt_fatal"]].

xa_sys_lowered_nsec_mac() ->
    [[0, "rt_nsec_mac"], [18, 5], [1, 5, 4], [12, 4, 112], [3, 5, -96, 1], [2, 0, 7, 0], [3, 5, -80, 0], [2, 0, 6, 0], [3, 5, -72, 0], [2, 0, 6, 8], [3, 5, -64, 0], [2, 0, 6, 16], [3, 5, -56, 0], [2, 0, 6, 24], [3, 5, -48, 0], [2, 0, 2, 0], [3, 5, -40, 0], [2, 0, 2, 8], [3, 5, -32, 0], [2, 0, 2, 16], [3, 5, -24, 0], [2, 0, 2, 24], [3, 5, -16, 0], [9, "rt_nsec_cookie"], [10, 0, 0], [5, "e", "rt_nsec_mac.mac_f"], [1, 7, 0], [1, 6, 2], [14, 2, 5, -80], [4, 1, 72], [2, 8, 5, -96], [9, "rt_nsec_hmac"], [4, 0, 1], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_mac.mac_f"], [4, 0, 0], [1, 4, 5], [19, 5], [21]].

xa_sys_lowered_nsec_server_hs() ->
    [[0, "rt_nsec_server_hs"], [18, 5], [1, 5, 4], [12, 4, 224], [3, 5, -8, 7], [4, 0, 5], [3, 5, -32, 0], [4, 0, 0], [3, 5, -24, 0], [2, 7, 5, -8], [4, 6, 1], [4, 2, 20], [14, 10, 5, -32], [4, 8, 16], [4, 0, 54], [53], [10, 0, 0], [5, "ne", "rt_nsec_server_hs.shs_f"], [9, "rt_nsec_cookie"], [10, 0, 0], [5, "e", "rt_nsec_server_hs.shs_f"], [16, 0, "rt_nsec_magic"], [3, 5, -80, 0], [14, 7, 5, -72], [4, 6, 32], [4, 2, 0], [4, 0, 318], [53], [10, 0, 32], [5, "ne", "rt_nsec_server_hs.shs_f"], [2, 7, 5, -8], [14, 6, 5, -80], [4, 2, 40], [9, "rt_write_all"], [10, 0, 0], [5, "ne", "rt_nsec_server_hs.shs_f"], [2, 7, 5, -8], [14, 6, 5, -144], [4, 2, 64], [4, 10, 256], [4, 8, 0], [4, 9, 0], [0, "rt_nsec_server_hs.shs_rd"], [4, 0, 45], [53], [10, 0, -4], [5, "e", "rt_nsec_server_hs.shs_rd"], [10, 0, 64], [5, "ne", "rt_nsec_server_hs.shs_f"], [15, 7, "rt_nsec_lbl_c"], [14, 6, 5, -72], [14, 2, 5, -144], [14, 1, 5, -176], [9, "rt_nsec_mac"], [10, 0, 1], [5, "ne", "rt_nsec_server_hs.shs_f"], [14, 7, 5, -176], [14, 6, 5, -112], [4, 2, 32], [9, "rt_nsec_ct_eq"], [10, 0, 1], [5, "ne", "rt_nsec_server_hs.shs_f"], [15, 7, "rt_nsec_lbl_s"], [14, 6, 5, -144], [14, 2, 5, -72], [14, 1, 5, -208], [9, "rt_nsec_mac"], [10, 0, 1], [5, "ne", "rt_nsec_server_hs.shs_f"], [2, 7, 5, -8], [9, "rt_hs_rel"], [10, 0, 0], [5, "e", "rt_nsec_server_hs.shs_f"], [15, 8, "rt_tcp_conn_cnt"], [4, 1, 1], [72, 8, 0, 1], [10, 1, 128], [5, "ae", "rt_nsec_server_hs.shs_cap"], [2, 7, 5, -8], [14, 6, 5, -208], [4, 2, 32], [9, "rt_write_all"], [10, 0, 0], [5, "ne", "rt_nsec_server_hs.shs_fd"], [4, 0, 30], [3, 5, -32, 0], [4, 0, 0], [3, 5, -24, 0], [2, 7, 5, -8], [4, 6, 1], [4, 2, 20], [14, 10, 5, -32], [4, 8, 16], [4, 0, 54], [53], [10, 0, 0], [5, "ne", "rt_nsec_server_hs.shs_fd"], [4, 0, 1], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_server_hs.shs_cap"], [15, 8, "rt_tcp_conn_cnt"], [4, 1, -1], [72, 8, 0, 1], [2, 7, 5, -8], [15, 6, "rt_nsec_magic"], [4, 2, 8], [9, "rt_write_all"], [7, "rt_nsec_server_hs.shs_f"], [0, "rt_nsec_server_hs.shs_fd"], [15, 8, "rt_tcp_conn_cnt"], [4, 1, -1], [72, 8, 0, 1], [0, "rt_nsec_server_hs.shs_f"], [4, 0, 0], [1, 4, 5], [19, 5], [21]].

xa_sys_lowered_nsec_client_hs() ->
    [[0, "rt_nsec_client_hs"], [18, 5], [1, 5, 4], [12, 4, 224], [3, 5, -8, 7], [4, 0, 5], [3, 5, -32, 0], [4, 0, 0], [3, 5, -24, 0], [2, 7, 5, -8], [4, 6, 1], [4, 2, 20], [14, 10, 5, -32], [4, 8, 16], [4, 0, 54], [53], [10, 0, 0], [5, "ne", "rt_nsec_client_hs.chs_f"], [9, "rt_nsec_cookie"], [10, 0, 0], [5, "e", "rt_nsec_client_hs.chs_f"], [2, 7, 5, -8], [14, 6, 5, -80], [4, 2, 40], [4, 10, 256], [4, 8, 0], [4, 9, 0], [0, "rt_nsec_client_hs.chs_rd1"], [4, 0, 45], [53], [10, 0, -4], [5, "e", "rt_nsec_client_hs.chs_rd1"], [10, 0, 40], [5, "ne", "rt_nsec_client_hs.chs_ng"], [2, 0, 5, -80], [16, 1, "rt_nsec_magic"], [22, 0, 1], [5, "ne", "rt_nsec_client_hs.chs_f"], [14, 7, 5, -144], [4, 6, 32], [4, 2, 0], [4, 0, 318], [53], [10, 0, 32], [5, "ne", "rt_nsec_client_hs.chs_f"], [15, 7, "rt_nsec_lbl_c"], [14, 6, 5, -72], [14, 2, 5, -144], [14, 1, 5, -112], [9, "rt_nsec_mac"], [10, 0, 1], [5, "ne", "rt_nsec_client_hs.chs_f"], [2, 7, 5, -8], [14, 6, 5, -144], [4, 2, 64], [9, "rt_write_all"], [10, 0, 0], [5, "ne", "rt_nsec_client_hs.chs_f"], [2, 7, 5, -8], [14, 6, 5, -208], [4, 2, 32], [4, 10, 256], [4, 8, 0], [4, 9, 0], [0, "rt_nsec_client_hs.chs_rd2"], [4, 0, 45], [53], [10, 0, -4], [5, "e", "rt_nsec_client_hs.chs_rd2"], [10, 0, 32], [5, "ne", "rt_nsec_client_hs.chs_r2"], [15, 7, "rt_nsec_lbl_s"], [14, 6, 5, -144], [14, 2, 5, -72], [14, 1, 5, -176], [9, "rt_nsec_mac"], [10, 0, 1], [5, "ne", "rt_nsec_client_hs.chs_f"], [14, 7, 5, -176], [14, 6, 5, -208], [4, 2, 32], [9, "rt_nsec_ct_eq"], [10, 0, 1], [5, "ne", "rt_nsec_client_hs.chs_f"], [4, 0, 0], [3, 5, -32, 0], [4, 0, 0], [3, 5, -24, 0], [2, 7, 5, -8], [4, 6, 1], [4, 2, 20], [14, 10, 5, -32], [4, 8, 16], [4, 0, 54], [53], [10, 0, 0], [5, "ne", "rt_nsec_client_hs.chs_f"], [4, 0, 1], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_client_hs.chs_ng"], [10, 0, 0], [5, "e", "rt_nsec_client_hs.chs_c2"], [5, "g", "rt_nsec_client_hs.chs_c4"], [10, 0, -11], [5, "e", "rt_nsec_client_hs.chs_c3"], [4, 0, 5], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_client_hs.chs_c2"], [4, 0, 2], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_client_hs.chs_c3"], [4, 0, 3], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_client_hs.chs_c4"], [4, 0, 4], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_client_hs.chs_r2"], [10, 0, 0], [5, "le", "rt_nsec_client_hs.chs_f"], [4, 0, 2], [1, 4, 5], [19, 5], [21], [0, "rt_nsec_client_hs.chs_f"], [4, 0, 0], [1, 4, 5], [19, 5], [21]].

xa_sys_lowered_hs_slots() ->
    [[0, "rt_hs_reg"], [15, 8, "rt_hs_slots"], [4, 9, 0], [0, "rt_hs_reg.scan"], [10, 9, 32], [5, "ge", "rt_hs_reg.ev"], [1, 10, 9], [34, 10, 3], [23, 10, 8], [2, 0, 10, 0], [10, 0, 0], [5, "ne", "rt_hs_reg.nx"], [14, 1, 7, 1], [74, 10, 0, 1], [5, "e", "rt_hs_reg.ok"], [0, "rt_hs_reg.nx"], [11, 9, 1], [7, "rt_hs_reg.scan"], [0, "rt_hs_reg.ok"], [4, 0, 1], [21], [0, "rt_hs_reg.ev"], [15, 10, "rt_hs_next"], [4, 1, 1], [72, 10, 0, 1], [31, 1, 31], [1, 9, 1], [4, 2, 0], [0, "rt_hs_reg.evl"], [10, 2, 32], [5, "ge", "rt_hs_reg.fail"], [1, 10, 9], [34, 10, 3], [23, 10, 8], [2, 0, 10, 0], [10, 0, 0], [5, "e", "rt_hs_reg"], [4, 1, 1], [34, 1, 40], [22, 0, 1], [5, "ae", "rt_hs_reg.evn"], [25, 1, 0], [74, 10, 0, 1], [5, "ne", "rt_hs_reg.evr"], [18, 7], [18, 2], [1, 7, 0], [12, 7, 1], [4, 6, 2], [4, 0, 48], [53], [19, 2], [19, 7], [2, 0, 10, 0], [1, 1, 0], [4, 6, 1], [34, 6, 40], [23, 1, 6], [74, 10, 0, 1], [4, 9, 100000], [0, "rt_hs_reg.wt"], [2, 0, 10, 0], [10, 0, 0], [5, "e", "rt_hs_reg.fr"], [4, 0, 24], [53], [12, 9, 1], [5, "ne", "rt_hs_reg.wt"], [0, "rt_hs_reg.fail"], [4, 0, 0], [21], [0, "rt_hs_reg.fr"], [14, 1, 7, 1], [4, 0, 0], [74, 10, 0, 1], [5, "ne", "rt_hs_reg"], [4, 0, 1], [21], [0, "rt_hs_reg.evr"], [11, 2, 1], [7, "rt_hs_reg.evl"], [0, "rt_hs_reg.evn"], [11, 9, 1], [31, 9, 31], [11, 2, 1], [7, "rt_hs_reg.evl"]].

xa_sys_lowered_hs_rel() ->
    [[0, "rt_hs_rel"], [15, 8, "rt_hs_slots"], [4, 9, 0], [0, "rt_hs_rel.s"], [10, 9, 32], [5, "ge", "rt_hs_rel.nf"], [1, 10, 9], [34, 10, 3], [23, 10, 8], [2, 0, 10, 0], [0, "rt_hs_rel.ex"], [14, 1, 7, 1], [22, 0, 1], [5, "e", "rt_hs_rel.hs"], [4, 2, 1], [34, 2, 40], [25, 2, 1], [22, 0, 2], [5, "e", "rt_hs_rel.ev"], [4, 2, 1], [34, 2, 41], [25, 2, 1], [22, 0, 2], [5, "e", "rt_hs_rel.dn"], [11, 9, 1], [7, "rt_hs_rel.s"], [0, "rt_hs_rel.hs"], [4, 2, 0], [74, 10, 0, 2], [5, "ne", "rt_hs_rel.ex"], [4, 0, 1], [21], [0, "rt_hs_rel.ev"], [4, 0, 24], [53], [2, 0, 10, 0], [7, "rt_hs_rel.ex"], [0, "rt_hs_rel.dn"], [4, 2, 0], [73, 10, 0, 2], [0, "rt_hs_rel.nf"], [4, 0, 0], [21]].

xa_sys_lowered_os_cold() ->
    [[0, "rt_os_notstr"], [15, 7, "rt_msg_not_str"], [7, "rt_fatal"], [0, "rt_b_sys_argv"], [4, 1, 1], [9, "rt_sb_chk_cap"], [18, 5], [1, 5, 4], [20, 4], [18, 3], [18, 14], [18, 15], [20, 7], [12, 4, 24], [16, 1, "rt_cli_argc"], [12, 1, 1], [3, 5, -48, 1], [0, "rt_b_sys_argv.loop"], [2, 1, 5, -48], [10, 1, 0], [5, "l", "rt_b_sys_argv.done"], [16, 9, "rt_cli_argv"], [44, 7, 9, 1], [9, "rt_str_from_cstr"], [1, 7, 0], [2, 6, 5, -40], [9, "rt_b_cons"], [3, 5, -40, 0], [2, 1, 5, -48], [12, 1, 1], [3, 5, -48, 1], [7, "rt_b_sys_argv.loop"], [0, "rt_b_sys_argv.done"], [2, 0, 5, -40], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_b_sys_stat"], [4, 1, 2], [9, "rt_sb_chk_cap"], [1, 0, 7], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_os_notstr"], [18, 5], [1, 5, 4], [20, 4], [18, 3], [18, 14], [18, 15], [20, 7], [12, 4, 168], [9, "rt_check_no_nul"], [14, 7, 7, 14], [14, 6, 5, -208], [4, 0, 4], [53], [10, 0, 0], [5, "ge", "rt_b_sys_stat.ok"], [10, 0, -2], [5, "e", "rt_b_sys_stat.nil"], [10, 0, -20], [5, "e", "rt_b_sys_stat.nil"], [10, 0, -36], [5, "e", "rt_b_sys_stat.nil"], [7, "rt_io_err"], [0, "rt_b_sys_stat.ok"], [14, 8, 5, -184], [4, 9, 0], [42, 1, 8, 9], [1, 2, 1], [31, 2, 61440], [4, 7, 7], [10, 2, 16384], [5, "ne", "rt_b_sys_stat.notdir"], [16, 7, "rt_val_t"], [0, "rt_b_sys_stat.notdir"], [4, 6, 7], [9, "rt_b_cons"], [3, 5, -40, 0], [14, 8, 5, -184], [4, 9, 0], [42, 7, 8, 9], [34, 7, 3], [2, 6, 5, -40], [9, "rt_b_cons"], [3, 5, -40, 0], [2, 7, 5, -120], [9, "rt_i64_to_val"], [1, 7, 0], [2, 6, 5, -40], [9, "rt_b_cons"], [3, 5, -40, 0], [2, 7, 5, -160], [9, "rt_i64_to_val"], [1, 7, 0], [2, 6, 5, -40], [9, "rt_b_cons"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_b_sys_stat.nil"], [4, 0, 7], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_b_sys_mkdir"], [4, 1, 4], [9, "rt_sb_chk_cap"], [1, 0, 7], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_os_notstr"], [9, "rt_check_no_nul"], [14, 7, 7, 14], [4, 6, 493], [4, 0, 83], [53], [10, 0, 0], [5, "e", "rt_ret_t"], [10, 0, -17], [5, "e", "rt_ret_t"], [7, "rt_ret_nil"], [0, "rt_b_sys_rename"], [4, 1, 4], [9, "rt_sb_chk_cap"], [1, 0, 7], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_os_notstr"], [1, 0, 6], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_os_notstr"], [9, "rt_check_no_nul"], [18, 7], [1, 7, 6], [9, "rt_check_no_nul"], [19, 7], [14, 7, 7, 14], [14, 6, 6, 14], [4, 0, 82], [53], [10, 0, 0], [5, "e", "rt_ret_t"], [7, "rt_ret_nil"], [0, "rt_b_sys_unlink"], [4, 1, 4], [9, "rt_sb_chk_cap"], [1, 0, 7], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_os_notstr"], [9, "rt_check_no_nul"], [14, 7, 7, 14], [4, 0, 87], [53], [10, 0, 0], [5, "e", "rt_ret_t"], [7, "rt_ret_nil"], [0, "rt_b_sys_time_ns"], [4, 1, 1], [9, "rt_sb_chk_cap"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 7, 1], [14, 6, 5, -48], [4, 0, 228], [53], [2, 7, 5, -48], [4, 1, 1000000000], [37, 7, 1], [2, 2, 5, -40], [23, 7, 2], [9, "rt_u64_to_val"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_b_sys_readdir"], [4, 1, 2], [9, "rt_sb_chk_cap"], [1, 0, 7], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_os_notstr"], [18, 5], [1, 5, 4], [20, 4], [18, 3], [18, 14], [18, 15], [20, 7], [12, 4, 4120], [9, "rt_check_no_nul"], [14, 7, 7, 14], [4, 6, 589824], [4, 2, 0], [4, 0, 2], [53], [10, 0, 0], [5, "l", "rt_b_sys_readdir.fail"], [3, 5, -48, 0], [1, 8, 0], [11, 8, 1], [71, 65520, 8], [0, "rt_b_sys_readdir.outer"], [2, 7, 5, -48], [14, 6, 5, -4160], [4, 2, 4096], [4, 0, 217], [53], [10, 0, 0], [5, "le", "rt_b_sys_readdir.close"], [3, 5, -56, 0], [4, 0, 0], [3, 5, -64, 0], [0, "rt_b_sys_readdir.inner"], [2, 8, 5, -64], [2, 9, 5, -56], [22, 8, 9], [5, "ge", "rt_b_sys_readdir.outer"], [14, 10, 5, -4160], [23, 10, 8], [38, 1, 10, 16], [38, 2, 10, 17], [34, 2, 8], [25, 1, 2], [10, 1, 0], [5, "le", "rt_b_sys_readdir.outer"], [23, 8, 1], [3, 5, -64, 8], [14, 7, 10, 19], [38, 0, 7, 0], [10, 0, 46], [5, "ne", "rt_b_sys_readdir.add"], [38, 0, 7, 1], [10, 0, 0], [5, "e", "rt_b_sys_readdir.inner"], [10, 0, 46], [5, "ne", "rt_b_sys_readdir.add"], [38, 0, 7, 2], [10, 0, 0], [5, "e", "rt_b_sys_readdir.inner"], [0, "rt_b_sys_readdir.add"], [9, "rt_str_from_cstr"], [1, 7, 0], [2, 6, 5, -40], [9, "rt_b_cons"], [3, 5, -40, 0], [7, "rt_b_sys_readdir.inner"], [0, "rt_b_sys_readdir.close"], [4, 8, 0], [71, 65520, 8], [2, 7, 5, -48], [4, 0, 3], [53], [2, 0, 5, -40], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_b_sys_readdir.fail"], [4, 0, 7], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_os_close_gt2"], [10, 7, 2], [5, "le", "rt_os_close_gt2.ret"], [4, 0, 3], [53], [0, "rt_os_close_gt2.ret"], [21], [0, "rt_os_mmap_buf"], [1, 6, 7], [4, 7, 0], [4, 2, 3], [4, 10, 34], [4, 8, -1], [4, 9, 0], [4, 0, 9], [53], [21], [0, "rt_os_grow_buf"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 48], [3, 5, -40, 7], [3, 5, -48, 6], [3, 5, -56, 2], [34, 2, 1], [3, 5, -72, 2], [1, 7, 2], [10, 7, 0], [5, "le", "rt_os_grow_buf.fail"], [70, 0, 320], [10, 0, 2], [5, "ne", "rt_os_grow_buf.sbok"], [1, 10, 12], [70, 11, 408], [24, 10, 11], [70, 11, 336], [22, 10, 11], [5, "a", "rt_os_grow_buf.sbfail"], [24, 11, 10], [22, 7, 11], [5, "a", "rt_os_grow_buf.sbfail"], [22, 1, 11], [5, "a", "rt_os_grow_buf.sbfail"], [1, 0, 7], [23, 0, 1], [22, 0, 11], [5, "a", "rt_os_grow_buf.sbfail"], [0, "rt_os_grow_buf.sbok"], [1, 6, 7], [4, 0, 9], [4, 7, 0], [4, 2, 3], [4, 10, 34], [4, 8, -1], [4, 9, 0], [53], [10, 0, 0], [5, "g", "rt_os_grow_buf.ok"], [0, "rt_os_grow_buf.fail"], [4, 0, -1], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_os_grow_buf.sbfail"], [4, 0, -2], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_os_grow_buf.ok"], [3, 5, -64, 0], [1, 7, 0], [2, 6, 5, -40], [2, 1, 5, -48], [9, "rt_memcpy_fast"], [2, 7, 5, -40], [2, 6, 5, -56], [4, 0, 11], [53], [2, 0, 5, -64], [2, 2, 5, -72], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_sexec_try_pfx"], [1, 8, 2], [1, 9, 7], [0, "rt_sexec_try_pfx.l1"], [38, 0, 9, 0], [10, 0, 0], [5, "e", "rt_sexec_try_pfx.l2"], [39, 8, 0, 0], [11, 9, 1], [11, 8, 1], [7, "rt_sexec_try_pfx.l1"], [0, "rt_sexec_try_pfx.l2"], [38, 0, 6, 0], [39, 8, 0, 0], [10, 0, 0], [5, "e", "rt_sexec_try_pfx.go"], [11, 6, 1], [11, 8, 1], [7, "rt_sexec_try_pfx.l2"], [0, "rt_sexec_try_pfx.go"], [1, 7, 2], [1, 6, 1], [16, 2, "rt_cli_envp"], [4, 0, 59], [53], [21], [0, "rt_b_sys_exec"], [4, 1, 8], [9, "rt_sb_chk_cap"], [1, 0, 6], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_os_notstr"], [1, 0, 7], [31, 0, 7], [10, 0, 1], [5, "ne", "rt_err_pair"], [18, 5], [1, 5, 4], [20, 6], [18, 3], [18, 14], [18, 15], [20, 7], [20, 7], [20, 7], [12, 4, 2712], [3, 5, -40, 6], [14, 8, 5, -2768], [4, 9, 0], [0, "rt_b_sys_exec.avloop"], [1, 0, 7], [31, 0, 7], [10, 0, 1], [5, "ne", "rt_b_sys_exec.avend"], [10, 9, 256], [5, "ge", "rt_prim_oob"], [2, 10, 7, 7], [1, 0, 10], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_os_notstr"], [18, 7], [18, 8], [18, 9], [1, 7, 10], [9, "rt_check_no_nul"], [19, 9], [19, 8], [19, 7], [14, 10, 10, 14], [45, 8, 9, 10], [11, 9, 1], [2, 7, 7, 15], [7, "rt_b_sys_exec.avloop"], [0, "rt_b_sys_exec.avend"], [10, 7, 7], [5, "ne", "rt_err_pair"], [4, 10, 0], [45, 8, 9, 10], [14, 7, 5, -64], [4, 6, 524288], [4, 0, 293], [53], [10, 0, 0], [5, "l", "rt_io_err"], [14, 7, 5, -72], [4, 6, 524288], [4, 0, 293], [53], [10, 0, 0], [5, "l", "rt_b_sys_exec.err_p1"], [14, 7, 5, -80], [4, 6, 524288], [4, 0, 293], [53], [10, 0, 0], [5, "l", "rt_b_sys_exec.err_p2"], [4, 0, 57], [53], [10, 0, 0], [5, "l", "rt_b_sys_exec.err_p3"], [10, 0, 0], [5, "ne", "rt_b_sys_exec.parent"], [14, 8, 5, -64], [4, 9, 0], [42, 7, 8, 9], [4, 6, 0], [4, 0, 33], [53], [14, 8, 5, -72], [4, 9, 1], [42, 7, 8, 9], [4, 6, 1], [4, 0, 33], [53], [14, 8, 5, -80], [4, 9, 1], [42, 7, 8, 9], [4, 6, 2], [4, 0, 33], [53], [14, 8, 5, -64], [4, 9, 0], [42, 7, 8, 9], [9, "rt_os_close_gt2"], [14, 8, 5, -64], [4, 9, 1], [42, 7, 8, 9], [9, "rt_os_close_gt2"], [14, 8, 5, -72], [4, 9, 0], [42, 7, 8, 9], [9, "rt_os_close_gt2"], [14, 8, 5, -72], [4, 9, 1], [42, 7, 8, 9], [9, "rt_os_close_gt2"], [14, 8, 5, -80], [4, 9, 0], [42, 7, 8, 9], [9, "rt_os_close_gt2"], [14, 8, 5, -80], [4, 9, 1], [42, 7, 8, 9], [9, "rt_os_close_gt2"], [4, 0, 0], [3, 5, -216, 0], [3, 5, -208, 0], [3, 5, -200, 0], [3, 5, -192, 0], [4, 7, 13], [14, 6, 5, -216], [4, 2, 0], [4, 10, 8], [4, 0, 13], [53], [4, 7, 25], [14, 6, 5, -216], [4, 2, 0], [4, 10, 8], [4, 0, 13], [53], [2, 8, 5, -2768], [4, 9, 0], [0, "rt_b_sys_exec.slash"], [40, 0, 8, 9], [10, 0, 0], [5, "e", "rt_b_sys_exec.path"], [10, 0, 47], [5, "e", "rt_b_sys_exec.verbatim"], [11, 9, 1], [10, 9, 480], [5, "g", "rt_b_sys_exec.cdie"], [7, "rt_b_sys_exec.slash"], [0, "rt_b_sys_exec.verbatim"], [2, 7, 5, -2768], [14, 6, 5, -2768], [16, 2, "rt_cli_envp"], [4, 0, 59], [53], [7, "rt_b_sys_exec.cdie"], [0, "rt_b_sys_exec.path"], [10, 9, 0], [5, "e", "rt_b_sys_exec.cdie"], [15, 7, "rt_cstr_pfx_usrbin"], [2, 6, 5, -2768], [14, 2, 5, -696], [14, 1, 5, -2768], [9, "rt_sexec_try_pfx"], [15, 7, "rt_cstr_pfx_bin"], [2, 6, 5, -2768], [14, 2, 5, -696], [14, 1, 5, -2768], [9, "rt_sexec_try_pfx"], [15, 7, "rt_cstr_pfx_usrlocbin"], [2, 6, 5, -2768], [14, 2, 5, -696], [14, 1, 5, -2768], [9, "rt_sexec_try_pfx"], [0, "rt_b_sys_exec.cdie"], [2, 8, 5, -2768], [4, 9, 0], [4, 10, 0], [0, "rt_b_sys_exec.nl"], [40, 0, 8, 9], [10, 0, 0], [5, "e", "rt_b_sys_exec.nl_done"], [10, 0, 47], [5, "ne", "rt_b_sys_exec.nlc"], [4, 10, 1], [0, "rt_b_sys_exec.nlc"], [11, 9, 1], [7, "rt_b_sys_exec.nl"], [0, "rt_b_sys_exec.nl_done"], [4, 7, 2], [15, 6, "rt_msg_sexec_pre"], [4, 2, 26], [4, 0, 1], [53], [4, 7, 2], [1, 6, 8], [1, 2, 9], [4, 0, 1], [53], [10, 10, 0], [5, "e", "rt_b_sys_exec.hint"], [15, 6, "rt_msg_sexec_post2"], [4, 2, 2], [7, "rt_b_sys_exec.dgw"], [0, "rt_b_sys_exec.hint"], [15, 6, "rt_msg_sexec_post"], [4, 2, 89], [0, "rt_b_sys_exec.dgw"], [4, 7, 2], [4, 0, 1], [53], [4, 7, 127], [4, 0, 231], [53], [0, "rt_b_sys_exec.err_p3"], [14, 8, 5, -80], [4, 9, 0], [42, 7, 8, 9], [4, 0, 3], [53], [14, 8, 5, -80], [4, 9, 1], [42, 7, 8, 9], [4, 0, 3], [53], [0, "rt_b_sys_exec.err_p2"], [14, 8, 5, -72], [4, 9, 0], [42, 7, 8, 9], [4, 0, 3], [53], [14, 8, 5, -72], [4, 9, 1], [42, 7, 8, 9], [4, 0, 3], [53], [0, "rt_b_sys_exec.err_p1"], [14, 8, 5, -64], [4, 9, 0], [42, 7, 8, 9], [4, 0, 3], [53], [14, 8, 5, -64], [4, 9, 1], [42, 7, 8, 9], [4, 0, 3], [53], [7, "rt_io_err"], [0, "rt_b_sys_exec.parent"], [3, 5, -88, 0], [14, 8, 5, -64], [4, 9, 0], [42, 7, 8, 9], [4, 0, 3], [53], [14, 8, 5, -72], [4, 9, 1], [42, 7, 8, 9], [4, 0, 3], [53], [14, 8, 5, -80], [4, 9, 1], [42, 7, 8, 9], [4, 0, 3], [53], [2, 8, 5, -40], [2, 9, 8, 6], [3, 5, -248, 9], [4, 0, 0], [3, 5, -240, 0], [10, 9, 0], [5, "le", "rt_b_sys_exec.in_empty"], [14, 10, 5, -64], [4, 11, 1], [42, 7, 10, 11], [4, 6, 4], [4, 2, 2048], [4, 0, 72], [53], [4, 0, 1], [3, 5, -232, 0], [7, "rt_b_sys_exec.alloc_io"], [0, "rt_b_sys_exec.in_empty"], [14, 10, 5, -64], [4, 11, 1], [42, 7, 10, 11], [4, 0, 3], [53], [4, 0, 0], [3, 5, -232, 0], [0, "rt_b_sys_exec.alloc_io"], [4, 0, 1], [3, 5, -152, 0], [3, 5, -160, 0], [4, 0, 0], [3, 5, -104, 0], [3, 5, -112, 0], [3, 5, -120, 0], [3, 5, -128, 0], [3, 5, -136, 0], [3, 5, -144, 0], [4, 7, 65536], [9, "rt_os_mmap_buf"], [10, 0, 0], [5, "le", "rt_b_sys_exec.alloc_err"], [3, 5, -104, 0], [4, 0, 65536], [3, 5, -120, 0], [4, 7, 65536], [9, "rt_os_mmap_buf"], [10, 0, 0], [5, "le", "rt_b_sys_exec.alloc_err"], [3, 5, -128, 0], [4, 0, 65536], [3, 5, -144, 0], [7, "rt_b_sys_exec.poll"], [0, "rt_b_sys_exec.alloc_err"], [4, 0, -1], [7, "rt_b_sys_exec.grow_err"], [0, "rt_b_sys_exec.poll"], [2, 0, 5, -152], [2, 1, 5, -160], [25, 0, 1], [2, 1, 5, -232], [25, 0, 1], [10, 0, 0], [5, "e", "rt_b_sys_exec.wait"], [14, 8, 5, -224], [2, 0, 5, -152], [10, 0, 0], [5, "e", "rt_b_sys_exec.p0_cl"], [14, 10, 5, -72], [4, 9, 0], [42, 0, 10, 9], [43, 8, 9, 0], [4, 9, 1], [4, 0, 1], [43, 8, 9, 0], [7, "rt_b_sys_exec.p1_set"], [0, "rt_b_sys_exec.p0_cl"], [4, 9, 0], [4, 0, -1], [43, 8, 9, 0], [4, 9, 1], [4, 0, 0], [43, 8, 9, 0], [0, "rt_b_sys_exec.p1_set"], [2, 0, 5, -160], [10, 0, 0], [5, "e", "rt_b_sys_exec.p1_cl"], [14, 10, 5, -80], [4, 9, 0], [42, 0, 10, 9], [4, 9, 2], [43, 8, 9, 0], [4, 9, 3], [4, 0, 1], [43, 8, 9, 0], [7, "rt_b_sys_exec.p2_set"], [0, "rt_b_sys_exec.p1_cl"], [4, 9, 2], [4, 0, -1], [43, 8, 9, 0], [4, 9, 3], [4, 0, 0], [43, 8, 9, 0], [0, "rt_b_sys_exec.p2_set"], [2, 0, 5, -232], [10, 0, 0], [5, "e", "rt_b_sys_exec.p2_cl"], [14, 10, 5, -64], [4, 9, 1], [42, 0, 10, 9], [4, 9, 4], [43, 8, 9, 0], [4, 9, 5], [4, 0, 4], [43, 8, 9, 0], [7, "rt_b_sys_exec.dopoll"], [0, "rt_b_sys_exec.p2_cl"], [4, 9, 4], [4, 0, -1], [43, 8, 9, 0], [4, 9, 5], [4, 0, 0], [43, 8, 9, 0], [0, "rt_b_sys_exec.dopoll"], [14, 7, 5, -224], [4, 6, 3], [4, 2, -1], [4, 0, 7], [53], [10, 0, -4], [5, "e", "rt_b_sys_exec.poll"], [10, 0, 0], [5, "l", "rt_b_sys_exec.pabort"], [2, 0, 5, -232], [10, 0, 0], [5, "e", "rt_b_sys_exec.chk_out"], [14, 8, 5, -224], [4, 9, 5], [42, 0, 8, 9], [35, 0, 16], [10, 0, 0], [5, "e", "rt_b_sys_exec.chk_out"], [2, 2, 5, -248], [2, 1, 5, -240], [24, 2, 1], [10, 2, 0], [5, "le", "rt_b_sys_exec.cl_in"], [2, 6, 5, -40], [14, 6, 6, 14], [23, 6, 1], [14, 10, 5, -64], [4, 11, 1], [42, 7, 10, 11], [4, 0, 1], [53], [10, 0, -4], [5, "e", "rt_b_sys_exec.chk_out"], [10, 0, -11], [5, "e", "rt_b_sys_exec.chk_out"], [10, 0, 0], [5, "le", "rt_b_sys_exec.cl_in"], [2, 1, 5, -240], [23, 1, 0], [3, 5, -240, 1], [2, 2, 5, -248], [22, 1, 2], [5, "b", "rt_b_sys_exec.chk_out"], [0, "rt_b_sys_exec.cl_in"], [14, 10, 5, -64], [4, 11, 1], [42, 7, 10, 11], [4, 0, 3], [53], [4, 0, 0], [3, 5, -232, 0], [0, "rt_b_sys_exec.chk_out"], [2, 0, 5, -152], [10, 0, 0], [5, "e", "rt_b_sys_exec.chk_err"], [14, 8, 5, -224], [4, 9, 1], [42, 0, 8, 9], [35, 0, 16], [10, 0, 0], [5, "e", "rt_b_sys_exec.chk_err"], [2, 8, 5, -112], [11, 8, 4096], [2, 9, 5, -120], [22, 8, 9], [5, "be", "rt_b_sys_exec.rd_out"], [2, 7, 5, -104], [2, 6, 5, -112], [2, 2, 5, -120], [2, 1, 5, -144], [9, "rt_os_grow_buf"], [10, 0, 0], [5, "le", "rt_b_sys_exec.grow_err"], [3, 5, -104, 0], [3, 5, -120, 2], [0, "rt_b_sys_exec.rd_out"], [14, 8, 5, -72], [4, 9, 0], [42, 7, 8, 9], [2, 6, 5, -104], [2, 8, 5, -112], [23, 6, 8], [4, 2, 4096], [4, 0, 0], [53], [10, 0, -4], [5, "e", "rt_b_sys_exec.chk_err"], [10, 0, 0], [5, "le", "rt_b_sys_exec.cl_out"], [2, 8, 5, -112], [23, 8, 0], [3, 5, -112, 8], [7, "rt_b_sys_exec.chk_err"], [0, "rt_b_sys_exec.cl_out"], [14, 8, 5, -72], [4, 9, 0], [42, 7, 8, 9], [4, 0, 3], [53], [4, 0, 0], [3, 5, -152, 0], [0, "rt_b_sys_exec.chk_err"], [2, 0, 5, -160], [10, 0, 0], [5, "e", "rt_b_sys_exec.poll"], [14, 8, 5, -224], [4, 9, 3], [42, 0, 8, 9], [35, 0, 16], [10, 0, 0], [5, "e", "rt_b_sys_exec.poll"], [2, 8, 5, -136], [11, 8, 4096], [2, 9, 5, -144], [22, 8, 9], [5, "be", "rt_b_sys_exec.rd_err"], [2, 7, 5, -128], [2, 6, 5, -136], [2, 2, 5, -144], [2, 1, 5, -120], [9, "rt_os_grow_buf"], [10, 0, 0], [5, "le", "rt_b_sys_exec.grow_err"], [3, 5, -128, 0], [3, 5, -144, 2], [0, "rt_b_sys_exec.rd_err"], [14, 8, 5, -80], [4, 9, 0], [42, 7, 8, 9], [2, 6, 5, -128], [2, 8, 5, -136], [23, 6, 8], [4, 2, 4096], [4, 0, 0], [53], [10, 0, -4], [5, "e", "rt_b_sys_exec.poll"], [10, 0, 0], [5, "le", "rt_b_sys_exec.cl_err"], [2, 8, 5, -136], [23, 8, 0], [3, 5, -136, 8], [7, "rt_b_sys_exec.poll"], [0, "rt_b_sys_exec.cl_err"], [14, 8, 5, -80], [4, 9, 0], [42, 7, 8, 9], [4, 0, 3], [53], [4, 0, 0], [3, 5, -160, 0], [7, "rt_b_sys_exec.poll"], [0, "rt_b_sys_exec.grow_err"], [3, 5, -168, 0], [2, 0, 5, -232], [10, 0, 0], [5, "e", "rt_b_sys_exec.c1"], [14, 8, 5, -64], [4, 9, 1], [42, 7, 8, 9], [4, 0, 3], [53], [0, "rt_b_sys_exec.c1"], [2, 0, 5, -152], [10, 0, 0], [5, "e", "rt_b_sys_exec.c2"], [14, 8, 5, -72], [4, 9, 0], [42, 7, 8, 9], [4, 0, 3], [53], [0, "rt_b_sys_exec.c2"], [2, 0, 5, -160], [10, 0, 0], [5, "e", "rt_b_sys_exec.kill"], [14, 8, 5, -80], [4, 9, 0], [42, 7, 8, 9], [4, 0, 3], [53], [0, "rt_b_sys_exec.kill"], [2, 7, 5, -88], [4, 6, 9], [4, 0, 62], [53], [0, "rt_b_sys_exec.w4"], [2, 7, 5, -88], [14, 6, 5, -96], [4, 2, 0], [4, 10, 0], [4, 0, 61], [53], [10, 0, -4], [5, "e", "rt_b_sys_exec.w4"], [2, 7, 5, -104], [10, 7, 0], [5, "e", "rt_b_sys_exec.u1"], [2, 6, 5, -120], [4, 0, 11], [53], [0, "rt_b_sys_exec.u1"], [2, 7, 5, -128], [10, 7, 0], [5, "e", "rt_b_sys_exec.u2"], [2, 6, 5, -144], [4, 0, 11], [53], [0, "rt_b_sys_exec.u2"], [2, 0, 5, -168], [10, 0, -2], [5, "e", "rt_sandbox_mem_err"], [7, "rt_io_err"], [0, "rt_b_sys_exec.pabort"], [2, 0, 5, -232], [10, 0, 0], [5, "e", "rt_b_sys_exec.pa0"], [14, 8, 5, -64], [4, 9, 1], [42, 7, 8, 9], [4, 0, 3], [53], [0, "rt_b_sys_exec.pa0"], [2, 0, 5, -152], [10, 0, 0], [5, "e", "rt_b_sys_exec.pa2"], [14, 8, 5, -72], [4, 9, 0], [42, 7, 8, 9], [4, 0, 3], [53], [0, "rt_b_sys_exec.pa2"], [2, 0, 5, -160], [10, 0, 0], [5, "e", "rt_b_sys_exec.wait"], [14, 8, 5, -80], [4, 9, 0], [42, 7, 8, 9], [4, 0, 3], [53], [0, "rt_b_sys_exec.wait"], [4, 0, 0], [3, 5, -96, 0], [0, "rt_b_sys_exec.sexec_w4"], [2, 7, 5, -88], [14, 6, 5, -96], [4, 2, 0], [4, 10, 0], [4, 0, 61], [53], [10, 0, -4], [5, "e", "rt_b_sys_exec.sexec_w4"], [14, 8, 5, -96], [4, 9, 0], [42, 0, 8, 9], [1, 1, 0], [31, 1, 127], [10, 1, 0], [5, "ne", "rt_b_sys_exec.sig"], [35, 0, 8], [31, 0, 255], [7, "rt_b_sys_exec.rcok"], [0, "rt_b_sys_exec.sig"], [1, 0, 1], [61, 0], [0, "rt_b_sys_exec.rcok"], [3, 5, -168, 0], [70, 0, 504], [10, 0, 0], [5, "e", "rt_b_sys_exec.stkok"], [11, 0, 512], [22, 4, 0], [5, "be", "rt_b_sys_exec.fin_stk"], [0, "rt_b_sys_exec.stkok"], [2, 8, 5, -112], [10, 8, 536870880], [5, "a", "rt_b_sys_exec.fin_oob"], [2, 9, 5, -136], [10, 9, 536870880], [5, "a", "rt_b_sys_exec.fin_oob"], [70, 0, 320], [10, 0, 2], [5, "ne", "rt_b_sys_exec.mkstrs"], [23, 8, 9], [11, 8, 256], [1, 10, 12], [70, 11, 408], [24, 10, 11], [70, 11, 336], [22, 10, 11], [5, "a", "rt_b_sys_exec.fin_oom"], [24, 11, 10], [22, 8, 11], [5, "be", "rt_b_sys_exec.mkstrs"], [0, "rt_b_sys_exec.fin_oom"], [15, 8, "rt_sandbox_mem_err"], [7, "rt_b_sys_exec.fin_unmap"], [0, "rt_b_sys_exec.fin_stk"], [15, 8, "rt_sb_stack_err"], [7, "rt_b_sys_exec.fin_unmap"], [0, "rt_b_sys_exec.fin_oob"], [15, 8, "rt_prim_oob"], [0, "rt_b_sys_exec.fin_unmap"], [3, 5, -168, 8], [2, 7, 5, -104], [2, 6, 5, -120], [4, 0, 11], [53], [2, 7, 5, -128], [2, 6, 5, -144], [4, 0, 11], [53], [2, 11, 5, -168], [60, 11], [0, "rt_b_sys_exec.mkstrs"], [2, 0, 5, -136], [10, 0, 0], [5, "ne", "rt_b_sys_exec.m_out"], [2, 7, 5, -128], [2, 6, 5, -144], [4, 0, 11], [53], [4, 0, 0], [3, 5, -128, 0], [3, 5, -144, 0], [0, "rt_b_sys_exec.m_out"], [2, 7, 5, -104], [71, 88, 7], [2, 8, 5, -120], [71, 312, 8], [2, 6, 5, -112], [9, "rt_str_from_buf"], [3, 5, -48, 0], [4, 8, 0], [71, 88, 8], [71, 312, 8], [2, 7, 5, -104], [2, 6, 5, -120], [4, 0, 11], [53], [2, 7, 5, -128], [10, 7, 0], [5, "ne", "rt_b_sys_exec.m_err"], [16, 0, "rt_val_empty_str"], [3, 5, -56, 0], [7, "rt_b_sys_exec.m_done"], [0, "rt_b_sys_exec.m_err"], [71, 88, 7], [2, 8, 5, -144], [71, 312, 8], [2, 6, 5, -136], [9, "rt_str_from_buf"], [3, 5, -56, 0], [4, 8, 0], [71, 88, 8], [71, 312, 8], [2, 7, 5, -128], [2, 6, 5, -144], [4, 0, 11], [53], [0, "rt_b_sys_exec.m_done"], [2, 7, 5, -56], [4, 6, 7], [9, "rt_b_cons"], [2, 7, 5, -48], [1, 6, 0], [9, "rt_b_cons"], [2, 7, 5, -168], [34, 7, 3], [1, 6, 0], [9, "rt_b_cons"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]].

xa_sys_lowered_ux_write_bounded() ->
    [[0, "rt_b_unix_write_bounded"], [9, "rt_ux_sb_chk"], [1, 0, 7], [25, 0, 2], [13, 0, 7], [5, "ne", "rt_ux_notnum"], [1, 0, 6], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_os_notstr"], [36, 7, 3], [36, 2, 3], [10, 2, 1], [5, "l", "rt_prim_oob"], [10, 2, 60000], [5, "g", "rt_prim_oob"], [77, 2, 2, 1000000], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 72], [3, 5, -80, 2], [9, "rt_ux_fd_pin"], [10, 0, 0], [5, "l", "rt_b_unix_write_bounded.nil"], [3, 5, -40, 0], [4, 8, 17179869184], [25, 8, 0], [3, 5, -88, 8], [2, 2, 6, 6], [3, 5, -64, 2], [14, 6, 6, 14], [3, 5, -48, 6], [9, "rt_ux_now_ns"], [10, 0, 0], [5, "l", "rt_b_unix_write_bounded.close"], [2, 2, 5, -80], [23, 0, 2], [5, "o", "rt_b_unix_write_bounded.close"], [3, 5, -80, 0], [0, "rt_b_unix_write_bounded.loop"], [9, "rt_ux_time_left"], [10, 0, 0], [5, "le", "rt_b_unix_write_bounded.close"], [2, 2, 5, -64], [10, 2, 0], [5, "e", "rt_b_unix_write_bounded.ok"], [2, 7, 5, -40], [2, 6, 5, -48], [4, 10, 16448], [4, 8, 0], [4, 9, 0], [4, 0, 44], [53], [10, 0, -4], [5, "e", "rt_b_unix_write_bounded.loop"], [10, 0, -11], [5, "e", "rt_b_unix_write_bounded.poll"], [10, 0, 0], [5, "le", "rt_b_unix_write_bounded.close"], [2, 1, 5, -48], [23, 1, 0], [3, 5, -48, 1], [2, 2, 5, -64], [24, 2, 0], [3, 5, -64, 2], [5, "e", "rt_b_unix_write_bounded.ok"], [7, "rt_b_unix_write_bounded.loop"], [0, "rt_b_unix_write_bounded.poll"], [9, "rt_ux_time_left"], [10, 0, 0], [5, "le", "rt_b_unix_write_bounded.close"], [9, "rt_ux_poll_with_timeout"], [10, 0, -4], [5, "e", "rt_b_unix_write_bounded.loop"], [10, 0, 0], [5, "g", "rt_b_unix_write_bounded.loop"], [0, "rt_b_unix_write_bounded.close"], [9, "rt_ux_release_line"], [0, "rt_b_unix_write_bounded.nil"], [4, 0, 7], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21], [0, "rt_b_unix_write_bounded.ok"], [9, "rt_ux_release_line"], [16, 0, "rt_val_t"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]].

xa_sys_lowered_ux_write_close() ->
    [[0, "rt_b_unix_write"], [9, "rt_ux_sb_chk"], [13, 7, 7], [5, "ne", "rt_ux_notnum"], [1, 0, 6], [31, 0, 7], [10, 0, 2], [5, "ne", "rt_os_notstr"], [36, 7, 3], [9, "rt_ux_fd_pin"], [10, 0, 0], [5, "l", "rt_ret_nil"], [1, 7, 0], [2, 2, 6, 6], [14, 6, 6, 14], [0, "rt_b_unix_write.loop"], [10, 2, 0], [5, "le", "rt_b_unix_write.ok"], [4, 10, 16384], [4, 8, 0], [4, 9, 0], [4, 0, 44], [53], [10, 0, -4], [5, "e", "rt_b_unix_write.loop"], [10, 0, 0], [5, "le", "rt_b_unix_write.failed"], [23, 6, 0], [24, 2, 0], [7, "rt_b_unix_write.loop"], [0, "rt_b_unix_write.ok"], [4, 0, 3], [53], [7, "rt_ret_t"], [0, "rt_b_unix_write.failed"], [4, 0, 3], [53], [7, "rt_ret_nil"], [0, "rt_b_unix_close"], [9, "rt_ux_sb_chk"], [13, 7, 7], [5, "ne", "rt_ux_notnum"], [36, 7, 3], [9, "rt_ux_fd_remove"], [10, 0, 0], [5, "l", "rt_ret_nil"], [1, 7, 0], [4, 0, 3], [53], [7, "rt_ret_t"]].

xa_sys_lowered_f64_el() ->
    [[0, "rt_el_scan"], [2, 6, 7, 6], [14, 7, 7, 14], [23, 6, 7], [4, 11, 0], [0, "rt_el_scan.ws"], [22, 7, 6], [5, "ae", "rt_el_scan.fail"], [38, 0, 7, 0], [10, 0, 32], [5, "e", "rt_el_scan.wsn"], [10, 0, 10], [5, "e", "rt_el_scan.wsn"], [10, 0, 9], [5, "e", "rt_el_scan.wsn"], [10, 0, 13], [5, "ne", "rt_el_scan.sign"], [0, "rt_el_scan.wsn"], [11, 7, 1], [7, "rt_el_scan.ws"], [0, "rt_el_scan.sign"], [10, 0, 45], [5, "ne", "rt_el_scan.plus"], [4, 11, 1], [11, 7, 1], [7, "rt_el_scan.dig0"], [0, "rt_el_scan.plus"], [10, 0, 43], [5, "ne", "rt_el_scan.dig0"], [11, 7, 1], [0, "rt_el_scan.dig0"], [3, 5, -88, 11], [4, 8, 0], [4, 9, 0], [4, 10, 0], [4, 1, 0], [4, 11, 0], [0, "rt_el_scan.il"], [9, "rt_sandbox_tick"], [22, 7, 6], [5, "ae", "rt_el_scan.exp0"], [38, 0, 7, 0], [12, 0, 48], [10, 0, 9], [5, "a", "rt_el_scan.dot"], [9, "rt_el_scan.dg"], [11, 7, 1], [7, "rt_el_scan.il"], [0, "rt_el_scan.dot"], [38, 0, 7, 0], [10, 0, 46], [5, "ne", "rt_el_scan.exp0"], [11, 7, 1], [0, "rt_el_scan.fl"], [9, "rt_sandbox_tick"], [22, 7, 6], [5, "ae", "rt_el_scan.exp0"], [38, 0, 7, 0], [12, 0, 48], [10, 0, 9], [5, "a", "rt_el_scan.exp0"], [11, 1, 1], [9, "rt_el_scan.dg"], [11, 7, 1], [7, "rt_el_scan.fl"], [0, "rt_el_scan.exp0"], [4, 2, 0], [22, 7, 6], [5, "ae", "rt_el_scan.expdone"], [38, 0, 7, 0], [10, 0, 101], [5, "e", "rt_el_scan.expgo"], [10, 0, 69], [5, "ne", "rt_el_scan.expdone"], [0, "rt_el_scan.expgo"], [11, 7, 1], [4, 9, 0], [22, 7, 6], [5, "ae", "rt_el_scan.expdone"], [38, 0, 7, 0], [10, 0, 45], [5, "ne", "rt_el_scan.ep"], [4, 9, 1], [11, 7, 1], [7, "rt_el_scan.el"], [0, "rt_el_scan.ep"], [10, 0, 43], [5, "ne", "rt_el_scan.el"], [11, 7, 1], [0, "rt_el_scan.el"], [22, 7, 6], [5, "ae", "rt_el_scan.exd"], [38, 0, 7, 0], [12, 0, 48], [10, 0, 9], [5, "a", "rt_el_scan.exd"], [10, 2, 1000000], [5, "g", "rt_el_scan.fail"], [77, 2, 2, 10], [23, 2, 0], [11, 7, 1], [7, "rt_el_scan.el"], [0, "rt_el_scan.exd"], [28, 9, 9], [5, "e", "rt_el_scan.expdone"], [61, 2], [0, "rt_el_scan.expdone"], [24, 2, 1], [23, 2, 10], [28, 8, 8], [5, "e", "rt_el_scan.fail"], [10, 2, 308], [5, "g", "rt_el_scan.inf"], [10, 2, -342], [5, "l", "rt_el_scan.zero"], [1, 1, 2], [1, 7, 8], [3, 5, -96, 11], [3, 5, -104, 1], [3, 5, -112, 7], [9, "rt_el_scan.core"], [10, 0, -1], [5, "e", "rt_el_scan.fail"], [2, 2, 5, -96], [28, 2, 2], [5, "e", "rt_el_scan.sapply"], [3, 5, -120, 0], [2, 7, 5, -112], [11, 7, 1], [2, 1, 5, -104], [9, "rt_el_scan.core"], [2, 2, 5, -120], [22, 0, 2], [5, "ne", "rt_el_scan.fail"], [0, "rt_el_scan.sapply"], [2, 2, 5, -88], [28, 2, 2], [5, "e", "rt_el_scan.ret"], [4, 2, -9223372036854775808], [25, 0, 2], [0, "rt_el_scan.ret"], [21], [0, "rt_el_scan.inf"], [4, 0, 9218868437227405312], [7, "rt_el_scan.sapply"], [0, "rt_el_scan.zero"], [4, 0, 0], [7, "rt_el_scan.sapply"], [0, "rt_el_scan.fail"], [4, 0, -1], [21], [0, "rt_el_scan.dg"], [28, 9, 9], [5, "ne", "rt_el_scan.dg1"], [28, 0, 0], [5, "e", "rt_el_scan.dgr"], [0, "rt_el_scan.dg1"], [10, 9, 19], [5, "ae", "rt_el_scan.dgd"], [77, 8, 8, 10], [23, 8, 0], [11, 9, 1], [21], [0, "rt_el_scan.dgd"], [11, 10, 1], [28, 0, 0], [5, "e", "rt_el_scan.dgr"], [4, 11, 1], [0, "rt_el_scan.dgr"], [21], [0, "rt_el_scan.core"], [1, 0, 7], [4, 10, 0], [1, 2, 0], [35, 2, 32], [28, 2, 2], [5, "ne", "rt_el_scan.ec1"], [34, 0, 32], [11, 10, 32], [0, "rt_el_scan.ec1"], [1, 2, 0], [35, 2, 48], [28, 2, 2], [5, "ne", "rt_el_scan.ec2"], [34, 0, 16], [11, 10, 16], [0, "rt_el_scan.ec2"], [1, 2, 0], [35, 2, 56], [28, 2, 2], [5, "ne", "rt_el_scan.ec3"], [34, 0, 8], [11, 10, 8], [0, "rt_el_scan.ec3"], [1, 2, 0], [35, 2, 60], [28, 2, 2], [5, "ne", "rt_el_scan.ec4"], [34, 0, 4], [11, 10, 4], [0, "rt_el_scan.ec4"], [1, 2, 0], [35, 2, 62], [28, 2, 2], [5, "ne", "rt_el_scan.ec5"], [34, 0, 2], [11, 10, 2], [0, "rt_el_scan.ec5"], [1, 2, 0], [35, 2, 63], [28, 2, 2], [5, "ne", "rt_el_scan.ec6"], [34, 0, 1], [11, 10, 1], [0, "rt_el_scan.ec6"], [3, 5, -128, 0], [28, 1, 1], [5, "s", "rt_el_scan.ec_neg"], [1, 2, 1], [77, 2, 2, 1217359], [35, 2, 19], [11, 2, 1], [23, 2, 1], [24, 2, 10], [11, 2, 10], [3, 5, -144, 2], [4, 2, 0], [14, 11, 5, -224], [9, "ry_ent"], [7, "rt_el_scan.ec_have"], [0, "rt_el_scan.ec_neg"], [61, 1], [1, 2, 1], [77, 2, 2, 1217359], [35, 2, 19], [11, 2, 1], [4, 0, 11], [24, 0, 10], [24, 0, 1], [24, 0, 2], [3, 5, -144, 0], [4, 2, 1], [14, 11, 5, -224], [9, "ry_ent"], [0, "rt_el_scan.ec_have"], [2, 8, 6, 0], [2, 9, 6, 8], [1, 11, 8], [35, 11, 61], [34, 9, 3], [25, 9, 11], [34, 8, 3], [2, 7, 5, -128], [1, 0, 7], [63, 9], [1, 10, 0], [1, 11, 2], [1, 0, 7], [63, 8], [4, 8, 0], [23, 10, 2], [29, 11, 8], [1, 0, 11], [31, 0, 511], [10, 0, 511], [5, "ne", "rt_el_scan.ec_c0"], [10, 10, -16], [5, "ae", "rt_el_scan.ec_fail"], [0, "rt_el_scan.ec_c0"], [28, 0, 0], [5, "ne", "rt_el_scan.ec_c1"], [10, 10, 16], [5, "b", "rt_el_scan.ec_fail"], [0, "rt_el_scan.ec_c1"], [1, 2, 11], [35, 2, 63], [2, 8, 5, -144], [23, 8, 2], [11, 8, 1075], [10, 8, 0], [5, "le", "rt_el_scan.ec_sub"], [1, 1, 2], [11, 1, 9], [1, 0, 11], [58, 0], [1, 1, 0], [31, 1, 1], [23, 0, 1], [35, 0, 1], [1, 1, 0], [35, 1, 53], [28, 1, 1], [5, "e", "rt_el_scan.ec_nov"], [35, 0, 1], [11, 8, 1], [0, "rt_el_scan.ec_nov"], [10, 8, 2047], [5, "ge", "rt_el_scan.ec_inf"], [4, 2, 4503599627370495], [26, 0, 2], [34, 8, 52], [25, 0, 8], [21], [0, "rt_el_scan.ec_sub"], [4, 1, 2], [24, 1, 8], [10, 1, 54], [5, "a", "rt_el_scan.ec_fail"], [1, 9, 1], [11, 1, 9], [4, 0, 1], [57, 0], [12, 0, 1], [1, 6, 11], [26, 6, 0], [22, 6, 0], [5, "ne", "rt_el_scan.ec_s1"], [10, 10, -16], [5, "ae", "rt_el_scan.ec_fail"], [0, "rt_el_scan.ec_s1"], [28, 6, 6], [5, "ne", "rt_el_scan.ec_s2"], [10, 10, 16], [5, "b", "rt_el_scan.ec_fail"], [0, "rt_el_scan.ec_s2"], [1, 1, 9], [11, 1, 8], [23, 1, 2], [1, 0, 11], [58, 0], [1, 1, 0], [31, 1, 1], [23, 0, 1], [35, 0, 1], [21], [0, "rt_el_scan.ec_inf"], [4, 0, 9218868437227405312], [21], [0, "rt_el_scan.ec_fail"], [4, 0, -1], [21]].

xa_sys_lowered_f64_ryu() ->
    [[0, "rt_ryu"], [3, 5, -280, 8], [1, 0, 7], [35, 0, 52], [1, 1, 7], [4, 2, 4503599627370495], [26, 1, 2], [28, 0, 0], [5, "ne", "rt_ryu.norm"], [1, 9, 1], [4, 10, -1076], [7, "rt_ryu.dec2"], [0, "rt_ryu.norm"], [1, 9, 1], [4, 2, 4503599627370496], [25, 9, 2], [14, 10, 0, -1077], [0, "rt_ryu.dec2"], [4, 11, 1], [28, 1, 1], [5, "ne", "rt_ryu.mm"], [10, 0, 1], [5, "be", "rt_ryu.mm"], [4, 11, 0], [0, "rt_ryu.mm"], [3, 5, -160, 9], [3, 5, -168, 10], [3, 5, -176, 11], [1, 0, 9], [31, 0, 1], [33, 0, 1], [3, 5, -184, 0], [4, 0, 0], [3, 5, -216, 0], [3, 5, -224, 0], [2, 0, 5, -168], [28, 0, 0], [5, "s", "rt_ryu.neg"], [1, 1, 0], [77, 1, 1, 78913], [35, 1, 18], [10, 0, 3], [5, "be", "rt_ryu.p1"], [12, 1, 1], [0, "rt_ryu.p1"], [3, 5, -232, 1], [3, 5, -264, 1], [1, 2, 1], [77, 2, 2, 1217359], [35, 2, 19], [11, 2, 125], [24, 2, 0], [23, 2, 1], [12, 2, 64], [3, 5, -272, 2], [4, 2, 1], [14, 11, 5, -464], [9, "ry_ent"], [9, "rt_ryu.ms3"], [2, 1, 5, -264], [10, 1, 21], [5, "a", "rt_ryu.digits"], [2, 0, 5, -160], [34, 0, 2], [3, 5, -288, 0], [4, 2, 0], [4, 9, 5], [65, 9], [28, 2, 2], [5, "ne", "rt_ryu.p_nz"], [2, 7, 5, -288], [1, 6, 1], [9, "rt_ryu.mp5"], [3, 5, -224, 0], [7, "rt_ryu.digits"], [0, "rt_ryu.p_nz"], [2, 0, 5, -184], [28, 0, 0], [5, "e", "rt_ryu.p_nacc"], [2, 7, 5, -288], [12, 7, 1], [2, 0, 5, -176], [24, 7, 0], [2, 6, 5, -264], [9, "rt_ryu.mp5"], [3, 5, -216, 0], [7, "rt_ryu.digits"], [0, "rt_ryu.p_nacc"], [2, 7, 5, -288], [11, 7, 2], [2, 6, 5, -264], [9, "rt_ryu.mp5"], [2, 1, 5, -200], [24, 1, 0], [3, 5, -200, 1], [7, "rt_ryu.digits"], [0, "rt_ryu.neg"], [61, 0], [1, 1, 0], [77, 1, 1, 732923], [35, 1, 20], [10, 0, 1], [5, "be", "rt_ryu.n1"], [12, 1, 1], [0, "rt_ryu.n1"], [1, 2, 1], [24, 2, 0], [3, 5, -232, 2], [3, 5, -264, 1], [1, 2, 0], [24, 2, 1], [1, 6, 2], [77, 6, 6, 1217359], [35, 6, 19], [1, 0, 1], [24, 0, 6], [11, 0, 124], [12, 0, 64], [3, 5, -272, 0], [1, 1, 2], [4, 2, 0], [14, 11, 5, -464], [9, "ry_ent"], [9, "rt_ryu.ms3"], [2, 1, 5, -264], [10, 1, 1], [5, "a", "rt_ryu.n_big"], [4, 0, 1], [3, 5, -224, 0], [2, 0, 5, -184], [28, 0, 0], [5, "e", "rt_ryu.n_nacc"], [2, 0, 5, -176], [3, 5, -216, 0], [7, "rt_ryu.digits"], [0, "rt_ryu.n_nacc"], [2, 0, 5, -200], [12, 0, 1], [3, 5, -200, 0], [7, "rt_ryu.digits"], [0, "rt_ryu.n_big"], [10, 1, 63], [5, "ae", "rt_ryu.digits"], [2, 0, 5, -160], [34, 0, 2], [4, 2, 1], [57, 2], [12, 2, 1], [26, 0, 2], [28, 0, 0], [5, "ne", "rt_ryu.digits"], [4, 0, 1], [3, 5, -224, 0], [0, "rt_ryu.digits"], [2, 6, 5, -192], [2, 7, 5, -200], [2, 1, 5, -208], [4, 8, 0], [4, 10, 0], [2, 0, 5, -216], [2, 2, 5, -224], [25, 0, 2], [5, "ne", "rt_ryu.general"], [1, 0, 7], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [1, 11, 0], [1, 0, 1], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [22, 11, 0], [5, "be", "rt_ryu.c10"], [1, 0, 6], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [77, 2, 0, 100], [1, 10, 6], [24, 10, 2], [10, 10, 50], [5, "b", "rt_ryu.c_r0"], [4, 10, 1], [7, "rt_ryu.c_r1"], [0, "rt_ryu.c_r0"], [4, 10, 0], [0, "rt_ryu.c_r1"], [1, 6, 0], [1, 7, 11], [1, 0, 1], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [1, 1, 0], [11, 8, 2], [0, "rt_ryu.c10"], [1, 0, 7], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [1, 11, 0], [1, 0, 1], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [22, 11, 0], [5, "be", "rt_ryu.cdone"], [1, 7, 11], [1, 1, 0], [1, 0, 6], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [77, 2, 0, 10], [1, 10, 6], [24, 10, 2], [10, 10, 5], [5, "b", "rt_ryu.c_a0"], [4, 10, 1], [7, "rt_ryu.c_a1"], [0, "rt_ryu.c_a0"], [4, 10, 0], [0, "rt_ryu.c_a1"], [1, 6, 0], [11, 8, 1], [7, "rt_ryu.c10"], [0, "rt_ryu.cdone"], [1, 0, 6], [22, 6, 1], [5, "e", "rt_ryu.c_inc"], [28, 10, 10], [5, "e", "rt_ryu.cfin"], [0, "rt_ryu.c_inc"], [11, 0, 1], [0, "rt_ryu.cfin"], [3, 5, -256, 0], [3, 5, -240, 8], [7, "rt_ryu.emit"], [0, "rt_ryu.general"], [4, 10, 0], [0, "rt_ryu.g1"], [1, 0, 7], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [1, 11, 0], [1, 0, 1], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [22, 11, 0], [5, "be", "rt_ryu.g2"], [77, 2, 0, 10], [1, 9, 1], [24, 9, 2], [28, 9, 9], [5, "e", "rt_ryu.g1a"], [4, 2, 0], [3, 5, -216, 2], [0, "rt_ryu.g1a"], [28, 10, 10], [5, "e", "rt_ryu.g1b"], [4, 2, 0], [3, 5, -224, 2], [0, "rt_ryu.g1b"], [1, 7, 11], [1, 1, 0], [1, 0, 6], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [77, 2, 0, 10], [1, 10, 6], [24, 10, 2], [1, 6, 0], [11, 8, 1], [7, "rt_ryu.g1"], [0, "rt_ryu.g2"], [2, 0, 5, -216], [28, 0, 0], [5, "e", "rt_ryu.g3"], [0, "rt_ryu.g2l"], [1, 0, 1], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [77, 2, 0, 10], [1, 9, 1], [24, 9, 2], [28, 9, 9], [5, "ne", "rt_ryu.g3"], [28, 10, 10], [5, "e", "rt_ryu.g2a"], [4, 2, 0], [3, 5, -224, 2], [0, "rt_ryu.g2a"], [1, 1, 0], [1, 0, 7], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [1, 7, 0], [1, 0, 6], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [77, 2, 0, 10], [1, 10, 6], [24, 10, 2], [1, 6, 0], [11, 8, 1], [7, "rt_ryu.g2l"], [0, "rt_ryu.g3"], [2, 0, 5, -224], [28, 0, 0], [5, "e", "rt_ryu.g4"], [10, 10, 5], [5, "ne", "rt_ryu.g4"], [1, 0, 6], [31, 0, 1], [28, 0, 0], [5, "ne", "rt_ryu.g4"], [4, 10, 4], [0, "rt_ryu.g4"], [1, 0, 6], [22, 6, 1], [5, "ne", "rt_ryu.g5"], [2, 2, 5, -184], [28, 2, 2], [5, "e", "rt_ryu.ginc"], [2, 2, 5, -216], [28, 2, 2], [5, "e", "rt_ryu.ginc"], [0, "rt_ryu.g5"], [10, 10, 5], [5, "b", "rt_ryu.gfin"], [0, "rt_ryu.ginc"], [11, 0, 1], [0, "rt_ryu.gfin"], [3, 5, -256, 0], [3, 5, -240, 8], [0, "rt_ryu.emit"], [2, 0, 5, -256], [9, "rt_ryu.utoa"], [3, 5, -312, 6], [3, 5, -320, 1], [2, 0, 5, -232], [2, 2, 5, -240], [23, 0, 2], [23, 0, 1], [12, 0, 1], [3, 5, -328, 0], [2, 8, 5, -280], [10, 0, -4], [5, "l", "rt_ryu.sci"], [10, 0, 14], [5, "g", "rt_ryu.sci"], [28, 0, 0], [5, "s", "rt_ryu.small"], [11, 0, 1], [3, 5, -392, 0], [22, 1, 0], [5, "be", "rt_ryu.nofrac"], [2, 6, 5, -312], [1, 1, 0], [9, "rt_ryu.copy"], [4, 0, 46], [39, 8, 0, 0], [11, 8, 1], [2, 0, 5, -392], [2, 6, 5, -312], [23, 6, 0], [2, 1, 5, -320], [24, 1, 0], [9, "rt_ryu.copy"], [7, "rt_ryu.done"], [0, "rt_ryu.nofrac"], [2, 6, 5, -312], [2, 1, 5, -320], [9, "rt_ryu.copy"], [2, 1, 5, -392], [2, 0, 5, -320], [24, 1, 0], [9, "rt_ryu.zeros"], [4, 0, 46], [39, 8, 0, 0], [4, 0, 48], [39, 8, 1, 0], [11, 8, 2], [7, "rt_ryu.done"], [0, "rt_ryu.small"], [4, 0, 48], [39, 8, 0, 0], [4, 0, 46], [39, 8, 1, 0], [11, 8, 2], [2, 1, 5, -328], [61, 1], [12, 1, 1], [9, "rt_ryu.zeros"], [2, 6, 5, -312], [2, 1, 5, -320], [9, "rt_ryu.copy"], [7, "rt_ryu.done"], [0, "rt_ryu.sci"], [2, 6, 5, -312], [4, 1, 1], [9, "rt_ryu.copy"], [4, 0, 46], [39, 8, 0, 0], [11, 8, 1], [2, 1, 5, -320], [10, 1, 1], [5, "be", "rt_ryu.sci0"], [12, 1, 1], [2, 6, 5, -312], [11, 6, 1], [9, "rt_ryu.copy"], [7, "rt_ryu.sci_e"], [0, "rt_ryu.sci0"], [4, 0, 48], [39, 8, 0, 0], [11, 8, 1], [0, "rt_ryu.sci_e"], [4, 0, 101], [39, 8, 0, 0], [11, 8, 1], [2, 0, 5, -328], [4, 2, 43], [28, 0, 0], [5, "ns", "rt_ryu.sci_s"], [61, 0], [4, 2, 45], [0, "rt_ryu.sci_s"], [39, 8, 0, 2], [11, 8, 1], [9, "rt_ryu.utoa"], [9, "rt_ryu.copy"], [0, "rt_ryu.done"], [21], [0, "rt_ryu.utoa"], [14, 6, 5, -336], [0, "rt_ryu.utl"], [1, 11, 0], [4, 9, -3689348814741910323], [63, 9], [35, 2, 3], [1, 0, 2], [77, 2, 0, 10], [24, 11, 2], [11, 11, 48], [12, 6, 1], [39, 6, 0, 11], [28, 0, 0], [5, "ne", "rt_ryu.utl"], [14, 1, 5, -336], [24, 1, 6], [21], [0, "rt_ryu.copy"], [1, 7, 8], [54], [1, 8, 7], [21], [0, "rt_ryu.zeros"], [28, 1, 1], [5, "e", "rt_ryu.zret"], [4, 0, 48], [0, "rt_ryu.zl"], [39, 8, 0, 0], [11, 8, 1], [12, 1, 1], [5, "ne", "rt_ryu.zl"], [0, "rt_ryu.zret"], [21], [0, "rt_ryu.mp5"], [4, 9, 5], [0, "rt_ryu.mp5l"], [28, 6, 6], [5, "e", "rt_ryu.mp5y"], [1, 0, 7], [4, 2, 0], [65, 9], [28, 2, 2], [5, "ne", "rt_ryu.mp5n"], [1, 7, 0], [12, 6, 1], [7, "rt_ryu.mp5l"], [0, "rt_ryu.mp5y"], [4, 0, 1], [21], [0, "rt_ryu.mp5n"], [4, 0, 0], [21], [0, "rt_ryu.ms3"], [3, 5, -400, 6], [2, 7, 5, -160], [34, 7, 2], [2, 1, 5, -272], [9, "rt_ryu.ms"], [3, 5, -192, 0], [2, 7, 5, -160], [34, 7, 2], [11, 7, 2], [2, 6, 5, -400], [2, 1, 5, -272], [9, "rt_ryu.ms"], [3, 5, -200, 0], [2, 7, 5, -160], [34, 7, 2], [12, 7, 1], [2, 0, 5, -176], [24, 7, 0], [2, 6, 5, -400], [2, 1, 5, -272], [9, "rt_ryu.ms"], [3, 5, -208, 0], [21], [0, "rt_ryu.ms"], [4, 10, 0], [1, 0, 7], [2, 8, 6, 0], [63, 8], [1, 9, 2], [1, 0, 7], [2, 8, 6, 8], [63, 8], [23, 0, 9], [29, 2, 10], [58, 0], [33, 1, 63], [34, 2, 1], [57, 2], [25, 0, 2], [21], [0, "ry_ent"], [28, 2, 2], [5, "ne", "rt_ryu.ent_i"], [1, 0, 1], [77, 0, 0, 2521], [35, 0, 16], [77, 2, 0, 26], [1, 8, 1], [24, 8, 2], [15, 9, "rt_ryu_bsp"], [1, 10, 0], [34, 10, 4], [23, 9, 10], [28, 8, 8], [5, "ne", "rt_ryu.ent_p1"], [2, 0, 9, 0], [3, 11, 0, 0], [2, 0, 9, 8], [3, 11, 8, 0], [1, 6, 11], [21], [0, "rt_ryu.ent_p1"], [1, 0, 1], [77, 0, 0, 1217359], [35, 0, 19], [77, 2, 2, 1217359], [35, 2, 19], [24, 0, 2], [18, 0], [4, 2, 0], [3, 11, 16, 2], [15, 0, "rt_ryu_csp"], [7, "rt_ryu.ent_c"], [0, "rt_ryu.ent_i"], [1, 0, 1], [11, 0, 25], [77, 0, 0, 2521], [35, 0, 16], [77, 2, 0, 26], [1, 8, 2], [24, 8, 1], [15, 9, "rt_ryu_binv"], [1, 10, 0], [34, 10, 4], [23, 9, 10], [28, 8, 8], [5, "ne", "rt_ryu.ent_i1"], [2, 0, 9, 0], [3, 11, 0, 0], [2, 0, 9, 8], [3, 11, 8, 0], [1, 6, 11], [21], [0, "rt_ryu.ent_i1"], [1, 0, 2], [77, 0, 0, 1217359], [35, 0, 19], [1, 2, 1], [77, 2, 2, 1217359], [35, 2, 19], [24, 0, 2], [18, 0], [2, 0, 9, 0], [2, 2, 9, 8], [4, 7, 0], [12, 0, 1], [30, 2, 7], [3, 11, 0, 0], [3, 11, 8, 2], [1, 9, 11], [4, 2, 1], [3, 11, 16, 2], [15, 0, "rt_ryu_cinv"], [0, "rt_ryu.ent_c"], [1, 10, 1], [35, 10, 5], [34, 10, 3], [23, 10, 0], [2, 10, 10, 0], [1, 2, 1], [31, 2, 31], [34, 2, 1], [1, 1, 2], [58, 10], [31, 10, 3], [2, 2, 11, 16], [23, 10, 2], [1, 0, 8], [4, 6, 1], [0, "rt_ryu.ent_l"], [77, 6, 6, 5], [12, 0, 1], [5, "ne", "rt_ryu.ent_l"], [1, 0, 6], [2, 1, 9, 0], [63, 1], [1, 8, 0], [1, 7, 2], [1, 0, 6], [2, 1, 9, 8], [63, 1], [1, 9, 0], [1, 6, 2], [19, 1], [1, 0, 8], [58, 0], [1, 2, 7], [58, 7], [34, 2, 1], [33, 1, 63], [57, 2], [25, 0, 2], [1, 2, 9], [34, 2, 1], [57, 2], [34, 6, 1], [57, 6], [33, 1, 63], [58, 9], [25, 6, 9], [23, 0, 2], [29, 7, 6], [4, 9, 0], [23, 0, 10], [29, 7, 9], [3, 11, 0, 0], [3, 11, 8, 7], [1, 6, 11], [21]].

xa_sys_lowered_steps(G) ->
    case (G =:= "pairs") of
        true -> xa_sys_lowered_pairs();
        false -> case (G =:= "preds") of
            true -> xa_sys_lowered_preds();
            false -> case (G =:= "length") of
                true -> xa_sys_lowered_length();
                false -> case (G =:= "member") of
                    true -> xa_sys_lowered_member();
                    false -> case (G =:= "sha-core") of
                        true -> xa_sys_lowered_sha_core();
                        false -> case (G =:= "sha-builtins") of
                            true -> xa_sys_lowered_sha_builtins();
                            false -> case (G =:= "list-bulk") of
                                true -> xa_sys_lowered_list_bulk();
                                false -> case (G =:= "reverse") of
                                    true -> xa_sys_lowered_reverse();
                                    false -> case (G =:= "fbip-reverse") of
                                        true -> xa_sys_lowered_fbip_reverse();
                                        false -> case (G =:= "nth-elt") of
                                            true -> xa_sys_lowered_nth_elt();
                                            false -> case (G =:= "vec-head") of
                                                true -> xa_sys_lowered_vec_head();
                                                false -> case (G =:= "vec-ref") of
                                                    true -> xa_sys_lowered_vec_ref();
                                                    false -> case (G =:= "vec-lenp") of
                                                        true -> xa_sys_lowered_vec_lenp();
                                                        false -> case (G =:= "nsec-env") of
                                                            true -> xa_sys_lowered_nsec_env();
                                                            false -> case (G =:= "nsec-cookie") of
                                                                true -> xa_sys_lowered_nsec_cookie();
                                                                false -> case (G =:= "nsec-mac") of
                                                                    true -> xa_sys_lowered_nsec_mac();
                                                                    false -> case (G =:= "nsec-server-hs") of
                                                                        true -> xa_sys_lowered_nsec_server_hs();
                                                                        false -> case (G =:= "nsec-client-hs") of
                                                                            true -> xa_sys_lowered_nsec_client_hs();
                                                                            false -> case (G =:= "hs-slots") of
                                                                                true -> xa_sys_lowered_hs_slots();
                                                                                false -> case (G =:= "hs-rel") of
                                                                                    true -> xa_sys_lowered_hs_rel();
                                                                                    false -> case (G =:= "os-cold") of
                                                                                        true -> xa_sys_lowered_os_cold();
                                                                                        false -> case (G =:= "ux-write-bounded") of
                                                                                            true -> xa_sys_lowered_ux_write_bounded();
                                                                                            false -> case (G =:= "ux-write-close") of
                                                                                                true -> xa_sys_lowered_ux_write_close();
                                                                                                false -> case (G =:= "f64-el") of
                                                                                                    true -> xa_sys_lowered_f64_el();
                                                                                                    false -> case (G =:= "f64-ryu") of
                                                                                                        true -> xa_sys_lowered_f64_ryu();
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

al_toplevel() ->
    xa_rt_def_jit_bc_group('xa-rt-jit-syms-b1', 'xa-rt-jit-syms-c1', "cons", "car", "cdr", "cadr", "cddr", "caar", "cdar", "list", "null", "not", "pairp", "symbolp", "stringp", "numberp", "functionp", "eq", "equal", "append", "reverse", "length", "nth", "elt", "assoc", "member", "add", "sub", a__c("mul")),
    xa_rt_def_jit_bc_group('xa-rt-jit-syms-b2', 'xa-rt-jit-syms-c2', a__b("mul"), a__c("div"), a__c("mod"), "lt", "gt", "le", "ge", "num_eq", "string_length", "string_ref", "substring", "string_append", "string_downcase", "char_code", "string_to_symbol", "symbol_to_string", "string_to_number", "number_to_string", "funcall", "apply", a__b_raw("rt_apply_tp"), "read_file", "write_file", "write_stdout", "read_line", "cli_args", "format_sexp", "format_program", "parse_lisp", "print", "error"),
    xa_rt_def_jit_bc_group('xa-rt-jit-syms-b3', 'xa-rt-jit-syms-c3', "vec", "vec_ref", "vec_set", "vec_len", "vecp", "make_map", "map_get", "map_put", "map_has", "map_del", "map_len", "map_keys", "mapp", "bytes_byte", "bytes_u32", "bytes_u64", "bytes_concat", "bytes_patch_u32", "bytes_write_file"),
    xa_rt_def_jit_bc_group('xa-rt-jit-syms-b4', 'xa-rt-jit-syms-c4', "spawn", "self", "pidp", "send", "recv", "recv_timeout", "recv_stash_take", "recv_stash_put", "recv_deadline", "recv_mbox_raw", "monitor", "node_listen", "node_connect", "make_pid", "char_code_at", "string_eq_at", "string_find", "string_join", "xa_jit_call", "xa_jit_sandbox", "fx_add", "fx_sub", a__b("fx_sub_v"), "fx_mul", "fx_div", "fx_mod", "fx_lt", "fx_gt", "fx_le", "fx_ge", "fx_eq", "fxand", "fxor", "fxxor", "fxshl", "fxshr", "sys_argv", "sys_stat", "sys_lstat", "sys_readlink", "sys_getcwd", "append_file", "sys_mkdir", "sys_rename", "sys_unlink", "sys_time_ns", "sys_readdir", "sys_exec", "proc_spawn", "proc_write", "proc_read_line", "proc_wait", "bytes_u32_at", "bytes_u64_at"),
    xa_rt_def_jit_bc_group('xa-rt-jit-syms-b5', 'xa-rt-jit-syms-c5', "bytes_skip_ws", "bytes_scan_atom", "bytes_find_byte", "bytes_i64_at", "slice", "slicep", "slice_len", "slice_ref", "slice_to_string", "slice_to_symbol", "slice_eq", "map_from_pairs", "map_merge", "f64_vec_from_list", "f64_vec_len", "f64_vec_ref", "f64_vec_dot", "f64", "f64_to_int", "f64_to_str", "f64p", "f64_add", "f64_sub", "f64_mul", "f64_div", "f64_sqrt", "f64_lt", "f64_gt", "f64_eq", "pmap", "len", "at", "put", "str", "sym", "int", a__b("map_get_raw"), a__b("map_has_raw"), a__b("map_get_sym_raw"), a__b("map_has_sym_raw"), "i64_vecp", "i64_vec_len", "i64_vec_make", "i64_vec_from_list", "i64_vec_ref", "i64_vec_set", "i64_vec_sum", "f64_vec_add", "f64_vec_mul", "f64_vec_scale", "f64_vec_sum", "f64_vec_axpy", "mmap_file", "xa_jit_sandbox_stats", "xa_jit_sandbox_isolated", "unix_listen", "unix_accept", "unix_connect", "unix_read_line", "unix_read_line_bounded", "unix_write", "unix_write_bounded", "unix_close", a__b("sha256"), a__b_raw("rt_clo_sha256"), a__b("hmac_sha256"), a__b_raw("rt_clo_hmac_sha256")),
    xa_rt_def_jit_bc_group('xa-rt-jit-syms-b6', 'xa-rt-jit-syms-c6', "f32_vec_make", "f32_vec_from_list", "f32_vecp", "f64_vecp", "f32_vec_len", "f32_vec_ref", "f32_vec_set", "f32_vec_dot", "f32_vec_add", "f32_vec_scale", "f32_vec_sum", "i32_vec_make", "i32_vec_from_list", "i32_vecp", "i32_vec_len", "i32_vec_ref", "i32_vec_set", "i32_vec_add", "i32_vec_dot", "i32_vec_sum", "u8_vec_make", "u8_vec_from_list", "u8_vecp", "u8_vec_len", "u8_vec_ref", "u8_vec_set", "u8_vec_find", "u8_vec_sum"),
    xa_rt_def_jit_bc_cat('xa-rt-jit-syms-par', "pmap_vec", "pfold", "par_run", "future", "force", "futurep").

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


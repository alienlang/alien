% [Alien pure view (erlang) | 187 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_variadic_rt_p/1, xa_air_rt_reg_entry_aliases/3, xa_air_rt_reg_entry_names/3, xa_air_rt_build_fn_lbl_loop/2, xa_air_rt_core_fn_lbl_map/0, xa_air_rt_full_data_forms/0, xa_air_rt_full_data_forms_pal/1, xa_air_rt_full_merged_forms/0, xa_air_rt_add_tramp_lbls/1, xa_air_rt_target_x64_sysv_p/1, xa_air_rt_target_a64_hw_aead_p/1, xa_air_rt_target_x64_sysv_bmi2_p/1, xa_air_rt_full_merged_forms_for/1, xa_air_rt_full_mod/1, xa_air_rt_full_mod_and_lbl_map/1, xa_air_rt_hdr_lbl_loop/2, xa_air_rt_full_fn_lbl_map/0, xa_air_rt_bclo_add_specs/2, xa_air_rt_bclo_table/0, xa_air_rt_simd_fact/1, xa_air_rt_new_bclo_p/3, xa_air_rt_add_bclo/4, xa_air_rt_resolve_clo_lbl/1, xa_air_rt_push_vec_elems/4, xa_air_rt_air_tag_sym_p/1, xa_air_rt_scan_list_bclos/5, xa_air_rt_scan_sexp_bclos/4, xa_air_rt_collect_insts_bclos/6, xa_air_rt_collect_blks_bclos/6, xa_air_rt_collect_fns_bclos/4, xa_air_rt_collect_bclo_refs/2, xa_air_rt_trap_label/1, xa_air_rt_shake_add_clo_ref/2, xa_air_fpx_soft_helper/3, xa_air_rt_shake_fn_refs_inst/2, xa_air_rt_shake_fn_refs_term/2, xa_air_rt_shake_scan_insts/4, xa_air_rt_shake_scan_blks/4, xa_air_rt_shake_scan_mod_fns/2, xa_air_rt_qflags_to_roots/3, xa_air_rt_scan_quos_roots/3, xa_air_rt_scan_mod_data_roots/3, xa_air_rt_scan_fns_immf_p/1, xa_air_rt_shake_collect_entry_names/3, xa_air_rt_shake_reg_attr_aliases/3, xa_air_rt_shake_build_rt_maps/4, xa_air_rt_shake_worklist/4, xa_air_rt_shake_filter_fns/3, xa_air_rt_shake_mod/3, xa_air_rt_raw_push_list/2, xa_air_rt_raw_push_let_inits/2, xa_air_rt_raw_scan_body/4, xa_air_rt_raw_build_maps_and_lbls/6, xa_air_rt_raw_build_maps/5, xa_air_rt_raw_worklist/6, xa_air_rt_raw_filter_forms/3, xa_air_rt_static_target_p/1, xa_air_rt_pal_data_label_set/2, xa_air_rt_pal_ffi_str_p/1, xa_air_rt_pal_nonffi_label_set/2, xa_air_rt_drop_pal_data/4, xa_air_rt_shake_core_roots/0, xa_air_rt_compact_core_roots/0, xa_air_rt_compact_lib_core_roots/0, xa_air_rt_tramp_deps/2, xa_air_rt_standalone_jit_alts/0, xa_air_rt_nonjit_sb_alts/0, xa_air_rt_compact_nopar_alts/0, xa_air_rt_zero_stub_alts/0, xa_air_rt_refs_use_apply_p/1, xa_air_rt_refs_use_try_p/1, xa_air_rt_refs_use_sym_p/1, xa_air_rt_compact_elf_alts_ext/8, xa_air_rt_compact_elf_alts/3, xa_air_rt_compact_obj_alts_ext/7, xa_air_rt_compact_obj_alts/5, xa_air_rt_compact_all_alts/0, xa_air_rt_refs_use_par_p/1, xa_air_rt_standalone_jit_aliases/3, xa_air_rt_shaken_raw_from_refs_opts/5, xa_air_rt_shaken_mod_from_refs_mode/5, xa_air_rt_shaken_mod_from_refs_opts/4, xa_air_rt_full_raw_and_lbl_map_for/1, xa_air_rt_full_raw_and_lbl_map/0, xa_air_rt_fpre_table/0, xa_air_rt_link_fixture/1, xa_air_rt_rform_names_map/2, xa_air_rt_fn_bclo_list/2, xa_air_rt_fns_bclo_lists/3, xa_air_rt_merge_bclo_list/3, xa_air_rt_merge_fn_bclo_lists/3, xa_air_rt_bclo_refs_from_fn_lists/4, xa_air_rt_shaken_mod_and_lbl_map_mode/5, xa_air_rt_shaken_mod_and_lbl_map_opts/4, xa_air_rt_shaken_mod_and_lbl_map/3, xa_air_rt_shaken_mod/3, xa_air_rt_jit_syms_dedup/3, xa_air_rt_emit_tail_guard_x64_onto/1, xa_air_rt_raw_fd_ptr_sym_p/1, xa_air_rt_jit_skip_key_p/1, xa_air_rt_jit_filter_keys/2, xa_air_rt_jit_syms_from/1, xa_air_rt_jit_syms/0, xa_air_rt_jit_syms_x64/2, xa_air_rt_jit_ref_p/1, xa_air_rt_any_jit_ref_p/1, xa_air_rt_jit_fn_name_p/1, xa_air_rt_any_jit_fn_p/1, xa_air_rt_mod_uses_jit_p/1, xa_air_rt_filter_defined_syms/3, xa_air_rt_fn_names_map/2, xa_air_rt_fn_subset_p/2, xa_air_rt_m4b_pad_pair_p/2, xa_air_rt_m4b_unwind_pads/2, xa_air_rt_m4b_after_label/2, xa_air_rt_m4b_pad_reloads_p/4, xa_air_rt_m4b_stale_pads/3, xa_air_rt_m4b_str_in_p/2, xa_air_rt_m4b_selftest/0, xa_air_rt_jit_raw_leaks/2, xa_air_rt_jit_raw_leak_p/1, xa_air_rt_check_gc_nogc_slots/3, xa_air_rt_find_fn/2, xa_air_rt_valtbl_has_val_p/2, xa_air_rt_insts_call_p/4, xa_air_rt_blks_call_p/4, xa_air_rt_fn_calls_p/2, xa_air_rt_blks_ret_op/3, xa_air_rt_fn_ret_op/1, xa_air_rt_selftest_arch_td_p/2, xa_air_rt_selftest/0, xa_air_rt_index_routine_groups/4, xa_air_rt_emit_routine_groups/3, xa_air_rt_merge_routine_groups_indexed/1, xa_air_rt_shaken_raw_from_refs/3, xa_air_rt_raw_worklist_indexed/7, xa_air_rt_raw_live_data/3, xa_air_rt_live_data_forms/4, xa_air_rt_static_data_items/4, xa_air_rt_live_data_items/4, xa_air_rt_bclo_refs_from_lists/2, xa_air_rt_named_forms/1, xa_air_rt_index_forms_by_name/2, xa_air_rt_names_to_forms/3]).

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
            xa_air_rt_w1f_data(),
            xa_air_rt_w1u_data(),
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
        xa_air_rt_w1f_routines(),
        xa_air_rt_w1u_routines(),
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
    _Th12 = xa_sb_put("rt_sha256_blocks_shani", ["rt_sha256_blocks_shani", nil, 3], _Th11),
    _Th13 = xa_sb_put("rt_crc32c_hw", ["rt_crc32c_hw", nil, 3], _Th12),
    _Th14 = xa_sb_put("rt_x64_detect_avx2_fma", ["rt_x64_detect_avx2_fma", nil, 0], _Th13),
    _Th15 = xa_sb_put("rt_aead_hw_probe", ["rt_aead_hw_probe", nil, 1], _Th14),
    _Th16 = xa_sb_put("rt_aead_aes128_ecb_hw", ["rt_aead_aes128_ecb_hw", nil, 1], _Th15),
    _Th17 = xa_sb_put("rt_aead_aes128_gcm_hw", ["rt_aead_aes128_gcm_hw", nil, 1], _Th16),
    _Th18 = xa_sb_put("rt_aead_aes256_gcm_hw", ["rt_aead_aes256_gcm_hw", nil, 1], _Th17),
    _Th19 = xa_sb_put("rt_aead_chacha20_avx2", ["rt_aead_chacha20_avx2", nil, 1], _Th18),
    _Th20 = xa_sb_put("rt_aead_chacha20_avx512", ["rt_aead_chacha20_avx512", nil, 1], _Th19),
    _Th21 = xa_sb_put("rt_aead_aes256_gcm_siv_hw", ["rt_aead_aes256_gcm_siv_hw", nil, 1], _Th20),
    _Th22 = xa_sb_put("rt_argon2_fill_block_avx512", ["rt_argon2_fill_block_avx512", nil, 4], _Th21),
    _Th23 = xa_sb_put("rt_argon2_fill_block_avx2", ["rt_argon2_fill_block_avx2", nil, 4], _Th22),
    _Th24 = xa_sb_put("rt_sha512_hw_probe", ["rt_sha512_hw_probe", nil, 1], _Th23),
    _Th25 = xa_sb_put("rt_sha512_blocks_hw", ["rt_sha512_blocks_hw", nil, 4], _Th24),
    _Th26 = xa_sb_put("rt_sha512_blocks_avx512", ["rt_sha512_blocks_avx512", nil, 4], _Th25),
    _Th27 = xa_sb_put("rt_pqc_hw_probe", ["rt_pqc_hw_probe", nil, 1], _Th26),
    _Th28 = xa_sb_put("rt_keccak4x_hw", ["rt_keccak4x_hw", nil, 2], _Th27),
    _Th29 = xa_sb_put("rt_keccak1x_hw", ["rt_keccak1x_hw", nil, 2], _Th28),
    _Th30 = xa_sb_put("rt_keccak1x_avx512", ["rt_keccak1x_avx512", nil, 2], _Th29),
    _Th31 = xa_sb_put("rt_keccak1x_absorb_avx512", ["rt_keccak1x_absorb_avx512", nil, 5], _Th30),
    _Th32 = xa_sb_put("rt_pqmul_avx2", ["rt_pqmul_avx2", nil, 6], _Th31),
    _Th33 = xa_sb_put("rt_ntt_avx2", ["rt_ntt_avx2", nil, 4], _Th32),
    _Th34 = xa_sb_put("rt_ecc_hw_probe", ["rt_ecc_hw_probe", nil, 1], _Th33),
    _Th35 = xa_sb_put("rt_fe25519_mul_hw", ["rt_fe25519_mul_hw", nil, 3], _Th34),
    _Th36 = xa_sb_put("rt_fe25519_sq_hw", ["rt_fe25519_sq_hw", nil, 3], _Th35),
    _Th37 = xa_sb_put("rt_p256_mont_mul_hw", ["rt_p256_mont_mul_hw", nil, 3], _Th36),
    _Th38 = xa_sb_put("rt_p256_mont_sq_hw", ["rt_p256_mont_sq_hw", nil, 3], _Th37),
    _Th39 = xa_sb_put("rt_fe25519_add_hw", ["rt_fe25519_add_hw", nil, 3], _Th38),
    _Th40 = xa_sb_put("rt_fe25519_sub_hw", ["rt_fe25519_sub_hw", nil, 3], _Th39),
    _Th41 = xa_sb_put("rt_p256_add_hw", ["rt_p256_add_hw", nil, 3], _Th40),
    _Th42 = xa_sb_put("rt_p256_sub_hw", ["rt_p256_sub_hw", nil, 3], _Th41),
    _Th43 = xa_sb_put("rt_p256_dbl_hw", ["rt_p256_dbl_hw", nil, 2], _Th42),
    _Th44 = xa_sb_put("rt_p256_madd_hw", ["rt_p256_madd_hw", nil, 4], _Th43),
    _Th45 = xa_sb_put("rt_fe25519_ed_dbl_hw", ["rt_fe25519_ed_dbl_hw", nil, 3], _Th44),
    _Th46 = xa_sb_put("rt_fe25519_ed_add_hw", ["rt_fe25519_ed_add_hw", nil, 4], _Th45),
    _Th47 = xa_sb_put("rt_ecc_lookup_hw", ["rt_ecc_lookup_hw", nil, 5], _Th46),
    _Th48 = xa_sb_put("rt_modexp_hw_probe", ["rt_modexp_hw_probe", nil, 1], _Th47),
    _Th49 = xa_sb_put("rt_mont_mul_hw", ["rt_mont_mul_hw", nil, 6], _Th48),
    _Th50 = xa_sb_put("rt_mont_sqr_hw", ["rt_mont_sqr_hw", nil, 6], _Th49),
    _Th51 = xa_sb_put("rt_mont_gather_hw", ["rt_mont_gather_hw", nil, 4], _Th50),
    _Th52 = xa_sb_put("rt_mont_rmodn_hw", ["rt_mont_rmodn_hw", nil, 4], _Th51),
    _Th53 = xa_sb_put("rt_ffi_bmi2_probe", ["rt_ffi_bmi2_probe", nil, 1], _Th52),
    _Th54 = xa_sb_put("rt_ffi_leb128_dec_bmi2", ["rt_ffi_leb128_dec_bmi2", nil, 5], _Th53),
    xa_sb_put("rt_ffi_leb128_enc_bmi2", ["rt_ffi_leb128_enc_bmi2", nil, 5], _Th54).

%% True when `target` uses x86-64 SysV ABI (where hand-assembled AEAD HW leaves are linked in `xa_comp_mod_m4b`).
xa_air_rt_target_x64_sysv_p(Target) ->
    case is_list(Target) of
        true ->
            case al_truthy(string_eq_at(Target, 0, "x86-64")) of
                true ->
                    (not al_truthy(xa_air_rt_target_windows_p(Target)));
                false -> nil
            end;
        false -> nil
    end.

%% True when `target` is a non-Apple, non-Windows AArch64 target whose backend substitutes the hand-written
%% AESE/PMULL AEAD leaves (`xa_comp_aead_a64.aln`) for the `a64-aead-hw` stubs.
xa_air_rt_target_a64_hw_aead_p(Target) ->
    Ch = xa_air_rt_target_chain(Target),
    ((not al_null(xa_air_rt_in_list_p("aarch64", Ch))) andalso
        al_null(xa_air_rt_in_list_p("windows", Ch)) andalso
        (not al_truthy(xa_air_rt_target_apple_p(Target)))).

%% True when `target` (string or target descriptor) uses x86-64 SysV ABI for BMI2 LEB128 HW leaves.
xa_air_rt_target_x64_sysv_bmi2_p(Target) ->
    Ch = xa_air_rt_target_chain(Target),
    ((not al_null(xa_air_rt_in_list_p("x86-64", Ch))) andalso
        al_null(xa_air_rt_in_list_p("windows", Ch))).

%% Assembles merged runtime forms for a specific target, layering Win32 PAL overrides and non-x64 HW stubs.
xa_air_rt_full_merged_forms_for(Target) ->
    case al_truthy(xa_air_rt_target_windows_p(Target)) of
        true -> DataList = [
            xa_air_rt_core_data(),
            xa_air_rt_w1n_data(),
            xa_air_rt_w1d_data(),
            xa_air_rt_w1s_data(),
            xa_air_rt_w1f_data(),
            xa_air_rt_w1u_data(),
            xa_air_rt_w2s_data(),
            xa_air_rt_w2p_data(),
            xa_air_rt_pal_data(),
            xa_air_rt_pal_win_data()
        ],
        RoutineLists = [
            xa_air_rt_core_routines(),
            xa_air_rt_w1n_routines(),
            xa_air_rt_w1d_routines(),
            xa_air_rt_w1d_aead_nonx64_stubs(),
            xa_air_rt_w1d_modexp_nonx64_stubs(),
            xa_air_rt_w1s_routines(),
            xa_air_rt_w1f_routines(),
            xa_air_rt_w1u_routines(),
            xa_air_rt_w2s_routines(),
            xa_air_rt_w2p_routines(),
            xa_air_rt_pal_routines(),
            xa_air_rt_pal_ffi_bmi2_nonx64_stubs(),
            xa_air_rt_pal_win_routines()
        ],
        Dlist = xa_air_rt_flatten_data(DataList, nil),
        Routines = xa_air_rt_merge_routine_groups(RoutineLists, nil),
        xa_append_fast(Dlist, Routines);
        false -> F0 = xa_air_rt_full_merged_forms(),
        F1 = case al_truthy(xa_air_rt_target_x64_sysv_p(Target)) of
            true -> F0;
            false -> case al_truthy(xa_air_rt_target_a64_hw_aead_p(Target)) of
                true -> xa_append_fast(
                    xa_append_fast(F0, xa_air_rt_w1d_aead_a64_stubs()),
                    xa_air_rt_w1d_modexp_nonx64_stubs()
                );
                false -> xa_append_fast(
                    xa_append_fast(F0, xa_air_rt_w1d_aead_nonx64_stubs()),
                    xa_air_rt_w1d_modexp_nonx64_stubs()
                )
            end
        end,
        case al_truthy(xa_air_rt_target_x64_sysv_bmi2_p(Target)) of
            true -> F1;
            false -> xa_append_fast(F1, xa_air_rt_pal_ffi_bmi2_nonx64_stubs())
        end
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

%% First half of the builtin-closure descriptor map (core, collections, strings, packed vectors, concurrency).
% local
xa_air_rt_bclo_table_a() ->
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
            ["sys_wall_seconds", 0],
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
    xa_air_rt_bclo_add_specs(
        [
            ["bytes_skip_ws", 2],
            ["bytes_scan_atom", 2],
            ["bytes_find_byte", 3],
            ["bytes_find_non_ascii", 2],
            ["bytes_find_html_special", 2],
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
            ["strbuf_push_backref", 3],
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
            ["map_fold", 3],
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
            ["i32_vec_argon2_fill_block", 7],
            ["i32_vec_vp8l_xform", 6],
            ["i32_vec_jpeg_idct8x8", 5],
            ["i64_vec_jpeg_fdct8x8", 7],
            ["u8_vec_make", 2],
            ["u8_vec_from_list", 1],
            ["u8_vecp", 1],
            ["u8_vec_len", 1],
            ["u8_vec_ref", 2],
            ["u8_vec_set", 3],
            ["u8_vec_find", 3],
            ["u8_vec_copy_str", 3],
            ["u8_vec_copy_str_2d", 5],
            ["u8_vec_blit_2d", 8],
            ["u8_vec_u16_at", 2],
            ["u8_vec_u32_at", 2],
            ["u8_vec_u56_at", 2],
            ["u8_vec_set_u16", 3],
            ["u8_vec_set_u32", 3],
            ["u8_vec_set_u56", 3],
            ["u8_vec_copy", 5],
            ["u8_vec_fill", 4],
            ["u8_vec_eq_range", 5],
            ["u8_vec_byte_op", 8],
            ["u8_vec_lut256", 6],
            ["u8_vec_swizzle4", 6],
            ["u8_vec_deinterleave", 7],
            ["u8_vec_interleave", 7],
            ["u8_vec_macc_u8", 8],
            ["u8_vec_resample_h", 8],
            ["u8_vec_resample_v16", 8],
            ["u8_vec_png_unfilter_row", 9],
            ["u8_vec_vp8_lpf", 6],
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
    ).

%% Second half of the builtin-closure descriptor map (FFI, fd/uring, SIMD kernels, crypto, word and vecx builtins).
% local
xa_air_rt_bclo_table_b(M1) ->
    _Th1 = M1,
    _Th2 = xa_air_rt_bclo_add_specs(
        [
            ["ffi_ptr_add", 2, "rt_ffi_ptr_add"],
            ["ffi_read_bytes", 2, "rt_ffi_read_bytes"],
            ["ffi_write_bytes", 3, "rt_ffi_write_bytes"],
            ["ffi_read_str", 2, "rt_ffi_read_str"],
            ["ffi_read_cstr", 2, "rt_ffi_read_cstr"],
            ["ffi_read_i64", 2, "rt_ffi_read_i64"],
            ["ffi_read_i64_fx", 2, "rt_ffi_read_i64_fx"],
            ["ffi_write_i64", 3, "rt_ffi_write_i64"],
            ["ffi_read_i32", 2, "rt_ffi_read_i32"],
            ["ffi_read_u32", 2, "rt_ffi_read_u32"],
            ["ffi_write_i32", 3, "rt_ffi_write_i32"],
            ["ffi_read_f64", 2, "rt_ffi_read_f64"],
            ["ffi_read_f32", 2, "rt_ffi_read_f32"],
            ["ffi_write_f64", 3, "rt_ffi_write_f64"],
            ["ffi_write_f32", 3, "rt_ffi_write_f32"],
            ["ffi_read_u32_be", 2, "rt_ffi_read_u32_be"],
            ["ffi_write_u32_be", 3, "rt_ffi_write_u32_be"],
            ["ffi_read_u64_be", 2, "rt_ffi_read_u64_be"],
            ["ffi_write_u64_be", 3, "rt_ffi_write_u64_be"],
            ["ffi_read_u8", 2, "rt_ffi_read_u8"],
            ["ffi_write_u8", 3, "rt_ffi_write_u8"],
            ["ffi_memcpy", 3, "rt_ffi_memcpy"],
            ["ffi_memset", 3, "rt_ffi_memset"],
            ["ffi_find_json_special", 3, "rt_ffi_find_json_special"],
            ["ffi_skip_json_ws", 3, "rt_ffi_skip_json_ws"],
            ["ffi_span_eq", 3, "rt_ffi_span_eq"],
            ["ffi_copy_at", 5, "rt_ffi_copy_at"],
            ["ffi_scan_copy_json_str", 6, "rt_ffi_scan_copy_json_str"],
            ["ffi_parse_i64_to", 5, "rt_ffi_parse_i64_to"],
            ["ffi_parse_f64_to", 5, "rt_ffi_parse_f64_to"],
            ["ffi_memeq", 5, "rt_ffi_memeq"],
            ["ffi_read_leb128_to", 5, "rt_ffi_read_leb128_to"],
            ["ffi_read_zigzag_to", 5, "rt_ffi_read_zigzag_to"],
            ["ffi_read_zigzag_array", 5, "rt_ffi_read_zigzag_array"],
            ["ffi_write_leb128", 4, "rt_ffi_write_leb128"],
            ["ffi_write_zigzag", 4, "rt_ffi_write_zigzag"],
            ["ffi_write_zigzag_from", 5, "rt_ffi_write_zigzag_from"],
            ["ffi_write_zigzag_array", 5, "rt_ffi_write_zigzag_array"],
            ["ffi_write_i64_dec", 4, "rt_ffi_write_i64_dec"],
            ["ffi_read_f64_vec", 2, "rt_ffi_read_f64_vec"],
            ["ffi_read_f64_vec_into", 3, "rt_ffi_read_f64_vec_into"],
            ["ffi_write_f64_vec", 3, "rt_ffi_write_f64_vec"],
            ["ffi_read_i64_vec", 2, "rt_ffi_read_i64_vec"],
            ["ffi_write_i64_vec", 3, "rt_ffi_write_i64_vec"],
            ["ffi_f64_dot_ptr", 3, "rt_ffi_f64_dot_ptr"],
            ["ffi_f64_dot_norm_ptr", 3, "rt_ffi_f64_dot_norm_ptr"],
            ["ffi_alloc_buf", 1, "rt_ffi_alloc_buf"],
            ["ffi_free_buf", 2, "rt_ffi_free_buf"],
            ["ffi_state_get", 0, "rt_ffi_state_get"],
            ["ffi_state_set", 1, "rt_ffi_state_set"],
            ["ffi_handle_new", 1, "rt_ffi_handle_new"],
            ["ffi_handle_get", 1, "rt_ffi_handle_get"],
            ["ffi_handle_set", 2, "rt_ffi_handle_set"],
            ["ffi_handle_take", 1, "rt_ffi_handle_take"],
            ["ffi_handle_put", 2, "rt_ffi_handle_put"],
            ["ffi_handle_poison", 1, "rt_ffi_handle_poison"],
            ["ffi_handle_free", 1, "rt_ffi_handle_free"],
            ["ffi_handle_valid_p", 1, "rt_ffi_handle_valid_p"],
            ["ffi_ext_bytes_wrap", 1, "rt_ffi_ext_bytes_wrap"],
            ["ext_bytes_p", 1, "rt_ext_bytes_p"],
            ["ext_bytes_from_str", 1, "rt_ext_bytes_from_str"],
            ["ext_bytes_len", 1, "rt_ext_bytes_len"],
            ["ext_bytes_u8_at", 2, "rt_ext_bytes_u8_at"],
            ["ext_bytes_u16_at", 2, "rt_ext_bytes_u16_at"],
            ["ext_bytes_u32_at", 2, "rt_ext_bytes_u32_at"],
            ["ext_bytes_i64_at", 2, "rt_ext_bytes_i64_at"],
            ["ext_bytes_u64_at", 2, "rt_ext_bytes_u64_at"],
            ["ext_bytes_slice", 3, "rt_ext_bytes_slice"],
            ["ext_bytes_to_str", 3, "rt_ext_bytes_to_str"],
            ["ext_bytes_crc32c", 4, "rt_ext_bytes_crc32c"],
            ["ext_bytes_eq", 2, "rt_ext_bytes_eq"],
            ["ext_bytes_eq_str_at", 3, "rt_ext_bytes_eq_str_at"],
            ["ext_bytes_cmp_str_range", 4, "rt_ext_bytes_cmp_str_range"],
            ["ext_bytes_f32_dot_at", 4, "rt_ext_bytes_f32_dot_at"],
            ["ext_bytes_f32_l2_at", 4, "rt_ext_bytes_f32_l2_at"],
            ["ffi_secret_alloc", 1, "rt_ffi_secret_alloc"],
            ["ffi_zeroize", 2, "rt_ffi_zeroize"],
            ["sys_fd_read_ptr", 3],
            ["sys_fd_read_exact_ptr", 3],
            ["sys_fd_write_ptr", 3],
            ["sys_fd_read_bytes", 2],
            ["sys_fd_write_bytes", 4]
        ],
        _Th1
    ),
    _Th3 = xa_air_rt_bclo_add_specs(
        [
            ["fd_open", 3],
            ["fd_close", 1],
            ["fd_size", 1],
            ["fd_pread", 3],
            ["fd_pwrite", 3],
            ["fd_write_append", 2],
            ["fd_pread_u8", 3],
            ["fd_pwrite_u8", 5],
            ["fd_fdatasync", 1],
            ["fd_ftruncate", 2],
            ["fd_fallocate", 3],
            ["fd_fallocate_keep_size", 3],
            ["fd_pwrite_u8_slice", 5, "rt_b_fd_pwrite_u8"],
            ["crc32c_u8_vec", 4],
            ["crc32c_str", 4],
            ["crc32_ieee_u8_vec", 4],
            ["crc32_ieee_str", 4],
            ["adler32_update", 4],
            ["adler32_combine", 3],
            ["fd_fsync_dir", 1],
            ["fd_flock", 2],
            ["fd_mmap_ro", 3],
            ["fd_munmap", 1],
            ["fd_mmap_len", 1],
            ["fd_mmap_read_u8", 3],
            ["fd_mmap_read_i64", 2],
            ["fd_mmap_read_i64_vec", 3],
            ["fd_mmap_read_f64_vec", 3],
            ["fd_mmap_read_i32_vec", 3],
            ["fd_mmap_read_f32_vec", 3],
            ["bytes_crc32c", 3],
            ["bytes_to_i64_vec", 3],
            ["bytes_to_f64_vec", 3],
            ["bytes_to_i32_vec", 3],
            ["bytes_to_f32_vec", 3],
            ["bytes_from_tvec", 3],
            ["i32_vec_filter_range", 5],
            ["f64_vec_filter_sel", 5],
            ["i32_vec_hist", 4],
            ["f64_vec_scatter_add", 5],
            ["i64_vec_radix_part8", 4],
            ["i32_vec_pack_cond", 7],
            ["i64_vec_count_distinct_sel", 2],
            ["i64_vec_hash_sum", 4],
            ["f64_vec_mul_add1", 3],
            ["f64_vec_scatter_add2", 6],
            ["i32_vec_filter_sel", 4],
            ["f64_vec_dot_sel", 3],
            ["i32_vec_mask_range", 5],
            ["f64_vec_mask_filter", 6],
            ["f64_vec_mask_dot", 4],
            ["f32_vec_dot_batch", 8],
            ["f32_vec_dot_rows", 7],
            ["f32_vec_dot_at", 5],
            ["ext_bytes_f32_dot_batch", 9],
            ["f64_beam_reset", 4],
            ["f64_beam_merge", 7],
            ["f64_beam_pop", 2],
            ["f64_beam_sort", 3],
            ["f32_vec_rng_select", 10],
            ["f32_beam_step", 10],
            ["f32_beam_search", 10],
            ["u8_vec_hamming_rows", 6],
            ["u8_vec_adc_rows", 6],
            ["uring_probe", 0],
            ["uring_batch_pwrite_sync", 4],
            ["uring_batch_pread_u8", 3],
            ["uring_open", 1],
            ["uring_close", 1],
            ["uring_ring_pwrite_sync", 5],
            ["uring_ring_pread_u8", 4]
        ],
        _Th2
    ),
    _Th4 = xa_air_rt_bclo_add_specs(
        [
            ["bytes_u16_at", 2],
            ["bytes_u56_at", 2],
            ["bytes_u16be_at", 2],
            ["bytes_u32be_at", 2],
            ["fxmulhi", 2],
            ["strbuf_push_u16", 2],
            ["strbuf_push_u32", 2],
            ["strbuf_push_u56", 2],
            ["strbuf_push_u64", 2],
            ["bytes_f64_at", 2],
            ["bytes_f32_at", 2],
            ["bytes_f64be_at", 2],
            ["f64_vec_make", 2],
            ["vec_make", 2],
            ["bytes_ascii_upcase", 1],
            ["bytes_ascii_downcase", 1],
            ["bytes_xxh32", 4],
            ["bytes_xxh64", 4],
            ["bytes_xxh64_low", 4],
            ["bytes_aes128_ecb_block", 2],
            ["bytes_aes128_gcm_seal", 4],
            ["bytes_aes128_gcm_open", 4],
            ["bytes_aes256_gcm_seal", 4],
            ["bytes_aes256_gcm_open", 4],
            ["bytes_aes128_gcm_seal_iv", 4],
            ["bytes_aes128_gcm_open_iv", 4],
            ["bytes_aes256_gcm_seal_iv", 4],
            ["bytes_aes256_gcm_open_iv", 4],
            ["bytes_chacha20_poly1305_seal", 4],
            ["bytes_chacha20_poly1305_open", 4],
            ["secret_slot_aead_seal_into", 7],
            ["secret_slot_aead_open_into", 7],
            ["bytes_sha512", 1],
            ["bytes_sha384", 1],
            ["bytes_sha1", 1],
            ["bytes_hmac_sha1", 2],
            ["bytes_hmac_sha256_init", 1],
            ["bytes_hmac_sha256_mac", 2],
            ["bytes_blake2b", 3],
            ["bytes_blake2b_param", 5],
            ["bytes_modexp_ct", 3],
            ["bytes_keccak_f1600", 1],
            ["bytes_keccak_absorb", 3],
            ["bytes_keccak_sponge", 4],
            ["i64_vec_ntt", 4],
            ["bytes_keccak_f1600_4x", 1],
            ["bytes_keccak_xof4x", 4],
            ["i64_vec_pqmul", 4],
            ["i64_vec_ecc", 4],
            ["strbuf_push_f64", 2],
            ["strbuf_push_f32", 2],
            ["f64_to_bits", 1],
            ["bits_to_f64", 1],
            ["i64_popcnt", 1],
            ["i64_ctz", 1],
            ["i64_clz", 1],
            ["f64_fma", 3],
            ["f32_fma", 3],
            ["f16_bits_to_f32", 1],
            ["f32_to_f16_bits", 1],
            ["vecx_append", 2],
            ["vecx_push", 2],
            ["vecx_sub", 3],
            ["vecx_take", 2],
            ["vecx_drop", 2],
            ["vecx_tail", 1]
        ],
        _Th3
    ),
    xa_air_rt_bclo_add_specs(xa_word_u64_bclo_specs(), _Th4).

%% Returns the complete map of first-class builtin closure descriptors (rt_clo_*) emitted on demand.
xa_air_rt_bclo_table() ->
    xa_air_rt_bclo_table_b(xa_air_rt_bclo_table_a()).

%% Proven result kind of the f32 gather-dot, f64 beam, beam-step and diversity-selection runtime builtins (copying
%% and in-place forms), else nil.
xa_air_rt_simd_fact(Rtn) ->
    case ((Rtn =:= "rt_b_f32_vec_dot_at") orelse
        (Rtn =:= "rt_ext_bytes_f32_dot_at") orelse
        (Rtn =:= "rt_ext_bytes_f32_l2_at")) of
        true -> ["kind", "f64"];
        false -> case ((Rtn =:= "rt_b_f32_vec_rng_select") orelse (Rtn =:= "rt_fbip_f32_vec_rng_select")) of
            true -> ["kind", "i32-vec"];
            false -> case ((Rtn =:= "rt_b_f32_vec_dot_batch") orelse
                (Rtn =:= "rt_fbip_f32_vec_dot_batch") orelse
                (Rtn =:= "rt_b_ext_bytes_f32_dot_batch") orelse
                (Rtn =:= "rt_fbip_ext_bytes_f32_dot_batch") orelse
                (Rtn =:= "rt_b_f32_vec_dot_rows") orelse
                (Rtn =:= "rt_fbip_f32_vec_dot_rows") orelse
                al_truthy(string_eq_at(Rtn, 0, "rt_b_f64_beam_")) orelse
                al_truthy(string_eq_at(Rtn, 0, "rt_fbip_f64_beam_")) orelse
                (Rtn =:= "rt_b_f32_beam_step") orelse
                (Rtn =:= "rt_fbip_f32_beam_step") orelse
                (Rtn =:= "rt_b_f32_beam_search") orelse
                (Rtn =:= "rt_fbip_f32_beam_search") orelse
                (Rtn =:= "rt_b_u8_vec_hamming_rows") orelse
                (Rtn =:= "rt_fbip_u8_vec_hamming_rows") orelse
                (Rtn =:= "rt_b_u8_vec_adc_rows") orelse
                (Rtn =:= "rt_fbip_u8_vec_adc_rows")) of
                true -> ["kind", "f64-vec"];
                false -> nil
            end
        end
    end.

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
                                S = al_str(Hd),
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

%% Select the exact software fallback by opcode, floating-point lane type and lane count.
%% Scalar operations use one lane; integer vectors and preconditioned 32-byte FMA need no helper.
xa_air_fpx_soft_helper(Op, Lane, Lanes) ->
    case (Op =:= "l.f16.widen") of
        true -> "rt_f16_to_f32";
        false -> case (Op =:= "l.f16.narrow") of
            true -> "rt_f32_to_f16";
            false -> case (Op =:= "v.f16.widen") of
                true -> "rt_f16_widen_v";
                false -> case (Op =:= "v.f16.narrow") of
                    true -> "rt_f16_narrow_v";
                    false -> case (Op =:= "l.fma") of
                        true -> case (Lane =:= "f32") of
                            true -> "rt_fma_soft_f32";
                            false -> "rt_fma_soft_f64"
                        end;
                        false -> case (Op =:= "l.fmsub") of
                            true -> case (Lane =:= "f32") of
                                true -> "rt_fmsub_soft_f32";
                                false -> "rt_fmsub_soft_f64"
                            end;
                            false -> case (Op =:= "v.fma") of
                                true -> case (Lane =:= "f32") of
                                    true -> case (Lanes =:= 4) of
                                        true -> "rt_fma_soft_v4f32";
                                        false -> case (Lanes =:= 8) of
                                            true -> nil;
                                            false -> "rt_fma_soft_f32"
                                        end
                                    end;
                                    false -> case (Lane =:= "f64") of
                                        true -> case (Lanes =:= 2) of
                                            true -> "rt_fma_soft_v2f64";
                                            false -> case (Lanes =:= 4) of
                                                true -> nil;
                                                false -> "rt_fma_soft_f64"
                                            end
                                        end;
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
    end.

%% Extracts extra subtype roots from inline `l.alloc`/`l.alloc.fill` header subtags so closed-world shaking
%% never misses heap-allocated floats, raw structs, slices, maps, or typed vectors created without a runtime call.
% local
xa_air_rt_shake_alloc_refs(Args, Acc) ->
    H = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
        true -> al_nth(1, Args);
        false -> nil
    end,
    case ((is_list(H) andalso H =/= []) andalso
        (xa_air_v_op_tag(H) =:= 'imm-i') andalso
        is_number(xa_air_v_op_arg1(H))) of
        true ->
            Sub = (xa_air_v_op_arg1(H) band 248),
            case Sub of
                216 -> al_cons("rt_f64_box", Acc);
                120 -> ["rt_f64_box" | al_cons("rt_w1d_raws_at", Acc)];
                152 -> al_cons("rt_w1d_raws_at", Acc);
                56 -> al_cons("rt_b_f64_vec_len", Acc);
                88 -> al_cons("rt_b_f32_vec_len", Acc);
                136 -> al_cons("rt_b_i64_vec_len", Acc);
                184 -> al_cons("rt_b_i32_vec_len", Acc);
                248 -> al_cons("rt_b_u8_vec_len", Acc);
                200 -> al_cons("rt_b_slice_ref", Acc);
                168 -> al_cons("rt_w1d_hnode_eq", Acc);
                _ -> Acc
            end;
        false -> ["rt_f64_box" | ["rt_w1d_raws_at" | ["rt_b_f64_vec_len" | ["rt_b_f32_vec_len" | ["rt_b_i64_vec_len" | ["rt_b_i32_vec_len" | ["rt_b_u8_vec_len" | ["rt_b_slice_ref" | al_cons("rt_w1d_hnode_eq", Acc)]]]]]]]]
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
                false -> case ((Op =:= "h.const") orelse (Op =:= "l.const")) of
                    true -> case (is_list(Args) andalso Args =/= []) of
                        true ->
                            Tg = xa_air_v_op_tag(al_car(Args)),
                            V = xa_air_v_op_arg1(al_car(Args)),
                            case (Tg =:= 'imm-sym') of
                                true -> S = case is_list(V) of
                                    true -> V;
                                    false -> al_str(V)
                                end,
                                case ((S =:= "t") orelse (S =:= "nil") orelse al_truthy(string_eq_at(S, 0, "rt_"))) of
                                    true -> al_cons(S, Acc);
                                    false -> ["rt_intern_buf" | al_cons(S, Acc)]
                                end;
                                false -> case (Tg =:= 'imm-f') of
                                    true -> al_cons("rt_f64_box", Acc);
                                    false -> case ((Tg =:= 'imm-i') andalso
                                        is_number(V) andalso
                                        (not is_float(V)) andalso
                                        (not al_truthy(xa_air_rt_fixnum_fits_p(V))) andalso
                                        ((Op =:= "h.const") orelse
                                            al_truthy(begin
                                                Ds = xa_air_inst_dsts(Ins),
                                                ((is_list(Ds) andalso Ds =/= []) andalso (al_nth(1, al_car(Ds)) =:= "val"))
                                            end))) of
                                        true -> al_cons("rt_cstr_to_num", Acc);
                                        false -> case (Tg =:= 'imm-data') of
                                            true -> Ds_1 = case is_list(V) of
                                                true -> V;
                                                false -> al_str(V)
                                            end,
                                            case ((al_len(Ds_1) >= 3) andalso (al_sub(Ds_1, 0, 3) =:= "bi_")) of
                                                true -> al_cons("rt_cstr_to_num", Acc);
                                                false -> case ((al_len(Ds_1) >= 4) andalso (al_sub(Ds_1, 0, 4) =:= "sym_")) of
                                                    true -> al_cons("rt_intern_buf", Acc);
                                                    false -> case (((al_len(Ds_1) >= 4) andalso (al_sub(Ds_1, 0, 4) =:= "f64_")) orelse
                                                        ((al_len(Ds_1) >= 5) andalso (al_sub(Ds_1, 0, 5) =:= "xf64_"))) of
                                                        true -> al_cons("rt_f64_box", Acc);
                                                        false -> Acc
                                                    end
                                                end
                                            end;
                                            false -> Acc
                                        end
                                    end
                                end
                            end;
                        false -> Acc
                    end;
                    false -> case (Op =:= "h.arena.enter") of
                        true -> al_cons("rt_arena_enter", Acc);
                        false -> case (Op =:= "h.arena.exit") of
                            true -> ["rt_arena_exit" | al_cons("rt_arena_exit_mv", Acc)];
                            false -> case (Op =:= "h.catch.enter") of
                                true -> ["rt_catch_barrier" | al_cons("rt_err_catch_depth", Acc)];
                                false -> case ((Op =:= "call.clo") orelse (Op =:= "h.mv.call")) of
                                    true -> al_cons("rt_call_clo", Acc);
                                    false -> case ((Op =:= "l.alloc") orelse (Op =:= "l.alloc.fill")) of
                                        true -> xa_air_rt_shake_alloc_refs(Args, ["rt_alloc" | ["rt_alloc_slow" | al_cons("rt_rem_slot", Acc)]]);
                                        false -> case (Op =:= "l.store.wb") of
                                            true -> al_cons("rt_rem_slot", Acc);
                                            false -> case ((Op =:= "l.sdiv") orelse (Op =:= "l.udiv") orelse (Op =:= "l.srem") orelse (Op =:= "l.urem")) of
                                                true -> al_cons("rt_div_zero", Acc);
                                                false -> case ((Op =:= "l.fma") orelse
                                                    (Op =:= "l.fmsub") orelse
                                                    (Op =:= "v.fma") orelse
                                                    (Op =:= "l.f16.widen") orelse
                                                    (Op =:= "l.f16.narrow") orelse
                                                    (Op =:= "v.f16.widen") orelse
                                                    (Op =:= "v.f16.narrow")) of
                                                    true -> Ty = al_nth(1, al_car(xa_air_inst_dsts(Ins))),
                                                    Lane = case (is_list(Ty) andalso Ty =/= []) of
                                                        true -> al_str(al_nth(1, Ty));
                                                        false -> Ty
                                                    end,
                                                    Lanes = case (is_list(Ty) andalso Ty =/= []) of
                                                        true -> al_nth(2, Ty);
                                                        false -> 1
                                                    end,
                                                    Rt = xa_air_fpx_soft_helper(Op, Lane, Lanes),
                                                    case (Op =:= "v.f16.widen") of
                                                        true -> [Rt | al_cons("rt_f16_to_f32", Acc)];
                                                        false -> case (Op =:= "v.f16.narrow") of
                                                            true -> [Rt | al_cons("rt_f32_to_f16", Acc)];
                                                            false -> case al_truthy(Rt) of
                                                                true -> al_cons(Rt, Acc);
                                                                false -> Acc
                                                            end
                                                        end
                                                    end;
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
                true -> A1 = al_cons(xa_air_v_callee_name(Args), Acc),
                case al_null(xa_air_v_get_attr(xa_air_term_attrs(Tm), "ret-guard")) of
                    true -> A1;
                    false -> ["rt_tail_guard" | al_cons("rt_err_i64_val", A1)]
                end;
                false -> case (Op =:= "tailcall.clo") of
                    true -> A1_1 = al_cons("rt_call_clo", Acc),
                    case al_null(xa_air_v_get_attr(xa_air_term_attrs(Tm), "ret-guard")) of
                        true -> A1_1;
                        false -> ["rt_tail_guard" | al_cons("rt_err_i64_val", A1_1)]
                    end;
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

%% True when integer `n` fits in a 61-bit tagged fixnum without needing a `xbig_*` / `rt_cstr_to_num` slot.
% local
xa_air_rt_fixnum_fits_p(N) ->
    (is_number(N) andalso
        (not is_float(N)) andalso
        (N >= -1152921504606846976) andalso
        (N =< 1152921504606846975)).

%% True when float literal string `s` lowers to static IEEE-754 bits (hex or special inf/nan) rather than `rt_b_f64`.
% local
xa_air_rt_f64_static_str_p(S) ->
    case xa_air_hex_imm_p(S) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Low = string:lowercase(S),
                ((Low =:= "inf") orelse (Low =:= "+inf") orelse (Low =:= "-inf") orelse (Low =:= "nan"))
            end
    end.

%% Push elements of vector `v` onto quote-root worklist `stk` at init-frame slot `slot`.
% local
xa_air_rt_qval_push_vec(V, I, Slot, Stk) ->
    case (I < 0) of
        true -> Stk;
        false -> xa_air_rt_qval_push_vec(V, al_wrap((I - 1)), Slot, al_cons(al_cons(Slot, al_at(V, I)), Stk))
    end.

%% Push every element of proper list `xs` onto quote-root worklist `stk` at `slot`.
% local
xa_air_rt_qval_push_elems(Xs, Slot, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_air_rt_qval_push_elems(al_cdr(Xs), Slot, al_cons(al_cons(Slot, al_car(Xs)), Stk))
    end.

%% Push every car and non-nil tail of proper or improper list `xs` onto quote-root worklist `stk` at `slot`,
%% preserving dotted `__xa_vec_lit` / `__xa_map_lit` tails as single values (matching `xa-be-a64-q-list-split`).
% local
xa_air_rt_qval_push_list(Xs, Slot, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            is_atom(al_car(Xs)) andalso
            al_truthy(begin
                Hd = al_str(al_car(Xs)),
                ((Hd =:= "__xa_vec_lit") orelse (Hd =:= "__xa_map_lit"))
            end)) of
            true -> al_cons(al_cons(Slot, Xs), Stk);
            false -> case (is_list(Xs) andalso Xs =/= []) of
                true -> xa_air_rt_qval_push_list(al_cdr(Xs), Slot, al_cons(al_cons(Slot, al_car(Xs)), Stk));
                false -> al_cons(al_cons(Slot, Xs), Stk)
            end
        end
    end.

%% Push every key and value of compile-time map `m` onto quote-root worklist `stk` at `slot`.
% local
xa_air_rt_qval_push_map(Ks, M, Slot, Stk) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Stk;
        false ->
            K = al_car(Ks),
            xa_air_rt_qval_push_map(
                al_cdr(Ks),
                M,
                Slot,
                [al_cons(Slot, K) | al_cons(al_cons(Slot, maps:get(K, M, nil)), Stk)]
            )
    end.

%% Walk quote-root worklist `stk` of `(slot . datum)` pairs, accumulating a 5-bit requirement bitmask:
%% 1=f64 (`rt_b_f64`), 2=bigint (`rt_cstr_to_num`), 4=map (`rt_b_map_from_pairs`),
%% 8=wide-vec (`rt_w2p_alloc_vec_nil`), 16=cons (`rt_b_cons`).
% local
xa_air_rt_scan_qval_loop(Stk, Flags) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Flags;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Slot = al_car(It),
            X = al_cdr(It),
            case (X =:= nil orelse X =:= []) of
                true -> xa_air_rt_scan_qval_loop(Rem, Flags);
                false -> case is_float(X) of
                    true -> xa_air_rt_scan_qval_loop(Rem, (Flags bor 1));
                    false -> case is_number(X) of
                        true -> xa_air_rt_scan_qval_loop(
                            Rem,
                            case al_truthy(xa_air_rt_fixnum_fits_p(X)) of
                                true -> Flags;
                                false -> (Flags bor 2)
                            end
                        );
                        false -> case is_list(X) of
                            true -> xa_air_rt_scan_qval_loop(Rem, Flags);
                            false -> case is_atom(X) of
                                true -> xa_air_rt_scan_qval_loop(
                                    Rem,
                                    case (string:lowercase(al_str(X)) =:= "t") of
                                        true -> Flags;
                                        false -> (Flags bor 128)
                                    end
                                );
                                false -> case is_map(X) of
                                    true -> xa_air_rt_scan_qval_loop(xa_air_rt_qval_push_map(maps:keys(X), X, Slot, Rem), (Flags bor 4));
                                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                                        true -> N = al_len(X),
                                        Staged = case (N =:= 0) of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                xa_init_qvec_staged_p(Slot, N)
                                        end,
                                        Slot1 = case (N =:= 0) of
                                            true -> Slot;
                                            false -> case al_truthy(Staged) of
                                                true -> al_wrap((Slot + N));
                                                false -> al_wrap((Slot + 1))
                                            end
                                        end,
                                        F1 = (Flags bor case al_truthy(Staged) of
    true -> 64;
    false -> 72
end),
                                        xa_air_rt_scan_qval_loop(xa_air_rt_qval_push_vec(X, al_wrap((N - 1)), Slot1, Rem), F1);
                                        false -> case (is_list(X) andalso X =/= []) of
                                            true -> Hd = al_car(X),
                                            case (is_atom(Hd) andalso (al_str(Hd) =:= "__xa_map_lit")) of
                                                true -> xa_air_rt_scan_qval_loop(al_cons(al_cons(Slot, al_cdr(X)), Rem), (Flags bor 4));
                                                false -> case (is_atom(Hd) andalso (al_str(Hd) =:= "__xa_vec_lit")) of
                                                    true -> Elems = al_cdr(X),
                                                    case (not al_truthy(xa_air_proper_list_p(Elems))) of
                                                        true -> error("Malformed vector literal: improper argument list");
                                                        false ->
                                                            N_1 = xa_list_len(Elems),
                                                            Staged_1 = case (N_1 =:= 0) of
                                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                                _ ->
                                                                    xa_init_qvec_staged_p(Slot, N_1)
                                                            end,
                                                            Slot1_1 = case (N_1 =:= 0) of
                                                                true -> Slot;
                                                                false -> case al_truthy(Staged_1) of
                                                                    true -> al_wrap((Slot + N_1));
                                                                    false -> al_wrap((Slot + 1))
                                                                end
                                                            end,
                                                            F1_1 = (Flags bor case al_truthy(Staged_1) of
    true -> 64;
    false -> 72
end),
                                                            xa_air_rt_scan_qval_loop(xa_air_rt_qval_push_elems(Elems, Slot1_1, Rem), F1_1)
                                                    end;
                                                    false -> S1 = al_wrap((Slot + 1)),
                                                    xa_air_rt_scan_qval_loop(
                                                        xa_air_rt_qval_push_list(al_cdr(X), S1, al_cons(al_cons(S1, al_car(X)), Rem)),
                                                        (Flags bor 16)
                                                    )
                                                end
                                            end;
                                            false -> xa_air_rt_scan_qval_loop(Rem, Flags)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Convert a quote-requirement bitmask `flags` into exact runtime initializer roots onto `acc`.
%% Bit 1 records any float in quotes/data (`rt_f64_box` on both x86-64 and AArch64, or `rt_b_f64` when `f64-p` is
%% explicitly requested); bit 32 records a static IEEE-754 float datum (`inf`/`nan`/hex); bit 64 records any vector literal.
xa_air_rt_qflags_to_roots(Flags, F64P, Acc) ->
    A00 = case (not ((Flags band 32) =:= 0)) of
        true -> al_cons("rt_f64_box", Acc);
        false -> Acc
    end,
    A0 = case (not ((Flags band 1) =:= 0)) of
        true ->
            al_cons(case al_truthy(F64P) of
    true -> "rt_b_f64";
    false -> "rt_f64_box"
end, A00);
        false -> A00
    end,
    A1 = case (not ((Flags band 2) =:= 0)) of
        true -> al_cons("rt_cstr_to_num", A0);
        false -> A0
    end,
    A2 = case (not ((Flags band 4) =:= 0)) of
        true -> al_cons("rt_b_map_from_pairs", A1);
        false -> A1
    end,
    A3 = case (not ((Flags band 8) =:= 0)) of
        true -> al_cons("rt_w2p_alloc_vec_nil", A2);
        false -> A2
    end,
    A4 = case (not ((Flags band 64) =:= 0)) of
        true -> al_cons("rt_b_vec", A3);
        false -> A3
    end,
    A5 = case (not ((Flags band 128) =:= 0)) of
        true -> al_cons("rt_intern_buf", A4);
        false -> A4
    end,
    case (not ((Flags band 16) =:= 0)) of
        true -> al_cons("rt_b_cons", A5);
        false -> A5
    end.

%% Accumulate quote-requirement bitmask across `(qid . datum)` entries `quos`.
% local
xa_air_rt_scan_quos_flags(Quos, Flags) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> Flags;
        false ->
            xa_air_rt_scan_quos_flags(
                al_cdr(Quos),
                xa_air_rt_scan_qval_loop([al_cons(0, al_cdr(al_car(Quos)))], Flags)
            )
    end.

%% Scan `(qid . datum)` quote entries `quos` and prepend only the runtime initializer helpers they actually need.
xa_air_rt_scan_quos_roots(Quos, F64P, Acc) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> Acc;
        false -> xa_air_rt_qflags_to_roots(xa_air_rt_scan_quos_flags(Quos, 0), F64P, Acc)
    end.

%% Accumulate quote-requirement bitmask across AIR module `(data name kind payload)` entries `ds`.
% local
xa_air_rt_scan_mod_data_flags(Ds, Flags) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Flags;
        false ->
            D = al_car(Ds),
            Kd = al_nth(1, D),
            Pl = al_nth(2, D),
            case (Kd =:= "bigint") of
                true -> xa_air_rt_scan_mod_data_flags(al_cdr(Ds), (Flags bor 2));
                false -> case (Kd =:= "symbol") of
                    true -> xa_air_rt_scan_mod_data_flags(
                        al_cdr(Ds),
                        case (string:lowercase(al_str(Pl)) =:= "t") of
                            true -> Flags;
                            false -> (Flags bor 128)
                        end
                    );
                    false -> case (Kd =:= "f64") of
                        true -> S = case is_float(Pl) of
                            true -> al_str(Pl);
                            false -> al_str(Pl)
                        end,
                        xa_air_rt_scan_mod_data_flags(
                            al_cdr(Ds),
                            case al_truthy(xa_air_rt_f64_static_str_p(S)) of
                                true -> (Flags bor 32);
                                false -> (Flags bor 1)
                            end
                        );
                        false -> case (Kd =:= "map") of
                            true -> xa_air_rt_scan_mod_data_flags(al_cdr(Ds), xa_air_rt_scan_qval_loop([al_cons(0, Pl)], (Flags bor 4)));
                            false -> case (Kd =:= "pair") of
                                true -> xa_air_rt_scan_mod_data_flags(
                                    al_cdr(Ds),
                                    xa_air_rt_scan_qval_loop([al_cons(0, Pl)], (Flags bor 16))
                                );
                                false -> case (Kd =:= "vec") of
                                    true -> xa_air_rt_scan_mod_data_flags(
                                        al_cdr(Ds),
                                        xa_air_rt_scan_qval_loop([al_cons(0, Pl)], (Flags bor 64))
                                    );
                                    false -> xa_air_rt_scan_mod_data_flags(al_cdr(Ds), Flags)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Scan AIR module data `ds` and prepend only the runtime initializer helpers required by bigint/f64/quote entries.
xa_air_rt_scan_mod_data_roots(Ds, F64P, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Acc;
        false -> xa_air_rt_qflags_to_roots(xa_air_rt_scan_mod_data_flags(Ds, 0), F64P, Acc)
    end.

%% True when any operand in `ops` is a non-static `imm-f` literal that x86-64 codegen lowers via `rt_b_f64`.
% local
xa_air_rt_ops_has_immf_p(Ops) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Op = al_car(Ops),
            ((xa_air_v_op_tag(Op) =:= 'imm-f') andalso
                (not al_truthy(xa_air_rt_f64_static_str_p(al_str(xa_air_v_op_arg1(Op))))))
        end) of
            true -> true;
            false -> xa_air_rt_ops_has_immf_p(al_cdr(Ops))
        end
    end.

%% True when any instruction in block `insts[i..n)` holds a non-static `imm-f` operand.
% local
xa_air_rt_insts_has_immf_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_rt_ops_has_immf_p(xa_air_inst_args(xa_air_v_inst_at(Insts, I)))) of
            true -> true;
            false -> xa_air_rt_insts_has_immf_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% True when any block in `blks[i..n)` holds a non-static `imm-f` operand.
% local
xa_air_rt_blks_has_immf_p(Blks, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(begin
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            case xa_air_rt_insts_has_immf_p(Insts, 0, xa_air_v_ninsts(Insts)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (not (Tm =:= nil orelse Tm =:= [])) of
                        true ->
                            xa_air_rt_ops_has_immf_p(xa_air_term_args(Tm));
                        false -> nil
                    end
            end
        end) of
            true -> true;
            false -> xa_air_rt_blks_has_immf_p(Blks, al_wrap((I + 1)), N)
        end
    end.

%% True when any AIR function in `fns` references a non-static inline `imm-f` operand (needing `rt_b_f64` on x86-64).
xa_air_rt_scan_fns_immf_p(Fns) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Blks = xa_air_fn_blocks(al_car(Fns)),
            xa_air_rt_blks_has_immf_p(Blks, 0, xa_air_v_nblks(Blks))
        end) of
            true -> true;
            false -> xa_air_rt_scan_fns_immf_p(al_cdr(Fns))
        end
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
    CoreRoots = xa_air_rt_shake_core_roots(),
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

%% Include calls introduced after Alien-S lowering in the raw runtime and template reachability graphs.
% local
xa_air_rt_raw_fpx_refs(Hd, Target, Acc) ->
    Refs = case (Hd =:= "fma") of
        true -> ["rt_fma_soft_f64"];
        false -> case (Hd =:= "f32-fma") of
            true -> ["rt_fma_soft_f32"];
            false -> case (Hd =:= "fmsub") of
                true -> ["rt_fmsub_soft_f64"];
                false -> case (Hd =:= "f32-fmsub") of
                    true -> ["rt_fmsub_soft_f32"];
                    false -> case (Hd =:= "f16-widen") of
                        true -> ["rt_f16_to_f32"];
                        false -> case (Hd =:= "f16-narrow") of
                            true -> ["rt_f32_to_f16"];
                            false -> case (Hd =:= "vfma") of
                                true -> ["rt_fma_soft_v2f64", "rt_fma_soft_v4f32"];
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end,
    Chain = case al_truthy(Refs) of
        true -> xa_air_rt_target_chain(Target);
        false -> nil
    end,
    case (al_truthy(xa_air_rt_in_list_p("x86-64", Chain)) orelse
        al_truthy(xa_air_rt_in_list_p("wasm32", Chain))) of
        true -> xa_rev_prepend(Refs, Acc);
        false -> Acc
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
                false -> case is_float(Form) of
                    true -> xa_air_rt_raw_scan_body(Rem, Target, BcloTbl, Acc);
                    false -> case (not (is_list(Form) andalso Form =/= [])) of
                        true -> xa_air_rt_raw_scan_body(Rem, Target, BcloTbl, Acc);
                        false -> case (not al_truthy(xa_air_proper_list_p(Form))) of
                            true -> xa_air_rt_raw_scan_body([al_car(Form) | al_cons(al_cdr(Form), Rem)], Target, BcloTbl, Acc);
                            false -> Hd = xa_air_rt_kw_str(al_car(Form)),
                            Acc_1 = xa_air_rt_raw_fpx_refs(Hd, Target, Acc),
                            case (Hd =:= "impl") of
                                true -> Branch = xa_air_rt_pick_impl(al_cdr(Form), Target),
                                xa_air_rt_raw_scan_body(
                                    case (Branch =:= nil orelse Branch =:= []) of
                                        true -> Rem;
                                        false -> xa_air_rt_raw_push_list(Branch, Rem)
                                    end,
                                    Target,
                                    BcloTbl,
                                    Acc_1
                                );
                                false -> case ((Hd =:= "let") orelse (Hd =:= "let*")) of
                                    true -> Stk1 = xa_air_rt_raw_push_list(al_cdr(al_cdr(Form)), Rem),
                                    Stk2 = xa_air_rt_raw_push_let_inits(al_nth(1, Form), Stk1),
                                    xa_air_rt_raw_scan_body(Stk2, Target, BcloTbl, Acc_1);
                                    false -> case (Hd =:= "let-mv") of
                                        true -> Stk1_1 = xa_air_rt_raw_push_list(al_cdr(al_cdr(al_cdr(Form))), Rem),
                                        Stk2_1 = al_cons(al_nth(2, Form), Stk1_1),
                                        xa_air_rt_raw_scan_body(Stk2_1, Target, BcloTbl, Acc_1);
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
                                                    true -> al_cons(Nm, Acc_1);
                                                    false -> Acc_1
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
                                                    Acc_1
                                                );
                                                false -> case ((Hd =:= "call-ext-ty") orelse (Hd =:= "call-ext-raw-ty")) of
                                                    true -> xa_air_rt_raw_scan_body(
                                                        xa_air_rt_raw_push_list(al_cdr(al_cdr(al_cdr(al_cdr(Form)))), Rem),
                                                        Target,
                                                        BcloTbl,
                                                        Acc_1
                                                    );
                                                    false -> case ((Hd =:= "sys") orelse (Hd =:= "sys-void")) of
                                                        true -> Stk1_3 = xa_air_rt_raw_push_list(al_cdr(al_cdr(Form)), Rem),
                                                        case al_truthy(xa_air_rt_target_pal_sys_p(Target)) of
                                                            true ->
                                                                xa_air_rt_raw_scan_body(
                                                                    Stk1_3,
                                                                    Target,
                                                                    BcloTbl,
                                                                    al_cons(xa_air_rt_sys_pal_name(xa_air_rt_lbl_str(al_nth(1, Form))), Acc_1)
                                                                );
                                                            false -> xa_air_rt_raw_scan_body(Stk1_3, Target, BcloTbl, Acc_1)
                                                        end;
                                                        false -> case ((Hd =:= "sym-addr") orelse (Hd =:= "data") orelse (Hd =:= "sym")) of
                                                            true -> Nm_1 = xa_air_rt_lbl_str(al_nth(1, Form)),
                                                            xa_air_rt_raw_scan_body(
                                                                Rem,
                                                                Target,
                                                                BcloTbl,
                                                                case is_list(Nm_1) of
                                                                    true -> al_cons(Nm_1, Acc_1);
                                                                    false -> Acc_1
                                                                end
                                                            );
                                                            false -> case ((Hd =:= "call-clo") orelse (Hd =:= "tailcall-clo")) of
                                                                true -> xa_air_rt_raw_scan_body(
                                                                    xa_air_rt_raw_push_list(al_cdr(Form), Rem),
                                                                    Target,
                                                                    BcloTbl,
                                                                    al_cons("rt_call_clo", Acc_1)
                                                                );
                                                                false -> case ((Hd =:= "sdiv") orelse (Hd =:= "udiv") orelse (Hd =:= "srem") orelse (Hd =:= "urem")) of
                                                                    true -> xa_air_rt_raw_scan_body(
                                                                        xa_air_rt_raw_push_list(al_cdr(Form), Rem),
                                                                        Target,
                                                                        BcloTbl,
                                                                        al_cons("rt_div_zero", Acc_1)
                                                                    );
                                                                    false -> case ((Hd =:= "xa-s-byte-at") orelse
                                                                        (Hd =:= "xa-s-load-u64") orelse
                                                                        (Hd =:= "xa-s-byte-put") orelse
                                                                        (Hd =:= "xa-s-mmio-load") orelse
                                                                        (Hd =:= "xa-s-mmio-put") orelse
                                                                        (Hd =:= "xa-s-atomic-load") orelse
                                                                        (Hd =:= "xa-s-atomic-store") orelse
                                                                        (Hd =:= "xa-s-atomic-cas") orelse
                                                                        (Hd =:= "xa-s-atomic-xadd")) of
                                                                        true -> xa_air_rt_raw_scan_body(
                                                                            xa_air_rt_raw_push_list(al_cdr(al_cdr(Form)), Rem),
                                                                            Target,
                                                                            BcloTbl,
                                                                            al_cons("rt_prim_oob", Acc_1)
                                                                        );
                                                                        false -> case ((Hd =:= "xa-s-load-w") orelse (Hd =:= "xa-s-put-w")) of
                                                                            true -> Mode = xa_air_rt_kw_str(al_nth(3, Form)),
                                                                            W = al_nth(1, Form),
                                                                            ArgsRem = al_cdr(al_cdr(al_cdr(al_cdr(Form)))),
                                                                            xa_air_rt_raw_scan_body(
                                                                                xa_air_rt_raw_push_list(ArgsRem, Rem),
                                                                                Target,
                                                                                BcloTbl,
                                                                                case ((Mode =:= "none") andalso ((Hd =:= "xa-s-load-w") orelse (W == 8))) of
                                                                                    true -> Acc_1;
                                                                                    false -> al_cons("rt_prim_oob", Acc_1)
                                                                                end
                                                                            );
                                                                            false -> case ((Hd =:= "xa-s-call-leaf") orelse (Hd =:= "xa-s-call-leaf-sync")) of
                                                                                true -> Nm_2 = xa_air_rt_lbl_str(al_nth(1, Form)),
                                                                                xa_air_rt_raw_scan_body(
                                                                                    xa_air_rt_raw_push_list(al_cdr(al_cdr(Form)), Rem),
                                                                                    Target,
                                                                                    BcloTbl,
                                                                                    case is_list(Nm_2) of
                                                                                        true -> al_cons(Nm_2, Acc_1);
                                                                                        false -> Acc_1
                                                                                    end
                                                                                );
                                                                                false -> case (Hd =:= "f") of
                                                                                    true -> xa_air_rt_raw_scan_body(Rem, Target, BcloTbl, Acc_1);
                                                                                    false -> case (Hd =:= "trap") of
                                                                                        true -> Kind = xa_air_rt_kw_str(al_nth(1, Form)),
                                                                                        xa_air_rt_raw_scan_body(
                                                                                            Rem,
                                                                                            Target,
                                                                                            BcloTbl,
                                                                                            al_cons(case (Kind =:= "user") of
                                                                                                true -> "rt_b_error";
                                                                                                false -> xa_air_rt_trap_label(Kind)
                                                                                            end, Acc_1)
                                                                                        );
                                                                                        false -> xa_air_rt_raw_scan_body(xa_air_rt_raw_push_list(al_cdr(Form), Rem), Target, BcloTbl, Acc_1)
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Returns true when a PAL data label is an FFI diagnostic string (`rt_d_ffi_*`) or FFI table (`rt_d_pow10_16`).
xa_air_rt_pal_ffi_str_p(Nm) ->
    (((al_len(Nm) >= 9) andalso (al_sub(Nm, 0, 9) =:= "rt_d_ffi_")) orelse (Nm =:= "rt_d_pow10_16")).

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

%% Returns the minimal GC, allocation, symbol and core trap routines every shaken raw runtime keeps.
%% Non-core helpers (`rt_b_error`, `rt_arena_*`, `rt_b_string_to_symbol`, `rt_alloc_clo`, `rt_div_zero`,
%% `rt_err_arity_clo`, and dead 1-gen GC helpers) stay reachable only when actually referenced.
xa_air_rt_shake_core_roots() ->
    [
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_gc_run",
        "rt_gc_grow_for",
        "rt_intern_buf",
        "rt_str_alloc",
        "rt_sb_stack_err",
        "rt_prim_oob",
        "rt_fatal_str",
        "rt_restore_heap_regs",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth"
    ].

%% Minimal core roots for compact shaken builds: GC, allocation, and symbol interning stay live only when reached.
xa_air_rt_compact_core_roots() ->
    [
        "rt_restore_heap_regs",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_type",
        "rt_sb_stack_err",
        "rt_prim_oob"
    ].

%% Compact core roots for non-JIT `--lib` objects: minimal core trap set.
xa_air_rt_compact_lib_core_roots() ->
    xa_air_rt_compact_core_roots().

%% Transitive runtime dependencies of hand-assembled native trampolines for exact reachability worklists.
xa_air_rt_tramp_deps(Key, Rest) ->
    case (Key =:= "rt_gc_entry") of
        true -> al_cons("rt_gc_run", Rest);
        false -> case (Key =:= "rt_b_xa_try") of
            true -> ["rt_intern_buf" | ["rt_b_vec" | ["rt_arena_unwind_to" | ["rt_err_catch_depth" | ["rt_fatal_str" | al_cons("rt_call_clo", Rest)]]]]];
            false -> case ((Key =:= "rt_unwind_return") orelse (Key =:= "rt_bad_ret")) of
                true -> ["rt_err_catch_depth" | ["rt_arena_unwind_to" | al_cons("rt_fatal_str", Rest)]];
                false -> case (Key =:= "rt_catch_barrier") of
                    true -> ["rt_err_catch_depth" | ["rt_arena_unwind_to" | al_cons("rt_fatal_str", Rest)]];
                    false -> case ((Key =:= "rt_tail_guard") orelse (Key =:= "rt_tail_guard_chk")) of
                        true -> ["rt_err_i64_val" | al_cons("rt_err_type", Rest)];
                        false -> case (Key =:= "rt_call_clo") of
                            true -> ["rt_err_notfn" | ["rt_err_arity_clo" | al_cons("rt_err_arity", Rest)]];
                            false -> case (Key =:= "rt_call_clo_vec") of
                                true -> ["rt_err_notfn" | ["rt_err_type" | ["rt_err_not_vec" | ["rt_err_arity_clo" | ["rt_prim_oob" | al_cons("rt_sb_stack_err", Rest)]]]]];
                                false -> case (Key =:= "rt_jit_invoke_tramp") of
                                    true -> al_cons("rt_err_arity", Rest);
                                    false -> Rest
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% A stock static ELF without a JIT host cannot populate the JIT chain. Bind the same ABI names
%% to the small diagnostic and no-op alternatives without retaining their unreachable JIT bodies.
xa_air_rt_standalone_jit_alts() ->
    [
        ["rt_b_xa_jit_call" | "rt_aot_jit_call"],
        ["rt_w2s_jit_cli_exec" | "rt_aot_jit_cli_exec"],
        ["rt_w2s_unwind_try_jit" | "rt_aot_jit_unwind"]
    ].

%% Unconditional non-JIT sandbox-mode-2 aliases: in any non-JIT binary TC[320] can never enter sandbox mode 1 or 2,
%% so sandbox-only fuel charges, cap checks, JIT-eval memo cleanup and `*_sb` slow paths are provably unreachable.
xa_air_rt_nonjit_sb_alts() ->
    [
        ["rt_w2s_jev_memo_end" | "rt_aot_jit_unwind"],
        ["rt_w1d_sb_charge" | "rt_aot_jit_unwind"],
        ["rt_w1n_sb_charge" | "rt_aot_jit_unwind"],
        ["rt_sb_charge" | "rt_aot_jit_unwind"],
        ["rt_w1d_sb_fuel_chk" | "rt_aot_jit_unwind"],
        ["rt_w1s_chk_cap" | "rt_aot_jit_unwind"],
        ["rt_w1d_key_cmp_charge" | "rt_aot_jit_unwind"],
        ["rt_w1d_hnode_eq_sb" | "rt_err_type"],
        ["rt_w1d_hnode_no_nan_sb" | "rt_err_type"],
        ["rt_w1d_string_join_sb" | "rt_err_type"],
        ["rt_w1d_substring_sb" | "rt_err_type"],
        ["rt_w1d_str_append2_sb" | "rt_err_type"],
        ["rt_w1d_nth_sb" | "rt_err_type"],
        ["rt_w1d_length_sb" | "rt_err_type"],
        ["rt_w1d_hash_bytes_sb" | "rt_err_type"],
        ["rt_w2p_sb_sym_cap" | "rt_err_type"],
        ["rt_w1s_fatal_sb_mem" | "rt_err_type"],
        ["rt_w1n_fatal_sb_mem" | "rt_err_type"],
        ["rt_sandbox_mem_err" | "rt_err_type"],
        ["rt_sandbox_fuel_err" | "rt_err_type"]
    ].

%% Compact no-par alternatives for `--lib` objects that never spawn actors, nodes, futures or work-steal pool jobs.
xa_air_rt_compact_nopar_alts() ->
    [
        ["rt_sb_unlock_locks" | "rt_sb_unlock_locks_nopar"],
        ["rt_lib_stop_threads" | "rt_lib_stop_threads_nopar"],
        ["rt_lib_actor_detach" | "rt_lib_actor_detach_nopar"]
    ].

%% Closed-world static-ELF aliases for programs with no reachable floats (`!flt-p`), bound to exclusive static-only
%% 3-6 B targets (`rt_lib_stop_threads_nopar` returning 0, `rt_lib_abi_version` returning 1) for AArch64 stub safety.
% local
xa_air_rt_no_flt_elf_alts() ->
    [
        ["rt_w1d_has_nan" | "rt_lib_stop_threads_nopar"],
        ["rt_w1d_eq_self_kind" | "rt_lib_stop_threads_nopar"],
        ["rt_b_f64_to_str" | "rt_lib_stop_threads_nopar"],
        ["rt_f64_to_str_raw" | "rt_lib_stop_threads_nopar"],
        ["rt_ryu_format" | "rt_lib_stop_threads_nopar"],
        ["rt_b_f64_add" | "rt_lib_stop_threads_nopar"],
        ["rt_b_f64_sub" | "rt_lib_stop_threads_nopar"],
        ["rt_b_f64_mul" | "rt_lib_stop_threads_nopar"],
        ["rt_b_f64_div" | "rt_lib_stop_threads_nopar"],
        ["rt_b_f64_to_int" | "rt_lib_stop_threads_nopar"],
        ["rt_b_f64" | "rt_lib_stop_threads_nopar"],
        ["rt_f64_parse_str" | "rt_lib_stop_threads_nopar"],
        ["rt_f64_box" | "rt_lib_stop_threads_nopar"],
        ["rt_w1d_cmp_f64" | "rt_lib_stop_threads_nopar"],
        ["rt_w1d_has_nan_eq" | "rt_lib_abi_version"],
        ["rt_w1d_eq_self_fast" | "rt_lib_abi_version"],
        ["rt_w1d_hnode_no_nan" | "rt_lib_abi_version"]
    ].

%% Closed-world static-ELF aliases for programs with no reachable `future`/`force` (`!fut-p`).
% local
xa_air_rt_no_fut_elf_alts() ->
    [
        ["rt_w1s_fut_weak_sweep" | "rt_lib_actor_detach_nopar"],
        ["rt_w1s_fut_weak_release_all" | "rt_lib_actor_detach_nopar"],
        ["rt_w2p_fut_drain_dead" | "rt_lib_actor_detach_nopar"],
        ["rt_w2p_fut_gc_pressure" | "rt_lib_actor_detach_nopar"],
        ["rt_w2p_fut_release_blk" | "rt_lib_actor_detach_nopar"],
        ["rt_w1s_fut_weak_unmap_tab" | "rt_lib_actor_detach_nopar"],
        ["rt_pool_exec_future" | "rt_lib_actor_detach_nopar"],
        ["rt_w1s_fut_weak_reg" | "rt_lib_actor_detach_nopar"]
    ].

%% Closed-world static-ELF aliases for minimal programs with no arenas, vectors, or file writes.
% local
xa_air_rt_cli_min_elf_alts() ->
    [
        ["rt_arena_unwind_to" | "rt_pal_futex_table_destroy"],
        ["rt_arena_unwind_to_depth" | "rt_pal_futex_table_destroy"],
        ["rt_w1s_sync_arenas" | "rt_pal_futex_table_destroy"],
        ["rt_w1s_arena_grow" | "rt_pal_futex_table_init"],
        ["rt_b_vec" | "rt_pal_futex_table_init"],
        ["rt_w1s_file_str_storage" | "rt_pal_futex_table_init"]
    ].

%% Closed-world static-ELF subtype and pool-kind aliases, each family bound to its own exclusive 3-6 B target.
% local
xa_air_rt_sub_elf_alts() ->
    [
        ["rt_b_f64_vec_set" | "rt_lib_free_perm_slabs"],
        ["rt_b_f64_vec_ref" | "rt_lib_free_perm_slabs"],
        ["rt_b_f64_vec_len" | "rt_lib_free_perm_slabs"],
        ["rt_b_f32_vec_set" | "rt_lib_release_msgs"],
        ["rt_b_f32_vec_ref" | "rt_lib_release_msgs"],
        ["rt_b_f32_vec_len" | "rt_lib_release_msgs"],
        ["rt_b_i64_vec_set" | "rt_lib_free_orphans_raw"],
        ["rt_b_i64_vec_ref" | "rt_lib_free_orphans_raw"],
        ["rt_b_i64_vec_len" | "rt_lib_free_orphans_raw"],
        ["rt_b_i32_vec_set" | "rt_lib_wake_actors"],
        ["rt_b_i32_vec_ref" | "rt_lib_wake_actors"],
        ["rt_b_i32_vec_len" | "rt_lib_wake_actors"],
        ["rt_b_u8_vec_set" | "rt_lib_evict_handshakes"],
        ["rt_b_u8_vec_ref" | "rt_lib_evict_handshakes"],
        ["rt_b_u8_vec_len" | "rt_lib_evict_handshakes"],
        ["rt_b_slice_ref" | "rt_lib_reap_all"],
        ["rt_b_slice_to_string" | "rt_lib_reap_all"],
        ["rt_b_slice_to_symbol" | "rt_lib_reap_all"],
        ["rt_w1d_raws_at" | "rt_lib_stop_pool"],
        ["rt_w1d_eq_cross_struct" | "rt_lib_stop_pool"],
        ["rt_b_pvec_get" | "rt_lib_thr_key_set"],
        ["rt_b_pvec_set" | "rt_lib_thr_key_set"],
        ["rt_b_pvec_len" | "rt_lib_thr_key_set"],
        ["rt_w1d_map_put_unchecked" | "rt_lib_thr_key_clear"],
        ["rt_w1d_hnode_eq" | "rt_lib_thr_key_clear"],
        ["rt_w1d_hash_hnode" | "rt_lib_thr_key_clear"],
        ["rt_w2p_pfold_chunk_entry" | "rt_lib_attach_tc"],
        ["rt_w2p_pmap_chunk_entry" | "rt_lib_thread_detach"]
    ].

%% Zero-stub standalone ELF aliases resolved directly to their alternative routine addresses on x86-64 (or via
%% branch stubs on AArch64) when parallelism, compile-daemon hooks, `apply`, sandbox paths, or unused subtypes are absent.
xa_air_rt_zero_stub_alts() ->
    xa_append_fast(
        [
            ["rt_sb_unlock_locks" | "rt_sb_unlock_locks_nopar"],
            ["rt_cli_run_comp_daemon" | "rt_cli_no_comp_daemon"],
            ["rt_apply_list" | "rt_apply_list_zero"],
            ["rt_apply_list" | "rt_apply_list_plain"],
            ["rt_fatal_str" | "rt_fatal_str_plain"],
            ["rt_intern_buf" | "rt_intern_t_only"],
            ["rt_w1s_gc_sweep_syms_2gen" | "rt_freeze_noop"],
            ["rt_freeze_const_globals" | "rt_freeze_soft_init"],
            ["rt_freeze_const_globals" | "rt_freeze_noop"],
            ["rt_print_profile" | "rt_print_profile_empty"],
            ["rt_cli_emit_result" | "rt_cli_emit_result_scalar"],
            ["rt_b_parse_lisp" | "rt_cli_parse_zero_args"],
            ["rt_b_parse_lisp" | "rt_cli_parse_zero_args_cstr"],
            ["rt_cli_args_list" | "rt_cli_noop_id"],
            ["rt_b_reverse" | "rt_cli_noop_id"],
            ["rt_w1s_str_from_cstr" | "rt_cli_noop_id"],
            ["rt_cli_run_repl" | "rt_err_arity"],
            ["rt_cli_file_arg" | "rt_err_arity"],
            ["rt_cli_aln_file_arg" | "rt_err_arity"],
            ["rt_cli_aln_manifest" | "rt_err_arity"],
            ["rt_cstr_to_num" | "rt_err_arity"],
            ["rt_b_string_to_number" | "rt_err_arity"],
            ["rt_b_cons" | "rt_err_arity"],
            ["rt_b_car" | "rt_err_arity"],
            ["rt_b_cdr" | "rt_err_arity"],
            ["rt_err_arity_clo" | "rt_err_arity"]
        ],
        xa_append_fast(
            xa_air_rt_nonjit_sb_alts(),
            xa_append_fast(
                xa_air_rt_no_flt_elf_alts(),
                xa_append_fast(
                    xa_air_rt_no_fut_elf_alts(),
                    xa_append_fast(xa_air_rt_sub_elf_alts(), xa_air_rt_cli_min_elf_alts())
                )
            )
        )
    ).

%% True when any runtime symbol reference can invoke variadic `apply` (`rt_b_apply` / `rt_apply_tp`).
xa_air_rt_refs_use_apply_p(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Nm = al_car(Refs),
            (is_list(Nm) andalso
                ((Nm =:= "rt_b_apply") orelse
                    (Nm =:= "rt_apply_tp") orelse
                    (Nm =:= "rt_clo_apply") orelse
                    (Nm =:= "rt_w1s_apply")))
        end) of
            true -> true;
            false -> xa_air_rt_refs_use_apply_p(al_cdr(Refs))
        end
    end.

%% True when substring `pat` occurs anywhere in string `s`.
% local
xa_air_rt_diet_has_sub_p(S, Pat) ->
    (string_find(S, Pat, 0) >= 0).

%% Accumulate lower 8 capability bits (flt, fut, f64v, f32v, i64v, i32v, u8v, slice) for symbol `nm`.
% local
xa_air_rt_diet_ref_bits_lo(Nm, Bits) ->
    B0 = case (al_truthy(xa_air_rt_diet_has_sub_p(Nm, "f64")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "f32")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "f16")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "ryu")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "parse_lisp")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "ffi_")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "json")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "raws")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "adc_")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "beam_")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "rng_")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "code_rows")) orelse
        (Nm =:= "rt_b_i64_vec_hash_sum") orelse
        (Nm =:= "rt_b_i64_vec_radix_part8")) of
        true -> (Bits bor 1);
        false -> Bits
    end,
    B1 = case (al_truthy(string_eq_at(Nm, 0, "rt_b_future")) orelse
        al_truthy(string_eq_at(Nm, 0, "rt_b_force")) orelse
        al_truthy(string_eq_at(Nm, 0, "rt_clo_future")) orelse
        al_truthy(string_eq_at(Nm, 0, "rt_clo_force")) orelse
        (Nm =:= "rt_acr_future") orelse
        (Nm =:= "rt_acr_force") orelse
        (Nm =:= "rt_pool_exec_future")) of
        true -> (B0 bor 2);
        false -> B0
    end,
    B2 = case (al_truthy(xa_air_rt_diet_has_sub_p(Nm, "f64_vec")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "f64v")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "adc_")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "beam_")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "code_rows")) orelse
        (Nm =:= "rt_b_i64_vec_hash_sum") orelse
        (Nm =:= "rt_b_i64_vec_radix_part8")) of
        true -> (B1 bor 4);
        false -> B1
    end,
    B3 = case (al_truthy(xa_air_rt_diet_has_sub_p(Nm, "f32_vec")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "f32v")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "beam_")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "rng_"))) of
        true -> (B2 bor 8);
        false -> B2
    end,
    B4 = case (al_truthy(xa_air_rt_diet_has_sub_p(Nm, "i64_vec")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "i64v")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "ecc_")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "pq_")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "pqmul")) orelse
        (Nm =:= "rt_b_i32_vec_hist")) of
        true -> (B3 bor 16);
        false -> B3
    end,
    B5 = case (al_truthy(xa_air_rt_diet_has_sub_p(Nm, "i32_vec")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "i32v")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "beam_")) orelse
        (Nm =:= "rt_b_f64_vec_filter_sel")) of
        true -> (B4 bor 32);
        false -> B4
    end,
    B6 = case (al_truthy(xa_air_rt_diet_has_sub_p(Nm, "u8_vec")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "u8v")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "u8_copy")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "u8_fill")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "u8_set")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "beam_")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "code_rows")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "pread_u8")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "mmap_read_u8")) orelse
        (Nm =:= "rt_b_f64_vec_mask_filter") orelse
        (Nm =:= "rt_b_i32_vec_mask_range") orelse
        (Nm =:= "rt_b_i64_vec_count_distinct_sel") orelse
        (Nm =:= "rt_b_i64_vec_hash_sum") orelse
        (Nm =:= "rt_b_sys_fd_read_bytes") orelse
        (Nm =:= "rt_ffi_read_bytes")) of
        true -> (B5 bor 64);
        false -> B5
    end,
    case al_truthy(xa_air_rt_diet_has_sub_p(Nm, "slice")) of
        true -> (B6 bor 128);
        false -> B6
    end.

%% Accumulate upper capability bits (raws, pvec, map, pfold, pmapv, pmap, jit-sb, cli-gen) for symbol `nm`.
% local
xa_air_rt_diet_ref_bits_hi(Nm, Bits) ->
    B8 = case (al_truthy(xa_air_rt_diet_has_sub_p(Nm, "raws")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "f64_struct")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "i64_struct"))) of
        true -> (Bits bor 256);
        false -> Bits
    end,
    B9 = case al_truthy(xa_air_rt_diet_has_sub_p(Nm, "pvec")) of
        true -> (B8 bor 512);
        false -> B8
    end,
    B10 = case (al_truthy(xa_air_rt_diet_has_sub_p(Nm, "map")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "hnode")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "parse_lisp")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "json"))) of
        true -> (B9 bor 1024);
        false -> B9
    end,
    B11 = case (al_truthy(string_eq_at(Nm, 0, "rt_b_pfold")) orelse
        al_truthy(string_eq_at(Nm, 0, "rt_clo_pfold")) orelse
        (Nm =:= "rt_acr_pfold")) of
        true -> (B10 bor 2048);
        false -> B10
    end,
    B12 = case (al_truthy(string_eq_at(Nm, 0, "rt_b_pmap_vec")) orelse
        al_truthy(string_eq_at(Nm, 0, "rt_clo_pmap_vec")) orelse
        (Nm =:= "rt_acr_pmap_vec")) of
        true -> (B11 bor 4096);
        false -> B11
    end,
    B14 = case (al_truthy(xa_air_rt_diet_has_sub_p(Nm, "xa_jit_sandbox")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "xa_jit_compile")) orelse
        al_truthy(xa_air_rt_diet_has_sub_p(Nm, "w2s_sb_common")) orelse
        (Nm =:= "rt_sandbox_worker_main") orelse
        al_truthy(string_eq_at(Nm, 0, "rt_b_node_")) orelse
        al_truthy(string_eq_at(Nm, 0, "rt_clo_node_")) orelse
        al_truthy(string_eq_at(Nm, 0, "rt_acr_node_")) orelse
        al_truthy(string_eq_at(Nm, 0, "rt_b_recv")) orelse
        al_truthy(string_eq_at(Nm, 0, "rt_clo_recv")) orelse
        al_truthy(string_eq_at(Nm, 0, "rt_acr_recv")) orelse
        (Nm =:= "rt_w2p_dec_val") orelse
        (Nm =:= "rt_wire_decode")) of
        true -> (B12 bor 16384);
        false -> B12
    end,
    case (Nm =:= "rt_cli_validate_flags") of
        true -> (B14 bor 32768);
        false -> B14
    end.

%% Scan runtime symbol list `refs` into the closed-world diet capability bitmask `bits`.
% local
xa_air_rt_diet_scan_bits(Refs, Bits) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Bits;
        false ->
            Nm = al_car(Refs),
            xa_air_rt_diet_scan_bits(
                al_cdr(Refs),
                case is_list(Nm) of
                    true -> xa_air_rt_diet_ref_bits_hi(Nm, xa_air_rt_diet_ref_bits_lo(Nm, Bits));
                    false -> Bits
                end
            )
    end.

%% Allowlist of user runtime calls proven not to allocate compound values or need generic formatting/symbol interning.
% local
xa_air_rt_cli_min_u_ref_ok_p(Nm) ->
    ((not is_list(Nm)) orelse
        (Nm =:= "rt_b_print_str") orelse
        (Nm =:= "rt_b_print_err_str") orelse
        (Nm =:= "rt_b_write_stdout") orelse
        (Nm =:= "rt_b_null") orelse
        (Nm =:= "rt_b_not") orelse
        (Nm =:= "rt_b_eq") orelse
        (Nm =:= "rt_div_zero") orelse
        (Nm =:= "rt_prim_oob") orelse
        (Nm =:= "rt_sb_stack_err") orelse
        (Nm =:= "rt_err_type") orelse
        (Nm =:= "rt_err_i64_val") orelse
        (Nm =:= "rt_err_not_num") orelse
        (Nm =:= "rt_err_pair") orelse
        (Nm =:= "rt_err_arity") orelse
        (Nm =:= "rt_err_notfn") orelse
        (Nm =:= "rt_b_fx_add") orelse
        (Nm =:= "rt_b_fx_sub") orelse
        (Nm =:= "rt_b_fx_mul") orelse
        (Nm =:= "rt_b_fx_div") orelse
        (Nm =:= "rt_b_fx_mod") orelse
        (Nm =:= "rt_b_fx_lt") orelse
        (Nm =:= "rt_b_fx_gt") orelse
        (Nm =:= "rt_b_fx_le") orelse
        (Nm =:= "rt_b_fx_ge") orelse
        (Nm =:= "rt_b_fx_eq") orelse
        (Nm =:= "rt_b_fxand") orelse
        (Nm =:= "rt_b_fxor") orelse
        (Nm =:= "rt_b_fxxor") orelse
        (Nm =:= "rt_b_fxshl") orelse
        (Nm =:= "rt_b_fxshr") orelse
        (Nm =:= "rt_b_string_length") orelse
        (Nm =:= "rt_b_char_code_at") orelse
        (Nm =:= "rt_b_string_eq_at") orelse
        (Nm =:= "rt_b_string_find") orelse
        (Nm =:= "rt_write_all") orelse
        (Nm =:= "rt_write_cstr")).

%% True when every symbol in `u-refs` belongs to the minimal custom-CLI allowlist.
% local
xa_air_rt_cli_min_u_refs_ok_p(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_rt_cli_min_u_ref_ok_p(al_car(Refs))) of
            true -> xa_air_rt_cli_min_u_refs_ok_p(al_cdr(Refs));
            false -> nil
        end
    end.

%% Append closed-world subtype and pool-kind aliases whose capability bit is clear in `bits` onto `acc`.
% local
xa_air_rt_append_sub_elf_alts(Bits, Acc) ->
    A0 = case ((Bits band 4) =:= 0) of
        true -> [["rt_b_f64_vec_set" | "rt_lib_free_perm_slabs"] | [["rt_b_f64_vec_ref" | "rt_lib_free_perm_slabs"] | al_cons(["rt_b_f64_vec_len" | "rt_lib_free_perm_slabs"], Acc)]];
        false -> Acc
    end,
    A1 = case ((Bits band 8) =:= 0) of
        true -> [["rt_b_f32_vec_set" | "rt_lib_release_msgs"] | [["rt_b_f32_vec_ref" | "rt_lib_release_msgs"] | al_cons(["rt_b_f32_vec_len" | "rt_lib_release_msgs"], A0)]];
        false -> A0
    end,
    A2 = case ((Bits band 16) =:= 0) of
        true -> [["rt_b_i64_vec_set" | "rt_lib_free_orphans_raw"] | [["rt_b_i64_vec_ref" | "rt_lib_free_orphans_raw"] | al_cons(["rt_b_i64_vec_len" | "rt_lib_free_orphans_raw"], A1)]];
        false -> A1
    end,
    A3 = case ((Bits band 32) =:= 0) of
        true -> [["rt_b_i32_vec_set" | "rt_lib_wake_actors"] | [["rt_b_i32_vec_ref" | "rt_lib_wake_actors"] | al_cons(["rt_b_i32_vec_len" | "rt_lib_wake_actors"], A2)]];
        false -> A2
    end,
    A4 = case ((Bits band 64) =:= 0) of
        true -> [["rt_b_u8_vec_set" | "rt_lib_evict_handshakes"] | [["rt_b_u8_vec_ref" | "rt_lib_evict_handshakes"] | al_cons(["rt_b_u8_vec_len" | "rt_lib_evict_handshakes"], A3)]];
        false -> A3
    end,
    A5 = case ((Bits band 128) =:= 0) of
        true -> [["rt_b_slice_ref" | "rt_lib_reap_all"] | [["rt_b_slice_to_string" | "rt_lib_reap_all"] | al_cons(["rt_b_slice_to_symbol" | "rt_lib_reap_all"], A4)]];
        false -> A4
    end,
    A6 = case ((Bits band 256) =:= 0) of
        true -> [["rt_w1d_raws_at" | "rt_lib_stop_pool"] | al_cons(["rt_w1d_eq_cross_struct" | "rt_lib_stop_pool"], A5)];
        false -> A5
    end,
    A7 = case ((Bits band 512) =:= 0) of
        true -> [["rt_b_pvec_get" | "rt_lib_thr_key_set"] | [["rt_b_pvec_set" | "rt_lib_thr_key_set"] | al_cons(["rt_b_pvec_len" | "rt_lib_thr_key_set"], A6)]];
        false -> A6
    end,
    A8 = case ((Bits band 1024) =:= 0) of
        true -> [["rt_w1d_map_put_unchecked" | "rt_lib_thr_key_clear"] | [["rt_w1d_hnode_eq" | "rt_lib_thr_key_clear"] | al_cons(["rt_w1d_hash_hnode" | "rt_lib_thr_key_clear"], A7)]];
        false -> A7
    end,
    A9 = case ((Bits band 2048) =:= 0) of
        true -> al_cons(["rt_w2p_pfold_chunk_entry" | "rt_lib_attach_tc"], A8);
        false -> A8
    end,
    case ((Bits band 4096) =:= 0) of
        true -> al_cons(["rt_w2p_pmap_chunk_entry" | "rt_lib_thread_detach"], A9);
        false -> A9
    end.

%% True when any symbol in `refs` invokes `xa-try` (`rt_b_xa_try` / `rt_clo_xa_try`).
xa_air_rt_refs_use_try_p(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Nm = al_car(Refs),
            (is_list(Nm) andalso ((Nm =:= "rt_b_xa_try") orelse (Nm =:= "rt_clo_xa_try")))
        end) of
            true -> true;
            false -> xa_air_rt_refs_use_try_p(al_cdr(Refs))
        end
    end.

%% True when any symbol in `refs` interns or decodes symbols beyond static `t`.
xa_air_rt_refs_use_sym_p(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Nm = al_car(Refs),
            (is_list(Nm) andalso
                ((Nm =:= "rt_intern_buf") orelse
                    (Nm =:= "rt_intern_buf_ptr") orelse
                    (Nm =:= "rt_b_string_to_symbol") orelse
                    (Nm =:= "rt_clo_string_to_symbol") orelse
                    (Nm =:= "rt_b_sym") orelse
                    (Nm =:= "rt_clo_sym") orelse
                    (Nm =:= "rt_b_slice_to_symbol") orelse
                    (Nm =:= "rt_clo_slice_to_symbol") orelse
                    (Nm =:= "rt_str_range_to_sym") orelse
                    (Nm =:= "rt_b_parse_lisp") orelse
                    (Nm =:= "rt_clo_parse_lisp") orelse
                    (Nm =:= "rt_cli_aln_file_arg") orelse
                    (Nm =:= "rt_cli_aln_manifest")))
        end) of
            true -> true;
            false -> xa_air_rt_refs_use_sym_p(al_cdr(Refs))
        end
    end.

%% Append closed-world generic-CLI zero-arity and scalar-result aliases onto `acc`.
% local
xa_air_rt_append_cli_zero_alts(UAll, Cmod, CliMainP, AllZeroP, HasReplP, ScalarP, CliArgsP, Ubits, Acc) ->
    A0 = case (al_truthy(CliMainP) orelse al_truthy(HasReplP)) of
        true -> Acc;
        false -> al_cons(["rt_cli_run_repl" | "rt_err_arity"], Acc)
    end,
    A1 = case (al_truthy(CliMainP) orelse (not al_truthy(AllZeroP))) of
        true -> A0;
        false ->
            B0 = [["rt_cli_file_arg" | "rt_err_arity"] | [["rt_cli_aln_file_arg" | "rt_err_arity"] | al_cons(["rt_cli_aln_manifest" | "rt_err_arity"], A0)]],
            ParseOff = (not al_truthy(xa_air_rt_in_list_p("rt_b_parse_lisp", UAll))),
            ConsOff = case al_truthy(ScalarP) of
                true ->
                    ((not al_truthy(CliArgsP)) andalso (not al_truthy(xa_air_rt_in_list_p("rt_b_cons", UAll))));
                false -> nil
            end,
            CstrNoop = case al_truthy(ConsOff) of
                true ->
                    ((not al_truthy(xa_air_rt_in_list_p("rt_b_sys_argv", UAll))) andalso
                        (not al_truthy(xa_air_rt_in_list_p("rt_w1s_str_from_cstr", UAll))));
                false -> nil
            end,
            B1 = case al_truthy(ParseOff) of
                true ->
                    [al_cons("rt_b_parse_lisp", case al_truthy(CstrNoop) of
    true -> "rt_cli_parse_zero_args_cstr";
    false -> "rt_cli_parse_zero_args"
end) | al_cons(["rt_cli_args_list" | "rt_cli_noop_id"], B0)];
                false -> B0
            end,
            CstrOff = ((not al_truthy(xa_air_rt_in_list_p("rt_cstr_to_num", UAll))) andalso
                ((Cmod =:= nil orelse Cmod =:= []) orelse al_null(xa_cmod_xcmbigord(Cmod)))),
            B2 = case al_truthy(CstrOff) of
                true -> al_cons(["rt_cstr_to_num" | "rt_err_arity"], B1);
                false -> B1
            end,
            S2nOff = case al_truthy(CstrOff) of
                true ->
                    case al_truthy(ParseOff) of
                        true ->
                            (((Ubits band 1) =:= 0) andalso
                                (not al_truthy(xa_air_rt_in_list_p("rt_b_string_to_number", UAll))) andalso
                                (not al_truthy(xa_air_rt_in_list_p("rt_b_int", UAll))));
                        false -> nil
                    end;
                false -> nil
            end,
            B2b = case al_truthy(S2nOff) of
                true -> al_cons(["rt_b_string_to_number" | "rt_err_arity"], B2);
                false -> B2
            end,
            B3 = case al_truthy(ConsOff) of
                true -> al_cons(["rt_b_cons" | "rt_err_arity"], B2b);
                false -> B2b
            end,
            B4 = case al_truthy(CstrNoop) of
                true -> al_cons(["rt_w1s_str_from_cstr" | "rt_cli_noop_id"], B3);
                false -> B3
            end,
            B5 = case (al_truthy(ScalarP) andalso (not al_truthy(xa_air_rt_in_list_p("rt_b_reverse", UAll)))) of
                true -> al_cons(["rt_b_reverse" | "rt_cli_noop_id"], B4);
                false -> B4
            end,
            B6 = case (al_truthy(ScalarP) andalso (not al_truthy(xa_air_rt_in_list_p("rt_b_car", UAll)))) of
                true -> al_cons(["rt_b_car" | "rt_err_arity"], B5);
                false -> B5
            end,
            case (al_truthy(ScalarP) andalso (not al_truthy(xa_air_rt_in_list_p("rt_b_cdr", UAll)))) of
                true -> al_cons(["rt_b_cdr" | "rt_err_arity"], B6);
                false -> B6
            end
    end,
    case ((not al_truthy(CliMainP)) andalso al_truthy(AllZeroP) andalso al_truthy(ScalarP)) of
        true -> al_cons(["rt_cli_emit_result" | "rt_cli_emit_result_scalar"], A1);
        false -> A1
    end.

%% Build the compact standalone ELF alias list with full module/export/profile context (`u-all` = user+bclo+init refs).
xa_air_rt_compact_elf_alts_ext(URefs, UAll, ExtraRoots, DaemonP, Cmod, CliMainP, AllZeroP, HasReplP) ->
    UBoth = xa_append_fast(URefs, UAll),
    ParP = case xa_air_rt_refs_use_par_p(UBoth) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_rt_refs_use_par_p(ExtraRoots)
    end,
    TryP = case ParP of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            xa_air_rt_refs_use_try_p(UBoth)
    end,
    CloP = case ParP of
        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
        _ ->
            case TryP of
                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                _ ->
                    xa_air_rt_refs_use_clo_p(UBoth)
            end
    end,
    ArenaP = case ParP of
        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
        _ ->
            xa_air_rt_refs_use_arena_p(UBoth)
    end,
    CliArgsP = case xa_air_rt_in_list_p("rt_b_cli_args", UBoth) of
        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
        _ ->
            xa_air_rt_in_list_p("rt_clo_cli_args", UBoth)
    end,
    AllZeroEff = case al_truthy(AllZeroP) of
        true ->
            (not al_truthy(xa_air_rt_in_list_p("rt_w2s_jit_cli_exec", ExtraRoots)));
        false -> nil
    end,
    A0 = xa_air_rt_standalone_jit_alts(),
    A1 = case al_truthy(ParP) of
        true -> A0;
        false -> al_cons(["rt_sb_unlock_locks" | "rt_sb_unlock_locks_nopar"], A0)
    end,
    A2 = case (al_truthy(ParP) orelse
        al_truthy(xa_air_rt_refs_use_apply_p(UBoth)) orelse
        al_truthy(xa_air_rt_refs_use_apply_p(ExtraRoots))) of
        true -> A1;
        false -> case ((not al_truthy(CliMainP)) andalso al_truthy(AllZeroP)) of
            true -> al_cons(["rt_apply_list" | "rt_apply_list_zero"], A1);
            false -> al_cons(["rt_apply_list" | "rt_apply_list_plain"], A1)
        end
    end,
    A3 = case al_truthy(DaemonP) of
        true -> A2;
        false -> al_cons(["rt_cli_run_comp_daemon" | "rt_cli_no_comp_daemon"], A2)
    end,
    A3b = case ((not (Cmod =:= nil orelse Cmod =:= [])) andalso al_null(xa_cmod_xcmprof(Cmod))) of
        true -> al_cons(["rt_print_profile" | "rt_print_profile_empty"], A3);
        false -> A3
    end,
    A3c = case al_truthy(CloP) of
        true -> A3b;
        false -> al_cons(["rt_err_arity_clo" | "rt_err_arity"], A3b)
    end,
    A3d = case al_truthy(TryP) of
        true -> A3c;
        false -> al_cons(["rt_fatal_str" | "rt_fatal_str_plain"], A3c)
    end,
    Ubits = xa_air_rt_diet_scan_bits(UBoth, 0),
    NoConsts = ((not (Cmod =:= nil orelse Cmod =:= [])) andalso
        al_null(xa_cmod_xcmsymord(Cmod)) andalso
        al_null(xa_cmod_xcmbigord(Cmod)) andalso
        al_null(xa_cmod_xcmquos(Cmod))),
    ScalarP = case (not al_truthy(ParP)) of
        true ->
            case (not al_truthy(TryP)) of
                true ->
                    case (not al_truthy(CloP)) of
                        true ->
                            case (not al_truthy(ArenaP)) of
                                true ->
                                    case al_truthy(NoConsts) of
                                        true ->
                                            case ((Ubits band 16383) =:= 0) of
                                                true ->
                                                    case ((Ubits band 16384) =:= 0) of
                                                        true ->
                                                            xa_air_rt_cli_min_u_refs_ok_p(UBoth);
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
    end,
    A3e = xa_air_rt_append_cli_zero_alts(
        UBoth,
        Cmod,
        CliMainP,
        AllZeroEff,
        HasReplP,
        ScalarP,
        CliArgsP,
        Ubits,
        A3d
    ),
    NoSymP = case (not al_truthy(ParP)) of
        true ->
            case (not al_truthy(TryP)) of
                true ->
                    case (al_truthy(CliMainP) orelse al_truthy(AllZeroEff)) of
                        true ->
                            ((not (Cmod =:= nil orelse Cmod =:= [])) andalso
                                al_null(xa_cmod_xcmsymord(Cmod)) andalso
                                (not al_truthy(xa_air_rt_refs_use_sym_p(UBoth))));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    A3f = case al_truthy(NoSymP) of
        true -> [["rt_intern_buf" | "rt_intern_t_only"] | al_cons(["rt_w1s_gc_sweep_syms_2gen" | "rt_freeze_noop"], A3e)];
        false -> A3e
    end,
    A3g = case (al_truthy(ParP) orelse (not al_truthy(NoConsts))) of
        true -> A3f;
        false -> case al_truthy(ScalarP) of
            true -> al_cons(["rt_freeze_const_globals" | "rt_freeze_noop"], A3f);
            false -> al_cons(["rt_freeze_const_globals" | "rt_freeze_soft_init"], A3f)
        end
    end,
    Bits = case ((not al_truthy(CliMainP)) andalso (not al_truthy(AllZeroP))) of
        true -> xa_air_rt_diet_scan_bits(ExtraRoots, Ubits);
        false -> Ubits
    end,
    case (not ((Bits band 16384) =:= 0)) of
        true -> A3g;
        false ->
            A4 = case ((Bits band 1) =:= 0) of
                true -> xa_append_fast(xa_air_rt_no_flt_elf_alts(), A3g);
                false -> A3g
            end,
            A5 = case ((Bits band 2) =:= 0) of
                true -> xa_append_fast(xa_air_rt_no_fut_elf_alts(), A4);
                false -> A4
            end,
            A6 = xa_air_rt_append_sub_elf_alts(Bits, A5),
            case ((not al_truthy(ArenaP)) andalso
                (not al_truthy(ParP)) andalso
                (not al_truthy(TryP)) andalso
                al_truthy(ScalarP) andalso
                (al_truthy(CliMainP) orelse al_truthy(AllZeroEff))) of
                true -> xa_append_fast(xa_air_rt_cli_min_elf_alts(), A6);
                false -> A6
            end
    end.

%% Build the compact standalone ELF alias list (legacy 3-arg wrapper).
xa_air_rt_compact_elf_alts(URefs, ExtraRoots, DaemonP) ->
    xa_air_rt_compact_elf_alts_ext(URefs, nil, ExtraRoots, DaemonP, nil, nil, nil, true).

%% Append closed-world subtype and pool-kind aliases onto `acc` for relocatable `.o`/`.obj` builds (routes dead
%% branches directly to `rt_err_type` rather than static-only `rt_lib_*` stubs).
% local
xa_air_rt_append_sub_obj_alts(Bits, Acc) ->
    A0 = case ((Bits band 4) =:= 0) of
        true -> [["rt_b_f64_vec_set" | "rt_err_type"] | [["rt_b_f64_vec_ref" | "rt_err_type"] | al_cons(["rt_b_f64_vec_len" | "rt_err_type"], Acc)]];
        false -> Acc
    end,
    A1 = case ((Bits band 8) =:= 0) of
        true -> [["rt_b_f32_vec_set" | "rt_err_type"] | [["rt_b_f32_vec_ref" | "rt_err_type"] | al_cons(["rt_b_f32_vec_len" | "rt_err_type"], A0)]];
        false -> A0
    end,
    A2 = case ((Bits band 16) =:= 0) of
        true -> [["rt_b_i64_vec_set" | "rt_err_type"] | [["rt_b_i64_vec_ref" | "rt_err_type"] | al_cons(["rt_b_i64_vec_len" | "rt_err_type"], A1)]];
        false -> A1
    end,
    A3 = case ((Bits band 32) =:= 0) of
        true -> [["rt_b_i32_vec_set" | "rt_err_type"] | [["rt_b_i32_vec_ref" | "rt_err_type"] | al_cons(["rt_b_i32_vec_len" | "rt_err_type"], A2)]];
        false -> A2
    end,
    A4 = case ((Bits band 64) =:= 0) of
        true -> [["rt_b_u8_vec_set" | "rt_err_type"] | [["rt_b_u8_vec_ref" | "rt_err_type"] | al_cons(["rt_b_u8_vec_len" | "rt_err_type"], A3)]];
        false -> A3
    end,
    A5 = case ((Bits band 128) =:= 0) of
        true -> [["rt_b_slice_ref" | "rt_err_type"] | [["rt_b_slice_to_string" | "rt_err_type"] | al_cons(["rt_b_slice_to_symbol" | "rt_err_type"], A4)]];
        false -> A4
    end,
    A6 = case ((Bits band 256) =:= 0) of
        true -> [["rt_w1d_raws_at" | "rt_err_type"] | al_cons(["rt_w1d_eq_cross_struct" | "rt_err_type"], A5)];
        false -> A5
    end,
    A7 = case ((Bits band 512) =:= 0) of
        true -> [["rt_b_pvec_get" | "rt_err_type"] | [["rt_b_pvec_set" | "rt_err_type"] | al_cons(["rt_b_pvec_len" | "rt_err_type"], A6)]];
        false -> A6
    end,
    A8 = case ((Bits band 1024) =:= 0) of
        true -> [["rt_w1d_map_put_unchecked" | "rt_err_type"] | [["rt_w1d_hnode_eq" | "rt_err_type"] | al_cons(["rt_w1d_hash_hnode" | "rt_err_type"], A7)]];
        false -> A7
    end,
    A9 = case ((Bits band 2048) =:= 0) of
        true -> al_cons(["rt_w2p_pfold_chunk_entry" | "rt_err_type"], A8);
        false -> A8
    end,
    case ((Bits band 4096) =:= 0) of
        true -> al_cons(["rt_w2p_pmap_chunk_entry" | "rt_err_type"], A9);
        false -> A9
    end.

%% True when any symbol in `refs` enters an arena (`rt_arena_enter`).
% local
xa_air_rt_refs_use_arena_p(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case (al_car(Refs) =:= "rt_arena_enter") of
            true -> true;
            false -> xa_air_rt_refs_use_arena_p(al_cdr(Refs))
        end
    end.

%% Build closed-world compact aliases for relocatable `.o`/Mach-O/Win64 `.obj` objects with module context.
xa_air_rt_compact_obj_alts_ext(URefs, ExtraRoots, LibP, HasFfi, AllValP, FfiFltP, Cmod) ->
    ParP = case xa_air_rt_refs_use_par_p(URefs) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_rt_refs_use_par_p(ExtraRoots)
    end,
    TryP = case ParP of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            case xa_air_rt_refs_use_try_p(URefs) of
                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                _ ->
                    xa_air_rt_refs_use_try_p(ExtraRoots)
            end
    end,
    CloP = case ParP of
        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
        _ ->
            case TryP of
                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                _ ->
                    case xa_air_rt_refs_use_clo_p(URefs) of
                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                        _ ->
                            xa_air_rt_refs_use_clo_p(ExtraRoots)
                    end
            end
    end,
    ArenaP = case ParP of
        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
        _ ->
            case xa_air_rt_refs_use_arena_p(URefs) of
                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                _ ->
                    xa_air_rt_refs_use_arena_p(ExtraRoots)
            end
    end,
    A0 = xa_append_fast(
        xa_air_rt_standalone_jit_alts(),
        xa_append_fast(
            xa_air_rt_nonjit_sb_alts(),
            [["rt_ffi_sb_cap_val" | "rt_err_type"], ["rt_ffi_sb_cap_i64" | "rt_err_type"]]
        )
    ),
    A1 = case al_truthy(ParP) of
        true -> A0;
        false -> xa_append_fast(xa_air_rt_compact_nopar_alts(), A0)
    end,
    I64ErrP = case xa_air_rt_in_list_p("rt_err_i64_val", URefs) of
        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
        _ ->
            xa_air_rt_in_list_p("rt_err_i64_val", ExtraRoots)
    end,
    A2 = case al_truthy(CloP) of
        true -> A1;
        false -> al_cons(["rt_err_arity_clo" | "rt_err_arity"], A1)
    end,
    A2a = case al_truthy(I64ErrP) of
        true -> A2;
        false -> al_cons(["rt_err_i64_msg" | "rt_err_type"], A2)
    end,
    A2b = case al_truthy(ArenaP) of
        true -> A2a;
        false ->
            xa_append_fast(
                [
                    ["rt_arena_unwind_to" | "rt_aot_jit_unwind"],
                    ["rt_arena_unwind_to_depth" | "rt_aot_jit_unwind"],
                    ["rt_w1s_sync_arenas" | "rt_aot_jit_unwind"],
                    ["rt_w1s_arena_grow" | "rt_lib_stop_threads_nopar"]
                ],
                A2a
            )
    end,
    A2c = case (al_truthy(LibP) orelse al_truthy(HasFfi) orelse al_truthy(ParP) orelse al_truthy(TryP)) of
        true -> A2b;
        false -> al_cons(["rt_fatal_str" | "rt_fatal_str_plain"], A2b)
    end,
    NoConsts = ((not (Cmod =:= nil orelse Cmod =:= [])) andalso
        al_null(xa_cmod_xcmsymord(Cmod)) andalso
        al_null(xa_cmod_xcmbigord(Cmod)) andalso
        al_null(xa_cmod_xcmquos(Cmod))),
    NoSymP = ((not al_truthy(ParP)) andalso
        (not al_truthy(TryP)) andalso
        (not al_truthy(AllValP)) andalso
        (not (Cmod =:= nil orelse Cmod =:= [])) andalso
        al_null(xa_cmod_xcmsymord(Cmod)) andalso
        (not al_truthy(xa_air_rt_refs_use_sym_p(URefs))) andalso
        (not al_truthy(xa_air_rt_refs_use_sym_p(ExtraRoots)))),
    A2d = case al_truthy(NoSymP) of
        true -> [["rt_intern_buf" | "rt_intern_t_only"] | al_cons(["rt_w1s_gc_sweep_syms_2gen" | "rt_freeze_noop"], A2c)];
        false -> A2c
    end,
    Bits0 = xa_air_rt_diet_scan_bits(ExtraRoots, xa_air_rt_diet_scan_bits(URefs, 0)),
    Bits = case al_truthy(FfiFltP) of
        true -> (Bits0 bor 1);
        false -> Bits0
    end,
    NoAllocP = case al_truthy(NoConsts) of
        true ->
            case (not al_truthy(ParP)) of
                true ->
                    case (not al_truthy(TryP)) of
                        true ->
                            case (not al_truthy(CloP)) of
                                true ->
                                    case (not al_truthy(ArenaP)) of
                                        true ->
                                            case (not al_truthy(AllValP)) of
                                                true ->
                                                    case (not al_truthy(FfiFltP)) of
                                                        true ->
                                                            case ((Bits0 band 16383) =:= 0) of
                                                                true ->
                                                                    xa_air_rt_cli_min_u_refs_ok_p(URefs);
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
    end,
    NoFrzP = case (not al_truthy(ParP)) of
        true ->
            case al_truthy(NoConsts) of
                true ->
                    case (not al_truthy(LibP)) of
                        AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                        _ ->
                            case al_truthy(NoSymP) of true -> al_null(xa_cmod_xcmtops(Cmod)); false -> nil end
                    end;
                false -> nil
            end;
        false -> nil
    end,
    A2e = case (not al_truthy(NoFrzP)) of
        true -> A2d;
        false -> case al_truthy(NoAllocP) of
            true -> al_cons(["rt_freeze_const_globals" | "rt_freeze_noop"], A2d);
            false -> al_cons(["rt_freeze_const_globals" | "rt_freeze_soft_init"], A2d)
        end
    end,
    case (not ((Bits band 16384) =:= 0)) of
        true -> A2e;
        false ->
            A3 = case ((Bits band 2) =:= 0) of
                true -> xa_append_fast(xa_air_rt_no_fut_elf_alts(), A2e);
                false -> A2e
            end,
            case al_truthy(AllValP) of
                true -> A3;
                false ->
                    A4 = case ((Bits band 1) =:= 0) of
                        true -> xa_append_fast(xa_air_rt_no_flt_elf_alts(), A3);
                        false -> A3
                    end,
                    xa_air_rt_append_sub_obj_alts(Bits, A4)
            end
    end.

%% Build closed-world compact aliases for relocatable `.o`/Mach-O/Win64 `.obj` objects (legacy 5-arg wrapper).
xa_air_rt_compact_obj_alts(URefs, ExtraRoots, LibP, AllValP, FfiFltP) ->
    xa_air_rt_compact_obj_alts_ext(URefs, ExtraRoots, LibP, LibP, AllValP, FfiFltP, nil).

%% Combined compact alternative list (JIT + no-par + non-JIT sandbox + no-closure-call arity stub) for object backends.
xa_air_rt_compact_all_alts() ->
    al_cons(al_cons("rt_err_arity_clo", "rt_err_arity"), xa_append_fast(
    xa_air_rt_standalone_jit_alts(),
    xa_append_fast(
        xa_air_rt_compact_nopar_alts(),
        xa_append_fast(xa_air_rt_nonjit_sb_alts(), xa_air_rt_no_fut_elf_alts())
    )
)).

%% True when a runtime symbol name can invoke a closure indirectly through `rt_call_clo` / `rt_call_clo_vec`.
% local
xa_air_rt_ref_uses_clo_p(Nm) ->
    case is_list(Nm) of
        true ->
            case (Nm =:= "rt_call_clo") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (Nm =:= "rt_call_clo_vec") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (Nm =:= "rt_b_apply") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (Nm =:= "rt_b_funcall") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case (Nm =:= "rt_b_xa_try") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case (Nm =:= "rt_b_map_fold") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case (Nm =:= "rt_b_pvec_fold") of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    xa_air_rt_ref_uses_par_p(Nm)
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end;
        false -> nil
    end.

%% True when any symbol in `refs` can invoke a closure indirectly.
% local
xa_air_rt_refs_use_clo_p(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_rt_ref_uses_clo_p(al_car(Refs))) of
            true -> true;
            false -> xa_air_rt_refs_use_clo_p(al_cdr(Refs))
        end
    end.

%% True when a runtime symbol name can initialize or spawn actors, nodes, futures, work-steal pool workers, or ACR threads.
% local
xa_air_rt_ref_uses_par_p(Nm) ->
    case is_list(Nm) of
        true ->
            case string_eq_at(Nm, 0, "rt_b_spawn") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case string_eq_at(Nm, 0, "rt_b_send") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case string_eq_at(Nm, 0, "rt_b_recv") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case string_eq_at(Nm, 0, "rt_b_self") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case string_eq_at(Nm, 0, "rt_b_monitor") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case string_eq_at(Nm, 0, "rt_b_node_") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case string_eq_at(Nm, 0, "rt_b_par_") of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    case string_eq_at(Nm, 0, "rt_b_pmap") of
                                                                        AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                        _ ->
                                                                            case string_eq_at(Nm, 0, "rt_b_pfold") of
                                                                                AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                                _ ->
                                                                                    case string_eq_at(Nm, 0, "rt_b_future") of
                                                                                        AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                        _ ->
                                                                                            case string_eq_at(Nm, 0, "rt_b_force") of
                                                                                                AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                                _ ->
                                                                                                    case string_eq_at(Nm, 0, "rt_b_make_pid") of
                                                                                                        AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                        _ ->
                                                                                                            case string_eq_at(Nm, 0, "rt_acr_") of
                                                                                                                AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                                _ ->
                                                                                                                    case string_eq_at(Nm, 0, "rt_pal_thread_") of
                                                                                                                        AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                        _ ->
                                                                                                                            ((Nm =:= "rt_w2p_enter_multicore") orelse (Nm =:= "rt_w2p_pool_init"))
                                                                                                                    end
                                                                                                            end
                                                                                                    end
                                                                                            end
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
        false -> nil
    end.

%% True when any symbol in `refs` can spawn runtime concurrency threads (actors, nodes, futures, or pool).
xa_air_rt_refs_use_par_p(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_rt_ref_uses_par_p(al_car(Refs))) of
            true -> true;
            false -> xa_air_rt_refs_use_par_p(al_cdr(Refs))
        end
    end.

%% True when any `(orig . alt)` edge in `alts` targets routine `tgt`.
% local
xa_air_rt_alts_has_target_p(Alts, Tgt) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true -> nil;
        false -> case (al_cdr(al_car(Alts)) =:= Tgt) of
            true -> true;
            false -> xa_air_rt_alts_has_target_p(al_cdr(Alts), Tgt)
        end
    end.

%% Apply raw alias edges onto `(recs . aliases)` without adding implicit non-JIT defaults.
% local
xa_air_rt_apply_alias_edges(Alts, Recs, Aliases) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true -> al_cons(Recs, Aliases);
        false ->
            Edge = al_car(Alts),
            xa_air_rt_apply_alias_edges(
                al_cdr(Alts),
                case (Recs =:= nil orelse Recs =:= []) of
                    true -> nil;
                    false -> maps:remove(al_car(Edge), Recs)
                end,
                xa_sb_put(al_car(Edge), al_cdr(Edge), Aliases)
            )
    end.

%% Override old entry names for the runtime dependency walk. When `alts` is non-nil (any non-JIT standalone or
%% compact object build), also installs the unconditional non-JIT sandbox-mode-2 aliases and (when no-par is active)
%% `rt_w1s_fut_weak_sweep -> rt_lib_actor_detach_nopar` so wave preparation and selection stay identical.
xa_air_rt_standalone_jit_aliases(Alts, Recs, Aliases) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true -> al_cons(Recs, Aliases);
        false ->
            Base = xa_air_rt_nonjit_sb_alts(),
            Base1 = case al_truthy(xa_air_rt_alts_has_target_p(Alts, "rt_sb_unlock_locks_nopar")) of
                true -> al_cons(["rt_w1s_fut_weak_sweep" | "rt_lib_actor_detach_nopar"], Base);
                false -> Base
            end,
            P0 = xa_air_rt_apply_alias_edges(Base1, Recs, Aliases),
            xa_air_rt_apply_alias_edges(Alts, al_car(P0), al_cdr(P0))
    end.

%% Select reachable raw routines. A non-nil link mode also trims portable data; `compact` selects no-JIT
%% alternatives, and `compact-lib` (or `(compact-lib . alts)`) additionally drops unused error/arena/concurrency roots
%% for `--lib` objects. Always preserve complete signatures and the original ABI labels.
xa_air_rt_shaken_raw_from_refs_opts(Target, URefs, ExtraRoots, LinkMode, Index) ->
    Forms = xa_air_rt_full_merged_forms_for(Target),
    Maps = xa_air_rt_raw_build_maps_and_lbls(Forms, #{}, #{}, xa_air_rt_default_sigs(), nil, #{}),
    BodyM = al_nth(0, Maps),
    AliasM0 = al_nth(1, Maps),
    Sigs = al_nth(2, Maps),
    ErrRoots = al_nth(3, Maps),
    LblMap = xa_air_rt_add_tramp_lbls(al_nth(4, Maps)),
    ClP = ((LinkMode =:= 'compact-lib') orelse
        ((is_list(LinkMode) andalso LinkMode =/= []) andalso (al_car(LinkMode) =:= 'compact-lib'))),
    CmpP = case ClP of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((LinkMode =:= compact) orelse
                ((is_list(LinkMode) andalso LinkMode =/= []) andalso (al_car(LinkMode) =:= compact)))
    end,
    ClCloP = case al_truthy(ClP) of
        true ->
            case xa_air_rt_refs_use_clo_p(URefs) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_air_rt_refs_use_clo_p(ExtraRoots)
            end;
        false -> nil
    end,
    CoreRoots = case al_truthy(ClP) of
        true -> case al_truthy(ClCloP) of
            true -> al_cons("rt_err_arity_clo", xa_air_rt_compact_lib_core_roots());
            false -> xa_air_rt_compact_lib_core_roots()
        end;
        false -> case al_truthy(CmpP) of
            true -> xa_air_rt_compact_core_roots();
            false -> xa_air_rt_shake_core_roots()
        end
    end,
    Wl0 = case al_truthy(CmpP) of
        true -> xa_rev_prepend(CoreRoots, xa_rev_prepend(ExtraRoots, URefs));
        false -> xa_rev_prepend(ErrRoots, xa_rev_prepend(CoreRoots, xa_rev_prepend(ExtraRoots, URefs)))
    end,
    Alts = case ((is_list(LinkMode) andalso LinkMode =/= []) andalso
        ((al_car(LinkMode) =:= compact) orelse (al_car(LinkMode) =:= 'compact-lib'))) of
        true -> al_cdr(LinkMode);
        false -> case al_truthy(ClP) of
            true -> A0 = case (al_truthy(xa_air_rt_refs_use_par_p(URefs)) orelse
                al_truthy(xa_air_rt_refs_use_par_p(ExtraRoots))) of
                true -> xa_air_rt_standalone_jit_alts();
                false -> xa_append_fast(xa_air_rt_standalone_jit_alts(), xa_air_rt_compact_nopar_alts())
            end,
            case al_truthy(ClCloP) of
                true -> A0;
                false -> al_cons(al_cons("rt_err_arity_clo", "rt_err_arity"), A0)
            end;
            false -> case (LinkMode =:= compact) of
                true -> case (al_truthy(xa_air_rt_refs_use_par_p(URefs)) orelse
                    al_truthy(xa_air_rt_refs_use_par_p(ExtraRoots))) of
                    true -> xa_air_rt_standalone_jit_alts();
                    false -> xa_append_fast(xa_air_rt_standalone_jit_alts(), xa_air_rt_compact_nopar_alts())
                end;
                false -> nil
            end
        end
    end,
    AliasM = case (Alts =:= nil orelse Alts =:= []) of
        true -> AliasM0;
        false -> al_cdr(xa_air_rt_standalone_jit_aliases(Alts, nil, AliasM0))
    end,
    BcloTbl = xa_air_rt_bclo_table(),
    Visited = case al_truthy(LinkMode) of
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
        case al_truthy(LinkMode) of
            true -> xa_air_rt_raw_live_data(al_car(Dr), Visited, nil);
            false -> al_car(Dr)
        end,
        al_cdr(Dr),
        Sigs,
        LblMap,
        Visited
    ].

%% Pre-shakes raw merged runtime routines before lowering with an explicit `link-mode`, returning (rt-mod . full-lbl-map).
xa_air_rt_shaken_mod_from_refs_mode(Target, URefs, ExtraRoots, FixEffP, LinkMode) ->
    Raw = xa_air_rt_shaken_raw_from_refs_opts(Target, URefs, ExtraRoots, LinkMode, nil),
    Fns0 = xa_air_rt_lower_routines(al_nth(1, Raw), Target, al_nth(2, Raw)),
    Fns = case al_truthy(FixEffP) of
        true -> xa_air_l_fix_effects_opts(Fns0, true);
        false -> Fns0
    end,
    al_cons(xa_air_mk_mod("xa_rt_full", al_nth(0, Raw), Fns, ["privileged"]), al_nth(3, Raw)).

%% Pre-shakes raw merged runtime routines before lowering to skip dead routines, returning (rt-mod . full-lbl-map).
xa_air_rt_shaken_mod_from_refs_opts(Target, URefs, ExtraRoots, FixEffP) ->
    xa_air_rt_shaken_mod_from_refs_mode(Target, URefs, ExtraRoots, FixEffP, nil).

%% Split the target's complete runtime without lowering it, including its platform-specific stubs.
xa_air_rt_full_raw_and_lbl_map_for(Target) ->
    Forms = xa_air_rt_full_merged_forms_for(Target),
    Sigs = xa_air_rt_scan_mod_sigs(Forms, xa_air_rt_default_sigs()),
    Dr = xa_air_rt_split_mod_items(Forms, nil, nil),
    [al_car(Dr), al_cdr(Dr), Sigs, xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(Forms, #{}))].

%% Select the x86-64 SysV raw runtime for the template generator and stock x86-64 linker.
xa_air_rt_full_raw_and_lbl_map() ->
    xa_air_rt_full_raw_and_lbl_map_for("x86-64").

%% Analyze feature preconditions over the entire x86-64 runtime, never an individually compiled routine.
xa_air_rt_fpre_table() ->
    xa_be_x64_fpx_preconds(al_car(xa_air_rt_full_mod_and_lbl_map("x86-64"))).

%% Give raw backend regression fixtures the same exact numeric leaves as the production runtime.
xa_air_rt_link_fixture(User) ->
    Rt = xa_air_rt_full_mod_and_lbl_map("x86-64"),
    Fns = xa_air_mod_funcs(al_car(Rt)),
    Maps = xa_air_rt_shake_build_rt_maps(Fns, #{}, #{}, nil),
    Roots = xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(User), nil),
    Live = xa_air_rt_shake_worklist(Roots, #{}, al_nth(1, Maps), al_car(Maps)),
    Kept = xa_air_l_fix_effects_opts(xa_air_rt_shake_filter_fns(Fns, Live, nil), true),
    al_cons(xa_air_mk_mod(
    xa_air_mod_name(User),
    xa_air_mod_data(User),
    xa_append_fast(xa_air_mod_funcs(User), Kept),
    xa_air_mod_attrs(User)
), al_cdr(Rt)).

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

%% Pre-shakes and lowers the portable runtime from a user AIR module's references with explicit link mode.
xa_air_rt_shaken_mod_and_lbl_map_mode(Target, UserLmod, ExtraRoots, FixEffP, LinkMode) ->
    URefs = case (UserLmod =:= nil orelse UserLmod =:= []) of
        true -> nil;
        false -> xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(UserLmod), nil)
    end,
    xa_air_rt_shaken_mod_from_refs_mode(Target, URefs, ExtraRoots, FixEffP, LinkMode).

%% Pre-shakes and lowers the portable runtime from a user AIR module's references with optional effect fixup.
xa_air_rt_shaken_mod_and_lbl_map_opts(Target, UserLmod, ExtraRoots, FixEffP) ->
    xa_air_rt_shaken_mod_and_lbl_map_mode(Target, UserLmod, ExtraRoots, FixEffP, nil).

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

%% Emits rt_tail_guard_chk, the standalone return-value check of the x86-64 tail guard: rax = return value
%% (preserved), r11 = guard code (0..21); clears gs:224 (MV marker) and clobbers only r10/r11.
% local
xa_air_rt_emit_tail_guard_chk_x64_onto(Acc) ->
    xa_asm(
        Acc,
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
        jcc("ne", ".Lrt_tg_s22"),
        cmp_ri(10, 152),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s22"),
        cmp_ri(11, 22),
        jcc("ne", "rt_err_type"),
        cmp_ri(10, 64),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_ok"),
        ret()
    ).

%% Emits the x86-64 O(1)-stack return-guard and MV-truncation trampoline (`rt_tail_guard`, `rt_tail_guard_ret`,
%% `rt_tail_guard_chk`) onto an xa-asm accumulator.
%% Entry (via jmp after caller epilogue): rdi..r9 = args 0..5, r10 = clo, r11 = target code addr,
%% rax = guard code (0 = MV truncation only, 1..22 = primitive type guard + MV truncation).
%% Pushes at most one 0-GC-slot frame ([rbp-8] = 0, [rbp-16] = 47-bit exact-order guard state):
%%   bits  2..22: mask_B  (non-fix guards inner to the most recent fix guard)
%%   bit   23   : has_fix (whether code 1 / i64 guard is active)
%%   bits 24..46: mask_A  (non-fix guards outer to the most recent fix guard, shifted by 24)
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
        and_ri(7, 8388604),
        shl_ri(7, 24),
        and_ri(1, -8388608),
        or_rr(1, 7),
        or_ri(1, 8388608),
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
        mov_ri(0, 8388608),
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
        and_ri(11, 8388604),
        call(".Lrt_tg_chk_mask"),
        mov_rm(11, 5, -16),
        test_ri(11, 8388608),
        jcc("e", ".Lrt_tg_p3"),
        mov_ri(11, 1),
        call("rt_tail_guard_chk"),
        label(".Lrt_tg_p3"),
        mov_rm(11, 5, -16),
        shr_ri(11, 24),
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
        fun xa_air_rt_emit_tail_guard_chk_x64_onto/1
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

%% Builds the complete exported JIT symbol list (runtime functions, trampolines, BSS globals, and rt_clo_* closures);
%% every source passes the skip filter, so no hand-assembled leaf or RW global in a raw-memory namespace is exported.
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
        "rt_crc32c_hw",
        "rt_x64_detect_avx2_fma",
        "rt_aead_hw_probe",
        "rt_aead_aes128_ecb_hw",
        "rt_aead_aes128_gcm_hw",
        "rt_aead_aes256_gcm_hw",
        "rt_aead_chacha20_avx2",
        "rt_aead_chacha20_avx512",
        "rt_aead_aes256_gcm_siv_hw",
        "rt_argon2_fill_block_avx512",
        "rt_argon2_fill_block_avx2",
        "rt_sha512_hw_probe",
        "rt_sha512_blocks_hw",
        "rt_sha512_blocks_avx512",
        "rt_pqc_hw_probe",
        "rt_keccak4x_hw",
        "rt_keccak1x_hw",
        "rt_keccak1x_avx512",
        "rt_keccak1x_absorb_avx512",
        "rt_ntt_avx2",
        "rt_pqmul_avx2",
        "rt_ecc_hw_probe",
        "rt_fe25519_mul_hw",
        "rt_fe25519_sq_hw",
        "rt_p256_mont_mul_hw",
        "rt_p256_mont_sq_hw",
        "rt_fe25519_add_hw",
        "rt_fe25519_sub_hw",
        "rt_p256_add_hw",
        "rt_p256_sub_hw",
        "rt_p256_dbl_hw",
        "rt_p256_madd_hw",
        "rt_fe25519_ed_dbl_hw",
        "rt_fe25519_ed_add_hw",
        "rt_ecc_lookup_hw",
        "rt_modexp_hw_probe",
        "rt_mont_mul_hw",
        "rt_mont_sqr_hw",
        "rt_mont_gather_hw",
        "rt_mont_rmodn_hw",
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
        "rt_arena_epoch_gen",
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
        "rt_ffi_handle_next_gen",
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
        "rt_media_hw_flags",
        "rt_proc_tab",
        "rt_has_avx2_fma",
        "rt_has_f16c",
        "rt_has_sha_ni",
        "rt_has_sse42",
        "rt_mmap_tab",
        "rt_uring_tab"
    ],
    All = xa_append_fast(maps:keys(Lmap), xa_append_fast(Tramps, xa_append_fast(Globals, maps:keys(Bclo)))),
    xa_air_rt_jit_syms_dedup(xa_air_rt_jit_filter_keys(All, nil), #{}, nil).

%% Returns the full deduplicated JIT runtime symbol table derived from the full merged label map.
xa_air_rt_jit_syms() ->
    xa_air_rt_jit_syms_from(xa_air_rt_full_fn_lbl_map()).

%% Exclude closed-entry x64 routines from the JIT address table; only guarded runtime callers may reach them.
xa_air_rt_jit_syms_x64(Lmap, P) ->
    xa_air_rt_jit_drop_fpre(xa_air_rt_jit_syms_from(Lmap), P, nil).

%% Preserve export ordering while omitting entries that depend on an incoming feature proof.
% local
xa_air_rt_jit_drop_fpre(Names, P, Rev) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Rev);
        false ->
            Nm = al_car(Names),
            xa_air_rt_jit_drop_fpre(
                al_cdr(Names),
                P,
                case al_truthy(xa_sb_get_val(Nm, P)) of
                    true -> Rev;
                    false -> al_cons(Nm, Rev)
                end
            )
    end.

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
%% that every x86-64 rt_sb_longjmp landing pad reloads its GC-updated rbx/r14/r15 before any call, that the JIT
%% symbol list exports no raw-memory, --lib or PAL symbol, and that the BMI2 probe matches its ALIEN_NO_BMI2 key.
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
    LoweredLmap = xa_air_rt_add_tramp_lbls(xa_air_rt_build_fn_lbl_loop(xa_air_mod_funcs(MX64), #{})),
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
        (al_cdr(xa_sb_get("xa_init_program", Lmap)) =:= ["xa_init_program", nil, 0]) andalso
        (al_cdr(xa_sb_get("rt_aead_hw_probe", Lmap)) =:= ["rt_aead_hw_probe", nil, 1]) andalso
        (al_cdr(xa_sb_get("rt_aead_aes128_ecb_hw", Lmap)) =:= ["rt_aead_aes128_ecb_hw", nil, 1]) andalso
        (al_cdr(xa_sb_get("rt_aead_aes128_gcm_hw", Lmap)) =:= ["rt_aead_aes128_gcm_hw", nil, 1]) andalso
        (al_cdr(xa_sb_get("rt_aead_aes256_gcm_hw", Lmap)) =:= ["rt_aead_aes256_gcm_hw", nil, 1]) andalso
        (al_cdr(xa_sb_get("rt_aead_chacha20_avx2", Lmap)) =:= ["rt_aead_chacha20_avx2", nil, 1])) of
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
    Leaks = xa_air_rt_jit_raw_leaks(xa_air_rt_jit_syms_from(Lmap), nil),
    E5a = case (Leaks =:= nil orelse Leaks =:= []) of
        true -> E4;
        false -> al_cons(("rt_jit_symtab exports raw-memory/--lib/PAL symbols: " ++ al_str(Leaks)), E4)
    end,
    Probe = [
        "rt_b_sys_fd_pread_ptr",
        "rt_clo_sys_fd_writev_ptr",
        "rt_clo_pal_mmap",
        "rt_fbip_lib_init",
        "rt_w1x_ffi_peek",
        "rt_b_sys_fd_read",
        "rt_w1s_mmap_anon",
        "rt_calibrate_ptr"
    ],
    Plk = xa_air_rt_jit_raw_leaks(Probe, nil),
    E5 = case (Plk =:= [
        "rt_b_sys_fd_pread_ptr",
        "rt_clo_sys_fd_writev_ptr",
        "rt_clo_pal_mmap",
        "rt_fbip_lib_init",
        "rt_w1x_ffi_peek"
    ]) of
        true -> E5a;
        false -> al_cons(("xa-air-rt-jit-raw-leaks misses Phase 23 raw-symbol shapes: " ++ al_str(Plk)), E5a)
    end,
    Bkey = xa_rt_bmi2_probe_key(xa_rt_ffi_bmi2_x64_ir(), 0, nil, 0),
    E6 = case (Bkey =:= "ALIEN_NO_BMI2=") of
        true -> E5;
        false -> al_cons(("rt_ffi_bmi2_probe env key is not ALIEN_NO_BMI2=: " ++ al_str(Bkey)), E5)
    end,
    case (E6 =:= nil orelse E6 =:= []) of
        true -> [true, "xa-air-rt-m4b-selftest", xa_list_len(xa_air_mod_funcs(MX64))];
        false -> [nil, "xa-air-rt-m4b-selftest", lists:reverse(E6)]
    end.

%% JIT-exported names (in order) that `xa-air-rt-jit-raw-leak-p` flags; nil when `rt_jit_symtab` is clean.
xa_air_rt_jit_raw_leaks(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Xs),
            xa_air_rt_jit_raw_leaks(
                al_cdr(Xs),
                case al_truthy(xa_air_rt_jit_raw_leak_p(S)) of
                    true -> al_cons(S, Acc);
                    false -> Acc
                end
            )
    end.

%% Whether JIT-exported name `s` reaches raw-memory, --lib or PAL code: a skip-listed name, any name containing the
%% `_ffi_`, `_pal_` or `_lib_` marker (escaped namespaces such as `rt_fbip_ffi_*` or `rt_clo_pal_*` carry them too), or
%% any raw-pointer FD routine or closure `rt_{b,clo}_sys_fd_*_ptr` (the Phase 23 opus_r16 jit_symtab scan's pattern).
xa_air_rt_jit_raw_leak_p(S) ->
    case xa_air_rt_jit_skip_key_p(S) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (is_list(S) andalso
                ((string_find(S, "_ffi_", 0) >= 0) orelse
                    (string_find(S, "_pal_", 0) >= 0) orelse
                    (string_find(S, "_lib_", 0) >= 0) orelse
                    (((string_find(S, "rt_b_sys_fd_", 0) =:= 0) orelse (string_find(S, "rt_clo_sys_fd_", 0) =:= 0)) andalso
                        (al_len(S) >= 4) andalso
                        (al_sub(S, al_wrap((al_len(S) - 4)), al_len(S)) =:= "_ptr"))))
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

%% Selftest group: verifies both core modules, their x86-64 print/parse roundtrip, the noguard GC slot
%% invariant and the function-label map entries; returns the reversed error list.
% local
xa_air_rt_selftest_core_checks(MX64, MA64) ->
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
    E4.

%% Selftest group: lowers target-specific impl with break, continue and shadowing for AArch64 and verifies it.
% local
xa_air_rt_selftest_impl_check(E4) ->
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
    E5.

%% Selftest group: the rt_gc_grow_for gc_entry and equal-branch set! regressions.
% local
xa_air_rt_selftest_grow_eqset(MX64, MA64, E5) ->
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
    E7.

%% Selftest fixture: the M4b Alien-S v2 frontend data form and routines (memory, float, bit, atomic and
%% closure ops) lowered for both targets by xa-air-rt-selftest-m4b-checks.
% local
xa_air_rt_selftest_m4b_forms() ->
    [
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
    ].

%% Selftest group: lowers the M4b fixture merged with an override group on both targets and checks
%% verification, routine merging and (arch-id) folding.
% local
xa_air_rt_selftest_m4b_checks(E7) ->
    M4bFormsA = xa_air_rt_selftest_m4b_forms(),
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
    E10.

%% Selftest group: the non-b1 select regression, indexed routine-merge order and target-descriptor (arch-id).
% local
xa_air_rt_selftest_misc_checks(E10) ->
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
    E13.

%% Self-test suite verifying M4a core and M4b Alien-S v2 lowering, print/parse roundtrip, noguard GC invariants, and regressions.
xa_air_rt_selftest() ->
    MX64 = xa_air_rt_core_mod("x86-64"),
    MA64 = xa_air_rt_core_mod("aarch64"),
    E13 = begin
        _Th1 = xa_air_rt_selftest_core_checks(MX64, MA64),
        _Th2 = xa_air_rt_selftest_impl_check(_Th1),
        _Th3 = xa_air_rt_selftest_grow_eqset(MX64, MA64, _Th2),
        _Th4 = xa_air_rt_selftest_m4b_checks(_Th3),
        xa_air_rt_selftest_misc_checks(_Th4)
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
                            true -> xa_air_rt_tramp_deps(Key, Rest);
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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


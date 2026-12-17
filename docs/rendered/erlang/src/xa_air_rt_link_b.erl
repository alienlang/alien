% [Alien pure view (erlang) | 77 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_refs_use_try_p/1, xa_air_rt_refs_use_sym_p/1, xa_air_rt_compact_elf_alts_ext/8, xa_air_rt_compact_obj_alts_ext_btbl/8, xa_air_rt_compact_obj_alts_ext/7, xa_air_rt_refs_use_par_p/1, xa_air_rt_alts_has_target_p/2, xa_air_rt_standalone_jit_aliases/3, xa_air_rt_shaken_raw_from_refs_opts/5, xa_air_rt_shaken_mod_from_refs_mode/5, xa_air_rt_full_raw_and_lbl_map_for/1, xa_air_rt_full_raw_and_lbl_map/0, xa_air_rt_fpre_table/0, xa_air_rt_rform_names_map/2, xa_air_rt_fn_bclo_list/2, xa_air_rt_merge_bclo_list/3, xa_air_rt_merge_fn_bclo_lists/3, xa_air_rt_bclo_refs_from_fn_lists/4, xa_air_rt_shaken_mod_and_lbl_map_mode/5, xa_air_rt_shaken_mod_and_lbl_map_opts/4, xa_air_rt_jit_syms_dedup/3, xa_air_rt_emit_tail_guard_x64_onto/1, xa_air_rt_raw_fd_ptr_sym_p/1, xa_air_rt_jit_skip_key_p/1, xa_air_rt_jit_filter_keys/2, xa_air_rt_jit_syms_from/1, xa_air_rt_jit_syms/0, xa_air_rt_jit_syms_x64/2, xa_air_rt_jit_ref_p/1, xa_air_rt_any_jit_ref_p/1, xa_air_rt_jit_fn_name_p/1, xa_air_rt_any_jit_fn_p/1, xa_air_rt_mod_uses_jit_p/1, xa_air_rt_filter_defined_syms/3, xa_air_rt_fn_names_map/2, xa_air_rt_m4b_str_in_p/2, xa_air_rt_find_fn/2, xa_air_rt_index_routine_groups/4, xa_air_rt_emit_routine_groups/3, xa_air_rt_merge_routine_groups_indexed/1, xa_air_rt_raw_worklist_indexed_exp/7, xa_air_rt_raw_worklist_indexed/7, xa_air_rt_raw_live_data/3, xa_air_rt_live_data_forms/4, xa_air_rt_static_data_items/4, xa_air_rt_live_data_items/4, xa_air_rt_bclo_refs_from_lists/2, xa_air_rt_named_forms/1, xa_air_rt_index_forms_by_name/2, xa_air_rt_names_to_forms/3]).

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
    case (not is_list(Nm)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_set_has(
                Nm,
                " rt_b_print_str rt_b_print_err_str rt_b_error_str rt_b_write_stdout rt_b_null rt_b_not rt_b_eq rt_div_zero rt_prim_oob rt_sb_stack_err rt_err_type rt_err_i64_val rt_err_not_num rt_err_pair rt_err_arity rt_err_notfn rt_b_fx_add rt_b_fx_sub rt_b_fx_mul rt_b_fx_div rt_b_fx_mod rt_b_fx_lt rt_b_fx_gt rt_b_fx_le rt_b_fx_ge rt_b_fx_eq rt_b_fxand rt_b_fxor rt_b_fxxor rt_b_fxshl rt_b_fxshr rt_b_string_length rt_b_char_code_at rt_b_string_eq_at rt_b_str_eq rt_b_string_find rt_write_all rt_write_cstr "
            )
    end.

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
            case is_list(Nm) of
                true ->
                    case (al_len(Nm) >= 8) of
                        true ->
                            case al_truthy(string_eq_at(Nm, 0, "rt_")) of
                                true ->
                                    xa_set_has(
                                        Nm,
                                        " rt_intern_buf rt_intern_buf_ptr rt_b_string_to_symbol rt_clo_string_to_symbol rt_b_sym rt_clo_sym rt_b_slice_to_symbol rt_clo_slice_to_symbol rt_str_range_to_sym rt_b_parse_lisp rt_clo_parse_lisp rt_parse_lisp rt_b_format_program rt_clo_format_program rt_cli_aln_file_arg rt_cli_aln_manifest "
                                    );
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> true;
            false -> xa_air_rt_refs_use_sym_p(al_cdr(Refs))
        end
    end.

%% True when any symbol in `refs` interns symbols on user hot paths or runtime helpers after init.
% local
xa_air_rt_refs_use_hot_sym_p(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Nm = al_car(Refs),
            case is_list(Nm) of
                true ->
                    case (al_len(Nm) >= 8) of
                        true ->
                            case al_truthy(string_eq_at(Nm, 0, "rt_")) of
                                true ->
                                    xa_set_has(
                                        Nm,
                                        " rt_b_string_to_symbol rt_clo_string_to_symbol rt_b_sym rt_clo_sym rt_b_slice_to_symbol rt_clo_slice_to_symbol rt_str_range_to_sym rt_b_parse_lisp rt_clo_parse_lisp rt_parse_lisp rt_b_format_program rt_clo_format_program rt_cli_aln_file_arg rt_cli_aln_manifest "
                                    );
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> true;
            false -> xa_air_rt_refs_use_hot_sym_p(al_cdr(Refs))
        end
    end.

%% True when any symbol in `refs` can create an `ext-bytes` or `mut-bytes` handle (including host-registered `--lib` views).
% local
xa_air_rt_refs_use_eb_p(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Nm = al_car(Refs),
            (is_list(Nm) andalso
                ((Nm =:= "rt_ext_bytes_from_str") orelse
                    (Nm =:= "rt_clo_ext_bytes_from_str") orelse
                    (Nm =:= "rt_ffi_ext_bytes_wrap") orelse
                    (Nm =:= "rt_clo_ffi_ext_bytes_wrap") orelse
                    (Nm =:= "rt_ffi_cmutbytes_to_val") orelse
                    (Nm =:= "rt_ffi_cbytes_view_to_val") orelse
                    (Nm =:= "rt_b_ext_bytes_from_str") orelse
                    (Nm =:= "rt_lib_ext_bytes_register")))
        end) of
            true -> true;
            false -> xa_air_rt_refs_use_eb_p(al_cdr(Refs))
        end
    end.

%% Conservative predicate: true when runtime symbol `nm` can produce a tag-6 BigInt value.
% local
xa_air_rt_ref_uses_big_p(Nm) ->
    case is_list(Nm) of
        true ->
            case xa_air_rt_diet_has_sub_p(Nm, "big") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_air_rt_diet_has_sub_p(Nm, "i64_to_val") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xa_air_rt_diet_has_sub_p(Nm, "u64_to_val") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case xa_air_rt_diet_has_sub_p(Nm, "u64") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case xa_air_rt_diet_has_sub_p(Nm, "i64_at") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case xa_air_rt_diet_has_sub_p(Nm, "cstr_to_num") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case xa_air_rt_diet_has_sub_p(Nm, "string_to_number") of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    case xa_air_rt_diet_has_sub_p(Nm, "parse_lisp") of
                                                                        AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                        _ ->
                                                                            case xa_air_rt_diet_has_sub_p(Nm, "f64_to_int") of
                                                                                AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                                _ ->
                                                                                    case xa_air_rt_diet_has_sub_p(Nm, "f64_to_bits") of
                                                                                        AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                        _ ->
                                                                                            case xa_air_rt_diet_has_sub_p(Nm, "read_i64") of
                                                                                                AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                                _ ->
                                                                                                    case xa_air_rt_diet_has_sub_p(Nm, "ptr_add") of
                                                                                                        AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                        _ ->
                                                                                                            case xa_air_rt_diet_has_sub_p(Nm, "alloc_buf") of
                                                                                                                AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                                _ ->
                                                                                                                    case xa_air_rt_diet_has_sub_p(Nm, "secret_alloc") of
                                                                                                                        AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                        _ ->
                                                                                                                            case xa_air_rt_diet_has_sub_p(Nm, "sys_time") of
                                                                                                                                AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15;
                                                                                                                                _ ->
                                                                                                                                    case xa_air_rt_diet_has_sub_p(Nm, "sys_wall") of
                                                                                                                                        AlOr_16 when AlOr_16 =/= nil, AlOr_16 =/= false -> AlOr_16;
                                                                                                                                        _ ->
                                                                                                                                            case xa_air_rt_diet_has_sub_p(Nm, "sys_stat") of
                                                                                                                                                AlOr_17 when AlOr_17 =/= nil, AlOr_17 =/= false -> AlOr_17;
                                                                                                                                                _ ->
                                                                                                                                                    case xa_air_rt_diet_has_sub_p(Nm, "sys_lstat") of
                                                                                                                                                        AlOr_18 when AlOr_18 =/= nil, AlOr_18 =/= false -> AlOr_18;
                                                                                                                                                        _ ->
                                                                                                                                                            case xa_air_rt_diet_has_sub_p(Nm, "fd_size") of
                                                                                                                                                                AlOr_19 when AlOr_19 =/= nil, AlOr_19 =/= false -> AlOr_19;
                                                                                                                                                                _ ->
                                                                                                                                                                    case xa_air_rt_diet_has_sub_p(Nm, "fd_mmap") of
                                                                                                                                                                        AlOr_20 when AlOr_20 =/= nil, AlOr_20 =/= false -> AlOr_20;
                                                                                                                                                                        _ ->
                                                                                                                                                                            case xa_air_rt_diet_has_sub_p(Nm, "fd_write") of
                                                                                                                                                                                AlOr_21 when AlOr_21 =/= nil, AlOr_21 =/= false -> AlOr_21;
                                                                                                                                                                                _ ->
                                                                                                                                                                                    case xa_air_rt_diet_has_sub_p(Nm, "uring") of
                                                                                                                                                                                        AlOr_22 when AlOr_22 =/= nil, AlOr_22 =/= false -> AlOr_22;
                                                                                                                                                                                        _ ->
                                                                                                                                                                                            case xa_air_rt_diet_has_sub_p(Nm, "proc_spawn") of
                                                                                                                                                                                                AlOr_23 when AlOr_23 =/= nil, AlOr_23 =/= false -> AlOr_23;
                                                                                                                                                                                                _ ->
                                                                                                                                                                                                    case xa_air_rt_diet_has_sub_p(Nm, "shm_ring") of
                                                                                                                                                                                                        AlOr_24 when AlOr_24 =/= nil, AlOr_24 =/= false -> AlOr_24;
                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                            case xa_air_rt_diet_has_sub_p(Nm, "xxh64") of
                                                                                                                                                                                                                AlOr_25 when AlOr_25 =/= nil, AlOr_25 =/= false -> AlOr_25;
                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                    case xa_air_rt_diet_has_sub_p(Nm, "i128") of
                                                                                                                                                                                                                        AlOr_26 when AlOr_26 =/= nil, AlOr_26 =/= false -> AlOr_26;
                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                            xa_set_has(
                                                                                                                                                                                                                                Nm,
                                                                                                                                                                                                                                " rt_add2 rt_sub2 rt_mul2 rt_div2 rt_mod2 rt_neg rt_add2_fold rt_sub2_fold rt_mul2_fold rt_variadic_add rt_variadic_mul rt_b_add rt_b_sub rt_b_mul rt_b_int rt_clo_add rt_clo_sub rt_clo_mul rt_clo_div rt_clo_mod rt_clo_int rt_b_i32_vec_dot rt_clo_i32_vec_dot rt_b_i32_vec_sum rt_clo_i32_vec_sum rt_vref_i64s rt_b_pfold rt_clo_pfold "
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
                                                                                                                    end
                                                                                                            end
                                                                                                    end
                                                                                            end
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

%% True when any symbol in `refs` can construct a tag-6 BigInt value.
% local
xa_air_rt_refs_use_big_p(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_rt_ref_uses_big_p(al_car(Refs))) of
            true -> true;
            false -> xa_air_rt_refs_use_big_p(al_cdr(Refs))
        end
    end.

%% True when every compile-time BigInt literal in `bigord` has fewer than `lim` decimal digits.
% local
xa_air_rt_bigs_all_small_p(Bigord, Lim) ->
    case (Bigord =:= nil orelse Bigord =:= []) of
        true -> true;
        false -> case (al_len(al_cdr(al_car(Bigord))) >= Lim) of
            true -> nil;
            false -> xa_air_rt_bigs_all_small_p(al_cdr(Bigord), Lim)
        end
    end.

%% True when any string symbol in `refs` appears in space-delimited `set`.
% local
xa_air_rt_refs_in_p(Refs, Set) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case (is_list(al_car(Refs)) andalso al_truthy(xa_set_has(al_car(Refs), Set))) of
            true -> true;
            false -> xa_air_rt_refs_in_p(al_cdr(Refs), Set)
        end
    end.

%% True when compiler-module type code `rt` may hold an arbitrary-precision BigInt (not strictly scalar/SIMD).
% local
xa_air_rt_rt_may_big_p(Rt) ->
    case ((Rt =:= nil orelse Rt =:= []) orelse (Rt =:= 0)) of
        true -> true;
        false -> case ((Rt =:= 1) orelse
            (not is_list(Rt)) orelse
            al_truthy(xa_set_has(Rt, " f64 str sym bool nil u8-vec i32-vec i64-vec f32-vec f64-vec "))) of
            true -> nil;
            false -> case xa_air_rt_diet_has_sub_p(Rt, "int") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_air_rt_diet_has_sub_p(Rt, "num") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xa_air_rt_diet_has_sub_p(Rt, "i64b") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case xa_air_rt_diet_has_sub_p(Rt, "any") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case xa_air_rt_diet_has_sub_p(Rt, "list") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case xa_air_rt_diet_has_sub_p(Rt, "pair") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case xa_air_rt_diet_has_sub_p(Rt, "map") of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    case xa_air_rt_diet_has_sub_p(Rt, "struct:") of
                                                                        AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                        _ ->
                                                                            case xa_air_rt_diet_has_sub_p(Rt, "adt:") of
                                                                                AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                                _ ->
                                                                                    case xa_air_rt_diet_has_sub_p(Rt, "pvec") of
                                                                                        AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                        _ ->
                                                                                            xa_air_rt_diet_has_sub_p(Rt, "rec:")
                                                                                    end
                                                                            end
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

%% Push every `(var init)` binding init expression from `bs` onto `stk` for `xa-air-rt-trivial-work-p`.
% local
xa_air_rt_push_let_inits(Bs, Stk) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Stk;
        false ->
            B = al_car(Bs),
            xa_air_rt_push_let_inits(
                al_cdr(Bs),
                case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                    true -> al_cons(al_car(al_cdr(B)), Stk);
                    false -> Stk
                end
            )
    end.

%% True when every S-expression in `stk` is a pure constructor/accessor/predicate that cannot synthesize a BigInt.
% local
xa_air_rt_trivial_work_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            E = al_car(Stk),
            case ((E =:= nil orelse E =:= []) orelse is_atom(E) orelse is_number(E) orelse is_list(E)) of
                true -> xa_air_rt_trivial_work_p(al_cdr(Stk));
                false -> case ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E))) of
                    true -> S0 = al_str(al_car(E)),
                    S = case ((al_len(S0) >= 7) andalso (al_sub(S0, 0, 7) =:= "__xa_b_")) of
                        true -> al_sub(S0, 7, al_len(S0));
                        false -> S0
                    end,
                    case (S =:= "quote") of
                        true -> xa_air_rt_trivial_work_p(al_cdr(Stk));
                        false -> case (((S =:= "let") orelse (S =:= "let*")) andalso al_pairp(al_cdr(E))) of
                            true -> xa_air_rt_trivial_work_p(xa_air_rt_push_let_inits(al_car(al_cdr(E)), xa_append_fast(al_cdr(al_cdr(E)), al_cdr(Stk))));
                            false -> case al_truthy(xa_set_has(
                                S,
                                " vec vec-ref vec-set vec-len vecp eq fx= fx>= fx< fx<= fx> and or not if progn error null pairp __xa_vec_lit __xa_plain_vec_p __xa_raw_f64_struct_p __xa_raw_i64_struct_p __xa_raw_f64_struct __xa_raw_i64_struct __xa_raw_f64_ref __xa_raw_i64_ref "
                            )) of
                                true -> xa_air_rt_trivial_work_p(xa_append_fast(al_cdr(E), al_cdr(Stk)));
                                false -> nil
                            end
                        end
                    end;
                    false -> nil
                end
            end
    end.

%% True when any exported function in `cmod` has a BigInt-capable return type and a non-trivial body.
% local
xa_air_rt_exports_compute_big_loop(Names, Cmod, Funs, Ftypes) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            Nm = al_car(Names),
            case ((not al_truthy(xa_air_m4b_export_p(Cmod, Nm))) orelse
                al_truthy(xa_set_has(Nm, " vec-get-or pvec-get-or map-get-or get-or list-head-or "))) of
                true -> xa_air_rt_exports_compute_big_loop(al_cdr(Names), Cmod, Funs, Ftypes);
                false ->
                    Rec = xa_sb_get_val(Nm, Funs),
                    Thit = xa_sb_get(Nm, Ftypes),
                    Rt = case ((is_list(Thit) andalso Thit =/= []) andalso al_pairp(al_cdr(Thit))) of
                        true -> al_cdr(al_cdr(Thit));
                        false -> 0
                    end,
                    case (al_truthy(xa_air_rt_rt_may_big_p(Rt)) andalso
                        (not al_truthy(xa_air_rt_trivial_work_p(
                            case (is_list(Rec) andalso Rec =/= []) of
                                true -> al_nth(3, Rec);
                                false -> nil
                            end
                        )))) of
                        true -> true;
                        false -> xa_air_rt_exports_compute_big_loop(al_cdr(Names), Cmod, Funs, Ftypes)
                    end
            end
    end.

%% Append sub-quadratic BigInt s2n/fmt dead-shaking aliases onto `acc` when unreachable by module literals, refs, or exports.
% local
xa_air_rt_append_dc_alts(ParP, Cmod, R1, R2, ReqNoQuos, LibP, Acc) ->
    case (al_truthy(ParP) orelse
        (Cmod =:= nil orelse Cmod =:= []) orelse
        (al_truthy(ReqNoQuos) andalso (not al_null(xa_cmod_xcmquos(Cmod))))) of
        true -> Acc;
        false ->
            Bigs = xa_cmod_xcmbigord(Cmod),
            S2nSet = " rt_b_string_to_number rt_clo_string_to_number rt_b_int rt_clo_int rt_b_parse_lisp rt_clo_parse_lisp rt_b_try_parse_lisp rt_clo_try_parse_lisp ",
            FmtSet = " rt_b_number_to_string rt_clo_number_to_string rt_b_str rt_clo_str rt_b_format_sexp rt_clo_format_sexp rt_b_format_program rt_clo_format_program rt_b_print rt_clo_print rt_b_print_err rt_clo_print_err ",
            A1 = case (al_truthy(xa_air_rt_bigs_all_small_p(Bigs, 4000)) andalso
                (not al_truthy(xa_air_rt_refs_in_p(R1, S2nSet))) andalso
                (not al_truthy(xa_air_rt_refs_in_p(R2, S2nSet)))) of
                true -> al_cons(["rt_w1n_s2n_dc" | "rt_w1n_s2n_big_loop"], Acc);
                false -> Acc
            end,
            Tt = xa_cmod_typtbl(Cmod),
            Ft = case (is_list(Tt) andalso Tt =/= []) of
                true -> al_car(Tt);
                false -> nil
            end,
            NoExp = case LibP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((not (Ft =:= nil orelse Ft =:= [])) andalso
                        (not al_truthy(xa_air_rt_exports_compute_big_loop(xa_cmod_xcmfunord(Cmod), Cmod, xa_cmod_xcmfuns(Cmod), Ft))))
            end,
            case (al_truthy(NoExp) andalso
                al_truthy(xa_air_rt_bigs_all_small_p(Bigs, 2300)) andalso
                (not al_truthy(xa_air_rt_refs_in_p(R1, FmtSet))) andalso
                (not al_truthy(xa_air_rt_refs_in_p(R2, FmtSet)))) of
                true -> al_cons(["rt_w1n_fmt_big_dc" | "rt_w1n_fmt_big_quad"], A1);
                false -> A1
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
        false -> case ((not al_truthy(CliMainP)) andalso al_truthy(xa_air_m4b_exports_no_ret_pair_p(Cmod))) of
            true -> al_cons(["rt_cli_emit_result" | "rt_cli_emit_result_nopair"], A1);
            false -> A1
        end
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
            case xa_air_rt_refs_use_arena_p(UBoth) of
                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                _ ->
                    xa_air_rt_refs_use_arena_p(ExtraRoots)
            end
    end,
    CliArgsP = case xa_air_rt_in_list_p("rt_b_cli_args", UBoth) of
        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
        _ ->
            xa_air_rt_in_list_p("rt_clo_cli_args", UBoth)
    end,
    AllZeroEff = case al_truthy(AllZeroP) of
        true ->
            (not al_truthy(xa_air_rt_in_list_p("rt_w2s_jit_cli_exec", ExtraRoots)));
        false -> nil
    end,
    A0 = al_cons(["rt_w1n_fmt_u64_long" | "rt_w1n_fmt_u64_long_diet"], case (al_truthy(xa_air_rt_in_list_p("rt_ffi_alloc_buf", UBoth)) orelse
    al_truthy(xa_air_rt_in_list_p("rt_clo_ffi_alloc_buf", UBoth)) orelse
    al_truthy(xa_air_rt_in_list_p("rt_ffi_alloc_buf", ExtraRoots))) of
    true -> xa_air_rt_standalone_jit_alts();
    false -> [["rt_ffi_slab_shutdown" | "rt_lib_stop_threads_nopar"] | al_cons(["rt_ffi_slab_free" | "rt_ffi_slab_free_none"], xa_air_rt_standalone_jit_alts())]
end),
    A1 = case al_truthy(ParP) of
        true -> A0;
        false ->
            xa_append_fast(
                [
                    ["rt_sb_unlock_locks" | "rt_sb_unlock_locks_nopar"],
                    ["rt_w1s_acr_arena_unspill" | "rt_lib_stop_threads_nopar"],
                    ["rt_w2p_poa_drop" | "rt_lib_stop_threads_nopar"],
                    ["rt_w2p_sbin_drop" | "rt_w1s_los_drop"],
                    ["rt_w2p_sbin_release_all_tc" | "rt_w1s_los_release_all_tc"],
                    ["rt_w1s_gc_scan_major_loop_sbin" | "rt_w1s_gc_scan_major_loop_sbin_diet"]
                ],
                A0
            )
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
        false ->
            xa_append_fast(
                [
                    ["rt_cli_run_comp_daemon" | "rt_cli_no_comp_daemon"],
                    ["rt_w1s_helper_spawn" | "rt_lib_stop_threads_nopar"],
                    ["rt_w1s_compile_run_p" | "rt_lib_stop_threads_nopar"],
                    ["rt_w1s_helper_reap" | "rt_pal_futex_table_destroy"],
                    ["rt_w1s_prefault_nursery" | "rt_freeze_noop"],
                    ["rt_w1s_prefault_init" | "rt_aot_jit_unwind"],
                    ["rt_w1s_nursery_grow_pf" | "rt_aot_jit_unwind"],
                    ["rt_w1s_exit_detach" | "rt_freeze_noop"]
                ],
                A2
            )
    end,
    A3b = case ((not (Cmod =:= nil orelse Cmod =:= [])) andalso al_null(xa_cmod_xcmprof(Cmod))) of
        true -> al_cons(["rt_print_profile" | "rt_print_profile_empty"], A3);
        false -> A3
    end,
    A3c = case al_truthy(CloP) of
        true -> A3b;
        false -> al_cons(["rt_err_arity_clo" | "rt_err_arity"], A3b)
    end,
    A3c1 = case (al_truthy(xa_air_rt_in_list_p("rt_err_i64_val", UBoth)) orelse
        al_truthy(xa_air_rt_in_list_p("rt_err_i64_val", ExtraRoots))) of
        true -> A3c;
        false -> al_cons(["rt_err_i64_msg" | "rt_err_type"], A3c)
    end,
    A3c2 = case al_truthy(ArenaP) of
        true -> A3c1;
        false -> xa_append_fast(xa_air_rt_no_arena_elf_alts(), A3c1)
    end,
    A3d = case al_truthy(TryP) of
        true -> A3c2;
        false -> al_cons(["rt_fatal_str" | "rt_fatal_str_plain"], A3c2)
    end,
    Ubits = xa_air_rt_diet_scan_bits(UBoth, 0),
    NoConsts = ((not (Cmod =:= nil orelse Cmod =:= [])) andalso
        al_null(xa_cmod_xcmsymord(Cmod)) andalso
        al_null(xa_cmod_xcmbigord(Cmod)) andalso
        al_null(xa_cmod_xcmquos(Cmod))),
    NoQs = ((Cmod =:= nil orelse Cmod =:= []) orelse
        al_null(xa_qs_static_quos(xa_cmod_xcmquos(Cmod), nil))),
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
    StSymP = ((not al_truthy(NoSymP)) andalso
        (not al_truthy(ParP)) andalso
        (not al_truthy(xa_air_rt_refs_use_hot_sym_p(UBoth)))),
    A3f = case al_truthy(NoSymP) of
        true -> [["rt_intern_buf" | "rt_intern_t_only"] | al_cons(["rt_w1s_gc_sweep_syms_2gen" | "rt_freeze_noop"], A3e)];
        false -> case al_truthy(StSymP) of
            true -> [["rt_intern_buf" | "rt_st_intern_buf_ptr"] | [["rt_intern_buf_ptr" | "rt_st_intern_buf_ptr"] | al_cons(["rt_b_string_to_symbol" | "rt_st_string_to_symbol"], A3e)]];
            false -> A3e
        end
    end,
    A3g = case (al_truthy(ParP) orelse (not al_truthy(NoQs))) of
        true -> A3f;
        false -> case (al_truthy(NoConsts) andalso al_truthy(ScalarP)) of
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
            EbP = case xa_air_rt_refs_use_eb_p(UBoth) of
                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                _ ->
                    xa_air_rt_refs_use_eb_p(ExtraRoots)
            end,
            A3h = case al_truthy(EbP) of
                true -> A3g;
                false -> [["rt_ext_bytes_prescan_no_host" | "rt_pal_futex_table_destroy"] | al_cons(["rt_ext_bytes_prescan_no_host_chk" | "rt_lib_stop_threads_nopar"], A3g)]
            end,
            A3i = case ((not al_truthy(ParP)) andalso (not al_truthy(EbP)) andalso ((Bits band 258) =:= 0)) of
                true -> al_cons(["rt_w1d_fmt_cold" | "rt_w1d_fmt_obj_str"], A3h);
                false -> A3h
            end,
            A4 = case ((Bits band 1) =:= 0) of
                true -> xa_append_fast(xa_air_rt_no_flt_elf_alts(), A3i);
                false -> case (((Ubits band 1) =:= 0) andalso al_truthy(xa_air_m4b_exports_no_arg_flt_p(Cmod))) of
                    true -> al_cons(["rt_f64_parse_str" | "rt_f64_parse_str_diet"], xa_append_fast(xa_air_rt_no_flt_except_parse_alts(), A3i));
                    false -> case ((Ubits band 1) =:= 0) of
                        true -> [["rt_f64_parse_str" | "rt_f64_parse_str_diet"] | al_cons(["rt_ryu_format" | "rt_w1n_ryu_diet"], A3i)];
                        false -> A3i
                    end
                end
            end,
            A5 = case ((Bits band 2) =:= 0) of
                true -> xa_append_fast(xa_air_rt_no_fut_elf_alts(), A4);
                false -> A4
            end,
            A5b = case ((Bits band 508) =:= 0) of
                true -> [["rt_w1d_eq_rec_pack" | "rt_lib_stop_threads_nopar"] | [["rt_w1d_hash_d_pack" | "rt_lib_stop_threads_nopar"] | al_cons(["rt_w1d_key_cmp_pack" | "rt_lib_stop_threads_nopar"], A5)]];
                false -> A5
            end,
            A5d = xa_air_rt_append_dc_alts(ParP, Cmod, UBoth, nil, nil, nil, A5b),
            A6 = xa_air_rt_append_sub_elf_alts(Bits, A5d),
            case ((not al_truthy(ArenaP)) andalso
                (not al_truthy(ParP)) andalso
                (not al_truthy(TryP)) andalso
                al_truthy(ScalarP) andalso
                (al_truthy(CliMainP) orelse al_truthy(AllZeroEff))) of
                true -> xa_append_fast(xa_air_rt_cli_min_elf_alts(), A6);
                false -> A6
            end
    end.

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

%% Build closed-world compact aliases for relocatable `.o`/Mach-O/Win64 `.obj` objects with module & BTBL context.
xa_air_rt_compact_obj_alts_ext_btbl(URefs, ExtraRoots, LibP, HasFfi, AllValP, FfiFltP, Cmod, BtblP) ->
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
    A0 = al_cons(["rt_w1n_fmt_u64_long" | "rt_w1n_fmt_u64_long_diet"], xa_append_fast(
    xa_air_rt_standalone_jit_alts(),
    xa_append_fast(
        xa_air_rt_nonjit_sb_alts(),
        [
            ["rt_ffi_sb_cap_val" | "rt_err_type"],
            ["rt_ffi_sb_cap_i64" | "rt_err_type"],
            ["rt_w1s_helper_spawn" | "rt_lib_stop_threads_nopar"],
            ["rt_w1s_helper_reap" | "rt_aot_jit_unwind"],
            ["rt_w1s_prefault_nursery" | "rt_freeze_noop"],
            ["rt_w1s_prefault_init" | "rt_aot_jit_unwind"],
            ["rt_w1s_nursery_grow_pf" | "rt_aot_jit_unwind"],
            ["rt_w1s_exit_detach" | "rt_freeze_noop"]
        ]
    )
)),
    A1a = case al_truthy(ParP) of
        true -> A0;
        false ->
            xa_append_fast(
                [
                    ["rt_w2p_poa_drop" | "rt_lib_stop_threads_nopar"],
                    ["rt_w2p_sbin_drop" | "rt_w1s_los_drop"],
                    ["rt_w2p_sbin_release_all_tc" | "rt_w1s_los_release_all_tc"],
                    ["rt_w1s_gc_scan_major_loop_sbin" | "rt_w1s_gc_scan_major_loop_sbin_diet"],
                    ["rt_w2p_sym_young_clear" | "rt_lib_stop_threads_nopar"]
                ],
                xa_append_fast(xa_air_rt_compact_nopar_alts(), A0)
            )
    end,
    DaemonObjP = case (not al_truthy(LibP)) of
        true ->
            case (not (Cmod =:= nil orelse Cmod =:= [])) of
                true ->
                    case al_truthy(xa_air_rt_in_list_p("xa-daemon-prefix", xa_cmod_xcmfunord(Cmod))) of
                        true ->
                            xa_air_rt_in_list_p("xa-daemon-compile", xa_cmod_xcmfunord(Cmod));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    A1b0 = case al_truthy(DaemonObjP) of
        true -> A1a;
        false -> al_cons(["rt_w1s_compile_run_p" | "rt_lib_stop_threads_nopar"], A1a)
    end,
    A1b = case (al_truthy(xa_air_rt_in_list_p("rt_ffi_alloc_buf", URefs)) orelse
        al_truthy(xa_air_rt_in_list_p("rt_clo_ffi_alloc_buf", URefs)) orelse
        al_truthy(xa_air_rt_in_list_p("rt_ffi_alloc_buf", ExtraRoots))) of
        true -> A1b0;
        false -> [["rt_ffi_slab_shutdown" | "rt_lib_stop_threads_nopar"] | al_cons(["rt_ffi_slab_free" | "rt_ffi_slab_free_none"], A1b0)]
    end,
    A1c = case (not al_truthy(LibP)) of
        true -> A1b;
        false ->
            xa_append_fast(
                [
                    ["rt_w1s_env_flag1" | "rt_lib_stop_threads_nopar"],
                    ["rt_w1s_env_old_va_cap" | "rt_lib_stop_threads_nopar"],
                    ["rt_w1s_env_max_heap" | "rt_ret_neg1"],
                    ["rt_w1s_promote_init_prefix" | "rt_lib_stop_threads_nopar"]
                ],
                A1b
            )
    end,
    A1 = case (al_truthy(LibP) andalso (not al_truthy(BtblP))) of
        true -> al_cons(["rt_print_backtrace" | "rt_lib_stop_threads_nopar"], A1c);
        false -> A1c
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
    Bits0 = xa_air_rt_diet_scan_bits(ExtraRoots, xa_air_rt_diet_scan_bits(URefs, 0)),
    Bits = case al_truthy(FfiFltP) of
        true -> (Bits0 bor 1);
        false -> Bits0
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
    StSymP = ((not al_truthy(NoSymP)) andalso
        (not al_truthy(ParP)) andalso
        ((Bits band 16384) =:= 0) andalso
        (not (al_truthy(LibP) andalso (al_truthy(TryP) orelse al_truthy(AllValP)))) andalso
        (not al_truthy(xa_air_rt_refs_use_hot_sym_p(URefs))) andalso
        (not al_truthy(xa_air_rt_refs_use_hot_sym_p(ExtraRoots)))),
    A2d = case al_truthy(NoSymP) of
        true -> [["rt_intern_buf" | "rt_intern_t_only"] | al_cons(["rt_w1s_gc_sweep_syms_2gen" | "rt_freeze_noop"], A2c)];
        false -> case al_truthy(StSymP) of
            true -> [["rt_intern_buf" | "rt_st_intern_buf_ptr"] | [["rt_intern_buf_ptr" | "rt_st_intern_buf_ptr"] | al_cons(["rt_b_string_to_symbol" | "rt_st_string_to_symbol"], A2c)]];
            false -> A2c
        end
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
            true -> [["rt_freeze_const_globals" | "rt_freeze_noop"] | al_cons(["rt_lib_exit_maybe_trim" | "rt_freeze_noop"], A2d)];
            false -> case al_truthy(LibP) of
                true -> al_cons(["rt_freeze_const_globals" | "rt_freeze_noop"], A2d);
                false -> al_cons(["rt_freeze_const_globals" | "rt_freeze_soft_init"], A2d)
            end
        end
    end,
    EbP = case xa_air_rt_refs_use_eb_p(URefs) of
        AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
        _ ->
            xa_air_rt_refs_use_eb_p(ExtraRoots)
    end,
    A2f = case (al_truthy(LibP) andalso (not al_truthy(EbP))) of
        true -> al_cons(["rt_lib_eb_revoke_slot" | "rt_lib_stop_threads_nopar"], A2e);
        false -> A2e
    end,
    case (not ((Bits band 16384) =:= 0)) of
        true -> A2f;
        false ->
            A3 = case ((Bits band 2) =:= 0) of
                true -> xa_append_fast(xa_air_rt_no_fut_elf_alts(), A2f);
                false -> A2f
            end,
            case al_truthy(AllValP) of
                true -> A3;
                false ->
                    A3b = case al_truthy(EbP) of
                        true -> A3;
                        false -> [["rt_ext_bytes_prescan_no_host" | "rt_aot_jit_unwind"] | al_cons(["rt_ext_bytes_prescan_no_host_chk" | "rt_lib_stop_threads_nopar"], A3)]
                    end,
                    A3c = case ((not al_truthy(ParP)) andalso (not al_truthy(EbP)) andalso ((Bits band 258) =:= 0)) of
                        true -> al_cons(["rt_w1d_fmt_cold" | "rt_w1d_fmt_obj_str"], A3b);
                        false -> A3b
                    end,
                    A4 = case ((Bits band 1) =:= 0) of
                        true -> xa_append_fast(xa_air_rt_no_flt_elf_alts(), A3c);
                        false -> A3c
                    end,
                    NoBigP = ((not al_truthy(ParP)) andalso
                        ((Bits band 16656) =:= 0) andalso
                        (not (Cmod =:= nil orelse Cmod =:= [])) andalso
                        al_null(xa_cmod_xcmbigord(Cmod)) andalso
                        (not al_truthy(xa_air_rt_refs_use_big_p(URefs))) andalso
                        (not al_truthy(xa_air_rt_refs_use_big_p(ExtraRoots)))),
                    A4a = case al_truthy(NoBigP) of
                        true -> al_cons(["rt_w1n_fmt_big" | "rt_err_type"], A4);
                        false -> A4
                    end,
                    A4a3 = xa_air_rt_append_dc_alts(ParP, Cmod, URefs, ExtraRoots, true, LibP, A4a),
                    A4b = case ((Bits band 508) =:= 0) of
                        true -> [["rt_w1d_eq_rec_pack" | "rt_lib_stop_threads_nopar"] | [["rt_w1d_hash_d_pack" | "rt_lib_stop_threads_nopar"] | al_cons(["rt_w1d_key_cmp_pack" | "rt_lib_stop_threads_nopar"], A4a3)]];
                        false -> A4a3
                    end,
                    xa_air_rt_append_sub_obj_alts(Bits, A4b)
            end
    end.

%% Build closed-world compact aliases for relocatable `.o`/Mach-O/Win64 `.obj` objects (keeping backtraces live).
xa_air_rt_compact_obj_alts_ext(URefs, ExtraRoots, LibP, HasFfi, AllValP, FfiFltP, Cmod) ->
    xa_air_rt_compact_obj_alts_ext_btbl(URefs, ExtraRoots, LibP, HasFfi, AllValP, FfiFltP, Cmod, true).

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
    Forms = xa_air_rt_full_merged_forms_for_lazy(Target),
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
    VisPr = case al_truthy(LinkMode) of
        true -> xa_air_rt_raw_worklist_indexed_exp(Wl0, #{}, AliasM, BodyM, Target, BcloTbl, Index);
        false -> [xa_air_rt_raw_worklist(Wl0, #{}, AliasM, BodyM, Target, BcloTbl) | [nil]]
    end,
    Visited = al_car(VisPr),
    ExpM = al_car(al_cdr(VisPr)),
    ExpCache = al_cdr(al_cdr(VisPr)),
    KeptForms0 = xa_air_rt_raw_filter_forms_cached(Forms, Visited, ExpM, ExpCache, nil),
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
        jcc("ne", ".Lrt_tg_s23"),
        cmp_ri(10, 64),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s23"),
        cmp_ri(11, 23),
        jcc("ne", "rt_err_type"),
        cmp_ri(10, 96),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_ok"),
        ret()
    ).

%% Emits the x86-64 O(1)-stack return-guard and MV-truncation trampoline (`rt_tail_guard`, `rt_tail_guard_ret`,
%% `rt_tail_guard_chk`) onto an xa-asm accumulator.
%% Entry (via jmp after caller epilogue): rdi..r9 = args 0..5, r10 = clo, r11 = target code addr,
%% rax = guard code (0 = MV truncation only, 1..23 = primitive type guard + MV truncation).
%% Pushes at most one 0-GC-slot frame ([rbp-8] = 0, [rbp-16] = 49-bit exact-order guard state):
%%   bits  2..23: mask_B  (non-fix guards inner to the most recent fix guard)
%%   bit   24   : has_fix (whether code 1 / i64 guard is active)
%%   bits 25..48: mask_A  (non-fix guards outer to the most recent fix guard, shifted by 25)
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
        and_ri(7, 16777212),
        shl_ri(7, 25),
        and_ri(1, -16777216),
        or_rr(1, 7),
        or_ri(1, 16777216),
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
        mov_ri(0, 16777216),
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
        and_ri(11, 16777212),
        call(".Lrt_tg_chk_mask"),
        mov_rm(11, 5, -16),
        test_ri(11, 16777216),
        jcc("e", ".Lrt_tg_p3"),
        mov_ri(11, 1),
        call("rt_tail_guard_chk"),
        label(".Lrt_tg_p3"),
        mov_rm(11, 5, -16),
        shr_ri(11, 25),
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
                                    case ((al_len(S) >= 6) andalso (al_sub(S, 0, 6) =:= "rt_zc_")) of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case ((al_len(S) >= 12) andalso (al_sub(S, 0, 12) =:= "rt_fbip_ffi_")) of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case ((al_len(S) >= 11) andalso (al_sub(S, 0, 11) =:= "rt_clo_ffi_")) of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case xa_air_rt_raw_fd_ptr_sym_p(S) of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    (S =:= "rt_init_main_tc")
                                                            end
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
% local
% -spec xa_air_rt_split_sp(any(), integer(), integer(), any()) -> any().
xa_air_rt_split_sp(S, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Sp = string_find(S, " ", I),
            End = case (Sp < 0) of
                true -> N;
                false -> Sp
            end,
            xa_air_rt_split_sp(S, al_wrap((End + 1)), N, al_cons(al_sub(S, I, End), Acc))
    end.

xa_air_rt_jit_syms_from(Lmap) ->
    Bclo = xa_air_rt_bclo_table(),
    Ts = "_start rt_gc_entry rt_x64_wr_slow rt_call_clo rt_call_clo_vec rt_tail_guard rt_tail_guard_chk rt_b_xa_try rt_unwind_return rt_bad_ret rt_try_catch rt_clone_thread rt_jit_invoke_tramp rt_sb_longjmp rt_sha256_blocks_shani rt_crc32c_hw rt_x64_detect_avx2_fma rt_x64_detect_avx512vl_dq rt_x64_u8_copy_avx512 rt_x64_u8_copy_fast rt_x64_sys_time_ns rt_vdso_clock_fn rt_x64_detect_sse41 rt_x64_detect_sha_ni rt_aead_hw_probe rt_aead_aes128_ecb_hw rt_aead_aes256_ecb_hw rt_aead_aes_ecb_hw rt_aead_aes128_cbcmac_hw rt_aead_aes128_ctr_hw rt_aead_chacha20_block_hw rt_aead_chacha20_xor_hw rt_aead_aes128_gcm_hw rt_aead_aes256_gcm_hw rt_aead_aes128_gcm_fast_hw rt_aead_aes256_gcm_fast_hw rt_aead_chacha20_avx2 rt_aead_chacha20_avx512 rt_aead_aes256_gcm_siv_hw rt_argon2_fill_block_avx512 rt_argon2_fill_block_avx2 rt_sha512_hw_probe rt_sha512_blocks_hw rt_sha512_blocks_avx512 rt_pqc_hw_probe rt_keccak4x_hw rt_keccak1x_hw rt_keccak1x_avx512 rt_keccak1x_absorb_avx512 rt_ntt_avx2 rt_pqmul_avx2 rt_ecc_hw_probe rt_fe25519_mul_hw rt_fe25519_sq_hw rt_p256_mont_mul_hw rt_p256_mont_sq_hw rt_fe25519_add_hw rt_fe25519_sub_hw rt_p256_add_hw rt_p256_sub_hw rt_p256_dbl_hw rt_p256_madd_hw rt_fe25519_ed_dbl_hw rt_fe25519_ed_add_hw rt_ecc_lookup_hw rt_p384_mont_mul_hw rt_p384_mont_sq_hw rt_p384_add_hw rt_p384_sub_hw rt_p384_lookup_hw rt_modexp_hw_probe rt_mont_mul_hw rt_mont_sqr_hw rt_mont_gather_hw rt_mont_rmodn_hw rt_cons_slow rt_f64_xmm0_to_int rt_bytes_notstr rt_err_i64_r0 rt_err_i64_r1 rt_err_i64_r2 rt_err_i64_r3 rt_err_i64_r4 rt_err_i64_r5 rt_err_i64_r6 rt_err_i64_r7 rt_err_i64_r8 rt_err_i64_r9 rt_err_i64_r10 rt_err_i64_r11 rt_err_i64_r12 rt_err_i64_r13 rt_err_i64_r14 rt_err_i64_r15 xa_bss_base rt_static_roots_start rt_val_t rt_val_empty_str rt_user_cli_list rt_cli_call_args rt_static_roots_end rt_str_empty rt_jit_symtab rt_opt_sbworker rt_dyn_roots_head rt_mut_roots_head rt_const_roots_head rt_arena_stack rt_rem_head rt_arena_epoch_gen rt_cli_argc rt_cli_argv rt_cli_envp rt_main_stk_limit rt_const_frozen rt_perm_lock rt_perm_ptr rt_perm_end rt_sym_lock rt_sym_buckets rt_hash_seed rt_semi_size rt_multicore_active rt_weak_swept rt_node_id rt_next_local_id rt_ffi_handle_next_gen rt_actor_lock rt_actor_buckets rt_mon_fl_lock rt_mon_freelist rt_msg_slab_lock rt_msg_slab_head rt_msg_slab_cnt rt_xf_blk_lock rt_xf_blk_head rt_xf_blk_cnt rt_dead_thr_lock rt_dead_thr_head rt_pool_lock rt_pool_inited rt_pool_nworkers rt_pool_wake_seq rt_pool_l0_lock rt_pool_l0_job rt_pool_l0_gen rt_pool_l0_done rt_pool_l0_scratch rt_pool_l0_inline_job rt_pool_l1_lock rt_pool_l1_job rt_pool_l1_done rt_pool_l1_helpers rt_pool_l1_inline_job rt_pool_fut_lock rt_pool_fut_ring rt_pool_fut_head rt_pool_fut_tail rt_peer_lock rt_peer_buckets rt_listen_fd rt_listen_port rt_tcp_conn_cnt rt_remote_pend rt_cpend_next rt_conn_pend rt_hs_next rt_hs_slots rt_ux_fd_lock rt_ux_fd_generation rt_unix_fd_tab rt_shm_generation rt_shm_tab rt_proc_lock rt_proc_generation rt_rl_stdin_poison rt_media_hw_flags rt_proc_tab rt_has_avx2_fma rt_has_f16c rt_has_sse41 rt_has_avx512vl_dq rt_has_sha_ni rt_has_sse42 rt_mmap_tab rt_uring_tab rt_slab_pool rt_bss_str_cache ",
    Tg = xa_air_rt_split_sp(Ts, 0, al_len(Ts), nil),
    All = xa_append_fast(maps:keys(Lmap), xa_append_fast(Tg, maps:keys(Bclo))),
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

%% True when the string s is an element of the list xs.
xa_air_rt_m4b_str_in_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= S) of
            true -> true;
            false -> xa_air_rt_m4b_str_in_p(S, al_cdr(Xs))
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

%% Compute raw runtime reachability, also recording references to non-routine labels for static-data liveness.
%% Tail worklist helper threading the lazy-expansion table cache across indexed raw routines.
% local
xa_air_rt_raw_worklist_indexed_loop(Wl, Visited, AliasM, BodyM, Target, BcloTbl, Index, Cache, ExpM) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> [Visited | al_cons(ExpM, Cache)];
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
                true ->
                    xa_air_rt_raw_worklist_indexed_loop(
                        Rest,
                        Visited,
                        AliasM,
                        BodyM,
                        Target,
                        BcloTbl,
                        Index,
                        Cache,
                        ExpM
                    );
                false ->
                    Visited1 = xa_sb_put(Key, true, Visited),
                    Deps = case (Canon =:= nil orelse Canon =:= []) of
                        true -> nil;
                        false -> xa_air_m4b_tmpl_deps(Index, Canon, Rest)
                    end,
                    case (Canon =:= nil orelse Canon =:= []) of
                        true -> Clo = case ((al_len(Key) >= 7) andalso (al_sub(Key, 0, 7) =:= "rt_clo_")) of
                            true -> xa_sb_get_val(Key, BcloTbl);
                            false -> nil
                        end,
                        Next = case (Clo =:= nil orelse Clo =:= []) of
                            true -> xa_air_rt_tramp_deps(Key, Rest);
                            false -> al_cons(al_car(Clo), Rest)
                        end,
                        xa_air_rt_raw_worklist_indexed_loop(
                            Next,
                            Visited1,
                            AliasM,
                            BodyM,
                            Target,
                            BcloTbl,
                            Index,
                            Cache,
                            ExpM
                        );
                        false -> case al_truthy(Deps) of
                            true -> xa_air_rt_raw_worklist_indexed_loop(
                                al_cdr(Deps),
                                Visited1,
                                AliasM,
                                BodyM,
                                Target,
                                BcloTbl,
                                Index,
                                Cache,
                                ExpM
                            );
                            false -> RawBody = xa_sb_get_val(Canon, BodyM),
                            B0 = case (is_list(RawBody) andalso RawBody =/= []) of
                                true -> al_car(RawBody);
                                false -> nil
                            end,
                            case ((is_list(B0) andalso B0 =/= []) andalso (al_car(B0) =:= 'xa-lazy-rt')) of
                                true ->
                                    Ec = xa_air_rt_w1n_expand_lazy_tag_cached(B0, Cache),
                                    Ef = al_car(Ec),
                                    R5 = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Ef))))),
                                    Eb = case ((is_list(R5) andalso R5 =/= []) andalso
                                        al_pairp(al_car(R5)) andalso
                                        (al_car(al_car(R5)) =:= attrs)) of
                                        true -> al_cdr(R5);
                                        false -> R5
                                    end,
                                    Next_1 = xa_air_rt_raw_scan_body(Eb, Target, BcloTbl, Rest),
                                    xa_air_rt_raw_worklist_indexed_loop(
                                        Next_1,
                                        Visited1,
                                        AliasM,
                                        BodyM,
                                        Target,
                                        BcloTbl,
                                        Index,
                                        al_cdr(Ec),
                                        case (ExpM =:= nil orelse ExpM =:= []) of
                                            true -> nil;
                                            false -> xa_sb_put(Canon, Ef, ExpM)
                                        end
                                    );
                                false ->
                                    Next_2 = xa_air_rt_raw_scan_body(RawBody, Target, BcloTbl, Rest),
                                    xa_air_rt_raw_worklist_indexed_loop(
                                        Next_2,
                                        Visited1,
                                        AliasM,
                                        BodyM,
                                        Target,
                                        BcloTbl,
                                        Index,
                                        Cache,
                                        ExpM
                                    )
                            end
                        end
                    end
            end
    end.

%% Indexed worklist returning `(visited . (exp-m . cache))` so kept lazy routines are never expanded twice.
xa_air_rt_raw_worklist_indexed_exp(Wl, Visited, AliasM, BodyM, Target, BcloTbl, Index) ->
    xa_air_rt_raw_worklist_indexed_loop(Wl, Visited, AliasM, BodyM, Target, BcloTbl, Index, nil, #{}).

%% Indexed variant of `xa-air-rt-raw-worklist`: uses template deps when available and scans raw bodies otherwise.
xa_air_rt_raw_worklist_indexed(Wl, Visited, AliasM, BodyM, Target, BcloTbl, Index) ->
    al_car(xa_air_rt_raw_worklist_indexed_loop(Wl, Visited, AliasM, BodyM, Target, BcloTbl, Index, nil, nil)).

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

%% Map routine names (a template-selected runtime carries names) back to their merged lazy forms; forms pass through.
xa_air_rt_named_forms(Rforms) ->
    case ((Rforms =:= nil orelse Rforms =:= []) orelse (not is_list(al_car(Rforms)))) of
        true -> Rforms;
        false ->
            xa_air_rt_names_to_forms(
                Rforms,
                xa_air_rt_index_forms_by_name(xa_air_rt_full_merged_forms_lazy(), #{}),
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


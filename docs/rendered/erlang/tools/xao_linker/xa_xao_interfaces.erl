% [Alien pure view (erlang) | 254 fns, 0 structs | 48 effectful]
% effects: sys-exec=5, spawn=3
-module(alien_mod).
-export([xal_dispatch_init/3, xal_read_input/1, xal_read_input_notry/1, xal_hash_batch_loop/2, xal_hash_worker_fn/2, xal_bucket_add/3, xal_split_batches_loop/4, xal_make_nil_vec_loop/2, xal_spawn_hash_batches/4, xal_insert_hash_batch/2, xal_recv_hash_batches/3, xal_collect_ordered_fstats/4, xal_hash_seq_fstats_srcs/5, xal_hash_all_sources_with_srcs/2, xal_read_matching_source/2, xal_read_matching_source_notry/2, xal_scan_matching_source_with/2, xal_scan_matching_source/1, xal_scan_worker_loop/1, xal_scan_pool_loop/3, xal_run_scan_seq_with/3, xal_spawn_scan_workers/3, xal_run_scan_misses_with/3, xal_tail_str/2, xal_xao6_entry_name/1, xal_xao6_cmd/1, xal_xao6_missing_err_p/2, xal_compile_one_xao_exec/3, xal_compile_one_xao_nt/7, xal_exec_iface_job_nt/2, xal_exec_mexp_job_nt/2, xal_compiler_build_mode/3, xal_compiler_build_mode_lse/2, xal_compiler_build_mode_dp/2, xal_verify_ir_mode_p/1, xal_exec_compile_job_xao_nt/2, xal_cleanup_atomic_tmps/3, xal_cleanup_job_tmps/2, xal_exec_compile_job_nt/2, xal_exec_compile_job/1, xal_comp_worker_loop/1, xal_comp_pool_loop/3, xal_run_compile_seq/1, xal_spawn_comp_workers/3, xal_run_compile_jobs/2, xal_load_xao2_seq_map/5, xal_plan_file_name/0, xal_sig_file_name/0, xal_plan_file_name_for/1, xal_sig_file_name_for/1, xal_cache_format_ver/0, xal_compiler_cache_key/2, xal_compiler_cache_key_tc/3, xal_manifest_key_loop/2, xal_manifest_key/2, xal_pack_str_list/2, xal_save_plan/5, xal_has_nul_p/3, xal_try_load_plan_par/5, xal_try_load_plan/4, xal_prep_sources/7, xal_prep_all_sources/3, xal_merge_summaries/7, xal_merge_all_summaries/4, xal_first_missing_scan/2, xal_skip_exp_field/2, xal_seed_stdlib_sigs/4, xal_merge_top_ord_bin/6, xal_merge_all_sigs_loop/4, xal_merge_all_sigs/4, xal_ext_sig_val/4, xal_collect_externs_bin/7, xal_any_imports_p/1, xal_build_mod_sig_map_loop/5, xal_build_mod_sig_map/4, xal_collect_tbin_set/4, xal_collect_externs_map/7, xal_add_mod_sigs/3, xal_collect_import_externs/6, xal_map_to_alist/3, xal_xif_line_end/3, xal_xif_split_sp/5, xal_xif_unesc_line_loop/5, xal_xif_unesc_line/3, xal_xif_str_list_p/1, xal_xif_typ_list_p/1, xal_xif_trait_params_p/1, xal_xif_trait_ctrs_p/1, xal_xif_trait_methods_p/1, xal_xif_trait_method_shape_p/1, xal_xif_trait_supers_p/1, xal_xif_impl_constraints_p/1, xal_xif_impl_methods_p/1, xal_xif_valid_meta_p/1, xal_xif_sym_list_p/1, xal_xif_hdr_tparam_p/1, xal_xif_hdr_tparam_list_p/1, xal_xif_proper_list_p/1, xal_xif_param_count/2, xal_xif_valid_stub_ar_p/3, xal_xif_records_ok_p/2, xal_xif_push_elems/2, xal_xif_stub_param_types/2, xal_xif_rec_head_p/1, xal_xif_rec_kw_p/1, xal_xif_rec_seen_p/2, xal_xif_rec_items_ok_p/2, xal_xif_rec_push_types/2, xal_xif_valid_stub_p/2, xal_xif_parse_sig/1, xal_xif_parse_loop/7, xal_xif_parse/1, xal_xif_path/3, xal_prescan_delim_p/1, xal_prescan_atom_end/3, xal_iface_head_kw_p/1, xal_unit_may_have_iface_loop/5, xal_unit_may_have_iface_p/1, xal_xif_push_tok/2, xal_iface_hdr_loop/8, xal_iface_header_key/2, xal_xif_collect_loop_with/12, xal_xif_load_all/4, xal_xif_str_in_list/2, xal_xif_has_sib_idx/2, xal_xif_syms_hit_sib/4, xal_xif_last_slash/4, xal_xif_struct_ctor_name/1, xal_xif_find_ctor2_stub/2, xal_xif_one_field_hit_sib/5, xal_xif_sd_meta_needs_p/4, xal_xif_sd_needs_refine_loop/4, xal_xif_sd_needs_refine_p/3, xal_dbase_hash/4, xal_dbase_alloc/3, xal_dbase_meta_nb/1, xal_dbase_unit/4, xal_dbase_pins_loop/5, xal_dbase_pins/2, xal_xif_items_with_pins/2, xal_xif_with_pins/2, xal_xif_pin_for/2, xal_xif_refine_plan/18, xal_xif_tgen_retry_p/1, xal_xif_refine_load/4, xal_xif_refine_round/16, xal_xif_refine_fp/17, xal_xif_refine/13, xal_xif_meta_name_loop/5, xal_xif_meta_name/1, xal_xif_meta_dup_key/1, xal_xif_meta_dup_key_1/1, xal_xif_dup_kind_msg/1, xal_xif_dup_metas/4, xal_xif_trait_methods_of/2, xal_xif_trait_meth_names/3, xal_top_ord_names/4, xal_xif_add_owners/3, xal_xif_sig_names/2, xal_xif_owner_map/5, xal_xif_other_owner/2, xal_xif_trait_collide_unit/7, xal_xif_trait_collide_check_with/7, xal_xif_trait_collide_check/5, xal_xif_trait_collide_loop/8, xal_xif_any_trait_p/3, xal_macro_names_loop/2, xal_src_macro_names/1, xal_merge_owner_map/2, xal_parse_xme_meta/1, xal_prelude_macro_owners_loop/3, xal_prelude_macro_owners/3, xal_macro_owner_map/3, xal_xif_mod_exps_of/2, xal_imap_mod_exports/4, xal_pre_mod_entries/2, xal_prelude_mod_exports_loop/2, xal_prelude_mod_exports/2, xal_sym_names_lower/2, xal_str_prepend/2, xal_import_opts/4, xal_mod_import_names/3, xal_imported_descs/3, xal_xif_dup_check/5, xal_xif_index_trigs/3, xal_xif_index_sigs/4, xal_xif_index_loop/6, xal_xif_context/3, xal_stdlib_overrides/3, xal_stdlib_overrides_bin/5, xal_xif_seed_gmap/3, xal_xif_self_names/2, xal_xif_add_idxs/3, xal_xif_add_sig/4, xal_xif_add_sig_names/4, xal_xif_trig_idxs/2, xal_xif_scan_cands/7, xal_xif_scan_meta_trigs/6, xal_xif_scan_imports/7, xal_xif_meta_items/3, xal_xif_meta_items_one/2, xal_xif_sig_items/3, xal_xif_pairs/2, xal_xif_cars/2, xal_xif_sort_fx/1, xal_xif_syms_loop/2, xal_xif_syms_str_loop/2, xal_xif_meta_trig_syms/1, xal_xif_closure_seed/5, xal_xif_closure_idxs/5, xal_xif_closure_add/5, xal_xif_meta_closure/4, xal_xif_ustd_scan/5, xal_xif_ustd_items/2, xal_xif_mods_metas/3, xal_xif_impl_names_of/3, xal_xif_impl_names_loop/3, xal_xif_impl_names/3, xal_xif_names_bin/2, xal_xif_mods_for/5, xal_xif_mark_sig_names/3, xal_xif_union_keys/2, xal_xif_meta_text_for/5, xal_xif_meta_text_refine/5, xal_xif_text_for/5, xal_xif_text_of/3, xal_xif_drop_self/3, xal_collect_global_decls_h16/3]).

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
            St = xal_stat_quiet(P),
            case (St =:= nil orelse St =:= []) of
                true -> al_vec([err, ("Source file not found or inaccessible: " ++ P)]);
                false ->
                    Sz = al_car(St),
                    Mt = al_car(al_cdr(St)),
                    Src = xal_read_input(P),
                    case (Src =:= nil orelse Src =:= []) of
                        true -> al_vec([err, ("Cannot read source file: " ++ P)]);
                        false -> xal_hash_batch_loop(al_cdr(Items), al_cons(al_vec([Idx, P, Sz, Mt, xal_hash16(Src)]), Acc))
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
    al_put(Bvec, Bi, al_cons(Item, al_at(Bvec, Bi))).

%% Partition manifest paths round-robin across nw worker buckets for parallel content hashing.
% -spec xal_split_batches_loop(xal_strlist(), integer(), integer(), list(list(xal_intstrpair()))) -> list().
xal_split_batches_loop(Paths, Idx, Nw, Bvec) ->
    Result_1 = case (Paths =:= nil orelse Paths =:= []) of
        true -> Bvec;
        false ->
            Bi = al_mod(Idx, Nw),
            xal_split_batches_loop(
                al_cdr(Paths),
                al_wrap((Idx + 1)),
                Nw,
                xal_bucket_add(Bvec, Bi, al_cons(Idx, al_car(Paths)))
            )
    end,
    al_assert(al_truthy(['xal-intstrpair']), "ensures"),
    Result_1.

%% Allocate a vector of n nil slots to hold worker job buckets.
% -spec xal_make_nil_vec_loop(integer(), list(list(xal_intstrpair()))) -> list().
xal_make_nil_vec_loop(N, Acc) ->
    Result_1 = case (N =< 0) of
        true -> al_apply(vec, Acc);
        false -> xal_make_nil_vec_loop(al_wrap((N - 1)), al_cons(nil, Acc))
    end,
    al_assert(al_truthy(['xal-intstrpair']), "ensures"),
    Result_1.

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
                {al_vec, [err, Msg]} -> al_cons(nil, Msg);
                {al_vec, [ok, Items]} -> al_cons(true, Items)
            end,
            case al_truthy(al_car(Res)) of
                true -> xal_recv_hash_batches(al_wrap((Rem - 1)), xal_insert_hash_batch(al_cdr(Res), Hmap), FirstErr);
                false ->
                    xal_recv_hash_batches(
                        al_wrap((Rem - 1)),
                        Hmap,
                        case FirstErr of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(Res) end
                    )
            end
    end.

%% Reconstruct the manifest-ordered fstats list from the index-keyed hash result map.
% -spec xal_collect_ordered_fstats(xal_idxvecmap(), integer(), integer(), xal_veclist()) -> xal_veclist().
xal_collect_ordered_fstats(Hmap, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xal_collect_ordered_fstats(Hmap, al_wrap((I + 1)), N, al_cons(maps:get(I, Hmap, nil), Acc))
    end.

%% Stat, read, and SHA-256 hash manifest source files sequentially, retaining in-memory sources up to 4 MiB total.
% !caps: (!fs-ro !try)
% -spec xal_hash_seq_fstats_srcs(xal_strlist(), integer(), xal_veclist(), any(), integer()) -> any().
xal_hash_seq_fstats_srcs(Paths, Idx, Acc, SrcMap, TotSz) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> {values, lists:reverse(Acc), SrcMap, nil};
        false ->
            P = al_car(Paths),
            St = xal_stat_quiet(P),
            case (St =:= nil orelse St =:= []) of
                true -> {values, nil, nil, ("Source file not found or inaccessible: " ++ P)};
                false ->
                    Sz = al_car(St),
                    Mt = al_car(al_cdr(St)),
                    Src = xal_read_input(P),
                    case (Src =:= nil orelse Src =:= []) of
                        true -> {values, nil, nil, ("Cannot read source file: " ++ P)};
                        false ->
                            Ntot = al_wrap((TotSz + al_len(Src))),
                            Nsmap = case ((not (SrcMap =:= nil orelse SrcMap =:= [])) andalso (Ntot =< 4194304)) of
                                true -> al_put(SrcMap, Idx, Src);
                                false -> nil
                            end,
                            xal_hash_seq_fstats_srcs(
                                al_cdr(Paths),
                                al_wrap((Idx + 1)),
                                al_cons(al_vec([Idx, P, Sz, Mt, xal_hash16(Src)]), Acc),
                                Nsmap,
                                Ntot
                            )
                    end
            end
    end.

%% Estimate source work without reading bytes; an inconclusive stat keeps the existing parallel path.
% local
% !caps: (!fs-ro !try)
% -spec xal_source_work_at_least_p(xal_strlist(), integer()) -> boolean().
xal_source_work_at_least_p(Paths, Remaining) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> nil;
        false ->
            St = xal_stat_quiet(al_car(Paths)),
            case ((St =:= nil orelse St =:= []) orelse (al_car(St) >= Remaining)) of
                true -> true;
                false -> xal_source_work_at_least_p(al_cdr(Paths), al_wrap((Remaining - al_car(St))))
            end
    end.

%% Keep low-volume sources in RAM to avoid reading and hashing them again after a plan miss.
% !caps: (!fs-ro !actors !try)
% -spec xal_hash_all_sources_with_srcs(xal_strlist(), integer()) -> any().
xal_hash_all_sources_with_srcs(Paths, Workers) ->
    N = xal_list_len(Paths),
    case ((Workers =< 1) orelse
        (N < 16) orelse
        ((N =< 64) andalso (not al_truthy(xal_source_work_at_least_p(Paths, 1048576))))) of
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
    Source = case Cached of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xal_read_matching_source(al_at(Job, 1), al_at(Job, 4))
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
                al_cons(spawn(fun() -> xal_scan_worker_loop(Parent) end), Acc)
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

%% 8b. Parallel XAO Compilation (sys-exec -> parse XAO1 -> encode XAO7 -> atomic write)
%% Return the last maxn bytes of compiler stdout/stderr for concise error diagnostics.
% -spec xal_tail_str(string(), integer()) -> string().
xal_tail_str(S, Maxn) ->
    N = al_len(S),
    case (N =< Maxn) of
        true -> S;
        false -> al_sub(S, al_wrap((N - Maxn)), N)
    end.

%% Map an XAO1 text compiler entrypoint name to its direct binary XAO7 counterpart.
% -spec xal_xao6_entry_name(string()) -> any().
xal_xao6_entry_name(Fn) ->
    case (Fn =:= "xa-compile-xao-a64") of
        true -> "xa-compile-xao7-a64";
        false -> case (Fn =:= "xa-compile-xao-air-x64") of
            true -> "xa-compile-xao7-air-x64";
            false -> case (Fn =:= "xa-compile-xao-a64-xme") of
                true -> "xa-compile-xao7-a64-xme";
                false -> case (Fn =:= "xa-compile-xao-air-x64-xme") of
                    true -> "xa-compile-xao7-air-x64-xme";
                    false -> case (Fn =:= "xa-compile-stdlib-xao-a64") of
                        true -> "xa-compile-stdlib-xao7-a64";
                        false -> case (Fn =:= "xa-compile-stdlib-xao-air-x64") of
                            true -> "xa-compile-stdlib-xao7-air-x64";
                            false -> case (Fn =:= "xa-compile-rt-xao-a64") of
                                true -> "xa-compile-rt-xao7-a64";
                                false -> case (Fn =:= "xa-compile-rt-xao-air-x64") of
                                    true -> "xa-compile-rt-xao7-air-x64";
                                    false -> case (Fn =:= "xa-compile-rt-acr-xao-air-x64") of
                                        true -> "xa-compile-rt-acr-xao7-air-x64";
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

%% Return whether a compiler argv token consumes the following argument as its value.
% local
% -spec xal_xao6_val_flag_p(string()) -> boolean().
xal_xao6_val_flag_p(A) ->
    ((A =:= "--arg") orelse
        (A =:= "--args") orelse
        (A =:= "--int-arg") orelse
        (A =:= "--file-arg") orelse
        (A =:= "--file-arg2") orelse
        (A =:= "--aln-file-arg") orelse
        (A =:= "--aln-manifest") orelse
        (A =:= "--out") orelse
        (A =:= "--out-elf") orelse
        (A =:= "--out-elf-hex") orelse
        (A =:= "--out-elf-raw") orelse
        (A =:= "--jit-aln") orelse
        (A =:= "--gc-size") orelse
        (A =:= "--gc-thresh") orelse
        (A =:= "-s") orelse
        (A =:= "--bench")).

%% Scan compiler argv tokens after argv[0] for `--call <fn>` and rewrite `<fn>` to its direct XAO7 entrypoint.
% local
% -spec xal_xao6_cmd_loop(xal_strlist(), xal_strlist()) -> xal_strlist().
xal_xao6_cmd_loop(Args, RevPfx) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false ->
            A = al_car(Args),
            Rest = al_cdr(Args),
            case (A =:= "--") of
                true -> nil;
                false -> case ((A =:= "--call") andalso (is_list(Rest) andalso Rest =/= [])) of
                    true -> X6 = xal_xao6_entry_name(al_car(Rest)),
                    case al_truthy(X6) of
                        true -> (lists:reverse(RevPfx) ++ ["--call" | al_cons(X6, al_cdr(Rest))]);
                        false -> nil
                    end;
                    false -> case (al_truthy(xal_xao6_val_flag_p(A)) andalso (is_list(Rest) andalso Rest =/= [])) of
                        true -> xal_xao6_cmd_loop(al_cdr(Rest), [al_car(Rest) | al_cons(A, RevPfx)]);
                        false -> xal_xao6_cmd_loop(Rest, al_cons(A, RevPfx))
                    end
                end
            end
    end.

%% Rewrite a compiler argv list to try the direct binary XAO7 entrypoint when available.
% -spec xal_xao6_cmd(xal_strlist()) -> xal_strlist().
xal_xao6_cmd(Cmd) ->
    case al_null((is_list(Cmd) andalso Cmd =/= [])) of
        true -> nil;
        false ->
            Tail = xal_xao6_cmd_loop(al_cdr(Cmd), nil),
            case al_truthy(Tail) of
                true -> al_cons(al_car(Cmd), Tail);
                false -> nil
            end
    end.

%% Detect an 'Unknown exported/--call function' error indicating an older compiler lacking direct XAO7 entrypoints.
% -spec xal_xao6_missing_err_p(string(), string()) -> boolean().
xal_xao6_missing_err_p(OutS, ErrS) ->
    ((string_find(ErrS, "Unknown exported function", 0) >= 0) orelse
        (string_find(OutS, "Unknown exported function", 0) >= 0) orelse
        (string_find(ErrS, "Unknown --call function", 0) >= 0) orelse
        (string_find(OutS, "Unknown --call function", 0) >= 0)).

%% Execute the compiler to emit an object file, preferring direct XAO7 with automatic fallback to XAO1.
%% `dd` lists the compiler flags passed after `--` (`--verify-ir`, `--fp-contract=fast`).
% !caps: (!io !fs !exec)
% -spec xal_compile_one_xao_exec(xal_strlist(), string(), xal_strlist()) -> any().
xal_compile_one_xao_exec(Cmd, TmpXao1, Dd) ->
    Tail = (["--raw", "--out", TmpXao1] ++ case (Dd =:= nil orelse Dd =:= []) of
    true -> nil;
    false -> al_cons("--", Dd)
end),
    X6Cmd = xal_xao6_cmd(Cmd),
    case (X6Cmd =:= nil orelse X6Cmd =:= []) of
        true -> sys_exec((Cmd ++ Tail), "");
        false ->
            R6 = sys_exec((X6Cmd ++ Tail), ""),
            Rc6 = al_car(R6),
            case (Rc6 =:= 0) of
                true -> R6;
                false -> case al_truthy(xal_xao6_missing_err_p(al_car(al_cdr(R6)), al_nth(2, R6))) of
                    true -> sys_unlink(TmpXao1),
                    sys_exec((Cmd ++ Tail), "");
                    false -> R6
                end
            end
    end.

%% Invoke the compiler into a temp file, convert XAO1 to XAO7 if needed, and atomically write an HMAC-signed .xao2.
% !caps: (!io !fs !exec)
% -spec xal_compile_one_xao_nt(xal_strlist(), string(), string(), string(), string(), string(), string()) -> any().
xal_compile_one_xao_nt(Cmd, OutXao2, Label, CacheDir, Tag, Key, Ts) ->
    xal_compile_one_xao_mode(Cmd, OutXao2, Label, CacheDir, Tag, Key, Ts, nil).

%% Compile and authenticate a cache object under the job's explicit compiler flags `dd` (passed after `--`).
% local
% !caps: (!io !fs !exec)
% -spec xal_compile_one_xao_mode(xal_strlist(), string(), string(), string(), string(), string(), string(), xal_strlist()) -> any().
xal_compile_one_xao_mode(Cmd, OutXao2, Label, CacheDir, Tag, Key, Ts, Dd) ->
    TmpXao1 = xal_path_join(CacheDir, (".tmp_x1_" ++ Tag ++ "_" ++ Ts ++ ".xao")),
    Res = xal_compile_one_xao_exec(Cmd, TmpXao1, Dd),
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
                    case (((al_len(Raw) >= 92) andalso al_truthy(string_eq_at(Raw, 0, "XAO7"))) orelse
                        al_truthy(xal_t18c_xao8_p(Raw))) of
                        true ->
                            xal_decode_xao2(Raw),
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
                        xal_xme_call_fn("xa-xao-iface-with", SrcPath),
                        "--aln-file-arg",
                        SrcTmp,
                        "--aln-file-arg",
                        ItmTmp,
                        "--raw",
                        "--out",
                        OutTmp
                    ];
                false ->
                    [
                        Comp,
                        "--call",
                        xal_xme_call_fn("xa-xao-iface", SrcPath),
                        "--aln-file-arg",
                        SrcTmp,
                        "--raw",
                        "--out",
                        OutTmp
                    ]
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
                            {values, _Rec, Perr} = xal_xif_parse(Txt),
                            case al_truthy(Perr) of
                                true -> ("Compiler produced malformed interface for " ++ OrigPath ++ ": " ++ Perr);
                                false -> case al_truthy(xal_atomic_write_auth_ts(al_at(Job, 7), Txt, Out, 420, ("xif" ++ al_str(Idx)), Ts)) of
                                    true -> nil;
                                    false -> ("Failed writing interface for " ++ OrigPath)
                                end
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
                    "xa-xao-expand-unit-xme",
                    "--aln-file-arg",
                    SrcTmp,
                    "--aln-file-arg",
                    PreTmp,
                    "--arg",
                    al_str(Idx),
                    "--raw",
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
                            case (al_null(xal_parse_xme_meta(Txt)) orelse (not (al_at(al_try_parse_lisp(Txt), 0) =:= ok))) of
                                true -> ("Compiler produced malformed macro expansion for " ++ SrcPath);
                                false -> case al_truthy(xal_atomic_write_auth_ts(Secret, Txt, Out, 420, ("xme" ++ al_str(Idx)), Ts)) of
                                    true -> nil;
                                    false -> ("Failed writing macro expansion for " ++ SrcPath)
                                end
                            end
                    end
            end
        end
    end.

%% Encode verification and float contraction in the compiler build mode used by both cache keys and worker jobs; the
%% `+fp-contract=fast` suffix mirrors the compiler's xa-xao-fp-contract-key and is absent for the default (off).
% -spec xal_compiler_build_mode(string(), boolean(), string()) -> string().
xal_compiler_build_mode(TcMode, VerifyIr, Fpc) ->
    M = case al_truthy(VerifyIr) of
        true -> (TcMode ++ "+verify-ir");
        false -> TcMode
    end,
    case (Fpc =:= "fast") of
        true -> (M ++ "+fp-contract=fast");
        false -> M
    end.

%% Append `+a64-lse` or `+no-a64-lse` onto a compiler build mode when an AArch64 LSE override is active.
% -spec xal_compiler_build_mode_lse(string(), string()) -> string().
xal_compiler_build_mode_lse(Mode, Lse) ->
    case (Lse =:= "on") of
        true -> (Mode ++ "+a64-lse");
        false -> case (Lse =:= "off") of
            true -> (Mode ++ "+no-a64-lse");
            false -> Mode
        end
    end.

%% Append `+a64-dotprod` or `+no-a64-dotprod` onto a compiler build mode when an AArch64 dotprod override is active.
% -spec xal_compiler_build_mode_dp(string(), string()) -> string().
xal_compiler_build_mode_dp(Mode, Dp) ->
    case (Dp =:= "on") of
        true -> (Mode ++ "+a64-dotprod");
        false -> case (Dp =:= "off") of
            true -> (Mode ++ "+no-a64-dotprod");
            false -> Mode
        end
    end.

%% Detect the verification suffix in an internally constructed compiler build mode.
% -spec xal_verify_ir_mode_p(string()) -> boolean().
xal_verify_ir_mode_p(Mode) ->
    (string_find(Mode, "+verify-ir", 0) >= 0).

%% Recover the typecheck mode (the text before the first `+` suffix) from an internally constructed build mode.
% local
% -spec xal_build_tc_mode(string()) -> string().
xal_build_tc_mode(Mode) ->
    I = string_find(Mode, "+", 0),
    case (I < 0) of
        true -> Mode;
        false -> al_sub(Mode, 0, I)
    end.

%% Compiler flags after `--` that a user-unit or stdlib job of build mode `mode` forwards (`--verify-ir`, `--fp-contract=fast`, `-O2`, `--acr`/`--acr-coop`).
% local
% -spec xal_build_dd_flags(string()) -> xal_strlist().
xal_build_dd_flags(Mode) ->
    xal_build_dd_flags_ext(Mode).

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
            Bmode = al_vec_get_or(Job, 8, nil),
            Dd = case is_list(Bmode) of
                true -> xal_build_dd_flags_ext(Bmode);
                false -> case al_truthy(Bmode) of
                    true -> ["--verify-ir"];
                    false -> nil
                end
            end,
            xal_compile_one_xao_mode(
                [Comp, "--call", CallFn],
                OutXao2,
                Label,
                Cdir,
                Label,
                al_at(Job, 7),
                Ts,
                Dd
            );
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
            Mode = al_vec_get_or(Meta, 7, ""),
            TcMode = xal_build_tc_mode(Mode),
            CallFn_1 = xal_xme_call_fn(
                case ((ModeTag =:= true) orelse (ModeTag =:= "aarch64-linux")) of
                    true -> "xa-compile-xao-a64";
                    false -> "xa-compile-xao-air-x64"
                end,
                SrcPath
            ),
            Source = xal_read_matching_source_notry(SrcPath, al_at(Meta, 4)),
            Tag = ("u" ++ al_str(Idx)),
            Suffix = (Tag ++ "_" ++ Ts ++ "_" ++ ObjId ++ Stem ++ ".aln"),
            ExtTmp = xal_path_join(Cdir_1, (".tmp_ext_" ++ Suffix)),
            SrcTmp = xal_path_join(Cdir_1, (".tmp_source_" ++ Suffix)),
            TcArgv = case (TcMode =:= "strict") of
                true -> [
                    Comp,
                    "--call",
                    CallFn_1,
                    "--strict-types",
                    "--aln-file-arg",
                    SrcTmp,
                    "--arg",
                    ObjId,
                    "--aln-file-arg",
                    ExtTmp
                ];
                false -> case (TcMode =:= "notc") of
                    true -> [
                        Comp,
                        "--call",
                        CallFn_1,
                        "--no-typecheck",
                        "--aln-file-arg",
                        SrcTmp,
                        "--arg",
                        ObjId,
                        "--aln-file-arg",
                        ExtTmp
                    ];
                    false -> [Comp, "--call", CallFn_1, "--aln-file-arg", SrcTmp, "--arg", ObjId, "--aln-file-arg", ExtTmp]
                end
            end,
            case (Source =:= nil orelse Source =:= []) of
                true -> ("Source changed during XAO build: " ++ OrigPath);
                false ->
                    bytes_write_file(ExtB, ExtTmp, 420),
                    bytes_write_file(Source, SrcTmp, 420),
                    Err = xal_compile_one_xao_mode(
                        TcArgv,
                        OutXao2,
                        (Stem ++ " (" ++ OrigPath ++ ")"),
                        Cdir_1,
                        Tag,
                        al_at(Job, 7),
                        Ts,
                        xal_build_dd_flags(Mode)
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
            false -> case (Kind =:= upre) of
                true -> xal_cleanup_upre_tmps(Job, Ts);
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
        end
    end.

%% Dispatch a tagged compile job ('iface, 'mexp, 'upre, 'base, or 'user) without !try.
% !caps: (!io !fs !exec)
% -spec xal_exec_compile_job_nt(list(), string()) -> any().
xal_exec_compile_job_nt(Job, Ts) ->
    case (al_at(Job, 0) =:= iface) of
        true -> xal_exec_iface_job_nt(Job, Ts);
        false -> case (al_at(Job, 0) =:= mexp) of
            true -> xal_exec_mexp_job_nt(Job, Ts);
            false -> case (al_at(Job, 0) =:= upre) of
                true -> xal_exec_upre_job_nt(Job, Ts);
                false -> xal_exec_compile_job_xao_nt(Job, Ts)
            end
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
                {al_vec, [err, Wpid, Err]} -> al_cons(Wpid, Err);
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
                al_cons(spawn(fun() -> xal_comp_worker_loop(Parent) end), Acc)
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
                true -> xal_decode_xao2_safe(Raw);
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
                        al_cons(Obj, Acc)
                    )
            end
    end.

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

%% Single source of truth for the .xao2 cache format version; bump whenever cached object metadata changes
%% meaning (CAP_CHECKED bit 9 !ffi and bit 16 did), so every pre-existing cached object and plan misses instead of being reused.
% -spec xal_cache_format_ver() -> string().
xal_cache_format_ver() ->
    "private-xao-v9".

%% Derive the compiler coherence key by SHA-256 hashing the format tag, target, and SHA-256 of compiler binary bytes (zero 16 MiB copy).
% -spec xal_compiler_cache_key(string(), string()) -> string().
xal_compiler_cache_key(Target, CompBytes) ->
    xal_hash16_multi([xal_cache_format_ver(), Target, sha256(CompBytes)]).

%% Derive the compiler coherence key with optional typecheck mode isolation (`""`, `"strict"`, `"notc"`).
% -spec xal_compiler_cache_key_tc(string(), string(), string()) -> string().
xal_compiler_cache_key_tc(Target, TcMode, CompBytes) ->
    case ((TcMode =:= nil orelse TcMode =:= []) orelse (TcMode =:= "")) of
        true -> xal_compiler_cache_key(Target, CompBytes);
        false -> xal_hash16_multi([xal_cache_format_ver(), Target, ("tc:" ++ TcMode), sha256(CompBytes)])
    end.

%% Accumulate (path, src-hash16) pairs from fstats into a multi-part manifest content hash.
% -spec xal_manifest_key_loop(xal_veclist(), xal_strlist()) -> string().
xal_manifest_key_loop(Fstats, Acc) ->
    case (Fstats =:= nil orelse Fstats =:= []) of
        true -> xal_hash16_multi(lists:reverse(Acc));
        false ->
            Fs = al_car(Fstats),
            xal_manifest_key_loop(al_cdr(Fstats), [al_at(Fs, 4) | al_cons(al_at(Fs, 1), Acc)])
    end.

%% Compute the XPL2 manifest-level cache key over the scanner version, compiler key, and every source path and content hash.
% -spec xal_manifest_key(string(), xal_veclist()) -> string().
xal_manifest_key(CompKey, Fstats) ->
    xal_manifest_key_loop(Fstats, ["xpl2", xal_sig_scanner_ver(), CompKey]).

%% Binary Plan Cache (_plan_v2.bin, magic "XPL2")
%% Pack a list of strings as u32-length-prefixed binary records for the XPL2 plan file.
% -spec xal_pack_str_list(xal_strlist(), xal_strlist()) -> string().
xal_pack_str_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            S = al_car(Xs),
            xal_pack_str_list(al_cdr(Xs), [S | al_cons(bytes_u32(al_len(S)), Acc)])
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

%% Compare a segment by length and bytes so validation never copies the path.
% local
% -spec xal_bad_plan_segment_p(string(), integer(), integer()) -> boolean().
xal_bad_plan_segment_p(S, Start, End) ->
    Width = al_wrap((End - Start)),
    ((Width =:= 0) orelse
        ((Width =< 2) andalso
            (al_at(S, Start) =:= 46) andalso
            ((Width =:= 1) orelse (al_at(S, al_wrap((Start + 1))) =:= 46)))).

%% Reject empty, '.', or '..' path segments by jumping from separator to separator.
% local
% -spec xal_bad_rel_segs_p(string(), integer(), integer()) -> boolean().
xal_bad_rel_segs_p(S, N, Start) ->
    Slash = bytes_find_byte(S, Start, 47),
    case (Slash < 0) of
        true -> xal_bad_plan_segment_p(S, Start, N);
        false ->
            case xal_bad_plan_segment_p(S, Start, Slash) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xal_bad_rel_segs_p(S, N, al_wrap((Slash + 1)))
            end
    end.

%% Validate plan paths without building a prefix or copying the basename out of the packed path.
% local
% -spec xal_valid_plan_path_p(string(), string()) -> boolean().
xal_valid_plan_path_p(P, CacheDir) ->
    Pn = al_len(P),
    Cn = al_len(CacheDir),
    case ((Pn =:= 0) orelse (bytes_find_byte(P, 0, 0) >= 0)) of
        true -> nil;
        false -> case ((Cn =:= 0) orelse (CacheDir =:= ".")) of
            true -> (not al_truthy(xal_bad_rel_segs_p(P, Pn, 0)));
            false -> Start = case (al_at(CacheDir, al_wrap((Cn - 1))) =:= 47) of
                true -> Cn;
                false -> al_wrap((Cn + 1))
            end,
            case (Start < Pn) of
                true ->
                    case al_truthy(string_eq_at(P, 0, CacheDir)) of
                        true ->
                            ((al_at(P, al_wrap((Start - 1))) =:= 47) andalso
                                (bytes_find_byte(P, Start, 47) < 0) andalso
                                (not al_truthy(xal_bad_plan_segment_p(P, Start, Pn))));
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Decode and validate each object path, rejecting plans copied outside their original cache directory.
%% Stat only while estimating parallel work; the authenticated reader handles absence on either path.
% local
% !caps: (!fs-ro !try)
% -spec xal_dec_plan_paths(string(), integer(), integer(), integer(), string(), xal_strlist(), integer()) -> any().
xal_dec_plan_paths(Buf, Pos, N, Rem, CacheDir, Acc, BytesLeft) ->
    case (Rem =< 0) of
        true -> case (Pos =:= N) of
            true -> {values, lists:reverse(Acc), true, (BytesLeft =:= 0)};
            false -> {values, nil, nil, nil}
        end;
        false -> case (Pos >= N) of
            true -> {values, nil, nil, nil};
            false -> {values, P, Np} = xal_read_str_at(Buf, Pos),
            case (not al_truthy(xal_valid_plan_path_p(P, CacheDir))) of
                true -> {values, nil, nil, nil};
                false -> case (BytesLeft =:= 0) of
                    true -> xal_dec_plan_paths(Buf, Np, N, al_wrap((Rem - 1)), CacheDir, al_cons(P, Acc), 0);
                    false -> St = xal_stat_quiet(P),
                    case (St =:= nil orelse St =:= []) of
                        true -> {values, nil, nil, nil};
                        false ->
                            Size = al_car(St),
                            Left = case (Size >= BytesLeft) of
                                true -> 0;
                                false -> al_wrap((BytesLeft - Size))
                            end,
                            xal_dec_plan_paths(Buf, Np, N, al_wrap((Rem - 1)), CacheDir, al_cons(P, Acc), Left)
                    end
                end
            end
        end
    end.

%% Validate an authenticated _plan_v2.bin header and decode its object paths: (values ok inc-std paths parallel-work).
%% A manifest-key mismatch or rejected path is a quiet miss (ok nil); a malformed header or count raises an error.
% local
% !caps: (!fs-ro !try)
% -spec xal_plan_paths(string(), string(), string(), integer()) -> any().
xal_plan_paths(Buf, Mkey, CacheDir, Workers) ->
    case (al_len(Buf) < 76) of
        true -> error("Truncated _plan_v2.bin header");
        false -> case (not al_truthy(string_eq_at(Buf, 0, "XPL2"))) of
            true -> error("Invalid _plan_v2.bin header");
            false -> case (not al_truthy(string_eq_at(Buf, 4, Mkey))) of
                true -> {values, nil, nil, nil, nil};
                false -> IncStd = (not (xal_read_u32_at(Buf, 68) =:= 0)),
                Cnt = xal_read_u32_at(Buf, 72),
                case ((Cnt < 0) orelse (Cnt > 1000000)) of
                    true -> error("Invalid _plan_v2.bin entry count");
                    false ->
                        {values, Paths, Ok, ParallelWork} = xal_dec_plan_paths(
                            Buf,
                            76,
                            al_len(Buf),
                            Cnt,
                            CacheDir,
                            nil,
                            case ((Workers > 1) andalso (Cnt >= 16)) of
                                true -> 4194304;
                                false -> 0
                            end
                        ),
                        {values, Ok, IncStd, Paths, ParallelWork}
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
        false ->
            {values, Ok, IncStd, Paths, ParallelWork} = xal_plan_paths(Buf, Mkey, CacheDir, Workers),
            case (not al_truthy(Ok)) of
                true -> {values, nil, nil, nil, nil};
                false ->
                    {values, Raws, Authentic} = xal_read_plan_objects_par(Key, Paths, Workers, ParallelWork),
                    case al_truthy(Authentic) of
                        true -> {values, true, IncStd, Paths, Raws};
                        false -> {values, nil, nil, nil, nil}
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
        false ->
            {values, Ok, IncStd, Paths, _ParallelWork} = xal_plan_paths(Buf, Mkey, CacheDir, 1),
            case (not al_truthy(Ok)) of
                true -> {values, nil, nil, nil, nil};
                false ->
                    {values, Raws, Authentic} = xal_read_plan_objects(Key, Paths, nil),
                    case al_truthy(Authentic) of
                        true -> {values, true, IncStd, Paths, Raws};
                        false -> {values, nil, nil, nil, nil}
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
            SigH16 = xal_sig_entry_hash(H16),
            Ent = maps:get(OrigP, SigCache, nil),
            case (al_truthy(Ent) andalso
                (al_at(Ent, 0) =:= Sz) andalso
                (al_at(Ent, 1) =:= Mt) andalso
                (al_at(Ent, 2) =:= SigH16)) of
                true ->
                    xal_prep_sources(
                        al_cdr(OrigPaths),
                        al_cdr(Fstats),
                        SigCache,
                        al_cons(H16, HashesRev),
                        al_cons(Sz, SizesRev),
                        al_put(HitsMap, Idx, Ent),
                        MissesRev
                    );
                false ->
                    xal_prep_sources(
                        al_cdr(OrigPaths),
                        al_cdr(Fstats),
                        SigCache,
                        al_cons(H16, HashesRev),
                        al_cons(Sz, SizesRev),
                        HitsMap,
                        al_cons(al_vec([Idx, ReadP, Sz, Mt, H16, OrigP]), MissesRev)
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
            Sum = case H of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    maps:get(Idx, MissMap, nil)
            end,
            Ncache = case al_truthy(H) of
                true -> SigCache;
                false -> al_put(SigCache, P, Sum)
            end,
            Nhstd = case HasStd of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> al_at(Sum, 3) end,
            xal_merge_summaries(
                al_cdr(Paths),
                al_wrap((Idx + 1)),
                HitMap,
                MissMap,
                Ncache,
                al_cons(Sum, SumsRev),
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
                xal_t18c_del_bor(
                    case maps:is_key(Nm, Cmap) of
                        true -> maps:remove(Nm, Cmap);
                        false -> Cmap
                    end,
                    Nm
                )
            )
    end.

%% Fold every unit's packed public definitions, !unique masks, and capability masks into the global signature maps. A
%% unit's Wave-T18 borrow masks ride in the capability map under the reserved `" ?b <name>"` keys (no symbol starts
%% with a space), so the extern channel needs no fourth map.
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
            _Th1 = case (al_len(Cpbin) =:= 0) of
                true -> Cm1;
                false -> xal_unpack_u64_map_loop(Cpbin, 0, al_len(Cpbin), Cm1)
            end,
            _Th2 = xal_t18c_merge_bor(xal_t18c_sum_bor(Sum), _Th1),
            xal_merge_all_sigs_loop(al_cdr(Sums), Gm1, Um2, _Th2)
    end.

%% Build the merged cross-unit global arity, uniqueness, and capability maps from all unit summaries.
% -spec xal_merge_all_sigs(xal_veclist(), xal_intmap(), xal_intmap(), xal_intmap()) -> any().
xal_merge_all_sigs(Sums, Gmap, Umap, Cmap) ->
    xal_merge_all_sigs_loop(Sums, Gmap, Umap, Cmap).

%% Encode an extern signature entry as arity, (arity . umask), (arity umask . cmask) or, with a Wave-T18 borrow mask,
%% (arity umask cmask . bmask) depending on nonzero masks.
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
    Bm = xal_t18c_bor_of(Cmap, Sym),
    case (Bm > 0) of
        true -> [Ar | [Um | al_cons(Cm, Bm)]];
        false -> case (Cm > 0) of
            true -> [Ar | al_cons(Um, Cm)];
            false -> case (Um > 0) of
                true -> al_cons(Ar, Um);
                false -> Ar
            end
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
                        al_cons(al_cons(Sym, xal_ext_sig_val(Sym, V, Umap, Cmap)), Acc)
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

%% Index '<module>/<fn>' global definitions by module prefix (supporting hierarchical modules a/b/fn) for fast import extern expansion.
% -spec xal_build_mod_sig_map_loop(xal_strlist(), xal_intmap(), xal_intmap(), xal_intmap(), #{string() => list(xal_stranypair())}) -> #{string() => list(xal_stranypair())}.
xal_build_mod_sig_map_loop(Keys, Gmap, Umap, Cmap, Msm) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Msm;
        false ->
            K = al_car(Keys),
            Sl = xal_xif_last_slash(K, 0, al_len(K), -1),
            case (Sl =< 0) of
                true -> xal_build_mod_sig_map_loop(al_cdr(Keys), Gmap, Umap, Cmap, Msm);
                false ->
                    Mname = al_sub(K, 0, Sl),
                    Ent = al_cons(K, xal_ext_sig_val(K, al_map_get_or(Gmap, K, 0), Umap, Cmap)),
                    Cur = al_map_get_or(Msm, Mname, nil),
                    xal_build_mod_sig_map_loop(al_cdr(Keys), Gmap, Umap, Cmap, al_put(Msm, Mname, al_cons(Ent, Cur)))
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
            xal_map_to_alist(al_cdr(Keys), Mp, al_cons(al_cons(Key, maps:get(Key, Mp, nil)), Acc))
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
                    false -> {values, lists:reverse(al_cons(U, Acc)), nil}
                end;
            false -> {values, lists:reverse(Acc), nil}
        end;
        false -> case (al_at(S, I) =:= 32) of
            true -> case (Start < I) of
                true ->
                    U_1 = xal_unesc_slice(S, Start, I),
                    case (U_1 =:= nil orelse U_1 =:= []) of
                        true -> {values, nil, "Malformed interface trigger line"};
                        false -> xal_xif_split_sp(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons(U_1, Acc))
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
        true -> bytes_concat(lists:reverse(al_cons(al_sub(S, Start, B), Acc)));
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
                                [Rep | al_cons(al_sub(S, Start, I), Acc)]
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

%% Check that xs is a proper list of non-empty strings (for validating __xa_mod_meta export/nullary/macro lists).
% -spec xal_xif_str_list_p(any()) -> boolean().
xal_xif_str_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso is_list(al_car(Xs)) andalso (al_len(al_car(Xs)) > 0)) of
            true -> xal_xif_str_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Check that xs is a proper list of (non-empty-string . non-neg-int) pairs (for validating __xa_mod_meta type lists).
% -spec xal_xif_typ_list_p(any()) -> boolean().
xal_xif_typ_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> E = al_car(Xs),
            case ((is_list(E) andalso E =/= []) andalso
                is_list(al_car(E)) andalso
                (al_len(al_car(E)) > 0) andalso
                is_number(al_cdr(E)) andalso
                (al_cdr(E) >= 0)) of
                true -> xal_xif_typ_list_p(al_cdr(Xs));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Check the parameter list of one Wave-T9C trait method: `(("<param>" <type>) ...)`, never dotted pairs, so a
%% record stays readable by the one reader every tool shares.
% -spec xal_xif_trait_params_p(any()) -> boolean().
xal_xif_trait_params_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case (is_list(Ps) andalso Ps =/= []) of
            true -> P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso
                al_truthy(xal_xif_proper_list_p(P)) andalso
                (xal_list_len(P) =:= 2) andalso
                is_list(al_car(P)) andalso
                (al_len(al_car(P)) > 0)) of
                true -> xal_xif_trait_params_p(al_cdr(Ps));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Check the optional contract slot of a trait method: a non-empty proper list of `(requires e ...)` /
%% `(ensures e ...)` / `(decreases e ...)` clauses, mirroring the compiler's `xa-tr-valid-ctrs-p`.
% -spec xal_xif_trait_ctrs_p(any()) -> boolean().
xal_xif_trait_ctrs_p(Cs) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> true;
        false -> case (is_list(Cs) andalso Cs =/= []) of
            true -> C = al_car(Cs),
            case ((is_list(C) andalso C =/= []) andalso
                al_truthy(xal_xif_proper_list_p(C)) andalso
                is_atom(al_car(C)) andalso
                (not al_null(al_car(C))) andalso
                al_pairp(al_cdr(C)) andalso
                al_truthy(begin
                    H = string:lowercase(al_str(al_car(C))),
                    ((H =:= "requires") orelse (H =:= "ensures") orelse (H =:= "decreases"))
                end)) of
                true -> xal_xif_trait_ctrs_p(al_cdr(Cs));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Check the method list of a __xa_trait_meta record: each entry is
%% `("<Method>" (("<param>" <type>) ...) <ret> ("<eff>" ...) [((requires ...) (ensures ...) ...)] [<default-p>])`
%% with a declared return type; the fifth slot carries the method's contracts to impls in sibling units and the
%% optional Wave-T11 sixth slot marks a method the trait declares a default body for.
% -spec xal_xif_trait_methods_p(any()) -> boolean().
xal_xif_trait_methods_p(Ms) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> true;
        false -> case (is_list(Ms) andalso Ms =/= []) of
            true -> M = al_car(Ms),
            case ((is_list(M) andalso M =/= []) andalso
                al_truthy(xal_xif_proper_list_p(M)) andalso
                al_truthy(xal_xif_trait_method_shape_p(M)) andalso
                is_list(al_nth(0, M)) andalso
                (al_len(al_nth(0, M)) > 0) andalso
                al_truthy(xal_xif_trait_params_p(al_nth(1, M))) andalso
                (not al_null(al_nth(2, M))) andalso
                al_truthy(xal_xif_str_list_p(al_nth(3, M)))) of
                true -> xal_xif_trait_methods_p(al_cdr(Ms));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Check the slot count and optional tail slots of one trait method entry: 4 bare slots, a 5th carrying the
%% method's contract clauses, or a Wave-T11 6th marking a method the trait declares a default body for (whose
%% contract slot may be empty).
% -spec xal_xif_trait_method_shape_p(any()) -> boolean().
xal_xif_trait_method_shape_p(M) ->
    N = xal_list_len(M),
    case (N =:= 4) of
        true -> true;
        false -> case (N =:= 5) of
            true -> case al_pairp(al_nth(4, M)) of true -> xal_xif_trait_ctrs_p(al_nth(4, M)); false -> nil end;
            false -> case (N =:= 6) of
                true -> case (al_null(al_nth(4, M)) orelse
                    (al_pairp(al_nth(4, M)) andalso al_truthy(xal_xif_trait_ctrs_p(al_nth(4, M))))) of
                    true ->
                        (al_null(al_nth(5, M)) orelse (al_nth(5, M) =:= true));
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Check the optional Wave-T11 supertrait slot of a __xa_trait_meta record: a proper list of non-empty lowercased
%% trait names, so `(trait (Ord a) :super (Eq a) ...)` publishes the supertraits an impl of `Ord` also owes.
% -spec xal_xif_trait_supers_p(any()) -> boolean().
xal_xif_trait_supers_p(Ss) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false -> case (is_list(Ss) andalso Ss =/= []) of
            true -> case (is_list(al_car(Ss)) andalso (al_len(al_car(Ss)) > 0)) of
                true -> xal_xif_trait_supers_p(al_cdr(Ss));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Check the optional Wave-T11 constraint slot of a __xa_impl_meta record: a proper list of
%% `("<tparam>" "<trait>" ...)` entries, the obligations a parameterized `(impl ((a Ord)) (Ord (list a)) ...)`
%% places on its type arguments.
% -spec xal_xif_impl_constraints_p(any()) -> boolean().
xal_xif_impl_constraints_p(Cs) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> true;
        false -> case (is_list(Cs) andalso Cs =/= []) of
            true -> C = al_car(Cs),
            case ((is_list(C) andalso C =/= []) andalso
                al_truthy(xal_xif_proper_list_p(C)) andalso
                (xal_list_len(C) >= 2) andalso
                al_truthy(xal_xif_str_list_p(C))) of
                true -> xal_xif_impl_constraints_p(al_cdr(Cs));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Check the method list of a __xa_impl_meta record: each entry is `("<method>" "<mangled>")`, pairing a trait
%% method with the impl helper name the shared mangling contract gives it.
% -spec xal_xif_impl_methods_p(any()) -> boolean().
xal_xif_impl_methods_p(Ms) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> true;
        false -> case (is_list(Ms) andalso Ms =/= []) of
            true -> M = al_car(Ms),
            case ((is_list(M) andalso M =/= []) andalso
                al_truthy(xal_xif_proper_list_p(M)) andalso
                (xal_list_len(M) =:= 2) andalso
                is_list(al_nth(0, M)) andalso
                (al_len(al_nth(0, M)) > 0) andalso
                is_list(al_nth(1, M)) andalso
                (al_len(al_nth(1, M)) > 0)) of
                true -> xal_xif_impl_methods_p(al_cdr(Ms));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Validate that an unescaped XIF1 'M' payload parses as one well-formed __xa_struct_meta, __xa_data_meta, __xa_data_base, __xa_type_meta, __xa_mod_meta,
%% Wave-T9C trait/impl, or Wave-T14 __xa_tgen_meta (`xal-tgen-valid-p`) / __xa_tgen_none / __xa_tgen_retry form.
%% A __xa_type_meta record must carry its type-parameter list (effect parameters included, as "!e") in slot
%% 3 with exactly `arity` entries, so a record with tparams and target swapped is rejected here rather than
%% reaching the compiler's own interface validation.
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
                                        case al_truthy(xal_xif_proper_list_p(F)) of
                                            true ->
                                                case is_atom(al_car(F)) of
                                                    true ->
                                                        begin
                                                            H = string:lowercase(al_str(al_car(F))),
                                                            case (H =:= "__xa_struct_meta") of
                                                                true -> case (xal_list_len(F) >= 4) of
                                                                    true ->
                                                                        case is_list(al_nth(1, F)) of
                                                                            true ->
                                                                                case (al_len(al_nth(1, F)) > 0) of
                                                                                    true ->
                                                                                        case is_number(al_nth(2, F)) of
                                                                                            true ->
                                                                                                case (not is_float(al_nth(2, F))) of
                                                                                                    true ->
                                                                                                        case (al_nth(2, F) >= 0) of true -> xal_xif_proper_list_p(al_nth(3, F)); false -> nil end;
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
                                                                false -> case (H =:= "__xa_data_meta") of
                                                                    true -> case (xal_list_len(F) >= 4) of
                                                                        true ->
                                                                            case is_list(al_nth(1, F)) of
                                                                                true ->
                                                                                    case (al_len(al_nth(1, F)) > 0) of
                                                                                        true ->
                                                                                            case is_number(al_nth(2, F)) of
                                                                                                true ->
                                                                                                    case (not is_float(al_nth(2, F))) of
                                                                                                        true ->
                                                                                                            xal_xif_proper_list_p(al_nth(3, F));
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
                                                                    false -> case (H =:= "__xa_data_base") of
                                                                        true -> ((xal_list_len(F) =:= 3) andalso
                                                                            is_list(al_nth(1, F)) andalso
                                                                            (al_len(al_nth(1, F)) > 0) andalso
                                                                            is_number(al_nth(2, F)) andalso
                                                                            (not is_float(al_nth(2, F))) andalso
                                                                            (al_nth(2, F) >= 1000) andalso
                                                                            (al_nth(2, F) < 6401000) andalso
                                                                            (al_mod(al_wrap((al_nth(2, F) - 1000)), 64) =:= 0));
                                                                        false -> case (H =:= "__xa_type_meta") of
                                                                            true -> case ((xal_list_len(F) =:= 5) orelse
                                                                                ((xal_list_len(F) =:= 6) andalso
                                                                                    ((al_nth(5, F) =:= true) orelse al_truthy(xal_xif_ref_mark_p(al_nth(5, F)))))) of
                                                                                true ->
                                                                                    case is_list(al_nth(1, F)) of
                                                                                        true ->
                                                                                            case (al_len(al_nth(1, F)) > 0) of
                                                                                                true ->
                                                                                                    case is_number(al_nth(2, F)) of
                                                                                                        true ->
                                                                                                            case (not is_float(al_nth(2, F))) of
                                                                                                                true ->
                                                                                                                    case (al_nth(2, F) >= 0) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xal_xif_str_list_p(al_nth(3, F))) of
                                                                                                                                true ->
                                                                                                                                    (xal_list_len(al_nth(3, F)) =:= al_nth(2, F));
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
                                                                            false -> case (H =:= "__xa_trait_meta") of
                                                                                true -> case (xal_list_len(F) >= 5) of
                                                                                    true ->
                                                                                        case (xal_list_len(F) =< 6) of
                                                                                            true ->
                                                                                                case is_list(al_nth(1, F)) of
                                                                                                    true ->
                                                                                                        case (al_len(al_nth(1, F)) > 0) of
                                                                                                            true ->
                                                                                                                case is_list(al_nth(2, F)) of
                                                                                                                    true ->
                                                                                                                        case (al_len(al_nth(2, F)) > 0) of
                                                                                                                            true ->
                                                                                                                                case is_list(al_nth(3, F)) of
                                                                                                                                    true ->
                                                                                                                                        case (al_len(al_nth(3, F)) > 0) of
                                                                                                                                            true ->
                                                                                                                                                case al_truthy(xal_xif_proper_list_p(al_nth(4, F))) of
                                                                                                                                                    true ->
                                                                                                                                                        case al_pairp(al_nth(4, F)) of
                                                                                                                                                            true ->
                                                                                                                                                                case al_truthy(xal_xif_trait_methods_p(al_nth(4, F))) of
                                                                                                                                                                    true ->
                                                                                                                                                                        case (xal_list_len(F) =:= 5) of
                                                                                                                                                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                                                                                                            _ ->
                                                                                                                                                                                case al_truthy(xal_xif_proper_list_p(al_nth(5, F))) of
                                                                                                                                                                                    true ->
                                                                                                                                                                                        xal_xif_trait_supers_p(al_nth(5, F));
                                                                                                                                                                                    false -> nil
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
                                                                                false -> case (H =:= "__xa_impl_meta") of
                                                                                    true -> case (xal_list_len(F) >= 4) of
                                                                                        true ->
                                                                                            case (xal_list_len(F) =< 5) of
                                                                                                true ->
                                                                                                    case is_list(al_nth(1, F)) of
                                                                                                        true ->
                                                                                                            case (al_len(al_nth(1, F)) > 0) of
                                                                                                                true ->
                                                                                                                    case is_list(al_nth(2, F)) of
                                                                                                                        true ->
                                                                                                                            case (al_len(al_nth(2, F)) > 0) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xal_xif_proper_list_p(al_nth(3, F))) of
                                                                                                                                        true ->
                                                                                                                                            case al_pairp(al_nth(3, F)) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xal_xif_impl_methods_p(al_nth(3, F))) of
                                                                                                                                                        true ->
                                                                                                                                                            case (xal_list_len(F) =:= 4) of
                                                                                                                                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                                                                                                                                _ ->
                                                                                                                                                                    case al_truthy(xal_xif_proper_list_p(al_nth(4, F))) of
                                                                                                                                                                        true ->
                                                                                                                                                                            xal_xif_impl_constraints_p(al_nth(4, F));
                                                                                                                                                                        false -> nil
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
                                                                                                                    end;
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                    false -> case (H =:= "__xa_tgen_meta") of
                                                                                        true -> case al_truthy(string_eq_at(M, 0, "(__xa_tgen_meta ")) of
                                                                                            true ->
                                                                                                xal_tgen_valid_p(F);
                                                                                            false -> nil
                                                                                        end;
                                                                                        false -> case (H =:= "__xa_tgen_retry") of
                                                                                            true -> ((M =:= "(__xa_tgen_retry)") andalso (xal_list_len(F) =:= 1));
                                                                                            false -> case (H =:= "__xa_tgen_none") of
                                                                                                true -> case al_truthy(string_eq_at(M, 0, "(__xa_tgen_none ")) of
                                                                                                    true ->
                                                                                                        case (xal_list_len(F) =:= 3) of
                                                                                                            true ->
                                                                                                                case al_truthy(xal_tgen_name_p(al_nth(1, F))) of
                                                                                                                    true ->
                                                                                                                        (is_list(al_nth(2, F)) andalso (al_len(al_nth(2, F)) > 0));
                                                                                                                    false -> nil
                                                                                                                end;
                                                                                                            false -> nil
                                                                                                        end;
                                                                                                    false -> nil
                                                                                                end;
                                                                                                false -> case (H =:= "__xa_xif_feat") of
                                                                                                    true -> case al_truthy(xal_t18_feat_marker_p(M)) of true -> (xal_list_len(F) =:= 2); false -> nil end;
                                                                                                    false -> case (H =:= "__xa_mod_meta") of
                                                                                                        true -> case (xal_list_len(F) =:= 6) of
                                                                                                            true ->
                                                                                                                case is_list(al_nth(1, F)) of
                                                                                                                    true ->
                                                                                                                        case (al_len(al_nth(1, F)) > 0) of
                                                                                                                            true ->
                                                                                                                                case al_truthy(xal_xif_str_list_p(al_nth(2, F))) of
                                                                                                                                    true ->
                                                                                                                                        case al_truthy(xal_xif_typ_list_p(al_nth(3, F))) of
                                                                                                                                            true ->
                                                                                                                                                case al_truthy(xal_xif_str_list_p(al_nth(4, F))) of
                                                                                                                                                    true ->
                                                                                                                                                        xal_xif_str_list_p(al_nth(5, F));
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
                                                                                                        false -> case al_truthy(xal_t15_member_p(H, ["__xa_trait_meta2", "__xa_impl_meta2", "__xa_xif_feat", "__xa_newtype_meta"])) of
                                                                                                            true -> xal_xif_valid_meta2_p(H, M, F);
                                                                                                            false -> case al_truthy(xal_xu_head_p(H)) of
                                                                                                                true -> xal_xu_valid_p(H, M, F);
                                                                                                                false -> case (H =:= "abi-entry") of
                                                                                                                    true -> xa_xao_abi_entry_form_ok_p(F);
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

%% Check that xs is a proper list of non-nil symbols (generic/effect-polymorphic def header params).
% -spec xal_xif_sym_list_p(any()) -> boolean().
xal_xif_sym_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso is_atom(al_car(Xs)) andalso (not al_null(al_car(Xs)))) of
            true -> xal_xif_sym_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Check one def header type-parameter entry: a bare `a`/`!e` symbol, a `(a Trait ...)` constraint, or a constraint with list effect args like `(Store a (!io !fs))`.
% -spec xal_xif_hdr_tparam_p(any()) -> boolean().
xal_xif_hdr_tparam_p(X) ->
    case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(X) andalso X =/= []) of
                true ->
                    case al_truthy(xal_xif_proper_list_p(X)) of
                        true ->
                            case al_pairp(al_cdr(X)) of
                                true ->
                                    case is_atom(al_car(X)) of
                                        true ->
                                            case (not al_null(al_car(X))) of true -> xal_t18_hdr_entry_args_p(al_cdr(X)); false -> nil end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Check a def header's type-parameter list, accepting trait-constrained entries and Wave-T15/T18 `:where` tails beside plain tparams.
% -spec xal_xif_hdr_tparam_list_p(any()) -> boolean().
xal_xif_hdr_tparam_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            is_atom(al_car(Xs)) andalso
            (not al_null(al_car(Xs))) andalso
            (string:lowercase(al_str(al_car(Xs))) =:= ":where")) of
            true -> xal_t15_where_p(al_cdr(Xs));
            false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(xal_xif_hdr_tparam_p(al_car(Xs)))) of
                true -> xal_xif_hdr_tparam_list_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% True when the worklist holds no symbol in the reserved `__xa_` namespace, no improper tail, and at most 4096
%% nodes: a serialized refinement predicate may only name user code and builtins (float and vector literals are data).
% local
% -spec xal_xif_mark_clean_p(list(), integer()) -> boolean().
xal_xif_mark_clean_p(Stk, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false -> case (N > 4096) of
            true -> nil;
            false -> case al_pairp(al_car(Stk)) of
                true -> case al_truthy(xal_xif_proper_list_p(al_car(Stk))) of
                    true -> xal_xif_mark_clean_p((al_car(Stk) ++ al_cdr(Stk)), al_wrap((N + 1)));
                    false -> nil
                end;
                false -> case (is_atom(al_car(Stk)) andalso
                    (not al_null(al_car(Stk))) andalso
                    al_truthy(begin
                        S = string:lowercase(al_str(al_car(Stk))),
                        ((al_len(S) >= 5) andalso (al_sub(S, 0, 5) =:= "__xa_"))
                    end)) of
                    true -> nil;
                    false -> xal_xif_mark_clean_p(al_cdr(Stk), al_wrap((N + 1)))
                end
            end
        end
    end.

%% True for a refinement binder symbol, exactly as the compiler's `xa-ref-binder-sym-p`: not nil, `t`, `_`, a keyword,
%% a `!` effect token or a module-qualified `a/b` name (the reserved `__xa_` space is rejected by the clean check).
% local
% -spec xal_xif_binder_p(any()) -> boolean().
xal_xif_binder_p(B) ->
    case is_atom(B) of
        true ->
            case (not (B =:= nil orelse B =:= [])) of
                true ->
                    case (not (B =:= true)) of
                        true ->
                            begin
                                S = string:lowercase(al_str(B)),
                                ((al_len(S) > 0) andalso
                                    (not (al_at(S, 0) =:= 58)) andalso
                                    (not (al_at(S, 0) =:= 33)) andalso
                                    (not (S =:= "t")) andalso
                                    (not (S =:= "nil")) andalso
                                    (not (S =:= "_")) andalso
                                    (string_find(S, "/", 0) < 0))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when every element of `ps` is a call-shaped predicate `(head ...)` with a symbol head.
% local
% -spec xal_xif_preds_p(any()) -> boolean().
xal_xif_preds_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case ((is_list(Ps) andalso Ps =/= []) andalso
            al_pairp(al_car(Ps)) andalso
            is_atom(al_car(al_car(Ps))) andalso
            (not al_null(al_car(al_car(Ps))))) of
            true -> xal_xif_preds_p(al_cdr(Ps));
            false -> nil
        end
    end.

%% True when every chain level is `(binder pred ...)` with at least one predicate.
% local
% -spec xal_xif_levels_p(any()) -> boolean().
xal_xif_levels_p(Lvs) ->
    case (Lvs =:= nil orelse Lvs =:= []) of
        true -> true;
        false -> case ((is_list(Lvs) andalso Lvs =/= []) andalso
            al_pairp(al_car(Lvs)) andalso
            al_truthy(xal_xif_binder_p(al_car(al_car(Lvs)))) andalso
            al_pairp(al_cdr(al_car(Lvs))) andalso
            al_truthy(xal_xif_preds_p(al_cdr(al_car(Lvs))))) of
            true -> xal_xif_levels_p(al_cdr(Lvs));
            false -> nil
        end
    end.

%% Head of a container type node of a `(ctr T)` mark (`list`, `vec`, `vector`, `pvec`, `map`), or "".
% local
% -spec xal_xif_ctr_head(any()) -> string().
xal_xif_ctr_head(X) ->
    case ((is_list(X) andalso X =/= []) andalso is_atom(al_car(X)) andalso (not al_null(al_car(X)))) of
        true ->
            H = string:lowercase(al_str(al_car(X))),
            N = xal_list_len(X),
            case ((N =:= 2) andalso
                ((H =:= "list") orelse (H =:= "vec") orelse (H =:= "vector") orelse (H =:= "pvec"))) of
                true -> H;
                false -> case ((N =:= 3) andalso
                    ((H =:= "vec") orelse (H =:= "vector")) andalso
                    (is_atom(al_nth(2, X)) orelse (is_number(al_nth(2, X)) andalso (not is_float(al_nth(2, X)))))) of
                    true -> H;
                    false -> case ((N =:= 3) andalso (H =:= "map")) of
                        true -> H;
                        false -> ""
                    end
                end
            end;
        false -> ""
    end.

%% True for a record type node `(record item ...)`.
% local
% -spec xal_xif_rec_p(any()) -> boolean().
xal_xif_rec_p(X) ->
    ((is_list(X) andalso X =/= []) andalso
        is_atom(al_car(X)) andalso
        (string:lowercase(al_str(al_car(X))) =:= "record")).

%% True for a nullable type node `(? T)`.
% local
% -spec xal_xif_opt_p(any()) -> boolean().
xal_xif_opt_p(X) ->
    ((is_list(X) andalso X =/= []) andalso
        is_atom(al_car(X)) andalso
        (al_str(al_car(X)) =:= "?") andalso
        (xal_list_len(X) =:= 2)).

%% True for the top of a `(ctr T)` mark: a container, a nullable container or alias name `(? Name)`, or a record.
% local
% -spec xal_xif_ctr_top_p(any()) -> boolean().
xal_xif_ctr_top_p(X) ->
    T0 = case al_truthy(xal_xif_opt_p(X)) of
        true -> al_nth(1, X);
        false -> X
    end,
    case xal_xif_rec_p(T0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not (xal_xif_ctr_head(T0) =:= "")) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case al_truthy(xal_xif_opt_p(X)) of
                        true ->
                            (is_atom(T0) andalso (not (T0 =:= nil orelse T0 =:= [])) andalso (not (T0 =:= true)));
                        false -> nil
                    end
            end
    end.

%% Field types of a record's items `(:k T)` / `(:k :opt T)` pushed onto `stk`; `&open` and its row stay out.
% local
% -spec xal_xif_rec_items(any(), list()) -> list().
xal_xif_rec_items(Items, Stk) ->
    case (not (is_list(Items) andalso Items =/= [])) of
        true -> Stk;
        false -> case (al_pairp(al_car(Items)) andalso (xal_list_len(al_car(Items)) >= 2)) of
            true -> xal_xif_rec_items(al_cdr(Items), al_cons(al_car(lists:reverse(al_car(Items))), Stk));
            false -> xal_xif_rec_items(al_cdr(Items), Stk)
        end
    end.

%% Validates every type node of a `(ctr T)` mark: names, length indices, containers, `(? T)`, record forms, and
%% inline refinement specs `(Base binder pred ...)` with a valid binder and call-shaped predicates.
% local
% -spec xal_xif_ctr_types_p(list(), integer()) -> boolean().
xal_xif_ctr_types_p(Stk, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false -> case (N > 4096) of
            true -> nil;
            false -> case (is_atom(al_car(Stk)) orelse (is_number(al_car(Stk)) andalso (not is_float(al_car(Stk))))) of
                true -> xal_xif_ctr_types_p(al_cdr(Stk), al_wrap((N + 1)));
                false -> case (not (al_pairp(al_car(Stk)) andalso al_truthy(xal_xif_proper_list_p(al_car(Stk))))) of
                    true -> nil;
                    false -> case (not (xal_xif_ctr_head(al_car(Stk)) =:= "")) of
                        true -> xal_xif_ctr_types_p((al_cdr(al_car(Stk)) ++ al_cdr(Stk)), al_wrap((N + 1)));
                        false -> case al_truthy(xal_xif_opt_p(al_car(Stk))) of
                            true -> xal_xif_ctr_types_p(al_cons(al_nth(1, al_car(Stk)), al_cdr(Stk)), al_wrap((N + 1)));
                            false -> case al_truthy(xal_xif_rec_p(al_car(Stk))) of
                                true -> xal_xif_ctr_types_p(xal_xif_rec_items(al_cdr(al_car(Stk)), al_cdr(Stk)), al_wrap((N + 1)));
                                false -> case ((xal_list_len(al_car(Stk)) >= 3) andalso
                                    is_atom(al_car(al_car(Stk))) andalso
                                    al_truthy(xal_xif_binder_p(al_nth(1, al_car(Stk)))) andalso
                                    al_truthy(xal_xif_preds_p(al_cdr(al_cdr(al_car(Stk)))))) of
                                    true -> xal_xif_ctr_types_p(al_cdr(Stk), al_wrap((N + 1)));
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Strict check of slot 5 of a `__xa_type_meta` record: `(refine (binder pred ...) ...)`, the base-first chain
%% levels of a refined alias, or `(ctr T)`, the raw container, nullable container or record target of an alias that
%% carries a refinement inside.
% local
% -spec xal_xif_ref_mark_p(any()) -> boolean().
xal_xif_ref_mark_p(M) ->
    case (is_list(M) andalso M =/= []) of
        true ->
            case al_truthy(xal_xif_proper_list_p(M)) of
                true ->
                    case is_atom(al_car(M)) of
                        true ->
                            case al_pairp(al_cdr(M)) of
                                true ->
                                    case al_truthy(xal_xif_mark_clean_p([M], 0)) of
                                        true ->
                                            begin
                                                H = string:lowercase(al_str(al_car(M))),
                                                case (H =:= "refine") of
                                                    true -> xal_xif_levels_p(al_cdr(M));
                                                    false -> case (H =:= "ctr") of
                                                        true -> case al_null(al_cdr(al_cdr(M))) of
                                                            true ->
                                                                case al_truthy(xal_xif_ctr_top_p(al_nth(1, M))) of
                                                                    true ->
                                                                        xal_xif_ctr_types_p([al_nth(1, M)], 0);
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end;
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
    end.

%% Check that xs is a proper nil-terminated list (rejecting dotted tails on XIF1 stubs).
% -spec xal_xif_proper_list_p(any()) -> boolean().
xal_xif_proper_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xal_xif_proper_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Count bound parameters in an XIF1 stub parameter list, excluding the `&rest` variadic marker.
% -spec xal_xif_param_count(any(), integer()) -> integer().
xal_xif_param_count(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false -> case (is_atom(al_car(Ps)) andalso
            (not al_null(al_car(Ps))) andalso
            (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
            true -> xal_xif_param_count(al_cdr(Ps), Acc);
            false -> xal_xif_param_count(al_cdr(Ps), al_wrap((Acc + 1)))
        end
    end.

%% Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name, with optional expected arity (`< 0` skips arity match).
% -spec xal_xif_valid_stub_ar_p(string(), integer(), string()) -> boolean().
xal_xif_valid_stub_ar_p(Name, Ar, Stub) ->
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
                                        case al_truthy(xal_xif_proper_list_p(F)) of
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
                                                                                case al_pairp(al_cdr(al_cdr(al_cdr(F)))) of
                                                                                    true ->
                                                                                        case al_truthy(xal_xif_proper_list_p(al_nth(2, F))) of
                                                                                            true ->
                                                                                                case al_truthy(xal_xif_records_ok_p(xal_xif_stub_param_types(al_nth(2, F), [al_cdr(al_cdr(al_cdr(F)))]), 0)) of
                                                                                                    true ->
                                                                                                        case ((Ar < 0) orelse (xal_xif_param_count(al_nth(2, F), 0) =:= Ar)) of
                                                                                                            true ->
                                                                                                                begin
                                                                                                                    Hdr = al_nth(1, F),
                                                                                                                    case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of
                                                                                                                        true -> (string:lowercase(al_str(Hdr)) =:= string:lowercase(Name));
                                                                                                                        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso
                                                                                                                            is_atom(al_car(Hdr)) andalso
                                                                                                                            (not al_null(al_car(Hdr))) andalso
                                                                                                                            al_pairp(al_cdr(Hdr)) andalso
                                                                                                                            al_truthy(xal_xif_hdr_tparam_list_p(al_cdr(Hdr)))) of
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

%% Wave-T15: every `(record ...)` / `(!record ...)` form inside a stub's parameter list and return spec must follow
%% the record grammar (keyword keys, `(:k T)` or `(:k :opt T)`, no duplicate key, `&open [r]` last), so a hand-edited
%% `(record (:k))` is rejected rather than accepted as a well-formed list. Explicit stack; bounded node count.
% -spec xal_xif_records_ok_p(any(), integer()) -> boolean().
xal_xif_records_ok_p(Stk, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false -> case (N > 100000) of
            true -> nil;
            false -> case (not al_pairp(al_car(Stk))) of
                true -> xal_xif_records_ok_p(al_cdr(Stk), al_wrap((N + 1)));
                false -> case al_truthy(xal_xif_rec_head_p(al_car(al_car(Stk)))) of
                    true -> case al_truthy(xal_xif_rec_items_ok_p(al_cdr(al_car(Stk)), nil)) of
                        true ->
                            case al_truthy(xal_t21_rec_fields_ok_p(al_cdr(al_car(Stk)))) of
                                true ->
                                    xal_xif_records_ok_p(xal_xif_rec_push_types(al_cdr(al_car(Stk)), al_cdr(Stk)), al_wrap((N + 1)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> case al_truthy(xal_t18_dyn_head_p(al_car(al_car(Stk)))) of
                        true -> case al_truthy(xal_t18_dyn_type_p(al_car(Stk))) of
                            true ->
                                xal_xif_records_ok_p(xal_t18_dyn_push_types(al_car(Stk), al_cdr(Stk)), al_wrap((N + 1)));
                            false -> nil
                        end;
                        false -> case al_truthy(xal_t21_vec_form_p(al_car(Stk))) of
                            true -> case al_truthy(xal_t21_vec_type_ok_p(al_car(Stk))) of
                                true ->
                                    xal_xif_records_ok_p(xal_t21_vec_push_types(al_car(Stk), al_cdr(Stk)), al_wrap((N + 1)));
                                false -> nil
                            end;
                            false -> xal_xif_records_ok_p(xal_xif_push_elems(al_car(Stk), al_cdr(Stk)), al_wrap((N + 1)))
                        end
                    end
                end
            end
        end
    end.

%% Pushes every element of list `xs` (and an improper tail atom) onto the walk stack `rem`.
xal_xif_push_elems(Xs, Rem) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Rem;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> al_cons(Xs, Rem);
            false -> xal_xif_push_elems(al_cdr(Xs), al_cons(al_car(Xs), Rem))
        end
    end.

%% Type positions of a stub: each typed parameter's annotation (never a binder name, so a parameter called `record`
%% is not read as a type), pushed in front of `acc` (the return spec and capability tail).
xal_xif_stub_param_types(Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false -> case (al_pairp(al_car(Ps)) andalso al_pairp(al_cdr(al_car(Ps)))) of
            true -> xal_xif_stub_param_types(al_cdr(Ps), al_cons(al_cdr(al_car(Ps)), Acc));
            false -> xal_xif_stub_param_types(al_cdr(Ps), Acc)
        end
    end.

%% True for the `record` / `!record` type heads.
% -spec xal_xif_rec_head_p(any()) -> boolean().
xal_xif_rec_head_p(H) ->
    (is_atom(H) andalso
        (not (H =:= nil orelse H =:= [])) andalso
        ((string:lowercase(al_str(H)) =:= "record") orelse (string:lowercase(al_str(H)) =:= "!record"))).

%% True for a keyword record key symbol (`:k`, at least one byte after the colon).
% -spec xal_xif_rec_kw_p(any()) -> boolean().
xal_xif_rec_kw_p(K) ->
    (is_atom(K) andalso
        (not (K =:= nil orelse K =:= [])) andalso
        (al_len(al_str(K)) >= 2) andalso
        (al_at(al_str(K), 0) =:= 58)).

%% True when string `s` is in list `xs`.
% -spec xal_xif_rec_seen_p(string(), any()) -> boolean().
xal_xif_rec_seen_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= S) of
            true -> true;
            false -> xal_xif_rec_seen_p(S, al_cdr(Xs))
        end
    end.

%% Validates the items of one record form: fields, then an optional `&open [row]` tail, with no duplicate key.
% -spec xal_xif_rec_items_ok_p(any(), any()) -> boolean().
xal_xif_rec_items_ok_p(Items, Seen) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> true;
        false -> case (not (is_list(Items) andalso Items =/= [])) of
            true -> nil;
            false -> case (is_atom(al_car(Items)) andalso
                (not al_null(al_car(Items))) andalso
                (string:lowercase(al_str(al_car(Items))) =:= "&open")) of
                true -> (al_null(al_cdr(Items)) orelse
                    (al_pairp(al_cdr(Items)) andalso
                        al_null(al_cdr(al_cdr(Items))) andalso
                        is_atom(al_car(al_cdr(Items))) andalso
                        (not al_null(al_car(al_cdr(Items)))) andalso
                        (not (al_car(al_cdr(Items)) =:= true)) andalso
                        (not (al_at(al_str(al_car(al_cdr(Items))), 0) =:= 33)) andalso
                        (not al_truthy(xal_xif_rec_kw_p(al_car(al_cdr(Items)))))));
                false -> It = al_car(Items),
                case (is_list(It) andalso It =/= []) of
                    true ->
                        case al_truthy(xal_xif_proper_list_p(It)) of
                            true ->
                                case al_truthy(xal_xif_rec_kw_p(al_car(It))) of
                                    true ->
                                        case ((xal_list_len(It) =:= 2) orelse
                                            ((xal_list_len(It) =:= 3) andalso
                                                is_atom(al_nth(1, It)) andalso
                                                (not al_null(al_nth(1, It))) andalso
                                                (string:lowercase(al_str(al_nth(1, It))) =:= ":opt"))) of
                                            true ->
                                                case (not al_truthy(xal_xif_rec_seen_p(al_str(al_car(It)), Seen))) of
                                                    true ->
                                                        xal_xif_rec_items_ok_p(al_cdr(Items), al_cons(al_str(al_car(It)), Seen));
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
            end
        end
    end.

%% Pushes the field types of a (validated) record form's items onto the walk stack, so nested records are checked.
xal_xif_rec_push_types(Items, Rem) ->
    case (not (is_list(Items) andalso Items =/= [])) of
        true -> Rem;
        false -> case (al_pairp(al_car(Items)) andalso al_pairp(al_cdr(al_car(Items)))) of
            true -> xal_xif_rec_push_types(
                al_cdr(Items),
                al_cons(case al_pairp(al_cdr(al_cdr(al_car(Items)))) of
                    true -> al_nth(2, al_car(Items));
                    false -> al_nth(1, al_car(Items))
                end, Rem)
            );
            false -> xal_xif_rec_push_types(al_cdr(Items), Rem)
        end
    end.

%% Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name with proper parameter list.
% -spec xal_xif_valid_stub_p(string(), string()) -> boolean().
xal_xif_valid_stub_p(Name, Stub) ->
    xal_xif_valid_stub_ar_p(Name, -1, Stub).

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
                            case (al_truthy(Ok) andalso (Ar >= 0) andalso al_truthy(xal_xif_valid_stub_ar_p(Nm, Ar, Stub))) of
                                true -> al_vec([Nm, Ar, Stub]);
                                false -> nil
                            end
                    end
                end
            end
    end.

%% Parses interface text -> (values (vec trigs metas sigs) err). metas: sexp texts, sigs: (vec name ar stub) in order.
% -spec xal_xif_parse_loop(string(), integer(), integer(), boolean(), xal_strlist(), xal_strlist(), xal_veclist()) -> any().
xal_xif_parse_loop(Text, Pos, N, SeenT, Trigs, Metas, Sigs) ->
    case (Pos >= N) of
        true ->
            case (not al_truthy(xal_t18_iface_meta_ok_p(Metas))) of
                true -> {values, nil, "Malformed interface metadata line"};
                false -> case (not al_truthy(xal_t21_iface_ok_p(Metas, Sigs))) of
                    true -> {values, nil, "cross-unit interface of unit uses Wave-T21 records without the t21 marker"};
                    false -> {values, al_vec([Trigs, lists:reverse(Metas), lists:reverse(Sigs)]), nil}
                end
            end;
        false ->
            E = xal_xif_line_end(Text, Pos, N),
            Nxt = al_wrap((E + 1)),
            case (E =:= Pos) of
                true -> xal_xif_parse_loop(Text, Nxt, N, SeenT, Trigs, Metas, Sigs);
                false ->
                    C = al_at(Text, Pos),
                    case ((al_wrap((E - Pos)) > 1) andalso (al_at(Text, al_wrap((Pos + 1))) =:= 32)) of
                        true -> case (C =:= 84) of
                            true -> case al_truthy(SeenT) of
                                true -> {values, nil, "Duplicate interface trigger line"};
                                false ->
                                    {values, Ts, Terr} = xal_xif_split_sp(Text, al_wrap((Pos + 2)), E, al_wrap((Pos + 2)), nil),
                                    case al_truthy(Terr) of
                                        true -> {values, nil, Terr};
                                        false -> xal_xif_parse_loop(Text, Nxt, N, true, Ts, Metas, Sigs)
                                    end
                            end;
                            false -> case (C =:= 77) of
                                true -> M = xal_xif_unesc_line(Text, al_wrap((Pos + 2)), E),
                                case (al_truthy(M) andalso al_truthy(xal_xif_valid_meta_p(M))) of
                                    true -> xal_xif_parse_loop(Text, Nxt, N, SeenT, Trigs, al_cons(M, Metas), Sigs);
                                    false -> {values, nil, "Malformed interface metadata line"}
                                end;
                                false -> case (C =:= 83) of
                                    true -> Sg = xal_xif_parse_sig(al_sub(Text, al_wrap((Pos + 2)), E)),
                                    case al_truthy(Sg) of
                                        true -> xal_xif_parse_loop(Text, Nxt, N, SeenT, Trigs, Metas, al_cons(Sg, Sigs));
                                        false -> {values, nil, "Malformed interface signature line"}
                                    end;
                                    false -> {values, nil, "Unknown interface line"}
                                end
                            end
                        end;
                        false -> case ((C =:= 84) andalso (al_wrap((E - Pos)) =:= 1)) of
                            true -> case al_truthy(SeenT) of
                                true -> {values, nil, "Duplicate interface trigger line"};
                                false -> xal_xif_parse_loop(Text, Nxt, N, true, nil, Metas, Sigs)
                            end;
                            false -> {values, nil, "Unknown interface line"}
                        end
                    end
            end
    end.

%% Validate the 'XIF1\n' header and parse a cached module interface into triggers, metas, and typed signatures; the
%% W13-C shard (xa-xao-abi-entry-check) vets the interface's `abi-entry` records first.
% -spec xal_xif_parse(string()) -> any().
xal_xif_parse(Text) ->
    case (not al_truthy(string_eq_at(Text, 0, "XIF1\n"))) of
        true -> {values, nil, "Invalid interface header"};
        false -> case (not al_truthy(xa_xao_abi_entry_check(Text))) of
            true -> {values, nil, "Invalid interface abi-entry record"};
            false -> xal_xif_parse_loop(Text, 5, al_len(Text), nil, nil, nil, nil)
        end
    end.

%% Compute the content-addressed cache filename ('xif_<hash>.xif') for a unit's interface file.
% -spec xal_xif_path(string(), string(), string()) -> string().
xal_xif_path(CacheDir, CompKey, H16) ->
    xal_path_join(CacheDir, ("xif_" ++ xal_hash16_multi([CompKey, "xif5", H16]) ++ ".xif")).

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
        (Tok =:= "newtype") orelse
        (Tok =:= "data") orelse
        (Tok =:= "trait") orelse
        (Tok =:= "impl") orelse
        (Tok =:= "type") orelse
        (Tok =:= "extern-c") orelse
        (Tok =:= "export-c")).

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
                                        case ((Hst =:= 5) orelse (Hst =:= 6)) of
                                            true -> 0;
                                            false -> Hst
                                        end
                                    )
                            end;
                            false -> case (C =:= 124) of
                                true -> case ((Hst >= 1) andalso (Hst =< 6)) of
                                    true -> true;
                                    false ->
                                        Res = xal_mac_scan_bar(S, al_wrap((I + 1)), N, 0, true),
                                        case al_truthy(al_car(Res)) of
                                            true -> true;
                                            false -> xal_unit_may_have_iface_loop(S, al_cdr(Res), N, Depth, 0)
                                        end
                                end;
                                false -> case (C =:= 92) of
                                    true -> case ((Hst >= 1) andalso (Hst =< 6)) of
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
                                                                    false -> case (Hst =:= 5) of
                                                                        true -> xal_unit_may_have_iface_loop(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)), 6);
                                                                        false -> xal_unit_may_have_iface_loop(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)), 0)
                                                                    end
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
                                                        false -> case ((al_wrap((E - I)) =:= 6) andalso
                                                            ((C =:= 118) orelse (C =:= 86)) andalso
                                                            (string:lowercase(al_sub(S, I, E)) =:= "values")) of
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
                                                                                true -> case (((al_wrap((E - I)) =:= 2) andalso (C =:= 45) andalso (al_at(S, al_wrap((I + 1))) =:= 62)) orelse
                                                                                    ((C =:= 33) andalso (al_wrap((E - I)) >= 2))) of
                                                                                    true -> true;
                                                                                    false -> xal_unit_may_have_iface_loop(S, E, N, Depth, 0)
                                                                                end;
                                                                                false -> case (Hst =:= 6) of
                                                                                    true -> case ((C =:= 33) andalso (al_wrap((E - I)) >= 2)) of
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
    [Tok | al_cons(bytes_u32(al_len(Tok)), Acc)].

%% Advance the interface header state at a list opener.
% local
% -spec xal_iface_hdr_open(string(), integer(), integer(), integer(), integer(), integer(), boolean(), list(string())) -> any().
xal_iface_hdr_open(S, I, N, Depth, Bdepth, Mode, MayIf, Acc) ->
    case (Depth =:= Bdepth) of
        true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)), Bdepth, 1, MayIf, Acc);
        false -> case ((Mode =:= 1) orelse (Mode =:= 3) orelse (Mode =:= 12) orelse (Mode =:= 13)) of
            true -> {values, nil, true};
            false -> case (Mode =:= 4) of
                true -> xal_iface_hdr_loop(
                    S,
                    al_wrap((I + 1)),
                    N,
                    al_wrap((Depth + 1)),
                    Bdepth,
                    12,
                    true,
                    xal_xif_push_tok(Acc, "(")
                );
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
                            false -> case ((Mode =:= 7) orelse (Mode =:= 10)) of
                                true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, al_wrap((Depth + 1)), Bdepth, 11, MayIf, Acc);
                                false -> case ((Mode =:= 8) orelse (Mode =:= 9)) of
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
    end.

%% Close a list and finalize completed module, type or capability header tokens.
% local
% -spec xal_iface_hdr_close(string(), integer(), integer(), integer(), integer(), integer(), boolean(), list(string())) -> any().
xal_iface_hdr_close(S, I, N, Depth, Bdepth, Mode, MayIf, Acc) ->
    case (Depth =< 0) of
        true -> {values, nil, true};
        false -> case ((Depth =:= 1) andalso (Bdepth =:= 1)) of
            true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, 0, 0, 0, MayIf, xal_xif_push_tok(Acc, ")mod"));
            false -> case ((Mode =:= 1) orelse (Mode =:= 3) orelse (Mode =:= 4) orelse (Mode =:= 5) orelse (Mode =:= 8)) of
                true -> {values, nil, true};
                false -> case (Mode =:= 12) of
                    true -> Nd = al_wrap((Depth - 1)),
                    case (Nd =:= al_wrap((Bdepth + 1))) of
                        true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Nd, Bdepth, 5, true, xal_xif_push_tok(Acc, ")"));
                        false -> {values, nil, true}
                    end;
                    false -> case (Mode =:= 13) of
                        true -> Nd_1 = al_wrap((Depth - 1)),
                        case (Nd_1 =:= al_wrap((Bdepth + 1))) of
                            true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Nd_1, Bdepth, 0, true, xal_xif_push_tok(Acc, ")!cap"));
                            false -> {values, nil, true}
                        end;
                        false -> case (Mode =:= 2) of
                            true -> Nd_2 = al_wrap((Depth - 1)),
                            xal_iface_hdr_loop(
                                S,
                                al_wrap((I + 1)),
                                N,
                                Nd_2,
                                Bdepth,
                                case (Nd_2 =:= Bdepth) of
                                    true -> 0;
                                    false -> 2
                                end,
                                MayIf,
                                xal_xif_push_tok(Acc, ")")
                            );
                            false -> case (Mode =:= 6) of
                                true -> Nd_3 = al_wrap((Depth - 1)),
                                case (Nd_3 =:= al_wrap((Bdepth + 1))) of
                                    true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Nd_3, Bdepth, 7, MayIf, xal_xif_push_tok(Acc, ")"));
                                    false -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Nd_3, Bdepth, 6, MayIf, xal_xif_push_tok(Acc, ")"))
                                end;
                                false -> case (Mode =:= 9) of
                                    true -> Nd_4 = al_wrap((Depth - 1)),
                                    case (Nd_4 =:= al_wrap((Bdepth + 1))) of
                                        true -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Nd_4, Bdepth, 10, MayIf, xal_xif_push_tok(Acc, ")"));
                                        false -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Nd_4, Bdepth, 9, MayIf, xal_xif_push_tok(Acc, ")"))
                                    end;
                                    false -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, al_wrap((Depth - 1)), Bdepth, 0, MayIf, Acc)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Record interface-relevant atoms, or give up the fast key when a token needs the full reader.
% local
% -spec xal_iface_hdr_atom(string(), integer(), integer(), integer(), integer(), integer(), boolean(), list(string()), integer()) -> any().
xal_iface_hdr_atom(S, I, N, Depth, Bdepth, Mode, MayIf, Acc, C) ->
    E = xal_prescan_atom_end(S, I, N),
    case ((E < N) andalso
        ((al_at(S, E) =:= 124) orelse
            (al_at(S, E) =:= 92) orelse
            ((al_at(S, E) < 32) andalso
                (not ((al_at(S, E) =:= 9) orelse (al_at(S, E) =:= 10) orelse (al_at(S, E) =:= 13)))))) of
        true -> {values, nil, true};
        false -> case (((C =:= 100) orelse (C =:= 68)) andalso al_truthy(xal_mac_match_at_p(S, I, N))) of
            true -> {values, nil, true};
            false -> case ((al_wrap((E - I)) =:= 6) andalso
                ((C =:= 118) orelse (C =:= 86)) andalso
                (string:lowercase(al_sub(S, I, E)) =:= "values")) of
                true -> {values, nil, true};
                false -> case (Depth =:= Bdepth) of
                    true -> xal_iface_hdr_loop(S, E, N, Depth, Bdepth, 0, MayIf, Acc);
                    false -> case (Mode =:= 1) of
                        true -> Tok = string:lowercase(al_sub(S, I, E)),
                        case (Tok =:= "defmacro") of
                            true -> {values, nil, true};
                            false -> case ((Tok =:= "struct") orelse
                                (Tok =:= "defstruct") orelse
                                (Tok =:= "newtype") orelse
                                (Tok =:= "data") orelse
                                (Tok =:= "type") orelse
                                (Tok =:= "export") orelse
                                (Tok =:= "import") orelse
                                (Tok =:= "extern-c") orelse
                                (Tok =:= "export-c") orelse
                                (Tok =:= "trait") orelse
                                (Tok =:= "impl")) of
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
                                            true -> Ptok = string:lowercase(al_sub(S, I, E)),
                                            xal_iface_hdr_loop(
                                                S,
                                                E,
                                                N,
                                                Depth,
                                                Bdepth,
                                                6,
                                                case MayIf of
                                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                    _ ->
                                                        ((C =:= 33) orelse (Ptok =:= "&rest"))
                                                end,
                                                xal_xif_push_tok(Acc, Ptok)
                                            );
                                            false -> case (Mode =:= 7) of
                                                true -> case ((al_wrap((E - I)) =:= 2) andalso (C =:= 45) andalso (al_at(S, al_wrap((I + 1))) =:= 62)) of
                                                    true -> xal_iface_hdr_loop(S, E, N, Depth, Bdepth, 8, true, xal_xif_push_tok(Acc, "->"));
                                                    false -> case ((C =:= 33) andalso (al_wrap((E - I)) >= 2)) of
                                                        true -> xal_iface_hdr_loop(
                                                            S,
                                                            E,
                                                            N,
                                                            Depth,
                                                            Bdepth,
                                                            0,
                                                            true,
                                                            xal_xif_push_tok(Acc, ("!cap:" ++ string:lowercase(al_sub(S, I, E))))
                                                        );
                                                        false -> xal_iface_hdr_loop(S, E, N, Depth, Bdepth, 0, MayIf, Acc)
                                                    end
                                                end;
                                                false -> case (Mode =:= 8) of
                                                    true -> xal_iface_hdr_loop(
                                                        S,
                                                        E,
                                                        N,
                                                        Depth,
                                                        Bdepth,
                                                        10,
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
                                                        false -> case (Mode =:= 10) of
                                                            true -> case ((C =:= 33) andalso (al_wrap((E - I)) >= 2)) of
                                                                true ->
                                                                    xal_iface_hdr_loop(
                                                                        S,
                                                                        E,
                                                                        N,
                                                                        Depth,
                                                                        Bdepth,
                                                                        0,
                                                                        true,
                                                                        xal_xif_push_tok(Acc, ("!cap:" ++ string:lowercase(al_sub(S, I, E))))
                                                                    );
                                                                false -> xal_iface_hdr_loop(S, E, N, Depth, Bdepth, 0, MayIf, Acc)
                                                            end;
                                                            false -> case (Mode =:= 11) of
                                                                true -> case ((C =:= 33) andalso (al_wrap((E - I)) >= 2)) of
                                                                    true ->
                                                                        xal_iface_hdr_loop(
                                                                            S,
                                                                            E,
                                                                            N,
                                                                            Depth,
                                                                            Bdepth,
                                                                            13,
                                                                            true,
                                                                            xal_xif_push_tok(xal_xif_push_tok(Acc, "(!cap"), string:lowercase(al_sub(S, I, E)))
                                                                        );
                                                                    false -> xal_iface_hdr_loop(S, E, N, Depth, Bdepth, 0, MayIf, Acc)
                                                                end;
                                                                false -> case (Mode =:= 12) of
                                                                    true -> xal_iface_hdr_loop(
                                                                        S,
                                                                        E,
                                                                        N,
                                                                        Depth,
                                                                        Bdepth,
                                                                        12,
                                                                        true,
                                                                        xal_xif_push_tok(Acc, string:lowercase(al_sub(S, I, E)))
                                                                    );
                                                                    false -> case (Mode =:= 13) of
                                                                        true -> xal_iface_hdr_loop(
                                                                            S,
                                                                            E,
                                                                            N,
                                                                            Depth,
                                                                            Bdepth,
                                                                            13,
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
    end.

%% Single-pass conservative scanner hashing only XIF-relevant forms (struct/defstruct/data/type/module/export/import + def/defun headers & caps),
%% skipping function bodies and comments while failing closed to full-h16 on defmacro, |...|, escapes, control bytes, or unusual syntax.
%% A bare `&rest` parameter marker counts as interface, even with no typed parameter and no return type: the
%% marker is what tells a dependent unit to pack its call sites, so a unit that gains or loses one must
%% produce a different header key instead of being written off as interface-free.
%% Modes: 0=skip body, 1=form head at bdepth+1, 2=record full decl form, 3=module name, 4=def header start, 5=def params start,
%% 6=def params body, 7=after def params (expect -> or !cap or skip), 8=return-type start, 9=return-type list body,
%% 10=after return-type (expect !cap or skip), 11=tentative cap list start, 12=generic def header body, 13=cap list body.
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
                                    false -> case ((Mode =:= 1) orelse
                                        (Mode =:= 3) orelse
                                        (Mode =:= 4) orelse
                                        (Mode =:= 5) orelse
                                        (Mode =:= 12) orelse
                                        (Mode =:= 13)) of
                                        true -> {values, nil, true};
                                        false -> case ((Mode =:= 2) orelse (Mode =:= 6) orelse (Mode =:= 9)) of
                                            true -> xal_iface_hdr_loop(S, Ni, N, Depth, Bdepth, Mode, MayIf, xal_xif_push_tok(Acc, al_sub(S, I, Ni)));
                                            false -> case (Mode =:= 8) of
                                                true -> xal_iface_hdr_loop(S, Ni, N, Depth, Bdepth, 10, true, xal_xif_push_tok(Acc, al_sub(S, I, Ni)));
                                                false -> xal_iface_hdr_loop(S, Ni, N, Depth, Bdepth, 0, MayIf, Acc)
                                            end
                                        end
                                    end
                                end;
                                false -> case ((C =:= 39) orelse (C =:= 96) orelse (C =:= 44)) of
                                    true -> case (Depth =:= Bdepth) of
                                        true -> {values, nil, true};
                                        false -> case ((Mode =:= 1) orelse
                                            (Mode =:= 3) orelse
                                            (Mode =:= 4) orelse
                                            (Mode =:= 5) orelse
                                            (Mode =:= 8) orelse
                                            (Mode =:= 12) orelse
                                            (Mode =:= 13)) of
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
                                                false -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Depth, Bdepth, 0, MayIf, Acc)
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
                                            (Mode =:= 9) orelse
                                            (Mode =:= 12) orelse
                                            (Mode =:= 13)) of
                                            true -> {values, nil, true};
                                            false -> xal_iface_hdr_loop(S, al_wrap((I + 1)), N, Depth, Bdepth, 0, MayIf, Acc)
                                        end;
                                        false -> case (C =:= 40) of
                                            true -> xal_iface_hdr_open(S, I, N, Depth, Bdepth, Mode, MayIf, Acc);
                                            false -> case (C =:= 41) of
                                                true -> xal_iface_hdr_close(S, I, N, Depth, Bdepth, Mode, MayIf, Acc);
                                                false -> xal_iface_hdr_atom(S, I, N, Depth, Bdepth, Mode, MayIf, Acc, C)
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
            Src = case CachedSrc of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xal_read_matching_source(P, H16)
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
                        al_cons(nil, OutRev)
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
                                al_cons(al_cons(hit, Txt), OutRev)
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
                                al_cons(Job, JobsRev),
                                al_cons(al_cons(miss, Xp), OutRev)
                            )
                    end
            end
    end.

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

%% Polynomial ADT name hash mod 100000 seeded with 7, mirroring the compiler's xa-data-str-hash over the name bytes.
% -spec xal_dbase_hash(string(), integer(), integer(), integer()) -> integer().
xal_dbase_hash(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xal_dbase_hash(S, al_wrap((I + 1)), N, al_mod(al_wrap((al_wrap((Acc * 31)) + al_at(S, I))), 100000))
    end.

%% First free 64-tag slot base at or after hash slot `h` (wrapping), mirroring xa-data-alloc-base-loop; -1 if exhausted.
% -spec xal_dbase_alloc(integer(), integer(), xal_idxset()) -> integer().
xal_dbase_alloc(H, Cnt, Taken) ->
    case (Cnt >= 100000) of
        true -> -1;
        false ->
            Base = al_wrap((1000 + al_wrap((H * 64)))),
            case maps:is_key(Base, Taken) of
                true -> xal_dbase_alloc(al_mod(al_wrap((H + 1)), 100000), al_wrap((Cnt + 1)), Taken);
                false -> Base
            end
    end.

%% (name . base) of an XIF1 `__xa_data_meta` or private `__xa_data_base` metadata text, or nil for any other meta.
% -spec xal_dbase_meta_nb(string()) -> any().
xal_dbase_meta_nb(M) ->
    case (not (al_truthy(string_eq_at(M, 0, "(__xa_data_meta")) orelse
        al_truthy(string_eq_at(M, 0, "(__xa_data_base")))) of
        true -> nil;
        false ->
            R = al_try_parse_lisp(M),
            case (not (al_at(R, 0) =:= ok)) of
                true -> nil;
                false ->
                    Fs = al_at(R, 1),
                    F = case (is_list(Fs) andalso Fs =/= []) of
                        true -> al_car(Fs);
                        false -> nil
                    end,
                    case ((is_list(F) andalso F =/= []) andalso
                        al_pairp(al_cdr(F)) andalso
                        al_pairp(al_cdr(al_cdr(F))) andalso
                        is_list(al_nth(1, F)) andalso
                        is_number(al_nth(2, F))) of
                        true -> al_cons(al_nth(1, F), al_nth(2, F));
                        false -> nil
                    end
            end
    end.

%% Allocate one unit's data metas (declaration order) against the bases already taken; returns
%% (vec taken pin-items-rev mismatch) where mismatch is true when any allocated base differs from the interface's.
% -spec xal_dbase_unit(xal_strlist(), xal_idxset(), xal_strlist(), boolean()) -> list().
xal_dbase_unit(Metas, Taken, Items, Mismatch) ->
    case (Metas =:= nil orelse Metas =:= []) of
        true -> al_vec([Taken, Items, Mismatch]);
        false ->
            Nb = xal_dbase_meta_nb(al_car(Metas)),
            case (Nb =:= nil orelse Nb =:= []) of
                true -> xal_dbase_unit(al_cdr(Metas), Taken, Items, Mismatch);
                false ->
                    Nm = string:lowercase(al_car(Nb)),
                    Cb = xal_dbase_alloc(xal_dbase_hash(Nm, 0, al_len(Nm), 7), 0, Taken),
                    xal_dbase_unit(
                        al_cdr(Metas),
                        al_put(Taken, Cb, true),
                        al_cons(("(xif-meta (__xa_data_base " ++ format_sexp(Nm) ++ " " ++ al_str(Cb) ++ "))"), Items),
                        case Mismatch of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                (not (Cb =:= al_cdr(Nb)))
                        end
                    )
            end
    end.

%% Replay the whole-program tag-base allocation over units 0..n-1 in manifest order; a unit whose isolated interface
%% bases differ gets pins for ALL its data types.
% -spec xal_dbase_pins_loop(integer(), integer(), xal_idxvecmap(), xal_idxset(), xal_idxstrmap()) -> xal_idxstrmap().
xal_dbase_pins_loop(I, N, Imap, Taken, Pins) ->
    case (I >= N) of
        true -> Pins;
        false ->
            Rec = maps:get(I, Imap, nil),
            R = xal_dbase_unit(
                case (Rec =:= nil orelse Rec =:= []) of
                    true -> nil;
                    false -> al_at(Rec, 1)
                end,
                Taken,
                nil,
                nil
            ),
            xal_dbase_pins_loop(
                al_wrap((I + 1)),
                N,
                Imap,
                al_at(R, 0),
                case al_truthy(al_at(R, 2)) of
                    true -> al_put(Pins, I, string_join(lists:reverse(al_at(R, 1)), " "));
                    false -> Pins
                end
            )
    end.

%% Unit index -> space-joined `(xif-meta (__xa_data_base ...))` pin items for every unit whose phase-1 interface bases
%% are not the whole-program ones (empty map in the common no-collision case).
% -spec xal_dbase_pins(xal_idxvecmap(), integer()) -> xal_idxstrmap().
xal_dbase_pins(Imap, N) ->
    xal_dbase_pins_loop(0, N, Imap, #{}, #{}).

%% Splice pin items into a "(item ...)\n" interface item list (creating the list when it is empty).
% -spec xal_xif_items_with_pins(string(), string()) -> string().
xal_xif_items_with_pins(Txt, Pin) ->
    case (al_len(Pin) =:= 0) of
        true -> Txt;
        false -> case (al_len(Txt) =:= 0) of
            true -> ("(" ++ Pin ++ ")\n");
            false -> (al_sub(Txt, 0, al_wrap((al_len(Txt) - 2))) ++ " " ++ Pin ++ ")\n")
        end
    end.

%% Interface context extended with the unit index -> pin items map (slot 5) for object compiles.
% -spec xal_xif_with_pins(list(), xal_idxstrmap()) -> list().
xal_xif_with_pins(Ictx, Pins) ->
    al_vec([
        al_at(Ictx, 0),
        al_at(Ictx, 1),
        al_at(Ictx, 2),
        al_at(Ictx, 3),
        al_at(Ictx, 4),
        Pins,
        al_vec_get_or(Ictx, 6, nil)
    ]).

%% Pin items of unit `idx` from an interface context ("" when the context carries none).
% -spec xal_xif_pin_for(list(), integer()) -> string().
xal_xif_pin_for(Ictx, Idx) ->
    Pm = al_vec_get_or(Ictx, 5, nil),
    case (Pm =:= nil orelse Pm =:= []) of
        true -> "";
        false -> al_map_get_or(Pm, Idx, "")
    end.

%% Plan one interface re-derivation round. Mode 'pin re-derives every pinned unit from its pins alone (its isolated
%% phase-1 interface with whole-program ADT tag bases, never sibling metas); mode 'rest re-derives every unit whose
%% struct/data metas reference a sibling trigger or that imports sibling modules and publishes an interface, skipping
%% units whose effective item string is unchanged from `prev-items`. Returns (values jobs plan next-prev-items).
% !caps: (!fs-ro !try)
xal_xif_refine_plan(Idx, Mode, Pins, Imap, Ictx, Sums, OrigPaths, Paths, Hashes, Sizes, CompKey, CacheDir, CompilerBin, Secret, SrcMap, PrevItems, Jobs, Plan) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> {values, lists:reverse(Jobs), lists:reverse(Plan), PrevItems};
        false ->
            Rec = maps:get(Idx, Imap, nil),
            Sum = al_car(Sums),
            Pin = al_map_get_or(Pins, Idx, ""),
            HasIface = case al_truthy(Rec) of
                true ->
                    ((not al_null(al_at(Rec, 1))) orelse (not al_null(al_at(Rec, 2))));
                false -> nil
            end,
            NeedsSib = case (not (Mode =:= pin)) of
                true ->
                    case al_truthy(Rec) of
                        true ->
                            case xal_xif_sd_needs_refine_p(Idx, Rec, Ictx) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case xal_t21a_needs_refine_p(Idx, Rec, Ictx) of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            case case al_truthy(HasIface) of true -> (al_len(al_at(Sum, 6)) > 0); false -> nil end of
                                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                _ ->
                                                    xal_xif_tgen_retry_p(al_at(Rec, 1))
                                            end
                                    end
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Sib = case al_truthy(NeedsSib) of
                true -> xal_xif_meta_text_refine(Idx, al_at(Sum, 5), al_at(Sum, 10), al_at(Sum, 6), Ictx);
                false -> ""
            end,
            Items = case (Mode =:= pin) of
                true -> xal_xif_items_with_pins("", Pin);
                false -> case (al_len(Sib) =:= 0) of
                    true -> "";
                    false -> xal_xif_items_with_pins(Sib, Pin)
                end
            end,
            Unchanged = ((not (Mode =:= pin)) andalso
                (al_len(Items) > 0) andalso
                (al_map_get_or(PrevItems, Idx, "") =:= Items)),
            case ((al_len(Items) =:= 0) orelse al_truthy(Unchanged)) of
                true ->
                    xal_xif_refine_plan(
                        al_wrap((Idx + 1)),
                        Mode,
                        Pins,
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
                        PrevItems,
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
                    Src = case CachedSrc of
                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                        _ ->
                            xal_read_matching_source(P, H16)
                    end,
                    Nprev = case (Mode =:= pin) of
                        true -> PrevItems;
                        false -> al_put(PrevItems, Idx, Items)
                    end,
                    {values, Hkey, _May} = xal_iface_header_key(Src, H16),
                    Xp = xal_xif_path(CacheDir, CompKey, xal_hash16_multi(["xifr3", Hkey, Items])),
                    Txt = xal_read_authentic(Secret, Xp),
                    case al_truthy(Txt) of
                        true ->
                            xal_xif_refine_plan(
                                al_wrap((Idx + 1)),
                                Mode,
                                Pins,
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
                                Nprev,
                                Jobs,
                                al_cons([Idx | al_cons(hit, Txt)], Plan)
                            );
                        false ->
                            xal_xif_refine_plan(
                                al_wrap((Idx + 1)),
                                Mode,
                                Pins,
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
                                Nprev,
                                al_cons(al_vec([
                                    iface,
                                    CompilerBin,
                                    P,
                                    Items,
                                    al_vec([CacheDir, Idx, H16, al_car(OrigPaths)]),
                                    Xp,
                                    al_car(Sizes),
                                    Secret
                                ]), Jobs),
                                al_cons([Idx | al_cons(miss, Xp)], Plan)
                            )
                    end
            end
    end.

%% Whether a unit's interface carries the Wave-T14 `(__xa_tgen_retry)` marker: its templates could not expand without
%% sibling metas, so its interface is re-derived with them like any other sibling-dependent unit.
% -spec xal_xif_tgen_retry_p(xal_strlist()) -> boolean().
xal_xif_tgen_retry_p(Metas) ->
    case (Metas =:= nil orelse Metas =:= []) of
        true -> nil;
        false -> case al_truthy(string_eq_at(al_car(Metas), 0, "(__xa_tgen_retry")) of
            true -> true;
            false -> xal_xif_tgen_retry_p(al_cdr(Metas))
        end
    end.

%% Parse every planned refined interface (authenticating misses just written) into the index->interface map,
%% tracking whether any unit's parsed interface changed.
% !caps: (!fs-ro !try)
xal_xif_refine_load(Plan, Imap, Secret, Changed) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> {values, Imap, nil, Changed};
        false ->
            Idx = al_car(al_car(Plan)),
            Ent = al_cdr(al_car(Plan)),
            Txt = case (al_car(Ent) =:= hit) of
                true -> al_cdr(Ent);
                false -> xal_read_authentic(Secret, al_cdr(Ent))
            end,
            case (Txt =:= nil orelse Txt =:= []) of
                true -> {values, nil, ("Cannot read refined module interface: " ++ al_cdr(Ent)), nil};
                false ->
                    {values, Rec, Perr} = xal_xif_parse(Txt),
                    case al_truthy(Perr) of
                        true -> {values, nil, (Perr ++ ": refined interface"), nil};
                        false ->
                            Old = maps:get(Idx, Imap, nil),
                            xal_xif_refine_load(
                                al_cdr(Plan),
                                al_put(Imap, Idx, Rec),
                                Secret,
                                case Changed of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        (not (Old =:= Rec))
                                end
                            )
                    end
            end
    end.

%% Run one planned interface re-derivation round (`mode` 'pin or 'rest) and load its interfaces into `imap`.
% !caps: (!io !fs !exec !actors !try)
xal_xif_refine_round(Mode, Pins, Imap, Ictx, Sums, OrigPaths, Paths, Hashes, Sizes, CompKey, CacheDir, CompilerBin, Secret, SrcMap, PrevItems, Nw) ->
    {values, Jobs, Plan, Nprev} = xal_xif_refine_plan(
        0,
        Mode,
        Pins,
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
        PrevItems,
        nil,
        nil
    ),
    case (Plan =:= nil orelse Plan =:= []) of
        true -> {values, Imap, nil, nil, Nprev};
        false ->
            Jerr = xal_run_compile_jobs(Jobs, Nw),
            case al_truthy(Jerr) of
                true -> {values, nil, Jerr, nil, Nprev};
                false ->
                    {values, Imap2, Lerr, Changed} = xal_xif_refine_load(Plan, Imap, Secret, nil),
                    {values, Imap2, Lerr, Changed, Nprev}
            end
    end.

%% Fixed-point sibling-interface refinement loop converging multi-hop cross-unit imports and alias chains; fails closed if max-rounds is reached while still changing.
% !caps: (!io !fs !exec !actors !try)
xal_xif_refine_fp(Round, MaxRounds, Pins, Imap, Ictx, Sums, OrigPaths, Paths, Hashes, Sizes, CompKey, CacheDir, CompilerBin, Secret, SrcMap, PrevItems, Nw) ->
    case (Round >= MaxRounds) of
        true -> {values, nil, ("Link error: XIF1 interface refinement did not converge within " ++ al_str(MaxRounds) ++ " rounds")};
        false ->
            {values, Imap1, Err, Changed, Nprev} = xal_xif_refine_round(
                rest,
                Pins,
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
                PrevItems,
                Nw
            ),
            case al_truthy(Err) of
                true -> {values, nil, Err};
                false -> case (not al_truthy(Changed)) of
                    true -> {values, Imap1, nil};
                    false -> xal_xif_refine_fp(
                        al_wrap((Round + 1)),
                        MaxRounds,
                        Pins,
                        Imap1,
                        xal_xif_context(Imap1, xal_list_len(Paths), #{}),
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
                        Nprev,
                        Nw
                    )
                end
            end
    end.

%% Interface phase 2 (N-01/N-02): a unit's isolated interface parses its struct/data fields and sibling imports without
%% sibling `type` aliases, struct names, or module interfaces, while its compile sees them; re-derive such interfaces to
%% a fixed point with exactly the sibling metas the unit's compile receives so dependents get the same raw-f64/raw-i64
%% layout, single-field arity, and qualified imported types. When some unit's isolated ADT tag bases are not the
%% whole-program ones, a pins-only round first gives every unit its whole-program bases, so refinement never collides.
% !caps: (!io !fs !exec !actors !try)
xal_xif_refine(Imap, Ictx, Sums, OrigPaths, Paths, Hashes, Sizes, CompKey, CacheDir, CompilerBin, Secret, SrcMap, Nw) ->
    N = xal_list_len(Paths),
    MaxRounds = case (N < 8) of
        true -> 12;
        false -> al_wrap((N + 4))
    end,
    Pins = xal_dbase_pins(Imap, N),
    case (al_len(Pins) =:= 0) of
        true ->
            xal_xif_refine_fp(
                0,
                MaxRounds,
                Pins,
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
                #{},
                Nw
            );
        false ->
            {values, Imap1, Perr, _Ch, _Np} = xal_xif_refine_round(
                pin,
                Pins,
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
                #{},
                Nw
            ),
            case al_truthy(Perr) of
                true -> {values, nil, Perr};
                false ->
                    xal_xif_refine_fp(
                        0,
                        MaxRounds,
                        Pins,
                        Imap1,
                        xal_xif_context(Imap1, N, #{}),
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
                        #{},
                        Nw
                    )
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
            true -> bytes_concat(lists:reverse(al_cons(al_sub(M, Start, I), Acc)));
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
                            [Rep | al_cons(al_sub(M, Start, I), Acc)]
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

%% Duplicate-detection kind and display name of one XIF1 'M' metadata record: a module, a struct/data/trait type
%% name, or a (trait, type) impl pair, which two units must never both provide.
% -spec xal_xif_meta_dup_key(string()) -> any().
xal_xif_meta_dup_key(M) ->
    case al_truthy(xal_t15_member_p(xal_t15_meta_head(M), ["__xa_impl_meta2", "__xa_xif_feat"])) of
        true -> nil;
        false -> case (xal_t15_meta_head(M) =:= "__xa_newtype_meta") of
            true -> xal_t21a_dup_key(M);
            false -> case al_truthy(xal_xu_head_p(xal_t15_meta_head(M))) of
                true -> xal_xu_dup_key(M);
                false -> xal_xif_meta_dup_key_1(M)
            end
        end
    end.

%% Duplicate key of a Wave-T11 record (`xal-xif-meta-dup-key`; a meta2 impl is covered by the overlap pass).
% -spec xal_xif_meta_dup_key_1(string()) -> any().
xal_xif_meta_dup_key_1(M) ->
    case (xal_t15_meta_head(M) =:= "__xa_impl_meta") of
        true ->
            R = al_try_parse_lisp(M),
            case (not (al_at(R, 0) =:= ok)) of
                true -> nil;
                false ->
                    Fs = al_at(R, 1),
                    case (not (is_list(Fs) andalso Fs =/= [])) of
                        true -> nil;
                        false ->
                            F = al_car(Fs),
                            case ((is_list(F) andalso F =/= []) andalso
                                (xal_list_len(F) >= 3) andalso
                                is_list(al_nth(1, F)) andalso
                                is_list(al_nth(2, F))) of
                                true -> al_cons("impl", (al_nth(1, F) ++ " for " ++ al_nth(2, F)));
                                false -> nil
                            end
                    end
            end;
        false ->
            Nm = xal_xif_meta_name(M),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> nil;
                false -> case (al_truthy(string_eq_at(M, 0, "(__xa_tgen_meta")) orelse
                    al_truthy(string_eq_at(M, 0, "(__xa_tgen_none"))) of
                    true -> al_cons("tgen", Nm);
                    false -> al_cons(case al_truthy(string_eq_at(M, 0, "(__xa_mod_meta")) of
    true -> "mod";
    false -> "typ"
end, Nm)
                end
            end
    end.

%% Message prefix naming what a cross-unit metadata collision duplicates.
% -spec xal_xif_dup_kind_msg(string()) -> string().
xal_xif_dup_kind_msg(Kind) ->
    case (Kind =:= "mod") of
        true -> "Link error: duplicate module ";
        false -> case (Kind =:= "impl") of
            true -> "Link error: duplicate impl of trait ";
            false -> case (Kind =:= "tgen") of
                true -> "Link error: duplicate constrained generic template ";
                false -> case (Kind =:= "pimpl") of
                    true -> "Link error: duplicate parameterized impl template transport of trait ";
                    false -> case (Kind =:= "tdef") of
                        true -> "Link error: duplicate default method template of trait ";
                        false -> "Link error: duplicate struct/data type "
                    end
                end
            end
        end
    end.

%% Check one unit's module, struct/data/trait type, and impl metadata entries against previously seen owners to
%% reject cross-file module, type, or (trait, type) impl collisions.
% -spec xal_xif_dup_metas(xal_strlist(), integer(), xal_strlist(), #{string() => any()}) -> {any(), #{string() => any()}}.
xal_xif_dup_metas(Ms, Idx, Paths, Seen) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> al_cons(nil, Seen);
        false ->
            M = al_car(Ms),
            Kn = xal_xif_meta_dup_key(M),
            case (Kn =:= nil orelse Kn =:= []) of
                true -> xal_xif_dup_metas(al_cdr(Ms), Idx, Paths, Seen);
                false ->
                    R = xal_t21a_dup_step(M, Kn, Idx, Paths, Seen),
                    case al_truthy(al_car(R)) of
                        true -> R;
                        false -> xal_xif_dup_metas(al_cdr(Ms), Idx, Paths, al_cdr(R))
                    end
            end
    end.

%% `((method . trait) ...)` of every method the `__xa_trait_meta` records of one unit declare.
% -spec xal_xif_trait_methods_of(xal_strlist(), list(any())) -> list(any()).
xal_xif_trait_methods_of(Ms, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> Acc;
        false ->
            M = al_car(Ms),
            H = xal_t15_meta_head(M),
            R = case al_truthy(xal_t15_member_p(H, ["__xa_trait_meta", "__xa_trait_meta2"])) of
                true -> al_try_parse_lisp(M);
                false -> nil
            end,
            F = case ((not (R =:= nil orelse R =:= [])) andalso (al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1))) of
                true -> al_car(al_at(R, 1));
                false -> nil
            end,
            xal_xif_trait_methods_of(
                al_cdr(Ms),
                case (H =:= "__xa_trait_meta2") of
                    true -> xal_t15_trait2_members(F, Acc);
                    false -> case ((is_list(F) andalso F =/= []) andalso (xal_list_len(F) =:= 5) andalso is_list(al_nth(1, F))) of
                        true -> xal_xif_trait_meth_names(al_nth(4, F), al_nth(1, F), Acc);
                        false -> Acc
                    end
                end
            )
    end.

%% Pairs each method name of one trait record's method list with the trait name.
% -spec xal_xif_trait_meth_names(any(), string(), list(any())) -> list(any()).
xal_xif_trait_meth_names(Ms, Tname, Acc) ->
    case (not (is_list(Ms) andalso Ms =/= [])) of
        true -> Acc;
        false ->
            xal_xif_trait_meth_names(
                al_cdr(Ms),
                Tname,
                case (al_pairp(al_car(Ms)) andalso is_list(al_car(al_car(Ms)))) of
                    true -> al_cons(al_cons(al_car(al_car(Ms)), Tname), Acc);
                    false -> Acc
                end
            )
    end.

%% Names of a unit's packed public top-level definitions (an XSG8 summary's u32-length-prefixed name and u32 arity
%% pairs), untyped functions included.
% -spec xal_top_ord_names(string(), integer(), integer(), xal_strlist()) -> xal_strlist().
xal_top_ord_names(Tbin, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, Nm, P1} = xal_read_str_at(Tbin, Pos),
            xal_top_ord_names(Tbin, al_wrap((P1 + 4)), N, al_cons(Nm, Acc))
    end.

%% Records unit `idx` as an owner of every name in `names`.
% -spec xal_xif_add_owners(xal_strlist(), integer(), #{string() => xal_intlist()}) -> #{string() => xal_intlist()}.
xal_xif_add_owners(Names, Idx, Owners) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Owners;
        false ->
            xal_xif_add_owners(
                al_cdr(Names),
                Idx,
                al_put(Owners, al_car(Names), al_cons(Idx, al_map_get_or(Owners, al_car(Names), nil)))
            )
    end.

%% Names of the XIF1 `S` signatures of one unit: its typed functions and the generated struct / ADT helpers
%% (`make-foo`, `foo-p`, `foo-x`, `foo-with-x`, constructors and accessors).
% -spec xal_xif_sig_names(xal_veclist(), xal_strlist()) -> xal_strlist().
xal_xif_sig_names(Sigs, Acc) ->
    case (Sigs =:= nil orelse Sigs =:= []) of
        true -> Acc;
        false -> xal_xif_sig_names(al_cdr(Sigs), al_cons(al_at(al_car(Sigs), 0), Acc))
    end.

%% Owner map of every name some unit defines for its siblings: XIF1 `S` signatures and, from the XSG8 summaries,
%% every public top-level definition.
% -spec xal_xif_owner_map(integer(), integer(), xal_idxvecmap(), xal_veclist(), #{string() => xal_intlist()}) -> any().
xal_xif_owner_map(I, N, Imap, Sums, Owners) ->
    case (I >= N) of
        true -> Owners;
        false ->
            O1 = xal_xif_add_owners(xal_xif_sig_names(al_at(maps:get(I, Imap, nil), 2), nil), I, Owners),
            Tbin = case (is_list(Sums) andalso Sums =/= []) of
                true -> al_at(al_car(Sums), 4);
                false -> ""
            end,
            O2 = case (al_len(Tbin) =:= 0) of
                true -> O1;
                false -> xal_xif_add_owners(xal_top_ord_names(Tbin, 0, al_len(Tbin), nil), I, O1)
            end,
            xal_xif_owner_map(
                al_wrap((I + 1)),
                N,
                Imap,
                case (is_list(Sums) andalso Sums =/= []) of
                    true -> al_cdr(Sums);
                    false -> nil
                end,
                O2
            )
    end.

%% First owner of `nm` other than unit `self`, or -1.
% -spec xal_xif_other_owner(xal_intlist(), integer()) -> integer().
xal_xif_other_owner(Ixs, Self) ->
    case (Ixs =:= nil orelse Ixs =:= []) of
        true -> -1;
        false -> case (not (al_car(Ixs) =:= Self)) of
            true -> al_car(Ixs);
            false -> xal_xif_other_owner(al_cdr(Ixs), Self)
        end
    end.

%% Checks the trait methods of unit `i` against every definition of the other units, every user macro (macros
%% expand across all units through the shared macro prelude and per-unit wave expansion), every unqualified
%% top-level import (`iowners`, which binds a module member in unqualified call position and captures the method),
%% and every binding a module body takes and calls (`sowners`, `xal-scope-owner-map`).
% -spec xal_xif_trait_collide_unit(list(any()), integer(), #{string() => xal_intlist()}, #{string() => integer()}, #{string() => integer()}, #{string() => any()}, xal_strlist()) -> any().
xal_xif_trait_collide_unit(Ms, I, Owners, Mowners, Iowners, Sowners, Paths) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> nil;
        false ->
            M = al_car(al_car(Ms)),
            K = al_map_get_or(Mowners, M, -1),
            Q = al_map_get_or(Iowners, M, -1),
            S = al_map_get_or(Sowners, M, nil),
            J = xal_xif_other_owner(al_map_get_or(Owners, M, nil), I),
            case (K >= 0) of
                true -> ("Link error: trait method " ++ M ++ " of trait " ++ al_cdr(al_car(Ms)) ++ " (in " ++ al_nth(I, Paths) ++ ") collides with the definition of macro " ++ M ++ " in " ++ al_nth(K, Paths));
                false -> case (Q >= 0) of
                    true -> ("Link error: trait method " ++ M ++ " of trait " ++ al_cdr(al_car(Ms)) ++ " (in " ++ al_nth(I, Paths) ++ ") collides with imported name " ++ M ++ " in " ++ al_nth(Q, Paths));
                    false -> case (is_list(S) andalso S =/= []) of
                        true -> ("Link error: trait method " ++ M ++ " of trait " ++ al_cdr(al_car(Ms)) ++ " (in " ++ al_nth(I, Paths) ++ ") collides with " ++ al_cdr(S) ++ " in " ++ al_nth(al_car(S), Paths));
                        false -> case (J >= 0) of
                            true -> ("Link error: trait method " ++ M ++ " of trait " ++ al_cdr(al_car(Ms)) ++ " (in " ++ al_nth(I, Paths) ++ ") collides with the definition of " ++ M ++ " in " ++ al_nth(J, Paths));
                            false -> xal_xif_trait_collide_unit(al_cdr(Ms), I, Owners, Mowners, Iowners, Sowners, Paths)
                        end
                    end
                end
            end
    end.

%% Trait methods resolve by head name in every unit that sees the trait, so a method named like a function another
%% unit defines (a struct or ADT helper, a typed or untyped public function), like a user macro of any wave in any
%% unit (`mowners`), like an unqualified top-level import (`iowners`) or like a module-scope binding a module body
%% calls (`sowners`) would capture calls. Rejects every such pair across the whole manifest, independent of which
%% interfaces each unit pulls.
% -spec xal_xif_trait_collide_check_with(xal_idxvecmap(), xal_veclist(), integer(), xal_strlist(), #{string() => integer()}, #{string() => integer()}, #{string() => any()}) -> any().
xal_xif_trait_collide_check_with(Imap, Sums, N, Paths, Mowners, Iowners, Sowners) ->
    Owners = xal_xif_owner_map(0, N, Imap, Sums, #{}),
    xal_xif_trait_collide_loop(0, N, Imap, Owners, Mowners, Iowners, Sowners, Paths).

%% Wrapper for `xal-xif-trait-collide-check-with` with no unqualified import or module-scope owners.
% -spec xal_xif_trait_collide_check(xal_idxvecmap(), xal_veclist(), integer(), xal_strlist(), #{string() => integer()}) -> any().
xal_xif_trait_collide_check(Imap, Sums, N, Paths, Mowners) ->
    xal_xif_trait_collide_check_with(Imap, Sums, N, Paths, Mowners, #{}, #{}).

%% Walks every unit's trait records for `xal-xif-trait-collide-check-with`.
% -spec xal_xif_trait_collide_loop(integer(), integer(), xal_idxvecmap(), #{string() => xal_intlist()}, #{string() => integer()}, #{string() => integer()}, #{string() => any()}, xal_strlist()) -> any().
xal_xif_trait_collide_loop(I, N, Imap, Owners, Mowners, Iowners, Sowners, Paths) ->
    case (I >= N) of
        true -> nil;
        false ->
            E = xal_xif_trait_collide_unit(
                xal_xif_trait_methods_of(al_at(maps:get(I, Imap, nil), 1), nil),
                I,
                Owners,
                Mowners,
                Iowners,
                Sowners,
                Paths
            ),
            case al_truthy(E) of
                true -> E;
                false -> xal_xif_trait_collide_loop(al_wrap((I + 1)), N, Imap, Owners, Mowners, Iowners, Sowners, Paths)
            end
    end.

%% Tests whether any unit's interface declares a trait.
% -spec xal_xif_any_trait_p(integer(), integer(), xal_idxvecmap()) -> boolean().
xal_xif_any_trait_p(I, N, Imap) ->
    case (I >= N) of
        true -> nil;
        false -> case (not al_null(xal_xif_trait_methods_of(al_at(maps:get(I, Imap, nil), 1), nil))) of
            true -> true;
            false -> xal_xif_any_trait_p(al_wrap((I + 1)), N, Imap)
        end
    end.

%% Lowercase names of the top-level `defmacro` forms of parsed source forms.
% -spec xal_macro_names_loop(list(any()), xal_strlist()) -> xal_strlist().
xal_macro_names_loop(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false -> case (al_pairp(al_car(Forms)) andalso
            is_atom(al_car(al_car(Forms))) andalso
            (not al_null(al_car(al_car(Forms)))) andalso
            (string:lowercase(al_str(al_car(al_car(Forms)))) =:= "defmacro") andalso
            al_pairp(al_cdr(al_car(Forms))) andalso
            is_atom(al_car(al_cdr(al_car(Forms)))) andalso
            (not al_null(al_car(al_cdr(al_car(Forms)))))) of
            true -> xal_macro_names_loop(
                al_cdr(Forms),
                al_cons(string:lowercase(al_str(al_car(al_cdr(al_car(Forms))))), Acc)
            );
            false -> xal_macro_names_loop(al_cdr(Forms), Acc)
        end
    end.

%% Top-level `defmacro` names of one unit source (nil when it mentions none or does not parse: its compile reports
%% that), after any `#!` line; uses `xal-may-have-defmacro-p` so uppercase and `|...|`-escaped spellings are caught.
% -spec xal_src_macro_names(string()) -> xal_strlist().
xal_src_macro_names(Src) ->
    case (not al_truthy(xal_may_have_defmacro_p(Src))) of
        true -> nil;
        false ->
            N = al_len(Src),
            R = al_try_parse_lisp(al_sub(Src, xal_skip_shebang(Src, N), N)),
            case (al_at(R, 0) =:= ok) of
                true -> xal_macro_names_loop(al_at(R, 1), nil);
                false -> nil
            end
    end.

%% Merges all `(name -> unit-idx)` entries from `src` into `dst`.
% -spec xal_merge_owner_map(#{string() => integer()}, #{string() => integer()}) -> #{string() => integer()}.
xal_merge_owner_map(Src, Dst) ->
    case (al_len(Src) =:= 0) of
        true -> Dst;
        false -> xal_merge_owner_keys(maps:keys(Src), Src, Dst)
    end.

%% Parses the authenticated leading `;; xao-xme-meta: ((macs...) (imps...))` line of an `.xme` file, returning
%% `(macs . imps)` or `nil` when missing or malformed.
% -spec xal_parse_xme_meta(string()) -> any().
xal_parse_xme_meta(Txt) ->
    case (not al_truthy(string_eq_at(Txt, 0, ";; xao-xme-meta: "))) of
        true -> nil;
        false ->
            Nl = bytes_find_byte(Txt, 17, 10),
            case (Nl < 0) of
                true -> nil;
                false ->
                    R = al_try_parse_lisp(al_sub(Txt, 17, Nl)),
                    case ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1)) andalso al_null(al_cdr(al_at(R, 1)))) of
                        true ->
                            Hdr = al_car(al_at(R, 1)),
                            case ((is_list(Hdr) andalso Hdr =/= []) andalso
                                al_pairp(al_cdr(Hdr)) andalso
                                al_null(al_cdr(al_cdr(Hdr))) andalso
                                al_truthy(xal_xif_str_list_p(al_car(Hdr))) andalso
                                al_truthy(xal_xif_str_list_p(al_car(al_cdr(Hdr))))) of
                                true -> al_cons(al_car(Hdr), al_car(al_cdr(Hdr)));
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Records each `(xao-pre-item <uid> (defmacro <name> ...))` of a parsed macro prelude into `acc`.
% -spec xal_prelude_macro_owners_loop(list(any()), integer(), #{string() => integer()}) -> #{string() => integer()}.
xal_prelude_macro_owners_loop(Items, NUnits, Acc) ->
    case (not (is_list(Items) andalso Items =/= [])) of
        true -> Acc;
        false ->
            It = al_car(Items),
            case ((is_list(It) andalso It =/= []) andalso
                is_atom(al_car(It)) andalso
                (not al_null(al_car(It))) andalso
                (string:lowercase(al_str(al_car(It))) =:= "xao-pre-item") andalso
                al_pairp(al_cdr(It)) andalso
                is_number(al_car(al_cdr(It))) andalso
                (al_car(al_cdr(It)) >= 0) andalso
                (al_car(al_cdr(It)) < NUnits) andalso
                al_pairp(al_cdr(al_cdr(It))) andalso
                al_null(al_cdr(al_cdr(al_cdr(It))))) of
                true ->
                    Form = al_nth(2, It),
                    case ((is_list(Form) andalso Form =/= []) andalso
                        is_atom(al_car(Form)) andalso
                        (not al_null(al_car(Form))) andalso
                        (string:lowercase(al_str(al_car(Form))) =:= "defmacro") andalso
                        al_pairp(al_cdr(Form)) andalso
                        is_atom(al_nth(1, Form)) andalso
                        (not al_null(al_nth(1, Form)))) of
                        true ->
                            xal_prelude_macro_owners_loop(
                                al_cdr(Items),
                                NUnits,
                                al_put(Acc, string:lowercase(al_str(al_nth(1, Form))), al_car(al_cdr(It)))
                            );
                        false -> xal_prelude_macro_owners_loop(al_cdr(Items), NUnits, Acc)
                    end;
                false -> xal_prelude_macro_owners_loop(al_cdr(Items), NUnits, Acc)
            end
    end.

%% Adds every macro from the extracted manifest prelude `pre-txt` (wave-generated macros included) to `acc`.
% -spec xal_prelude_macro_owners(string(), integer(), #{string() => integer()}) -> #{string() => integer()}.
xal_prelude_macro_owners(PreTxt, NUnits, Acc) ->
    case (al_len(PreTxt) =:= 0) of
        true -> Acc;
        false ->
            R = al_try_parse_lisp(PreTxt),
            case (al_at(R, 0) =:= ok) of
                true -> xal_prelude_macro_owners_loop(al_at(R, 1), NUnits, Acc);
                false -> Acc
            end
    end.

%% Macro owner map of the unit sources: each top-level `defmacro` name to the index of a unit defining it. Read only
%% when some unit declares a trait.
% !caps: !fs-ro
% -spec xal_macro_owner_map(xal_strlist(), integer(), #{string() => integer()}) -> any().
xal_macro_owner_map(Paths, I, Acc) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> Acc;
        false ->
            Src = read_file(al_car(Paths)),
            xal_macro_owner_map(
                al_cdr(Paths),
                al_wrap((I + 1)),
                case is_list(Src) of
                    true -> xal_put_owner(xal_src_macro_names(Src), I, Acc);
                    false -> Acc
                end
            )
    end.

%% Records every `(__xa_mod_meta mname exps ...)` export list from one unit's XIF1 metas into `acc`.
% -spec xal_xif_mod_exps_of(xal_strlist(), #{string() => xal_strlist()}) -> #{string() => xal_strlist()}.
xal_xif_mod_exps_of(Ms, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> Acc;
        false ->
            M = al_car(Ms),
            R = case al_truthy(string_eq_at(M, 0, "(__xa_mod_meta")) of
                true -> al_try_parse_lisp(M);
                false -> nil
            end,
            F = case ((not (R =:= nil orelse R =:= [])) andalso (al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1))) of
                true -> al_car(al_at(R, 1));
                false -> nil
            end,
            xal_xif_mod_exps_of(
                al_cdr(Ms),
                case ((is_list(F) andalso F =/= []) andalso
                    (xal_list_len(F) =:= 6) andalso
                    is_list(al_nth(1, F)) andalso
                    al_truthy(xal_xif_str_list_p(al_nth(2, F)))) of
                    true -> al_put(Acc, string:lowercase(al_nth(1, F)), al_nth(2, F));
                    false -> Acc
                end
            )
    end.

%% Collects `module-name -> exported-names` from all units' XIF1 metas in `imap`.
% -spec xal_imap_mod_exports(integer(), integer(), xal_idxvecmap(), #{string() => xal_strlist()}) -> #{string() => xal_strlist()}.
xal_imap_mod_exports(I, N, Imap, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xal_imap_mod_exports(
                al_wrap((I + 1)),
                N,
                Imap,
                xal_xif_mod_exps_of(al_at(maps:get(I, Imap, nil), 1), Acc)
            )
    end.

%% Records every `(mname exps ...)` entry of `(xao-pre-mods (...))` into `acc`.
% -spec xal_pre_mod_entries(list(any()), #{string() => xal_strlist()}) -> #{string() => xal_strlist()}.
xal_pre_mod_entries(Ents, Acc) ->
    case (not (is_list(Ents) andalso Ents =/= [])) of
        true -> Acc;
        false ->
            E = al_car(Ents),
            xal_pre_mod_entries(
                al_cdr(Ents),
                case ((is_list(E) andalso E =/= []) andalso
                    (xal_list_len(E) =:= 5) andalso
                    is_list(al_nth(0, E)) andalso
                    al_truthy(xal_xif_str_list_p(al_nth(1, E)))) of
                    true -> al_put(Acc, string:lowercase(al_nth(0, E)), al_nth(1, E));
                    false -> Acc
                end
            )
    end.

%% Adds module export lists carried in `(xao-pre-mods ...)` of a parsed macro prelude into `acc`.
% -spec xal_prelude_mod_exports_loop(list(any()), #{string() => xal_strlist()}) -> #{string() => xal_strlist()}.
xal_prelude_mod_exports_loop(Items, Acc) ->
    case (not (is_list(Items) andalso Items =/= [])) of
        true -> Acc;
        false ->
            It = al_car(Items),
            case ((is_list(It) andalso It =/= []) andalso
                is_atom(al_car(It)) andalso
                (not al_null(al_car(It))) andalso
                (string:lowercase(al_str(al_car(It))) =:= "xao-pre-mods") andalso
                al_pairp(al_cdr(It)) andalso
                al_null(al_cdr(al_cdr(It))) andalso
                al_pairp(al_car(al_cdr(It)))) of
                true -> xal_prelude_mod_exports_loop(al_cdr(Items), xal_pre_mod_entries(al_car(al_cdr(It)), Acc));
                false -> xal_prelude_mod_exports_loop(al_cdr(Items), Acc)
            end
    end.

%% Collects module export lists from `pre-txt` (covering macro-only modules omitted from `.xme` XIFs).
% -spec xal_prelude_mod_exports(string(), #{string() => xal_strlist()}) -> #{string() => xal_strlist()}.
xal_prelude_mod_exports(PreTxt, Acc) ->
    case (al_len(PreTxt) =:= 0) of
        true -> Acc;
        false ->
            R = al_try_parse_lisp(PreTxt),
            case (al_at(R, 0) =:= ok) of
                true -> xal_prelude_mod_exports_loop(al_at(R, 1), Acc);
                false -> Acc
            end
    end.

%% Lowercases symbol elements of an `(import m :only (...))` list onto `acc`.
% -spec xal_sym_names_lower(list(any()), xal_strlist()) -> xal_strlist().
xal_sym_names_lower(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false -> case (is_atom(al_car(Xs)) andalso (not al_null(al_car(Xs)))) of
            true -> xal_sym_names_lower(al_cdr(Xs), al_cons(string:lowercase(al_str(al_car(Xs))), Acc));
            false -> xal_sym_names_lower(al_cdr(Xs), Acc)
        end
    end.

%% Prepends all elements of `xs` onto `acc`.
% -spec xal_str_prepend(xal_strlist(), xal_strlist()) -> xal_strlist().
xal_str_prepend(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xal_str_prepend(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Scans `(import <mod> ...)` options, returning `(has-as has-only . only-syms)`.
% -spec xal_import_opts(list(any()), boolean(), boolean(), list(any())) -> any().
xal_import_opts(Opts, HasAs, HasOnly, OnlySyms) ->
    case (not (is_list(Opts) andalso Opts =/= [])) of
        true -> [HasAs | al_cons(HasOnly, OnlySyms)];
        false -> case (is_atom(al_car(Opts)) andalso (not al_null(al_car(Opts))) andalso al_pairp(al_cdr(Opts))) of
            true -> K = string:lowercase(al_str(al_car(Opts))),
            case (K =:= ":as") of
                true -> xal_import_opts(al_cdr(al_cdr(Opts)), true, HasOnly, OnlySyms);
                false -> case (K =:= ":only") of
                    true -> xal_import_opts(al_cdr(al_cdr(Opts)), HasAs, true, al_car(al_cdr(Opts)));
                    false -> xal_import_opts(al_cdr(Opts), HasAs, HasOnly, OnlySyms)
                end
            end;
            false -> xal_import_opts(al_cdr(Opts), HasAs, HasOnly, OnlySyms)
        end
    end.

%% `(name . "imported <mod>/<name>")` of each name the unqualified `(import ...)` clauses of a module body bind.
% -spec xal_mod_import_names(list(any()), #{string() => xal_strlist()}, list(any())) -> list(any()).
xal_mod_import_names(Body, ModExps, Acc) ->
    case (not (is_list(Body) andalso Body =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Body),
            xal_mod_import_names(
                al_cdr(Body),
                ModExps,
                case ((xal_form_head(F) =:= "import") andalso
                    al_pairp(al_cdr(F)) andalso
                    is_atom(al_car(al_cdr(F))) andalso
                    (not al_null(al_car(al_cdr(F))))) of
                    true ->
                        Tname = string:lowercase(al_str(al_car(al_cdr(F)))),
                        Op = xal_import_opts(al_cdr(al_cdr(F)), nil, nil, nil),
                        Names = case al_truthy(al_car(Op)) of
                            true -> nil;
                            false -> case al_truthy(al_car(al_cdr(Op))) of
                                true -> xal_sym_names_lower(al_cdr(al_cdr(Op)), nil);
                                false -> al_map_get_or(ModExps, Tname, nil)
                            end
                        end,
                        xal_imported_descs(Names, Tname, Acc);
                    false -> Acc
                end
            )
    end.

%% Pairs each name of `names` with its `imported <mod>/<name>` description.
% -spec xal_imported_descs(xal_strlist(), string(), list(any())) -> list(any()).
xal_imported_descs(Names, Tname, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            xal_imported_descs(
                al_cdr(Names),
                Tname,
                al_cons(al_cons(al_car(Names), ("imported " ++ Tname ++ "/" ++ al_car(Names))), Acc)
            )
    end.

%% Enforce that every module and struct/data/type name across the manifest is defined by at most one unit.
% -spec xal_xif_dup_check(integer(), integer(), xal_idxvecmap(), xal_strlist(), #{string() => any()}) -> any().
xal_xif_dup_check(I, N, Imap, Paths, Seen) ->
    case (I >= N) of
        true -> xal_xu_coherence(N, Imap, Paths);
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
                al_put(Tmap, al_car(Trigs), al_cons(Idx, al_map_get_or(Tmap, al_car(Trigs), nil)))
            )
    end.

%% Index XIF1 typed/unique function signatures by full name and by module prefix (supporting hierarchical modules a/b/fn).
% -spec xal_xif_index_sigs(xal_veclist(), integer(), xal_vecmap(), #{string() => xal_strlist()}) -> list().
xal_xif_index_sigs(Sigs, Idx, Smap, Msmap) ->
    case (Sigs =:= nil orelse Sigs =:= []) of
        true -> al_vec([Smap, Msmap]);
        false ->
            Sg = al_car(Sigs),
            Nm = al_at(Sg, 0),
            Sl = xal_xif_last_slash(Nm, 0, al_len(Nm), -1),
            Nms = case (Sl > 0) of
                true -> al_put(Msmap, al_sub(Nm, 0, Sl), al_cons(Nm, al_map_get_or(Msmap, al_sub(Nm, 0, Sl), nil)));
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

%% Interface context vec: 0:imap 1:trig-map 2:sig-map 3:module-prefix sig-name map 4:stdlib-override set 5:pins 6:t21-info
% -spec xal_xif_context(xal_idxvecmap(), integer(), xal_strset()) -> list().
xal_xif_context(Imap, N, Ovr) ->
    Ix = xal_xif_index_loop(0, N, Imap, #{}, #{}, #{}),
    al_vec([Imap, al_at(Ix, 0), al_at(Ix, 1), al_at(Ix, 2), Ovr, nil, xal_t21a_build_info(Imap)]).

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

%% Record a referenced sibling XIF1 signature name when owned by a different unit, validating its producer's t21 marker.
% -spec xal_xif_add_sig(string(), integer(), list(), xal_strset()) -> xal_strset().
xal_xif_add_sig(Nm, Self, Ictx, Sigs) ->
    Rec = maps:get(Nm, al_at(Ictx, 2), nil),
    case (al_truthy(Rec) andalso (not (al_at(Rec, 0) =:= Self))) of
        true ->
            xal_t21a_chk_producer(al_at(Rec, 0), Ictx),
            al_put(Sigs, Nm, true);
        false -> Sigs
    end.

%% Record all sibling XIF1 signature names exported by an imported module.
% -spec xal_xif_add_sig_names(xal_strlist(), integer(), list(), xal_strset()) -> xal_strset().
xal_xif_add_sig_names(Names, Self, Ictx, Sigs) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Sigs;
        false -> xal_xif_add_sig_names(al_cdr(Names), Self, Ictx, xal_xif_add_sig(al_car(Names), Self, Ictx, Sigs))
    end.

%% Look up unit indices triggered by `tok` (also matching the base type name when `tok` carries a `!` or `&` prefix).
% -spec xal_xif_trig_idxs(string(), #{string() => xal_intlist()}) -> xal_intlist().
xal_xif_trig_idxs(Tok, Tmap) ->
    Hit = al_map_get_or(Tmap, Tok, nil),
    case ((Hit =:= nil orelse Hit =:= []) andalso
        (al_len(Tok) > 1) andalso
        ((al_at(Tok, 0) =:= 33) orelse (al_at(Tok, 0) =:= 38))) of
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
                xal_xif_add_sig(Tok, Self, Ictx, Sigs)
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
                xal_xif_add_sig_names(al_map_get_or(al_at(Ictx, 3), M, nil), Self, Ictx, Sigs)
            )
    end.

%% Format all referenced sibling units' metadata S-expressions into (xif-meta ...) entries, validating each producer.
% -spec xal_xif_meta_items(xal_intlist(), list(), xal_strlist()) -> xal_strlist().
xal_xif_meta_items(Idxs, Ictx, Acc) ->
    case (Idxs =:= nil orelse Idxs =:= []) of
        true -> Acc;
        false ->
            xal_t21a_chk_producer(al_car(Idxs), Ictx),
            xal_xif_meta_items(
                al_cdr(Idxs),
                Ictx,
                xal_xif_meta_items_one(al_at(maps:get(al_car(Idxs), al_at(Ictx, 0), nil), 1), Acc)
            )
    end.

%% Wrap each public raw metadata S-expression from one sibling unit in an '(xif-meta ...)' form, skipping linker-only private __xa_data_base
%% reservations and the Wave-T14 __xa_tgen_retry marker.
% -spec xal_xif_meta_items_one(xal_strlist(), xal_strlist()) -> xal_strlist().
xal_xif_meta_items_one(Metas, Acc) ->
    case (Metas =:= nil orelse Metas =:= []) of
        true -> Acc;
        false -> case (al_truthy(string_eq_at(al_car(Metas), 0, "(__xa_data_base")) orelse
            al_truthy(string_eq_at(al_car(Metas), 0, "(__xa_tgen_retry"))) of
            true -> xal_xif_meta_items_one(al_cdr(Metas), Acc);
            false -> xal_xif_meta_items_one(al_cdr(Metas), al_cons(("(xif-meta " ++ al_car(Metas) ++ ")\n"), Acc))
        end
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
                al_cons(bytes_concat(["(xif-sig ", format_sexp(al_car(Names)), " ", al_str(al_at(R, 1)), " ", al_at(R, 2), ")\n"]), Acc)
            )
    end.

%% Pair each fixnum unit index with a dummy value so xal-sort-by-car-fx can sort indices.
% -spec xal_xif_pairs(xal_intlist(), list(xal_intpair())) -> list(xal_intpair()).
xal_xif_pairs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xal_xif_pairs(al_cdr(Xs), al_cons(al_cons(al_car(Xs), 0), Acc))
    end.

%% Extract the sorted fixnum unit indices back out of dummy-paired tuples.
% -spec xal_xif_cars(list({A, B}), list(A)) -> list(A).
xal_xif_cars(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xal_xif_cars(al_cdr(Xs), al_cons(al_car(al_car(Xs)), Acc))
    end.

%% Sort a list of unit indices ascending for deterministic XIF1 metadata ordering and cache keys.
% -spec xal_xif_sort_fx(xal_intlist()) -> xal_intlist().
xal_xif_sort_fx(Xs) ->
    xal_xif_cars(xal_sort_by_car_fx(xal_xif_pairs(Xs, nil)), nil).

%% Explicit-stack walk collecting the lowercased names of every non-nil symbol in a parsed S-expression.
% -spec xal_xif_syms_loop(any(), xal_strlist()) -> xal_strlist().
xal_xif_syms_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            case (is_list(X) andalso X =/= []) of
                true -> xal_xif_syms_loop([al_car(X) | al_cons(al_cdr(X), al_cdr(Stk))], Acc);
                false -> case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
                    true -> xal_xif_syms_loop(al_cdr(Stk), al_cons(string:lowercase(al_str(X)), Acc));
                    false -> xal_xif_syms_loop(al_cdr(Stk), Acc)
                end
            end
    end.

%% The same walk, also taking string atoms as names. A Wave-T9C trait or impl record spells its trait, its
%% target type and its methods as strings, and they are exactly the triggers of every unit that declares or
%% implements that trait, so pulling one of those records must pull all of them: a unit that sees only some
%% of the program's impls would dispatch differently depending on manifest order.
% -spec xal_xif_syms_str_loop(any(), xal_strlist()) -> xal_strlist().
xal_xif_syms_str_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            case (is_list(X) andalso X =/= []) of
                true -> xal_xif_syms_str_loop([al_car(X) | al_cons(al_cdr(X), al_cdr(Stk))], Acc);
                false -> case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
                    true -> xal_xif_syms_str_loop(al_cdr(Stk), al_cons(string:lowercase(al_str(X)), Acc));
                    false -> case (is_list(X) andalso (al_len(X) > 0)) of
                        true -> xal_xif_syms_str_loop(al_cdr(Stk), al_cons(string:lowercase(X), Acc));
                        false -> xal_xif_syms_str_loop(al_cdr(Stk), Acc)
                    end
                end
            end
    end.

%% Trigger tokens of one pulled metadata or stub text: symbols everywhere, and the string-spelled names of a
%% Wave-T9C trait or impl record as well.
% -spec xal_xif_meta_trig_syms(string()) -> xal_strlist().
xal_xif_meta_trig_syms(Txt) ->
    R = al_try_parse_lisp(Txt),
    case (not (al_at(R, 0) =:= ok)) of
        true -> nil;
        false -> case (al_truthy(string_eq_at(Txt, 0, "(__xa_trait_meta")) orelse
            al_truthy(string_eq_at(Txt, 0, "(__xa_impl_meta"))) of
            true -> xal_xif_syms_str_loop([al_at(R, 1)], nil);
            false -> xal_xif_syms_loop([al_at(R, 1)], nil)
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
            al_cons(al_at(maps:get(al_car(Snames), Smap, nil), 2), Acc)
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
        true -> al_cons(Mods, Texts);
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
        true -> al_cons(Mods, Texts);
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
            R = xal_xif_closure_add(xal_xif_meta_trig_syms(al_car(Texts)), Self, Ictx, Mods, al_cdr(Texts)),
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
                al_cons(bytes_concat(["(xif-ustd ", format_sexp(al_car(Names)), ")\n"]), Acc)
            )
    end.

%% Metadata texts of a set of pulled sibling units, in index order.
% -spec xal_xif_mods_metas(xal_intlist(), xal_idxvecmap(), xal_strlist()) -> xal_strlist().
xal_xif_mods_metas(Idxs, Imap, Acc) ->
    case (Idxs =:= nil orelse Idxs =:= []) of
        true -> Acc;
        false -> xal_xif_mods_metas(al_cdr(Idxs), Imap, (al_at(maps:get(al_car(Idxs), Imap, nil), 1) ++ Acc))
    end.

%% Add the mangled impl-helper names of one `__xa_impl_meta` text that some sibling unit actually defines.
% -spec xal_xif_impl_names_of(string(), xal_vecmap(), xal_strset()) -> xal_strset().
xal_xif_impl_names_of(M, Smap, Acc) ->
    R = al_try_parse_lisp(M),
    case (not (al_at(R, 0) =:= ok)) of
        true -> Acc;
        false ->
            Fs = al_at(R, 1),
            F = case (is_list(Fs) andalso Fs =/= []) of
                true -> al_car(Fs);
                false -> nil
            end,
            case ((is_list(F) andalso F =/= []) andalso (xal_list_len(F) >= 4)) of
                true -> xal_xif_impl_names_loop(al_nth(3, F), Smap, Acc);
                false -> Acc
            end
    end.

%% Collect each `("<method>" "<mangled>")` pair's mangled name that the manifest's signature map knows.
% -spec xal_xif_impl_names_loop(any(), xal_vecmap(), xal_strset()) -> xal_strset().
xal_xif_impl_names_loop(Ps, Smap, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false ->
            P = al_car(Ps),
            Nm = case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso is_list(al_nth(1, P))) of
                true -> al_nth(1, P);
                false -> nil
            end,
            xal_xif_impl_names_loop(
                al_cdr(Ps),
                Smap,
                case (al_truthy(Nm) andalso maps:is_key(Nm, Smap)) of
                    true -> al_put(Acc, Nm, true);
                    false -> Acc
                end
            )
    end.

%% Fold every `__xa_impl_meta` of the pulled sibling units into the set of mangled impl-helper names.
% -spec xal_xif_impl_names(xal_strlist(), xal_vecmap(), xal_strset()) -> xal_strset().
xal_xif_impl_names(Metas, Smap, Acc) ->
    case (Metas =:= nil orelse Metas =:= []) of
        true -> Acc;
        false ->
            xal_xif_impl_names(
                al_cdr(Metas),
                Smap,
                case al_truthy(string_eq_at(al_car(Metas), 0, "(__xa_impl_meta")) of
                    true -> xal_xif_impl_names_of(al_car(Metas), Smap, Acc);
                    false -> Acc
                end
            )
    end.

%% Encode a sorted name list the way a unit's candidate-reference binary does (u32 length, then bytes).
% -spec xal_xif_names_bin(xal_strlist(), xal_strlist()) -> string().
xal_xif_names_bin(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xal_xif_names_bin(al_cdr(Names), al_cons((bytes_u32(al_len(al_car(Names))) ++ al_car(Names)), Acc))
    end.

%% Sibling units whose metas module `self` pulls (direct triggers from external and locally-pruned tokens, imports, and
%% the transitive meta closure), the sorted sibling signature names it references, the mangled Wave-T9C impl-helper
%% names those units publish plus every name a pulled Wave-T14 template mentions or a pulled refinement mark calls
%% (Wave-T18D), and the externs its link lists declare: `(vec mods snames extra-ref-bin link-map)`. A unit that calls a trait method never spells an impl
%% helper, because Pass B rewrites the call to one only after the linker has fixed the unit's externs and stubs, so
%% those names are added here or the direct dispatch would reach an undeclared symbol.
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
    Tg = xal_tgen_extend(
        Self,
        Ictx,
        xal_xif_meta_closure(Seed, Self, Ictx, al_at(R2, 0)),
        al_at(R2, 1),
        #{},
        0,
        xal_tgen_bin_names(Pbin, 0, al_len(Pbin), #{})
    ),
    Mods = al_at(Tg, 0),
    Mk = xal_xif_mark_sig_names(
        xal_xif_mods_metas(xal_xif_sort_fx(maps:keys(Mods)), al_at(Ictx, 0), nil),
        al_at(Ictx, 2),
        #{}
    ),
    Snames2 = xal_sort_str_list(maps:keys(xal_xif_union_keys(maps:keys(Mk), al_at(Tg, 1)))),
    Impls = xal_sort_str_list(
        maps:keys(xal_xif_impl_names(
            xal_xif_mods_metas(xal_xif_sort_fx(maps:keys(Mods)), al_at(Ictx, 0), nil),
            al_at(Ictx, 2),
            #{}
        ))
    ),
    Xnames = xal_sort_str_list(maps:keys(xal_xif_union_keys(Impls, xal_xif_union_keys(maps:keys(Mk), al_at(Tg, 2))))),
    al_vec([
        Mods,
        case (Impls =:= nil orelse Impls =:= []) of
            true -> Snames2;
            false -> xal_sort_str_list((Impls ++ Snames2))
        end,
        case (Xnames =:= nil orelse Xnames =:= []) of
            true -> "";
            false -> xal_xif_names_bin(Xnames, nil)
        end,
        xal_tgen_link_map(al_at(Tg, 3), #{})
    ]).

%% Adds to `acc` every sibling signature name (a key of `smap`) that the slot-5 refinement predicate of a pulled
%% `__xa_type_meta` calls, so a unit importing a refined alias whose predicate calls a helper of the declaring
%% unit also receives that helper's stub.
% -spec xal_xif_mark_sig_names(xal_strlist(), xal_vecmap(), xal_strset()) -> xal_strset().
xal_xif_mark_sig_names(Metas, Smap, Acc) ->
    case (Metas =:= nil orelse Metas =:= []) of
        true -> Acc;
        false ->
            xal_xif_mark_sig_names(
                al_cdr(Metas),
                Smap,
                case al_truthy(string_eq_at(al_car(Metas), 0, "(__xa_type_meta")) of
                    true ->
                        R = al_try_parse_lisp(al_car(Metas)),
                        case ((al_at(R, 0) =:= ok) andalso
                            al_pairp(al_at(R, 1)) andalso
                            al_pairp(al_car(al_at(R, 1))) andalso
                            (xal_list_len(al_car(al_at(R, 1))) =:= 6) andalso
                            al_pairp(al_nth(5, al_car(al_at(R, 1))))) of
                            true -> xal_xif_mark_syms([al_nth(5, al_car(al_at(R, 1)))], Smap, Acc, 0);
                            false -> Acc
                        end;
                    false -> Acc
                end
            )
    end.

%% Worklist worker of `xal-xif-mark-sig-names` over one mark's nodes (bounded by the mark node budget).
% local
% -spec xal_xif_mark_syms(list(), xal_vecmap(), xal_strset(), integer()) -> xal_strset().
xal_xif_mark_syms(Stk, Smap, Acc, N) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (N > 4096)) of
        true -> Acc;
        false -> case al_pairp(al_car(Stk)) of
            true -> xal_xif_mark_syms(
                [al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))],
                Smap,
                Acc,
                al_wrap((N + 1))
            );
            false -> case (is_atom(al_car(Stk)) andalso
                (not al_null(al_car(Stk))) andalso
                maps:is_key(al_str(al_car(Stk)), Smap)) of
                true -> xal_xif_mark_syms(al_cdr(Stk), Smap, al_put(Acc, al_str(al_car(Stk)), true), al_wrap((N + 1)));
                false -> xal_xif_mark_syms(al_cdr(Stk), Smap, Acc, al_wrap((N + 1)))
            end
        end
    end.

%% A name set holding a list's names and a set's keys.
% -spec xal_xif_union_keys(xal_strlist(), xal_strset()) -> xal_strset().
xal_xif_union_keys(Xs, Set) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Set;
        false -> xal_xif_union_keys(al_cdr(Xs), al_put(Set, al_car(Xs), true))
    end.

%% Only the `(xif-meta ...)` items module `self`'s compile receives grouped by producer (or "" when none), the input of interface phase 2.
% -spec xal_xif_meta_text_for(integer(), string(), string(), string(), list()) -> string().
xal_xif_meta_text_for(Self, Cbin, Pbin, Ibin, Ictx) ->
    xal_t21a_meta_text_for(al_at(xal_xif_mods_for(Self, Cbin, Pbin, Ibin, Ictx), 0), Ictx).

%% Phase-2 sibling items for module `self`. While some unit's isolated interface still names a sibling newtype without
%% the t21 marker only its own phase-2 re-derivation adds (`xal-t21a-any-pending-p`), those producers' groups are
%% marked as this build's own (`xal-t21a-relax-pending`), so mutually dependent units refine in the same round; the
%% strict producer check still runs on the final interfaces every object compile reads (fail closed).
% -spec xal_xif_meta_text_refine(integer(), string(), string(), string(), list()) -> string().
xal_xif_meta_text_refine(Self, Cbin, Pbin, Ibin, Ictx) ->
    xal_xif_meta_text_for(
        Self,
        Cbin,
        Pbin,
        Ibin,
        case al_truthy(xal_t21a_any_pending_p(Ictx)) of
            true -> xal_t21a_relax_pending(Ictx);
            false -> Ictx
        end
    ).

%% Interface item text for module `self` (or "" when it references no sibling interface names)
% -spec xal_xif_text_for(integer(), string(), string(), string(), list()) -> string().
xal_xif_text_for(Self, Cbin, Pbin, Ibin, Ictx) ->
    xal_xif_text_of(xal_xif_mods_for(Self, Cbin, Pbin, Ibin, Ictx), Cbin, Ictx).

%% Interface item text grouped by producer with `(xif-unit ...)` boundaries, from an already computed `xal-xif-mods-for` result.
% -spec xal_xif_text_of(list(), string(), list()) -> string().
xal_xif_text_of(Ms, Cbin, Ictx) ->
    Mods = al_at(Ms, 0),
    Snames = al_at(Ms, 1),
    Ustd = xal_xif_ustd_scan(Cbin, 0, al_len(Cbin), al_at(Ictx, 4), #{}),
    case ((xal_list_len(maps:keys(Mods)) =:= 0) andalso
        (Snames =:= nil orelse Snames =:= []) andalso
        (xal_list_len(maps:keys(Ustd)) =:= 0)) of
        true -> "";
        false -> xal_t21a_text_of(Mods, Snames, Ustd, Ictx)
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
                    false -> al_cons(al_car(Exts), Acc)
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
                al_cons(Dbin, Acc)
            )
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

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


% [Alien pure view (erlang) | 248 fns, 0 structs | 16 effectful]
-module(alien_mod).
-export([xa_json_esc_str/1, xa_trace_fresh_params/3, xa_trace_param_bnds/3, xa_trace_retcnt_defs/4, xa_trace_retcounts/1, xa_cli_val_flag_p/1, xa_cli_no_typecheck_loop/1, xa_cli_no_typecheck_direct_p/0, xa_cli_no_typecheck_p/0, xa_cli_strict_types_loop/1, xa_cli_strict_types_direct_p/0, xa_cli_strict_types_p/0, xa_cflags_with_tc/3, xa_cflags_tc_core/6, xa_cflags_keep11/2, xa_cmod_no_typecheck_p/1, xa_cmod_strict_types_p/1, xa_mt_opts_mk/6, xa_cmod_mt_opts/1, xa_cmod_target_desc/1, xa_cmod_out_obj_p/1, xa_cmod_lib_mode_p/1, xa_cmod_lib_prefix/1, xa_cmod_minos/1, xa_cmod_sdk_ver/1, xa_mt_opts_with_strict_c_abi/2, xa_mt_opts_mk_cli/7, xa_cmod_strict_c_abi_p/1, xa_cflags_with_mt/2, xa_cmod_acr_preempt_p/1, xa_cmod_with_acr_preempt/1, xa_trace_cache_retcounts/1, xa_trace_retcnt/4, xa_trace_result_names/3, xa_wrap_trace_body/5, xa_maybe_trace_fn/4, xa_obj_sym/3, xa_is_local_fn_p/2, xa_fn_lbl_of/3, xa_clo_lbl_of/3, xa_ctx_alloc_slot/1, xa_ctx_alloc_slots/2, xa_ctx_restore_slot/2, xa_cg_int_into/3, xa_cg_int_fix_into/3, xa_cg_int/2, xa_cg_str_into/3, xa_cg_str/2, xa_cg_sym_lit_into/3, xa_cg_sym_lit/2, xa_init_syms_buf/3, xa_init_bigs_buf/3, xa_init_qenv_lbl/3, xa_init_preintern_qelems/5, xa_init_preintern_qmap/5, xa_init_preintern_qvec/5, xa_init_preintern_qlist/5, xa_init_preintern_qval/5, xa_init_preintern_quotes/6, xa_init_emit_str_buf/4, xa_init_qval_atom_p/1, xa_init_emit_qmap_buf/4, xa_init_emit_qvec_loop_buf/5, xa_init_emit_qvec_buf/4, xa_init_emit_qvec_heap_buf/5, xa_init_emit_qvec_heap_loop_buf/6, xa_init_emit_qlist_cons_buf/5, xa_init_emit_qlist_buf/4, xa_init_emit_qval_dst/5, xa_init_emit_qval_buf/4, xa_init_par_quotes_loop/5, xa_init_par_quote_chunk/1, xa_init_split_wquos/6, xa_init_mk_qtasks/5, xa_init_merge_qchunks/7, xa_init_stream_seq_quotes/5, xa_init_stream_par_quotes/8, xa_init_build_qval/3, xa_init_build_qmap/3, xa_init_build_qvec_loop/4, xa_init_build_qvec/3, xa_init_build_qvec_heap/4, xa_init_build_qvec_heap_loop/5, xa_init_build_qvec0_in/2, xa_qpair_split/2, xa_init_qlist_cons_loop/4, xa_init_build_qlist_spine/3, xa_init_quotes_loop/3, xa_emit_init_topcode/4, xa_emit_data_globs/3, xa_emit_data_bigslots/3, xa_emit_data_quoslots/3, xa_emit_data_symslots/3, xa_emit_data_symstrs/3, xa_emit_data_bigstrs/3, xa_emit_data_strs/3, xa_emit_data_fnclos/3, xa_build_name_set/2, xa_filter_export_names/3, xa_export_names_for/1, xa_export_uniq_p/2, xa_host_export_filter/3, xa_host_export_names_for/1, xa_jit_export_uniq_loop/2, xa_check_jit_export_uniq/1, xa_emit_data_exports_body/3, xa_emit_exports_term_onto/1, xa_emit_exports_btbl_term_onto/1, xa_parse_uint_until/6, xa_skip_digits/3, xa_skip_chunk_pfx/3, xa_parse_lam_btbl_fid/2, xa_emit_data_lam_btbl_loop/3, xa_emit_data_prof_loop/3, xa_emit_data_prof_table/2, xa_air_pool_qwords/2, xa_air_pool_qwords_find/2, xa_air_pool_qwords_copy/3, xa_air_pool_raw_data_loop/4, xa_air_pool_raw_data_aliases/3, xa_air_pool_raw_data/1, xa_build_user_data_opts/3, xa_emit_data_btbl/2, xa_build_user_data/1, xa_build_user_data_pooled/1, xa_build_user_data_shaken/2, xa_peephole_for_mod/2, xa_take_drop/3, xa_par_reset_code/1, xa_par_collect_str_defs/3, xa_par_stream_fn/3, xa_par_add_event_defs/3, xa_par_pack_cacc/4, xa_push_nops/2, xa_par_shift_defs/3, xa_par_unpack_pvec/7, xa_par_merge_intern_map/2, xa_par_push_vec/3, xa_par_preintern_case_key/2, xa_par_preintern_case_keys/2, xa_par_preintern_case_cls/3, xa_par_preintern_node/3, xa_par_preintern_loop/2, xa_par_preintern_defuns/2, xa_par_merge_chunks_range/18, xa_par_merge_chunks_opts/17, xa_o2_precheck_applies_p/1, xa_air_run_deferred_chk/1, xa_o2_precheck_types_with/2, xa_compile_air_a64_to_jit/3, xa_compile_air_a64_to_jit_sandbox/4, xa_compile_air_x64_to_jit/3, xa_compile_air_x64_to_jit_sandbox/4, xa_jit_host_kind/2, xa_jit_aln_std_roots/2, xa_jit_aln_demand_shake/3, xa_jit_aln_ffi_p/1, xa_jit_aln_scan_insts/4, xa_jit_aln_scan_blks/4, xa_jit_aln_scan_fns/2, xa_jit_aln_qtag/1, xa_jit_aln_qspine/2, xa_jit_aln_qmap_entries/2, xa_jit_aln_qv_ok_p/1, xa_jit_aln_tvec_loop/3, xa_jit_aln_data_ok_p/1, xa_jit_aln_whole_p/2, xa_jit_aln_compile_x64/4, xa_jit_aln_par_min/0, xa_jit_compile/3, xa_jit_compile_demand/4, xa_sbx_push_kids/8, xa_sbx_head_is/2, xa_sbx_arith_head_p/1, xa_sbx_msg_shape/0, xa_sbx_msg_cost/0, xa_sbx_step/7, xa_sbx_depth_loop/5, xa_sbx_check_depth/1, xa_jit_compile_sandbox/4, xa_jit_ext_table/2, xa_jit_x64_emit/6, xa_jit_x64_from_cmod/3, xa_jit_x64_compile/3, xa_jit_aln_fe_mod/1, xa_jit_aln_prep_fast/3, xa_jit_aln_chk_prep/1, xa_jit_aln_canon/5, xa_jit_aln_diag/2, xa_jit_aln_diag_chunk/5, xa_jit_aln_need_union/3, xa_jit_aln_diag_whole_p/3, xa_jit_aln_diag_par/2, xa_jit_aln_chk_unique/1, xa_jit_aln_checked_compile/6, xa_jit_aln_mod_weight/4, xa_jit_aln_overlap_worth_p/2, xa_jit_aln_overlap/6, xa_umac_fw_len/2, xa_umac_fw_bind_one/2, xa_umac_fw_bind_ps/2, xa_umac_fw_pat_lex/2, xa_umac_fmr_out/4, xa_fev_plen_lim/3, xa_fev_plen/2, xa_fev_safe_equal/2, xa_fev_safe_member/3, xa_fev_apply_bi/4, xa_umac_fw_ids_put/2, xa_umac_fw_mgc/3, xa_umac_fw_arg_ok_p/3, xa_umac_fchk_out_l/8, xa_umac_cmap_syms/2, xa_umac_syms_in_next/5]).
-export_type([xa_comp_str_list/0, xa_comp_str_pair/0, xa_comp_u64_map/0, xa_comp_alist/2, xa_comp_str_alist/1, xa_comp_fx_alist/1, xa_comp_pred/1]).

%% List of strings used across compiler-driver symbol, export, and path tables.
-type xa_comp_str_list() :: list(string()).

%% Pair of strings used for compiler-driver name/label mappings.
-type xa_comp_str_pair() :: {string(), string()}.

%% Map from string labels or symbols to 64-bit offsets or indices.
-type xa_comp_u64_map() :: #{string() => integer()}.

%% Generic association list mapping keys of type `k` to values of type `v`.
-type xa_comp_alist(K, V) :: list({K, V}).

%% String-keyed association list alias for compiler-driver tables.
-type xa_comp_str_alist(V) :: list({string(), V}).

%% Fixnum-keyed association list alias for compiler-driver tables.
-type xa_comp_fx_alist(V) :: list({integer(), V}).

%% Checked unary predicate function type used by compiler-driver filters.
-type xa_comp_pred(A) :: fun((A) -> boolean()).

%% Escape a string for embedding in a JSON literal (delegating to `xa-std-jx-loop`).
xa_json_esc_str(S) ->
    xa_std_jx_loop(S, 0, al_len(S), nil).

%% Generate synthetic `__xa_tr_pN` parameter names so `--trace` instrumentation never collides with user parameter names.
xa_trace_fresh_params(Params, Idx, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_trace_fresh_params(al_cdr(Params), (Idx + 1), al_cons(al_sym(("__xa_tr_p" ++ al_str(Idx))), Acc))
    end.

%% Build `((orig-param __xa_tr_pN) ...)` `let` bindings restoring user parameter names inside a traced wrapper body.
xa_trace_param_bnds(Params, Tparams, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_trace_param_bnds(
                al_cdr(Params),
                al_cdr(Tparams),
                al_cons([al_car(Params), al_car(Tparams)], Acc)
            )
    end.

%% Reuse AIR's return-arity analysis on the uninstrumented functions. A
%% dynamic tail call reserves all result slots so its caller can still bind
%% any of the values, including the nils supplied for unavailable slots.
xa_trace_retcnt_defs(Names, Funs, Declarations, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Name = al_car(Names),
            Fn = xa_sb_get_val(Name, Funs),
            Body = al_nth(3, Fn),
            ExternP = (Body =:= nil orelse Body =:= []),
            Params = xa_param_names_list(al_nth(2, Fn), nil),
            ScalarP = (xa_sb_get_val(Name, Declarations) =:= 1),
            Arity = case (al_truthy(ExternP) andalso (not al_truthy(ScalarP))) of
                true -> -1;
                false -> 1
            end,
            Item = [
                Name,
                nil,
                Arity,
                0,
                Body,
                nil,
                nil,
                nil,
                case ExternP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ScalarP end,
                Params
            ],
            xa_trace_retcnt_defs(al_cdr(Names), Funs, Declarations, al_cons(Item, Acc))
    end.

%% Run AIR's return-arity fixed-point analysis across the module so `--trace` wrappers preserve multi-value returns.
xa_trace_retcounts(Mod) ->
    Funs = xa_cmod_xcmfuns(Mod),
    Declarations = xa_nth_safe(5, xa_cmod_cflags(Mod)),
    Defs = xa_trace_retcnt_defs(
        case (Funs =:= nil orelse Funs =:= []) of
            true -> nil;
            false -> maps:keys(Funs)
        end,
        Funs,
        Declarations,
        nil
    ),
    Seed = xa_air_l_fnsigs_to_retmap_defs(Defs, #{}),
    xa_air_l_retcnt_fp_loop(Defs, Seed, al_wrap((xa_list_len(Defs) + 2))).

%% Test whether a compiler runtime flag consumes the following argv element as its value.
xa_cli_val_flag_p(A) ->
    xa_str_in(
        A,
        "--call",
        "--args",
        "--arg",
        "--int-arg",
        "--file-arg",
        "--file-arg2",
        "--aln-file-arg",
        "--aln-manifest",
        "--out",
        "--out-elf",
        "--out-elf-hex",
        "--out-elf-raw",
        "--jit-aln",
        "--gc-size",
        "--gc-thresh",
        "-s",
        "--bench",
        "--repl-init",
        "--repl-step",
        "--repl-reply",
        "--turn-sep",
        "--script-file"
    ).

%% Scan an argv tail (excluding `argv[0]`) before `--` for `--no-typecheck`, skipping values of value-taking flags.
xa_cli_no_typecheck_loop(Argv) ->
    case al_null((is_list(Argv) andalso Argv =/= [])) of
        true -> nil;
        false ->
            A = al_car(Argv),
            case (A =:= "--") of
                true -> nil;
                false -> case (A =:= "--no-typecheck") of
                    true -> true;
                    false -> case al_truthy(xa_cli_val_flag_p(A)) of
                        true -> Rest = al_cdr(Argv),
                        case (is_list(Rest) andalso Rest =/= []) of
                            true -> xa_cli_no_typecheck_loop(al_cdr(Rest));
                            false -> nil
                        end;
                        false -> xa_cli_no_typecheck_loop(al_cdr(Argv))
                    end
                end
            end
    end.

%% Check the live compiler process argv (skipping `argv[0]`) for `--no-typecheck` directly (safe inside sandbox compile mode 1).
% !caps: !io
xa_cli_no_typecheck_direct_p() ->
    Av = sys_argv(),
    case (is_list(Av) andalso Av =/= []) of
        true -> xa_cli_no_typecheck_loop(al_cdr(Av));
        false -> nil
    end.

%% Check the compiler process argv (skipping `argv[0]`) for `--no-typecheck`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
% !caps: (!io !try)
xa_cli_no_typecheck_p() ->
    R = al_try(fun() -> sys_argv() end),
    case ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1))) of
        true -> xa_cli_no_typecheck_loop(al_cdr(al_at(R, 1)));
        false -> nil
    end.

%% Scan an argv tail (excluding `argv[0]`) before `--` for `--strict-types`, skipping values of value-taking flags.
xa_cli_strict_types_loop(Argv) ->
    case al_null((is_list(Argv) andalso Argv =/= [])) of
        true -> nil;
        false ->
            A = al_car(Argv),
            case (A =:= "--") of
                true -> nil;
                false -> case (A =:= "--strict-types") of
                    true -> true;
                    false -> case al_truthy(xa_cli_val_flag_p(A)) of
                        true -> Rest = al_cdr(Argv),
                        case (is_list(Rest) andalso Rest =/= []) of
                            true -> xa_cli_strict_types_loop(al_cdr(Rest));
                            false -> nil
                        end;
                        false -> xa_cli_strict_types_loop(al_cdr(Argv))
                    end
                end
            end
    end.

%% Check the live compiler process argv (skipping `argv[0]`) for `--strict-types` directly (safe inside sandbox compile mode 1).
% !caps: !io
xa_cli_strict_types_direct_p() ->
    Av = sys_argv(),
    case (is_list(Av) andalso Av =/= []) of
        true -> xa_cli_strict_types_loop(al_cdr(Av));
        false -> nil
    end.

%% Check the compiler process argv (skipping `argv[0]`) for `--strict-types`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
% !caps: (!io !try)
xa_cli_strict_types_p() ->
    R = al_try(fun() -> sys_argv() end),
    case ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1))) of
        true -> xa_cli_strict_types_loop(al_cdr(al_at(R, 1)));
        false -> nil
    end.

%% Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5, slot 7 (`pend`), slot 9 (`mt-opts`), slot 10 (`acr-preempt`), and slot 11.
xa_cflags_with_tc(Cflags, NoTc, StrictTc) ->
    Pend = xa_nth_safe(7, Cflags),
    Mt = xa_nth_safe(9, Cflags),
    Acr = xa_nth_safe(10, Cflags),
    case ((NoTc =:= nil orelse NoTc =:= []) andalso (StrictTc =:= nil orelse StrictTc =:= [])) of
        true -> Cflags;
        false -> xa_cflags_keep11(xa_cflags_tc_core(Cflags, NoTc, StrictTc, Pend, Mt, Acr), Cflags)
    end.

%% Slots 0..10 of `cflags` with `no-tc`/`strict-tc` applied (xa-cflags-with-tc re-attaches slot 11 afterwards).
xa_cflags_tc_core(Cflags, NoTc, StrictTc, Pend, Mt, Acr) ->
    case (not (Acr =:= nil orelse Acr =:= [])) of
        true -> [
            xa_nth_safe(0, Cflags),
            xa_nth_safe(1, Cflags),
            xa_nth_safe(2, Cflags),
            xa_nth_safe(3, Cflags),
            xa_nth_safe(4, Cflags),
            xa_nth_safe(5, Cflags),
            (not (NoTc =:= nil orelse NoTc =:= [])),
            Pend,
            (not (StrictTc =:= nil orelse StrictTc =:= [])),
            Mt,
            Acr
        ];
        false -> case (not (Mt =:= nil orelse Mt =:= [])) of
            true -> [
                xa_nth_safe(0, Cflags),
                xa_nth_safe(1, Cflags),
                xa_nth_safe(2, Cflags),
                xa_nth_safe(3, Cflags),
                xa_nth_safe(4, Cflags),
                xa_nth_safe(5, Cflags),
                (not (NoTc =:= nil orelse NoTc =:= [])),
                Pend,
                (not (StrictTc =:= nil orelse StrictTc =:= [])),
                Mt
            ];
            false -> case (StrictTc =:= nil orelse StrictTc =:= []) of
                true -> case (Pend =:= nil orelse Pend =:= []) of
                    true ->
                        [
                            xa_nth_safe(0, Cflags),
                            xa_nth_safe(1, Cflags),
                            xa_nth_safe(2, Cflags),
                            xa_nth_safe(3, Cflags),
                            xa_nth_safe(4, Cflags),
                            xa_nth_safe(5, Cflags),
                            true
                        ];
                    false ->
                        [
                            xa_nth_safe(0, Cflags),
                            xa_nth_safe(1, Cflags),
                            xa_nth_safe(2, Cflags),
                            xa_nth_safe(3, Cflags),
                            xa_nth_safe(4, Cflags),
                            xa_nth_safe(5, Cflags),
                            true,
                            Pend
                        ]
                end;
                false -> [
                    xa_nth_safe(0, Cflags),
                    xa_nth_safe(1, Cflags),
                    xa_nth_safe(2, Cflags),
                    xa_nth_safe(3, Cflags),
                    xa_nth_safe(4, Cflags),
                    xa_nth_safe(5, Cflags),
                    (not (NoTc =:= nil orelse NoTc =:= [])),
                    Pend,
                    true
                ]
            end
        end
    end.

%% `ncf` with slot 11 (the `fp-contract=fast` key) of the original `cf` re-attached, padding with nil; `ncf` itself when
%% `cf` has no slot 11, so every rebuilder keeps the default flag list (and every object) byte-identical.
xa_cflags_keep11(Ncf, Cf) ->
    K = xa_nth_safe(11, Cf),
    case (K =:= nil orelse K =:= []) of
        true -> Ncf;
        false -> xa_xao_cflags_put11(Ncf, 0, K, nil)
    end.

%% Report whether static type checking is disabled on `mod` (`cflags` slot 6 = `no-tc`).
xa_cmod_no_typecheck_p(Mod) ->
    (not al_null(xa_nth_safe(6, xa_cmod_cflags(Mod)))).

%% Report whether strict static type checking is enabled on `mod` (`cflags` slot 8 = `strict-tc`, unless `no-tc` is set).
xa_cmod_strict_types_p(Mod) ->
    Cf = xa_cmod_cflags(Mod),
    (al_null(xa_nth_safe(6, Cf)) andalso (not al_null(xa_nth_safe(8, Cf)))).

%% Construct a frozen multi-target/object-mode options record stored in `cflags` slot 9.
xa_mt_opts_mk(TgtDesc, OutObjP, LibModeP, LibPrefix, Minos, SdkVer) ->
    [TgtDesc, OutObjP, LibModeP, LibPrefix, Minos, SdkVer].

%% Return the optional multi-target options record from `mod` (`cflags` slot 9), or nil for stock static ELF64.
xa_cmod_mt_opts(Mod) ->
    xa_nth_safe(9, xa_cmod_cflags(Mod)).

%% Return the active target descriptor for `mod` (defaulting to x86-64-linux when unset).
xa_cmod_target_desc(Mod) ->
    Mo = xa_cmod_mt_opts(Mod),
    case ((is_list(Mo) andalso Mo =/= []) andalso (not al_null(al_nth(0, Mo)))) of
        true -> al_nth(0, Mo);
        false -> xa_tgt_lookup("x86-64-linux")
    end.

%% Return non-nil when `mod` is compiling to a relocatable object file (--out-obj).
xa_cmod_out_obj_p(Mod) ->
    Mo = xa_cmod_mt_opts(Mod),
    ((is_list(Mo) andalso Mo =/= []) andalso (not al_null(al_nth(1, Mo)))).

%% Return non-nil when `mod` is compiling in C-callable library mode (--lib).
xa_cmod_lib_mode_p(Mod) ->
    Mo = xa_cmod_mt_opts(Mod),
    ((is_list(Mo) andalso Mo =/= []) andalso (not al_null(al_nth(2, Mo)))).

%% Return the --lib-prefix identifier string for `mod` (default "").
xa_cmod_lib_prefix(Mod) ->
    Mo = xa_cmod_mt_opts(Mod),
    case ((is_list(Mo) andalso Mo =/= []) andalso is_list(al_nth(3, Mo))) of
        true -> al_nth(3, Mo);
        false -> ""
    end.

%% Return the packed Apple LC_BUILD_VERSION minos value for `mod` (0 if unset).
xa_cmod_minos(Mod) ->
    Mo = xa_cmod_mt_opts(Mod),
    case ((is_list(Mo) andalso Mo =/= []) andalso is_number(al_nth(4, Mo))) of
        true -> al_nth(4, Mo);
        false -> 0
    end.

%% Return the packed Apple LC_BUILD_VERSION sdk value for `mod` (0 = n/a if unset).
xa_cmod_sdk_ver(Mod) ->
    Mo = xa_cmod_mt_opts(Mod),
    case ((is_list(Mo) andalso Mo =/= []) andalso is_number(al_nth(5, Mo))) of
        true -> al_nth(5, Mo);
        false -> 0
    end.

%% Return `mt-opts` with slot 7 (`strict-c-abi`) set when `strict-p` is non-nil, preserving slots 0..6; else `mo` unchanged.
xa_mt_opts_with_strict_c_abi(Mo, StrictP) ->
    case (StrictP =:= nil orelse StrictP =:= []) of
        true -> Mo;
        false ->
            [
                case (is_list(Mo) andalso Mo =/= []) of
                    true -> xa_nth_safe(0, Mo);
                    false -> nil
                end,
                case (is_list(Mo) andalso Mo =/= []) of
                    true -> xa_nth_safe(1, Mo);
                    false -> nil
                end,
                case (is_list(Mo) andalso Mo =/= []) of
                    true -> xa_nth_safe(2, Mo);
                    false -> nil
                end,
                case (is_list(Mo) andalso Mo =/= []) of
                    true -> xa_nth_safe(3, Mo);
                    false -> ""
                end,
                case (is_list(Mo) andalso Mo =/= []) of
                    true -> xa_nth_safe(4, Mo);
                    false -> 0
                end,
                case (is_list(Mo) andalso Mo =/= []) of
                    true -> xa_nth_safe(5, Mo);
                    false -> 0
                end,
                case (is_list(Mo) andalso Mo =/= []) of
                    true -> xa_nth_safe(6, Mo);
                    false -> nil
                end,
                true
            ]
    end.

%% Construct `mt-opts` with optional AArch64 LSE/dotprod overrides and CLI `--strict-c-abi` flag attached.
% !caps: (!io !try)
xa_mt_opts_mk_cli(TgtDesc, OutObjP, LibModeP, LibPrefix, Minos, SdkVer, LseMode) ->
    xa_be_a64_mt_opts_with_dotprod(
        xa_mt_opts_with_strict_c_abi(
            xa_be_a64_mt_opts_with_lse(
                xa_mt_opts_mk(TgtDesc, OutObjP, LibModeP, LibPrefix, Minos, SdkVer),
                LseMode
            ),
            xa_ffi_cli_strict_c_abi_p()
        ),
        xa_be_a64_cli_dotprod_p()
    ).

%% Return non-nil when `--strict-c-abi` is active on `mod` (`mt-opts` slot 7).
xa_cmod_strict_c_abi_p(Mod) ->
    Mo = xa_cmod_mt_opts(Mod),
    ((is_list(Mo) andalso Mo =/= []) andalso (not al_null(xa_nth_safe(7, Mo)))).

%% Return `cflags` with slot 9 (`mt-opts`) attached while preserving slots 0..8, slot 10 (`acr-preempt`) and slot 11.
xa_cflags_with_mt(Cflags, MtOpts) ->
    case (MtOpts =:= nil orelse MtOpts =:= []) of
        true -> Cflags;
        false ->
            Acr = xa_nth_safe(10, Cflags),
            xa_cflags_keep11(
                case (not (Acr =:= nil orelse Acr =:= [])) of
                    true ->
                        [
                            xa_nth_safe(0, Cflags),
                            xa_nth_safe(1, Cflags),
                            xa_nth_safe(2, Cflags),
                            xa_nth_safe(3, Cflags),
                            xa_nth_safe(4, Cflags),
                            xa_nth_safe(5, Cflags),
                            xa_nth_safe(6, Cflags),
                            xa_nth_safe(7, Cflags),
                            xa_nth_safe(8, Cflags),
                            MtOpts,
                            Acr
                        ];
                    false ->
                        [
                            xa_nth_safe(0, Cflags),
                            xa_nth_safe(1, Cflags),
                            xa_nth_safe(2, Cflags),
                            xa_nth_safe(3, Cflags),
                            xa_nth_safe(4, Cflags),
                            xa_nth_safe(5, Cflags),
                            xa_nth_safe(6, Cflags),
                            xa_nth_safe(7, Cflags),
                            xa_nth_safe(8, Cflags),
                            MtOpts
                        ]
                end,
                Cflags
            )
    end.

%% Report whether ACR preemption is active on `mod` (`cflags` slot 10).
xa_cmod_acr_preempt_p(Mod) ->
    (not al_null(xa_nth_safe(10, xa_cmod_cflags(Mod)))).

%% Return `mod` with `cflags` slot 10 (`acr-preempt`) set while preserving slots 0..9 and slot 11.
xa_cmod_with_acr_preempt(Mod) ->
    Cf = xa_cmod_cflags(Mod),
    xa_cmod_set_cflags(
        Mod,
        xa_cflags_keep11(
            [
                xa_nth_safe(0, Cf),
                xa_nth_safe(1, Cf),
                xa_nth_safe(2, Cf),
                xa_nth_safe(3, Cf),
                xa_nth_safe(4, Cf),
                xa_nth_safe(5, Cf),
                xa_nth_safe(6, Cf),
                xa_nth_safe(7, Cf),
                xa_nth_safe(8, Cf),
                xa_nth_safe(9, Cf),
                true
            ],
            Cf
        )
    ).

%% Compute and cache per-function return-value counts in `cflags` once when `--trace` is active.
xa_trace_cache_retcounts(Mod) ->
    case al_null(xa_cmod_trace_fn(Mod)) of
        true -> Mod;
        false ->
            Cf = xa_cmod_cflags(Mod),
            xa_cmod_set_cflags(
                Mod,
                xa_cflags_keep11(
                    xa_cflags_with_tc(
                        [
                            al_nth(0, Cf),
                            al_nth(1, Cf),
                            al_nth(2, Cf),
                            al_nth(3, Cf),
                            xa_trace_retcounts(Mod),
                            xa_nth_safe(5, Cf),
                            nil,
                            xa_nth_safe(7, Cf)
                        ],
                        xa_nth_safe(6, Cf),
                        xa_nth_safe(8, Cf)
                    ),
                    Cf
                )
            )
    end.

%% Query the number of return value lanes a traced function can produce (1 for scalar, or inferred MV capacity).
xa_trace_retcnt(Name, Params, Body, Mod) ->
    case (xa_cmod_declared_retcnt(Name, Mod) =:= 1) of
        true -> 1;
        false ->
            Cached = xa_nth_safe(4, xa_cmod_cflags(Mod)),
            Counts = case (Cached =:= nil orelse Cached =:= []) of
                true -> xa_trace_retcounts(Mod);
                false -> Cached
            end,
            xa_air_l_retcnt_capacity(xa_air_l_infer_fn_retcnt(Body, xa_param_names_list(Params, nil), Counts))
    end.

%% Generate synthetic `__xa_tr_rN` local variable names to capture all return lanes of a traced function.
xa_trace_result_names(N, Idx, Acc) ->
    case (Idx >= N) of
        true -> lists:reverse(Acc);
        false -> xa_trace_result_names(N, al_wrap((Idx + 1)), al_cons(al_sym(("__xa_tr_r" ++ al_str(Idx))), Acc))
    end.

%% Rewrite a function body into a `--trace` wrapper that times execution and logs JSON `TRACE {...}` to stderr while preserving MV returns.
xa_wrap_trace_body(Fname, Params, Tparams, Body, Retcnt) ->
    Pbnds = xa_trace_param_bnds(Params, Tparams, nil),
    BodyExpr = case (Pbnds =:= nil orelse Pbnds =:= []) of
        true -> case (Body =:= nil orelse Body =:= []) of
            true -> nil;
            false -> case al_null(al_cdr(Body)) of
                true -> al_car(Body);
                false -> ['let' | al_cons(nil, Body)]
            end
        end;
        false -> case (Body =:= nil orelse Body =:= []) of
            true -> ['let', Pbnds, nil];
            false -> ['let' | al_cons(Pbnds, Body)]
        end
    end,
    Efn = xa_json_esc_str(Fname),
    Results = xa_trace_result_names(Retcnt, 0, nil),
    Primary = al_car(Results),
    Emit = [
        'print-err',
        [
            cat,
            ("TRACE {\"fn\":\"" ++ (Efn ++ "\",\"args\":")),
            [
                cat,
                '__xa_tr_args',
                [
                    cat,
                    ",\"ret\":",
                    [
                        cat,
                        ['xa-std-json-str', ['format-sexp', Primary]],
                        [cat, ",\"ns\":", [cat, [str, ['-', ['sys-time-ns'], '__xa_tr_t0']], "}"]]
                    ]
                ]
            ]
        ]
    ],
    ResultExpr = case (Retcnt =:= 1) of
        true -> ['let', [[Primary, BodyExpr]], Emit, Primary];
        false -> ['mv-let', Results, BodyExpr, Emit, al_cons(values, Results)]
    end,
    [
        [
            'let',
            [['__xa_tr_args', ['xa-std-json-str', ['format-sexp', al_cons(list, Tparams)]]]],
            ['let', [['__xa_tr_t0', ['sys-time-ns']]], ResultExpr]
        ]
    ].

%% Wrap a function's parameters and body with `--trace` logging if its name matches the active trace filter.
xa_maybe_trace_fn(Fname, Params, Body, Mod) ->
    case al_truthy(xa_trace_matches_p(xa_cmod_trace_fn(Mod), Fname)) of
        true ->
            Tparams = xa_trace_fresh_params(Params, 0, nil),
            Retcnt = xa_trace_retcnt(Fname, Params, Body, Mod),
            al_cons(Tparams, xa_wrap_trace_body(Fname, Params, Tparams, Body, Retcnt));
        false -> al_cons(Params, Body)
    end.

%% Build a module-scoped or XAO-prefixed internal symbol label for literals, strings, symbols, or quotes.
xa_obj_sym(Pfx, Id, Mod) ->
    Op = xa_cmod_xcmobjpfx(Mod),
    case (al_len(Op) =:= 0) of
        true -> (Pfx ++ al_str(Id));
        false -> xa_cat3(Op, Pfx, al_str(Id))
    end.

%% Check whether a function name is module-private (`defun-local`/`def-`) in the current compilation unit.
xa_is_local_fn_p(Fname, Mod) ->
    Hit = xa_sb_get(Fname, xa_cmod_xcmlocals(Mod)),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false -> al_cdr(Hit)
    end.

%% Resolve the assembly/link label for a function entry point in standalone or XAO object-module mode.
xa_fn_lbl_of(Fid, Fname, Mod) ->
    Op = xa_cmod_xcmobjpfx(Mod),
    case (al_len(Op) =:= 0) of
        true -> ("xfn_" ++ al_str(Fid));
        false -> case al_truthy(xa_is_local_fn_p(Fname, Mod)) of
            true -> xa_cat3(Op, "xfn:", Fname);
            false -> ("xfn:" ++ Fname)
        end
    end.

%% Resolve the static closure-object label for a top-level function in standalone or XAO object-module mode.
xa_clo_lbl_of(Fid, Fname, Mod) ->
    Op = xa_cmod_xcmobjpfx(Mod),
    case (al_len(Op) =:= 0) of
        true -> ("xclo_" ++ al_str(Fid));
        false -> case al_truthy(xa_is_local_fn_p(Fname, Mod)) of
            true -> xa_cat3(Op, "xclo:", Fname);
            false -> ("xclo:" ++ Fname)
        end
    end.

%% Reserve one stack spill slot in the function context and advance the high-water max-slot watermark.
xa_ctx_alloc_slot(Ctx) ->
    S = xa_fnctx_xfcslot(Ctx),
    Ns = (S + 1),
    Mx = xa_max2(xa_fnctx_xfcmaxslot(Ctx), Ns),
    Nctx = xa_fnctx_upd(Ctx, ':slot', Ns, ':maxslot', Mx),
    al_cons(S, Nctx).

%% Reserve a contiguous run of stack spill slots in the function context and update the max-slot watermark.
xa_ctx_alloc_slots(Cnt, Ctx) ->
    S = xa_fnctx_xfcslot(Ctx),
    Ns = (S + Cnt),
    Mx = xa_max2(xa_fnctx_xfcmaxslot(Ctx), Ns),
    Nctx = xa_fnctx_upd(Ctx, ':slot', Ns, ':maxslot', Mx),
    al_cons(S, Nctx).

%% Rewind the active stack-slot cursor after a scoped subexpression while preserving the max-slot watermark.
xa_ctx_restore_slot(Saved, Ctx) ->
    xa_fnctx_upd(Ctx, ':slot', Saved).

%% Materialize an integer literal into a target register, using a tagged fixnum immediate or an interned bignum load.
xa_cg_int_into(N, Reg, Mod) ->
    case al_truthy(xa_fixnum_fits(N)) of
        true -> xa_cg_int_fix_into(N, Reg, Mod);
        false ->
            Pair = xa_cmod_intern_big(al_str(N), Mod),
            Bid = al_car(Pair),
            Mod2 = al_cdr(Pair),
            Lbl = xa_obj_sym("xbig_", Bid, Mod2),
            xa_emit(Mod2, mov_rrip(Reg, Lbl))
    end.

%% Load a small integer literal as a shifted tagged fixnum (n * 8) directly into a register.
xa_cg_int_fix_into(N, Reg, Mod) ->
    N8 = (N * 8),
    xa_emit(Mod, mov_ri(Reg, N8)).

%% Materialize an integer literal into the primary result register rax.
xa_cg_int(N, Mod) ->
    xa_cg_int_into(N, 0, Mod).

%% Materialize a string literal into a register, loading the static empty-string singleton or an interned tagged string pointer.
xa_cg_str_into(S, Reg, Mod) ->
    case (al_len(S) =:= 0) of
        true -> xa_emit(Mod, mov_rrip(Reg, "rt_val_empty_str"));
        false ->
            Pair = xa_cmod_intern_str(S, Mod),
            Sid = al_car(Pair),
            Mod2 = al_cdr(Pair),
            Lbl = xa_obj_sym("xstr_", Sid, Mod2),
            Mod3 = xa_emit(Mod2, lea_rip(Reg, Lbl)),
            xa_emit(Mod3, add_ri(Reg, 2))
    end.

%% Materialize a string literal into rax.
xa_cg_str(S, Mod) ->
    xa_cg_str_into(S, 0, Mod).

%% Materialize a case-folded symbol literal into a register from the interned symbol table or rt_val_t.
xa_cg_sym_lit_into(Sname, Reg, Mod) ->
    Low = string:lowercase(Sname),
    case (Low =:= "t") of
        true -> xa_emit(Mod, mov_rrip(Reg, "rt_val_t"));
        false ->
            Pair = xa_cmod_intern_sym(Low, Mod),
            Sid = al_car(Pair),
            Mod2 = al_cdr(Pair),
            Lbl = xa_obj_sym("xsym_", Sid, Mod2),
            xa_emit(Mod2, mov_rrip(Reg, Lbl))
    end.

%% Materialize a symbol literal into rax.
xa_cg_sym_lit(Sname, Mod) ->
    xa_cg_sym_lit_into(Sname, 0, Mod).

%% Emit startup code interning every module symbol literal directly onto a reverse IR accumulator without copying `mod`.
xa_init_syms_buf(Symord, Objpfx, Buf) ->
    case (Symord =:= nil orelse Symord =:= []) of
        true -> Buf;
        false ->
            Ent = al_car(Symord),
            Sid = al_car(Ent),
            Nm = al_cdr(Ent),
            Idstr = al_str(Sid),
            Slbl = case (al_len(Objpfx) =:= 0) of
                true -> ("xsym_" ++ Idstr);
                false -> xa_cat3(Objpfx, "xsym_", Idstr)
            end,
            Nlbl = case (al_len(Objpfx) =:= 0) of
                true -> ("xsymn_" ++ Idstr);
                false -> xa_cat3(Objpfx, "xsymn_", Idstr)
            end,
            B1 = xa_asm(Buf, lea_rip(7, Nlbl), mov_ri(6, al_len(Nm)), call("rt_intern_buf"), mov_ripr(Slbl, 0)),
            xa_init_syms_buf(al_cdr(Symord), Objpfx, B1)
    end.

%% Emit startup code parsing every module bignum literal directly onto a reverse IR accumulator without copying `mod`.
xa_init_bigs_buf(Bigord, Objpfx, Buf) ->
    case (Bigord =:= nil orelse Bigord =:= []) of
        true -> Buf;
        false ->
            Ent = al_car(Bigord),
            Bid = al_car(Ent),
            Dec = al_cdr(Ent),
            Idstr = al_str(Bid),
            Blbl = case (al_len(Objpfx) =:= 0) of
                true -> ("xbig_" ++ Idstr);
                false -> xa_cat3(Objpfx, "xbig_", Idstr)
            end,
            Nlbl = case (al_len(Objpfx) =:= 0) of
                true -> ("xbign_" ++ Idstr);
                false -> xa_cat3(Objpfx, "xbign_", Idstr)
            end,
            B1 = xa_asm(Buf, lea_rip(7, Nlbl), mov_ri(6, al_len(Dec)), call("rt_cstr_to_num"), mov_ripr(Blbl, 0)),
            xa_init_bigs_buf(al_cdr(Bigord), Objpfx, B1)
    end.

%% Format a quote/literal data label from prefix, numeric id, and optional XAO object prefix.
xa_init_qenv_lbl(Pfx, Id, Objpfx) ->
    case (al_len(Objpfx) =:= 0) of
        true -> (Pfx ++ al_str(Id));
        false -> xa_cat3(Objpfx, Pfx, al_str(Id))
    end.

%% Pre-intern literals inside elements of a quoted list or vector while tracking max spill slot and node weight.
xa_init_preintern_qelems(Xs, Slot, Maxs, W, Mod) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [Maxs, W, Mod];
        false ->
            R = xa_init_preintern_qval(al_car(Xs), Slot, Maxs, W, Mod),
            xa_init_preintern_qelems(al_cdr(Xs), Slot, al_nth(0, R), al_nth(1, R), al_nth(2, R))
    end.

%% Pre-intern a quoted map literal's key-value pair list in exact `xa-init-build-qmap` order.
xa_init_preintern_qmap(Pairs, Slot, Maxs, W, Mod) ->
    xa_init_preintern_qval(Pairs, Slot, Maxs, al_wrap((W + 2)), Mod).

%% Pre-intern a quoted vector literal's elements and compute exact stack-slot watermark: a staged literal
%% (`xa-init-qvec-staged-p`) holds its `n` elements in slots `slot..slot+n-1`, an in-place one only its heap vector in
%% `slot`, and its elements build above those slots.
xa_init_preintern_qvec(Elems, Slot, Maxs, W, Mod) ->
    case (xa_chk_plen(Elems, 0) < 0) of
        true -> error("Malformed vector literal: improper argument list");
        false ->
            N = xa_list_len(Elems),
            case (N =:= 0) of
                true -> [Maxs, al_wrap((W + 3)), Mod];
                false ->
                    Slot1 = case al_truthy(xa_init_qvec_staged_p(Slot, N)) of
                        true -> al_wrap((Slot + N));
                        false -> al_wrap((Slot + 1))
                    end,
                    Max1 = case (Slot1 > Maxs) of
                        true -> Slot1;
                        false -> Maxs
                    end,
                    xa_init_preintern_qelems(Elems, Slot1, Max1, al_wrap((W + 3)), Mod)
            end
    end.

%% Pre-intern a quoted list spine (tail first, then elements right-to-left) matching `xa-init-build-qlist-spine` exactly.
xa_init_preintern_qlist(Qv, Slot, Maxs, W, Mod) ->
    Sp = xa_qpair_split(Qv, nil),
    Revs = al_car(Sp),
    Tail = al_cdr(Sp),
    Slot1 = al_wrap((Slot + 1)),
    Max1 = case (Slot1 > Maxs) of
        true -> Slot1;
        false -> Maxs
    end,
    Rt = xa_init_preintern_qval(Tail, Slot1, Max1, al_wrap((W + 1)), Mod),
    xa_init_preintern_qelems(Revs, Slot1, al_nth(0, Rt), al_nth(1, Rt), al_nth(2, Rt)).

%% Pre-intern every symbol, string, and bignum inside a quoted datum and return `(maxs weight mod)` without emitting IR.
xa_init_preintern_qval(Qv, Slot, Maxs, W, Mod) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> [Maxs, al_wrap((W + 1)), Mod];
        false -> case is_number(Qv) of
            true -> [
                Maxs,
                al_wrap((W + 1)),
                case al_truthy(xa_fixnum_fits(Qv)) of
                    true -> Mod;
                    false -> al_cdr(xa_cmod_intern_big(al_str(Qv), Mod))
                end
            ];
            false -> case is_list(Qv) of
                true -> [
                    Maxs,
                    al_wrap((W + 1)),
                    case (al_len(Qv) =:= 0) of
                        true -> Mod;
                        false -> al_cdr(xa_cmod_intern_str(Qv, Mod))
                    end
                ];
                false -> case is_atom(Qv) of
                    true -> Low = string:lowercase(al_str(Qv)),
                    [
                        Maxs,
                        al_wrap((W + 1)),
                        case (Low =:= "t") of
                            true -> Mod;
                            false -> al_cdr(xa_cmod_intern_sym(Low, Mod))
                        end
                    ];
                    false -> case is_float(Qv) of
                        true -> [Maxs, al_wrap((W + 2)), Mod];
                        false -> case al_null((is_list(Qv) andalso Qv =/= [])) of
                            true -> error(("Unsupported quoted literal value: " ++ format_sexp(Qv)));
                            false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_vec_lit")) of
                                true -> xa_init_preintern_qvec(al_cdr(Qv), Slot, Maxs, W, Mod);
                                false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_map_lit")) of
                                    true -> xa_init_preintern_qmap(al_cdr(Qv), Slot, Maxs, W, Mod);
                                    false -> xa_init_preintern_qlist(Qv, Slot, Maxs, W, Mod)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Pre-intern all module quotes in emission order, returning `(maxs total-weight weighted-quos mod)`.
xa_init_preintern_quotes(Quos, Slot, Maxs, Totw, Wacc, Mod) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> [Maxs, Totw, lists:reverse(Wacc), Mod];
        false ->
            Ent = al_car(Quos),
            R = xa_init_preintern_qval(al_cdr(Ent), Slot, Maxs, 0, Mod),
            Nmax = al_nth(0, R),
            Qw = al_nth(1, R),
            Nmod = al_nth(2, R),
            xa_init_preintern_quotes(
                al_cdr(Quos),
                Slot,
                Nmax,
                al_wrap((Totw + Qw)),
                al_cons(al_cons(Qw, Ent), Wacc),
                Nmod
            )
    end.

%% Emit a pre-interned string literal load into register `reg` as pre-normalized numeric IR onto a reverse accumulator.
xa_init_emit_str_buf(S, Reg, Qenv, Acc) ->
    case (al_len(S) =:= 0) of
        true -> al_cons([16, Reg, "rt_val_empty_str"], Acc);
        false ->
            Lbl = xa_init_qenv_lbl("xstr_", maps:get(S, al_at(Qenv, 1), nil), al_at(Qenv, 3)),
            [[11, Reg, 2] | al_cons([15, Reg, Lbl], Acc)]
    end.

%% Test whether a quoted datum can load directly into any GPR without runtime calls, GC, or clobbering rax/rsi.
xa_init_qval_atom_p(Qv) ->
    ((Qv =:= nil orelse Qv =:= []) orelse
        (is_number(Qv) andalso (not is_float(Qv))) orelse
        is_list(Qv) orelse
        is_atom(Qv)).

%% Emit a quoted map literal into rax as pre-normalized numeric IR onto a reverse accumulator.
xa_init_emit_qmap_buf(Pairs, Slot, Qenv, Acc) ->
    A1 = xa_init_emit_qval_dst(Pairs, 7, Slot, Qenv, Acc),
    al_cons([9, "rt_b_map_from_pairs"], A1).

%% Emit quoted vector elements into descending stack slots as pre-normalized numeric IR onto a reverse accumulator.
xa_init_emit_qvec_loop_buf(Elems, Sl, Slot1, Qenv, Acc) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> Acc;
        false ->
            _Th1 = Acc,
            _Th2 = xa_init_emit_qval_dst(al_car(Elems), 0, Slot1, Qenv, _Th1),
            _Th3 = al_cons([3, 5, xa_slot_off(Sl), 0], _Th2),
            xa_init_emit_qvec_loop_buf(al_cdr(Elems), al_wrap((Sl - 1)), Slot1, Qenv, _Th3)
    end.

%% Emit a quoted vector literal `#(...)` into rax as pre-normalized numeric IR onto a reverse accumulator. A literal too
%% wide for init-frame staging (`xa-init-qvec-staged-p`) is built in place by `xa-init-emit-qvec-heap-buf`.
xa_init_emit_qvec_buf(Elems, Slot, Qenv, Acc) ->
    N = xa_list_len(Elems),
    case (N =:= 0) of
        true -> [[9, "rt_b_vec"] | [[4, 6, 0] | al_cons([4, 7, 0], Acc)]];
        false -> case al_truthy(xa_init_qvec_staged_p(Slot, N)) of
            true -> Slot1 = al_wrap((Slot + N)),
            Topsl = al_wrap((Slot1 - 1)),
            A1 = xa_init_emit_qvec_loop_buf(Elems, Topsl, Slot1, Qenv, Acc),
            [[9, "rt_b_vec"] | [[14, 6, 5, xa_slot_off(Topsl)] | al_cons([4, 7, N], A1)]];
            false -> xa_init_emit_qvec_heap_buf(Elems, N, Slot, Qenv, Acc)
        end
    end.

%% Emit an in-place quoted vector build as pre-normalized numeric IR: `rt_w2p_alloc_vec_nil` allocates the nil-filled
%% `n`-element vector (from the old generation when it outgrows the nursery) into GC slot `slot`, then every element,
%% built above that slot, is stored through the `rt_rem_slot` write barrier at the vector's current address, reloaded
%% from the slot after each build since a collection may move it. Leaves the vector in rax.
xa_init_emit_qvec_heap_buf(Elems, N, Slot, Qenv, Acc) ->
    Voff = xa_slot_off(Slot),
    _Th1 = Acc,
    _Th2 = al_cons([4, 7, N], _Th1),
    _Th3 = al_cons([9, "rt_w2p_alloc_vec_nil"], _Th2),
    _Th4 = al_cons([3, 5, Voff, 0], _Th3),
    _Th5 = xa_init_emit_qvec_heap_loop_buf(Elems, 0, Voff, al_wrap((Slot + 1)), Qenv, _Th4),
    al_cons([2, 0, 5, Voff], _Th5).

%% Store quoted vector elements `i..` into the heap vector rooted at `[rbp+voff]`: build the element into rsi (nested
%% data uses slots from `slot1`), load the vector, point rdi at its element `i` (tagged address + 16 - 5 + 8i) and
%% call `rt_rem_slot`, which stores and records the slot when an old-generation vector receives a nursery object.
xa_init_emit_qvec_heap_loop_buf(Elems, I, Voff, Slot1, Qenv, Acc) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> Acc;
        false ->
            _Th1 = Acc,
            _Th2 = xa_init_emit_qval_dst(al_car(Elems), 6, Slot1, Qenv, _Th1),
            _Th3 = al_cons([2, 7, 5, Voff], _Th2),
            _Th4 = al_cons([11, 7, al_wrap((11 + al_wrap((8 * I))))], _Th3),
            _Th5 = al_cons([9, "rt_rem_slot"], _Th4),
            xa_init_emit_qvec_heap_loop_buf(al_cdr(Elems), al_wrap((I + 1)), Voff, Slot1, Qenv, _Th5)
    end.

%% Emit a quoted list's right-to-left `rt_b_cons` loop directly as pre-normalized numeric IR, keeping atom-car
%% steps in registers (`mov rsi, rax`) and spilling to GC-rooted `[rbp+toff]` only before compound-car calls.
xa_init_emit_qlist_cons_buf(Revs, Toff, Slot1, Qenv, Acc) ->
    case (Revs =:= nil orelse Revs =:= []) of
        true -> Acc;
        false ->
            El = al_car(Revs),
            case al_truthy(xa_init_qval_atom_p(El)) of
                true ->
                    _Th1 = Acc,
                    _Th2 = al_cons([1, 6, 0], _Th1),
                    _Th3 = xa_init_emit_qval_dst(El, 7, Slot1, Qenv, _Th2),
                    _Th4 = al_cons([9, "rt_b_cons"], _Th3),
                    xa_init_emit_qlist_cons_buf(al_cdr(Revs), Toff, Slot1, Qenv, _Th4);
                false ->
                    A1 = al_cons([3, 5, Toff, 0], Acc),
                    A2 = xa_init_emit_qval_dst(El, 7, Slot1, Qenv, A1),
                    A3 = [[9, "rt_b_cons"] | al_cons([2, 6, 5, Toff], A2)],
                    xa_init_emit_qlist_cons_buf(al_cdr(Revs), Toff, Slot1, Qenv, A3)
            end
    end.

%% Emit a quoted list spine into rax as pre-normalized numeric IR without `xa-cmod` or `xa-fnctx` allocations.
xa_init_emit_qlist_buf(Qv, Slot, Qenv, Acc) ->
    Sp = xa_qpair_split(Qv, nil),
    Revs = al_car(Sp),
    Tail = al_cdr(Sp),
    Toff = xa_slot_off(Slot),
    Slot1 = al_wrap((Slot + 1)),
    El0 = al_car(Revs),
    case al_truthy(xa_init_qval_atom_p(El0)) of
        true ->
            _Th1 = Acc,
            _Th2 = xa_init_emit_qval_dst(Tail, 6, Slot1, Qenv, _Th1),
            _Th3 = xa_init_emit_qval_dst(El0, 7, Slot1, Qenv, _Th2),
            _Th4 = al_cons([9, "rt_b_cons"], _Th3),
            xa_init_emit_qlist_cons_buf(al_cdr(Revs), Toff, Slot1, Qenv, _Th4);
        false ->
            A1 = xa_init_emit_qval_dst(Tail, 0, Slot1, Qenv, Acc),
            A2 = al_cons([3, 5, Toff, 0], A1),
            A3 = xa_init_emit_qval_dst(El0, 7, Slot1, Qenv, A2),
            A4 = [[9, "rt_b_cons"] | al_cons([2, 6, 5, Toff], A3)],
            xa_init_emit_qlist_cons_buf(al_cdr(Revs), Toff, Slot1, Qenv, A4)
    end.

%% Emit pre-normalized numeric IR materializing a pre-interned quoted datum into GPR `dst` (0=rax, 6=rsi, 7=rdi).
xa_init_emit_qval_dst(Qv, Dst, Slot, Qenv, Acc) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> al_cons([4, Dst, 7], Acc);
        false -> case (is_number(Qv) andalso (not is_float(Qv))) of
            true -> case al_truthy(xa_fixnum_fits(Qv)) of
                true -> al_cons([4, Dst, (Qv * 8)], Acc);
                false ->
                    Lbl = xa_init_qenv_lbl("xbig_", maps:get(al_str(Qv), al_at(Qenv, 2), nil), al_at(Qenv, 3)),
                    al_cons([16, Dst, Lbl], Acc)
            end;
            false -> case is_list(Qv) of
                true -> xa_init_emit_str_buf(Qv, Dst, Qenv, Acc);
                false -> case is_atom(Qv) of
                    true -> Low = string:lowercase(al_str(Qv)),
                    case (Low =:= "t") of
                        true -> al_cons([16, Dst, "rt_val_t"], Acc);
                        false ->
                            Lbl_1 = xa_init_qenv_lbl("xsym_", maps:get(Low, al_at(Qenv, 0), nil), al_at(Qenv, 3)),
                            al_cons([16, Dst, Lbl_1], Acc)
                    end;
                    false -> case is_float(Qv) of
                        true -> A1 = [[9, "rt_f64_box"] | [[79, 0, 0] | al_cons([4, 0, xa_be_a64_f64_to_bits(Qv)], Acc)]],
                        case (Dst =:= 0) of
                            true -> A1;
                            false -> al_cons([1, Dst, 0], A1)
                        end;
                        false -> case al_null((is_list(Qv) andalso Qv =/= [])) of
                            true -> error(("Unsupported quoted literal value: " ++ format_sexp(Qv)));
                            false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_vec_lit")) of
                                true -> A1_1 = xa_init_emit_qvec_buf(al_cdr(Qv), Slot, Qenv, Acc),
                                case (Dst =:= 0) of
                                    true -> A1_1;
                                    false -> al_cons([1, Dst, 0], A1_1)
                                end;
                                false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_map_lit")) of
                                    true -> A1_2 = xa_init_emit_qmap_buf(al_cdr(Qv), Slot, Qenv, Acc),
                                    case (Dst =:= 0) of
                                        true -> A1_2;
                                        false -> al_cons([1, Dst, 0], A1_2)
                                    end;
                                    false -> A1_3 = xa_init_emit_qlist_buf(Qv, Slot, Qenv, Acc),
                                    case (Dst =:= 0) of
                                        true -> A1_3;
                                        false -> al_cons([1, Dst, 0], A1_3)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit IR materializing a pre-interned quoted datum into `rax` directly onto a reverse IR accumulator.
xa_init_emit_qval_buf(Qv, Slot, Qenv, Acc) ->
    xa_init_emit_qval_dst(Qv, 0, Slot, Qenv, Acc).

%% Stream-compile a slice of quotes one quote at a time directly from pre-normalized label-free IR into `csst`.
xa_init_par_quotes_loop(Quos, Slot, O2p, Qenv, Csst) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> Csst;
        false ->
            Ent = al_car(Quos),
            Qid = al_car(Ent),
            Qv = al_cdr(Ent),
            Qlbl = xa_init_qenv_lbl("xq_", Qid, al_at(Qenv, 3)),
            A1 = xa_init_emit_qval_dst(Qv, 0, Slot, Qenv, nil),
            A2 = al_cons([17, Qlbl, 0], A1),
            Ir = lists:reverse(A2),
            Nsst = xa_stream_add_fn_ir_norm(Ir, al_car(Csst), 0, al_nth(1, Csst), al_nth(2, Csst)),
            xa_init_par_quotes_loop(al_cdr(Quos), Slot, O2p, Qenv, Nsst)
    end.

%% `pmap-vec` worker compiling one contiguous weight-balanced quote chunk into packed `(cpos plen pvec rels)` bytes.
xa_init_par_quote_chunk(Task) ->
    Quos = al_nth(0, Task),
    Slot = al_nth(1, Task),
    O2p = al_nth(2, Task),
    Qenv = al_nth(3, Task),
    Csst = xa_init_par_quotes_loop(Quos, Slot, O2p, Qenv, xa_stream_new(0, nil)),
    Cpos = al_car(Csst),
    Packed = xa_par_pack_cacc(al_nth(2, Csst), 0, nil, nil),
    [Cpos, al_nth(0, Packed), al_nth(1, Packed), al_nth(2, Packed)].

%% Partition weighted quotes into up to `remk` contiguous order-preserving chunks balanced by node weight.
xa_init_split_wquos(Wquos, Remk, Target, Cur, Curw, Acc) ->
    case (Wquos =:= nil orelse Wquos =:= []) of
        true -> lists:reverse(case (Cur =:= nil orelse Cur =:= []) of
    true -> Acc;
    false -> al_cons(lists:reverse(Cur), Acc)
end);
        false -> case (Remk =< 1) of
            true -> xa_init_split_wquos(al_cdr(Wquos), 1, Target, al_cons(al_cdr(al_car(Wquos)), Cur), Curw, Acc);
            false -> It = al_car(Wquos),
            W = al_car(It),
            Ent = al_cdr(It),
            Nw = al_wrap((Curw + W)),
            case ((not (Cur =:= nil orelse Cur =:= [])) andalso (Nw >= Target)) of
                true ->
                    xa_init_split_wquos(
                        al_cdr(Wquos),
                        al_wrap((Remk - 1)),
                        Target,
                        [Ent],
                        W,
                        al_cons(lists:reverse(Cur), Acc)
                    );
                false -> xa_init_split_wquos(al_cdr(Wquos), Remk, Target, al_cons(Ent, Cur), Nw, Acc)
            end
        end
    end.

%% Build a vector of parallel quote-worker tasks from partitioned quote chunks.
xa_init_mk_qtasks(Chunks, Slot, O2p, Qenv, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false -> xa_init_mk_qtasks(al_cdr(Chunks), Slot, O2p, Qenv, al_cons([al_car(Chunks), Slot, O2p, Qenv], Acc))
    end.

%% Append packed quote chunks onto streaming assembler state `sst` in exact order without unpacking into cons cells.
xa_init_merge_qchunks(ResVec, Idx, N, Vbase, Pos, Gtbl, Acc) ->
    case (Idx >= N) of
        true -> [Pos, Gtbl, Acc];
        false ->
            Ch = al_at(ResVec, Idx),
            Cpos = al_nth(0, Ch),
            Plen = al_nth(1, Ch),
            Pvec = al_nth(2, Ch),
            Rels = al_nth(3, Ch),
            Cvbase = al_wrap((Vbase + Pos)),
            Nacc = case (Plen =:= 0) of
                true -> Acc;
                false -> al_cons(al_vec([Pvec, Plen, Rels, Cvbase]), Acc)
            end,
            xa_init_merge_qchunks(ResVec, al_wrap((Idx + 1)), N, Vbase, al_wrap((Pos + Cpos)), Gtbl, Nacc)
    end.

%% Stream pre-interned quotes sequentially on the main thread when total quote weight is small (avoids a pmap-vec barrier).
xa_init_stream_seq_quotes(Quos, Slot, Qenv, Vbase, Sst) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> Sst;
        false ->
            Ent = al_car(Quos),
            Qlbl = xa_init_qenv_lbl("xq_", al_car(Ent), al_at(Qenv, 3)),
            A1 = xa_init_emit_qval_dst(al_cdr(Ent), 0, Slot, Qenv, nil),
            Ir = lists:reverse(al_cons([17, Qlbl, 0], A1)),
            Nsst = xa_stream_add_fn_ir_norm(Ir, al_car(Sst), Vbase, al_nth(1, Sst), al_nth(2, Sst)),
            xa_init_stream_seq_quotes(al_cdr(Quos), Slot, Qenv, Vbase, Nsst)
    end.

%% Compile pre-interned weighted quotes in parallel chunks when total weight justifies thread-pool dispatch, else sequentially.
xa_init_stream_par_quotes(Wquos, Rquos, Totw, Slot, O2p, Mod, Vbase, Sst) ->
    Qenv = al_vec([xa_cmod_xcmsyms(Mod), xa_cmod_xcmstrs(Mod), xa_cmod_xcmbigs(Mod), xa_cmod_xcmobjpfx(Mod)]),
    case (Totw < 800) of
        true -> xa_init_stream_seq_quotes(Rquos, Slot, Qenv, Vbase, Sst);
        false ->
            Nw = case (Totw >= 4000) of
                true -> 8;
                false -> 4
            end,
            Target = begin
                T0 = al_wrap(al_div(al_wrap((Totw + al_wrap((Nw - 1)))), Nw)),
                case (T0 < 1) of
                    true -> 1;
                    false -> T0
                end
            end,
            Chunks = xa_init_split_wquos(Wquos, Nw, Target, nil, 0, nil),
            Tasks = xa_init_mk_qtasks(Chunks, Slot, O2p, Qenv, nil),
            ResVec = pmap_vec(fun xa_init_par_quote_chunk/1, Tasks),
            xa_init_merge_qchunks(ResVec, 0, al_len(ResVec), Vbase, al_car(Sst), al_nth(1, Sst), al_nth(2, Sst))
    end.

%% Emit startup initialization code materializing an arbitrary quoted datum (atoms, f64, vectors, maps, and lists) into rax.
%% An f64 is boxed directly from its exact IEEE-754 bits via `rt_f64_box` (avoids pulling the decimal parser/BigInt stack).
xa_init_build_qval(Qv, Ctx, Mod) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> al_cons(Ctx, xa_emit(Mod, mov_ri(0, 7)));
        false -> case is_number(Qv) of
            true -> al_cons(Ctx, xa_cg_int(Qv, Mod));
            false -> case is_list(Qv) of
                true -> al_cons(Ctx, xa_cg_str(Qv, Mod));
                false -> case is_atom(Qv) of
                    true -> al_cons(Ctx, xa_cg_sym_lit(al_str(Qv), Mod));
                    false -> case is_float(Qv) of
                        true -> al_cons(Ctx, xa_emit(Mod, mov_ri(0, xa_be_a64_f64_to_bits(Qv)), movq_xr(0, 0), call("rt_f64_box")));
                        false -> case al_null((is_list(Qv) andalso Qv =/= [])) of
                            true -> error(("Unsupported quoted literal value: " ++ format_sexp(Qv)));
                            false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_vec_lit")) of
                                true -> xa_init_build_qvec(al_cdr(Qv), Ctx, Mod);
                                false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_map_lit")) of
                                    true -> xa_init_build_qmap(al_cdr(Qv), Ctx, Mod);
                                    false -> xa_init_build_qlist_spine(Qv, Ctx, Mod)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit startup code constructing a quoted map literal by building its key-value pair list and calling `rt_b_map_from_pairs`.
xa_init_build_qmap(Pairs, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Rr = xa_init_build_qval(Pairs, Ctx, Mod),
    Ctx1 = xa_ctx_restore_slot(Saved, al_car(Rr)),
    M1 = xa_emit(al_cdr(Rr), mov_rr(7, 0), call("rt_b_map_from_pairs")),
    al_cons(Ctx1, M1).

%% Emit startup code evaluating quoted vector elements into descending stack slots for `rt_b_vec`.
xa_init_build_qvec_loop(Elems, Sl, Ctx, Mod) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> al_cons(Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Rr = xa_init_build_qval(al_car(Elems), Ctx, Mod),
            Ctx1 = xa_ctx_restore_slot(Saved, al_car(Rr)),
            M1 = xa_emit(al_cdr(Rr), mov_mr(5, xa_slot_off(Sl), 0)),
            xa_init_build_qvec_loop(al_cdr(Elems), (Sl - 1), Ctx1, M1)
    end.

%% Emit startup code constructing a quoted `#(...)` vector literal via `rt_b_vec`, or in place
%% (`xa-init-build-qvec-heap`) when its elements would overrun the init-frame staging budget.
xa_init_build_qvec(Elems, Ctx, Mod) ->
    case (xa_chk_plen(Elems, 0) < 0) of
        true -> error("Malformed vector literal: improper argument list");
        false ->
            N = xa_list_len(Elems),
            case (N =:= 0) of
                true -> xa_init_build_qvec0_in(Ctx, Mod);
                false -> case (not al_truthy(xa_init_qvec_staged_p(xa_fnctx_xfcslot(Ctx), N))) of
                    true -> xa_init_build_qvec_heap(Elems, N, Ctx, Mod);
                    false -> Saved = xa_fnctx_xfcslot(Ctx),
                    Sp = xa_ctx_alloc_slots(N, Ctx),
                    Base = al_car(Sp),
                    Ctx1 = al_cdr(Sp),
                    Topsl = ((Base + N) - 1),
                    Ev = xa_init_build_qvec_loop(Elems, Topsl, Ctx1, Mod),
                    Ctx2 = xa_ctx_restore_slot(Saved, al_car(Ev)),
                    al_cons(Ctx2, xa_emit(xa_emit(al_cdr(Ev), mov_ri(7, N)), lea_rm(6, 5, xa_slot_off(Topsl)), call("rt_b_vec")))
                end
            end
    end.

%% Emit startup code building a quoted vector literal too wide for init-frame staging (`xa-init-qvec-staged-p`) in
%% place: `rt_w2p_alloc_vec_nil` allocates it nil-filled into one reserved GC slot, then each element, built above that
%% slot, is stored through the `rt_rem_slot` barrier at the vector's current (reloaded) address. Leaves it in rax.
xa_init_build_qvec_heap(Elems, N, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Sp = xa_ctx_alloc_slot(Ctx),
    Voff = xa_slot_off(al_car(Sp)),
    M1 = xa_emit(Mod, mov_ri(7, N), call("rt_w2p_alloc_vec_nil"), mov_mr(5, Voff, 0)),
    Ev = xa_init_build_qvec_heap_loop(Elems, 0, Voff, al_cdr(Sp), M1),
    Ctx2 = xa_ctx_restore_slot(Saved, al_car(Ev)),
    al_cons(Ctx2, xa_emit(al_cdr(Ev), mov_rm(0, 5, Voff))).

%% Emit startup code storing quoted vector elements `i..` into the heap vector rooted at `[rbp+voff]`: build the
%% element into rax, move it to rsi, point rdi at element `i` of the reloaded vector (tagged address + 16 - 5 + 8i)
%% and call `rt_rem_slot`, which stores it and records the slot when an old-generation vector gets a nursery object.
xa_init_build_qvec_heap_loop(Elems, I, Voff, Ctx, Mod) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> al_cons(Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Rr = xa_init_build_qval(al_car(Elems), Ctx, Mod),
            Ctx1 = xa_ctx_restore_slot(Saved, al_car(Rr)),
            M1 = xa_emit(
                al_cdr(Rr),
                mov_rr(6, 0),
                mov_rm(7, 5, Voff),
                add_ri(7, al_wrap((11 + al_wrap((8 * I))))),
                call("rt_rem_slot")
            ),
            xa_init_build_qvec_heap_loop(al_cdr(Elems), al_wrap((I + 1)), Voff, Ctx1, M1)
    end.

%% Fast path emitting startup construction of an empty quoted vector `#()`.
xa_init_build_qvec0_in(Ctx, Mod) ->
    al_cons(Ctx, xa_emit(Mod, mov_ri(7, 0), mov_ri(6, 0), call("rt_b_vec"))).

%% Iteratively split a quoted list spine into reversed elements and final tail, stopping before embedded `__xa_vec_lit`/`__xa_map_lit`.
xa_qpair_split(Xs, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> al_cons(Acc, Xs);
        false -> case (is_atom(al_car(Xs)) andalso
            ((al_str(al_car(Xs)) =:= "__xa_vec_lit") orelse (al_str(al_car(Xs)) =:= "__xa_map_lit"))) of
            true -> al_cons(Acc, Xs);
            false -> xa_qpair_split(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Build a quoted list spine right-to-left from reversed elements using `rt_b_cons` against a spilled tail slot.
xa_init_qlist_cons_loop(Revs, Stail, Ctx, Mod) ->
    case (Revs =:= nil orelse Revs =:= []) of
        true -> al_cons(Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_init_build_qval(al_car(Revs), Ctx, Mod),
            Ctx1 = xa_ctx_restore_slot(Saved, al_car(R1)),
            M1 = xa_emit(al_cdr(R1), mov_rr(7, 0)),
            M2 = xa_emit(M1, mov_rm(6, 5, xa_slot_off(Stail))),
            M3 = xa_emit(M2, call("rt_b_cons")),
            case al_null(al_cdr(Revs)) of
                true -> al_cons(Ctx1, M3);
                false ->
                    M4 = xa_emit(M3, mov_mr(5, xa_slot_off(Stail), 0)),
                    xa_init_qlist_cons_loop(al_cdr(Revs), Stail, Ctx1, M4)
            end
    end.

%% Emit iterative startup code constructing a quoted proper or dotted list without deep recursion.
xa_init_build_qlist_spine(Qv, Ctx, Mod) ->
    Sp = xa_qpair_split(Qv, nil),
    Revs = al_car(Sp),
    Tail = al_cdr(Sp),
    Saved = xa_fnctx_xfcslot(Ctx),
    Slp = xa_ctx_alloc_slot(Ctx),
    Stail = al_car(Slp),
    Ctx1 = al_cdr(Slp),
    Rt = xa_init_build_qval(Tail, Ctx1, Mod),
    Ctx2 = xa_ctx_restore_slot(xa_fnctx_xfcslot(Ctx1), al_car(Rt)),
    M1 = xa_emit(al_cdr(Rt), mov_mr(5, xa_slot_off(Stail), 0)),
    Rl = xa_init_qlist_cons_loop(Revs, Stail, Ctx2, M1),
    al_cons(xa_ctx_restore_slot(Saved, al_car(Rl)), al_cdr(Rl)).

%% Emit startup code populating every `xq_*` quoted-aggregate global slot in the module.
xa_init_quotes_loop(Quos, Ctx, Mod) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> al_cons(Ctx, Mod);
        false ->
            Ent = al_car(Quos),
            Qid = al_car(Ent),
            Qv = al_cdr(Ent),
            Saved = xa_fnctx_xfcslot(Ctx),
            Rr = xa_init_build_qval(Qv, Ctx, Mod),
            Ctx1 = xa_ctx_restore_slot(Saved, al_car(Rr)),
            Qlbl = xa_obj_sym("xq_", Qid, al_cdr(Rr)),
            M1 = xa_emit(al_cdr(Rr), mov_ripr(Qlbl, 0)),
            xa_init_quotes_loop(al_cdr(Quos), Ctx1, M1)
    end.

%% Append top-level expression code to the init function, skipping it in sandbox-worker child processes when `rt_opt_sbworker != 0`.
xa_emit_init_topcode(Topcode, Allowskip, Mod, Buf) ->
    case (Topcode =:= nil orelse Topcode =:= []) of
        true -> al_cons(Buf, Mod);
        false -> case (Allowskip =:= nil orelse Allowskip =:= []) of
            true -> al_cons(xa_rev_prepend(Topcode, Buf), Mod);
            false -> Lp = xa_cmod_label(".Lst", Mod),
            Skiplbl = al_car(Lp),
            Mod2 = al_cdr(Lp),
            B1 = al_cons([16, 0, "rt_opt_sbworker"], Buf),
            B2 = al_cons([10, 0, 0], B1),
            B3 = al_cons([5, "ne", Skiplbl], B2),
            B4 = xa_rev_prepend(Topcode, B3),
            al_cons(al_cons([0, Skiplbl], B4), Mod2)
        end
    end.

%% Reject any mutable top-level globals at data-emission time under Alien's strict purity guarantee.
xa_emit_data_globs(Globord, Mod, Acc) ->
    case (Globord =:= nil orelse Globord =:= []) of
        true -> Acc;
        false -> error(("Pure error: mutable globals are not supported: " ++ al_cdr(al_car(Globord))))
    end.

%% Emit zero-initialized 8-byte data slots (`xbig_*`) for interned bignum literals.
xa_emit_data_bigslots(Bigord, Mod, Acc) ->
    case (Bigord =:= nil orelse Bigord =:= []) of
        true -> Acc;
        false ->
            Bid = al_car(al_car(Bigord)),
            Lbl = xa_obj_sym("xbig_", Bid, Mod),
            xa_asm(Acc, label(Lbl), quad_data(0), xa_emit_data_bigslots(al_cdr(Bigord), Mod))
    end.

%% Emit nil-initialized (7) 8-byte data slots (`xq_*`) for startup-built quoted aggregates.
xa_emit_data_quoslots(Quos, Mod, Acc) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> Acc;
        false ->
            Qid = al_car(al_car(Quos)),
            Lbl = xa_obj_sym("xq_", Qid, Mod),
            xa_asm(Acc, label(Lbl), quad_data(7), xa_emit_data_quoslots(al_cdr(Quos), Mod))
    end.

%% Emit nil-initialized (7) 8-byte data slots (`xsym_*`) for interned module symbols.
xa_emit_data_symslots(Symord, Mod, Acc) ->
    case (Symord =:= nil orelse Symord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Symord),
            Sid = al_car(Ent),
            Slbl = xa_obj_sym("xsym_", Sid, Mod),
            xa_asm(Acc, label(Slbl), quad_data(7), xa_emit_data_symslots(al_cdr(Symord), Mod))
    end.

%% Emit NUL-terminated C-string name buffers (`xsymn_*`) passed to `rt_intern_buf` at startup.
xa_emit_data_symstrs(Symord, Mod, Acc) ->
    case (Symord =:= nil orelse Symord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Symord),
            Sid = al_car(Ent),
            Nm = al_cdr(Ent),
            Nlbl = xa_obj_sym("xsymn_", Sid, Mod),
            Buf = xa_rt_data_cstr(Nlbl, Nm, Acc),
            xa_emit_data_symstrs(al_cdr(Symord), Mod, Buf)
    end.

%% Emit NUL-terminated decimal C-string buffers (`xbign_*`) passed to `rt_cstr_to_num` at startup.
xa_emit_data_bigstrs(Bigord, Mod, Acc) ->
    case (Bigord =:= nil orelse Bigord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Bigord),
            Bid = al_car(Ent),
            Dec = al_cdr(Ent),
            Nlbl = xa_obj_sym("xbign_", Bid, Mod),
            Buf = xa_rt_data_cstr(Nlbl, Dec, Acc),
            xa_emit_data_bigstrs(al_cdr(Bigord), Mod, Buf)
    end.

%% Emit 8-byte-aligned tagged static heap string objects (`xstr_*`, header tag 16) directly in `.data`.
xa_emit_data_strs(Strord, Mod, Acc) ->
    case (Strord =:= nil orelse Strord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Strord),
            Sid = al_car(Ent),
            Sval = al_cdr(Ent),
            Slen = al_len(Sval),
            Rawlen = (17 + Slen),
            Pad8 = xa_align8_pad(Rawlen),
            Aligned = (Rawlen + Pad8),
            Hshift = (Aligned * 256),
            Hdr = (Hshift + 16),
            Zpad = (1 + Pad8),
            Lbl = xa_obj_sym("xstr_", Sid, Mod),
            xa_asm(
                Acc,
                label(Lbl),
                quad_data(Hdr),
                quad_data(Slen),
                ascii(Sval),
                zero_bytes(Zpad),
                xa_emit_data_strs(al_cdr(Strord), Mod)
            )
    end.

%% Emit static top-level function name C-strings (`xen_*`) and static closure objects (`xclo_*`) for all module functions.
xa_emit_data_fnclos(Names, Mod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Arity = al_nth(1, Frec),
            Flbl = xa_fn_lbl_of(Fid, Fname, Mod),
            Clbl = xa_clo_lbl_of(Fid, Fname, Mod),
            Elbl = xa_obj_sym("xen_", Fid, Mod),
            _Th1 = Acc,
            _Th2 = xa_rt_data_cstr(Elbl, Fname, _Th1),
            _Th3 = xa_rt_data_bclo(Clbl, Flbl, Arity, _Th2),
            xa_emit_data_fnclos(al_cdr(Names), Mod, _Th3)
    end.

%% Convert a list of exported function names into an AVL string set for O(log n) filtering.
xa_build_name_set(Names, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false -> xa_build_name_set(al_cdr(Names), xa_sb_put(al_car(Names), true, Tbl))
    end.

%% Filter the module's function order down to names present in the explicit `(export ...)` set.
xa_filter_export_names(Names, Eset, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Names),
            case al_null(al_null(xa_sb_get(Nm, Eset))) of
                true -> xa_filter_export_names(al_cdr(Names), Eset, al_cons(Nm, Acc));
                false -> xa_filter_export_names(al_cdr(Names), Eset, Acc)
            end
    end.

%% Determine the list of externally visible exported function names (explicit exports, or all non-private functions),
%% leaving out the Wave-T14 linked private functions (`xa-tgx-marked`): they are linkable symbols for a sibling's
%% template instances, never names a host or sandbox may resolve.
xa_export_names_for(Mod) ->
    Exps = xa_cmod_xcmexports(Mod),
    Names = case al_null((Exps =:= nil orelse Exps =:= [])) of
        true -> xa_filter_export_names(xa_cmod_xcmfunord(Mod), xa_build_name_set(Exps, nil), nil);
        false -> xa_shake_collect_pub(xa_cmod_xcmfunord(Mod), xa_cmod_xcmlocals(Mod), nil)
    end,
    Tgx = xa_tgx_marked(Mod),
    case (Tgx =:= nil orelse Tgx =:= []) of
        true -> Names;
        false -> xa_tgx_drop_names(Names, xa_tgx_union(Tgx, nil), nil)
    end.

%% True when exported function `nm` declares a unique (`!`) parameter in the module's uniqueness table `utbl`.
xa_export_uniq_p(Nm, Utbl) ->
    Uhit = xa_uq_utbl_get(Nm, Utbl),
    case (not (Uhit =:= nil orelse Uhit =:= [])) of
        true ->
            case (not al_null(al_cdr(Uhit))) of
                true ->
                    xa_uq_any_nonnull_p(al_car(al_cdr(Uhit)));
                false -> nil
            end;
        false -> nil
    end.

%% Drop imported-module functions (qualified `mod/name`) that take unique parameters: they are library kit
%% internals (for example `crypto_mlkem_ntt/ntt-at`) that other modules call, never host entry points, so the
%% host-resolvable export table leaves them out instead of rejecting the whole program.
xa_host_export_filter(Names, Utbl, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Names),
            case ((xa_mod_last_slash(Nm, 0, -1) >= 0) andalso al_truthy(xa_export_uniq_p(Nm, Utbl))) of
                true -> xa_host_export_filter(al_cdr(Names), Utbl, Acc);
                false -> xa_host_export_filter(al_cdr(Names), Utbl, al_cons(Nm, Acc))
            end
    end.

%% Names a host (`xa_exports_table`, JIT and sandbox calls by name) may resolve: xa-export-names-for without the
%% unique-parameter functions of imported modules.
xa_host_export_names_for(Mod) ->
    xa_host_export_filter(xa_export_names_for(Mod), xa_cmod_utbl(Mod), nil).

%% Reject any JIT/sandbox host-callable exported function that declares a unique (`!`) parameter.
xa_jit_export_uniq_loop(Names, Utbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false ->
            Uhit = xa_uq_utbl_get(al_car(Names), Utbl),
            case ((not (Uhit =:= nil orelse Uhit =:= [])) andalso
                (not al_null(al_cdr(Uhit))) andalso
                al_truthy(xa_uq_any_nonnull_p(al_car(al_cdr(Uhit))))) of
                true -> error(("Uniqueness error: function callable by name from the host cannot declare unique (!) parameters: " ++ (al_car(Names) ++ " (host-provided arguments are shared; use def- for helpers that take unique parameters)")));
                false -> xa_jit_export_uniq_loop(al_cdr(Names), Utbl)
            end
    end.

%% JIT / sandbox units are entered by NAME (xa-jit-call, xa-jit-sandbox*), which bypasses the first-class-use
%% check of the uniqueness checker. Entry functions receive host-owned (shared) arguments, so FBIP in-place
%% updates on a "!" entry parameter would write into host objects. The resolvable names are exactly
%% xa-host-export-names-for (the (export ...) set, else every non-def- function, minus imported-module functions with
%% unique params, which the host cannot resolve), so reject unique params on the remaining names.
xa_check_jit_export_uniq(Mod) ->
    _Ok = xa_jit_export_uniq_loop(xa_host_export_names_for(Mod), xa_cmod_utbl(Mod)),
    Mod.

%% Emit `(name-ptr, closure-ptr, arity)` triples for `xa_exports_table` without a trailing terminator.
xa_emit_data_exports_body(Names, Mod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Arity = al_nth(1, Frec),
            Clbl = xa_clo_lbl_of(Fid, Fname, Mod),
            Elbl = xa_obj_sym("xen_", Fid, Mod),
            xa_asm(
                Acc,
                quad_label(Elbl),
                quad_label(Clbl),
                quad_data(Arity),
                xa_emit_data_exports_body(al_cdr(Names), Mod)
            )
    end.

%% Emit the three-qword zero terminator closing an exports or profiling table.
xa_emit_exports_term_onto(Acc) ->
    xa_asm(Acc, quad_data(0), quad_data(0), quad_data(0)).

%% Emit the 24-byte exports terminator carrying the in-bounds `BTBL` sentinel (`1112817986`) in its second qword.
xa_emit_exports_btbl_term_onto(Acc) ->
    xa_asm(Acc, quad_data(0), quad_data(1112817986), quad_data(0)).

%% Parse an unsigned decimal integer from `s` starting at `i` until delimiter byte `end-ch`, returning `nil` on mismatch.
xa_parse_uint_until(S, I, N, EndCh, Acc, GotP) ->
    case (I >= N) of
        true -> nil;
        false ->
            C = al_at(S, I),
            case (C =:= EndCh) of
                true -> case al_truthy(GotP) of
                    true -> Acc;
                    false -> nil
                end;
                false -> case ((C >= 48) andalso (C =< 57)) of
                    true -> xa_parse_uint_until(
                        S,
                        al_wrap((I + 1)),
                        N,
                        EndCh,
                        al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))),
                        true
                    );
                    false -> nil
                end
            end
    end.

%% Advance `i` past contiguous ASCII decimal digits in `s` up to `n`.
xa_skip_digits(S, I, N) ->
    case ((I < N) andalso
        al_truthy(begin
            C = al_at(S, I),
            ((C >= 48) andalso (C =< 57))
        end)) of
        true -> xa_skip_digits(S, al_wrap((I + 1)), N);
        false -> I
    end.

%% Skip an optional parallel-chunk prefix `_c<digits>_` starting at `pos` in `lbl`, returning the index after it.
xa_skip_chunk_pfx(Lbl, Pos, N) ->
    case ((al_wrap((N - Pos)) >= 4) andalso al_truthy(string_eq_at(Lbl, Pos, "_c"))) of
        true ->
            P = xa_skip_digits(Lbl, al_wrap((Pos + 2)), N),
            case ((P > al_wrap((Pos + 2))) andalso (P < N) andalso (al_at(Lbl, P) =:= 95)) of
                true -> al_wrap((P + 1));
                false -> Pos
            end;
        false -> Pos
    end.

%% Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>[_c<k>_]xclo_lam_f<fid>_*`), or `nil`.
xa_parse_lam_btbl_fid(Lbl, Objpfx) ->
    Pl = al_len(Objpfx),
    N = al_len(Lbl),
    case ((N >= al_wrap((Pl + 12))) andalso ((Pl =:= 0) orelse al_truthy(string_eq_at(Lbl, 0, Objpfx)))) of
        true ->
            P = xa_skip_chunk_pfx(Lbl, Pl, N),
            case ((al_wrap((N - P)) >= 12) andalso al_truthy(string_eq_at(Lbl, P, "xclo_lam_f"))) of
                true -> xa_parse_uint_until(Lbl, al_wrap((P + 10)), N, 95, 0, nil);
                false -> nil
            end;
        false -> nil
    end.

%% Emit `BTBL` entries mapping lifted-lambda closure labels to their owning function's name symbol,
%% plus a `name = 0` barrier entry before trailing top-level lambdas in non-XAO builds.
xa_emit_data_lam_btbl_loop(Items, Mod, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            It = al_car(Items),
            case ((is_list(It) andalso It =/= []) andalso
                (al_car(It) =:= 0) andalso
                al_pairp(al_cdr(It)) andalso
                is_list(al_nth(1, It))) of
                true ->
                    Clbl = al_nth(1, It),
                    case (Clbl =:= "xa_bt_top_bar_mark") of
                        true ->
                            xa_asm(
                                Acc,
                                quad_data(1),
                                quad_data(0),
                                quad_label("xa_bt_top_bar"),
                                xa_emit_data_lam_btbl_loop(al_cdr(Items), Mod)
                            );
                        false ->
                            Fid = xa_parse_lam_btbl_fid(Clbl, xa_cmod_xcmobjpfx(Mod)),
                            case (Fid =:= nil orelse Fid =:= []) of
                                true -> xa_emit_data_lam_btbl_loop(al_cdr(Items), Mod, Acc);
                                false ->
                                    Elbl = xa_obj_sym("xen_", Fid, Mod),
                                    xa_asm(
                                        Acc,
                                        quad_label(Elbl),
                                        quad_label(Clbl),
                                        quad_data(0),
                                        xa_emit_data_lam_btbl_loop(al_cdr(Items), Mod)
                                    )
                            end
                    end;
                false -> xa_emit_data_lam_btbl_loop(al_cdr(Items), Mod, Acc)
            end
    end.

%% Emit `(name-ptr, call-count, cycle-total)` profiling table entries (`xpc_*_c`/`xpc_*_t`) for every module function.
xa_emit_data_prof_loop(Names, Mod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> xa_emit_exports_term_onto(Acc);
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Elbl = xa_obj_sym("xen_", Fid, Mod),
            Clbl = xa_cat3("xpc_", al_str(Fid), "_c"),
            Tlbl = xa_cat3("xpc_", al_str(Fid), "_t"),
            xa_asm(
                Acc,
                quad_label(Elbl),
                label(Clbl),
                quad_data(0),
                label(Tlbl),
                quad_data(0),
                xa_emit_data_prof_loop(al_cdr(Names), Mod)
            )
    end.

%% Emit the aligned `xa_prof_table` symbol (empty single-zero word when `--profile` is disabled).
xa_emit_data_prof_table(Mod, Acc) ->
    B0 = xa_asm(Acc, align8()),
    B1 = xa_asm(B0, label("xa_prof_table")),
    case al_null(xa_cmod_xcmprof(Mod)) of
        true -> xa_asm(B1, quad_data(0));
        false -> xa_emit_data_prof_loop(xa_cmod_xcmfunord(Mod), Mod, B1)
    end.

%% Read whole literal qword records; a relocation or any other directive ends the run.
xa_air_pool_qwords(Xs, Words) ->
    case ((is_list(Xs) andalso Xs =/= []) andalso
        (caar(Xs) =:= 46) andalso
        is_number(al_car(al_cdr(al_car(Xs))))) of
        true -> xa_air_pool_qwords(al_cdr(Xs), al_cons(al_car(al_cdr(al_car(Xs))), Words));
        false -> al_cons(Words, Xs)
    end.

%% Compare full payloads after the first-word lookup: distinct tables can share the same first word.
xa_air_pool_qwords_find(Words, Bucket) ->
    case (Bucket =:= nil orelse Bucket =:= []) of
        true -> nil;
        false -> case (Words =:= caar(Bucket)) of
            true -> cdar(Bucket);
            false -> xa_air_pool_qwords_find(Words, al_cdr(Bucket))
        end
    end.

%% Move one already-validated literal run onto the reversed output.
xa_air_pool_qwords_copy(Xs, End, Acc) ->
    case (Xs =:= End) of
        true -> Acc;
        false -> xa_air_pool_qwords_copy(al_cdr(Xs), End, al_cons(al_car(Xs), Acc))
    end.

%% Pool large backend-generated numeric constants, leaving addresses, strings, boxed data and mutable globals alone.
%% Both native backends emit an align8/xb*_dr_ label/qword run for an address of an immutable raw data literal.
xa_air_pool_raw_data_loop(Xs, Table, Aliases, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Aliases, Acc);
        false ->
            F = al_car(Xs),
            Lab = al_car(al_cdr(Xs)),
            Nm = case (al_car(Lab) =:= 0) of
                true -> al_car(al_cdr(Lab));
                false -> nil
            end,
            Body = al_cdr(al_cdr(Xs)),
            case ((al_car(F) =:= 50) andalso
                is_list(Nm) andalso
                (al_truthy(string_eq_at(Nm, 0, "xbx_dr_")) orelse al_truthy(string_eq_at(Nm, 0, "xba_dr_"))) andalso
                (caar(Body) =:= 46)) of
                true ->
                    Run = xa_air_pool_qwords(Body, nil),
                    Words = al_car(Run),
                    Rest = al_cdr(Run),
                    Acc1 = [Lab | al_cons(F, Acc)],
                    case ((xa_list_len(Words) >= 16) andalso
                        ((Rest =:= nil orelse Rest =:= []) orelse (caar(Rest) =:= 50) orelse (caar(Rest) =:= 0))) of
                        true ->
                            Key = al_car(al_cdr(al_car(Body))),
                            Bucket = maps:get(Key, Table, nil),
                            Canon = xa_air_pool_qwords_find(Words, Bucket),
                            case (Canon =:= nil orelse Canon =:= []) of
                                true ->
                                    xa_air_pool_raw_data_loop(
                                        Rest,
                                        al_put(Table, Key, al_cons(al_cons(Words, Nm), Bucket)),
                                        Aliases,
                                        xa_air_pool_qwords_copy(Body, Rest, Acc1)
                                    );
                                false ->
                                    xa_air_pool_raw_data_loop(
                                        Rest,
                                        Table,
                                        al_put(Aliases, Canon, al_cons(Lab, maps:get(Canon, Aliases, nil))),
                                        al_cons(F, Acc)
                                    )
                            end;
                        false -> xa_air_pool_raw_data_loop(Rest, Table, Aliases, xa_air_pool_qwords_copy(Body, Rest, Acc1))
                    end;
                false -> xa_air_pool_raw_data_loop(al_cdr(Xs), Table, Aliases, al_cons(F, Acc))
            end
    end.

%% Bind every original relocation target at its canonical payload. Put aliases before the canonical label so the
%% canonical symbol still spans the full record in object symbol tables.
xa_air_pool_raw_data_aliases(Xs, Aliases, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            F = al_car(Xs),
            More = case (al_car(F) =:= 0) of
                true -> maps:get(al_car(al_cdr(F)), Aliases, nil);
                false -> nil
            end,
            xa_air_pool_raw_data_aliases(al_cdr(Xs), Aliases, xa_rev_prepend(More, al_cons(F, Acc)))
    end.

%% Convert reversed data IR to forward order, sharing raw runtime constants without changing code or relocations.
xa_air_pool_raw_data(Xs) ->
    Fwd = lists:reverse(Xs),
    R = xa_air_pool_raw_data_loop(Fwd, #{}, #{}, nil),
    Aliases = al_car(R),
    case (al_len(Aliases) =:= 0) of
        true -> Fwd;
        false -> xa_air_pool_raw_data_aliases(al_cdr(R), Aliases, nil)
    end.

%% Assemble user data, optionally pooling native constants and appending the native backtrace extension.
xa_build_user_data_opts(Mod, PoolP, BtblP) ->
    Rbigs = lists:reverse(xa_cmod_xcmbigord(Mod)),
    Rsyms = lists:reverse(xa_cmod_xcmsymord(Mod)),
    D0 = xa_asm(nil, label("xa_user_globals_start")),
    D1 = xa_asm(D0, label("xa_const_globals_start")),
    D2 = xa_emit_data_bigslots(Rbigs, Mod, D1),
    D3 = xa_emit_data_quoslots(lists:reverse(xa_cmod_xcmquos(Mod)), Mod, D2),
    D4 = xa_emit_data_symslots(Rsyms, Mod, D3),
    D4b = xa_asm(D4, label("xa_const_globals_end")),
    D4c = xa_asm(D4b, label("xa_mut_globals_start")),
    D4d = xa_emit_data_globs(lists:reverse(xa_cmod_xcmglobord(Mod)), Mod, D4c),
    D4e = xa_asm(D4d, label("xa_mut_globals_end")),
    D5 = xa_asm(D4e, label("xa_user_globals_end")),
    D6 = xa_emit_data_symstrs(Rsyms, Mod, D5),
    D7 = xa_emit_data_bigstrs(Rbigs, Mod, D6),
    D8 = xa_emit_data_strs(lists:reverse(xa_cmod_xcmstrord(Mod)), Mod, D7),
    D8b = xa_rev_prepend(
        case al_truthy(PoolP) of
            true -> xa_air_pool_raw_data(xa_cmod_xcmdata(Mod));
            false -> lists:reverse(xa_cmod_xcmdata(Mod))
        end,
        D8
    ),
    D9 = xa_emit_data_fnclos(xa_cmod_xcmfunord(Mod), Mod, D8b),
    D10 = xa_asm(D9, label("xa_exports_table")),
    D11 = xa_emit_data_exports_body(xa_host_export_names_for(Mod), Mod, D10),
    D12 = case al_truthy(BtblP) of
        true -> xa_emit_data_btbl(Mod, D11);
        false -> D11
    end,
    _Th1 = D12,
    _Th2 = xa_emit_exports_term_onto(_Th1),
    _Th3 = xa_emit_data_prof_table(Mod, _Th2),
    lists:reverse(_Th3).

%% Append the metadata used to symbolize native return addresses, after the public export entries.
xa_emit_data_btbl(Mod, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_emit_exports_btbl_term_onto(_Th1),
    _Th3 = xa_emit_data_exports_body(xa_cmod_xcmfunord(Mod), Mod, _Th2),
    xa_emit_data_lam_btbl_loop(xa_cmod_xcmdata(Mod), Mod, _Th3).

%% Preserve the original data layout for JIT and other emitters not using the portable AOT constant pool.
xa_build_user_data(Mod) ->
    xa_build_user_data_opts(Mod, nil, true).

%% Emit static function name C-strings (`xen_*`) and closures (`xclo_*`) only for labels present in `live-m`.
% local
xa_emit_data_fnclos_live(Names, Mod, LiveM, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Arity = al_nth(1, Frec),
            Flbl = xa_fn_lbl_of(Fid, Fname, Mod),
            Clbl = xa_clo_lbl_of(Fid, Fname, Mod),
            Elbl = xa_obj_sym("xen_", Fid, Mod),
            A1 = case al_truthy(xa_sb_has_p(Elbl, LiveM)) of
                true -> xa_rt_data_cstr(Elbl, Fname, Acc);
                false -> Acc
            end,
            A2 = case al_truthy(xa_sb_has_p(Clbl, LiveM)) of
                true -> xa_rt_data_bclo(Clbl, Flbl, Arity, A1);
                false -> A1
            end,
            xa_emit_data_fnclos_live(al_cdr(Names), Mod, LiveM, A2)
    end.

%% Select pooling only for native AOT finalization; code and labels have all been collected at this point.
xa_build_user_data_pooled(Mod) ->
    xa_build_user_data_opts(Mod, true, true).

%% Pooled user data shaking dead `xa_exports_table`, `btbl`, `xen_*`, `xclo_*`, and `xa_prof_table` when unreferenced.
xa_build_user_data_shaken(Mod, LiveM) ->
    case ((LiveM =:= nil orelse LiveM =:= []) orelse al_truthy(xa_sb_has_p("xa_exports_table", LiveM))) of
        true -> xa_build_user_data_opts(Mod, true, true);
        false ->
            Rbigs = lists:reverse(xa_cmod_xcmbigord(Mod)),
            Rsyms = lists:reverse(xa_cmod_xcmsymord(Mod)),
            D0 = xa_asm(nil, label("xa_user_globals_start")),
            D1 = xa_asm(D0, label("xa_const_globals_start")),
            D2 = xa_emit_data_bigslots(Rbigs, Mod, D1),
            D3 = xa_emit_data_quoslots(lists:reverse(xa_cmod_xcmquos(Mod)), Mod, D2),
            D4 = xa_emit_data_symslots(Rsyms, Mod, D3),
            D4b = xa_asm(D4, label("xa_const_globals_end")),
            D4c = xa_asm(D4b, label("xa_mut_globals_start")),
            D4d = xa_emit_data_globs(lists:reverse(xa_cmod_xcmglobord(Mod)), Mod, D4c),
            D4e = xa_asm(D4d, label("xa_mut_globals_end")),
            D5 = xa_asm(D4e, label("xa_user_globals_end")),
            D6 = xa_emit_data_symstrs(Rsyms, Mod, D5),
            D7 = xa_emit_data_bigstrs(Rbigs, Mod, D6),
            D8 = xa_emit_data_strs(lists:reverse(xa_cmod_xcmstrord(Mod)), Mod, D7),
            D8b = xa_rev_prepend(xa_air_pool_raw_data(xa_cmod_xcmdata(Mod)), D8),
            D9 = xa_emit_data_fnclos_live(xa_cmod_xcmfunord(Mod), Mod, LiveM, D8b),
            D10 = case al_truthy(xa_sb_has_p("xa_prof_table", LiveM)) of
                true -> xa_emit_data_prof_table(Mod, D9);
                false -> D9
            end,
            lists:reverse(D10)
    end.

%% Run either `-O2` or standard `-O1` IR peephole optimization on a function's instruction list.
xa_peephole_for_mod(Insts, Mod) ->
    case al_truthy(xa_cmod_o2_p(Mod)) of
        true -> xa_peephole_o2(Insts);
        false -> xa_peephole(Insts)
    end.

%% Split a list into its first `k` elements and remaining tail for parallel chunk partitioning.
xa_take_drop(Xs, K, Acc) ->
    case ((K =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> al_cons(lists:reverse(Acc), Xs);
        false -> xa_take_drop(al_cdr(Xs), (K - 1), al_cons(al_car(Xs), Acc))
    end.

%% Fast-clear the module's code buffer (`car`) without rebuilding the outer `cmod` tuple during parallel chunk compilation.
xa_par_reset_code(Mod) ->
    al_cons(nil, al_cdr(Mod)).

%% Extract string-named label definitions and chunk-relative offsets from a compiled instruction sequence.
xa_par_collect_str_defs(Insts, Tbl, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            case (al_car(Ins) =:= 0) of
                true ->
                    Lbl = al_nth(1, Ins),
                    case is_list(Lbl) of
                        true ->
                            Addr = xa_sb_get_val(Lbl, Tbl),
                            case (Addr =:= nil orelse Addr =:= []) of
                                true -> xa_par_collect_str_defs(al_cdr(Insts), Tbl, Acc);
                                false -> xa_par_collect_str_defs(al_cdr(Insts), Tbl, al_cons(al_cons(Lbl, Addr), Acc))
                            end;
                        false -> xa_par_collect_str_defs(al_cdr(Insts), Tbl, Acc)
                    end;
                false -> xa_par_collect_str_defs(al_cdr(Insts), Tbl, Acc)
            end
    end.

%% Stream one numeric worker function and collect named definitions from its layout events, not a third IR walk.
xa_par_stream_fn(Insts0, Sst, Sdefs) ->
    Insts = xa_x64_compact_tc_stores(Insts0),
    Pos = al_car(Sst),
    Gtbl = al_nth(1, Sst),
    Acc = al_nth(2, Sst),
    P1 = xa_stream_pass1_align_fn(Insts, Pos, 0, nil, 0),
    case (P1 =:= nil orelse P1 =:= []) of
        true ->
            Out = xa_stream_add_fn_ir(Insts, 0, Sst),
            al_cons(Out, xa_par_collect_str_defs(Insts, al_nth(1, Out), Sdefs));
        false ->
            Nlbls = al_nth(3, P1),
            case (Nlbls =:= 0) of
                true -> al_cons([al_car(P1), Gtbl, xa_stream_fn_pass2_loop(Insts, Pos, Gtbl, nil, nil, Acc)], Sdefs);
                false ->
                    Evts = lists:reverse(al_nth(2, P1)),
                    Usemap = (Nlbls > 8),
                    Ltbl = case al_truthy(Usemap) of
                        true -> #{};
                        false -> nil
                    end,
                    Lay = case al_truthy(al_nth(4, P1)) of
                        true ->
                            Tbla = case al_truthy(Usemap) of
                                true -> xa_build_tbla_map(Evts, #{});
                                false -> xa_build_tbla_alist(Evts, nil)
                            end,
                            Rel = xa_relax_fn_events(Evts, Pos, 0, Tbla, Usemap, Gtbl, Ltbl, nil),
                            al_cons(al_wrap((al_car(Rel) + al_nth(1, P1))), al_cdr(Rel));
                        false ->
                            Tp = xa_apply_evts_nobr(Evts, 0, Usemap, Gtbl, Ltbl),
                            [al_car(P1), al_car(Tp), al_cdr(Tp), nil]
                    end,
                    G1 = al_nth(1, Lay),
                    A1 = xa_stream_fn_pass2_loop(Insts, Pos, G1, al_nth(2, Lay), al_nth(3, Lay), Acc),
                    al_cons([al_car(Lay), G1, A1], xa_par_add_event_defs(Evts, G1, Sdefs))
            end
    end.

%% Export only named labels, in reverse definition order matching the worker's original IR walk.
xa_par_add_event_defs(Evts, Tbl, Acc) ->
    case (Evts =:= nil orelse Evts =:= []) of
        true -> Acc;
        false ->
            Ev = al_car(Evts),
            case ((is_list(Ev) andalso Ev =/= []) andalso ((al_car(Ev) band 63) =:= 0)) of
                true ->
                    Lbl = al_cdr(al_cdr(Ev)),
                    case is_list(Lbl) of
                        true -> xa_par_add_event_defs(al_cdr(Evts), Tbl, al_cons(al_cons(Lbl, maps:get(Lbl, Tbl, nil)), Acc));
                        false -> xa_par_add_event_defs(al_cdr(Evts), Tbl, Acc)
                    end;
                false -> xa_par_add_event_defs(al_cdr(Evts), Tbl, Acc)
            end
    end.

%% Pack bytes `[lo, hi)` (`1 <= hi - lo <= 6`) of `s` little-endian into a fixnum code chunk (`len` in bits 56..63).
% local
xa_par_pack_str_word(S, Lo, Hi, Shift, Acc) ->
    case (Lo >= Hi) of
        true -> Acc;
        false ->
            xa_par_pack_str_word(
                S,
                al_wrap((Lo + 1)),
                Hi,
                al_wrap((Shift + 8)),
                (Acc bor al_wrap((al_at(S, Lo) bsl (Shift band 63))))
            )
    end.

%% Count total packed `i64-vec` words in reversed code accumulator `cacc` with zero allocations.
% local
% -spec xa_par_count_cacc(any(), integer()) -> integer().
xa_par_count_cacc(Cacc, Acc) ->
    case (Cacc =:= nil orelse Cacc =:= []) of
        true -> Acc;
        false ->
            El = al_car(Cacc),
            xa_par_count_cacc(
                al_cdr(Cacc),
                al_wrap((Acc + case is_list(El) of
                    true -> al_wrap(al_div(al_wrap((al_len(El) + 5)), 6));
                    false -> 1
                end))
            )
    end.

%% Fill `!i64-vec` `out` in reverse from `dst` downward for string bytes `[0, pos)` of `s`, then resume `xa-par-fill-cacc`.
% local
% !unique: Out: !i64-vec
% -spec xa_par_fill_str(any(), integer(), any(), integer(), integer(), list(integer()), any()) -> any().
xa_par_fill_str(S, Pos, Cacc, RevIdx, Dst, Out, RelsFwd) ->
    case (Pos =< 0) of
        true -> xa_par_fill_cacc(Cacc, RevIdx, Dst, Out, RelsFwd);
        false ->
            K = case (Pos >= 6) of
                true -> 6;
                false -> Pos
            end,
            Lo = al_wrap((Pos - K)),
            W = xa_par_pack_str_word(S, Lo, Pos, 0, al_wrap((K bsl 56))),
            xa_par_fill_str(
                S,
                Lo,
                Cacc,
                al_wrap((RevIdx + 1)),
                al_wrap((Dst - 1)),
                i64_vec_set(Out, Dst, W),
                RelsFwd
            )
    end.

%% Fill `!i64-vec` `out` in place from `dst` downward while collecting indexed relocations in `rels-fwd`.
% local
% !unique: Out: !i64-vec
% -spec xa_par_fill_cacc(any(), integer(), integer(), list(integer()), any()) -> any().
xa_par_fill_cacc(Cacc, RevIdx, Dst, Out, RelsFwd) ->
    case (Cacc =:= nil orelse Cacc =:= []) of
        true -> [RevIdx, Out, RelsFwd];
        false ->
            El = al_car(Cacc),
            case (is_list(El) andalso El =/= []) of
                true -> xa_par_fill_cacc(
                    al_cdr(Cacc),
                    al_wrap((RevIdx + 1)),
                    al_wrap((Dst - 1)),
                    Out,
                    al_cons(al_cons(RevIdx, El), RelsFwd)
                );
                false -> case is_list(El) of
                    true -> xa_par_fill_str(El, al_len(El), al_cdr(Cacc), RevIdx, Dst, Out, RelsFwd);
                    false -> xa_par_fill_cacc(
                        al_cdr(Cacc),
                        al_wrap((RevIdx + 1)),
                        al_wrap((Dst - 1)),
                        i64_vec_set(Out, Dst, El),
                        RelsFwd
                    )
                end
            end
    end.

%% Split a raw byte-string chunk in reverse code accumulator `cacc` into 1..6 byte packed fixnum chunks for `i64-vec`.
% local
xa_par_pack_str(S, Pos, Cacc, RevIdx, PkFwd, RelsFwd) ->
    case (Pos =< 0) of
        true -> xa_par_pack_cacc(Cacc, RevIdx, PkFwd, RelsFwd);
        false ->
            K = case (Pos >= 6) of
                true -> 6;
                false -> Pos
            end,
            Lo = al_wrap((Pos - K)),
            W = xa_par_pack_str_word(S, Lo, Pos, 0, al_wrap((K bsl 56))),
            xa_par_pack_str(S, Lo, Cacc, al_wrap((RevIdx + 1)), al_cons(W, PkFwd), RelsFwd)
    end.

%% Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer.
xa_par_pack_cacc(Cacc, RevIdx, PkFwd, RelsFwd) ->
    case ((RevIdx =:= 0) andalso
        (PkFwd =:= nil orelse PkFwd =:= []) andalso
        (RelsFwd =:= nil orelse RelsFwd =:= [])) of
        true -> Total = xa_par_count_cacc(Cacc, 0),
        case (Total =:= 0) of
            true -> [0, al_vec(lists:duplicate(0, 0)), nil];
            false -> xa_par_fill_cacc(Cacc, 0, al_wrap((Total - 1)), al_vec(lists:duplicate(Total, 0)), nil)
        end;
        false -> case (Cacc =:= nil orelse Cacc =:= []) of
            true -> [RevIdx, al_vec(PkFwd), RelsFwd];
            false -> El = al_car(Cacc),
            case (is_list(El) andalso El =/= []) of
                true -> xa_par_pack_cacc(
                    al_cdr(Cacc),
                    al_wrap((RevIdx + 1)),
                    al_cons(0, PkFwd),
                    al_cons(al_cons(RevIdx, El), RelsFwd)
                );
                false -> case is_list(El) of
                    true -> xa_par_pack_str(El, al_len(El), al_cdr(Cacc), RevIdx, PkFwd, RelsFwd);
                    false -> xa_par_pack_cacc(al_cdr(Cacc), al_wrap((RevIdx + 1)), al_cons(El, PkFwd), RelsFwd)
                end
            end
        end
    end.

%% Prepend `n` single-byte `nop` (0x90) instructions to 16-byte-align a parallel code chunk.
xa_push_nops(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_push_nops(al_wrap((N - 1)), al_cons(xa_pk1(144), Acc))
    end.

%% Relocate a worker chunk's label definitions by adding `chunk-vbase` into the global assembler label table.
xa_par_shift_defs(Sdefs, ChunkVbase, Gtbl) ->
    case (Sdefs =:= nil orelse Sdefs =:= []) of
        true -> Gtbl;
        false ->
            D = al_car(Sdefs),
            xa_par_shift_defs(
                al_cdr(Sdefs),
                ChunkVbase,
                xa_lbl_put(al_car(D), al_wrap((ChunkVbase + al_cdr(D))), Gtbl)
            )
    end.

%% Unpack a worker's packed `i64-vec` and shift its relocations by `chunk-vbase` back into the master code accumulator.
xa_par_unpack_pvec(Pvec, Idx, Plen, Last, Rels, ChunkVbase, Acc) ->
    case (Idx >= Plen) of
        true -> Acc;
        false -> case ((not (Rels =:= nil orelse Rels =:= [])) andalso
            (Idx =:= al_wrap((Last - al_car(al_car(Rels)))))) of
            true -> El = al_cdr(al_car(Rels)),
            Ref = al_cons(al_car(El), al_wrap((ChunkVbase + al_cdr(El)))),
            xa_par_unpack_pvec(
                Pvec,
                al_wrap((Idx + 1)),
                Plen,
                Last,
                al_cdr(Rels),
                ChunkVbase,
                al_cons(Ref, Acc)
            );
            false -> xa_par_unpack_pvec(
                Pvec,
                al_wrap((Idx + 1)),
                Plen,
                Last,
                Rels,
                ChunkVbase,
                al_cons(al_at(Pvec, Idx), Acc)
            )
        end
    end.

%% Merge a worker's newly interned symbol/string/bignum entries into the master module intern table.
xa_par_merge_intern_map(Ord, Tbl) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Tbl;
        false ->
            It = al_car(Ord),
            case al_null(xa_sb_get(al_cdr(It), Tbl)) of
                true -> xa_par_merge_intern_map(al_cdr(Ord), xa_sb_put(al_cdr(It), al_car(It), Tbl));
                false -> xa_par_merge_intern_map(al_cdr(Ord), Tbl)
            end
    end.

%% Push all elements of a vector onto the pre-interning traversal stack.
xa_par_push_vec(V, Idx, Acc) ->
    case (Idx < 0) of
        true -> Acc;
        false -> xa_par_push_vec(V, (Idx - 1), al_cons(al_at(V, Idx), Acc))
    end.

%% Pre-intern a `case` datum (string, bignum, or non-keyword symbol) into the master module before forking parallel workers.
xa_par_preintern_case_key(K, Mod) ->
    case (K =:= nil orelse K =:= []) of
        true -> Mod;
        false -> case is_list(K) of
            true -> al_cdr(xa_cmod_intern_str(K, Mod));
            false -> case is_number(K) of
                true -> case al_truthy(xa_fixnum_fits(K)) of
                    true -> Mod;
                    false -> al_cdr(xa_cmod_intern_big(al_str(K), Mod))
                end;
                false -> case is_atom(K) of
                    true -> Low = string:lowercase(al_str(K)),
                    case ((K =:= true) orelse (Low =:= "else") orelse (Low =:= "otherwise") orelse (Low =:= "default")) of
                        true -> Mod;
                        false -> al_cdr(xa_cmod_intern_sym(Low, Mod))
                    end;
                    false -> Mod
                end
            end
        end
    end.

%% Pre-intern a list of `case` datums before parallel compilation.
xa_par_preintern_case_keys(Ks, Mod) ->
    case al_null((is_list(Ks) andalso Ks =/= [])) of
        true -> Mod;
        false -> xa_par_preintern_case_keys(al_cdr(Ks), xa_par_preintern_case_key(al_car(Ks), Mod))
    end.

%% Pre-intern all datum keys of `case` clauses and push their clause bodies onto the pre-intern traversal stack.
xa_par_preintern_case_cls(Cls, Mod, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> al_cons(Mod, Stk);
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true ->
                    Kh = al_car(Cl),
                    M1 = case (is_list(Kh) andalso Kh =/= []) of
                        true -> xa_par_preintern_case_keys(Kh, Mod);
                        false -> xa_par_preintern_case_key(Kh, Mod)
                    end,
                    xa_par_preintern_case_cls(al_cdr(Cls), M1, al_cons(al_cdr(Cl), Stk));
                false -> xa_par_preintern_case_cls(al_cdr(Cls), Mod, Stk)
            end
    end.

%% Pre-intern one node directly along list spines, skipping symbol/fixnum heads with zero stack consing while
%% preserving exact left-to-right literal intern order.
xa_par_preintern_node(Cur, Rem, Mod) ->
    case (is_list(Cur) andalso Cur =/= []) of
        true -> Hd = al_car(Cur),
        Tl = al_cdr(Cur),
        case (Hd =:= quote) of
            true -> M1 = case (is_list(Tl) andalso Tl =/= []) of
                true ->
                    Qv = al_car(Tl),
                    case is_list(Qv) of
                        true -> al_cdr(xa_cmod_intern_str(Qv, Mod));
                        false -> case is_number(Qv) of
                            true -> case al_truthy(xa_fixnum_fits(Qv)) of
                                true -> Mod;
                                false -> al_cdr(xa_cmod_intern_big(al_str(Qv), Mod))
                            end;
                            false -> case (is_atom(Qv) andalso (not (Qv =:= nil orelse Qv =:= [])) andalso (not (Qv =:= true))) of
                                true -> al_cdr(xa_cmod_intern_sym(al_str(Qv), Mod));
                                false -> Mod
                            end
                        end
                    end;
                false -> Mod
            end,
            case (Rem =:= nil orelse Rem =:= []) of
                true -> M1;
                false -> xa_par_preintern_node(al_car(Rem), al_cdr(Rem), M1)
            end;
            false -> case ((Hd =:= 'case') andalso (is_list(Tl) andalso Tl =/= [])) of
                true -> Pr = xa_par_preintern_case_cls(al_cdr(Tl), Mod, al_cons(al_car(Tl), Rem)),
                xa_par_preintern_loop(al_cdr(Pr), al_car(Pr));
                false -> case (is_list(Hd) andalso Hd =/= []) of
                    true -> xa_par_preintern_node(
                        Hd,
                        case (Tl =:= nil orelse Tl =:= []) of
                            true -> Rem;
                            false -> al_cons(Tl, Rem)
                        end,
                        Mod
                    );
                    false -> case (is_atom(Hd) orelse (Hd =:= nil orelse Hd =:= [])) of
                        true -> case (not (Tl =:= nil orelse Tl =:= [])) of
                            true -> xa_par_preintern_node(Tl, Rem, Mod);
                            false -> case (Rem =:= nil orelse Rem =:= []) of
                                true -> Mod;
                                false -> xa_par_preintern_node(al_car(Rem), al_cdr(Rem), Mod)
                            end
                        end;
                        false -> case is_list(Hd) of
                            true -> M1_1 = al_cdr(xa_cmod_intern_str(Hd, Mod)),
                            case (not (Tl =:= nil orelse Tl =:= [])) of
                                true -> xa_par_preintern_node(Tl, Rem, M1_1);
                                false -> case (Rem =:= nil orelse Rem =:= []) of
                                    true -> M1_1;
                                    false -> xa_par_preintern_node(al_car(Rem), al_cdr(Rem), M1_1)
                                end
                            end;
                            false -> case is_number(Hd) of
                                true -> M1_2 = case al_truthy(xa_fixnum_fits(Hd)) of
                                    true -> Mod;
                                    false -> al_cdr(xa_cmod_intern_big(al_str(Hd), Mod))
                                end,
                                case (not (Tl =:= nil orelse Tl =:= [])) of
                                    true -> xa_par_preintern_node(Tl, Rem, M1_2);
                                    false -> case (Rem =:= nil orelse Rem =:= []) of
                                        true -> M1_2;
                                        false -> xa_par_preintern_node(al_car(Rem), al_cdr(Rem), M1_2)
                                    end
                                end;
                                false -> case (is_tuple(Hd) andalso element(1, Hd) =:= al_vec) of
                                    true -> xa_par_preintern_loop(
                                        xa_par_push_vec(
                                            Hd,
                                            (al_len(Hd) - 1),
                                            case (Tl =:= nil orelse Tl =:= []) of
                                                true -> Rem;
                                                false -> al_cons(Tl, Rem)
                                            end
                                        ),
                                        Mod
                                    );
                                    false -> case (not (Tl =:= nil orelse Tl =:= [])) of
                                        true -> xa_par_preintern_node(Tl, Rem, Mod);
                                        false -> case (Rem =:= nil orelse Rem =:= []) of
                                            true -> Mod;
                                            false -> xa_par_preintern_node(al_car(Rem), al_cdr(Rem), Mod)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end;
        false -> case is_list(Cur) of
            true -> M1_3 = al_cdr(xa_cmod_intern_str(Cur, Mod)),
            case (Rem =:= nil orelse Rem =:= []) of
                true -> M1_3;
                false -> xa_par_preintern_node(al_car(Rem), al_cdr(Rem), M1_3)
            end;
            false -> case is_number(Cur) of
                true -> M1_4 = case al_truthy(xa_fixnum_fits(Cur)) of
                    true -> Mod;
                    false -> al_cdr(xa_cmod_intern_big(al_str(Cur), Mod))
                end,
                case (Rem =:= nil orelse Rem =:= []) of
                    true -> M1_4;
                    false -> xa_par_preintern_node(al_car(Rem), al_cdr(Rem), M1_4)
                end;
                false -> case (is_tuple(Cur) andalso element(1, Cur) =:= al_vec) of
                    true -> xa_par_preintern_loop(xa_par_push_vec(Cur, (al_len(Cur) - 1), Rem), Mod);
                    false -> case (Rem =:= nil orelse Rem =:= []) of
                        true -> Mod;
                        false -> xa_par_preintern_node(al_car(Rem), al_cdr(Rem), Mod)
                    end
                end
            end
        end
    end.

%% Visit literals in source order so parallel workers share the same pre-assigned IDs.
xa_par_preintern_loop(Stk, Mod) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Mod;
        false -> xa_par_preintern_node(al_car(Stk), al_cdr(Stk), Mod)
    end.

%% Pre-intern literals across all module functions (including `--trace` wrappers) prior to 4-way parallel codegen.
xa_par_preintern_defuns(Names, Mod) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Mod;
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Tr = xa_maybe_trace_fn(Fname, al_nth(2, Frec), al_nth(3, Frec), Mod),
            xa_par_preintern_defuns(al_cdr(Names), xa_par_preintern_loop([al_cdr(Tr)], Mod))
    end.

%% Merge parallel worker chunk outputs in `[idx, end-idx)` (relocated code/vecs, labels, cold IR, interned literals, data) into the master module.
xa_par_merge_chunks_range(ResVec, Idx, EndIdx, Mod1b, Vbase, Pos, Gtbl, Acc, Cold, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data, KeepVecP) ->
    case (Idx >= EndIdx) of
        true ->
            Mod2 = xa_cmod_upd(
                Mod1b,
                ':code',
                nil,
                ':cold',
                Cold,
                ':id',
                (xa_cmod_xcmid(Mod1b) + ((EndIdx + 1) * 10000000)),
                ':lams',
                nil,
                ':syms',
                Syms,
                ':symord',
                Symord,
                ':strs',
                Strs,
                ':strord',
                Strord,
                ':bigs',
                Bigs,
                ':bigord',
                Bigord,
                ':quos',
                Quos,
                ':data',
                Data
            ),
            [Mod2 | [Pos, Gtbl, Acc]];
        false ->
            Cres = al_at(ResVec, Idx),
            Cpos = al_nth(0, Cres),
            Plen = al_nth(1, Cres),
            Pvec = al_nth(2, Cres),
            Rels = al_nth(3, Cres),
            Sdefs = al_nth(4, Cres),
            Cvbase = al_wrap((Vbase + Pos)),
            Gtbl1 = xa_par_shift_defs(Sdefs, Cvbase, Gtbl),
            Acc1 = case al_truthy(KeepVecP) of
                true ->
                    case (Plen =:= 0) of
                        true -> Acc;
                        false -> al_cons(al_vec([Pvec, Plen, Rels, Cvbase]), Acc)
                    end;
                false -> xa_par_unpack_pvec(Pvec, 0, Plen, al_wrap((Plen - 1)), Rels, Cvbase, Acc)
            end,
            Cold1 = xa_append_fast(al_nth(5, Cres), Cold),
            Csyms = al_nth(6, Cres),
            Cstrs = al_nth(7, Cres),
            Cbigs = al_nth(8, Cres),
            Syms1 = xa_par_merge_intern_map(Csyms, Syms),
            Symord1 = xa_append_fast(Csyms, Symord),
            Strs1 = xa_par_merge_intern_map(Cstrs, Strs),
            Strord1 = xa_append_fast(Cstrs, Strord),
            Bigs1 = xa_par_merge_intern_map(Cbigs, Bigs),
            Bigord1 = xa_append_fast(Cbigs, Bigord),
            Quos1 = xa_append_fast(al_nth(9, Cres), Quos),
            Data1 = xa_append_fast(al_nth(10, Cres), Data),
            xa_par_merge_chunks_range(
                ResVec,
                al_wrap((Idx + 1)),
                EndIdx,
                xa_dws_merge_dbg_cmod(Mod1b, Cres, 11),
                Vbase,
                al_wrap((Pos + Cpos)),
                Gtbl1,
                Acc1,
                Cold1,
                Syms1,
                Symord1,
                Strs1,
                Strord1,
                Bigs1,
                Bigord1,
                Quos1,
                Data1,
                KeepVecP
            )
    end.

%% Merge all parallel worker chunk outputs in `res-vec` into the master module.
xa_par_merge_chunks_opts(ResVec, Idx, Mod1b, Vbase, Pos, Gtbl, Acc, Cold, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data, KeepVecP) ->
    xa_par_merge_chunks_range(
        ResVec,
        Idx,
        al_len(ResVec),
        Mod1b,
        Vbase,
        Pos,
        Gtbl,
        Acc,
        Cold,
        Syms,
        Symord,
        Strs,
        Strord,
        Bigs,
        Bigord,
        Quos,
        Data,
        KeepVecP
    ).

%% Whether `xa-o2-precheck-types-with` checks anything (it returns non-nil exactly then).
xa_o2_precheck_applies_p(Mod) ->
    (not (al_truthy(xa_cmod_no_typecheck_p(Mod)) orelse
    al_truthy(xa_typ_table_empty_p(xa_cmod_typtbl(Mod))))).

%% Run a deferred frontend type check: `(o2pre mod mres)` (the `-O2` declared-type precheck) or `(gtyp names funs tops
%% ft2 st0 msets wlim)` (the generic checker over the pre-strip bodies). Both only validate, raising on a type error, so
%% this returns `t`.
xa_air_run_deferred_chk(Chk) ->
    case (Chk =:= nil orelse Chk =:= []) of
        true -> true;
        false -> case (al_car(Chk) =:= o2pre) of
            true -> _M = xa_o2_precheck_types_with(al_nth(1, Chk), al_nth(2, Chk)),
            true;
            false -> _G = xa_gtyp_check_mod_lim(
                al_nth(1, Chk),
                al_nth(2, Chk),
                al_nth(3, Chk),
                al_nth(4, Chk),
                al_nth(5, Chk),
                al_nth(6, Chk),
                al_nth(7, Chk)
            ),
            true
        end
    end.

%% Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away,
%% reusing precomputed `mres-tbl` entries during fixparam inference.
xa_o2_precheck_types_with(Mod, MresTbl) ->
    case (al_truthy(xa_cmod_no_typecheck_p(Mod)) orelse
        al_truthy(xa_typ_table_empty_p(xa_cmod_typtbl(Mod)))) of
        true -> nil;
        false -> xa_infer_types_mod_opts(xa_infer_fixparams_with(Mod, MresTbl), true, nil)
    end.

%% Dispatch AArch64 W^X JIT compilation to the AIR AArch64 backend.
% !caps: (!jit !io !try)
xa_compile_air_a64_to_jit(Forms, Symalist, Jitvbase) ->
    xa_be_a64_compile_jit(Forms, Symalist, Jitvbase).

%% Dispatch sandboxed AArch64 W^X JIT compilation to the AIR AArch64 backend.
% !caps: !io
xa_compile_air_a64_to_jit_sandbox(Forms0, Symalist, Jitvbase, Caps) ->
    xa_be_a64_compile_jit_sandbox(Forms0, Symalist, Jitvbase, Caps).

%% Dispatch x86-64 W^X JIT compilation to the AIR x86-64 backend.
% !caps: (!jit !io !try)
xa_compile_air_x64_to_jit(Forms, Symalist, Jitvbase) ->
    xa_be_x64_compile_jit(Forms, Symalist, Jitvbase).

%% Dispatch sandboxed x86-64 W^X JIT compilation to the AIR x86-64 backend.
% !caps: !io
xa_compile_air_x64_to_jit_sandbox(Forms0, Symalist, Jitvbase, Caps) ->
    xa_be_x64_compile_jit_sandbox(Forms0, Symalist, Jitvbase, Caps).

%% Find the JIT host's runtime architecture marker in its `rt_jit_symtab` alist: `air-a64` (AArch64 takes precedence
%% if both markers are present), `air-x64`, or nil when the table carries neither marker. `xa-jit-sym-skip` with the
%% marker lengths 13 and 17 (mask 139264) jumps between the only entries a marker name could match.
xa_jit_host_kind(Symalist, AirX64P) ->
    C = xa_jit_sym_skip(Symalist, 139264),
    case (C =:= nil orelse C =:= []) of
        true -> case al_truthy(AirX64P) of
            true -> 'air-x64';
            false -> nil
        end;
        false -> case (al_car(al_car(C)) =:= "__xa_arch_a64") of
            true -> 'air-a64';
            false -> case (al_car(al_car(C)) =:= "__xa_arch_x64_air") of
                true -> xa_jit_host_kind(al_cdr(C), true);
                false -> xa_jit_host_kind(al_cdr(C), AirX64P)
            end
        end
    end.

%% Embedded-stdlib functions a demand-compiled `--jit-aln` unit keeps as roots: every hook the whole-program JIT
%% shake keeps (`xa-shake-mod`), the variadic `apply` proper-list guard, and the AIR builds' hook-mask roots
%% (`xa-air-std-roots`), since lowering may call them by label; a root the program does not define is ignored.
xa_jit_aln_std_roots(Mod, Uforms) ->
    Aot = xa_air_std_roots(nil, xa_air_needed_hook_mask(Uforms, nil, nil), xa_cmod_trace_fn(Mod)),
    ["xa-std-proper-list-p" | ["xa-std-parse-lisp" | ["xa-std-format-sexp" | ["xa-std-format-program" | ["xa-std-sort-keys" | al_cons("xa-std-f64-parse", Aot)]]]]].

%% Restrict a fully checked JIT module to the functions reachable from `entry`, the top-level forms and the stdlib
%% roots (BFS over the call graph, as AIR builds shake); lowering and codegen then see only the kept functions.
xa_jit_aln_demand_shake(Mod, Uforms, Entry) ->
    R0 = xa_shake_seed_names(xa_jit_aln_std_roots(Mod, Uforms), xa_cmod_xcmfuns(Mod), nil, nil),
    xa_shake_mod_finish(Mod, [Entry], R0).

%% True when the module declares an `extern-c` or `export-c` binding. The x86-64 JIT host links no FFI runtime, so such
%% a unit keeps the whole-program compile and fails exactly as it does, unreachable FFI calls included.
xa_jit_aln_ffi_p(Mod) ->
    Ffi = xa_cmod_ffi(Mod),
    ((is_list(Ffi) andalso Ffi =/= []) andalso
        ((not al_null(al_car(Ffi))) orelse (not al_null(al_cdr(Ffi))))).

%% Scan instructions `i..n-1` of one AIR block: nil on a `call.ext`/`call.ext.raw` (an FFI call the JIT cannot link),
%% else `need` extended with the name of every `call.rt` runtime target.
xa_jit_aln_scan_insts(Insts, I, N, Need) ->
    case (I >= N) of
        true -> Need;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            case ((Op =:= "call.ext") orelse (Op =:= "call.ext.raw")) of
                true -> nil;
                false -> case (Op =:= "call.rt") of
                    true -> A0 = al_car(xa_air_inst_args(Ins)),
                    Nm = case ((is_list(A0) andalso A0 =/= []) andalso (al_car(A0) =:= 'imm-sym')) of
                        true -> al_nth(1, A0);
                        false -> nil
                    end,
                    xa_jit_aln_scan_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        case (is_list(Nm) andalso (not maps:is_key(Nm, Need))) of
                            true -> al_put(Need, Nm, true);
                            false -> Need
                        end
                    );
                    false -> xa_jit_aln_scan_insts(Insts, al_wrap((I + 1)), N, Need)
                end
            end
    end.

%% Scan blocks `i..n-1` of one AIR function with `xa-jit-aln-scan-insts` (nil stays nil).
xa_jit_aln_scan_blks(Blks, I, N, Need) ->
    case (Need =:= nil orelse Need =:= []) of
        true -> nil;
        false -> case (I >= N) of
            true -> Need;
            false -> Insts = xa_air_blk_insts(xa_air_v_blk_at(Blks, I)),
            xa_jit_aln_scan_blks(
                Blks,
                al_wrap((I + 1)),
                N,
                xa_jit_aln_scan_insts(Insts, 0, xa_air_v_ninsts(Insts), Need)
            )
        end
    end.

%% Scan every function of a lowered AIR module: the set of `call.rt` target names, or nil on an FFI call.
xa_jit_aln_scan_fns(Fns, Need) ->
    case (Need =:= nil orelse Need =:= []) of
        true -> nil;
        false -> case (Fns =:= nil orelse Fns =:= []) of
            true -> Need;
            false -> Blks = xa_air_fn_blocks(al_car(Fns)),
            xa_jit_aln_scan_fns(al_cdr(Fns), xa_jit_aln_scan_blks(Blks, 0, xa_air_v_nblks(Blks), Need))
        end
    end.

%% `vec` or `map` when quoted datum `qv` is a cons headed by the `__xa_vec_lit` / `__xa_map_lit` literal tag that
%% `xa-init-build-qval` decodes, else nil.
xa_jit_aln_qtag(Qv) ->
    case ((is_list(Qv) andalso Qv =/= []) andalso is_atom(al_car(Qv))) of
        true ->
            S = al_str(al_car(Qv)),
            case (S =:= "__xa_vec_lit") of
                true -> vec;
                false -> case (S =:= "__xa_map_lit") of
                    true -> map;
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Push the elements of a quoted list spine and its tail onto `stk`, stopping like `xa-qpair-split` at a cell headed
%% by a literal tag (the init builder decodes that tail as a vector or map literal).
xa_jit_aln_qspine(Xs, Stk) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> al_cons(Xs, Stk);
        false -> case (not al_null(xa_jit_aln_qtag(Xs))) of
            true -> al_cons(Xs, Stk);
            false -> xa_jit_aln_qspine(al_cdr(Xs), al_cons(al_car(Xs), Stk))
        end
    end.

%% Push the entries of a quoted map literal's pair list onto `stk`, or `bad` unless it is a proper list whose every
%% entry builds a cons (`rt_b_map_from_pairs` raises "Expected pair" at JIT init on anything else; conservative).
xa_jit_aln_qmap_entries(Pairs, Stk) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Stk;
        false -> case (not (is_list(Pairs) andalso Pairs =/= [])) of
            true -> bad;
            false -> case ((not al_pairp(al_car(Pairs))) orelse (not al_null(xa_jit_aln_qtag(al_car(Pairs))))) of
                true -> bad;
                false -> xa_jit_aln_qmap_entries(al_cdr(Pairs), al_cons(al_car(Pairs), Stk))
            end
        end
    end.

%% True when every quoted datum on `stk` (normalized as `xa-cmod-add-quote` receives it) builds at JIT init without
%% error: the atoms `xa-init-build-qval` accepts, proper `__xa_vec_lit` element lists, list spines and map literals
%% whose entries are conses. Anything else is reported unsafe.
xa_jit_aln_qv_ok_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Qv = al_car(Stk),
            Rest = al_cdr(Stk),
            case ((Qv =:= nil orelse Qv =:= []) orelse
                is_number(Qv) orelse
                is_list(Qv) orelse
                is_atom(Qv) orelse
                is_float(Qv)) of
                true -> xa_jit_aln_qv_ok_p(Rest);
                false -> case (not (is_list(Qv) andalso Qv =/= [])) of
                    true -> nil;
                    false -> case xa_jit_aln_qtag(Qv) of
                        vec -> case (xa_chk_plen(al_cdr(Qv), 0) < 0) of
                            true -> nil;
                            false -> xa_jit_aln_qv_ok_p(xa_append_fast(al_cdr(Qv), Rest))
                        end;
                        map -> S2 = xa_jit_aln_qmap_entries(al_cdr(Qv), Rest),
                        case (S2 =:= bad) of
                            true -> nil;
                            false -> xa_jit_aln_qv_ok_p(S2)
                        end;
                        _ -> xa_jit_aln_qv_ok_p(xa_jit_aln_qspine(Qv, Rest))
                    end
                end
            end
    end.

%% True when elements `i..n-1` of a typed-vector data payload are all fixnums.
xa_jit_aln_tvec_loop(V, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            X = al_at(V, I),
            case is_number(X) of true -> xa_fixnum_fits(X); false -> nil end
        end) of
            true -> xa_jit_aln_tvec_loop(V, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% True when every data item of a lowered module (`(label kind payload)`) is one the x86-64 backend emits and the JIT
%% init builds without error: quoted pair/vector/map literals pass `xa-jit-aln-qv-ok-p`, typed-vector payloads are nil
%% or vectors of fixnums, and other kinds never fail.
xa_jit_aln_data_ok_p(Items) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> true;
        false ->
            It = al_car(Items),
            Kind = al_nth(1, It),
            Payload = al_nth(2, It),
            Ok = case ((Kind =:= "pair") orelse (Kind =:= "vec") orelse (Kind =:= "map")) of
                true -> xa_jit_aln_qv_ok_p([xa_be_x64_norm_qval(Payload)]);
                false -> case ((Kind =:= "u8-vec") orelse (Kind =:= "i32-vec") orelse (Kind =:= "i64-vec")) of
                    true -> case (Payload =:= nil orelse Payload =:= []) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (is_tuple(Payload) andalso element(1, Payload) =:= al_vec) of
                                true ->
                                    xa_jit_aln_tvec_loop(Payload, 0, al_len(Payload));
                                false -> nil
                            end
                    end;
                    false -> true
                end
            end,
            case al_truthy(Ok) of
                true -> xa_jit_aln_data_ok_p(al_cdr(Items));
                false -> nil
            end
    end.

%% True when the whole module, lowered for diagnostics, holds something whose codegen, linking or init could fail:
%% an FFI call, a `call.rt` target missing from the host JIT symbol table, or quoted/typed-vector data the init could
%% reject. Such a unit keeps the whole-program compile, so unreachable code fails exactly as it does there.
xa_jit_aln_whole_p(Hmod, Symalist) ->
    Need = xa_jit_aln_scan_fns(xa_air_mod_funcs(Hmod), #{}),
    case (Need =:= nil orelse Need =:= []) of
        true -> true;
        false -> case (not al_truthy(xa_jit_aln_data_ok_p(xa_air_mod_data(Hmod)))) of
            true -> true;
            false -> case (al_len(Need) =:= 0) of
                true -> nil;
                false -> (not (al_len(xa_jit_ext_table(Symalist, Need)) =:= al_len(Need)))
            end
        end
    end.

%% Demand-driven x86-64 compile of the top-level `--jit-aln <file> --call <entry>` unit: every front-end, lowering,
%% codegen, link and init diagnostic of the whole program fires as in the whole-program compile (`xa-jit-aln-canon`).
%% After user macro expansion the overlapped pipeline (`xa-jit-aln-overlap`) runs; if it raises anything, the
%% backend's whole-program JIT front end and the canonical demand compile run instead, outside the trap, so every
%% error (and which error wins) is exactly the canonical one. User macros are pure (sandboxed expanders), so the
%% fallback may expand them again.
% !caps: (!jit !io !try)
xa_jit_aln_compile_x64(Forms, Symalist, Jitvbase, Entry) ->
    Upm = xa_expand_user_macros_pm(Forms, nil, nil),
    Uforms = al_car(Upm),
    Pm = al_cdr(Upm),
    Embed = case xa_forms_use_std_p([Uforms]) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_rest_apply_plp_p(Uforms)
    end,
    R = al_try(fun() -> xa_jit_aln_overlap(Uforms, Embed, Symalist, Jitvbase, Entry, Pm) end),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false ->
            Fr = xa_be_x64_jit_frontend(Forms),
            xa_jit_aln_canon(al_car(Fr), al_cdr(Fr), Symalist, Jitvbase, Entry)
    end.

%% Function count from which `xa-jit-x64-from-cmod` fans its optimizer and codegen out over the worker pool
%% (`xa-air-opt-hl-fns`, `xa-be-x64-jit-compile-irs`). A parallel map nested in a pool task runs inline, so a module
%% this large compiles on the calling thread after the overlapped checks rather than inside one of their tasks (the
%% checks themselves, and the diagnostics lowering, are single-threaded).
xa_jit_aln_par_min() ->
    24.

%% W^X JIT entry the runtime looks up by name: compile user forms into a relocatable code/data payload at `jitvbase`
%% with the AIR backend matching the host runtime's architecture marker; raises when the host carries no marker.
% !caps: (!jit !io !try)
xa_jit_compile(Forms, Symalist, Jitvbase) ->
    case xa_jit_host_kind(Symalist, nil) of
        'air-a64' -> xa_be_a64_compile_jit(Forms, Symalist, Jitvbase);
        'air-x64' -> xa_jit_x64_compile(Forms, Symalist, Jitvbase);
        _ -> error("xa-jit-compile: the JIT host runtime carries no architecture marker")
    end.

%% W^X JIT entry `rt_w2s_jit_cli_exec` alone calls (out of band, by export name) for the top-level
%% `--jit-aln <file> --call <entry>` unit; nested `xa-jit-call` compiles and source forms cannot reach it. The x86-64
%% backend compiles only what `entry` and the top-level forms reach (`xa-jit-aln-compile-x64`); AArch64 compiles the
%% whole program.
% !caps: (!jit !io !try)
xa_jit_compile_demand(Forms, Symalist, Jitvbase, Entry) ->
    case xa_jit_host_kind(Symalist, nil) of
        'air-a64' -> xa_be_a64_compile_jit(Forms, Symalist, Jitvbase);
        'air-x64' -> case (is_list(Entry) andalso (al_len(Entry) > 0)) of
            true -> xa_jit_aln_compile_x64(Forms, Symalist, Jitvbase, Entry);
            false -> xa_jit_x64_compile(Forms, Symalist, Jitvbase)
        end;
        _ -> error("xa-jit-compile: the JIT host runtime carries no architecture marker")
    end.

%% Sandbox source shape/cost guard. Compilation runs before fuel applies and the compiler recurses over the
%% source shape, so hostile sources could (a) overflow the native stack of the host/daemon (nested ~10^5
%% deep, one list ~10^5 wide, or a few hundred wide levels whose pending cdr frames add up) or (b) burn
%% minutes of compile CPU in super-linear paths: n-ary + - * (quadratic desugaring, ~0.6 s at 1024 args),
%% nested lambdas (closure conversion ~cubic in the nesting depth, ~20 s at depth 250) and lambdas that
%% capture many variables (~0.14 ms per captured reference per enclosing lambda, ~10 s at 2000 x 24).
%% Iterative walk (explicit stack of (form depth lambda-ctx)); every list element sits one level below its
%% list (quoted data counts too). Limits: nesting depth 256, 2048 elements per list, 10000 list elements in
%% total, lambda nesting depth 24, sum over (+ - *) forms of (argument count)^2 <= 131072 (one 362-argument
%% form), and a lambda-capture budget of 1500 (every symbol element inside a lambda, call heads included --
%% captured variables can be called, `(v0) (v1) ...` --, counts once per enclosing lambda: an upper bound on
%% the captured references). Worst-case compile time at the limits is
%% ~0.5 s (many distinct quoted symbols dominate). The loop returns t or the error text.
xa_sbx_push_kids(X, D, Ld, Inq, Wlim, N, Syms, Stk) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case (N >= Wlim) of
                true -> "wide";
                false ->
                    Stk1 = case al_pairp(al_car(X)) of
                        true -> al_cons([al_car(X), D, Ld, Inq], Stk);
                        false -> Stk
                    end,
                    Syms1 = case is_atom(al_car(X)) of
                        true -> (Syms + 1);
                        false -> Syms
                    end,
                    xa_sbx_push_kids(al_cdr(X), D, Ld, Inq, Wlim, (N + 1), Syms1, Stk1)
            end;
        false -> [Stk, N, Syms]
    end.

%% Check whether a list form's head is a symbol matching `nm` for sandbox source shape/cost guards.
xa_sbx_head_is(Form, Nm) ->
    case (is_list(Form) andalso Form =/= []) of
        true ->
            Hd = al_car(Form),
            case is_atom(Hd) of
                true -> (al_str(Hd) =:= Nm);
                false -> nil
            end;
        false -> nil
    end.

%% Check whether a form is an n-ary `+`, `-`, or `*` expression subject to the quadratic argument budget.
xa_sbx_arith_head_p(Form) ->
    case al_truthy(xa_sbx_head_is(Form, "+")) of
        true -> true;
        false -> case al_truthy(xa_sbx_head_is(Form, "-")) of
            true -> true;
            false -> xa_sbx_head_is(Form, "*")
        end
    end.

%% Return the canonical error message for sandbox sources exceeding nesting depth or list-element size limits.
xa_sbx_msg_shape() ->
    "Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)".

%% Return the canonical error message for sandbox sources exceeding arithmetic, lambda-depth, or capture-budget limits.
xa_sbx_msg_cost() ->
    "Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)".

%% Update total element count, quadratic arithmetic weight, and lambda-capture budget after expanding one list node.
xa_sbx_step(R, Form, Ld, Tot, Wtot, Lw, Maxd) ->
    Tot2 = (Tot + al_nth(1, R)),
    case (Tot2 > 10000) of
        true -> xa_sbx_msg_shape();
        false ->
            Argc = (al_nth(1, R) - 1),
            W2 = case al_truthy(xa_sbx_arith_head_p(Form)) of
                true -> (Wtot + (Argc * Argc));
                false -> Wtot
            end,
            Lw2 = (Lw + (Ld * al_nth(2, R))),
            case (W2 > 131072) of
                true -> xa_sbx_msg_cost();
                false -> case (Lw2 > 1500) of
                    true -> xa_sbx_msg_cost();
                    false -> xa_sbx_depth_loop(al_car(R), Maxd, Tot2, W2, Lw2)
                end
            end
    end.

%% Iterative worklist checker enforcing nesting depth, list width, total size, lambda depth, and compile-cost budgets on sandbox input.
xa_sbx_depth_loop(Stk, Maxd, Tot, Wtot, Lw) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Top = al_car(Stk),
            Form = al_car(Top),
            D = al_nth(1, Top),
            Ld = (al_nth(2, Top) + case al_truthy(xa_sbx_head_is(Form, "lambda")) of
    true -> 1;
    false -> 0
end),
            Inq = case al_nth(3, Top) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_sbx_head_is(Form, "quote")
            end,
            case (D > Maxd) of
                true -> xa_sbx_msg_shape();
                false -> case (Ld > 24) of
                    true -> xa_sbx_msg_cost();
                    false -> R = xa_sbx_push_kids(
                        Form,
                        (D + 1),
                        Ld,
                        Inq,
                        case al_truthy(Inq) of
                            true -> 4096;
                            false -> 2048
                        end,
                        0,
                        0,
                        al_cdr(Stk)
                    ),
                    case is_list(R) of
                        true -> xa_sbx_msg_shape();
                        false -> xa_sbx_step(R, Form, Ld, Tot, Wtot, Lw, Maxd)
                    end
                end
            end
    end.

%% Validate sandbox source shape and compile-cost limits before running macro expansion or codegen.
xa_sbx_check_depth(Forms) ->
    R = xa_sbx_depth_loop([[Forms, 0, 0, nil]], 256, 0, 0, 0),
    case is_list(R) of
        true -> error(R);
        false -> true
    end.

%% Sandbox JIT entry the runtime looks up by name: the hardened AIR sandbox compile (AST shape/cost limits, purity,
%% capability isolation, fuel checks, no defmacro) for the host runtime's architecture, routed like `xa-jit-compile`.
% !caps: !io
xa_jit_compile_sandbox(Forms0, Symalist, Jitvbase, Caps) ->
    case xa_jit_host_kind(Symalist, nil) of
        'air-a64' -> xa_be_a64_compile_jit_sandbox(Forms0, Symalist, Jitvbase, Caps);
        'air-x64' -> xa_be_x64_compile_jit_sandbox(Forms0, Symalist, Jitvbase, Caps);
        _ -> error("xa-jit-compile-sandbox: the JIT host runtime carries no architecture marker")
    end.

%% The first cell of `symalist` (or nil) whose entry name is a string with length bit set in `lmask` (lengths of 60
%% and more always pass), see `xa-jit-sym-len-mask`. A call-free loop (one tag and one length test per entry, no string
%% comparison or hashing) that walks the ~1,170-entry runtime alist in registers; it takes `(car (car cell))` of every
%% cell it passes, so a malformed alist raises exactly where a name-comparing walk would.
% local
xa_jit_sym_skip(Symalist, Lmask) ->
    case (Symalist =:= nil orelse Symalist =:= []) of
        true -> nil;
        false ->
            Nm = al_car(al_car(Symalist)),
            case (is_list(Nm) andalso
                al_truthy(begin
                    N = al_len(Nm),
                    ((N >= 60) orelse (not ((Lmask band al_wrap((1 bsl (N band 63)))) =:= 0)))
                end)) of
                true -> Symalist;
                false -> xa_jit_sym_skip(al_cdr(Symalist), Lmask)
            end
    end.

%% Bit `n` of the result is set for every name length `n` < 60 in `names`; -1 (every bit) once a name is 60 bytes or
%% longer, so `xa-jit-sym-skip` can rule out an alist entry by its length alone without missing a needed name.
% local
xa_jit_sym_len_mask(Names, Mask) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Mask;
        false -> case (Mask < 0) of
            true -> Mask;
            false -> N = al_len(al_car(Names)),
            xa_jit_sym_len_mask(
                al_cdr(Names),
                case (N < 60) of
                    true -> (Mask bor al_wrap((1 bsl (N band 63))));
                    false -> -1
                end
            )
        end
    end.

%% Bind the host symbols in `need` to their `rt_jit_symtab` addresses in one walk over `symalist`, inserting exactly
%% what `xa-be-x64-jit-ext-need` inserts in the same order (only names in `need`; a later duplicate wins), so the
%% external table and the linked bytes are identical. `xa-jit-sym-skip` passes over every entry whose name length bit
%% is clear in `lmask` (`xa-jit-sym-len-mask` of the needed names) without hashing its name: a unit typically needs a
%% handful of the ~1,170 host symbols, so only the few same-length names reach the string-keyed `need` probe.
% local
xa_jit_ext_bind(Symalist, Need, Lmask, Tbl) ->
    C = xa_jit_sym_skip(Symalist, Lmask),
    case (C =:= nil orelse C =:= []) of
        true -> Tbl;
        false ->
            Ent = al_car(C),
            Nm = al_car(Ent),
            xa_jit_ext_bind(
                al_cdr(C),
                Need,
                Lmask,
                case maps:is_key(Nm, Need) of
                    true -> al_put(Tbl, Nm, al_cdr(Ent));
                    false -> Tbl
                end
            )
    end.

%% The external table of a unit needing the host symbols in `need` (empty when it needs none).
xa_jit_ext_table(Symalist, Need) ->
    case (al_len(Need) =:= 0) of
        true -> #{};
        false -> xa_jit_ext_bind(Symalist, Need, xa_jit_sym_len_mask(maps:keys(Need), 0), #{})
    end.

%% `xa-be-x64-emit-jit` (keep the two in step) with the host-symbol table bound by `xa-jit-ext-table`: links user, init
%% and top-level IR plus data into a W^X JIT package at `jitvbase` (user functions precede `xa_init_program`, top-level
%% code and far veneers follow it). The table holds only the externals the unit references (per call, nothing shared
%% or stale across threads or units) and doubles as the assembler seed, so the package is byte-identical to the
%% backend entry's (`xa-compile-air-x64-to-jit`).
xa_jit_x64_emit(UIrs, InitIr, TopIrs, Udata, Symalist, Jitvbase) ->
    UN = xa_be_x64_jit_norm_irs(UIrs, nil),
    InitN = xa_norm_insts(InitIr),
    TopN = xa_be_x64_jit_norm_irs(TopIrs, nil),
    UdataN = xa_norm_insts(Udata),
    LocalLbls = begin
        _Th1 = #{},
        _Th2 = xa_be_x64_jit_collect_irs_lbls(UN, _Th1),
        _Th3 = xa_be_x64_jit_collect_lbls(InitN, _Th2),
        _Th4 = xa_be_x64_jit_collect_irs_lbls(TopN, _Th3),
        xa_be_x64_jit_collect_lbls(UdataN, _Th4)
    end,
    Need = begin
        _Th1_1 = #{},
        _Th2_1 = xa_be_x64_jit_need_irs(UN, LocalLbls, _Th1_1),
        _Th3_1 = xa_be_x64_jit_need_lbls(InitN, LocalLbls, _Th2_1),
        _Th4_1 = xa_be_x64_jit_need_irs(TopN, LocalLbls, _Th3_1),
        xa_be_x64_jit_need_lbls(UdataN, LocalLbls, _Th4_1)
    end,
    ExtTbl = xa_jit_ext_table(Symalist, Need),
    Jc = [LocalLbls, ExtTbl, Jitvbase],
    Sst0 = xa_stream_new(0, ExtTbl),
    R1 = xa_be_x64_jit_stream_irs(UN, Jc, 0, #{}, nil, Sst0),
    R2 = xa_be_x64_jit_stream_irs([InitN], Jc, al_nth(1, R1), al_nth(2, R1), al_nth(3, R1), al_nth(0, R1)),
    R3 = xa_be_x64_jit_stream_irs(TopN, Jc, al_nth(1, R2), al_nth(2, R2), al_nth(3, R2), al_nth(0, R2)),
    VenRev = al_nth(3, R3),
    Sst4 = case (VenRev =:= nil orelse VenRev =:= []) of
        true -> al_nth(0, R3);
        false -> xa_stream_add_ir(lists:reverse(VenRev), Jitvbase, al_nth(0, R3))
    end,
    xa_stream_finish_jit(Sst4, xa_be_x64_jit_rewrite_data(UdataN, LocalLbls, ExtTbl, nil), Jitvbase).

%% `xa-be-x64-compile-jit-from-cmod` (keep the two in step) linked by `xa-jit-x64-emit`: lowers a prepared cmod through
%% AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for sandboxes) to x86-64 and links a W^X
%% JIT package; the top-level function and its lifted lambdas are split past `xa_init_program` like the AOT layout.
xa_jit_x64_from_cmod(Cmod0, Symalist, Jitvbase) ->
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["jit", true, nil]),
    Hmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    DataMap = xa_air_build_data_map_loop(xa_air_mod_data(Hmod), #{}),
    Sb = (not al_null(xa_cmod_sandbox_p(Cmod0))),
    Lmod = case al_truthy(Sb) of
        true -> xa_air_opt_verify_hmod(true, Hmod);
        false -> xa_air_opt_compile_hmod(nil, Hmod)
    end,
    Lfuncs = xa_air_mod_funcs(Lmod),
    FnLblMap = xa_air_reg_lifted_lams_loop(Lfuncs, FnLblMap0, 0),
    Cmod0b = xa_air_emit_lam_clos(Lfuncs, FnLblMap, TopFn, Cmod0),
    Target = xa_air_ra_target_x64(),
    FSp = xa_air_split_top_fn(Lfuncs, TopFn, xa_cmod_xcmfuns(Cmod0b), nil, nil),
    Upr = xa_be_x64_jit_compile_irs(
        al_car(FSp),
        FnLblMap,
        DataMap,
        Cmod0b,
        Sb,
        Sb,
        (not al_truthy(Sb)),
        Target,
        nil
    ),
    Tpr = xa_be_x64_jit_compile_irs(al_cdr(FSp), FnLblMap, DataMap, al_cdr(Upr), Sb, Sb, nil, Target, nil),
    Ipr = xa_be_x64_jit_init_program_ir(al_cdr(Tpr), TopFn, FnLblMap),
    xa_jit_x64_emit(
        al_car(Upr),
        al_cdr(Ipr),
        al_car(Tpr),
        xa_build_user_data(al_car(Ipr)),
        Symalist,
        Jitvbase
    ).

%% x86-64 W^X JIT compile of raw forms (the backend's whole-program JIT front end, then `xa-jit-x64-from-cmod`).
% !caps: (!jit !io !try)
xa_jit_x64_compile(Forms, Symalist, Jitvbase) ->
    xa_jit_x64_from_cmod(al_car(xa_be_x64_jit_frontend(Forms)), Symalist, Jitvbase).

%% Front end of the overlapped demand compile from the prepared forms `mforms` through the function-caps check: scan,
%% `&rest` lowering, export uniqueness and function caps, the steps `xa-be-x64-jit-frontend` runs between its stdlib
%% prelude and its uniqueness check (keep the two in step; the canonical fallback calls that front end itself).
% !caps: (!jit !io !try)
xa_jit_aln_fe_mod(Mforms) ->
    NoTc = xa_cli_no_typecheck_p(),
    StrictTc = xa_cli_strict_types_p(),
    Mod0a = xa_cmod_new(),
    Mod0 = case (al_truthy(NoTc) orelse al_truthy(StrictTc)) of
        true -> xa_cmod_set_o2(Mod0a, [nil, nil, nil, xa_cflags_with_tc(nil, NoTc, StrictTc)]);
        false -> Mod0a
    end,
    Mod1 = xa_rstl_lower_cmod(xa_scan_top_loop_pre(Mforms, Mod0)),
    xa_check_fn_caps_mod(xa_check_jit_export_uniq(Mod1), nil).

%% `xa-prep-forms-with` of the user-macro-expanded forms for the overlapped compile, returning `(forms . rchk)`. With
%% the stdlib embedded it runs unchanged (`rchk` nil). Otherwise the passes of `xa-prep-forms-opts` run (keep the two
%% in step) without its final reserved-name check, which parses the embedded stdlib; `rchk` (`(uforms . forms)`)
%% hands that check to the overlapped wave, where `xa-jit-aln-chk-prep` reruns the canonical prelude.
xa_jit_aln_prep_fast(Uforms, Embed, Pm) ->
    case al_truthy(Embed) of
        true -> [xa_mod_localize_gen_privs(xa_prep_forms_with(Uforms, true), Pm)];
        false ->
            Flags = xa_fe_scan_forms_opts(Uforms, nil),
            Forms = case (not ((Flags band 1) =:= 0)) of
                true -> xa_nvl_forms(Uforms);
                false -> Uforms
            end,
            Hasmod = (not ((Flags band 2) =:= 0)),
            Modded = case al_truthy(Hasmod) of
                true -> xa_expand_modules(Forms);
                false -> Forms
            end,
            Expanded0 = case al_truthy(Hasmod) of
                true -> xa_expand_macros(Modded);
                false -> case (not ((Flags band 4) =:= 0)) of
                    true -> xa_expand_macros_body(Modded, 0);
                    false -> case al_truthy(xa_tr_needs_p(Modded)) of
                        true -> xa_expand_macros_body(Modded, 0);
                        false -> case al_truthy(xa_ref_needs_p(Modded)) of
                            true -> xa_expand_macros_body(Modded, 0);
                            false -> Modded
                        end
                    end
                end
            end,
            Expanded = xa_mod_localize_gen_privs(Expanded0, Pm),
            [Expanded | [Uforms, Expanded, Pm]]
    end.

%% Deferred half of `xa-jit-aln-prep-fast` (nil: nothing pending): the canonical `xa-prep-forms-with`, reserved-name
%% check included, must reproduce the fast prelude's forms. A reserved name, or any drift between the two preludes,
%% raises and sends the compile down the canonical order; returns t.
xa_jit_aln_chk_prep(Rchk) ->
    case (Rchk =:= nil orelse Rchk =:= []) of
        true -> true;
        false -> case (xa_mod_localize_gen_privs(xa_prep_forms_with(al_nth(0, Rchk), nil), al_nth(2, Rchk)) =:= al_nth(1, Rchk)) of
            true -> true;
            false -> error("xa-jit-aln: the fast stdlib prelude differs from xa-prep-forms-with")
        end
    end.

%% Canonical demand compile of a checked module: the whole program `full` goes through the same AIR lowering call the
%% whole-program compile makes when the shake drops anything, so every lowering diagnostic fires in code that never
%% runs. A unit with FFI declarations, or whose lowered module `xa-jit-aln-whole-p` flags (codegen, link or init
%% failures the shaken compile would skip), takes the whole-program compile; otherwise only the functions that `entry`
%% and the top-level forms reach are lowered for codegen, optimized, register-allocated and JIT-compiled.
xa_jit_aln_canon(Full, Uforms, Symalist, Jitvbase, Entry) ->
    Kept = xa_jit_aln_demand_shake(Full, Uforms, Entry),
    case (xa_list_len(xa_cmod_xcmfunord(Kept)) =:= xa_list_len(xa_cmod_xcmfunord(Full))) of
        true -> xa_jit_x64_from_cmod(Kept, Symalist, Jitvbase);
        false -> case al_truthy(xa_jit_aln_ffi_p(Full)) of
            true -> xa_jit_x64_from_cmod(Full, Symalist, Jitvbase);
            false -> case (xa_jit_aln_diag(Full, Symalist) =:= whole) of
                true -> xa_jit_x64_from_cmod(Full, Symalist, Jitvbase);
                false -> xa_jit_x64_from_cmod(Kept, Symalist, Jitvbase)
            end
        end
    end.

%% Diagnostics half of a demand compile: lower the whole checked module with the whole-program compile's AIR lowering
%% call (raising the same lowering diagnostics) and report `whole` when `xa-jit-aln-whole-p` finds a codegen, link or
%% init failure the shaken compile would skip, else `kept`.
xa_jit_aln_diag(Full, Symalist) ->
    Lr = xa_air_l_lower_mod_cmod_opts(Full, xa_air_pick_top_fn(xa_cmod_xcmfuns(Full), 0), ["jit", true, nil]),
    Hmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    case al_truthy(xa_jit_aln_whole_p(Hmod, Symalist)) of
        true -> whole;
        false -> kept
    end.

%% `xa-jit-aln-whole-p` evidence of one slice of a module's scanned definitions, lowered exactly as
%% `xa-air-l-lower-mod-cmod-opts` lowers them (the module's resolved signatures `fn-sigs`, FFI callback table `cbt`
%% and options, fresh lowering state) and raising its first lowering error: the slice's `call.rt` target set (nil on
%% an FFI call) consed with whether every data item it produced builds at JIT init.
xa_jit_aln_diag_chunk(Defs, FnSigs, Cbt, PureClo, TopFn) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_cons(#{}, true);
        false ->
            St0 = xa_air_l_mk_st(FnSigs, Cbt, nil, 0),
            St0a = xa_air_l_st_set_opts(St0, PureClo, nil, nil, TopFn),
            Lr = xa_air_l_lower_defs_loop(Defs, St0a, nil),
            case al_truthy(xa_air_err_p(Lr)) of
                true -> error(al_cdr(Lr));
                false -> al_cons(xa_jit_aln_scan_fns(al_car(al_cdr(Lr)), #{}), xa_jit_aln_data_ok_p(al_cdr(al_cdr(Lr))))
            end
    end.

%% Add every key of the `call.rt` target set `m` to `acc`.
xa_jit_aln_need_union(Ks, M, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> xa_jit_aln_need_union(al_cdr(Ks), M, al_put(Acc, al_car(Ks), true))
    end.

%% `xa-jit-aln-whole-p` over the per-slice evidence `rs` of `xa-jit-aln-diag-chunk`: t on an FFI call, on data the init
%% could reject, or when the slices' `call.rt` targets are not all bound in `symalist`.
xa_jit_aln_diag_whole_p(Rs, Symalist, Need) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> case (al_len(Need) =:= 0) of
            true -> nil;
            false -> (not (al_len(xa_jit_ext_table(Symalist, Need)) =:= al_len(Need)))
        end;
        false -> case al_null(al_car(al_car(Rs))) of
            true -> true;
            false -> case (not al_truthy(al_cdr(al_car(Rs)))) of
                true -> true;
                false -> xa_jit_aln_diag_whole_p(
                    al_cdr(Rs),
                    Symalist,
                    xa_jit_aln_need_union(maps:keys(al_car(al_car(Rs))), al_car(al_car(Rs)), Need)
                )
            end
        end
    end.

%% Parallel `xa-jit-aln-diag` of the overlapped demand compile: the whole-program AIR scan of `full` (closed-world
%% analysis and resolved signatures, raising its diagnostics), then its definitions lowered as four LPT-balanced slices
%% in one nested `par-let`, each returning only the small `xa-jit-aln-whole-p` evidence (no lowered CFG crosses
%% threads). Lowering a definition depends only on the scan result, so a slice raises exactly the errors the
%% sequential lowering raises for its definitions (the AOT build lowers whole programs the same way); the effect
%% fixpoint that follows lowering only rewrites effect masks, which no part of the verdict reads.
xa_jit_aln_diag_par(Full, Symalist) ->
    Op = xa_air_l_cmod_parse_opts(["jit", true, nil]),
    PureClo = xa_air_l_cmod_pure_clo_p(Full, al_nth(1, Op)),
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Full), 0),
    Sr = xa_air_l_scan_cmod(Full, TopFn, al_nth(2, Op)),
    case al_truthy(xa_air_err_p(Sr)) of
        true -> error(al_cdr(Sr));
        false ->
            FnSigs = al_nth(0, al_cdr(Sr)),
            Cbt = xa_air_l_cb_data_tbl(xa_ffi_collect_callback_map(Full)),
            Ch = xa_air_lpt_partition(xa_air_weight_defs_loop(al_nth(1, al_cdr(Sr)), nil), 4),
            Rs = begin
                % par-let
                R0 = xa_jit_aln_diag_chunk(al_nth(0, Ch), FnSigs, Cbt, PureClo, TopFn),
                R1 = xa_jit_aln_diag_chunk(al_nth(1, Ch), FnSigs, Cbt, PureClo, TopFn),
                R2 = xa_jit_aln_diag_chunk(al_nth(2, Ch), FnSigs, Cbt, PureClo, TopFn),
                R3 = xa_jit_aln_diag_chunk(al_nth(3, Ch), FnSigs, Cbt, PureClo, TopFn),
                [R0, R1, R2, R3]
            end,
            case al_truthy(xa_jit_aln_diag_whole_p(Rs, Symalist, #{})) of
                true -> whole;
                false -> kept
            end
    end.

%% Deferred uniqueness check of the overlapped demand compile: `xa-check-unique-mod` validates and hands back its
%% module unchanged, which this re-verifies (a check that rewrote its module raises here, so the compile falls back
%% to the canonical order); returns t.
xa_jit_aln_chk_unique(Mod) ->
    case (xa_check_unique_mod(Mod) =:= Mod) of
        true -> true;
        false -> error("xa-jit-aln: the uniqueness check changed its module")
    end.

%% `xa-jit-x64-from-cmod` of `mod` overlapped with the deferred prelude, uniqueness and generic type checks:
%% inside one `par-let` when `mod` compiles sequentially anyway, else after them on the calling thread (see
%% `xa-jit-aln-par-min`).
xa_jit_aln_checked_compile(Rchk, Mod1c, Gchk, Mod, Symalist, Jitvbase) ->
    case (xa_list_len(xa_cmod_xcmfunord(Mod)) >= xa_jit_aln_par_min()) of
        true ->
            _C = begin
                % par-let
                Cr = xa_jit_aln_chk_prep(Rchk),
                Cu = xa_jit_aln_chk_unique(Mod1c),
                Cg = xa_air_run_deferred_chk(Gchk),
                case al_truthy(Cr) of
                    true ->
                        case al_truthy(Cu) of true -> Cg; false -> nil end;
                    false -> nil
                end
            end,
            xa_jit_x64_from_cmod(Mod, Symalist, Jitvbase);
        false ->
            % par-let
            Cr_1 = xa_jit_aln_chk_prep(Rchk),
            Cu_1 = xa_jit_aln_chk_unique(Mod1c),
            Cg_1 = xa_air_run_deferred_chk(Gchk),
            P = xa_jit_x64_from_cmod(Mod, Symalist, Jitvbase),
            P
    end.

%% Unquoted AST weight of the functions `names` of a module (`funs` records, see `xa-air-expr-weight-loop`), added to
%% `acc` and capped near `lim`.
xa_jit_aln_mod_weight(Names, Funs, Acc, Lim) ->
    case ((Names =:= nil orelse Names =:= []) orelse (Acc >= Lim)) of
        true -> Acc;
        false ->
            Hit = xa_sb_get(al_car(Names), Funs),
            xa_jit_aln_mod_weight(
                al_cdr(Names),
                Funs,
                case (Hit =:= nil orelse Hit =:= []) of
                    true -> Acc;
                    false -> xa_air_expr_weight_loop([al_nth(3, al_cdr(Hit))], Acc, Lim)
                end,
                Lim
            )
    end.

%% True when a checked demand module is large enough for the overlapped wave to pay for entering the worker pool
%% (thread start-up, the shared-heap publication GC): 8192 weight units of whole-program diagnostics lowering, or 2048
%% when the generic type checker (`gchk`, typically the embedded stdlib's typed helpers) rides along. Smaller units
%% stay single-threaded.
xa_jit_aln_overlap_worth_p(Full, Gchk) ->
    W = xa_jit_aln_mod_weight(xa_cmod_xcmfunord(Full), xa_cmod_xcmfuns(Full), 0, 8192),
    ((W >= 8192) orelse ((not (Gchk =:= nil orelse Gchk =:= [])) andalso (W >= 2048))).

%% Overlapped demand compile from the user-macro-expanded forms: the same front end and decisions as the canonical
%% order (`xa-be-x64-jit-frontend`, `xa-jit-aln-canon`) on the same module, with the validation-only checks (the
%% prelude's reserved-name check, uniqueness, and the generic type checker handed back by
%% `xa-infer-types-mod-core`) deferred into one `par-let` wave together with the parallel whole-program diagnostics
%% lowering and the speculative compile of the kept functions; a compile that turns out to need the whole program
%% recompiles it afterwards. Every check runs before a package is returned and deferring changes no module, so the
%% package equals the canonical one; any raise sends `xa-jit-aln-compile-x64` down the canonical order instead.
% !caps: (!jit !io !try)
xa_jit_aln_overlap(Uforms, Embed, Symalist, Jitvbase, Entry, Pm) ->
    Pr = xa_jit_aln_prep_fast(Uforms, Embed, Pm),
    Rchk = al_cdr(Pr),
    Mod1c = xa_jit_aln_fe_mod(al_car(Pr)),
    Tr = xa_infer_types_mod_core(xa_infer_fixparams(xa_shake_mod(Mod1c, nil)), true, true, true),
    Full = al_car(Tr),
    Gchk = al_cdr(Tr),
    Kept = xa_jit_aln_demand_shake(Full, Uforms, Entry),
    Nk = xa_list_len(xa_cmod_xcmfunord(Kept)),
    case (not al_truthy(xa_jit_aln_overlap_worth_p(Full, Gchk))) of
        true -> _R = xa_jit_aln_chk_prep(Rchk),
        _U = xa_jit_aln_chk_unique(Mod1c),
        _G = xa_air_run_deferred_chk(Gchk),
        xa_jit_aln_canon(Full, Uforms, Symalist, Jitvbase, Entry);
        false -> case (Nk =:= xa_list_len(xa_cmod_xcmfunord(Full))) of
            true -> xa_jit_aln_checked_compile(Rchk, Mod1c, Gchk, Kept, Symalist, Jitvbase);
            false -> case al_truthy(xa_jit_aln_ffi_p(Full)) of
                true -> xa_jit_aln_checked_compile(Rchk, Mod1c, Gchk, Full, Symalist, Jitvbase);
                false -> case (Nk >= xa_jit_aln_par_min()) of
                    true -> D = begin
                        % par-let
                        Cr = xa_jit_aln_chk_prep(Rchk),
                        Cu = xa_jit_aln_chk_unique(Mod1c),
                        Cg = xa_air_run_deferred_chk(Gchk),
                        W = xa_jit_aln_diag_par(Full, Symalist),
                        W
                    end,
                    xa_jit_x64_from_cmod(
                        case (D =:= whole) of
                            true -> Full;
                            false -> Kept
                        end,
                        Symalist,
                        Jitvbase
                    );
                    false -> R = begin
                        % par-let
                        Cr_1 = xa_jit_aln_chk_prep(Rchk),
                        Cu_1 = xa_jit_aln_chk_unique(Mod1c),
                        Cg_1 = xa_air_run_deferred_chk(Gchk),
                        W_1 = xa_jit_aln_diag_par(Full, Symalist),
                        P = xa_jit_x64_from_cmod(Kept, Symalist, Jitvbase),
                        al_cons(W_1, P)
                    end,
                    case (al_car(R) =:= whole) of
                        true -> xa_jit_x64_from_cmod(Full, Symalist, Jitvbase);
                        false -> al_cdr(R)
                    end
                end
            end
        end
    end.

%% Proper-list length >= 0, or -1 if improper (shared by direct host macro walker and module resolver).
xa_umac_fw_len(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_umac_fw_len(al_cdr(Xs), al_wrap((Acc + 1)));
            false -> -1
        end
    end.

%% Bind one parameter spec `p` into lexical map `lex` (mirror of `__xam_bind_one`).
xa_umac_fw_bind_one(P, Lex) ->
    S = case (is_list(P) andalso P =/= []) of
        true -> al_car(P);
        false -> P
    end,
    case (is_atom(S) andalso (not (S =:= nil orelse S =:= []))) of
        true ->
            Sn = string:lowercase(al_str(S)),
            case (Sn =:= "&rest") of
                true -> Lex;
                false -> al_put(Lex, Sn, true)
            end;
        false -> Lex
    end.

%% Bind all parameter specs `ps` into lexical map `lex`.
xa_umac_fw_bind_ps(Ps, Lex) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Lex;
        false -> case (is_list(Ps) andalso Ps =/= []) of
            true -> xa_umac_fw_bind_ps(al_cdr(Ps), xa_umac_fw_bind_one(al_car(Ps), Lex));
            false -> xa_umac_fw_bind_one(Ps, Lex)
        end
    end.

%% Collect pattern-bound variable names into `lex` (returns `nil` on `record` pattern to fall back to sandbox JIT).
% local
xa_umac_fw_pat_lex_l(Stk, Lex) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Lex;
        false ->
            P = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((P =:= nil orelse P =:= []) orelse (P =:= true) orelse is_number(P) orelse is_list(P)) of
                true -> xa_umac_fw_pat_lex_l(Rem, Lex);
                false -> case is_atom(P) of
                    true -> S = string:lowercase(al_str(P)),
                    xa_umac_fw_pat_lex_l(
                        Rem,
                        case (S =:= "_") of
                            true -> Lex;
                            false -> al_put(Lex, S, true)
                        end
                    );
                    false -> case (is_list(P) andalso P =/= []) of
                        true -> Hd = al_car(P),
                        case (is_atom(Hd) andalso
                            ((string:lowercase(al_str(Hd)) =:= "quote") orelse
                                (string:lowercase(al_str(Hd)) =:= "__xa_vec_lit"))) of
                            true -> xa_umac_fw_pat_lex_l(Rem, Lex);
                            false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "record")) of
                                true -> nil;
                                false -> case (is_atom(Hd) andalso (al_str(Hd) =:= ":") andalso (xa_umac_fw_len(P, 0) =:= 3)) of
                                    true -> xa_umac_fw_pat_lex_l(al_cons(al_nth(1, P), Rem), Lex);
                                    false -> xa_umac_fw_pat_lex_l(xa_mod_push_any(al_cdr(P), Rem), Lex)
                                end
                            end
                        end;
                        false -> xa_umac_fw_pat_lex_l(Rem, Lex)
                    end
                end
            end
    end.

%% Pattern lexical binder honoring `else` wildcard arm.
xa_umac_fw_pat_lex(Pat, Lex) ->
    case (is_atom(Pat) andalso (string:lowercase(al_str(Pat)) =:= "else")) of
        true -> Lex;
        false -> xa_umac_fw_pat_lex_l([Pat], Lex)
    end.

%% Fast zero-alloc scan checking whether `x` contains any symbol in module resolution map `mm`.
% local
xa_umac_fmrq(X, Stk, Mm) ->
    case (is_list(X) andalso X =/= []) of
        true -> A = al_car(X),
        case (is_list(A) andalso A =/= []) of
            true -> xa_umac_fmrq(A, al_cons(al_cdr(X), Stk), Mm);
            false -> case (is_atom(A) andalso
                (not (A =:= nil orelse A =:= [])) andalso
                maps:is_key(string:lowercase(al_str(A)), Mm)) of
                true -> true;
                false -> xa_umac_fmrq(al_cdr(X), Stk, Mm)
            end
        end;
        false -> case (is_atom(X) andalso
            (not (X =:= nil orelse X =:= [])) andalso
            maps:is_key(string:lowercase(al_str(X)), Mm)) of
            true -> true;
            false -> case (Stk =:= nil orelse Stk =:= []) of
                true -> nil;
                false -> xa_umac_fmrq(al_car(Stk), al_cdr(Stk), Mm)
            end
        end
    end.

%% Pop `n` values from `vs` onto `acc` and push the resulting list onto the remaining stack (mirror of `__xam_mr_pop`).
% local
xa_umac_fmr_pop(N, Vs, Acc) ->
    case (N =< 0) of
        true -> al_cons(Acc, Vs);
        false -> xa_umac_fmr_pop(al_wrap((N - 1)), al_cdr(Vs), al_cons(al_car(Vs), Acc))
    end.

%% Queue reversed expressions `rxs` under scope `sc` onto module-resolution worklist `wk`.
% local
xa_umac_fmr_xr(Rxs, Sc, Wk) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Wk;
        false -> xa_umac_fmr_xr(al_cdr(Rxs), Sc, al_cons([0, al_car(Rxs), Sc], Wk))
    end.

%% Queue forward expressions `xs` under scope `sc` onto `wk`.
% local
xa_umac_fmr_xs(Xs, Sc, Wk) ->
    xa_umac_fmr_xr(lists:reverse(Xs), Sc, Wk).

%% Queue reversed parameter specs `rps` (resolving 3-element refinement predicates) onto `wk`.
% local
xa_umac_fmr_pr(Rps, Psc, Wk) ->
    case (Rps =:= nil orelse Rps =:= []) of
        true -> Wk;
        false ->
            P = al_car(Rps),
            xa_umac_fmr_pr(
                al_cdr(Rps),
                Psc,
                case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                    true -> [[1, al_car(P)] | [[1, al_nth(1, P)] | [[0, al_nth(2, P), Psc] | [[1, al_cdr(al_cdr(al_cdr(P)))] | [[4] | [[4] | al_cons([4], Wk)]]]]]];
                    false -> al_cons([1, P], Wk)
                end
            )
    end.

%% Queue `let`/`let*`/`par-let` bindings and body for module-output resolution.
% local
xa_umac_fmr_bn(Bs, Osc, Isstar, Nsc, Racc, Nb, X, Wk) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true ->
            xa_rev_prepend(
                Racc,
                al_cons([2, Nb, nil], xa_umac_fmr_xs(al_cdr(al_cdr(X)), Nsc, al_cons([2, xa_umac_fw_len(X, 0), nil], Wk)))
            );
        false ->
            B = al_car(Bs),
            case ((is_list(B) andalso B =/= []) andalso (xa_umac_fw_len(B, 0) =:= 2)) of
                true ->
                    xa_umac_fmr_bn(
                        al_cdr(Bs),
                        Osc,
                        Isstar,
                        xa_umac_fw_bind_one(al_car(B), Nsc),
                        [[2, 2, nil] | [[
                            0,
                            al_nth(1, B),
                            case al_truthy(Isstar) of
                                true -> Nsc;
                                false -> Osc
                            end
                        ] | al_cons([1, al_car(B)], Racc)]],
                        al_wrap((Nb + 1)),
                        X,
                        Wk
                    );
                false ->
                    xa_umac_fmr_bn(
                        al_cdr(Bs),
                        Osc,
                        Isstar,
                        xa_umac_fw_bind_one(B, Nsc),
                        al_cons([1, B], Racc),
                        al_wrap((Nb + 1)),
                        X,
                        Wk
                    )
            end
    end.

%% Queue reversed `cond`/`case`/`match`/`recv-match` clauses for module-output resolution; returns `nil` on `record` pat.
% local
xa_umac_fmr_clr(Rcls, Sc, Mode, Wk) ->
    case (Rcls =:= nil orelse Rcls =:= []) of
        true -> Wk;
        false ->
            Cl = al_car(Rcls),
            case (xa_umac_fw_len(Cl, 0) < 1) of
                true -> xa_umac_fmr_clr(al_cdr(Rcls), Sc, Mode, al_cons([1, Cl], Wk));
                false -> case (Mode =:= 0) of
                    true -> xa_umac_fmr_clr(al_cdr(Rcls), Sc, Mode, al_cons([5, Cl, Sc], Wk));
                    false -> case (Mode =:= 1) of
                        true -> xa_umac_fmr_clr(
                            al_cdr(Rcls),
                            Sc,
                            Mode,
                            al_cons([1, al_car(Cl)], xa_umac_fmr_xs(al_cdr(Cl), Sc, al_cons([2, xa_umac_fw_len(Cl, 0), nil], Wk)))
                        );
                        false -> case ((Mode =:= 3) andalso
                            al_pairp(al_car(Cl)) andalso
                            is_atom(al_car(al_car(Cl))) andalso
                            (not al_null(al_car(al_car(Cl)))) andalso
                            (string:lowercase(al_str(al_car(al_car(Cl)))) =:= ":after") andalso
                            al_pairp(al_cdr(al_car(Cl)))) of
                            true -> xa_umac_fmr_clr(
                                al_cdr(Rcls),
                                Sc,
                                Mode,
                                [[1, al_car(al_car(Cl))] | [[0, al_nth(1, al_car(Cl)), Sc] | [[1, al_cdr(al_cdr(al_car(Cl)))] | [[4] | al_cons([4], xa_umac_fmr_xs(al_cdr(Cl), Sc, al_cons([2, xa_umac_fw_len(Cl, 0), nil], Wk)))]]]]
                            );
                            false -> Nsc = xa_umac_fw_pat_lex(al_car(Cl), Sc),
                            case (Nsc =:= nil orelse Nsc =:= []) of
                                true -> nil;
                                false ->
                                    xa_umac_fmr_clr(
                                        al_cdr(Rcls),
                                        Sc,
                                        Mode,
                                        al_cons([1, al_car(Cl)], xa_umac_fmr_xs(al_cdr(Cl), Nsc, al_cons([2, xa_umac_fw_len(Cl, 0), nil], Wk)))
                                    )
                            end
                        end
                    end
                end
            end
    end.

%% Queue one form `x` with head `hn` onto module-output resolution stack `wk`; returns `nil` on unsupported construct.
% local
xa_umac_fmr_form(X, Hn, Sc, Wk) ->
    case (al_truthy(xa_str_in(
            Hn,
            "quote",
            "__xa_vec_lit",
            "unquote",
            "unquote-splicing",
            "struct",
            "defstruct",
            "data",
            "type",
            "trait",
            "impl",
            "defmacro",
            "module",
            "import",
            "export",
            "export-c",
            "extern-c",
            "law",
            "bidi-law",
            "verify-theorem"
        )) orelse
        ((string_find(Hn, "__xa_", 0) =:= 0) andalso (string_find(Hn, "meta", 0) >= 0))) of
        true -> al_cons([1, X], Wk);
        false -> case (Hn =:= "quasiquote") of
            true -> case (xa_umac_fw_len(X, 0) =:= 2) of
                true -> [[1, al_car(X)] | [[3, al_nth(1, X), 0, Sc] | al_cons([2, 2, nil], Wk)]];
                false -> al_cons([1, X], Wk)
            end;
            false -> case ((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) of
                true -> case ((xa_umac_fw_len(X, 0) < 2) orelse (xa_umac_fw_len(al_nth(1, X), 0) < 0)) of
                    true -> al_cons([1, X], Wk);
                    false -> xa_umac_fmr_bn(al_nth(1, X), Sc, (Hn =:= "let*"), Sc, [[1, al_car(X)]], 0, X, Wk)
                end;
                false -> case (Hn =:= "lambda") of
                    true -> case (xa_umac_fw_len(X, 0) < 2) of
                        true -> al_cons([1, X], Wk);
                        false ->
                            Ps = al_nth(1, X),
                            Psc = xa_umac_fw_bind_ps(Ps, Sc),
                            Aft = al_cdr(al_cdr(X)),
                            Hasr = ((is_list(Aft) andalso Aft =/= []) andalso
                                is_atom(al_car(Aft)) andalso
                                (al_str(al_car(Aft)) =:= "->") andalso
                                al_pairp(al_cdr(Aft))),
                            Tl = xa_umac_fmr_xs(
                                case al_truthy(Hasr) of
                                    true -> al_cdr(al_cdr(Aft));
                                    false -> Aft
                                end,
                                Psc,
                                al_cons([2, xa_umac_fw_len(X, 0), nil], Wk)
                            ),
                            Tl2 = case al_truthy(Hasr) of
                                true -> [[1, al_car(Aft)] | al_cons([1, al_nth(1, Aft)], Tl)];
                                false -> Tl
                            end,
                            al_cons([1, al_car(X)], case (xa_umac_fw_len(Ps, 0) < 0) of
    true -> al_cons([1, Ps], Tl2);
    false -> xa_umac_fmr_pr(lists:reverse(Ps), Psc, al_cons([2, xa_umac_fw_len(Ps, 0), nil], Tl2))
end)
                    end;
                    false -> case ((Hn =:= "bind") orelse (Hn =:= "mv-let")) of
                        true -> case (xa_umac_fw_len(X, 0) >= 3) of
                            true ->
                                [[1, al_car(X)] | [[1, al_nth(1, X)] | al_cons([0, al_nth(2, X), Sc], xa_umac_fmr_xs(
    al_cdr(al_cdr(al_cdr(X))),
    xa_umac_fw_bind_ps(al_nth(1, X), Sc),
    al_cons([2, xa_umac_fw_len(X, 0), nil], Wk)
))]];
                            false -> al_cons([1, X], Wk)
                        end;
                        false -> case ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) of
                            true -> nil;
                            false -> case (Hn =:= "cond") of
                                true -> W1 = xa_umac_fmr_clr(lists:reverse(al_cdr(X)), Sc, 0, al_cons([2, xa_umac_fw_len(X, 0), nil], Wk)),
                                case (W1 =:= nil orelse W1 =:= []) of
                                    true -> nil;
                                    false -> al_cons([1, al_car(X)], W1)
                                end;
                                false -> case ((Hn =:= "case") orelse (Hn =:= "match")) of
                                    true -> case (xa_umac_fw_len(X, 0) >= 2) of
                                        true ->
                                            W1_1 = xa_umac_fmr_clr(
                                                lists:reverse(al_cdr(al_cdr(X))),
                                                Sc,
                                                case (Hn =:= "case") of
                                                    true -> 1;
                                                    false -> 2
                                                end,
                                                al_cons([2, xa_umac_fw_len(X, 0), nil], Wk)
                                            ),
                                            case (W1_1 =:= nil orelse W1_1 =:= []) of
                                                true -> nil;
                                                false -> [[1, al_car(X)] | al_cons([0, al_nth(1, X), Sc], W1_1)]
                                            end;
                                        false -> al_cons([1, X], Wk)
                                    end;
                                    false -> case (Hn =:= "recv-match") of
                                        true -> W1_2 = xa_umac_fmr_clr(lists:reverse(al_cdr(X)), Sc, 3, al_cons([2, xa_umac_fw_len(X, 0), nil], Wk)),
                                        case (W1_2 =:= nil orelse W1_2 =:= []) of
                                            true -> nil;
                                            false -> al_cons([1, al_car(X)], W1_2)
                                        end;
                                        false -> case al_truthy(xa_str_in(
                                            Hn,
                                            "if",
                                            "and",
                                            "or",
                                            "progn",
                                            "values",
                                            "with-arena",
                                            "catch-return",
                                            "return-val",
                                            "future",
                                            "->>",
                                            "__xa_while",
                                            "__xa_setq"
                                        )) of
                                            true -> al_cons([6, X, Sc], Wk);
                                            false -> al_cons([5, X, Sc], Wk)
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

%% Explicit-stack module-output resolver (mirror of `__xam_mr_run`); returns `(t . resolved)` or `nil` on fallback.
% local
xa_umac_fmr_run(Wk, Vs, Mm) ->
    case (Wk =:= nil orelse Wk =:= []) of
        true -> al_cons(true, al_car(Vs));
        false ->
            It = al_car(Wk),
            Rem = al_cdr(Wk),
            K = al_car(It),
            case (K =:= 0) of
                true -> X = al_nth(1, It),
                Sc = al_nth(2, It),
                case is_atom(X) of
                    true -> Res = case (X =:= nil orelse X =:= []) of
                        true -> X;
                        false ->
                            Nm = string:lowercase(al_str(X)),
                            case maps:is_key(Nm, Sc) of
                                true -> X;
                                false ->
                                    Q = maps:get(Nm, Mm, nil),
                                    case (Q =:= nil orelse Q =:= []) of
                                        true -> X;
                                        false -> Q
                                    end
                            end
                    end,
                    xa_umac_fmr_run(Rem, al_cons(Res, Vs), Mm);
                    false -> case (al_null((is_list(X) andalso X =/= [])) orelse (xa_umac_fw_len(X, 0) < 0)) of
                        true -> xa_umac_fmr_run(Rem, al_cons(X, Vs), Mm);
                        false -> case (al_null(al_car(X)) orelse al_null(is_atom(al_car(X)))) of
                            true -> xa_umac_fmr_run(al_cons([5, X, Sc], Rem), Vs, Mm);
                            false -> Nw = xa_umac_fmr_form(X, string:lowercase(al_str(al_car(X))), Sc, Rem),
                            case (Nw =:= nil orelse Nw =:= []) of
                                true -> nil;
                                false -> xa_umac_fmr_run(Nw, Vs, Mm)
                            end
                        end
                    end
                end;
                false -> case (K =:= 1) of
                    true -> xa_umac_fmr_run(Rem, al_cons(al_nth(1, It), Vs), Mm);
                    false -> case (K =:= 2) of
                        true -> xa_umac_fmr_run(Rem, xa_umac_fmr_pop(al_nth(1, It), Vs, al_nth(2, It)), Mm);
                        false -> case (K =:= 3) of
                            true -> Q_1 = al_nth(1, It),
                            D = al_nth(2, It),
                            Sc_1 = al_nth(3, It),
                            case al_null((is_list(Q_1) andalso Q_1 =/= [])) of
                                true -> xa_umac_fmr_run(Rem, al_cons(Q_1, Vs), Mm);
                                false ->
                                    Hd = al_car(Q_1),
                                    Hn = case (is_atom(Hd) andalso (not (Hd =:= nil orelse Hd =:= []))) of
                                        true -> string:lowercase(al_str(Hd));
                                        false -> ""
                                    end,
                                    One = (al_pairp(al_cdr(Q_1)) andalso al_null(al_cdr(al_cdr(Q_1)))),
                                    case (al_truthy(One) andalso ((Hn =:= "unquote") orelse (Hn =:= "unquote-splicing"))) of
                                        true -> xa_umac_fmr_run(
                                            [[1, Hd] | [case (D =:= 0) of
                                                true -> [0, al_nth(1, Q_1), Sc_1];
                                                false -> [3, al_nth(1, Q_1), al_wrap((D - 1)), Sc_1]
                                            end | al_cons([2, 2, nil], Rem)]],
                                            Vs,
                                            Mm
                                        );
                                        false -> case (al_truthy(One) andalso (Hn =:= "quasiquote")) of
                                            true -> xa_umac_fmr_run(
                                                [[1, Hd] | [[3, al_nth(1, Q_1), al_wrap((D + 1)), Sc_1] | al_cons([2, 2, nil], Rem)]],
                                                Vs,
                                                Mm
                                            );
                                            false -> xa_umac_fmr_run([[3, Hd, D, Sc_1] | [[3, al_cdr(Q_1), D, Sc_1] | al_cons([4], Rem)]], Vs, Mm)
                                        end
                                    end
                            end;
                            false -> case (K =:= 4) of
                                true -> xa_umac_fmr_run(Rem, al_cons(al_cons(al_car(al_cdr(Vs)), al_car(Vs)), al_cdr(al_cdr(Vs))), Mm);
                                false -> case (K =:= 5) of
                                    true -> xa_umac_fmr_run(
                                        xa_umac_fmr_xs(
                                            al_nth(1, It),
                                            al_nth(2, It),
                                            al_cons([2, xa_umac_fw_len(al_nth(1, It), 0), nil], Rem)
                                        ),
                                        Vs,
                                        Mm
                                    );
                                    false -> xa_umac_fmr_run(
                                        al_cons([1, al_car(al_nth(1, It))], xa_umac_fmr_xs(
                                            al_cdr(al_nth(1, It)),
                                            al_nth(2, It),
                                            al_cons([2, xa_umac_fw_len(al_nth(1, It), 0), nil], Rem)
                                        )),
                                        Vs,
                                        Mm
                                    )
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Resolve free module-local names in macro output `ex` when a module macro expands inside its own module;
%% returns `(t . ex2)` or `nil` on fallback.
xa_umac_fmr_out(Ex, Hn, Lex, Ctx) ->
    M = maps:get(0, Lex, nil),
    case ((not (M =:= nil orelse M =:= [])) andalso (M =:= maps:get(Hn, al_at(Ctx, 3), nil))) of
        true ->
            Mm = maps:get(M, al_at(Ctx, 5), nil),
            case ((not (Mm =:= nil orelse Mm =:= [])) andalso al_truthy(xa_umac_fmrq(Ex, nil, Mm))) of
                true -> xa_umac_fmr_run([[0, Ex, Lex]], nil, Mm);
                false -> al_cons(true, Ex)
            end;
        false -> al_cons(true, Ex)
    end.

%% Return proper-list length of `xs` (>= 0), -1 if improper, or -2 if exceeding step budget `lim`.
xa_fev_plen_lim(Xs, Acc, Lim) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (Lim =< 0) of
            true -> -2;
            false -> case (not (is_list(Xs) andalso Xs =/= [])) of
                true -> -1;
                false -> xa_fev_plen_lim(al_cdr(Xs), al_wrap((Acc + 1)), al_wrap((Lim - 1)))
            end
        end
    end.

%% Return proper-list length of `xs` (>= 0), or -1 if improper.
xa_fev_plen(Xs, Acc) ->
    xa_fev_plen_lim(Xs, Acc, 200000).

%% Safe `nth` charging fuel per step; returns `(list t val rem-fuel rem-mem)` or `nil`.
% local
xa_fev_safe_nth(I, Xs, Fuel, Mem) ->
    case ((Fuel =< 0) orelse (I < 0) orelse (not (is_list(Xs) andalso Xs =/= []))) of
        true -> nil;
        false -> case (I =:= 0) of
            true -> [true, al_car(Xs), al_wrap((Fuel - 1)), Mem];
            false -> xa_fev_safe_nth(al_wrap((I - 1)), al_cdr(Xs), al_wrap((Fuel - 1)), Mem)
        end
    end.

%% Prepend reversed proper lists `rev-lists` onto `tail` in order.
% local
xa_fev_append_rev(RevLists, Tail) ->
    case (RevLists =:= nil orelse RevLists =:= []) of
        true -> Tail;
        false -> xa_fev_append_rev(al_cdr(RevLists), xa_append_fast(al_car(RevLists), Tail))
    end.

%% Tail-recursive safe `append` charging fuel and allocation bytes per copied element and requiring EVERY argument
%% (including the last) to be a proper list; returns `(list t val rem-fuel rem-mem)` or `nil`.
% local
xa_fev_safe_append_loop(Args, RevLists, Fuel, Mem) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true, xa_fev_append_rev(RevLists, nil), Fuel, Mem];
        false ->
            Pl = xa_fev_plen_lim(al_car(Args), 0, Fuel),
            case (Pl < 0) of
                true -> nil;
                false ->
                    F1 = al_wrap((Fuel - al_wrap((Pl + 1)))),
                    case al_null(al_cdr(Args)) of
                        true ->
                            case (F1 =< 0) of
                                true -> nil;
                                false -> [true, xa_fev_append_rev(RevLists, al_car(Args)), F1, Mem]
                            end;
                        false ->
                            M1 = al_wrap((Mem - al_wrap((Pl * 32)))),
                            case ((F1 =< 0) orelse (M1 =< 0)) of
                                true -> nil;
                                false -> xa_fev_safe_append_loop(al_cdr(Args), al_cons(al_car(Args), RevLists), F1, M1)
                            end
                    end
            end
    end.

%% Safe `cat`/`string-append` over string arguments capped at 65,536 bytes and charged against both `fuel` and `mem`.
% local
xa_fev_safe_cat(Args, Tot, RevAcc, Fuel, Mem) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> F1 = al_wrap((Fuel - al_wrap((1 + (Tot bsr 4))))),
        M1 = al_wrap((Mem - al_wrap((Tot + 32)))),
        case ((F1 =< 0) orelse (M1 =< 0)) of
            true -> nil;
            false -> [true, xa_join_rev(RevAcc), F1, M1]
        end;
        false -> case (not is_list(al_car(Args))) of
            true -> nil;
            false -> Nt = al_wrap((Tot + al_len(al_car(Args)))),
            case (Nt > 65536) of
                true -> nil;
                false -> xa_fev_safe_cat(al_cdr(Args), Nt, al_cons(al_car(Args), RevAcc), Fuel, Mem)
            end
        end
    end.

%% Fuel-bounded structural equality over `(a . b)` pairs on `stk` (short-circuiting on `eq`), returning `(list t bool rem-fuel)` or `nil`.
xa_fev_safe_equal(Stk, Fuel) ->
    case (Fuel =< 0) of
        true -> nil;
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> [true, true, Fuel];
            false -> A = al_car(al_car(Stk)),
            B = al_cdr(al_car(Stk)),
            Rem = al_cdr(Stk),
            F1 = al_wrap((Fuel - 1)),
            case (A =:= B) of
                true -> xa_fev_safe_equal(Rem, F1);
                false -> case ((is_list(A) andalso A =/= []) andalso (is_list(B) andalso B =/= [])) of
                    true -> xa_fev_safe_equal([al_cons(al_car(A), al_car(B)) | al_cons(al_cons(al_cdr(A), al_cdr(B)), Rem)], F1);
                    false -> case ((is_list(A) andalso A =/= []) orelse
                        (is_list(B) andalso B =/= []) orelse
                        (is_tuple(A) andalso element(1, A) =:= al_vec) orelse
                        (is_tuple(B) andalso element(1, B) =:= al_vec)) of
                        true -> case ((is_tuple(A) andalso element(1, A) =:= al_vec) andalso
                            (is_tuple(B) andalso element(1, B) =:= al_vec)) of
                            true -> nil;
                            false -> [true, nil, F1]
                        end;
                        false -> case (A =:= B) of
                            true -> xa_fev_safe_equal(Rem, F1);
                            false -> [true, nil, F1]
                        end
                    end
                end
            end
        end
    end.

%% Verify an AST value fits within `lim` tree nodes before calling host `format-sexp`, returning remaining budget or -1.
% local
xa_fev_tree_ok(Stk, Lim) ->
    case (Lim =< 0) of
        true -> -1;
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> Lim;
            false -> X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_list(X) andalso X =/= []) of
                true -> xa_fev_tree_ok([al_car(X) | al_cons(al_cdr(X), Rem)], al_wrap((Lim - 1)));
                false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                    true -> -1;
                    false -> xa_fev_tree_ok(Rem, al_wrap((Lim - 1)))
                end
            end
        end
    end.

%% Safe `member` using fuel-bounded equality over a proper list; returns `(list t sublist-or-nil rem-fuel)` or `nil`.
xa_fev_safe_member(X, Xs, Fuel) ->
    case (Fuel =< 0) of
        true -> nil;
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> [true, nil, Fuel];
            false -> case (not (is_list(Xs) andalso Xs =/= [])) of
                true -> nil;
                false -> Eqr = xa_fev_safe_equal([al_cons(X, al_car(Xs))], Fuel),
                case (Eqr =:= nil orelse Eqr =:= []) of
                    true -> nil;
                    false -> case al_truthy(al_nth(1, Eqr)) of
                        true -> [true, Xs, al_nth(2, Eqr)];
                        false -> xa_fev_safe_member(X, al_cdr(Xs), al_nth(2, Eqr))
                    end
                end
            end
        end
    end.

%% Safe `assoc` using fuel-bounded equality over an alist of pairs; returns `(list t pair-or-nil rem-fuel rem-mem)` or `nil`.
% local
xa_fev_safe_assoc(K, Xs, Fuel, Mem) ->
    case (Fuel =< 0) of
        true -> nil;
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> [true, nil, Fuel, Mem];
            false -> case ((not (is_list(Xs) andalso Xs =/= [])) orelse (not al_pairp(al_car(Xs)))) of
                true -> nil;
                false -> Eqr = xa_fev_safe_equal([al_cons(K, al_car(al_car(Xs)))], Fuel),
                case (Eqr =:= nil orelse Eqr =:= []) of
                    true -> nil;
                    false -> case al_truthy(al_nth(1, Eqr)) of
                        true -> [true, al_car(Xs), al_nth(2, Eqr), Mem];
                        false -> xa_fev_safe_assoc(K, al_cdr(Xs), al_nth(2, Eqr), Mem)
                    end
                end
            end
        end
    end.

%% Drop `n` leading pairs from `xs` for `__xam_drop`.
% local
xa_fev_drop(N, Xs) ->
    case ((N =< 0) orelse (Xs =:= nil orelse Xs =:= []) orelse (not (is_list(Xs) andalso Xs =/= []))) of
        true -> Xs;
        false -> xa_fev_drop(al_wrap((N - 1)), al_cdr(Xs))
    end.

%% True when `x` is a host fixnum (non-f64 number fitting in signed 61-bit fixnum range).
% local
xa_fev_fixp(X) ->
    case is_number(X) of
        true ->
            case (not is_float(X)) of true -> xa_fixnum_fits(X); false -> nil end;
        false -> nil
    end.

%% Safe fixnum arithmetic & comparisons; returns `(list t val fuel mem)` or `nil` on overflow/bignum/div0.
% local
xa_fev_bi_num(Hn, Args, Fuel, Mem) ->
    case ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args)))) of
        true ->
            A = al_car(Args),
            B = al_nth(1, Args),
            case (al_truthy(xa_fev_fixp(A)) andalso al_truthy(xa_fev_fixp(B))) of
                true ->
                    case ((Hn =:= "fx+") orelse (Hn =:= "+")) of
                        true -> R = (A + B),
                        case al_truthy(xa_fixnum_fits(R)) of
                            true -> [true, R, Fuel, Mem];
                            false -> nil
                        end;
                        false -> case ((Hn =:= "fx-") orelse (Hn =:= "-")) of
                            true -> R_1 = (A - B),
                            case al_truthy(xa_fixnum_fits(R_1)) of
                                true -> [true, R_1, Fuel, Mem];
                                false -> nil
                            end;
                            false -> case ((Hn =:= "fx*") orelse (Hn =:= "*")) of
                                true -> case ((A >= -100000000) andalso (A =< 100000000) andalso (B >= -100000000) andalso (B =< 100000000)) of
                                    true -> [true, al_wrap((A * B)), Fuel, Mem];
                                    false -> nil
                                end;
                                false -> case (Hn =:= "fx/") of
                                    true -> case (B =:= 0) of
                                        true -> nil;
                                        false -> [true, al_wrap(al_div(A, B)), Fuel, Mem]
                                    end;
                                    false -> case (Hn =:= "/") of
                                        true -> case (B =:= 0) of
                                            true -> nil;
                                            false ->
                                                R_2 = al_div(A, B),
                                                case al_truthy(xa_fixnum_fits(R_2)) of
                                                    true -> [true, R_2, Fuel, Mem];
                                                    false -> nil
                                                end
                                        end;
                                        false -> case ((Hn =:= "fxmod") orelse (Hn =:= "mod")) of
                                            true -> case (B =:= 0) of
                                                true -> nil;
                                                false -> [true, al_mod(A, B), Fuel, Mem]
                                            end;
                                            false -> case ((Hn =:= "fx=") orelse (Hn =:= "=")) of
                                                true -> [true, (A =:= B), Fuel, Mem];
                                                false -> case ((Hn =:= "fx<") orelse (Hn =:= "<")) of
                                                    true -> [true, (A < B), Fuel, Mem];
                                                    false -> case ((Hn =:= "fx>") orelse (Hn =:= ">")) of
                                                        true -> [true, (A > B), Fuel, Mem];
                                                        false -> case ((Hn =:= "fx<=") orelse (Hn =:= "<=")) of
                                                            true -> [true, (A =< B), Fuel, Mem];
                                                            false -> case ((Hn =:= "fx>=") orelse (Hn =:= ">=")) of
                                                                true -> [true, (A >= B), Fuel, Mem];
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
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Safe string/symbol/index builtins charging fuel & allocation bytes and rejecting bignum indices cleanly.
% local
xa_fev_bi_str(Hn, Args, N, Fuel, Mem) ->
    case (Hn =:= "str") of
        true -> case ((N =:= 1) andalso
            al_truthy(begin
                A = al_car(Args),
                ((A =:= nil orelse A =:= []) orelse
                    (A =:= true) orelse
                    is_atom(A) orelse
                    is_list(A) orelse
                    is_number(A))
            end)) of
            true ->
                S = al_str(al_car(Args)),
                M1 = al_wrap((Mem - al_wrap((al_len(S) + 32)))),
                case (M1 =< 0) of
                    true -> nil;
                    false -> [true, S, Fuel, M1]
                end;
            false -> nil
        end;
        false -> case ((Hn =:= "sym") orelse (Hn =:= "string-to-symbol")) of
            true -> case ((N =:= 1) andalso
                is_list(al_car(Args)) andalso
                (al_len(al_car(Args)) > 0) andalso
                (al_len(al_car(Args)) =< 4096)) of
                true -> M1_1 = al_wrap((Mem - al_wrap((al_len(al_car(Args)) + 32)))),
                case (M1_1 =< 0) of
                    true -> nil;
                    false -> [true, al_sym(al_car(Args)), Fuel, M1_1]
                end;
                false -> case ((Hn =:= "sym") andalso (N =:= 1) andalso is_atom(al_car(Args))) of
                    true -> [true, al_car(Args), Fuel, Mem];
                    false -> nil
                end
            end;
            false -> case (Hn =:= "string-downcase") of
                true -> case ((N =:= 1) andalso is_list(al_car(Args))) of
                    true ->
                        Ln = al_len(al_car(Args)),
                        F1 = al_wrap((Fuel - al_wrap((1 + (Ln bsr 4))))),
                        M1_2 = al_wrap((Mem - al_wrap((Ln + 32)))),
                        case ((F1 =< 0) orelse (M1_2 =< 0)) of
                            true -> nil;
                            false -> [true, string:lowercase(al_car(Args)), F1, M1_2]
                        end;
                    false -> nil
                end;
                false -> case ((Hn =:= "cat") orelse (Hn =:= "string-append")) of
                    true -> xa_fev_safe_cat(Args, 0, nil, Fuel, Mem);
                    false -> case ((Hn =:= "len") orelse (Hn =:= "length") orelse (Hn =:= "string-length")) of
                        true -> case (N =:= 1) of
                            true ->
                                A_1 = al_car(Args),
                                case is_list(A_1) of
                                    true -> [true, al_len(A_1), Fuel, Mem];
                                    false -> case ((not (Hn =:= "string-length")) andalso (is_tuple(A_1) andalso element(1, A_1) =:= al_vec)) of
                                        true -> [true, al_len(A_1), Fuel, Mem];
                                        false -> case ((not (Hn =:= "string-length")) andalso
                                            ((A_1 =:= nil orelse A_1 =:= []) orelse (is_list(A_1) andalso A_1 =/= []))) of
                                            true -> Pl = xa_fev_plen_lim(A_1, 0, Fuel),
                                            case (Pl >= 0) of
                                                true -> [true, Pl, al_wrap((Fuel - al_wrap((Pl + 1)))), Mem];
                                                false -> nil
                                            end;
                                            false -> nil
                                        end
                                    end
                                end;
                            false -> nil
                        end;
                        false -> case ((Hn =:= "sub") orelse (Hn =:= "substring")) of
                            true -> case ((N =:= 3) andalso
                                is_list(al_car(Args)) andalso
                                al_truthy(xa_fev_fixp(al_nth(1, Args))) andalso
                                al_truthy(xa_fev_fixp(al_nth(2, Args)))) of
                                true ->
                                    S_1 = al_car(Args),
                                    I = al_nth(1, Args),
                                    J = al_nth(2, Args),
                                    case ((I >= 0) andalso (I =< J) andalso (J =< al_len(S_1))) of
                                        true ->
                                            M1_3 = al_wrap((Mem - al_wrap((al_wrap((J - I)) + 32)))),
                                            case (M1_3 =< 0) of
                                                true -> nil;
                                                false -> [true, al_sub(S_1, I, J), Fuel, M1_3]
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                            false -> case (Hn =:= "string-find") of
                                true -> case ((N =:= 3) andalso
                                    is_list(al_car(Args)) andalso
                                    is_list(al_nth(1, Args)) andalso
                                    al_truthy(xa_fev_fixp(al_nth(2, Args)))) of
                                    true ->
                                        S_2 = al_car(Args),
                                        I_1 = al_nth(2, Args),
                                        case ((I_1 >= 0) andalso (I_1 =< al_len(S_2))) of
                                            true -> [true, string_find(S_2, al_nth(1, Args), I_1), Fuel, Mem];
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                                false -> case (Hn =:= "string-eq-at") of
                                    true -> case ((N =:= 3) andalso
                                        is_list(al_car(Args)) andalso
                                        al_truthy(xa_fev_fixp(al_nth(1, Args))) andalso
                                        is_list(al_nth(2, Args)) andalso
                                        (al_nth(1, Args) >= 0)) of
                                        true -> [true, string_eq_at(al_car(Args), al_nth(1, Args), al_nth(2, Args)), Fuel, Mem];
                                        false -> nil
                                    end;
                                    false -> case ((Hn =:= "char-code-at") orelse (Hn =:= "byte") orelse (Hn =:= "at")) of
                                        true -> case ((N =:= 2) andalso al_truthy(xa_fev_fixp(al_nth(1, Args)))) of
                                            true ->
                                                A_2 = al_car(Args),
                                                I_2 = al_nth(1, Args),
                                                case (is_list(A_2) andalso (I_2 >= 0) andalso (I_2 < al_len(A_2))) of
                                                    true -> [true, al_at(A_2, I_2), Fuel, Mem];
                                                    false -> case ((Hn =:= "at") andalso
                                                        (is_tuple(A_2) andalso element(1, A_2) =:= al_vec) andalso
                                                        (I_2 >= 0) andalso
                                                        (I_2 < al_len(A_2))) of
                                                        true -> [true, al_at(A_2, I_2), Fuel, Mem];
                                                        false -> case ((Hn =:= "at") andalso (is_list(A_2) andalso A_2 =/= [])) of
                                                            true -> xa_fev_safe_nth(I_2, A_2, Fuel, Mem);
                                                            false -> nil
                                                        end
                                                    end
                                                end;
                                            false -> nil
                                        end;
                                        false -> case (Hn =:= "format-sexp") of
                                            true -> case (N =:= 1) of
                                                true ->
                                                    Cap = case (Fuel < 8192) of
                                                        true -> Fuel;
                                                        false -> 8192
                                                    end,
                                                    Rem = xa_fev_tree_ok([al_car(Args)], Cap),
                                                    case (Rem < 0) of
                                                        true -> nil;
                                                        false ->
                                                            Fs = format_sexp(al_car(Args)),
                                                            M1_4 = al_wrap((Mem - al_wrap((al_len(Fs) + 32)))),
                                                            case (M1_4 =< 0) of
                                                                true -> nil;
                                                                false -> [true, Fs, al_wrap((Fuel - al_wrap((Cap - Rem)))), M1_4]
                                                            end
                                                    end;
                                                false -> nil
                                            end;
                                            false -> xa_fev_bi_num(Hn, Args, Fuel, Mem)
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

%% Apply a pure builtin `hn` to evaluated argument list `args` charging fuel & allocation bytes; returns
%% `(list t val rem-fuel rem-mem)` or `nil` to fall back cleanly to the sandbox JIT.
xa_fev_apply_bi(Hn, Args, Fuel, Mem) ->
    N = xa_fev_plen_lim(Args, 0, Fuel),
    case (N < 0) of
        true -> nil;
        false ->
            F1 = al_wrap((Fuel - al_wrap((N + 1)))),
            case ((F1 =< 0) orelse (Mem =< 0)) of
                true -> nil;
                false -> case (Hn =:= "cons") of
                    true -> case ((N =:= 2) andalso (Mem > 32)) of
                        true -> [true, al_cons(al_car(Args), al_nth(1, Args)), F1, al_wrap((Mem - 32))];
                        false -> nil
                    end;
                    false -> case (Hn =:= "car") of
                        true -> case ((N =:= 1) andalso al_pairp(al_car(Args))) of
                            true -> [true, al_car(al_car(Args)), F1, Mem];
                            false -> nil
                        end;
                        false -> case (Hn =:= "cdr") of
                            true -> case ((N =:= 1) andalso al_pairp(al_car(Args))) of
                                true -> [true, al_cdr(al_car(Args)), F1, Mem];
                                false -> nil
                            end;
                            false -> case (Hn =:= "caar") of
                                true -> case ((N =:= 1) andalso al_pairp(al_car(Args)) andalso al_pairp(al_car(al_car(Args)))) of
                                    true -> [true, al_car(al_car(al_car(Args))), F1, Mem];
                                    false -> nil
                                end;
                                false -> case (Hn =:= "cadr") of
                                    true -> case ((N =:= 1) andalso al_pairp(al_car(Args)) andalso al_pairp(al_cdr(al_car(Args)))) of
                                        true -> [true, al_car(al_cdr(al_car(Args))), F1, Mem];
                                        false -> nil
                                    end;
                                    false -> case (Hn =:= "cdar") of
                                        true -> case ((N =:= 1) andalso al_pairp(al_car(Args)) andalso al_pairp(al_car(al_car(Args)))) of
                                            true -> [true, al_cdr(al_car(al_car(Args))), F1, Mem];
                                            false -> nil
                                        end;
                                        false -> case (Hn =:= "cddr") of
                                            true -> case ((N =:= 1) andalso al_pairp(al_car(Args)) andalso al_pairp(al_cdr(al_car(Args)))) of
                                                true -> [true, al_cdr(al_cdr(al_car(Args))), F1, Mem];
                                                false -> nil
                                            end;
                                            false -> case (Hn =:= "list") of
                                                true -> M1 = al_wrap((Mem - al_wrap((N * 32)))),
                                                case (M1 =< 0) of
                                                    true -> nil;
                                                    false -> [true, Args, F1, M1]
                                                end;
                                                false -> case (Hn =:= "append") of
                                                    true -> xa_fev_safe_append_loop(Args, nil, F1, Mem);
                                                    false -> case (Hn =:= "reverse") of
                                                        true -> case (N =:= 1) of
                                                            true ->
                                                                Pl = xa_fev_plen_lim(al_car(Args), 0, F1),
                                                                case (Pl < 0) of
                                                                    true -> nil;
                                                                    false ->
                                                                        M1_1 = al_wrap((Mem - al_wrap((Pl * 32)))),
                                                                        case (M1_1 =< 0) of
                                                                            true -> nil;
                                                                            false -> [true, lists:reverse(al_car(Args)), al_wrap((F1 - al_wrap((Pl + 1)))), M1_1]
                                                                        end
                                                                end;
                                                            false -> nil
                                                        end;
                                                        false -> case (Hn =:= "nth") of
                                                            true -> case ((N =:= 2) andalso al_truthy(xa_fev_fixp(al_car(Args)))) of
                                                                true -> xa_fev_safe_nth(al_car(Args), al_nth(1, Args), F1, Mem);
                                                                false -> nil
                                                            end;
                                                            false -> case ((Hn =:= "null") orelse (Hn =:= "not")) of
                                                                true -> case (N =:= 1) of
                                                                    true -> [true, al_null(al_car(Args)), F1, Mem];
                                                                    false -> nil
                                                                end;
                                                                false -> case (Hn =:= "pairp") of
                                                                    true -> case (N =:= 1) of
                                                                        true -> [true, al_pairp(al_car(Args)), F1, Mem];
                                                                        false -> nil
                                                                    end;
                                                                    false -> case (Hn =:= "symbolp") of
                                                                        true -> case (N =:= 1) of
                                                                            true -> [true, is_atom(al_car(Args)), F1, Mem];
                                                                            false -> nil
                                                                        end;
                                                                        false -> case (Hn =:= "stringp") of
                                                                            true -> case (N =:= 1) of
                                                                                true -> [true, is_list(al_car(Args)), F1, Mem];
                                                                                false -> nil
                                                                            end;
                                                                            false -> case (Hn =:= "numberp") of
                                                                                true -> case (N =:= 1) of
                                                                                    true -> [true, is_number(al_car(Args)), F1, Mem];
                                                                                    false -> nil
                                                                                end;
                                                                                false -> case (Hn =:= "f64p") of
                                                                                    true -> case (N =:= 1) of
                                                                                        true -> [true, is_float(al_car(Args)), F1, Mem];
                                                                                        false -> nil
                                                                                    end;
                                                                                    false -> case (Hn =:= "vecp") of
                                                                                        true -> case (N =:= 1) of
                                                                                            true -> [true, al_vecp(al_car(Args)), F1, Mem];
                                                                                            false -> nil
                                                                                        end;
                                                                                        false -> case (Hn =:= "eq") of
                                                                                            true -> case (N =:= 2) of
                                                                                                true ->
                                                                                                    A = al_car(Args),
                                                                                                    B = al_nth(1, Args),
                                                                                                    case (A =:= B) of
                                                                                                        true -> [true, true, F1, Mem];
                                                                                                        false -> case ((is_list(A) andalso is_list(B)) orelse
                                                                                                            (is_float(A) andalso is_float(B)) orelse
                                                                                                            (is_number(A) andalso
                                                                                                                is_number(B) andalso
                                                                                                                (not al_truthy(xa_fev_fixp(A))) andalso
                                                                                                                (not al_truthy(xa_fev_fixp(B))))) of
                                                                                                            true -> nil;
                                                                                                            false -> [true, nil, F1, Mem]
                                                                                                        end
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                            false -> case (Hn =:= "equal") of
                                                                                                true -> case (N =:= 2) of
                                                                                                    true ->
                                                                                                        R = xa_fev_safe_equal([al_cons(al_car(Args), al_nth(1, Args))], F1),
                                                                                                        case (R =:= nil orelse R =:= []) of
                                                                                                            true -> nil;
                                                                                                            false -> [true, al_nth(1, R), al_nth(2, R), Mem]
                                                                                                        end;
                                                                                                    false -> nil
                                                                                                end;
                                                                                                false -> case (Hn =:= "member") of
                                                                                                    true -> case (N =:= 2) of
                                                                                                        true ->
                                                                                                            R_1 = xa_fev_safe_member(al_car(Args), al_nth(1, Args), F1),
                                                                                                            case (R_1 =:= nil orelse R_1 =:= []) of
                                                                                                                true -> nil;
                                                                                                                false -> [true, al_nth(1, R_1), al_nth(2, R_1), Mem]
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                    false -> case (Hn =:= "assoc") of
                                                                                                        true -> case (N =:= 2) of
                                                                                                            true -> xa_fev_safe_assoc(al_car(Args), al_nth(1, Args), F1, Mem);
                                                                                                            false -> nil
                                                                                                        end;
                                                                                                        false -> case (Hn =:= "__xam_mg") of
                                                                                                            true -> case ((N =:= 2) andalso
                                                                                                                is_number(al_car(Args)) andalso
                                                                                                                (not is_float(al_car(Args))) andalso
                                                                                                                is_list(al_nth(1, Args)) andalso
                                                                                                                (al_len(al_nth(1, Args)) =< 1024)) of
                                                                                                                true ->
                                                                                                                    Res = al_sym(("__mg_" ++ (al_str(al_car(Args)) ++ ("_" ++ al_nth(1, Args))))),
                                                                                                                    M1_2 = al_wrap((Mem - 64)),
                                                                                                                    case (M1_2 =< 0) of
                                                                                                                        true -> nil;
                                                                                                                        false -> [true, Res, F1, M1_2]
                                                                                                                    end;
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                            false -> case (Hn =:= "__xam_spl") of
                                                                                                                true -> case (N =:= 1) of
                                                                                                                    true ->
                                                                                                                        Pl_1 = xa_fev_plen_lim(al_car(Args), 0, F1),
                                                                                                                        case (Pl_1 >= 0) of
                                                                                                                            true -> [true, al_car(Args), al_wrap((F1 - al_wrap((Pl_1 + 1)))), Mem];
                                                                                                                            false -> nil
                                                                                                                        end;
                                                                                                                    false -> nil
                                                                                                                end;
                                                                                                                false -> case (Hn =:= "xa-std-proper-list-p") of
                                                                                                                    true -> case (N =:= 1) of
                                                                                                                        true ->
                                                                                                                            Pl_2 = xa_fev_plen_lim(al_car(Args), 0, F1),
                                                                                                                            case (Pl_2 >= 0) of
                                                                                                                                true -> [true, true, al_wrap((F1 - al_wrap((Pl_2 + 1)))), Mem];
                                                                                                                                false -> case (Pl_2 =:= -1) of
                                                                                                                                    true -> [true, nil, F1, Mem];
                                                                                                                                    false -> nil
                                                                                                                                end
                                                                                                                            end;
                                                                                                                        false -> nil
                                                                                                                    end;
                                                                                                                    false -> case (Hn =:= "__xam_len") of
                                                                                                                        true -> case ((N =:= 2) andalso al_truthy(xa_fev_fixp(al_nth(1, Args)))) of
                                                                                                                            true ->
                                                                                                                                Pl_3 = xa_fev_plen_lim(al_car(Args), 0, F1),
                                                                                                                                case (Pl_3 >= 0) of
                                                                                                                                    true -> [true, al_wrap((al_nth(1, Args) + Pl_3)), al_wrap((F1 - al_wrap((Pl_3 + 1)))), Mem];
                                                                                                                                    false -> case (Pl_3 =:= -1) of
                                                                                                                                        true -> [true, -1, F1, Mem];
                                                                                                                                        false -> nil
                                                                                                                                    end
                                                                                                                                end;
                                                                                                                            false -> nil
                                                                                                                        end;
                                                                                                                        false -> case (Hn =:= "__xam_drop") of
                                                                                                                            true -> case ((N =:= 2) andalso
                                                                                                                                al_truthy(xa_fev_fixp(al_car(Args))) andalso
                                                                                                                                (al_car(Args) >= 0) andalso
                                                                                                                                (al_car(Args) < F1)) of
                                                                                                                                true -> [true, xa_fev_drop(al_car(Args), al_nth(1, Args)), al_wrap((F1 - al_car(Args))), Mem];
                                                                                                                                false -> nil
                                                                                                                            end;
                                                                                                                            false -> case (Hn =:= "error") of
                                                                                                                                true -> nil;
                                                                                                                                false -> xa_fev_bi_str(Hn, Args, N, F1, Mem)
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Insert a list of gensym name strings into map `am`.
xa_umac_fw_ids_put(Ids, Am) ->
    case (Ids =:= nil orelse Ids =:= []) of
        true -> Am;
        false -> xa_umac_fw_ids_put(al_cdr(Ids), al_put(Am, al_car(Ids), true))
    end.

%% Add `__mg_<id>_*` symbol `x` to `am` when valid (generic `>=` handles bignum ids safely).
% local
xa_umac_fw_mg_add(X, Am) ->
    case is_atom(X) of
        true ->
            S = string:lowercase(al_str(X)),
            case ((al_len(S) >= 7) andalso
                al_truthy(string_eq_at(S, 0, "__mg_")) andalso
                (xa_umac_parse_mg_id_loop(S, 5, al_len(S), 0) >= 0)) of
                true -> al_put(Am, S, true);
                false -> Am
            end;
        false -> Am
    end.

%% Collect all `__mg_<id>_*` symbols across AST worklist into map `am`.
xa_umac_fw_mgc(X, Rem, Am) ->
    case (is_list(X) andalso X =/= []) of
        true -> A = al_car(X),
        case ((is_list(A) andalso A =/= []) orelse (is_tuple(A) andalso element(1, A) =:= al_vec)) of
            true -> xa_umac_fw_mgc(A, al_cons(al_cdr(X), Rem), Am);
            false -> xa_umac_fw_mgc(al_cdr(X), Rem, xa_umac_fw_mg_add(A, Am))
        end;
        false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
            true -> R2 = xa_umac_push_vec(X, 0, al_len(X), Rem),
            case (R2 =:= nil orelse R2 =:= []) of
                true -> Am;
                false -> xa_umac_fw_mgc(al_car(R2), al_cdr(R2), Am)
            end;
            false -> case (Rem =:= nil orelse Rem =:= []) of
                true -> xa_umac_fw_mg_add(X, Am);
                false -> xa_umac_fw_mgc(al_car(Rem), al_cdr(Rem), xa_umac_fw_mg_add(X, Am))
            end
        end
    end.

%% Budget-charged check whether `s` is derived from a gensym prefix in `am` (`__mg_<id>_<pfx><non-alnum>...`);
%% returns `(cons matched-bool rem-bud)` or `nil` when `bud` is exhausted (sealing O(N^2) long-symbol CPU DoS).
% local
xa_umac_fw_derived_bud(S, Am, I, N, Bud) ->
    case (Bud =< 0) of
        true -> nil;
        false -> case (I >= N) of
            true -> al_cons(nil, Bud);
            false -> case al_truthy(begin
                C = al_at(S, I),
                (not (((C >= 48) andalso (C =< 57)) orelse
                ((C >= 97) andalso (C =< 122)) orelse
                ((C >= 65) andalso (C =< 90))))
            end) of
                true -> B1 = al_wrap((Bud - al_wrap((I + 1)))),
                case (B1 =< 0) of
                    true -> nil;
                    false -> case maps:is_key(al_sub(S, 0, I), Am) of
                        true -> al_cons(true, B1);
                        false -> xa_umac_fw_derived_bud(S, Am, al_wrap((I + 1)), N, B1)
                    end
                end;
                false -> xa_umac_fw_derived_bud(S, Am, al_wrap((I + 1)), N, al_wrap((Bud - 1)))
            end
        end
    end.

%% True when `sh` is one of the allowed `__xa_b_<builtin>` alias heads in macro output.
% local
xa_umac_fw_ok_bi_p(Sh) ->
    case (al_len(Sh) > 7) of
        true ->
            case al_truthy(string_eq_at(Sh, 0, "__xa_b_")) of
                true ->
                    begin
                        Bn = al_sub(Sh, 7, al_len(Sh)),
                        ((string_find(Bn, "|", 0) < 0) andalso
                            (string_find(
                                "|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-wall-seconds|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|shm-ring-attach|shm-ring-call|shm-ring-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|",
                                ("|" ++ (Bn ++ "|")),
                                0
                            ) >= 0))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check whether lowercase symbol `target` appears anywhere in bounded AST worklist `stk`.
% local
xa_umac_fw_sym_in_p(Stk, Target) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> case (string:lowercase(al_str(X)) =:= Target) of
                    true -> true;
                    false -> xa_umac_fw_sym_in_p(Rem, Target)
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_umac_fw_sym_in_p([al_car(X) | al_cons(al_cdr(X), Rem)], Target);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xa_umac_fw_sym_in_p(xa_umac_push_vec(X, 0, al_len(X), Rem), Target);
                        false -> xa_umac_fw_sym_in_p(Rem, Target)
                    end
                end
            end
    end.

%% Bounded check that macro input `args` stays within `rem-nodes` (16,384) and nesting `max-d` (256), matching
%% sandbox pre-checks so oversized inputs fall back immediately to the real OS sandbox.
xa_umac_fw_arg_ok_p(Stk, RemN, MaxD) ->
    case (RemN =< 0) of
        true -> nil;
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> true;
            false -> It = al_car(Stk),
            X = al_car(It),
            D = al_cdr(It),
            Rem = al_cdr(Stk),
            case (D > MaxD) of
                true -> nil;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_umac_fw_arg_ok_p(
                        [al_cons(al_car(X), al_wrap((D + 1))) | al_cons(al_cons(al_cdr(X), D), Rem)],
                        al_wrap((RemN - 1)),
                        MaxD
                    );
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> nil;
                        false -> case (is_atom(X) andalso (al_len(al_str(X)) > 4096)) of
                            true -> nil;
                            false -> case (is_list(X) andalso (al_len(X) > 4096)) of
                                true -> nil;
                                false -> xa_umac_fw_arg_ok_p(Rem, al_wrap((RemN - 1)), MaxD)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Compiled host mirror of `__xam_chk_out_l`: validates hygiene, privacy, gensyms (bignum-safe and budget-charged),
%% serializability, tree node budget `bud`, and nesting depth `<= 256`; returns `(cons gm rem-bud)` or `nil` on fallback.
xa_umac_fchk_out_l(Stk, Args, Mid, Am, Hn, Ctx, Gm, Bud) ->
    case (Bud =< 0) of
        true -> nil;
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> al_cons(Gm, Bud);
            false -> It = al_car(Stk),
            X = al_car(It),
            D = al_cdr(It),
            Rem = al_cdr(Stk),
            B1 = al_wrap((Bud - 1)),
            case (D > 256) of
                true -> nil;
                false -> case is_atom(X) of
                    true -> S = string:lowercase(al_str(X)),
                    Sn = al_len(S),
                    case (Sn > 4096) of
                        true -> nil;
                        false -> case ((Sn >= 5) andalso
                            (al_truthy(string_eq_at(S, 0, "__xa_")) orelse
                                ((Sn >= 6) andalso al_truthy(string_eq_at(S, 0, "__xam_"))))) of
                            true -> nil;
                            false -> case al_truthy(begin
                                Pm = maps:get(S, al_at(Ctx, 2), nil),
                                ((not (Pm =:= nil orelse Pm =:= [])) andalso
                                    (not (Pm =:= maps:get(Hn, al_at(Ctx, 3), nil))) andalso
                                    al_null(xa_umac_fw_sym_in_p([Args], S)))
                            end) of
                                true -> nil;
                                false -> case ((Sn >= 7) andalso al_truthy(string_eq_at(S, 0, "__mg_"))) of
                                    true -> Id = xa_umac_parse_mg_id_loop(S, 5, Sn, 0),
                                    case (Id < 0) of
                                        true -> xa_umac_fchk_out_l(Rem, Args, Mid, Am, Hn, Ctx, Gm, B1);
                                        false -> case (Id =:= Mid) of
                                            true -> xa_umac_fchk_out_l(Rem, Args, Mid, Am, Hn, Ctx, al_put(Gm, S, Mid), B1);
                                            false -> Am2 = case is_number(Am) of
                                                true -> xa_umac_fw_ids_put(maps:get(Hn, al_at(Ctx, 4), nil), xa_umac_fw_mgc(Args, nil, #{}));
                                                false -> Am
                                            end,
                                            case maps:is_key(S, Am2) of
                                                true -> xa_umac_fchk_out_l(Rem, Args, Mid, Am2, Hn, Ctx, Gm, B1);
                                                false ->
                                                    Dr = xa_umac_fw_derived_bud(S, Am2, 7, Sn, al_wrap((B1 - Sn))),
                                                    case ((not (Dr =:= nil orelse Dr =:= [])) andalso
                                                        al_truthy(al_car(Dr)) andalso
                                                        al_truthy(begin
                                                            Ow = maps:get(S, Gm, nil),
                                                            ((Ow =:= nil orelse Ow =:= []) orelse (Ow =:= Mid))
                                                        end)) of
                                                        true -> xa_umac_fchk_out_l(Rem, Args, Mid, Am2, Hn, Ctx, al_put(Gm, S, Mid), al_cdr(Dr));
                                                        false -> nil
                                                    end
                                            end
                                        end
                                    end;
                                    false -> xa_umac_fchk_out_l(Rem, Args, Mid, Am, Hn, Ctx, Gm, B1)
                                end
                            end
                        end
                    end;
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> case (is_atom(al_car(X)) andalso
                            al_truthy(begin
                                Sh = string:lowercase(al_str(al_car(X))),
                                case (Sh =:= "__xa_vec_lit") of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        xa_umac_fw_ok_bi_p(Sh)
                                end
                            end)) of
                            true ->
                                xa_umac_fchk_out_l(
                                    al_cons(al_cons(al_cdr(X), al_wrap((D + 1))), Rem),
                                    Args,
                                    Mid,
                                    Am,
                                    Hn,
                                    Ctx,
                                    Gm,
                                    B1
                                );
                            false ->
                                xa_umac_fchk_out_l(
                                    [al_cons(al_car(X), al_wrap((D + 1))) | al_cons(al_cons(al_cdr(X), D), Rem)],
                                    Args,
                                    Mid,
                                    Am,
                                    Hn,
                                    Ctx,
                                    Gm,
                                    B1
                                )
                        end;
                        false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                            true -> nil;
                            false -> case ((X =:= nil orelse X =:= []) orelse is_number(X) orelse is_float(X) orelse is_list(X)) of
                                true -> xa_umac_fchk_out_l(Rem, Args, Mid, Am, Hn, Ctx, Gm, B1);
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Build symbol-keyed `!map` `csym` from candidate map key list `ks` (lowercase symbol -> lowercase name string).
% !unique: Acc: !map, -> !map
% -spec xa_umac_cmap_syms(any(), map()) -> map().
xa_umac_cmap_syms(Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> xa_umac_cmap_syms(al_cdr(Ks), al_put(Acc, al_sym(al_car(Ks)), al_car(Ks)))
    end.

%% Direct-spine candidate symbol collector caching lowercase non-candidate symbols as `0` in `!map` `csym`.
% local
% !unique: Csym: !map
% -spec xa_umac_syms_in_walk(any(), any(), any(), any(), any(), map(), any()) -> any().
xa_umac_syms_in_walk(Forms, Cmap, Dups, X, Stk, Csym, Out) ->
    case (is_list(X) andalso X =/= []) of
        true -> Hd = al_car(X),
        Tl = al_cdr(X),
        case (is_list(Hd) andalso Hd =/= []) of
            true -> xa_umac_syms_in_walk(
                Forms,
                Cmap,
                Dups,
                Hd,
                case (Tl =:= nil orelse Tl =:= []) of
                    true -> Stk;
                    false -> al_cons(Tl, Stk)
                end,
                Csym,
                Out
            );
            false -> case (is_atom(Hd) andalso (not (Hd =:= nil orelse Hd =:= []))) of
                true -> R0 = maps:get(Hd, Csym, nil),
                case (R0 =:= 0) of
                    true -> case (not (Tl =:= nil orelse Tl =:= [])) of
                        true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, Tl, Stk, Csym, Out);
                        false -> case (is_list(Stk) andalso Stk =/= []) of
                            true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, al_car(Stk), al_cdr(Stk), Csym, Out);
                            false -> xa_umac_syms_in_next(Forms, Cmap, Dups, Csym, Out)
                        end
                    end;
                    false -> case (not (R0 =:= nil orelse R0 =:= [])) of
                        true -> O1 = al_cons(R0, Out),
                        case (not (Tl =:= nil orelse Tl =:= [])) of
                            true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, Tl, Stk, Csym, O1);
                            false -> case (is_list(Stk) andalso Stk =/= []) of
                                true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, al_car(Stk), al_cdr(Stk), Csym, O1);
                                false -> xa_umac_syms_in_next(Forms, Cmap, Dups, Csym, O1)
                            end
                        end;
                        false -> S = al_str(Hd),
                        Up = xa_str_has_upper_p(S, 0, al_len(S)),
                        Low = case al_truthy(Up) of
                            true -> string:lowercase(S);
                            false -> S
                        end,
                        Hit = case al_truthy(Up) of
                            true -> xa_sb_has_p(Low, Cmap);
                            false -> nil
                        end,
                        O1_1 = case al_truthy(Hit) of
                            true -> al_cons(Low, Out);
                            false -> Out
                        end,
                        C1 = al_put(Csym, Hd, case al_truthy(Hit) of
    true -> Low;
    false -> 0
end),
                        case (not (Tl =:= nil orelse Tl =:= [])) of
                            true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, Tl, Stk, C1, O1_1);
                            false -> case (is_list(Stk) andalso Stk =/= []) of
                                true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, al_car(Stk), al_cdr(Stk), C1, O1_1);
                                false -> xa_umac_syms_in_next(Forms, Cmap, Dups, C1, O1_1)
                            end
                        end
                    end
                end;
                false -> case (is_tuple(Hd) andalso element(1, Hd) =:= al_vec) of
                    true -> xa_umac_syms_in_walk(
                        Forms,
                        Cmap,
                        Dups,
                        case (Tl =:= nil orelse Tl =:= []) of
                            true -> nil;
                            false -> Tl
                        end,
                        xa_umac_push_vec(Hd, 0, al_len(Hd), Stk),
                        Csym,
                        Out
                    );
                    false -> case (not (Tl =:= nil orelse Tl =:= [])) of
                        true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, Tl, Stk, Csym, Out);
                        false -> case (is_list(Stk) andalso Stk =/= []) of
                            true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, al_car(Stk), al_cdr(Stk), Csym, Out);
                            false -> xa_umac_syms_in_next(Forms, Cmap, Dups, Csym, Out)
                        end
                    end
                end
            end
        end;
        false -> case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
            true -> R0_1 = maps:get(X, Csym, nil),
            case (R0_1 =:= 0) of
                true -> case (is_list(Stk) andalso Stk =/= []) of
                    true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, al_car(Stk), al_cdr(Stk), Csym, Out);
                    false -> xa_umac_syms_in_next(Forms, Cmap, Dups, Csym, Out)
                end;
                false -> case (not (R0_1 =:= nil orelse R0_1 =:= [])) of
                    true -> case (is_list(Stk) andalso Stk =/= []) of
                        true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, al_car(Stk), al_cdr(Stk), Csym, al_cons(R0_1, Out));
                        false -> xa_umac_syms_in_next(Forms, Cmap, Dups, Csym, al_cons(R0_1, Out))
                    end;
                    false -> S_1 = al_str(X),
                    Up_1 = xa_str_has_upper_p(S_1, 0, al_len(S_1)),
                    Low_1 = case al_truthy(Up_1) of
                        true -> string:lowercase(S_1);
                        false -> S_1
                    end,
                    Hit_1 = case al_truthy(Up_1) of
                        true -> xa_sb_has_p(Low_1, Cmap);
                        false -> nil
                    end,
                    O1_2 = case al_truthy(Hit_1) of
                        true -> al_cons(Low_1, Out);
                        false -> Out
                    end,
                    C1_1 = al_put(Csym, X, case al_truthy(Hit_1) of
    true -> Low_1;
    false -> 0
end),
                    case (is_list(Stk) andalso Stk =/= []) of
                        true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, al_car(Stk), al_cdr(Stk), C1_1, O1_2);
                        false -> xa_umac_syms_in_next(Forms, Cmap, Dups, C1_1, O1_2)
                    end
                end
            end;
            false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                true -> S1 = xa_umac_push_vec(X, 0, al_len(X), Stk),
                case (is_list(S1) andalso S1 =/= []) of
                    true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, al_car(S1), al_cdr(S1), Csym, Out);
                    false -> xa_umac_syms_in_next(Forms, Cmap, Dups, Csym, Out)
                end;
                false -> case (is_list(Stk) andalso Stk =/= []) of
                    true -> xa_umac_syms_in_walk(Forms, Cmap, Dups, al_car(Stk), al_cdr(Stk), Csym, Out);
                    false -> xa_umac_syms_in_next(Forms, Cmap, Dups, Csym, Out)
                end
            end
        end
    end.

%% Advance fused non-candidate symbol scan to the next non-prunable top-level form.
% !unique: Csym: !map
% -spec xa_umac_syms_in_next(any(), any(), any(), map(), any()) -> any().
xa_umac_syms_in_next(Forms, Cmap, Dups, Csym, Out) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Out;
        false ->
            F = al_car(Forms),
            case al_truthy(xa_umac_is_prunable_cand_p(F, Cmap, Dups)) of
                true -> xa_umac_syms_in_next(al_cdr(Forms), Cmap, Dups, Csym, Out);
                false -> xa_umac_syms_in_walk(al_cdr(Forms), Cmap, Dups, F, nil, Csym, Out)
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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

al_vecp({al_vec, _}) -> true;
al_vecp(_) -> false.


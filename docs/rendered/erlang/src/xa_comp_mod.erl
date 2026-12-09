% [Alien pure view (erlang) | 203 fns, 0 structs | 16 effectful]
-module(alien_mod).
-export([xa_json_esc_str/1, xa_trace_fresh_params/3, xa_trace_param_bnds/3, xa_trace_retcnt_defs/4, xa_trace_retcounts/1, xa_cli_val_flag_p/1, xa_cli_no_typecheck_loop/1, xa_cli_no_typecheck_direct_p/0, xa_cli_no_typecheck_p/0, xa_cli_strict_types_loop/1, xa_cli_strict_types_direct_p/0, xa_cli_strict_types_p/0, xa_cflags_with_tc/3, xa_cflags_tc_core/6, xa_cflags_keep11/2, xa_cmod_no_typecheck_p/1, xa_cmod_strict_types_p/1, xa_mt_opts_mk/6, xa_cmod_mt_opts/1, xa_cmod_target_desc/1, xa_cmod_out_obj_p/1, xa_cmod_lib_mode_p/1, xa_cmod_lib_prefix/1, xa_cmod_minos/1, xa_cmod_sdk_ver/1, xa_mt_opts_with_strict_c_abi/2, xa_mt_opts_mk_cli/7, xa_cmod_strict_c_abi_p/1, xa_cflags_with_mt/2, xa_cmod_acr_preempt_p/1, xa_cmod_with_acr_preempt/1, xa_trace_cache_retcounts/1, xa_trace_retcnt/4, xa_trace_result_names/3, xa_wrap_trace_body/5, xa_maybe_trace_fn/4, xa_obj_sym/3, xa_is_local_fn_p/2, xa_fn_lbl_of/3, xa_clo_lbl_of/3, xa_ctx_alloc_slot/1, xa_ctx_alloc_slots/2, xa_ctx_restore_slot/2, xa_cg_int_into/3, xa_cg_int_fix_into/3, xa_cg_int/2, xa_cg_str_into/3, xa_cg_str/2, xa_cg_sym_lit_into/3, xa_cg_sym_lit/2, xa_init_syms_buf/3, xa_init_bigs_buf/3, xa_init_qenv_lbl/3, xa_init_preintern_qelems/5, xa_init_preintern_qmap/5, xa_init_preintern_qvec/5, xa_init_preintern_qlist/5, xa_init_preintern_qval/5, xa_init_preintern_quotes/6, xa_init_emit_str_buf/4, xa_init_qval_atom_p/1, xa_init_emit_qmap_buf/4, xa_init_emit_qvec_loop_buf/5, xa_init_emit_qvec_buf/4, xa_init_emit_qvec_heap_buf/5, xa_init_emit_qvec_heap_loop_buf/6, xa_init_emit_qlist_cons_buf/5, xa_init_emit_qlist_buf/4, xa_init_emit_qval_dst/5, xa_init_emit_qval_buf/4, xa_init_par_quotes_loop/5, xa_init_par_quote_chunk/1, xa_init_split_wquos/6, xa_init_mk_qtasks/5, xa_init_merge_qchunks/7, xa_init_stream_seq_quotes/5, xa_init_stream_par_quotes/8, xa_init_build_qval/3, xa_init_build_qmap/3, xa_init_build_qvec_loop/4, xa_init_build_qvec/3, xa_init_build_qvec_heap/4, xa_init_build_qvec_heap_loop/5, xa_init_build_qvec0_in/2, xa_qpair_split/2, xa_init_qlist_cons_loop/4, xa_init_build_qlist_spine/3, xa_init_quotes_loop/3, xa_emit_init_topcode/4, xa_emit_data_globs/3, xa_emit_data_bigslots/3, xa_emit_data_quoslots/3, xa_emit_data_symslots/3, xa_emit_data_symstrs/3, xa_emit_data_bigstrs/3, xa_emit_data_strs/3, xa_emit_data_fnclos/3, xa_build_name_set/2, xa_filter_export_names/3, xa_export_names_for/1, xa_export_uniq_p/2, xa_host_export_filter/3, xa_host_export_names_for/1, xa_jit_export_uniq_loop/2, xa_check_jit_export_uniq/1, xa_emit_data_exports_body/3, xa_emit_exports_term_onto/1, xa_emit_exports_btbl_term_onto/1, xa_parse_uint_until/6, xa_skip_digits/3, xa_skip_chunk_pfx/3, xa_parse_lam_btbl_fid/2, xa_emit_data_lam_btbl_loop/3, xa_emit_data_prof_loop/3, xa_emit_data_prof_table/2, xa_air_pool_qwords/2, xa_air_pool_qwords_find/2, xa_air_pool_qwords_copy/3, xa_air_pool_raw_data_loop/4, xa_air_pool_raw_data_aliases/3, xa_air_pool_raw_data/1, xa_build_user_data_opts/3, xa_emit_data_btbl/2, xa_build_user_data/1, xa_build_user_data_pooled/1, xa_peephole_for_mod/2, xa_take_drop/3, xa_par_reset_code/1, xa_par_collect_str_defs/3, xa_par_stream_fn/3, xa_par_add_event_defs/3, xa_par_pack_cacc/4, xa_push_nops/2, xa_par_shift_defs/3, xa_par_unpack_pvec/7, xa_par_merge_intern_map/2, xa_par_push_vec/3, xa_par_preintern_case_key/2, xa_par_preintern_case_keys/2, xa_par_preintern_case_cls/3, xa_par_preintern_head/1, xa_par_preintern_node/3, xa_par_preintern_loop/2, xa_par_preintern_defuns/2, xa_par_merge_chunks_range/18, xa_par_merge_chunks_opts/17, xa_o2_precheck_applies_p/1, xa_air_run_deferred_chk/1, xa_o2_precheck_types_with/2, xa_compile_air_a64_to_jit/3, xa_compile_air_a64_to_jit_sandbox/4, xa_compile_air_x64_to_jit/3, xa_compile_air_x64_to_jit_sandbox/4, xa_jit_host_kind/2, xa_jit_aln_std_roots/2, xa_jit_aln_demand_shake/3, xa_jit_aln_ffi_p/1, xa_jit_aln_scan_insts/4, xa_jit_aln_scan_blks/4, xa_jit_aln_scan_fns/2, xa_jit_aln_qtag/1, xa_jit_aln_qspine/2, xa_jit_aln_qmap_entries/2, xa_jit_aln_qv_ok_p/1, xa_jit_aln_tvec_loop/3, xa_jit_aln_data_ok_p/1, xa_jit_aln_whole_p/2, xa_jit_aln_compile_x64/4, xa_jit_aln_par_min/0, xa_jit_compile/3, xa_jit_compile_demand/4, xa_sbx_push_kids/8, xa_sbx_head_is/2, xa_sbx_arith_head_p/1, xa_sbx_msg_shape/0, xa_sbx_msg_cost/0, xa_sbx_step/7, xa_sbx_depth_loop/5, xa_sbx_check_depth/1, xa_jit_compile_sandbox/4, xa_jit_ext_table/2, xa_jit_x64_emit/6, xa_jit_x64_from_cmod/3, xa_jit_x64_compile/3, xa_jit_aln_fe_mod/1, xa_jit_aln_prep_fast/3, xa_jit_aln_chk_prep/1, xa_jit_aln_canon/5, xa_jit_aln_diag/2, xa_jit_aln_diag_chunk/5, xa_jit_aln_need_union/3, xa_jit_aln_diag_whole_p/3, xa_jit_aln_diag_par/2, xa_jit_aln_chk_unique/1, xa_jit_aln_checked_compile/6, xa_jit_aln_mod_weight/4, xa_jit_aln_overlap_worth_p/2, xa_jit_aln_overlap/6]).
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

%% Construct `mt-opts` with optional AArch64 LSE override and CLI `--strict-c-abi` flag attached.
% !caps: (!io !try)
xa_mt_opts_mk_cli(TgtDesc, OutObjP, LibModeP, LibPrefix, Minos, SdkVer, LseMode) ->
    xa_mt_opts_with_strict_c_abi(
        xa_be_a64_mt_opts_with_lse(
            xa_mt_opts_mk(TgtDesc, OutObjP, LibModeP, LibPrefix, Minos, SdkVer),
            LseMode
        ),
        xa_ffi_cli_strict_c_abi_p()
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
                        true -> Fs = al_str(Qv),
                        [
                            Maxs,
                            al_wrap((W + 2)),
                            case (al_len(Fs) =:= 0) of
                                true -> Mod;
                                false -> al_cdr(xa_cmod_intern_str(Fs, Mod))
                            end
                        ];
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
                        true -> A1 = al_cons([9, "rt_b_f64"], xa_init_emit_str_buf(al_str(Qv), 7, Qenv, Acc)),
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
%% An f64 is rebuilt from its shortest decimal text by `rt_b_f64` (string in rdi), exactly like `xa-init-emit-qval-buf`.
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
                        true -> al_cons(Ctx, xa_emit(xa_cg_str_into(al_str(Qv), 7, Mod), call("rt_b_f64")));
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
    R = xa_air_pool_raw_data_loop(lists:reverse(Xs), #{}, #{}, nil),
    Aliases = al_car(R),
    case (al_len(Aliases) =:= 0) of
        true -> lists:reverse(Xs);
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

%% Select pooling only for native AOT finalization; code and labels have all been collected at this point.
xa_build_user_data_pooled(Mod) ->
    xa_build_user_data_opts(Mod, true, true).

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
    case (Cacc =:= nil orelse Cacc =:= []) of
        true -> [RevIdx, al_vec(PkFwd), RelsFwd];
        false ->
            El = al_car(Cacc),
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

%% Classify a pair head for pre-interning: 1 for `quote`, 2 for `case`, else 0 (symbols are interned lowercased,
%% so comparing the head symbol with `eq` matches the downcased-name test without building strings).
xa_par_preintern_head(Hd) ->
    case (Hd =:= quote) of
        true -> 1;
        false -> case (Hd =:= 'case') of
            true -> 2;
            false -> 0
        end
    end.

%% Pre-intern one node; descend into its left child without consing it onto the traversal stack.
xa_par_preintern_node(Cur, Rem, Mod) ->
    case is_list(Cur) of
        true -> xa_par_preintern_loop(Rem, al_cdr(xa_cmod_intern_str(Cur, Mod)));
        false -> case is_number(Cur) of
            true -> case al_truthy(xa_fixnum_fits(Cur)) of
                true -> xa_par_preintern_loop(Rem, Mod);
                false -> xa_par_preintern_loop(Rem, al_cdr(xa_cmod_intern_big(al_str(Cur), Mod)))
            end;
            false -> case (is_list(Cur) andalso Cur =/= []) of
                true -> Hd = al_car(Cur),
                Tl = al_cdr(Cur),
                Name = xa_par_preintern_head(Hd),
                case (Name =:= 1) of
                    true -> xa_par_preintern_loop(
                        Rem,
                        case (is_list(Tl) andalso Tl =/= []) of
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
                        end
                    );
                    false -> case ((Name =:= 2) andalso (is_list(Tl) andalso Tl =/= [])) of
                        true -> Pr = xa_par_preintern_case_cls(al_cdr(Tl), Mod, al_cons(al_car(Tl), Rem)),
                        xa_par_preintern_loop(al_cdr(Pr), al_car(Pr));
                        false -> xa_par_preintern_node(Hd, al_cons(Tl, Rem), Mod)
                    end
                end;
                false -> case (is_tuple(Cur) andalso element(1, Cur) =:= al_vec) of
                    true -> xa_par_preintern_loop(xa_par_push_vec(Cur, (al_len(Cur) - 1), Rem), Mod);
                    false -> xa_par_preintern_loop(Rem, Mod)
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
                Mod1b,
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


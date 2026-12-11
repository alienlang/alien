% [Alien pure view (erlang) | 92 fns, 0 structs | 21 effectful]
-module(alien_mod).
-export([xa_air_m4b_unpack_fused_loop/10, xa_air_m4b_select_rt_raw/6, xa_air_m4b_select_rt_raw_indexed/7, xa_air_m4b_select_rt_raw_prep/9, xa_air_m4b_select_rt_tmpl/6, xa_air_m4b_stage2_rt_from_refs/7, xa_air_m4b_stage2_rt_prep/8, xa_air_m4b_par_vhl_chunk/1, xa_air_m4b_stage1_user/5, xa_air_m4b_stage1_user_mt/6, xa_air_m4b_stage1_user_mt_opts/7, xa_air_m4b_stage1_user_mt_fpc/8, xa_air_m4b_verify_user/1, xa_air_m4b_require_verified/1, xa_air_m4b_stage2_rt_opts/5, xa_air_m4b_jit_note_p/2, xa_air_m4b_stage3_compile/6, xa_compile_air_m4b_elf_full_prof/8, xa_air_m4b_elf_from_prep/4, xa_air_m4b_verified_cmod_elf/2, xa_air_m4b_overlap_elf/4, xa_air_m4b_jit_bi_name_p/1, xa_air_m4b_sexp_has_jit_bi_p/1, xa_air_m4b_push_elems/2, xa_air_m4b_scan_let_bnds/2, xa_air_m4b_scan_match_arms/2, xa_air_m4b_push_cond_cls/2, xa_air_m4b_push_case_cls/2, xa_air_m4b_expr_jit_scan/2, xa_air_m4b_defuns_jit_call_p/2, xa_air_m4b_pre_jit_p/1, xa_air_m4b_ops_jit_p/1, xa_air_m4b_insts_jit_p/3, xa_air_m4b_blks_jit_p/3, xa_air_m4b_hfuncs_jit_p/1, xa_air_m4b_par_fused_hfunc_chunk/1, xa_comp_rt_par_full_worker/1, xa_air_m4b_unified_worker/1, xa_air_m4b_mk_def_tasks/10, xa_air_m4b_mk_hfn_tasks/11, xa_air_m4b_chk_wave_worker/1, xa_air_m4b_rt_prep/1, xa_air_m4b_rt_prep_index/2, xa_air_m4b_static_pal_labels/1, xa_air_vec_from_loop/4, xa_air_m4b_pmap_fused/4, xa_air_m4b_tag_tasks_loop/4, xa_air_m4b_finish_unified_jit/7, xa_air_m4b_finish_hmod_par/6, xa_air_m4b_o2_inline_single_pass/3, xa_air_m4b_o2_inline_pick/3, xa_compile_air_m4b_cmod_elf/2, xa_air_m4b_o1_opt_single_pass/3, xa_air_m4b_o1_opt_pick/3, xa_compile_air_m4b_cmod_elf_chk/3, xa_compile_air_m4b_cmod_elf_plan/3, xa_air_m4b_finish_hmod/6, xa_air_m4b_finish_hmod_ir/7, xa_compile_air_elf_verified/10, xa_compile_air_m4b_elf_full/5, xa_compile_air_m4b_elf_packed/1, xa_compile_air_m4b_elf_o2/1, xa_compile_air_m4b_elf_contracts/1, xa_compile_air_m4b_elf_contracts_o2/1, xa_compile_air_m4b_elf_eval/1, xa_compile_air_m4b_elf/1, xa_daemon_prefix/0, xa_daemon_compile/2, xa_dump_air_m4b_image_to/4]).

%% Convert total static quote image cell count `qs-cells` into exact `xa_qs_*` prefault helper roots.
% local
xa_air_m4b_qs_roots(QsCells) ->
    case (QsCells =< 0) of
        true -> nil;
        false -> case (QsCells >= 65536) of
            true -> ["rt_w2s_qs_prefault", "rt_w2s_qs_pf_kick"];
            false -> ["rt_w2s_qs_pf_kick"]
        end
    end.

%% Unpack parallel fused M4b worker results into chunks while merging JIT flags, static quote cell totals, and
%% deduplicated runtime refs (including exact bigint/quote initializer roots discovered per chunk).
xa_air_m4b_unpack_fused_loop(RawVec, Idx, N, ChunksRev, JitP, Bseen, Bacc, Rseen, Racc, QsCells) ->
    case (Idx >= N) of
        true -> [xa_air_list_to_vec(lists:reverse(ChunksRev)), JitP, lists:reverse(Bacc), Racc, QsCells];
        false ->
            It = al_at(RawVec, Idx),
            Pch = al_nth(0, It),
            Cjit = al_nth(1, It),
            Cbclos = al_nth(2, It),
            Crefs = al_nth(3, It),
            Njit = case JitP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Cjit end,
            Cquos = al_nth(9, Pch),
            Nqs = case al_truthy(Njit) of
                true -> QsCells;
                false -> xa_air_m4b_qs_cells_sum(Cquos, QsCells)
            end,
            Qrefs0 = case (al_truthy(Njit) orelse al_null(al_nth(8, Pch))) of
                true -> nil;
                false -> ["rt_cstr_to_num"]
            end,
            Qrefs = case al_truthy(Njit) of
                true -> nil;
                false -> xa_air_rt_scan_quos_roots(Cquos, nil, Qrefs0)
            end,
            Crefs1 = case (Qrefs =:= nil orelse Qrefs =:= []) of
                true -> Crefs;
                false -> xa_rev_prepend(Qrefs, Crefs)
            end,
            Br = case al_truthy(Njit) of
                true -> al_cons(Bseen, Bacc);
                false -> xa_air_m4b_dedup_refs_loop(Cbclos, Bseen, Bacc)
            end,
            Rr = case al_truthy(Njit) of
                true -> al_cons(Rseen, Racc);
                false -> xa_air_m4b_dedup_refs_loop(Crefs1, Rseen, Racc)
            end,
            xa_air_m4b_unpack_fused_loop(
                RawVec,
                al_wrap((Idx + 1)),
                N,
                al_cons(Pch, ChunksRev),
                Njit,
                al_car(Br),
                al_cdr(Br),
                al_car(Rr),
                al_cdr(Rr),
                Nqs
            )
    end.

%% Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
%% runtime when the program can JIT (using single-pass fast loading when templates exist), else shaken routines plus kept-name set.
xa_air_m4b_select_rt_raw(URefs, Cmod0b, UsesJitP, BcloRefs0, HasQuosP, BcloTbl) ->
    xa_air_m4b_select_rt_raw_indexed(URefs, Cmod0b, UsesJitP, BcloRefs0, HasQuosP, BcloTbl, nil).

%% Use dependency prefixes from the same index used by the linker, falling back to the raw graph for missing records.
%% With a complete index (every shard has its link line and every reached routine a record) a non-sandbox compile
%% selects, orders and filters the runtime from the tables alone (`xa-air-m4b-select-rt-tmpl`).
xa_air_m4b_select_rt_raw_indexed(URefs, Cmod0b, UsesJitP, BcloRefs0, HasQuosP, BcloTbl, Index) ->
    xa_air_m4b_select_rt_raw_prep(
        URefs,
        Cmod0b,
        UsesJitP,
        BcloRefs0,
        HasQuosP,
        BcloTbl,
        Index,
        nil,
        true
    ).

%% Select the runtime using the fused wave's preparation `prep` when available.
xa_air_m4b_select_rt_raw_prep(URefs, Cmod0b, UsesJitP, BcloRefs0, HasQuosP, BcloTbl, Index, Prep, CompactP) ->
    case al_truthy(UsesJitP) of
        true ->
            case al_truthy(xa_air_m4b_tmpl_have_p()) of
                true -> xa_comp_rt_full_fast();
                false -> xa_air_rt_full_raw_and_lbl_map()
            end;
        false ->
            CliMainP = xa_air_m4b_main_export_p(Cmod0b),
            DdP = case xa_air_rt_in_list_p("rt_b_cli_args", URefs) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_rt_in_list_p("rt_clo_cli_args", BcloRefs0)
            end,
            BcloFns = xa_air_m4b_bclo_target_fns(BcloRefs0, BcloTbl, nil),
            InitQ = xa_air_rt_scan_quos_roots(
                xa_cmod_xcmquos(Cmod0b),
                nil,
                case al_null(xa_cmod_xcmbigord(Cmod0b)) of
                    true -> nil;
                    false -> ["rt_cstr_to_num"]
                end
            ),
            QExtra = case (is_list(HasQuosP) andalso HasQuosP =/= []) of
                true -> HasQuosP;
                false -> case (HasQuosP =:= nil orelse HasQuosP =:= []) of
                    true -> nil;
                    false -> [
                        "rt_w2s_qs_prefault",
                        "rt_w2s_qs_pf_kick",
                        "rt_w2p_alloc_vec_nil",
                        "rt_b_cons",
                        "rt_b_map_from_pairs",
                        "rt_f64_box",
                        "rt_cstr_to_num"
                    ]
                end
            end,
            UAll = xa_append_fast(BcloFns, xa_append_fast(InitQ, QExtra)),
            Er0 = case al_truthy(CompactP) of
                true ->
                    Sb = xa_air_m4b_static_rt_roots_compact(DdP),
                    S1 = case al_truthy(CliMainP) of
                        true -> Sb;
                        false -> xa_rev_prepend(xa_air_m4b_generic_cli_roots(), Sb)
                    end,
                    xa_rev_prepend(UAll, S1);
                false ->
                    xa_rev_prepend(
                        QExtra,
                        ["rt_cstr_to_num" | ["rt_f64_box" | al_cons("rt_w2p_alloc_vec_nil", xa_air_m4b_extra_roots_opts(Cmod0b, BcloRefs0, BcloTbl, nil))]]
                    )
            end,
            Roots = case al_truthy(CliMainP) of
                true -> Er0;
                false -> xa_air_m4b_unbacked_jit_roots(URefs, BcloRefs0, Er0, CompactP)
            end,
            DaemonP = xa_air_m4b_daemon_export_p(Cmod0b),
            AllZeroP = case (not al_truthy(CliMainP)) of
                true ->
                    xa_air_m4b_exports_all_zero_p(Cmod0b);
                false -> nil
            end,
            HasReplP = case (not al_truthy(CliMainP)) of
                true ->
                    xa_air_m4b_exports_has_repl_step_p(Cmod0b);
                false -> nil
            end,
            Alts = case al_truthy(CompactP) of
                true -> xa_air_rt_compact_elf_alts_ext(URefs, UAll, Roots, DaemonP, Cmod0b, CliMainP, AllZeroP, HasReplP);
                false -> nil
            end,
            ParP = case xa_air_rt_refs_use_par_p(URefs) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_air_rt_refs_use_par_p(Roots)
            end,
            LinkMode = case al_truthy(CompactP) of
                true -> al_cons(compact, Alts);
                false -> true
            end,
            Fast = case ((Index =:= nil orelse Index =:= []) orelse al_truthy(xa_cmod_sandbox_p(Cmod0b))) of
                true -> nil;
                false -> xa_air_m4b_select_rt_tmpl_alts(Index, URefs, Roots, BcloTbl, Prep, CompactP, Alts, ParP)
            end,
            case (not (Fast =:= nil orelse Fast =:= [])) of
                true -> Fast;
                false ->
                    R1 = xa_air_rt_shaken_raw_from_refs_opts("x86-64", URefs, Roots, LinkMode, Index),
                    V1 = al_nth(4, R1),
                    case (al_truthy(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", V1)) andalso
                        (not al_truthy(xa_sb_has_p("rt_sandbox_worker_main", V1)))) of
                        true ->
                            xa_air_rt_shaken_raw_from_refs_opts(
                                "x86-64",
                                URefs,
                                al_cons("rt_sandbox_worker_main", Roots),
                                LinkMode,
                                Index
                            );
                        false -> R1
                    end
            end
    end.

%% Template-only runtime selection for a static x86-64 compile with explicit compact alias list `alts`.
% local
xa_air_m4b_select_rt_tmpl_alts(Index, URefs, Roots, BcloTbl, Prep, CompactP, Alts, ParP) ->
    Li = xa_air_m4b_tmpl_standalone_link_info_alts(Index, Alts),
    case (Li =:= nil orelse Li =:= []) of
        true -> nil;
        false ->
            Rnames = al_car(Li),
            Recs = al_nth(2, Li),
            Wl0 = case al_truthy(CompactP) of
                true -> xa_rev_prepend(xa_air_rt_compact_core_roots(), xa_rev_prepend(Roots, URefs));
                false ->
                    xa_air_m4b_tmpl_err_roots(
                        Rnames,
                        xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_rev_prepend(Roots, URefs))
                    )
            end,
            Seed = case ((not al_truthy(CompactP)) andalso
                (not (Prep =:= nil orelse Prep =:= [])) andalso
                (not al_null(al_at(Prep, 4))) andalso
                (CompactP =:= al_at(Prep, 7)) andalso
                (not al_truthy(ParP))) of
                true -> al_at(Prep, 4);
                false -> #{}
            end,
            V0 = xa_air_m4b_tmpl_reach(Wl0, Seed, Recs, al_car(al_cdr(Li)), BcloTbl, Index),
            V1 = case ((not (V0 =:= nil orelse V0 =:= [])) andalso
                al_truthy(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", V0)) andalso
                (not al_truthy(xa_sb_has_p("rt_sandbox_worker_main", V0)))) of
                true -> xa_air_m4b_tmpl_reach(["rt_sandbox_worker_main"], V0, Recs, al_car(al_cdr(Li)), BcloTbl, Index);
                false -> V0
            end,
            Kept = case (V1 =:= nil orelse V1 =:= []) of
                true -> nil;
                false -> xa_air_m4b_tmpl_kept(Rnames, V1, Recs, nil)
            end,
            case (xa_list_len(Kept) < 2) of
                true -> nil;
                false -> case (Prep =:= nil orelse Prep =:= []) of
                    true -> [xa_comp_rt_live_data_select(V1), Kept, nil, nil, V1];
                    false -> Live = xa_air_rt_live_data_items(al_at(Prep, 1), V1, nil, nil),
                    [al_car(Live), Kept, nil, nil, V1, [al_cdr(Live)]]
                end
            end
    end.

%% Template-only runtime selection for a static x86-64 compile using the default standalone JIT alias set.
xa_air_m4b_select_rt_tmpl(Index, URefs, Roots, BcloTbl, Prep, CompactP) ->
    xa_air_m4b_select_rt_tmpl_alts(
        Index,
        URefs,
        Roots,
        BcloTbl,
        Prep,
        CompactP,
        case al_truthy(CompactP) of
            true -> xa_air_rt_standalone_jit_alts();
            false -> nil
        end,
        true
    ).

%% M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
%% stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
%% collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms cli-main-p rt-kept).
xa_air_m4b_stage2_rt_from_refs(URefs, Cmod0b, UsesJitP, BcloRefs0, HasQuosP, JitNoteP, CompactP) ->
    xa_air_m4b_stage2_rt_prep_tbl(
        URefs,
        Cmod0b,
        UsesJitP,
        BcloRefs0,
        HasQuosP,
        JitNoteP,
        nil,
        CompactP,
        nil
    ).

%% Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
%% A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
xa_air_m4b_stage2_rt_prep(URefs, Cmod0b, UsesJitP, BcloRefs0, HasQuosP, JitNoteP, Prep, CompactP) ->
    xa_air_m4b_stage2_rt_prep_tbl(
        URefs,
        Cmod0b,
        UsesJitP,
        BcloRefs0,
        HasQuosP,
        JitNoteP,
        Prep,
        CompactP,
        nil
    ).

%% `xa-air-m4b-stage2-rt-prep` reusing a hoisted `bclo-tbl0` and lazily indexing only the needed template variant/pieces.
% local
xa_air_m4b_stage2_rt_prep_tbl(URefs, Cmod0b, UsesJitP, BcloRefs0, HasQuosP, JitNoteP, Prep, CompactP, BcloTbl0) ->
    BcloTbl = case (BcloTbl0 =:= nil orelse BcloTbl0 =:= []) of
        true -> xa_air_rt_bclo_table();
        false -> BcloTbl0
    end,
    Index = case (Prep =:= nil orelse Prep =:= []) of
        true -> xa_comp_tmpl_index_fast(xa_air_m4b_tmpl_texts(), xa_cmod_o2_p(Cmod0b));
        false -> al_at(Prep, 5)
    end,
    Raw = xa_air_m4b_select_rt_raw_prep(
        URefs,
        Cmod0b,
        UsesJitP,
        BcloRefs0,
        HasQuosP,
        BcloTbl,
        Index,
        Prep,
        CompactP
    ),
    RtData = al_nth(0, Raw),
    RtRforms = al_nth(1, Raw),
    RtFnLblMap = al_nth(3, Raw),
    RtKept = case al_truthy(UsesJitP) of
        true -> nil;
        false -> al_nth(4, Raw)
    end,
    CliMainP = case (not al_truthy(UsesJitP)) of true -> xa_air_m4b_main_export_p(Cmod0b); false -> nil end,
    TrampIr = case (al_truthy(CompactP) andalso (not al_truthy(UsesJitP))) of
        true -> xa_air_m4b_trampoline_ir_mask(xa_air_m4b_tramp_mask_from_kept(CliMainP, RtKept, URefs, BcloRefs0));
        false -> xa_air_m4b_trampoline_ir_opts(CliMainP)
    end,
    Sst1a = xa_stream_add_ir(
        TrampIr,
        4194304,
        xa_stream_new(
            case al_truthy(JitNoteP) of
                true -> xa_elf_air_jit_code_off();
                false -> xa_elf_code_off()
            end,
            nil
        )
    ),
    Sst1 = case al_truthy(UsesJitP) of
        true -> xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, Sst1a);
        false ->
            Stubs = xa_air_m4b_nonjit_stubs_ir(RtKept),
            case (Stubs =:= nil orelse Stubs =:= []) of
                true -> Sst1a;
                false -> xa_stream_add_ir(Stubs, 4194304, Sst1a)
            end
    end,
    Rpr = xa_air_par_lower_compile_rt(
        RtRforms,
        "x86-64",
        al_nth(2, Raw),
        case al_truthy(UsesJitP) of
            true -> nil;
            false -> BcloTbl
        end,
        RtData,
        RtFnLblMap,
        nil,
        Cmod0b,
        Sst1,
        Index
    ),
    Cmod0d = al_nth(0, Rpr),
    Sst2a = al_nth(1, Rpr),
    Sst2 = case al_truthy(UsesJitP) of
        true -> Sst2a;
        false ->
            [
                al_car(Sst2a),
                xa_m4b_apply_zero_stub_lbls(xa_air_rt_zero_stub_alts(), al_nth(1, Sst2a)),
                al_nth(2, Sst2a)
            ]
    end,
    BcloRefs = case al_truthy(UsesJitP) of
        true -> maps:keys(BcloTbl);
        false -> case al_pairp(al_nth(5, Raw)) of
            true -> xa_air_m4b_merge_bclos(
                BcloRefs0,
                xa_air_rt_bclo_refs_from_lists(al_nth(2, Rpr), al_car(al_nth(5, Raw)))
            );
            false -> xa_air_m4b_merge_bclos(
                BcloRefs0,
                xa_air_rt_bclo_refs_from_fn_lists(al_nth(2, Rpr), RtData, nil, BcloTbl)
            )
        end
    end,
    JitSyms = case al_truthy(UsesJitP) of
        true ->
            RtData0 = xa_air_m4b_rt_data_opts_tbl(BcloRefs, nil, BcloTbl),
            DefLbls = xa_air_m4b_collect_data_lbls(RtData0, xa_lbl_put("xa_bss_base", true, al_nth(1, Sst2))),
            xa_air_rt_filter_defined_syms(
                xa_air_rt_jit_syms_x64(RtFnLblMap, xa_be_x64_fpx_user_table()),
                DefLbls,
                nil
            );
        false -> nil
    end,
    [Cmod0d, Sst2, BcloRefs, JitSyms, CliMainP, RtKept].

%% Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
xa_air_m4b_par_vhl_chunk(Task) ->
    BaseDid = al_nth(0, Task),
    ChunkDefs = al_nth(1, Task),
    FnSigs = al_nth(2, Task),
    TopFn = al_nth(3, Task),
    PureClo = al_nth(4, Task),
    St0 = xa_air_l_mk_st(FnSigs, #{}, nil, BaseDid),
    St0a = xa_air_l_st_set_opts(St0, PureClo, nil, nil, TopFn),
    Lr = xa_air_l_lower_defs_loop(ChunkDefs, St0a, nil),
    case al_truthy(xa_air_err_p(Lr)) of
        true -> Lr;
        false ->
            Hfuncs = al_car(al_cdr(Lr)),
            ChunkData = al_cdr(al_cdr(Lr)),
            DataKinds = xa_air_h2l_build_data_kinds(ChunkData, #{}),
            Lfuncs = xa_air_par_vhl_list(Hfuncs, DataKinds, nil, nil),
            xa_air_ok(al_cons(Lfuncs, ChunkData))
    end.

%% M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage.
% !caps: (!jit !io !try)
xa_air_m4b_stage1_user(Forms, CapsStr, Shk, Pure, O2) ->
    xa_air_m4b_stage1_user_mt(Forms, CapsStr, Shk, Pure, O2, nil).

%% `xa-air-m4b-stage1-user` for a multi-target object build (`mt-opts` from xa-mt-opts-mk; nil = stock ELF64).
% !caps: (!jit !io !try)
xa_air_m4b_stage1_user_mt(Forms, CapsStr, Shk, Pure, O2, MtOpts) ->
    xa_air_m4b_stage1_user_mt_opts(Forms, CapsStr, Shk, Pure, O2, MtOpts, nil).

%% Prepare lowered user AIR for multi-target callers, checking it against unprivileged rules under sandboxing or a cap grant.
% !caps: (!jit !io !try)
xa_air_m4b_stage1_user_mt_opts(Forms, CapsStr, Shk, Pure, O2, MtOpts, PreemptP) ->
    xa_air_m4b_stage1_user_mt_fpc(Forms, CapsStr, Shk, Pure, O2, MtOpts, PreemptP, nil).

%% `xa-air-m4b-stage1-user-mt-opts` threading an explicit `--fp-contract` override (`"fast"`, `"off"`, or `nil` for CLI fallback).
% !caps: (!jit !io !try)
xa_air_m4b_stage1_user_mt_fpc(Forms, CapsStr, Shk, Pure, O2, MtOpts, PreemptP, FpContract) ->
    Cmod00 = case (MtOpts =:= nil orelse MtOpts =:= []) of
        true ->
            xa_xao_cmod_fp_contract_mode(
                xa_air_prep_cmod_opts(Forms, CapsStr, Shk, nil, Pure, O2, nil, nil, true),
                FpContract
            );
        false ->
            xa_xao_cmod_fp_contract_mode(
                xa_air_prep_cmod_core(
                    Forms,
                    CapsStr,
                    Shk,
                    nil,
                    Pure,
                    O2,
                    nil,
                    nil,
                    true,
                    xa_air_cli_tc_mode(),
                    nil,
                    nil,
                    MtOpts
                ),
                FpContract
            )
    end,
    Cmod0 = case al_truthy(PreemptP) of
        true -> xa_cmod_with_acr_preempt(Cmod00);
        false -> Cmod00
    end,
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    NF0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(Cmod0)) + xa_list_len(xa_cmod_xcmtops(Cmod0)))),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Sb = xa_cmod_sandbox_p(Cmod0),
    VerifyP = case Sb of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_null(xa_cmod_caps(Cmod0)))
    end,
    ParP = ((Sb =:= nil orelse Sb =:= []) andalso
        (VerifyP =:= nil orelse VerifyP =:= []) andalso
        (NF0 >= 160) andalso
        al_null(xa_air_wproof_module_proposals_p(Cmod0))),
    ResPr = case al_truthy(ParP) of
        true ->
            Sr = xa_air_l_scan_cmod(Cmod0, TopFn, nil),
            case al_truthy(xa_air_err_p(Sr)) of
                true -> error(al_cdr(Sr));
                false ->
                    FnSigs = al_nth(0, al_cdr(Sr)),
                    Defs = al_nth(1, al_cdr(Sr)),
                    PureClo = xa_air_l_cmod_pure_clo_p(Cmod0, true),
                    NDefs = xa_list_len(Defs),
                    Nworkers = 8,
                    Qd = al_div(NDefs, Nworkers),
                    Rd = al_mod(NDefs, Nworkers),
                    Tasks = xa_air_split_chunks_loop(
                        Defs,
                        0,
                        Nworkers,
                        Qd,
                        Rd,
                        0,
                        1000000,
                        FnSigs,
                        TopFn,
                        PureClo,
                        nil,
                        nil,
                        nil
                    ),
                    ResVec = pmap_vec(fun xa_air_m4b_par_vhl_chunk/1, Tasks),
                    Mpr = xa_air_merge_lower_chunks(ResVec, 0, nil, nil),
                    Lfuncs = al_car(Mpr),
                    ModData = al_cdr(Mpr),
                    FnLblMap = xa_air_reg_lifted_lams_loop(Lfuncs, FnLblMap0, 0),
                    Cmod0b = xa_air_preintern_data_loop(ModData, xa_air_emit_lam_clos(Lfuncs, FnLblMap, TopFn, Cmod0)),
                    DataMap = xa_air_build_data_map_loop(ModData, #{}),
                    Lmod = xa_air_mk_mod("module", ModData, Lfuncs, ["target-independent"]),
                    [FnLblMap, Cmod0b, DataMap, Lmod]
            end;
        false ->
            Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["module", true, nil]),
            Hmod = case al_truthy(xa_air_err_p(Lr)) of
                true -> error(al_cdr(Lr));
                false -> al_cdr(Lr)
            end,
            ModData_1 = xa_air_mod_data(Hmod),
            DataMap_1 = xa_air_build_data_map_loop(ModData_1, #{}),
            Lmod_1 = xa_air_opt_compile_hmod(nil, Hmod),
            Lfuncs_1 = xa_air_mod_funcs(Lmod_1),
            FnLblMap_1 = xa_air_reg_lifted_lams_loop(Lfuncs_1, FnLblMap0, 0),
            Cmod0b_1 = xa_air_preintern_data_loop(ModData_1, xa_air_emit_lam_clos(Lfuncs_1, FnLblMap_1, TopFn, Cmod0)),
            [FnLblMap_1, Cmod0b_1, DataMap_1, Lmod_1]
    end,
    FnLblMap_2 = al_nth(0, ResPr),
    Cmod0b_2 = al_nth(1, ResPr),
    DataMap_2 = al_nth(2, ResPr),
    Lmod_2 = al_nth(3, ResPr),
    _Verify = case al_truthy(VerifyP) of
        true -> xa_air_m4b_verify_user(Lmod_2);
        false -> true
    end,
    BcloRefs0 = xa_air_rt_collect_bclo_refs(Lmod_2, Cmod0b_2),
    UsesJitP = xa_air_m4b_mod_uses_jit_p(Lmod_2, BcloRefs0),
    [TopFn, FnLblMap_2, Cmod0b_2, DataMap_2, Lmod_2, UsesJitP, BcloRefs0].

%% Abort before emission if user AIR violates the module verifier's unprivileged rules.
xa_air_m4b_verify_user(Lmod) ->
    xa_air_m4b_require_verified(xa_air_verify_mod_opts(Lmod, nil)).

%% Convert a verifier failure into a compiler diagnostic before any user code emission.
xa_air_m4b_require_verified(Res) ->
    case al_truthy(al_car(Res)) of
        true -> true;
        false -> error(xa_air_drv_join_errs(al_nth(1, Res), ""))
    end.

%% Collect exact x86-64 initializer runtime roots required by AIR functions `lfuncs` and module data `mod-data`.
% local
xa_air_m4b_mod_init_roots(Lfuncs, ModData) ->
    xa_air_rt_scan_mod_data_roots(
        ModData,
        true,
        case al_truthy(xa_air_rt_scan_fns_immf_p(Lfuncs)) of
            true -> ["rt_b_f64"];
            false -> nil
        end
    ).

%% Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` using a pre-built `bclo-tbl`.
% local
xa_air_m4b_rt_data_for_live_tbl(BcloRefs, JitSyms, UsesJitP, Sst, Udata, BcloTbl) ->
    Live = case al_truthy(UsesJitP) of
        true -> nil;
        false -> xa_air_m4b_collect_udata_lbls(Udata, xa_air_m4b_collect_codeacc_lbls(al_nth(2, Sst), #{}))
    end,
    xa_air_m4b_rt_data_shaken_tbl(BcloRefs, JitSyms, Live, BcloTbl).

%% Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` (full layout for JIT hosts).
% local
xa_air_m4b_rt_data_for_live(BcloRefs, JitSyms, UsesJitP, Sst, Udata) ->
    xa_air_m4b_rt_data_for_live_tbl(BcloRefs, JitSyms, UsesJitP, Sst, Udata, nil).

%% M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note) reusing a hoisted `bclo-tbl`.
% local
xa_air_m4b_stage2_rt_opts_tbl(Lmod, Cmod0b, UsesJitP, BcloRefs0, JitNoteP, BcloTbl) ->
    Lfuncs = case (al_truthy(UsesJitP) orelse (Lmod =:= nil orelse Lmod =:= [])) of
        true -> nil;
        false -> xa_air_mod_funcs(Lmod)
    end,
    URefs = case (Lfuncs =:= nil orelse Lfuncs =:= []) of
        true -> nil;
        false -> xa_air_rt_shake_scan_mod_fns(Lfuncs, nil)
    end,
    QRoots = case (al_truthy(UsesJitP) orelse (Lmod =:= nil orelse Lmod =:= [])) of
        true -> nil;
        false -> xa_air_m4b_mod_init_roots(Lfuncs, xa_air_mod_data(Lmod))
    end,
    xa_air_m4b_stage2_rt_prep_tbl(
        URefs,
        Cmod0b,
        UsesJitP,
        BcloRefs0,
        QRoots,
        JitNoteP,
        nil,
        true,
        BcloTbl
    ).

%% M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
%% compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
xa_air_m4b_stage2_rt_opts(Lmod, Cmod0b, UsesJitP, BcloRefs0, JitNoteP) ->
    xa_air_m4b_stage2_rt_opts_tbl(Lmod, Cmod0b, UsesJitP, BcloRefs0, JitNoteP, nil).

%% True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
%% so it carries the `M4B_X64_JIT_V01` ELF note that `alien --jit-aln` requires.
%% Get the named export's membership without rebuilding the full ordered exports list.
xa_air_m4b_jit_note_p(UsesJitP, Cmod) ->
    case al_truthy(UsesJitP) of
        true ->
            case al_truthy(xa_sb_has_p("xa-jit-compile", xa_cmod_xcmfuns(Cmod))) of
                true ->
                    case al_truthy(xa_str_in_list_p("xa-jit-compile", xa_cmod_xcmfunord(Cmod))) of
                        true ->
                            begin
                                Exports = xa_cmod_xcmexports(Cmod),
                                case (Exports =:= nil orelse Exports =:= []) of
                                    true -> al_null(xa_sb_get_val("xa-jit-compile", xa_cmod_xcmlocals(Cmod)));
                                    false -> xa_str_in_list_p("xa-jit-compile", Exports)
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`.
xa_air_m4b_stage3_compile(Lfuncs, FnLblMap, DataMap, Cmod0d, TopFn, Sst2) ->
    FSp = xa_air_split_top_fn(Lfuncs, TopFn, xa_cmod_xcmfuns(Cmod0d), nil, nil),
    Fpr = xa_air_par_compile_fns(al_car(FSp), nil, FnLblMap, DataMap, Cmod0d, nil, Sst2),
    Cmod1 = xa_cmod_upd(al_car(Fpr), ':code', nil),
    Sst3 = al_cdr(Fpr),
    Tpr = xa_air_compile_top_irs(al_cdr(FSp), FnLblMap, DataMap, Cmod1, nil, nil),
    Ipr = xa_air_m4b_compile_init_program(al_car(Tpr), TopFn, Sst3),
    Modf = al_car(Ipr),
    Sstf = xa_air_stream_irs(al_cdr(Tpr), al_cdr(Ipr)),
    al_cons(Modf, Sstf).

%% Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
%% `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
%% It first tries the overlapped pipeline (`xa-air-m4b-overlap-elf`). If that raises anything, the canonical sequential
%% pipeline runs instead, outside the trap, so every error (and which error wins) is exactly the canonical one.
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf_full_prof(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn) ->
    Hd = xa_air_prep_cmod_head(
        Forms,
        CapsStr,
        Shk,
        Prof,
        Pure,
        O2,
        Contracts,
        TraceFn,
        true,
        xa_air_cli_tc_mode(),
        nil,
        nil,
        nil
    ),
    xa_air_m4b_elf_from_prep(al_at(Hd, 0), al_at(Hd, 1), O2, Prof).

%% Verified builds materialize a whole user module and never retry with the unchecked fused pipeline.
% !caps: (!jit !io !try)
xa_air_m4b_elf_from_prep(Mod1c, Mres0, O2, Prof) ->
    Mod = xa_xao_cmod_fp_contract(Mod1c),
    case al_truthy(xa_cli_verify_ir_p()) of
        true -> xa_air_m4b_verified_cmod_elf(xa_air_prep_cmod_canon_tail(Mod, Mres0, O2), Prof);
        false ->
            R = al_try(fun() -> xa_air_m4b_overlap_elf(Mod, Mres0, O2, Prof) end),
            case (al_at(R, 0) =:= ok) of
                true -> al_at(R, 1);
                false -> xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_canon_tail(Mod, Mres0, O2), Prof)
            end
    end.

%% Checked twin of `xa-compile-air-m4b-cmod-elf-chk`: the same `-O2` or `-O1` plan and optimization decisions, then one
%% sequential finish that verifies the optimized user AIR and every function's backend IR before emission.
% !caps: (!jit !try)
xa_air_m4b_verified_cmod_elf(Cmod, Prof) ->
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod), 0),
    O2 = xa_cmod_o2_p(Cmod),
    NoInl = xa_air_m4b_no_inline_p(Cmod, Prof),
    CanOpt = ((not al_truthy(xa_cmod_sandbox_p(Cmod))) andalso (NoInl =:= nil orelse NoInl =:= [])),
    InlineP = case al_truthy(O2) of true -> CanOpt; false -> nil end,
    O1OptP = case (not al_truthy(O2)) of
        true ->
            case al_truthy(CanOpt) of
                true ->
                    ((al_wrap((xa_list_len(xa_cmod_xcmfunord(Cmod)) + xa_list_len(xa_cmod_xcmtops(Cmod)))) =< 4096) andalso
                        (not al_truthy(xa_air_m4b_pre_jit_p(Cmod))));
                false -> nil
            end;
        false -> nil
    end,
    Plan = case al_truthy(InlineP) of
        true -> xa_air_m4b_inline_plan(Cmod);
        false -> case al_truthy(O1OptP) of
            true -> xa_air_m4b_o1_inline_plan(Cmod);
            false -> #{}
        end
    end,
    case (al_truthy(InlineP) andalso (al_len(Plan) > 0)) of
        true -> Pk = xa_air_m4b_o2_inline_pick(Cmod, Plan, TopFn),
        xa_air_m4b_finish_hmod_ir(
            al_nth(0, Pk),
            TopFn,
            nil,
            nil,
            true,
            xa_air_mk_mod("module", al_nth(2, Pk), al_nth(1, Pk), ["target-independent"]),
            true
        );
        false -> case (al_truthy(O1OptP) andalso ((al_len(Plan) > 0) orelse al_truthy(xa_air_m4b_o1_has_rmv_p(Cmod)))) of
            true -> Pk_1 = xa_air_m4b_o1_opt_pick(Cmod, Plan, TopFn),
            xa_air_m4b_finish_hmod_ir(
                al_nth(0, Pk_1),
                TopFn,
                nil,
                nil,
                true,
                xa_air_mk_mod("module", al_nth(2, Pk_1), al_nth(1, Pk_1), ["target-independent"]),
                true
            );
            false -> Lr = xa_air_l_lower_mod_cmod_opts(Cmod, TopFn, ["module", true, nil]),
            Hmod = case al_truthy(xa_air_err_p(Lr)) of
                true -> error(al_cdr(Lr));
                false -> al_cdr(Lr)
            end,
            xa_air_m4b_finish_hmod_ir(Cmod, TopFn, Prof, InlineP, NoInl, Hmod, true)
        end
    end.

%% Overlapped back half of `xa-compile-air-m4b-elf-full-prof`: the pure validating type check (the `-O2` declared-type
%% precheck when it applies, else the final pass's generic checker) is deferred into the parallel codegen wave as one
%% more task. Every path runs a pending check before returning, and deferring changes no module, so a returned ELF is
%% byte-identical to the canonical one; on any raise the caller falls back to the canonical pipeline.
% !caps: (!jit !try)
xa_air_m4b_overlap_elf(Mod1c, Mres0, O2, Prof) ->
    Chk0 = case (al_truthy(O2) andalso al_truthy(xa_o2_precheck_applies_p(Mod1c))) of
        true -> [o2pre, Mod1c, Mres0];
        false -> nil
    end,
    Tl = xa_air_prep_cmod_tail(
        Mod1c,
        Mres0,
        O2,
        (not (Chk0 =:= nil orelse Chk0 =:= [])),
        (Chk0 =:= nil orelse Chk0 =:= [])
    ),
    Chk = case (Chk0 =:= nil orelse Chk0 =:= []) of
        true -> al_cdr(Tl);
        false -> Chk0
    end,
    xa_compile_air_m4b_cmod_elf_chk(al_car(Tl), Prof, Chk).

%% Test whether a lowercased symbol name is one of the four JIT/sandbox builtins requiring the full runtime.
xa_air_m4b_jit_bi_name_p(Nm) ->
    ((Nm =:= "xa-jit-call") orelse
        (Nm =:= "xa-jit-sandbox") orelse
        (Nm =:= "xa-jit-sandbox-stats") orelse
        (Nm =:= "xa-jit-sandbox-isolated")).

%% Check whether any symbol inside an S-expression binder/pattern tree matches a JIT builtin name.
xa_air_m4b_sexp_has_jit_bi_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> case al_truthy(xa_air_m4b_jit_bi_name_p(al_str(X))) of
                    true -> true;
                    false -> xa_air_m4b_sexp_has_jit_bi_p(Rem)
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_air_m4b_sexp_has_jit_bi_p([al_car(X) | al_cons(al_cdr(X), Rem)]);
                    false -> xa_air_m4b_sexp_has_jit_bi_p(Rem)
                end
            end
    end.

%% Push each element of a proper or dotted expression list onto the scan worklist `stk`.
xa_air_m4b_push_elems(Xs, Stk) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xa_air_m4b_push_elems(al_cdr(Xs), al_cons(al_car(Xs), Stk));
        false -> Stk
    end.

%% Check whether any binder LHS in a `let`/`let*`/`par-let` binding list shadows a JIT builtin name, pushing RHS expressions onto `stk`.
xa_air_m4b_scan_let_bnds(Bnds, Stk) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> al_cons(nil, Stk);
        false -> case al_pairp(al_car(Bnds)) of
            true -> B = al_car(Bnds),
            case al_truthy(xa_air_m4b_sexp_has_jit_bi_p([al_car(B)])) of
                true -> [true];
                false -> xa_air_m4b_scan_let_bnds(al_cdr(Bnds), xa_air_m4b_push_elems(al_cdr(B), Stk))
            end;
            false -> xa_air_m4b_scan_let_bnds(al_cdr(Bnds), Stk)
        end
    end.

%% Check whether any `match` arm pattern shadows a JIT builtin name, pushing arm body expressions onto `stk`.
xa_air_m4b_scan_match_arms(Arms, Stk) ->
    case al_null((is_list(Arms) andalso Arms =/= [])) of
        true -> al_cons(nil, Stk);
        false -> case al_pairp(al_car(Arms)) of
            true -> Arm = al_car(Arms),
            case al_truthy(xa_air_m4b_sexp_has_jit_bi_p([al_car(Arm)])) of
                true -> [true];
                false -> xa_air_m4b_scan_match_arms(al_cdr(Arms), xa_air_m4b_push_elems(al_cdr(Arm), Stk))
            end;
            false -> xa_air_m4b_scan_match_arms(al_cdr(Arms), Stk)
        end
    end.

%% Push test and body expressions of every `cond` clause onto `stk` without treating clauses as call forms.
xa_air_m4b_push_cond_cls(Cls, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false -> case al_pairp(al_car(Cls)) of
            true -> xa_air_m4b_push_cond_cls(al_cdr(Cls), xa_air_m4b_push_elems(al_car(Cls), Stk));
            false -> xa_air_m4b_push_cond_cls(al_cdr(Cls), Stk)
        end
    end.

%% Push body expressions of every `case` clause onto `stk`, skipping quoted datum key heads.
xa_air_m4b_push_case_cls(Cls, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false -> case al_pairp(al_car(Cls)) of
            true -> xa_air_m4b_push_case_cls(al_cdr(Cls), xa_air_m4b_push_elems(al_cdr(al_car(Cls)), Stk));
            false -> xa_air_m4b_push_case_cls(al_cdr(Cls), Stk)
        end
    end.

%% Scan an unquoted expression worklist for unshadowed `(xa-jit-call ...)` / `(xa-jit-sandbox* ...)` calls.
xa_air_m4b_expr_jit_scan(Stk, Found) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Found;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(X) andalso X =/= [])) of
                true -> xa_air_m4b_expr_jit_scan(Rem, Found);
                false ->
                    Hd = al_car(X),
                    Tl = al_cdr(X),
                    case (not is_atom(Hd)) of
                        true -> xa_air_m4b_expr_jit_scan(al_cons(Hd, xa_air_m4b_push_elems(Tl, Rem)), Found);
                        false -> case (Hd =:= quote) of
                            true -> xa_air_m4b_expr_jit_scan(Rem, Found);
                            false -> case (((Hd =:= 'let') orelse (Hd =:= 'let*') orelse (Hd =:= 'par-let')) andalso
                                (is_list(Tl) andalso Tl =/= [])) of
                                true -> Br = xa_air_m4b_scan_let_bnds(al_car(Tl), xa_air_m4b_push_elems(al_cdr(Tl), Rem)),
                                case al_truthy(al_car(Br)) of
                                    true -> nil;
                                    false -> xa_air_m4b_expr_jit_scan(al_cdr(Br), Found)
                                end;
                                false -> case (((Hd =:= lambda) orelse (Hd =:= 'mv-let') orelse (Hd =:= bind)) andalso
                                    (is_list(Tl) andalso Tl =/= [])) of
                                    true -> case al_truthy(xa_air_m4b_sexp_has_jit_bi_p([al_car(Tl)])) of
                                        true -> nil;
                                        false -> xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(al_cdr(Tl), Rem), Found)
                                    end;
                                    false -> case ((Hd =:= match) andalso (is_list(Tl) andalso Tl =/= [])) of
                                        true -> Mr = xa_air_m4b_scan_match_arms(al_cdr(Tl), al_cons(al_car(Tl), Rem)),
                                        case al_truthy(al_car(Mr)) of
                                            true -> nil;
                                            false -> xa_air_m4b_expr_jit_scan(al_cdr(Mr), Found)
                                        end;
                                        false -> case (Hd =:= 'cond') of
                                            true -> xa_air_m4b_expr_jit_scan(xa_air_m4b_push_cond_cls(Tl, Rem), Found);
                                            false -> case ((Hd =:= 'case') andalso (is_list(Tl) andalso Tl =/= [])) of
                                                true -> xa_air_m4b_expr_jit_scan(xa_air_m4b_push_case_cls(al_cdr(Tl), al_cons(al_car(Tl), Rem)), Found);
                                                false -> Hn = al_str(Hd),
                                                case (Hn =:= "__xa_vec_lit") of
                                                    true -> xa_air_m4b_expr_jit_scan(Rem, Found);
                                                    false -> case ((not (Hn =:= "xa-jit-call")) andalso al_truthy(xa_air_m4b_jit_bi_name_p(Hn))) of
                                                        true -> xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(Tl, Rem), true);
                                                        false -> xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(Tl, Rem), Found)
                                                    end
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

%% Scan reachable module functions for any unshadowed call to a JIT builtin so full RT linking can overlap user codegen.
xa_air_m4b_defuns_jit_call_p(Names, Funs) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            Frec = al_cdr(xa_sb_get(al_car(Names), Funs)),
            Pnames = xa_param_names_list(al_nth(2, Frec), nil),
            case ((not al_truthy(xa_air_m4b_sexp_has_jit_bi_p(Pnames))) andalso
                al_truthy(xa_air_m4b_expr_jit_scan(al_nth(3, Frec), nil))) of
                true -> true;
                false -> xa_air_m4b_defuns_jit_call_p(al_cdr(Names), Funs)
            end
    end.

%% Conservative zero-false-positive pre-JIT check on `cmod0`: true if a JIT host entrypoint is defined or an unshadowed JIT builtin call exists.
xa_air_m4b_pre_jit_p(Cmod0) ->
    Funs0 = xa_cmod_xcmfuns(Cmod0),
    case ((not al_null(xa_sb_get("xa-jit-compile", Funs0))) orelse
        (not al_null(xa_sb_get("xa-jit-compile-sandbox", Funs0))) orelse
        (not al_null(xa_sb_get("xa_jit_compile", Funs0))) orelse
        (not al_null(xa_sb_get("xa_jit_compile_sandbox", Funs0)))) of
        true -> true;
        false -> case ((not al_null(xa_sb_get("xa-jit-call", Funs0))) orelse
            (not al_null(xa_sb_get("xa-jit-sandbox", Funs0))) orelse
            (not al_null(xa_sb_get("xa-jit-sandbox-stats", Funs0))) orelse
            (not al_null(xa_sb_get("xa-jit-sandbox-isolated", Funs0)))) of
            true -> nil;
            false -> case al_truthy(xa_air_m4b_expr_jit_scan(xa_cmod_xcmtops(Cmod0), nil)) of
                true -> true;
                false -> xa_air_m4b_defuns_jit_call_p(xa_cmod_xcmfunord(Cmod0), Funs0)
            end
        end
    end.

%% Check whether an AIR operand list contains an `imm-sym` referencing any JIT/sandbox runtime routine or closure.
xa_air_m4b_ops_jit_p(Ops) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> nil;
        false ->
            O = al_car(Ops),
            case ((is_list(O) andalso O =/= []) andalso
                (al_car(O) =:= 'imm-sym') andalso
                al_truthy(xa_air_m4b_full_runtime_ref_p(al_str(al_nth(1, O))))) of
                true -> true;
                false -> xa_air_m4b_ops_jit_p(al_cdr(Ops))
            end
    end.

%% Check whether any instruction in a block instruction vector references a JIT runtime symbol.
xa_air_m4b_insts_jit_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_m4b_ops_jit_p(xa_air_inst_args(al_at(Insts, I)))) of
            true -> true;
            false -> xa_air_m4b_insts_jit_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% Check whether any block of a lowered AIR function references a JIT runtime symbol.
xa_air_m4b_blks_jit_p(Blks, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            B = al_at(Blks, I),
            Ins = xa_air_blk_insts(B),
            case (al_truthy(xa_air_m4b_insts_jit_p(Ins, 0, al_len(Ins))) orelse
                al_truthy(xa_air_m4b_ops_jit_p(xa_air_term_args(xa_air_blk_term(B))))) of
                true -> true;
                false -> xa_air_m4b_blks_jit_p(Blks, al_wrap((I + 1)), N)
            end
    end.

%% Exact JIT-requirement check over already-lowered AIR-H functions (exits on first JIT reference).
xa_air_m4b_hfuncs_jit_p(Fns) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> nil;
        false ->
            Fn = al_car(Fns),
            Blks = xa_air_fn_blocks(Fn),
            case (al_truthy(xa_air_rt_jit_fn_name_p(xa_air_fn_name(Fn))) orelse
                al_truthy(xa_air_m4b_blks_jit_p(Blks, 0, al_len(Blks)))) of
                true -> true;
                false -> xa_air_m4b_hfuncs_jit_p(al_cdr(Fns))
            end
    end.

%% Parallel fused worker compiling a slice of already-lowered AIR-H functions (H-opt -> H2L -> L-opt -> BE -> stream).
xa_air_m4b_par_fused_hfunc_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkHfuncs = al_nth(1, Task),
    Cmodw = al_nth(2, Task),
    DataKinds = al_nth(3, Task),
    FlmIn = al_nth(4, Task),
    FnLblMap = case ((not (FlmIn =:= nil orelse FlmIn =:= [])) andalso maps:is_key('xa-fpx-preconditions', FlmIn)) of
        true -> FlmIn;
        false -> xa_be_x64_fpx_label_map(FlmIn)
    end,
    DataMap = al_nth(5, Task),
    TopFn = al_nth(6, Task),
    Wopts = al_nth(7, Task),
    InitJitP = al_nth(0, Wopts),
    Prof = al_nth(1, Wopts),
    Wt2 = al_cdr(al_cdr(Wopts)),
    HoistBclo = case (is_list(Wt2) andalso Wt2 =/= []) of
        true -> al_car(Wt2);
        false -> nil
    end,
    HoistTgt = case ((is_list(Wt2) andalso Wt2 =/= []) andalso al_pairp(al_cdr(Wt2))) of
        true -> al_car(al_cdr(Wt2));
        false -> nil
    end,
    KdCtx = case ((is_list(Wt2) andalso Wt2 =/= []) andalso
        al_pairp(al_cdr(Wt2)) andalso
        al_pairp(al_cdr(al_cdr(Wt2)))) of
        true -> al_car(al_cdr(al_cdr(Wt2)));
        false -> nil
    end,
    Wt5 = case ((is_list(Wt2) andalso Wt2 =/= []) andalso
        al_pairp(al_cdr(Wt2)) andalso
        al_pairp(al_cdr(al_cdr(Wt2)))) of
        true -> al_cdr(al_cdr(al_cdr(Wt2)));
        false -> nil
    end,
    PtwFacts = case (is_list(Wt5) andalso Wt5 =/= []) of
        true -> al_car(Wt5);
        false -> nil
    end,
    M0 = xa_cmod_upd(
        Cmodw,
        ':code',
        nil,
        ':cold',
        nil,
        ':id',
        BaseId,
        ':lams',
        nil,
        ':symord',
        nil,
        ':strord',
        nil,
        ':bigord',
        nil,
        ':quos',
        nil,
        ':data',
        nil,
        ':dbg',
        xa_dws_dbg_worker(xa_cmod_xcmdbg(Cmodw), BaseId)
    ),
    BcloTbl = case al_truthy(InitJitP) of
        true -> #{};
        false -> case (not (HoistBclo =:= nil orelse HoistBclo =:= [])) of
            true -> HoistBclo;
            false -> xa_air_rt_bclo_table()
        end
    end,
    Target = case (HoistTgt =:= nil orelse HoistTgt =:= []) of
        true -> xa_air_ra_target_x64();
        false -> HoistTgt
    end,
    Pctx = case (Prof =:= nil orelse Prof =:= []) of
        true -> nil;
        false -> al_cons(xa_cmod_xcmfuns(M0), TopFn)
    end,
    Res = xa_air_m4b_par_fused_chunk_loop_ex(
        ChunkHfuncs,
        DataKinds,
        FnLblMap,
        DataMap,
        BcloTbl,
        M0,
        xa_stream_new(0, nil),
        nil,
        Target,
        InitJitP,
        #{},
        nil,
        #{},
        nil,
        Pctx,
        KdCtx,
        PtwFacts
    ),
    Mf = al_nth(0, Res),
    Csst = al_nth(1, Res),
    Sdefs = al_nth(2, Res),
    Jit0 = al_nth(3, Res),
    Bseen0 = al_nth(4, Res),
    Bacc0 = al_nth(5, Res),
    RtRefs = al_nth(6, Res),
    Mfd = xa_cmod_xcmdata(Mf),
    Mfq = xa_cmod_xcmquos(Mf),
    B2 = case (al_truthy(Jit0) orelse (Mfd =:= nil orelse Mfd =:= [])) of
        true -> al_cons(Bseen0, Bacc0);
        false -> xa_air_rt_scan_sexp_bclos(Mfd, BcloTbl, Bseen0, Bacc0)
    end,
    B3 = case (al_truthy(Jit0) orelse (Mfq =:= nil orelse Mfq =:= [])) of
        true -> B2;
        false -> xa_air_rt_scan_sexp_bclos(Mfq, BcloTbl, al_car(B2), al_cdr(B2))
    end,
    Bclos = case al_truthy(Jit0) of
        true -> nil;
        false -> lists:reverse(al_cdr(B3))
    end,
    JitF = case Jit0 of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_m4b_any_full_runtime_ref_p(Bclos)
    end,
    Cpos0 = al_car(Csst),
    Cpad = xa_align16_pad(Cpos0),
    Cpos = al_wrap((Cpos0 + Cpad)),
    Cacc = xa_push_nops(Cpad, al_nth(2, Csst)),
    Packed = xa_par_pack_cacc(Cacc, 0, nil, nil),
    Pchunk = [
        Cpos,
        al_nth(0, Packed),
        al_nth(1, Packed),
        al_nth(2, Packed),
        Sdefs,
        xa_cmod_xcmcold(Mf),
        xa_cmod_xcmsymord(Mf),
        xa_cmod_xcmstrord(Mf),
        xa_cmod_xcmbigord(Mf),
        Mfq,
        Mfd,
        xa_cmod_xcmdbg(Mf)
    ],
    [
        Pchunk,
        JitF,
        Bclos,
        case al_truthy(JitF) of
            true -> nil;
            false -> RtRefs
        end
    ].

%% Single-worker full-JIT RT compiler running inside the unified `pmap-vec` wave: loads raw RT forms, pre-interns
%% RT data, parses the template table, links all routines (with live fallback), packs bytes, and builds JIT sym candidates.
xa_comp_rt_par_full_worker(Task) ->
    BaseId = al_nth(0, Task),
    Mod1b = al_nth(1, Task),
    RtFast = xa_comp_rt_full_fast(),
    RtData = al_nth(0, RtFast),
    RtRforms = al_nth(1, RtFast),
    RtFnLblMap = al_nth(3, RtFast),
    M0a = xa_cmod_upd(
        Mod1b,
        ':code',
        nil,
        ':cold',
        nil,
        ':id',
        BaseId,
        ':lams',
        nil,
        ':symord',
        nil,
        ':strord',
        nil,
        ':bigord',
        nil,
        ':quos',
        nil,
        ':data',
        nil
    ),
    M0 = xa_air_preintern_data_loop(RtData, M0a),
    Tmpl = xa_comp_tmpl_index(xa_air_m4b_tmpl_texts()),
    Starts = xa_comp_rt_tmpl_starts(RtRforms, Tmpl, M0, nil),
    Res = case (not (Starts =:= nil orelse Starts =:= [])) of
        true -> xa_comp_rt_tmpl_chunk_loop(Starts, xa_cmod_xcmid(M0), M0, 0, nil, nil, nil, nil, Tmpl);
        false ->
            FullForms = xa_air_rt_full_merged_forms(),
            Sigs = xa_air_rt_scan_mod_sigs(FullForms, xa_air_rt_default_sigs()),
            FullLblMap = xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(FullForms, #{})),
            RtDm = xa_be_x64_build_data_map_loop(RtData, #{}),
            Target = xa_air_ra_target_x64(),
            xa_air_par_rt_lower_compile_loop(
                RtRforms,
                "x86-64",
                Sigs,
                nil,
                FullLblMap,
                RtDm,
                M0,
                xa_stream_new(0, nil),
                nil,
                Target,
                nil,
                Tmpl
            )
    end,
    Mf = al_nth(0, Res),
    Csst = al_nth(1, Res),
    Cpos0 = al_car(Csst),
    Cpad = xa_align16_pad(Cpos0),
    Cpos = al_wrap((Cpos0 + Cpad)),
    Cacc = xa_push_nops(Cpad, al_nth(2, Csst)),
    Packed = xa_par_pack_cacc(Cacc, 0, nil, nil),
    [
        Cpos,
        al_nth(0, Packed),
        al_nth(1, Packed),
        al_nth(2, Packed),
        al_nth(2, Res),
        xa_cmod_xcmcold(Mf),
        xa_cmod_xcmsymord(Mf),
        xa_cmod_xcmstrord(Mf),
        xa_cmod_xcmbigord(Mf),
        xa_cmod_xcmquos(Mf),
        xa_cmod_xcmdata(Mf),
        xa_air_rt_jit_syms_x64(RtFnLblMap, xa_be_x64_fpx_user_table())
    ].

%% Unified single-wave worker dispatching user def chunks, user AIR-H chunks, the full RT worker, and a deferred
%% frontend type check (`tychk`, see `xa-air-run-deferred-chk`) in one `pmap-vec`.
xa_air_m4b_unified_worker(Task) ->
    Tag = al_car(Task),
    case (Tag =:= tychk) of
        true -> xa_air_run_deferred_chk(al_cdr(Task));
        false -> case (Tag =:= 'rt-full') of
            true -> xa_comp_rt_par_full_worker(al_cdr(Task));
            false -> case (Tag =:= rt) of
                true -> xa_comp_rt_par_tmpl_chunk(al_cdr(Task));
                false -> case (Tag =:= hfn) of
                    true -> al_car(xa_air_m4b_par_fused_hfunc_chunk(al_cdr(Task)));
                    false -> al_car(xa_air_m4b_par_fused_chunk(al_cdr(Task)))
                end
            end
        end
    end.

%% Pack LPT def chunks into a list of `xa-air-m4b-par-fused-chunk` tasks (tagged with `tag` when non-nil).
xa_air_m4b_mk_def_tasks(Chunks, K, Id0, Cmodw, FnSigs, FnLblMap0, TopFn, Wopts, Tag, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Raw = [
                K,
                (Id0 + ((K + 1) * 10000000)),
                ((K + 1) * 1000000),
                al_car(Chunks),
                Cmodw,
                FnSigs,
                FnLblMap0,
                TopFn,
                Wopts
            ],
            Item = case (Tag =:= nil orelse Tag =:= []) of
                true -> Raw;
                false -> al_cons(Tag, Raw)
            end,
            xa_air_m4b_mk_def_tasks(
                al_cdr(Chunks),
                al_wrap((K + 1)),
                Id0,
                Cmodw,
                FnSigs,
                FnLblMap0,
                TopFn,
                Wopts,
                Tag,
                al_cons(Item, Acc)
            )
    end.

%% Pack LPT AIR-H function chunks into a list of `xa-air-m4b-par-fused-hfunc-chunk` tasks (tagged with `tag` when non-nil).
xa_air_m4b_mk_hfn_tasks(Chunks, K, Id0, Cmodw, DataKinds, FnLblMap, DataMap, TopFn, Wopts, Tag, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Raw = [(Id0 + ((K + 1) * 10000000)), al_car(Chunks), Cmodw, DataKinds, FnLblMap, DataMap, TopFn, Wopts],
            Item = case (Tag =:= nil orelse Tag =:= []) of
                true -> Raw;
                false -> al_cons(Tag, Raw)
            end,
            xa_air_m4b_mk_hfn_tasks(
                al_cdr(Chunks),
                al_wrap((K + 1)),
                Id0,
                Cmodw,
                DataKinds,
                FnLblMap,
                DataMap,
                TopFn,
                Wopts,
                Tag,
                al_cons(Item, Acc)
            )
    end.

%% `pmap-vec` worker for a non-JIT fused wave: `(tychk . chk)` runs a deferred type check, `(rtprep . task)` the runtime
%% preparation (`xa-air-m4b-rt-prep`), and `(hfn . task)` and `(def . task)` return the complete fused AIR-H / def chunk
%% results.
xa_air_m4b_chk_wave_worker(Task) ->
    Tag = al_car(Task),
    case (Tag =:= tychk) of
        true -> xa_air_run_deferred_chk(al_cdr(Task));
        false -> case (Tag =:= rtprep) of
            true -> xa_air_m4b_rt_prep(al_cdr(Task));
            false -> case (Tag =:= hfn) of
                true -> xa_air_m4b_par_fused_hfunc_chunk(al_cdr(Task));
                false -> xa_air_m4b_par_fused_chunk(al_cdr(Task))
            end
        end
    end.

%% Runtime work a shaken static M4b compile needs from no user runtime reference, run as one more task of the fused user
%% wave (a worker that finished its chunks takes it while the slowest chunk finishes) instead of on the critical path
%% after the wave: the trampoline stream at the static code offset, the parsed non-PAL portable data records with their
%% builtin closures, the builtin closures of a module's data and quotes and of AIR data, the template index and the
%% template reachability closure of the roots every static ELF keeps (nil without complete templates). Transferring
%% them back costs the main thread far less than building them. `task` is (cmodp-or-nil ir-data-or-nil cli-main-p o2-p).
%% Returns #(trampoline-sst data-items cmod-bclos data-bclos visited index cli-main-p compact-p).
xa_air_m4b_rt_prep(Task) ->
    xa_air_m4b_rt_prep_index(Task, xa_comp_tmpl_index(xa_air_m4b_tmpl_texts())).

%% `xa-air-m4b-rt-prep` over a given template index (the template generator checks freshly built tables with it).
xa_air_m4b_rt_prep_index(Task, Index) ->
    Cmodp = al_nth(0, Task),
    Md = al_nth(1, Task),
    CliMainP = al_nth(2, Task),
    BcloTbl = xa_air_rt_bclo_table(),
    Pal = xa_air_rt_pal_data(),
    CompactP = true,
    PrepAlts = al_cons(al_cons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"), xa_air_rt_standalone_jit_alts()),
    Li = xa_air_m4b_tmpl_standalone_link_info_alts(Index, PrepAlts),
    al_vec([
        xa_stream_add_ir(
            xa_air_m4b_trampoline_ir_opts(CliMainP),
            4194304,
            xa_stream_new(xa_elf_code_off(), nil)
        ),
        xa_air_rt_static_data_items(
            xa_air_rt_full_data_forms_pal(Pal),
            xa_air_m4b_static_pal_labels(Pal),
            BcloTbl,
            nil
        ),
        case (Cmodp =:= nil orelse Cmodp =:= []) of
            true -> nil;
            false -> xa_air_rt_collect_bclo_refs(nil, Cmodp)
        end,
        case (Md =:= nil orelse Md =:= []) of
            true -> nil;
            false -> lists:reverse(al_cdr(xa_air_rt_scan_sexp_bclos(Md, BcloTbl, #{}, nil)))
        end,
        case (Li =:= nil orelse Li =:= []) of
            true -> nil;
            false ->
                xa_air_m4b_tmpl_reach(
                    xa_air_m4b_tmpl_err_roots(
                        al_car(Li),
                        xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_air_m4b_static_rt_roots())
                    ),
                    #{},
                    al_nth(2, Li),
                    al_car(al_cdr(Li)),
                    BcloTbl,
                    Index
                )
        end,
        Index,
        CliMainP,
        CompactP
    ]).

%% The PAL-only data labels a static x86-64 ELF drops unconditionally (keeping `rt_d_ffi_*` gated by `rt_ffi_trap_msg`).
xa_air_m4b_static_pal_labels(Pal) ->
    case al_truthy(xa_air_rt_static_target_p("x86-64")) of
        true -> xa_air_rt_pal_nonffi_label_set(Pal, #{});
        false -> #{}
    end.

%% Collect `v[i..k)` into a fresh vector, walking `k` down (used to drop the deferred-check slot from wave results).
xa_air_vec_from_loop(V, I, K, Acc) ->
    case (K =< I) of
        true -> xa_air_list_to_vec(Acc);
        false -> xa_air_vec_from_loop(V, I, al_wrap((K - 1)), al_cons(al_at(V, al_wrap((K - 1))), Acc))
    end.

%% Scan a `cmod`'s data and quote lists for builtin-closure references using a pre-built `bclo-tbl`.
% local
xa_air_m4b_cmod_bclos_tbl(Cmod, BcloTbl) ->
    D = xa_cmod_xcmdata(Cmod),
    Q = xa_cmod_xcmquos(Cmod),
    case ((D =:= nil orelse D =:= []) andalso (Q =:= nil orelse Q =:= [])) of
        true -> nil;
        false ->
            R0 = case (D =:= nil orelse D =:= []) of
                true -> [#{}];
                false -> xa_air_rt_scan_sexp_bclos(D, BcloTbl, #{}, nil)
            end,
            R1 = case (Q =:= nil orelse Q =:= []) of
                true -> R0;
                false -> xa_air_rt_scan_sexp_bclos(Q, BcloTbl, al_car(R0), al_cdr(R0))
            end,
            lists:reverse(al_cdr(R1))
    end.

%% Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus optional runtime preparation task `prep`
%% and deferred type check `chk`. When `prep` is nil, no heavy runtime index or data graph crosses the worker
%% transfer buffer (`rt_w2p_xfer_pack_opt`), and an unchecked wave dispatches `pmap-vec` directly without tagging.
%% Returns (chunk-results . preparation).
xa_air_m4b_pmap_fused(Tasks, Tag, Chk, Prep) ->
    N = al_len(Tasks),
    case ((Prep =:= nil orelse Prep =:= []) andalso (Chk =:= nil orelse Chk =:= [])) of
        true -> [pmap_vec(
    case (Tag =:= hfn) of
        true -> fun xa_air_m4b_par_fused_hfunc_chunk/1;
        false -> 'xa-air-m4b-par-fused-chunk'
    end,
    Tasks
)];
        false -> case (Prep =:= nil orelse Prep =:= []) of
            true -> Rv = pmap_vec(
                fun xa_air_m4b_chk_wave_worker/1,
                xa_air_list_to_vec(xa_air_m4b_tag_tasks_loop(Tasks, Tag, al_wrap((N - 1)), [al_cons(tychk, Chk)]))
            ),
            [xa_air_vec_from_loop(Rv, 0, N, nil)];
            false -> Tail = al_cons(al_cons(rtprep, Prep), case (Chk =:= nil orelse Chk =:= []) of
    true -> nil;
    false -> [al_cons(tychk, Chk)]
end),
            Rv_1 = pmap_vec(
                fun xa_air_m4b_chk_wave_worker/1,
                xa_air_list_to_vec(xa_air_m4b_tag_tasks_loop(Tasks, Tag, al_wrap((N - 1)), Tail))
            ),
            al_cons(xa_air_vec_from_loop(Rv_1, 0, N, nil), al_at(Rv_1, N))
        end
    end.

%% Tag every task of `tasks[0..i]` with `tag`, preserving order.
xa_air_m4b_tag_tasks_loop(Tasks, Tag, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false -> xa_air_m4b_tag_tasks_loop(Tasks, Tag, al_wrap((I - 1)), al_cons(al_cons(Tag, al_at(Tasks, I)), Acc))
    end.

%% Execute User chunks, optional Top chunk, and the single full RT worker in ONE `pmap-vec` wave for full-JIT builds,
%% hiding all RT loading, template indexing, and linking completely behind user codegen, then emit the deterministic ELF64.
%% A pending deferred type check `chk` rides the same wave as its last task (see `xa-air-m4b-pmap-fused`).
xa_air_m4b_finish_unified_jit(Cmodp, TopFn, UserTasks, TopTask, KUser, IdBase, Chk) ->
    HasTop = (not (TopTask =:= nil orelse TopTask =:= [])),
    RtOff = case al_truthy(HasTop) of
        true -> al_wrap((KUser + 1));
        false -> KUser
    end,
    CmodwRt = xa_air_strip_cmod_worker(Cmodp, xa_cmod_xcmprof(Cmodp)),
    IdRt = (IdBase + ((RtOff + 3) * 10000000)),
    RtTask = ['rt-full' | [IdRt, CmodwRt]],
    TailTasks = case al_truthy(HasTop) of
        true -> [TopTask, RtTask];
        false -> [RtTask]
    end,
    AllList = xa_append_fast(UserTasks, TailTasks),
    ResVec = case (Chk =:= nil orelse Chk =:= []) of
        true -> pmap_vec(fun xa_air_m4b_unified_worker/1, xa_air_list_to_vec(AllList));
        false ->
            Rv = pmap_vec(
                fun xa_air_m4b_unified_worker/1,
                xa_air_list_to_vec(xa_append_fast(AllList, [al_cons(tychk, Chk)]))
            ),
            xa_air_vec_from_loop(Rv, 0, al_wrap((al_len(Rv) - 1)), nil)
    end,
    JitNoteP = xa_air_m4b_jit_note_p(true, Cmodp),
    Sst0 = xa_stream_new(
        case al_truthy(JitNoteP) of
            true -> xa_elf_air_jit_code_off();
            false -> xa_elf_code_off()
        end,
        nil
    ),
    Sst1a = xa_stream_add_ir(xa_air_m4b_trampoline_ir(), 4194304, Sst0),
    Sst1 = xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, Sst1a),
    Rpos0 = al_car(Sst1),
    Rpad0 = xa_align16_pad(Rpos0),
    Rpr = xa_par_merge_chunks_range(
        ResVec,
        RtOff,
        al_wrap((RtOff + 1)),
        Cmodp,
        4194304,
        al_wrap((Rpos0 + Rpad0)),
        al_nth(1, Sst1),
        xa_push_nops(Rpad0, al_nth(2, Sst1)),
        xa_cmod_xcmcold(Cmodp),
        xa_cmod_xcmsyms(Cmodp),
        xa_cmod_xcmsymord(Cmodp),
        xa_cmod_xcmstrs(Cmodp),
        xa_cmod_xcmstrord(Cmodp),
        xa_cmod_xcmbigs(Cmodp),
        xa_cmod_xcmbigord(Cmodp),
        xa_cmod_xcmquos(Cmodp),
        xa_cmod_xcmdata(Cmodp),
        true
    ),
    Cmod0d = al_car(Rpr),
    Sst2 = al_cdr(Rpr),
    RtJitCands = al_nth(11, al_at(ResVec, RtOff)),
    BcloRefs = maps:keys(xa_air_rt_bclo_table()),
    RtData0 = xa_air_m4b_rt_data_opts(BcloRefs, nil),
    DefLbls = xa_air_m4b_collect_data_lbls(RtData0, xa_lbl_put("xa_bss_base", true, al_nth(1, Sst2))),
    JitSyms = xa_air_rt_filter_defined_syms(RtJitCands, DefLbls, nil),
    Upos0 = al_car(Sst2),
    Upad0 = xa_align16_pad(Upos0),
    Fpr = xa_par_merge_chunks_range(
        ResVec,
        0,
        KUser,
        Cmod0d,
        4194304,
        al_wrap((Upos0 + Upad0)),
        al_nth(1, Sst2),
        xa_push_nops(Upad0, al_nth(2, Sst2)),
        xa_cmod_xcmcold(Cmod0d),
        xa_cmod_xcmsyms(Cmod0d),
        xa_cmod_xcmsymord(Cmod0d),
        xa_cmod_xcmstrs(Cmod0d),
        xa_cmod_xcmstrord(Cmod0d),
        xa_cmod_xcmbigs(Cmod0d),
        xa_cmod_xcmbigord(Cmod0d),
        xa_cmod_xcmquos(Cmod0d),
        xa_cmod_xcmdata(Cmod0d),
        true
    ),
    TopCres = case al_truthy(HasTop) of
        true -> al_at(ResVec, KUser);
        false -> nil
    end,
    Cmod1a = xa_cmod_upd(al_car(Fpr), ':code', nil),
    Cmod1b = case (TopCres =:= nil orelse TopCres =:= []) of
        true -> Cmod1a;
        false -> xa_air_merge_chunk_cmod(TopCres, Cmod1a)
    end,
    Cmod1 = xa_cmod_upd(Cmod1b, ':id', (IdBase + ((RtOff + 5) * 10000000))),
    Sst3 = al_cdr(Fpr),
    Iq = xa_air_m4b_compile_init_program_qs(Cmod1, TopFn, Sst3),
    Ipr = al_car(Iq),
    Modf = al_car(Ipr),
    Sstf0 = al_cdr(Ipr),
    Sstf = case (TopCres =:= nil orelse TopCres =:= []) of
        true -> Sstf0;
        false -> xa_air_append_chunk_code(TopCres, 4194304, Sstf0)
    end,
    Rtdata = xa_air_m4b_rt_data_opts(BcloRefs, JitSyms),
    Udata = xa_air_m4b_user_data_qs(Modf, al_cdr(Iq)),
    xa_dwarf_finish_elf(
        Modf,
        Sstf,
        Rtdata,
        Udata,
        case al_truthy(JitNoteP) of
            true -> ("M4B_X64_" ++ "JIT_V01");
            false -> nil
        end
    ).

%% Compile already-lowered AIR-H functions in a parallel fused pipeline (LPT chunks + single-wave RT overlap when JIT),
%% running a pending deferred type check `chk` inside the codegen wave.
xa_air_m4b_finish_hmod_par(Cmod0, TopFn, Prof, Hfuncs, ModData, Chk) ->
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Dk0 = xa_air_h2l_build_data_kinds(ModData, #{}),
    Hfuncs0 = case (al_truthy(xa_air_m4b_rmv_any_p(Hfuncs)) andalso
        (not al_truthy(xa_air_m4b_any_raw_mv_p(Hfuncs)))) of
        true -> xa_air_w13b_promote_mod(Hfuncs, Dk0);
        false -> Hfuncs
    end,
    Wcr = xa_air_wproof_certify_fns_opt(Hfuncs0, Dk0),
    DataKinds = al_cdr(Wcr),
    KdCtx = xa_air_opt_kd_collect_seeds(al_car(Wcr), ModData),
    Ptw = case (al_truthy(xa_cmod_o2_p(Cmod0)) andalso (Prof =:= nil orelse Prof =:= [])) of
        true -> xa_air_pwf_ptw_par_prep(al_car(Wcr), DataKinds, ModData, FnLblMap0);
        false -> [al_car(Wcr), nil, nil]
    end,
    RegFns = case al_null(al_nth(2, Ptw)) of
        true -> Hfuncs0;
        false -> xa_append_fast(Hfuncs0, al_nth(2, Ptw))
    end,
    FnLblMap1 = xa_air_reg_lifted_lams_loop(RegFns, FnLblMap0, 0),
    Cmod0b = xa_air_emit_lam_clos(RegFns, FnLblMap1, TopFn, Cmod0),
    FnLblMap = xa_be_x64_fpx_label_map(FnLblMap1),
    DataMap = xa_air_build_data_map_loop(ModData, #{}),
    Cmodp = xa_air_preintern_data_loop(ModData, Cmod0b),
    FSp = xa_air_split_top_fn(al_nth(0, Ptw), TopFn, xa_cmod_xcmfuns(Cmodp), nil, nil),
    LSp = case al_null(al_nth(1, Ptw)) of
        true -> [nil];
        false -> xa_air_split_top_fn(al_nth(1, Ptw), TopFn, xa_cmod_xcmfuns(Cmodp), nil, nil)
    end,
    UHfns = case al_null(al_car(LSp)) of
        true -> al_car(FSp);
        false -> xa_append_fast(al_car(FSp), xa_air_pwf_ptw_tag(al_car(LSp), nil))
    end,
    TopHfns = case al_null(al_cdr(LSp)) of
        true -> al_cdr(FSp);
        false -> xa_append_fast(al_cdr(FSp), xa_air_pwf_ptw_tag(al_cdr(LSp), nil))
    end,
    Hjit = xa_air_m4b_hfuncs_jit_p(Hfuncs0),
    BcloTbl = case al_truthy(Hjit) of
        true -> nil;
        false -> xa_air_rt_bclo_table()
    end,
    CmodBclos0 = case al_truthy(Hjit) of
        true -> nil;
        false -> xa_air_m4b_cmod_bclos_tbl(Cmodp, BcloTbl)
    end,
    PreJitP = case Hjit of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_m4b_any_full_runtime_ref_p(CmodBclos0)
    end,
    Cmodw = xa_air_m4b_worker_cmod(Cmodp, Prof),
    Id0 = xa_cmod_xcmid(Cmodp),
    NU = xa_list_len(UHfns),
    Nchunks = xa_air_choose_nchunks(NU, PreJitP),
    UWeighted = case al_truthy(xa_sb_has_p(xa_air_wproof_tbl_key(), DataKinds)) of
        true -> xa_air_weight_hfns_loop(UHfns, nil);
        false -> xa_air_weight_hfns_orig_loop(UHfns, xa_air_hfn_weight_map(Hfuncs0, #{}), nil)
    end,
    UChunks = xa_air_lpt_partition(UWeighted, Nchunks),
    KUser = xa_list_len(UChunks),
    Target = xa_air_ra_target_x64(),
    PtwFacts = case al_null(al_car(LSp)) of
        true -> nil;
        false -> al_cons(xa_be_x64_compute_nogc_fns(al_car(LSp)), xa_be_x64_compute_nhr_fns(al_car(LSp)))
    end,
    Wopts = [PreJitP, Prof, BcloTbl, Target, KdCtx, PtwFacts],
    case al_truthy(PreJitP) of
        true ->
            UTasks = xa_air_m4b_mk_hfn_tasks(
                UChunks,
                0,
                Id0,
                Cmodw,
                DataKinds,
                FnLblMap,
                DataMap,
                TopFn,
                Wopts,
                hfn,
                nil
            ),
            TopTask = case (TopHfns =:= nil orelse TopHfns =:= []) of
                true -> nil;
                false -> [hfn | [(Id0 + ((KUser + 1) * 10000000)), TopHfns, Cmodw, DataKinds, FnLblMap, DataMap, TopFn, Wopts]]
            end,
            xa_air_m4b_finish_unified_jit(Cmodp, TopFn, UTasks, TopTask, KUser, Id0, Chk);
        false ->
            UTasks_1 = xa_air_m4b_mk_hfn_tasks(
                UChunks,
                0,
                Id0,
                Cmodw,
                DataKinds,
                FnLblMap,
                DataMap,
                TopFn,
                Wopts,
                nil,
                nil
            ),
            HasTop = (not (TopHfns =:= nil orelse TopHfns =:= [])),
            AllTasks = xa_air_list_to_vec(
                case al_truthy(HasTop) of
                    true ->
                        xa_append_fast(
                            UTasks_1,
                            [[(Id0 + ((KUser + 1) * 10000000)), TopHfns, Cmodw, DataKinds, FnLblMap, DataMap, TopFn, Wopts]]
                        );
                    false -> UTasks_1
                end
            ),
            Wave = xa_air_m4b_pmap_fused(AllTasks, hfn, Chk, nil),
            RawVec = al_car(Wave),
            TopRaw = case al_truthy(HasTop) of
                true -> al_at(RawVec, KUser);
                false -> nil
            end,
            Unp0 = xa_air_m4b_unpack_fused_loop(RawVec, 0, KUser, nil, PreJitP, #{}, nil, #{}, nil, 0),
            Unp = case (TopRaw =:= nil orelse TopRaw =:= []) of
                true -> Unp0;
                false ->
                    TUnp = xa_air_m4b_unpack_fused_loop(
                        al_vec([TopRaw]),
                        0,
                        1,
                        nil,
                        al_nth(1, Unp0),
                        #{},
                        nil,
                        #{},
                        nil,
                        al_nth(4, Unp0)
                    ),
                    Tj = al_nth(1, TUnp),
                    Tb = case al_truthy(Tj) of
                        true -> nil;
                        false -> xa_air_m4b_merge_bclos(al_nth(2, TUnp), al_nth(2, Unp0))
                    end,
                    Tr = case al_truthy(Tj) of
                        true -> nil;
                        false -> xa_append_fast(al_nth(3, TUnp), al_nth(3, Unp0))
                    end,
                    [al_nth(0, Unp0), Tj, Tb, Tr, al_nth(4, TUnp)]
            end,
            UserResVec = al_nth(0, Unp),
            TopCres = case (TopRaw =:= nil orelse TopRaw =:= []) of
                true -> nil;
                false -> al_nth(0, TopRaw)
            end,
            JitChunks = al_nth(1, Unp),
            ChunkBclos = al_nth(2, Unp),
            URefs = al_nth(3, Unp),
            QsRoots = xa_air_m4b_qs_roots(al_nth(4, Unp)),
            MdBclos = case (al_truthy(JitChunks) orelse (ModData =:= nil orelse ModData =:= [])) of
                true -> nil;
                false -> lists:reverse(al_cdr(xa_air_rt_scan_sexp_bclos(ModData, BcloTbl, #{}, nil)))
            end,
            CmodBclos = case al_truthy(JitChunks) of
                true -> nil;
                false -> CmodBclos0
            end,
            BcloRefs0 = case al_truthy(JitChunks) of
                true -> nil;
                false -> xa_air_m4b_merge_bclos(ChunkBclos, xa_air_m4b_merge_bclos(MdBclos, CmodBclos))
            end,
            UsesJitP = case JitChunks of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_air_m4b_any_full_runtime_ref_p(BcloRefs0)
            end,
            JitNoteP = xa_air_m4b_jit_note_p(UsesJitP, Cmodp),
            CmodRt0 = xa_cmod_upd(Cmodp, ':id', (Id0 + ((KUser + 3) * 10000000))),
            S2 = xa_air_m4b_stage2_rt_prep_tbl(
                URefs,
                CmodRt0,
                UsesJitP,
                BcloRefs0,
                QsRoots,
                JitNoteP,
                nil,
                true,
                BcloTbl
            ),
            Cmod0d = al_nth(0, S2),
            Sst2 = al_nth(1, S2),
            BcloRefs = al_nth(2, S2),
            JitSyms = al_nth(3, S2),
            Pos0 = al_car(Sst2),
            Pad0 = xa_align16_pad(Pos0),
            Pos0a = al_wrap((Pos0 + Pad0)),
            Acc0a = xa_push_nops(Pad0, al_nth(2, Sst2)),
            Fpr = xa_par_merge_chunks_opts(
                UserResVec,
                0,
                Cmod0d,
                4194304,
                Pos0a,
                al_nth(1, Sst2),
                Acc0a,
                xa_cmod_xcmcold(Cmod0d),
                xa_cmod_xcmsyms(Cmod0d),
                xa_cmod_xcmsymord(Cmod0d),
                xa_cmod_xcmstrs(Cmod0d),
                xa_cmod_xcmstrord(Cmod0d),
                xa_cmod_xcmbigs(Cmod0d),
                xa_cmod_xcmbigord(Cmod0d),
                xa_cmod_xcmquos(Cmod0d),
                xa_cmod_xcmdata(Cmod0d),
                true
            ),
            Cmod1a = xa_cmod_upd(al_car(Fpr), ':code', nil),
            Cmod1 = case (TopCres =:= nil orelse TopCres =:= []) of
                true -> Cmod1a;
                false -> xa_air_merge_chunk_cmod(TopCres, Cmod1a)
            end,
            Sst3 = al_cdr(Fpr),
            Iq = xa_air_m4b_compile_init_program_qs(Cmod1, TopFn, Sst3),
            Ipr = al_car(Iq),
            Modf = al_car(Ipr),
            Sstf0 = al_cdr(Ipr),
            Sstf = case (TopCres =:= nil orelse TopCres =:= []) of
                true -> Sstf0;
                false -> xa_air_append_chunk_code(TopCres, 4194304, Sstf0)
            end,
            BcloRefsF = case al_truthy(UsesJitP) of
                true -> BcloRefs;
                false -> xa_air_m4b_merge_bclos(BcloRefs, xa_air_m4b_cmod_bclos_tbl(Modf, BcloTbl))
            end,
            Udata = xa_air_m4b_user_data_qs(Modf, al_cdr(Iq)),
            Rtdata = xa_air_m4b_rt_data_for_live_tbl(BcloRefsF, JitSyms, UsesJitP, Sstf, Udata, BcloTbl),
            xa_dwarf_finish_elf(
                Modf,
                Sstf,
                Rtdata,
                Udata,
                case al_truthy(JitNoteP) of
                    true -> ("M4B_X64_" ++ "JIT_V01");
                    false -> nil
                end
            )
    end.

%% The candidates of `cands` the private screen picked (plan count >= 1).
% local
xa_air_m4b_inline_private_cands(Names, Cands, Plan, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false -> case (maps:get(al_car(Names), Plan, nil) > 0) of
            true -> xa_air_m4b_inline_private_cands(
                al_cdr(Names),
                Cands,
                Plan,
                al_put(Acc, al_car(Names), maps:get(al_car(Names), Cands, nil))
            );
            false -> xa_air_m4b_inline_private_cands(al_cdr(Names), Cands, Plan, Acc)
        end
    end.

%% The private names (plan entry >= 0) among `names`: only those may be dropped once nothing references them.
% local
xa_air_m4b_inline_shakeable(Names, Plan, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false -> case (maps:get(al_car(Names), Plan, nil) >= 0) of
            true -> xa_air_m4b_inline_shakeable(al_cdr(Names), Plan, al_put(Acc, al_car(Names), true));
            false -> xa_air_m4b_inline_shakeable(al_cdr(Names), Plan, Acc)
        end
    end.

%% True when a block of `bs` from `i` on is a loop header.
% local
xa_air_m4b_blks_loop_p(Bs, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(Bs, I)), "loop-header")) of
            true -> true;
            false -> xa_air_m4b_blks_loop_p(Bs, al_wrap((I + 1)), N)
        end
    end.

%% AIR-H instruction count of `fn`, the thin budget's size measure (blocks cost nothing there: the straight-line blocks
%% an inlined site leaves behind are merged or fall through after legalization).
% local
xa_air_m4b_fn_insts(Fn) ->
    Bs = xa_air_fn_blocks(Fn),
    xa_air_opt_h_inline_count_insts_blks(Bs, 0, al_len(Bs), 0).

%% Summed AIR-H instruction count of `fns`.
% local
xa_air_m4b_fns_insts(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false -> xa_air_m4b_fns_insts(al_cdr(Fns), al_wrap((Acc + xa_air_m4b_fn_insts(al_car(Fns)))))
    end.

%% One thin pass over `fns`: rewrite each function whose loop-carrying status equals `loops` with the thin callees `tc`,
%% keeping a rewrite only while the summed instruction growth fits `room`. Returns `(fns room changed)`.
% local
xa_air_m4b_thin_pass(Fns, Tc, Thin, Loops, Room, Changed, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> [lists:reverse(Acc), Room, Changed];
        false ->
            Fn = al_car(Fns),
            Bs = xa_air_fn_blocks(Fn),
            Take = ((Room > 0) andalso (Loops =:= xa_air_m4b_blks_loop_p(Bs, 0, al_len(Bs)))),
            Nf = case al_truthy(Take) of
                true -> al_car(xa_air_m4b_inline_air_fns([Fn], Tc, Thin, nil));
                false -> Fn
            end,
            D = case (Nf =:= Fn) of
                true -> 0;
                false -> al_wrap((xa_air_m4b_fn_insts(Nf) - xa_air_m4b_fn_insts(Fn)))
            end,
            Ok = ((not (Nf =:= Fn)) andalso (D =< Room)),
            xa_air_m4b_thin_pass(
                al_cdr(Fns),
                Tc,
                Thin,
                Loops,
                case al_truthy(Ok) of
                    true -> al_wrap((Room - D));
                    false -> Room
                end,
                case Changed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Ok end,
                al_cons(case al_truthy(Ok) of
                    true -> Nf;
                    false -> Fn
                end, Acc)
            )
    end.

%% Thin phase: inline the thin callees `tc` (thin set `thin`) outside cold blocks, loop-carrying functions first, while the
%% summed AIR-H instruction growth stays within 6% of the module's instructions plus the runtime estimate (thin sites
%% mostly fold away: each replaces a call, and with it the boxes of its `f64` arguments and result). Returns the
%% rewritten functions, or nil when nothing changed.
% local
xa_air_m4b_inline_thin_phase(Fns, Tc, Thin, RtEst) ->
    case (al_len(Tc) =:= 0) of
        true -> nil;
        false ->
            Room = al_wrap(al_div(al_wrap((6 * al_wrap((xa_air_m4b_fns_insts(Fns, 0) + RtEst)))), 100)),
            P1 = xa_air_m4b_thin_pass(Fns, Tc, Thin, true, Room, nil, nil),
            P2 = xa_air_m4b_thin_pass(al_nth(0, P1), Tc, Thin, nil, al_nth(1, P1), al_nth(2, P1), nil),
            case al_truthy(al_nth(2, P2)) of
                true -> al_nth(0, P2);
                false -> nil
            end
    end.

%% Rewrite `fns` with the private candidates `pc` (at most 3 sites per caller), drop the names of `shk` left
%% unreferenced and run the generic AIR-H inliner. Returns `(cmod . fns)`.
% local
xa_air_m4b_inline_apply(Cmod, Fns, Pc, Shk, Kinds) ->
    Rw = case (al_len(Pc) =:= 0) of
        true -> Fns;
        false -> xa_air_m4b_inline_air_fns(Fns, Pc, #{}, nil)
    end,
    Shaken = xa_air_m4b_inline_shake_fns(Rw, Shk, xa_air_m4b_inline_live_fns(Rw, Shk, #{}), #{}, nil),
    al_cons(xa_cmod_upd(
    Cmod,
    ':funord',
    xa_air_m4b_inline_keep_ord(xa_cmod_xcmfunord(Cmod), al_cdr(Shaken), nil)
), xa_air_opt_h_inline_m4b_fns(al_car(Shaken), Kinds)).

%% Inline the candidates of `ct` `(cands . thin)` into `fns`: the budgeted thin phase first, then the private picks at
%% their remaining sites under the original 1% guard measured from the thin result, so thin inlining never costs the
%% private picks their place; private names left unreferenced are dropped. Returns `(cmod . fns)`.
% local
xa_air_m4b_inline_phases(Cmod, Fns, Ct, Plan, Kinds) ->
    Cands = al_car(Ct),
    Thin = al_cdr(Ct),
    RtEst = case al_truthy(xa_air_m4b_hfuncs_jit_p(Fns)) of
        true -> 18000;
        false -> 6000
    end,
    FnsT = xa_air_m4b_inline_thin_phase(
        Fns,
        xa_air_m4b_inline_sub_map(maps:keys(Cands), Cands, Thin, #{}),
        Thin,
        RtEst
    ),
    ThinOk = (not (FnsT =:= nil orelse FnsT =:= [])),
    Fns1 = case al_truthy(ThinOk) of
        true -> FnsT;
        false -> Fns
    end,
    Pc = xa_air_m4b_inline_private_cands(maps:keys(Cands), Cands, Plan, #{}),
    Tshk = case al_truthy(ThinOk) of
        true -> xa_air_m4b_inline_shakeable(maps:keys(Thin), Plan, #{});
        false -> #{}
    end,
    Shk = xa_air_m4b_inline_shakeable(maps:keys(Pc), Plan, Tshk),
    Base = xa_air_m4b_count_fns_insts(Fns1, 0),
    R = case (al_len(Pc) =:= 0) of
        true -> nil;
        false -> xa_air_m4b_inline_apply(Cmod, Fns1, Pc, Shk, Kinds)
    end,
    Delta = case (R =:= nil orelse R =:= []) of
        true -> 0;
        false -> al_wrap((xa_air_m4b_count_fns_insts(al_cdr(R), 0) - Base))
    end,
    case ((not (R =:= nil orelse R =:= [])) andalso
        ((Delta =< 0) orelse ((Delta * 100) =< al_wrap((Base + RtEst))))) of
        true -> R;
        false -> case al_truthy(ThinOk) of
            true -> xa_air_m4b_inline_apply(Cmod, FnsT, #{}, Tshk, Kinds);
            false -> al_cons(Cmod, xa_air_opt_h_inline_m4b_fns(Fns, Kinds))
        end
    end.

%% Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
%% (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
xa_air_m4b_o2_inline_single_pass(Cmod, Plan0, Chk) ->
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod), 0),
    Pk = xa_air_m4b_o2_inline_pick(Cmod, Plan0, TopFn),
    FinalCmod = al_nth(0, Pk),
    FinalFns = al_nth(1, Pk),
    Data = al_nth(2, Pk),
    case (xa_list_len(FinalFns) >= 64) of
        true -> xa_air_m4b_finish_hmod_par(FinalCmod, TopFn, nil, FinalFns, Data, Chk);
        false ->
            _C = xa_air_run_deferred_chk(Chk),
            xa_air_m4b_finish_hmod(
                FinalCmod,
                TopFn,
                nil,
                nil,
                true,
                xa_air_mk_mod("module", Data, FinalFns, ["target-independent"])
            )
    end.

%% Lower once and apply the `-O2` inline plan, returning `(cmod fns data)`; shared by the stock and checked builds so
%% both inline identically. The plan gains the raw worker of each dual-entry candidate (xa-air-m4b-inline-plan-duals).
xa_air_m4b_o2_inline_pick(Cmod, Plan0, TopFn) ->
    Sr = xa_air_l_scan_cmod(Cmod, TopFn, nil),
    Sigs = case al_truthy(xa_air_err_p(Sr)) of
        true -> error(al_cdr(Sr));
        false -> al_nth(0, al_cdr(Sr))
    end,
    Plan = xa_air_m4b_inline_plan_duals(maps:keys(Plan0), Sigs, Plan0),
    Defs = al_nth(1, al_cdr(Sr)),
    PureClo = xa_air_l_cmod_pure_clo_p(Cmod, true),
    Hd = xa_air_m4b_lower_defs_par(Defs, Sigs, TopFn, PureClo),
    Fns = xa_air_l_tag_mod_locals(al_car(Hd), Cmod, TopFn, nil),
    Data = al_cdr(Hd),
    Kinds = xa_air_opt_h_inline_build_data_kinds(Data, #{}),
    Ct = xa_air_m4b_inline_final_cands(
        xa_air_m4b_inline_air_candidates(Fns, Plan, Sigs, Kinds, xa_air_l_build_fn_map(Fns, #{}), #{}),
        Plan
    ),
    Picked = case (al_len(al_car(Ct)) =:= 0) of
        true -> al_cons(Cmod, xa_air_opt_h_inline_m4b_fns(Fns, Kinds));
        false -> xa_air_m4b_inline_phases(Cmod, Fns, Ct, Plan, Kinds)
    end,
    [al_car(Picked), al_cdr(Picked), Data].

%% Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
%% it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
%% Uses single-pass AIR-H inlining + parallel fused codegen at `-O2` when private inline candidates exist.
% !caps: (!jit !try)
xa_compile_air_m4b_cmod_elf(Cmod, Prof) ->
    xa_compile_air_m4b_cmod_elf_chk(Cmod, Prof, nil).

%% Single-pass `-O1` optimizer driver: lowers once, applies bounded tiny leaf `def-` inlining and closed-world in-place
%% `_rmv` unboxing + `raw-mv` promotion, and compiles once (parallel LPT codegen for >= 64 functions).
xa_air_m4b_o1_opt_single_pass(Cmod, Plan0, Chk) ->
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod), 0),
    Pk = xa_air_m4b_o1_opt_pick(Cmod, Plan0, TopFn),
    FinalCmod = al_nth(0, Pk),
    FinalFns = al_nth(1, Pk),
    Data = al_nth(2, Pk),
    case (xa_list_len(FinalFns) >= 64) of
        true -> xa_air_m4b_finish_hmod_par(FinalCmod, TopFn, nil, FinalFns, Data, Chk);
        false ->
            _C = xa_air_run_deferred_chk(Chk),
            xa_air_m4b_finish_hmod(
                FinalCmod,
                TopFn,
                nil,
                nil,
                true,
                xa_air_mk_mod("module", Data, FinalFns, ["target-independent"])
            )
    end.

%% Lower once and apply `-O1` strictly trap-free tiny leaf inlining (without shaking helpers or cloning generic local
%% wrappers) plus closed-world in-place `_rmv` `f64` slot unboxing and `raw-mv` promotion. Returns `(cmod fns data)`.
xa_air_m4b_o1_opt_pick(Cmod, Plan0, TopFn) ->
    Sr = xa_air_l_scan_cmod(Cmod, TopFn, nil),
    Sigs = case al_truthy(xa_air_err_p(Sr)) of
        true -> error(al_cdr(Sr));
        false -> al_nth(0, al_cdr(Sr))
    end,
    Plan = case (al_len(Plan0) =:= 0) of
        true -> Plan0;
        false -> xa_air_m4b_inline_plan_duals(maps:keys(Plan0), Sigs, Plan0)
    end,
    Defs = al_nth(1, al_cdr(Sr)),
    PureClo = xa_air_l_cmod_pure_clo_p(Cmod, true),
    Hd = xa_air_m4b_lower_defs_par(Defs, Sigs, TopFn, PureClo),
    Fns0 = xa_air_l_tag_mod_locals(al_car(Hd), Cmod, TopFn, nil),
    Data = al_cdr(Hd),
    Kinds = xa_air_opt_h_inline_build_data_kinds(Data, #{}),
    Cands0 = case (al_len(Plan) =:= 0) of
        true -> #{};
        false -> xa_air_m4b_inline_air_candidates(Fns0, Plan, Sigs, Kinds, xa_air_l_build_fn_map(Fns0, #{}), #{})
    end,
    Cp = case (al_len(Cands0) =:= 0) of
        true -> al_cons(#{}, #{});
        false -> xa_air_m4b_o1_leaf_cands(maps:keys(Cands0), Cands0, Plan, #{}, #{})
    end,
    Cands = al_car(Cp),
    Micro = al_cdr(Cp),
    Fns1 = case (al_len(Cands) =:= 0) of
        true -> Fns0;
        false ->
            Thin = xa_air_m4b_name_set(maps:keys(Cands), #{}),
            Room = al_wrap(al_div(al_wrap((15 * al_wrap((xa_air_m4b_fns_insts(Fns0, 0) + 200)))), 1000)),
            P1 = xa_air_m4b_thin_pass(Fns0, Cands, Thin, true, Room, nil, nil),
            P2 = case (al_len(Micro) =:= 0) of
                true -> P1;
                false ->
                    xa_air_m4b_thin_pass(
                        al_nth(0, P1),
                        Micro,
                        xa_air_m4b_name_set(maps:keys(Micro), #{}),
                        nil,
                        al_nth(1, P1),
                        al_nth(2, P1),
                        nil
                    )
            end,
            case al_truthy(al_nth(2, P2)) of
                true -> xa_air_m4b_f64_clean_changed(Fns0, al_nth(0, P2), Kinds, nil);
                false -> Fns0
            end
    end,
    Fns1b = case (xa_list_len(Fns1) < 64) of
        true -> xa_air_opt_h_inline_local_fns(Fns1, al_put(Kinds, 'keep-frames', true));
        false -> Fns1
    end,
    Fns2 = xa_air_ipa_plist_mod(xa_air_m4b_o1_unbox_rmv_fns(Fns1b, Kinds), Kinds),
    [Cmod, Fns2, Data].

%% `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
%% the parallel codegen wave, or before codegen on the sequential paths. A `--caps` build inlines like any other: the
%% frontend has already checked the whole program against its grant, and every inlinee is capability-free
%% (xa-air-m4b-inline-capfree-p); only the sandbox (whose step budget counts calls) keeps its calls.
% !caps: (!jit !try)
xa_compile_air_m4b_cmod_elf_chk(Cmod, Prof, Chk) ->
    O2 = xa_cmod_o2_p(Cmod),
    CanOpt = ((not al_truthy(xa_cmod_sandbox_p(Cmod))) andalso
        (not al_truthy(xa_air_m4b_no_inline_p(Cmod, Prof)))),
    NF0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(Cmod)) + xa_list_len(xa_cmod_xcmtops(Cmod)))),
    O1SmallP = case (not al_truthy(O2)) of
        true ->
            case al_truthy(CanOpt) of
                true ->
                    ((NF0 < 64) andalso (not al_truthy(xa_air_m4b_pre_jit_p(Cmod))));
                false -> nil
            end;
        false -> nil
    end,
    Plan = case (al_truthy(O2) andalso al_truthy(CanOpt)) of
        true -> xa_air_m4b_inline_plan(Cmod);
        false -> case al_truthy(O1SmallP) of
            true -> xa_air_m4b_o1_inline_plan(Cmod);
            false -> #{}
        end
    end,
    case (al_truthy(O2) andalso (al_len(Plan) > 0)) of
        true -> xa_air_m4b_o2_inline_single_pass(Cmod, Plan, Chk);
        false -> case (al_truthy(O1SmallP) andalso
            ((al_len(Plan) > 0) orelse al_truthy(xa_air_m4b_o1_has_rmv_p(Cmod)))) of
            true -> xa_air_m4b_o1_opt_single_pass(Cmod, Plan, Chk);
            false -> xa_compile_air_m4b_cmod_elf_plan(Cmod, Prof, Chk)
        end
    end.

%% Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
%% pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen. Only the sandbox
%% selects the sequential uninlined path; a `--caps` grant changes no code generation.
% !caps: (!jit !try)
xa_compile_air_m4b_cmod_elf_plan(Cmod0, Prof, Chk) ->
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    NF0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(Cmod0)) + xa_list_len(xa_cmod_xcmtops(Cmod0)))),
    Sb = xa_cmod_sandbox_p(Cmod0),
    NoInl = xa_air_m4b_no_inline_p(Cmod0, Prof),
    InlineP = case al_truthy(xa_cmod_o2_p(Cmod0)) of
        true ->
            ((NoInl =:= nil orelse NoInl =:= []) andalso (Sb =:= nil orelse Sb =:= []));
        false -> nil
    end,
    WpP = case (Sb =:= nil orelse Sb =:= []) of
        true ->
            case (NF0 >= 64) of
                true ->
                    case xa_air_wproof_module_proposals_p(Cmod0) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case al_truthy(xa_cmod_o2_p(Cmod0)) of
                                true ->
                                    case (Prof =:= nil orelse Prof =:= []) of
                                        true ->
                                            case (NF0 =< 2048) of true -> xa_air_pwf_utbl_pvec_p(xa_cmod_utbl(Cmod0)); false -> nil end;
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end,
    ParFusedP = ((Sb =:= nil orelse Sb =:= []) andalso (NF0 >= 64) andalso (WpP =:= nil orelse WpP =:= [])),
    case al_truthy(ParFusedP) of
        true -> Sr = xa_air_l_scan_cmod(Cmod0, TopFn, nil),
        FnLblMap0 = xa_be_x64_fpx_label_map(xa_air_add_scan_def_lbls(Sr, xa_air_build_fn_lbl_map(Cmod0, TopFn))),
        case al_truthy(xa_air_err_p(Sr)) of
            true -> error(al_cdr(Sr));
            false ->
                FnSigs = al_nth(0, al_cdr(Sr)),
                DSp = xa_air_split_top_defs(al_nth(1, al_cdr(Sr)), TopFn, nil, nil),
                Defs = al_car(DSp),
                TopDefs = al_cdr(DSp),
                PreJitP = xa_air_m4b_pre_jit_p(Cmod0),
                Cmodp = xa_par_preintern_loop(
                    xa_cmod_xcmtops(Cmod0),
                    xa_par_preintern_defuns(xa_cmod_xcmfunord(Cmod0), Cmod0)
                ),
                Cmodw = xa_air_m4b_worker_cmod(Cmodp, Prof),
                Id0 = xa_cmod_xcmid(Cmodp),
                BcloTbl = case al_truthy(PreJitP) of
                    true -> nil;
                    false -> xa_air_rt_bclo_table()
                end,
                Target = xa_air_ra_target_x64(),
                PureClo = xa_air_l_cmod_pure_clo_p(Cmod0, true),
                Nchunks = xa_air_choose_nchunks(xa_list_len(Defs), PreJitP),
                O1ParP = ((not al_truthy(xa_cmod_o2_p(Cmod0))) andalso
                    (Sb =:= nil orelse Sb =:= []) andalso
                    (NoInl =:= nil orelse NoInl =:= []) andalso
                    (not al_truthy(PreJitP))),
                O1Prep = case al_truthy(O1ParP) of
                    true -> xa_air_m4b_o1_par_prep(Cmod0, FnSigs, Defs, TopDefs, TopFn, PureClo, Nchunks);
                    false -> nil
                end,
                UChunks = case (O1Prep =:= nil orelse O1Prep =:= []) of
                    true -> xa_air_lpt_partition(xa_air_weight_defs_loop(Defs, nil), Nchunks);
                    false -> al_nth(0, O1Prep)
                end,
                HasRc = case (not (O1Prep =:= nil orelse O1Prep =:= [])) of true -> al_nth(1, O1Prep); false -> nil end,
                O1StdCtx = case ((not (O1Prep =:= nil orelse O1Prep =:= [])) andalso (al_len(al_nth(2, O1Prep)) > 0)) of
                    true -> [al_nth(2, O1Prep), al_nth(3, O1Prep), al_nth(4, O1Prep), nil, nil];
                    false -> nil
                end,
                O1RmvCtx = case al_truthy(HasRc) of
                    true -> [al_nth(2, O1Prep), al_nth(3, O1Prep), al_nth(4, O1Prep), true, al_nth(5, O1Prep)];
                    false -> nil
                end,
                Wopts = case (O1StdCtx =:= nil orelse O1StdCtx =:= []) of
                    true -> [PreJitP, Prof, InlineP, PureClo, BcloTbl, Target];
                    false -> [PreJitP, Prof, InlineP, PureClo, BcloTbl, Target, O1StdCtx]
                end,
                WoptsRc = case (O1RmvCtx =:= nil orelse O1RmvCtx =:= []) of
                    true -> Wopts;
                    false -> [PreJitP, Prof, InlineP, PureClo, BcloTbl, Target, O1RmvCtx]
                end,
                KUser = xa_list_len(UChunks),
                case al_truthy(PreJitP) of
                    true ->
                        UTasks = xa_air_m4b_mk_def_tasks(UChunks, 0, Id0, Cmodw, FnSigs, FnLblMap0, TopFn, Wopts, def, nil),
                        TopTask = case (TopDefs =:= nil orelse TopDefs =:= []) of
                            true -> nil;
                            false ->
                                [def | [
    KUser,
    (Id0 + ((KUser + 1) * 10000000)),
    ((KUser + 1) * 1000000),
    TopDefs,
    Cmodw,
    FnSigs,
    FnLblMap0,
    TopFn,
    Wopts
]]
                        end,
                        xa_air_m4b_finish_unified_jit(Cmodp, TopFn, UTasks, TopTask, KUser, Id0, Chk);
                    false ->
                        UTasks_1 = case al_truthy(HasRc) of
                            true -> al_cons([0, (Id0 + 10000000), 1000000, al_car(UChunks), Cmodw, FnSigs, FnLblMap0, TopFn, WoptsRc], xa_air_m4b_mk_def_tasks(al_cdr(UChunks), 1, Id0, Cmodw, FnSigs, FnLblMap0, TopFn, Wopts, nil, nil));
                            false -> xa_air_m4b_mk_def_tasks(UChunks, 0, Id0, Cmodw, FnSigs, FnLblMap0, TopFn, Wopts, nil, nil)
                        end,
                        HasTop = (not (TopDefs =:= nil orelse TopDefs =:= [])),
                        AllTasks = xa_air_list_to_vec(
                            case al_truthy(HasTop) of
                                true ->
                                    xa_append_fast(
                                        UTasks_1,
                                        [
                                            [
                                                KUser,
                                                (Id0 + ((KUser + 1) * 10000000)),
                                                ((KUser + 1) * 1000000),
                                                TopDefs,
                                                Cmodw,
                                                FnSigs,
                                                FnLblMap0,
                                                TopFn,
                                                Wopts
                                            ]
                                        ]
                                    );
                                false -> UTasks_1
                            end
                        ),
                        Wave = xa_air_m4b_pmap_fused(AllTasks, def, Chk, nil),
                        RawVec = al_car(Wave),
                        TopRaw = case al_truthy(HasTop) of
                            true -> al_at(RawVec, KUser);
                            false -> nil
                        end,
                        Unp0 = xa_air_m4b_unpack_fused_loop(RawVec, 0, KUser, nil, PreJitP, #{}, nil, #{}, nil, 0),
                        Unp = case (TopRaw =:= nil orelse TopRaw =:= []) of
                            true -> Unp0;
                            false ->
                                TUnp = xa_air_m4b_unpack_fused_loop(
                                    al_vec([TopRaw]),
                                    0,
                                    1,
                                    nil,
                                    al_nth(1, Unp0),
                                    #{},
                                    nil,
                                    #{},
                                    nil,
                                    al_nth(4, Unp0)
                                ),
                                Tj = al_nth(1, TUnp),
                                Tb = case al_truthy(Tj) of
                                    true -> nil;
                                    false -> xa_air_m4b_merge_bclos(al_nth(2, TUnp), al_nth(2, Unp0))
                                end,
                                Tr = case al_truthy(Tj) of
                                    true -> nil;
                                    false -> xa_append_fast(al_nth(3, TUnp), al_nth(3, Unp0))
                                end,
                                [al_nth(0, Unp0), Tj, Tb, Tr, al_nth(4, TUnp)]
                        end,
                        UserResVec = al_nth(0, Unp),
                        TopCres = case (TopRaw =:= nil orelse TopRaw =:= []) of
                            true -> nil;
                            false -> al_nth(0, TopRaw)
                        end,
                        JitChunks = al_nth(1, Unp),
                        ChunkBclos = al_nth(2, Unp),
                        URefs = al_nth(3, Unp),
                        QsRoots = xa_air_m4b_qs_roots(al_nth(4, Unp)),
                        CmodBclos = case al_truthy(JitChunks) of
                            true -> nil;
                            false -> xa_air_m4b_cmod_bclos_tbl(Cmodp, BcloTbl)
                        end,
                        BcloRefs0 = case al_truthy(JitChunks) of
                            true -> nil;
                            false -> xa_air_m4b_merge_bclos(ChunkBclos, CmodBclos)
                        end,
                        UsesJitP = case JitChunks of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                xa_air_m4b_any_full_runtime_ref_p(BcloRefs0)
                        end,
                        JitNoteP = xa_air_m4b_jit_note_p(UsesJitP, Cmodp),
                        CmodRt0 = xa_cmod_upd(Cmodp, ':id', (Id0 + ((KUser + 3) * 10000000))),
                        S2 = xa_air_m4b_stage2_rt_prep_tbl(
                            URefs,
                            CmodRt0,
                            UsesJitP,
                            BcloRefs0,
                            QsRoots,
                            JitNoteP,
                            nil,
                            true,
                            BcloTbl
                        ),
                        Cmod0d = al_nth(0, S2),
                        Sst2 = al_nth(1, S2),
                        BcloRefs = al_nth(2, S2),
                        JitSyms = al_nth(3, S2),
                        Pos0 = al_car(Sst2),
                        Pad0 = xa_align16_pad(Pos0),
                        Pos0a = al_wrap((Pos0 + Pad0)),
                        Acc0a = xa_push_nops(Pad0, al_nth(2, Sst2)),
                        Fpr = xa_par_merge_chunks_opts(
                            UserResVec,
                            0,
                            Cmod0d,
                            4194304,
                            Pos0a,
                            al_nth(1, Sst2),
                            Acc0a,
                            xa_cmod_xcmcold(Cmod0d),
                            xa_cmod_xcmsyms(Cmod0d),
                            xa_cmod_xcmsymord(Cmod0d),
                            xa_cmod_xcmstrs(Cmod0d),
                            xa_cmod_xcmstrord(Cmod0d),
                            xa_cmod_xcmbigs(Cmod0d),
                            xa_cmod_xcmbigord(Cmod0d),
                            xa_cmod_xcmquos(Cmod0d),
                            xa_cmod_xcmdata(Cmod0d),
                            true
                        ),
                        Cmod1a = xa_cmod_upd(al_car(Fpr), ':code', nil),
                        Cmod1 = case (TopCres =:= nil orelse TopCres =:= []) of
                            true -> Cmod1a;
                            false -> xa_air_merge_chunk_cmod(TopCres, Cmod1a)
                        end,
                        Sst3 = al_cdr(Fpr),
                        Iq = xa_air_m4b_compile_init_program_qs(Cmod1, TopFn, Sst3),
                        Ipr = al_car(Iq),
                        Modf = al_car(Ipr),
                        Sstf0 = al_cdr(Ipr),
                        Sstf = case (TopCres =:= nil orelse TopCres =:= []) of
                            true -> Sstf0;
                            false -> xa_air_append_chunk_code(TopCres, 4194304, Sstf0)
                        end,
                        BcloRefsF = case al_truthy(UsesJitP) of
                            true -> BcloRefs;
                            false -> xa_air_m4b_merge_bclos(BcloRefs, xa_air_m4b_cmod_bclos_tbl(Modf, BcloTbl))
                        end,
                        Udata = xa_air_m4b_user_data_qs(Modf, al_cdr(Iq)),
                        Rtdata = xa_air_m4b_rt_data_for_live_tbl(BcloRefsF, JitSyms, UsesJitP, Sstf, Udata, BcloTbl),
                        xa_dwarf_finish_elf(
                            Modf,
                            Sstf,
                            Rtdata,
                            Udata,
                            case al_truthy(JitNoteP) of
                                true -> ("M4B_X64_" ++ "JIT_V01");
                                false -> nil
                            end
                        )
                end
        end;
        false -> case al_truthy(WpP) of
            true -> xa_air_m4b_wproof_route(Cmod0, TopFn, Prof, Chk);
            false -> _C = xa_air_run_deferred_chk(Chk),
            Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["module", true, nil]),
            Hmod = case al_truthy(xa_air_err_p(Lr)) of
                true -> error(al_cdr(Lr));
                false -> al_cdr(Lr)
            end,
            xa_air_m4b_finish_hmod(Cmod0, TopFn, Prof, InlineP, NoInl, Hmod)
        end
    end.

%% Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
xa_air_m4b_finish_hmod(Cmod0, TopFn, Prof, InlineP, NoInl, Hmod) ->
    xa_air_m4b_finish_hmod_ir(Cmod0, TopFn, Prof, InlineP, NoInl, Hmod, nil).

%% Verify the fully optimized module before emission and request post-RA checks for every user function.
xa_air_m4b_finish_hmod_ir(Cmod0, TopFn, Prof, InlineP, NoInl, Hmod, VerifyIr) ->
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Hfuncs0 = xa_air_mod_funcs(Hmod),
    ModData = xa_air_mod_data(Hmod),
    DataMap = xa_air_build_data_map_loop(ModData, #{}),
    Hfuncs1 = case al_truthy(InlineP) of
        true -> xa_air_opt_h_inline_m4b_fns(Hfuncs0, xa_air_opt_h_inline_build_data_kinds(ModData, #{}));
        false -> Hfuncs0
    end,
    Hmod1 = case al_truthy(InlineP) of
        true -> xa_air_mk_mod(xa_air_mod_name(Hmod), ModData, Hfuncs1, xa_air_mod_attrs(Hmod));
        false -> Hmod
    end,
    Lmod0 = xa_air_opt_compile_hmod_opts(
        nil,
        Hmod1,
        case InlineP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> NoInl end
    ),
    Lfuncs0 = xa_air_mod_funcs(Lmod0),
    FnLblMap = xa_air_reg_lifted_lams_loop(Lfuncs0, FnLblMap0, 0),
    Cmod0b = xa_air_preintern_data_loop(ModData, xa_air_emit_lam_clos(Lfuncs0, FnLblMap, TopFn, Cmod0)),
    Lmod = case (Prof =:= nil orelse Prof =:= []) of
        true -> Lmod0;
        false ->
            xa_air_mk_mod(
                xa_air_mod_name(Lmod0),
                xa_air_mod_data(Lmod0),
                xa_air_attach_prof_fids_loop(Lfuncs0, xa_cmod_xcmfuns(Cmod0b), TopFn, nil),
                xa_air_mod_attrs(Lmod0)
            )
    end,
    _Verify = case al_truthy(VerifyIr) of
        true -> xa_air_m4b_verify_user(Lmod);
        false -> true
    end,
    BcloTbl = xa_air_rt_bclo_table(),
    BcloRefs0 = xa_air_rt_collect_bclo_refs(Lmod, Cmod0b),
    UsesJitP = xa_air_m4b_mod_uses_jit_p(Lmod, BcloRefs0),
    JitNoteP = xa_air_m4b_jit_note_p(UsesJitP, Cmod0b),
    S2 = xa_air_m4b_stage2_rt_opts_tbl(Lmod, Cmod0b, UsesJitP, BcloRefs0, JitNoteP, BcloTbl),
    Cmod0d = al_nth(0, S2),
    Sst2 = al_nth(1, S2),
    BcloRefs = al_nth(2, S2),
    JitSyms = al_nth(3, S2),
    Ipr = case al_truthy(VerifyIr) of
        true -> xa_air_m4b_stage3_verified(xa_air_mod_funcs(Lmod), FnLblMap, DataMap, Cmod0d, TopFn, Sst2);
        false -> xa_air_m4b_stage3_compile(xa_air_mod_funcs(Lmod), FnLblMap, DataMap, Cmod0d, TopFn, Sst2)
    end,
    Modf = al_car(Ipr),
    Sstf = al_cdr(Ipr),
    BcloRefsF = case al_truthy(UsesJitP) of
        true -> BcloRefs;
        false -> xa_air_m4b_merge_bclos(BcloRefs, xa_air_m4b_cmod_bclos_tbl(Modf, BcloTbl))
    end,
    Udata = xa_build_user_data_pooled(Modf),
    Rtdata = xa_air_m4b_rt_data_for_live_tbl(BcloRefsF, JitSyms, UsesJitP, Sstf, Udata, BcloTbl),
    xa_dwarf_finish_elf(
        Modf,
        Sstf,
        Rtdata,
        Udata,
        case al_truthy(JitNoteP) of
            true -> ("M4B_X64_" ++ "JIT_V01");
            false -> nil
        end
    ).

%% Emit checked functions and top-level initialization in the same order as the stock ELF path.
%% Compile user AIR-L functions with the verified single-threaded IR pipeline, returning `(list modf sstf user-irs pre-init)`.
% local
xa_air_m4b_stage3_verified_irs(Funcs, FnLblMap, DataMap, Cmod, TopFn, Sst) ->
    Split = xa_air_split_top_fn(Funcs, TopFn, xa_cmod_xcmfuns(Cmod), nil, nil),
    Tgt = xa_air_ra_target_x64(),
    User = xa_obj_x64_compile_fns_td_ir(al_car(Split), FnLblMap, DataMap, Cmod, Tgt, nil, true, nil),
    Top = xa_obj_x64_compile_fns_td_ir(al_cdr(Split), FnLblMap, DataMap, al_car(User), Tgt, nil, true, nil),
    Init = xa_air_m4b_compile_init_program(al_car(Top), TopFn, xa_air_stream_irs(al_cdr(User), Sst)),
    [
        al_car(Init),
        xa_air_stream_irs(al_cdr(Top), al_cdr(Init)),
        xa_append_fast(al_cdr(User), al_cdr(Top)),
        al_car(Top)
    ].

% local
xa_air_m4b_stage3_verified(Funcs, FnLblMap, DataMap, Cmod, TopFn, Sst) ->
    R = xa_air_m4b_stage3_verified_irs(Funcs, FnLblMap, DataMap, Cmod, TopFn, Sst),
    al_cons(al_nth(0, R), al_nth(1, R)).

%% A distinct native ELF entry prevents older compilers from silently accepting a verified build request.
% !caps: (!jit !io !fs-ro !try)
xa_compile_air_elf_verified(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn, A64, Dbg) ->
    case al_null(xa_cli_verify_ir_p()) of
        true -> error("Missing --verify-ir for the verified ELF entry");
        false -> case (al_truthy(A64) andalso al_truthy(Dbg)) of
            true -> xa_compile_air_a64_elf_dbg(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn, Dbg);
            false -> case al_truthy(A64) of
                true -> xa_be_a64_build_elf_from_air_opts(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn);
                false -> case al_truthy(Dbg) of
                    true -> xa_compile_air_m4b_elf_dbg(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn, Dbg);
                    false -> xa_compile_air_m4b_elf_full_prof(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn)
                end
            end
        end
    end.

%% Default-option M4b build (no profiling, contracts, or tracing).
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf_full(Forms, CapsStr, Shk, Pure, O2) ->
    xa_compile_air_m4b_elf_full_prof(Forms, CapsStr, Shk, nil, Pure, O2, nil, nil).

%% Compile forms into a packed shaken M4b AIR-runtime ELF64 binary.
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf_packed(Forms) ->
    xa_compile_air_m4b_elf_full(Forms, "all", true, true, nil).

%% Compile forms at `-O2` into a packed shaken M4b AIR-runtime ELF64 binary (the `alien -O2` build).
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf_o2(Forms) ->
    xa_compile_air_m4b_elf_full(Forms, "all", true, true, true).

%% Compile forms into a packed shaken M4b AIR-runtime ELF64 binary with runtime `requires`/`ensures` checks enabled.
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf_contracts(Forms) ->
    xa_compile_air_m4b_elf_full_prof(Forms, "all", true, nil, true, nil, true, nil).

%% `-O2` twin of `xa-compile-air-m4b-elf-contracts` (runtime contract checks on the `-O2` build).
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf_contracts_o2(Forms) ->
    xa_compile_air_m4b_elf_full_prof(Forms, "all", true, nil, true, true, true, nil).

%% Compile the trusted `tools/xa_eval_ext.aln` evaluator into a packed M4b ELF64 binary with the host actor stash ops
%% (`__xa_recv_stash_take` / `__xa_recv_stash_put`) admitted; every other source keeps rejecting them.
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf_eval(Forms) ->
    TcMode = case al_truthy(xa_cli_no_typecheck_p()) of
        true -> true;
        false -> case al_truthy(xa_cli_strict_types_p()) of
            true -> strict;
            false -> nil
        end
    end,
    xa_compile_air_m4b_cmod_elf(
        xa_air_prep_cmod_core(Forms, "all", true, nil, true, nil, nil, nil, true, TcMode, nil, true, nil),
        nil
    ).

%% Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary (string <= 32 MiB, or chunk list > 32 MiB).
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf(Forms) ->
    Packed = xa_compile_air_m4b_elf_packed(Forms),
    xa_chunks_to_hex_safe(al_cdr(Packed)).

%% Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
%% no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
xa_daemon_prefix() ->
    nil.

%% Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
%% prefix is unused).
% !caps: (!jit !io !try)
xa_daemon_compile(Forms, _Pfx) ->
    xa_compile_air_m4b_elf_packed(Forms).

%% Resolve stub `(name . kind)` pairs against the final label table `tbl` into `(name kind start-va nil)`.
% local
xa_m4b_img_stubs(Pairs, Tbl, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(al_car(Pairs)),
            Va = xa_lbl_get_val(Nm, Tbl),
            xa_m4b_img_stubs(
                al_cdr(Pairs),
                Tbl,
                case is_number(Va) of
                    true -> al_cons([Nm, stub, Va, nil], Acc);
                    false -> Acc
                end
            )
    end.

%% Resolve linked runtime routine names in `[4194496, code-end-va)` against `tbl` and the whole-runtime `fpre` table.
% local
xa_m4b_img_rts(Rnames, Fpre, Tbl, CodeEndVa, Seen, Acc) ->
    case (Rnames =:= nil orelse Rnames =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Rnames),
            Va = xa_lbl_get_val(Nm, Tbl),
            case (is_number(Va) andalso
                (Va >= 4194496) andalso
                (Va < CodeEndVa) andalso
                (not maps:is_key(Nm, Seen))) of
                true ->
                    xa_m4b_img_rts(
                        al_cdr(Rnames),
                        Fpre,
                        Tbl,
                        CodeEndVa,
                        al_put(Seen, Nm, true),
                        al_cons([Nm, rt, Va, (not al_null(xa_sb_get_val(Nm, Fpre)))], Acc)
                    );
                false -> xa_m4b_img_rts(al_cdr(Rnames), Fpre, Tbl, CodeEndVa, Seen, Acc)
            end
    end.

%% Resolve user AIR-L functions against `fn-lbl-map` and `tbl` into `(lbl 'user start-va air-name)`.
% local
xa_m4b_img_users(Lfuncs, FnLblMap, Tbl, Seen, Acc) ->
    case (Lfuncs =:= nil orelse Lfuncs =:= []) of
        true -> Acc;
        false ->
            Nm = xa_air_fn_name(al_car(Lfuncs)),
            Ent = maps:get(Nm, FnLblMap, nil),
            Lbl = case (is_list(Ent) andalso Ent =/= []) of
                true -> al_car(Ent);
                false -> nil
            end,
            Va = case is_list(Lbl) of
                true -> xa_lbl_get_val(Lbl, Tbl);
                false -> nil
            end,
            case (is_number(Va) andalso (not maps:is_key(Lbl, Seen))) of
                true ->
                    xa_m4b_img_users(
                        al_cdr(Lfuncs),
                        FnLblMap,
                        Tbl,
                        al_put(Seen, Lbl, true),
                        al_cons([Lbl, user, Va, Nm], Acc)
                    );
                false -> xa_m4b_img_users(al_cdr(Lfuncs), FnLblMap, Tbl, Seen, Acc)
            end
    end.

%% Collect all top-level tiled items (stubs, runtime routines, user functions, `xa_init_program`) for `(rt-air-v1 ...)`.
% local
xa_m4b_img_collect_items(TrampIr, StubIr, RtKeptMap, Lfuncs, FnLblMap, Fpre, Tbl, CodeEndVa) ->
    S0 = xa_m4b_ir_top_labels(TrampIr, stub, #{}, nil),
    S1 = xa_m4b_ir_top_labels(StubIr, stub, al_car(S0), al_cdr(S0)),
    S2 = case is_number(xa_lbl_get_val("xa_init_program", Tbl)) of
        true -> al_cons(al_cons("xa_init_program", stub), al_cdr(S1));
        false -> al_cdr(S1)
    end,
    Seen1 = al_put(al_car(S1), "xa_init_program", true),
    A0 = xa_m4b_img_stubs(S2, Tbl, nil),
    Rnames = case (RtKeptMap =:= nil orelse RtKeptMap =:= []) of
        true -> nil;
        false -> maps:keys(RtKeptMap)
    end,
    A1 = xa_m4b_img_rts(Rnames, Fpre, Tbl, CodeEndVa, Seen1, A0),
    xa_m4b_img_users(Lfuncs, FnLblMap, Tbl, Seen1, A1).

%% Compile `forms` to a verified production M4b x86-64 ELF at `elf-path` and write its matching `(rt-air-v1 ...)`
%% AIR-H/AIR-L/MIR verification dump to `dump-path` for offline `alien-ir-verify --image` verification.
% !caps: (!fs-rw !jit !io !try)
xa_dump_air_m4b_image_to(Forms, ElfPath, DumpPath, O2) ->
    Cmod0 = xa_xao_cmod_fp_contract(xa_air_prep_cmod_opts(Forms, "all", true, nil, true, O2, nil, nil, true)),
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["module", true, nil]),
    Hmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    ModData = xa_air_mod_data(Hmod),
    DataMap = xa_air_build_data_map_loop(ModData, #{}),
    Lmod = xa_air_opt_compile_hmod(nil, Hmod),
    Lfuncs = xa_air_mod_funcs(Lmod),
    FnLblMap = xa_air_reg_lifted_lams_loop(Lfuncs, FnLblMap0, 0),
    Cmod0b = xa_air_preintern_data_loop(ModData, xa_air_emit_lam_clos(Lfuncs, FnLblMap, TopFn, Cmod0)),
    _Verify = xa_air_m4b_verify_user(Lmod),
    BcloRefs0 = xa_air_rt_collect_bclo_refs(Lmod, Cmod0b),
    BcloTbl = xa_air_rt_bclo_table(),
    Index = xa_comp_tmpl_index(xa_air_m4b_tmpl_texts()),
    URefs = xa_air_rt_shake_scan_mod_fns(Lfuncs, nil),
    QRoots = xa_air_m4b_mod_init_roots(Lfuncs, ModData),
    Raw = xa_air_m4b_select_rt_raw_prep(URefs, Cmod0b, nil, BcloRefs0, QRoots, BcloTbl, Index, nil, true),
    CliMainP = xa_air_m4b_main_export_p(Cmod0b),
    TrampIr = xa_air_m4b_trampoline_ir_mask(xa_air_m4b_tramp_mask_from_kept(CliMainP, al_nth(4, Raw), URefs, BcloRefs0)),
    StubIr = xa_air_m4b_nonjit_stubs_ir(al_nth(4, Raw)),
    Sst1a = xa_stream_add_ir(TrampIr, 4194304, xa_stream_new(xa_elf_code_off(), nil)),
    Sst1 = case (StubIr =:= nil orelse StubIr =:= []) of
        true -> Sst1a;
        false -> xa_stream_add_ir(StubIr, 4194304, Sst1a)
    end,
    Rpr = xa_air_par_lower_compile_rt(
        al_nth(1, Raw),
        "x86-64",
        al_nth(2, Raw),
        BcloTbl,
        al_nth(0, Raw),
        al_nth(3, Raw),
        nil,
        Cmod0b,
        Sst1,
        Index
    ),
    Sst2a = al_nth(1, Rpr),
    Sst2 = [
        al_car(Sst2a),
        xa_m4b_apply_zero_stub_lbls(xa_air_rt_zero_stub_alts(), al_nth(1, Sst2a)),
        al_nth(2, Sst2a)
    ],
    BcloRefs = case al_pairp(al_nth(5, Raw)) of
        true ->
            xa_air_m4b_merge_bclos(
                BcloRefs0,
                xa_air_rt_bclo_refs_from_lists(al_nth(2, Rpr), al_car(al_nth(5, Raw)))
            );
        false ->
            xa_air_m4b_merge_bclos(
                BcloRefs0,
                xa_air_rt_bclo_refs_from_fn_lists(al_nth(2, Rpr), al_nth(0, Raw), nil, BcloTbl)
            )
    end,
    Ipr3 = xa_air_m4b_stage3_verified_irs(Lfuncs, FnLblMap, DataMap, al_nth(0, Rpr), TopFn, Sst2),
    Modf = al_nth(0, Ipr3),
    Sstf = al_nth(1, Ipr3),
    UserIrs = al_nth(2, Ipr3),
    PreInit = al_nth(3, Ipr3),
    InitQuos = lists:reverse(xa_cmod_xcmquos(PreInit)),
    InitArgs = [
        xa_cmod_xcmid(PreInit),
        TopFn,
        (not al_null(xa_cmod_xcmtops(PreInit))),
        lists:reverse(xa_cmod_xcmsymord(PreInit)),
        lists:reverse(xa_cmod_xcmbigord(PreInit)),
        case (InitQuos =:= nil orelse InitQuos =:= []) of
            true -> nil;
            false -> lists:reverse(xa_cmod_xcmstrord(PreInit))
        end,
        InitQuos
    ],
    JtblM = xa_m4b_jtbls_to_map(xa_dump_air_mir_extract_jtbls(xa_cmod_xcmdata(Modf), nil, nil, #{}, nil), #{}),
    BcloRefsF = xa_air_m4b_merge_bclos(BcloRefs, xa_air_rt_collect_bclo_refs(nil, Modf)),
    Udata = xa_build_user_data_pooled(Modf),
    Rtdata = xa_air_m4b_rt_data_for_live(BcloRefsF, nil, nil, Sstf, Udata),
    Bsssize = 0,
    Parts = xa_stream_finish_elf_parts(Sstf, Rtdata, Udata, Bsssize, nil),
    ElfBytes = xa_chunks_to_bytes(al_cdr(al_at(Parts, 0))),
    _Welf = xa_obj_write_file(ElfPath, ElfBytes),
    Tbl3 = al_at(Parts, 1),
    Fpre = xa_be_x64_fpx_user_table(),
    RawItems = xa_m4b_img_collect_items(
        TrampIr,
        StubIr,
        al_nth(4, Raw),
        Lfuncs,
        FnLblMap,
        Fpre,
        Tbl3,
        al_wrap((4194304 + al_at(Parts, 2)))
    ),
    CoreRoots = xa_air_rt_compact_core_roots(),
    ErrRoots = xa_air_m4b_tmpl_err_roots(CoreRoots, nil),
    Ctx = al_vec([
        'rt-air-ctx',
        ElfBytes,
        Tbl3,
        al_at(Parts, 2),
        al_at(Parts, 3),
        al_at(Parts, 4),
        al_at(Parts, 5),
        BcloRefsF,
        nil,
        Rtdata,
        Udata,
        Bsssize,
        RawItems,
        CoreRoots,
        ErrRoots,
        nil,
        al_nth(2, Sstf),
        UserIrs,
        InitArgs
    ]),
    Smir = xa_m4b_fmt_user_mir_irs(UserIrs, Lfuncs, FnLblMap, JtblM, xa_cmod_xcmdata(Modf), ["(\n"]),
    Dump = xa_cat5(
        xa_cat5(
            "(",
            xa_be_x64_mir_dump_root(),
            case al_truthy(O2) of
                true -> " \"air-m4b-o2\"";
                false -> " \"air-m4b\""
            end,
            "\n",
            xa_air_print_mod(Hmod)
        ),
        "\n",
        xa_air_print_mod(Lmod),
        "\n",
        xa_cat3(Smir, xa_be_x64_mir_dump_rt_air(Ctx), ")\n")
    ),
    write_file(DumpPath, Dump),
    "OK".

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.


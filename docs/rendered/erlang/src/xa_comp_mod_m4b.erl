% [Alien pure view (erlang) | 214 fns, 0 structs | 21 effectful]
-module(alien_mod).
-export([xa_qs_min_cells/0, xa_qs_prefault_p/1, xa_qs_cells_loop/2, xa_qs_static_p/1, xa_qs_new_lbls/4, xa_qs_lbl_in_p/2, xa_qs_ins_has_p/2, xa_qs_rewrite_ir/3, xa_qs_word_bytes/1, xa_qs_images_loop/3, xa_qs_static_quos/2, xa_qs_qid_set/2, xa_qs_eager_quos/3, xa_qs_src_items/2, xa_qs_data/6, xa_qs_fix_field_ir/4, xa_qs_routines_ir/0, xa_qs_fix_ir/1, xa_qs_prefault_ir/0, xa_air_m4b_compile_init_program_qs/3, xa_air_m4b_user_data_qs/2, xa_air_m4b_compile_init_program/3, xa_air_m4b_init_program_core/5, xa_air_m4b_bclo_target_fns/3, xa_air_m4b_merge_bclos_loop/3, xa_air_m4b_merge_bclos/2, xa_air_m4b_static_rt_roots/0, xa_air_m4b_static_rt_roots_compact/1, xa_air_m4b_generic_cli_roots/0, xa_air_m4b_exports_all_zero_p/1, xa_air_m4b_exports_has_repl_step_p/1, xa_air_m4b_tramp_mask_from_kept/4, xa_air_m4b_export_p/2, xa_air_m4b_main_export_p/1, xa_air_m4b_daemon_export_p/1, xa_air_m4b_extra_roots_opts/4, xa_air_m4b_nonjit_stubs_ir/1, xa_air_m4b_jit_err_i64_stubs/2, xa_air_m4b_jit_compat_ir/0, xa_air_m4b_dedup_refs_loop/3, xa_air_m4b_par_fused_chunk_loop/16, xa_air_m4b_no_inline_p/2, xa_air_m4b_inline_candidates/5, xa_air_m4b_inline_plan/1, xa_air_m4b_inline_private/4, xa_air_m4b_inline_safe_insts/5, xa_air_m4b_inline_returning_block/6, xa_air_m4b_inline_results/4, xa_air_m4b_inline_result_ops/2, xa_air_m4b_inline_callee_blocks/10, xa_air_m4b_inline_air_candidates/6, xa_air_m4b_inline_call_candidate/3, xa_air_m4b_inline_block/11, xa_air_m4b_inline_clones/4, xa_air_m4b_inline_post_params/3, xa_air_m4b_inline_blocks/6, xa_air_m4b_inline_air_one/3, xa_air_m4b_inline_air_fns/4, xa_air_expr_weight_loop/3, xa_air_def_weight/1, xa_air_hfn_blks_weight/4, xa_air_hfn_weight/1, xa_air_m4b_count_fns_insts/2, xa_air_wmerge_desc/3, xa_air_wmerge_pass_desc/2, xa_air_wruns_desc/3, xa_air_wmsort_runs_desc/1, xa_air_wsort_desc/1, xa_air_weight_defs_loop/2, xa_air_weight_hfns_loop/2, xa_air_lpt_min_idx/5, xa_air_lpt_assign/4, xa_air_lpt_collect/5, xa_air_lpt_strip_loads/2, xa_air_lpt_partition/2, xa_air_choose_nchunks/2, xa_air_m4b_lower_defs_par/4, xa_air_mk_lower_tasks/6, xa_air_m4b_inline_live_name/4, xa_air_m4b_inline_live_insts/5, xa_air_m4b_inline_live_blocks/5, xa_air_m4b_inline_live_fns/3, xa_air_m4b_inline_shake_fns/5, xa_air_m4b_inline_keep_ord/3, xa_air_m4b_worker_cmod/2, xa_air_m4b_par_fused_chunk/1, xa_air_m4b_unpack_fused_loop/10, xa_air_m4b_select_rt_raw/6, xa_air_m4b_select_rt_raw_indexed/7, xa_air_m4b_select_rt_raw_prep/9, xa_air_m4b_select_rt_tmpl/6, xa_air_m4b_stage2_rt_from_refs/7, xa_air_m4b_stage2_rt_prep/8, xa_air_m4b_par_vhl_chunk/1, xa_air_m4b_stage1_user/5, xa_air_m4b_stage1_user_mt/6, xa_air_m4b_stage1_user_mt_opts/7, xa_air_m4b_stage1_user_mt_fpc/8, xa_air_m4b_verify_user/1, xa_air_m4b_require_verified/1, xa_air_m4b_stage2_rt_opts/5, xa_air_m4b_jit_note_p/2, xa_air_m4b_stage3_compile/6, xa_compile_air_m4b_elf_full_prof/8, xa_air_m4b_elf_from_prep/4, xa_air_m4b_verified_cmod_elf/2, xa_air_m4b_overlap_elf/4, xa_air_m4b_jit_bi_name_p/1, xa_air_m4b_sexp_has_jit_bi_p/1, xa_air_m4b_push_elems/2, xa_air_m4b_scan_let_bnds/2, xa_air_m4b_scan_match_arms/2, xa_air_m4b_push_cond_cls/2, xa_air_m4b_push_case_cls/2, xa_air_m4b_expr_jit_scan/2, xa_air_m4b_defuns_jit_call_p/2, xa_air_m4b_pre_jit_p/1, xa_air_m4b_ops_jit_p/1, xa_air_m4b_insts_jit_p/3, xa_air_m4b_blks_jit_p/3, xa_air_m4b_hfuncs_jit_p/1, xa_air_m4b_par_fused_hfunc_chunk/1, xa_comp_rt_par_full_worker/1, xa_air_m4b_unified_worker/1, xa_air_m4b_mk_def_tasks/10, xa_air_m4b_mk_hfn_tasks/11, xa_air_m4b_chk_wave_worker/1, xa_air_m4b_rt_prep/1, xa_air_m4b_rt_prep_index/2, xa_air_m4b_static_pal_labels/1, xa_air_vec_from_loop/4, xa_air_m4b_pmap_fused/4, xa_air_m4b_tag_tasks_loop/4, xa_air_m4b_finish_unified_jit/7, xa_air_m4b_finish_hmod_par/6, xa_air_m4b_o2_inline_single_pass/3, xa_air_m4b_o2_inline_pick/3, xa_compile_air_m4b_cmod_elf/2, xa_compile_air_m4b_cmod_elf_chk/3, xa_compile_air_m4b_cmod_elf_plan/3, xa_air_m4b_finish_hmod/6, xa_air_m4b_finish_hmod_ir/7, xa_compile_air_elf_verified/10, xa_compile_air_m4b_elf_full/5, xa_compile_air_m4b_elf_packed/1, xa_compile_air_m4b_elf_o2/1, xa_compile_air_m4b_elf_contracts/1, xa_compile_air_m4b_elf_contracts_o2/1, xa_compile_air_m4b_elf_eval/1, xa_compile_air_m4b_elf/1, xa_daemon_prefix/0, xa_daemon_compile/2, xa_dump_air_m4b_image_to/4]).

%% Smallest cons-cell count shipped as a global-DAG static image; 16 packs medium quoted lists off the startup heap.
xa_qs_min_cells() ->
    16.

%% Whether the global static quote DAG totals 64Ki+ cells, the compiler-sized case `xa-qs-prefault-ir` serves.
xa_qs_prefault_p(Ncells) ->
    (Ncells >= 65536).

%% Count the cons cells of the quoted data on the work stack `stk` while every atom has a static encoding (nil,
%% numbers, strings, symbols); -1 at the first vector or map literal or other value.
xa_qs_cells_loop(Stk, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> N;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (X =:= nil orelse X =:= []) of
                true -> xa_qs_cells_loop(Rem, N);
                false -> case (is_list(X) andalso X =/= []) of
                    true -> case al_truthy(xa_qs_marker_p(al_car(X))) of
                        true -> -1;
                        false -> xa_qs_cells_loop([al_car(X) | al_cons(al_cdr(X), Rem)], al_wrap((N + 1)))
                    end;
                    false -> case (is_number(X) orelse is_float(X) orelse is_list(X) orelse is_atom(X)) of
                        true -> xa_qs_cells_loop(Rem, N);
                        false -> -1
                    end
                end
            end
    end.

%% True when quoted datum `qv` ships as a lazily unpacked static image: an encodable pair of at least
%% `xa-qs-min-cells` cells.
xa_qs_static_p(Qv) ->
    ((is_list(Qv) andalso Qv =/= []) andalso (xa_qs_cells_loop([Qv], 0) >= xa_qs_min_cells())).

%% Static quote slot labels added to the quote list `qs` in front of the pre-compile list `old`.
xa_qs_new_lbls(Qs, Old, Mod, Acc) ->
    case ((Qs =:= nil orelse Qs =:= []) orelse (Qs =:= Old)) of
        true -> Acc;
        false ->
            Ent = al_car(Qs),
            xa_qs_new_lbls(
                al_cdr(Qs),
                Old,
                Mod,
                case al_truthy(xa_qs_static_p(al_cdr(Ent))) of
                    true -> al_cons(xa_obj_sym("xq_", al_car(Ent), Mod), Acc);
                    false -> Acc
                end
            )
    end.

%% True when slot label `s` appears in `lbls`.
xa_qs_lbl_in_p(S, Lbls) ->
    case (Lbls =:= nil orelse Lbls =:= []) of
        true -> nil;
        false -> case (S =:= al_car(Lbls)) of
            true -> true;
            false -> xa_qs_lbl_in_p(S, al_cdr(Lbls))
        end
    end.

%% True when an instruction's operand list `ops` references any static quote slot in `lbls`.
xa_qs_ins_has_p(Ops, Lbls) ->
    case (not (is_list(Ops) andalso Ops =/= [])) of
        true -> nil;
        false -> case (is_list(al_car(Ops)) andalso al_truthy(xa_qs_lbl_in_p(al_car(Ops), Lbls))) of
            true -> true;
            false -> xa_qs_ins_has_p(al_cdr(Ops), Lbls)
        end
    end.

%% Rewrite one function's final IR so every instruction touching a static quote slot first runs `call xa_qs_chk`,
%% which leaves the flags and all registers intact.
xa_qs_rewrite_ir(Ir, Lbls, Acc) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Ir),
            Hit = case (is_list(Ins) andalso Ins =/= []) of
                true ->
                    xa_qs_ins_has_p(al_cdr(Ins), Lbls);
                false -> nil
            end,
            xa_qs_rewrite_ir(
                al_cdr(Ir),
                Lbls,
                al_cons(Ins, case al_truthy(Hit) of
                    true -> al_cons([9, "xa_qs_chk"], Acc);
                    false -> Acc
                end)
            )
    end.

%% Resolve non-pair, non-nil, non-small-fixnum atom `x` to `(list lbl tag qmod1 wide-m1 wide-rev1 nwide1)` for `xa-qs-hc-u`.
% local
xa_qs_atom_info(X, Qmod, WideM, WideRev, Nwide) ->
    case is_float(X) of
        true -> Pr = xa_cmod_add_quote(X, Qmod),
        [xa_obj_sym("xq_", al_car(Pr), al_cdr(Pr)), 2, al_cdr(Pr), WideM, WideRev, Nwide];
        false -> case is_number(X) of
            true -> case al_truthy(xa_fixnum_fits(X)) of
                true ->
                    Hit = maps:get(X, WideM, nil),
                    case (not (Hit =:= nil orelse Hit =:= [])) of
                        true -> [Hit, 2, Qmod, WideM, WideRev, Nwide];
                        false ->
                            Lbl = xa_obj_sym("xqw_", Nwide, Qmod),
                            [Lbl, 2, Qmod, al_put(WideM, X, Lbl), al_cons(al_cons(Lbl, (X * 8)), WideRev), al_wrap((Nwide + 1))]
                    end;
                false ->
                    Pr_1 = xa_cmod_intern_big(al_str(X), Qmod),
                    [xa_obj_sym("xbig_", al_car(Pr_1), al_cdr(Pr_1)), 2, al_cdr(Pr_1), WideM, WideRev, Nwide]
            end;
            false -> case is_list(X) of
                true -> case (al_len(X) =:= 0) of
                    true -> ["rt_val_empty_str", 2, Qmod, WideM, WideRev, Nwide];
                    false ->
                        Pr_2 = xa_cmod_intern_str(X, Qmod),
                        [xa_obj_sym("xstr_", al_car(Pr_2), al_cdr(Pr_2)), 4, al_cdr(Pr_2), WideM, WideRev, Nwide]
                end;
                false -> Low = string:lowercase(al_str(X)),
                case (Low =:= "t") of
                    true -> ["rt_val_t", 2, Qmod, WideM, WideRev, Nwide];
                    false ->
                        Pr_3 = xa_cmod_intern_sym(Low, Qmod),
                        [xa_obj_sym("xsym_", al_car(Pr_3), al_cdr(Pr_3)), 2, al_cdr(Pr_3), WideM, WideRev, Nwide]
                end
            end
        end
    end.

%% Little-endian 8-byte image word for wide fixnum `w` (may exceed fixnum range, split into two 32-bit halves).
xa_qs_word_bytes(W) ->
    case ((W >= -1152921504606846976) andalso (W =< 1152921504606846975)) of
        true -> bytes_u64(W);
        false ->
            Lo = al_mod(W, 4294967296),
            Hi = al_mod(al_div((W - Lo), 4294967296), 4294967296),
            bytes_concat([bytes_u32(Lo), bytes_u32(Hi)])
    end.

%% Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`.
% local
xa_qs_push_cell(CarW, CdrW, Acc) ->
    case (CdrW < 268435456) of
        true -> al_cons(bytes_u64((CarW bor al_wrap((CdrW bsl 32)))), Acc);
        false -> [bytes_u32(CdrW) | al_cons(bytes_u32(CarW), Acc)]
    end.

%% Fused in-place `!map`/`!vec` bottom-up DAG hash-conser for static quotes using unique `(vec)` sentinel `mark`
%% (collision-free since `xa-qs-static-p` rejects vectors), eliminating per-pair vector/HAMT copies and tag conses.
% local
% !unique: SrcM: !map, HcF: !map, HcS: !map, Misc: !vec
% -spec xa_qs_hc_u(any(), any(), any(), any(), any(), any(), map(), map(), map(), list(), any(), integer()) -> any().
xa_qs_hc_u(Sq, RootsRev, Qid, Stk, WStk, Mark, SrcM, HcF, HcS, Misc, BytesRev, Ncells) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true ->
            Roots1 = al_cons(al_cons(Qid, (al_car(WStk) bsr 3)), RootsRev),
            case (Sq =:= nil orelse Sq =:= []) of
                true ->
                    al_vec([
                        lists:reverse(Roots1),
                        al_vec([
                            al_at(Misc, 0),
                            SrcM,
                            al_at(Misc, 1),
                            al_at(Misc, 2),
                            al_at(Misc, 3),
                            al_at(Misc, 4),
                            al_at(Misc, 5),
                            HcF,
                            HcS,
                            BytesRev,
                            Ncells
                        ])
                    ]);
                false ->
                    Ent = al_car(Sq),
                    xa_qs_hc_u(
                        al_cdr(Sq),
                        Roots1,
                        al_car(Ent),
                        [al_cdr(Ent)],
                        nil,
                        Mark,
                        SrcM,
                        HcF,
                        HcS,
                        Misc,
                        BytesRev,
                        Ncells
                    )
            end;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            case (Top =:= Mark) of
                true -> CdrW = al_car(WStk),
                W1 = al_cdr(WStk),
                CarW = al_car(W1),
                W2 = al_cdr(W1),
                FastP = ((CarW < 1073741824) andalso (CdrW < 1073741824)),
                K = case al_truthy(FastP) of
                    true -> (al_wrap((CarW bsl 30)) bor CdrW);
                    false -> ((CarW * 4294967296) + CdrW)
                end,
                Hit = case al_truthy(FastP) of
                    true -> maps:get(K, HcF, nil);
                    false -> maps:get(K, HcS, nil)
                end,
                case (not (Hit =:= nil orelse Hit =:= [])) of
                    true ->
                        xa_qs_hc_u(
                            Sq,
                            RootsRev,
                            Qid,
                            Rem,
                            al_cons((al_wrap((Hit bsl 3)) bor 1), W2),
                            Mark,
                            SrcM,
                            HcF,
                            HcS,
                            Misc,
                            BytesRev,
                            Ncells
                        );
                    false ->
                        _Chk = case (Ncells >= 536870912) of
                            true -> error("xa-qs-intern-pair: DAG cell index overflow");
                            false -> nil
                        end,
                        xa_qs_hc_u(
                            Sq,
                            RootsRev,
                            Qid,
                            Rem,
                            al_cons((al_wrap((Ncells bsl 3)) bor 1), W2),
                            Mark,
                            SrcM,
                            case al_truthy(FastP) of
                                true -> al_put(HcF, K, Ncells);
                                false -> HcF
                            end,
                            case al_truthy(FastP) of
                                true -> HcS;
                                false -> al_put(HcS, K, Ncells)
                            end,
                            Misc,
                            xa_qs_push_cell(CarW, CdrW, BytesRev),
                            al_wrap((Ncells + 1))
                        )
                end;
                false -> case (is_list(Top) andalso Top =/= []) of
                    true -> xa_qs_hc_u(
                        Sq,
                        RootsRev,
                        Qid,
                        [al_car(Top) | [al_cdr(Top) | al_cons(Mark, Rem)]],
                        WStk,
                        Mark,
                        SrcM,
                        HcF,
                        HcS,
                        Misc,
                        BytesRev,
                        Ncells
                    );
                    false -> case (Top =:= nil orelse Top =:= []) of
                        true -> xa_qs_hc_u(Sq, RootsRev, Qid, Rem, al_cons(7, WStk), Mark, SrcM, HcF, HcS, Misc, BytesRev, Ncells);
                        false -> case (is_number(Top) andalso
                            (not is_float(Top)) andalso
                            (Top >= -268435456) andalso
                            (Top =< 268435455)) of
                            true -> W0 = al_wrap((Top * 8)),
                            xa_qs_hc_u(
                                Sq,
                                RootsRev,
                                Qid,
                                Rem,
                                al_cons(case (W0 < 0) of
                                    true -> (W0 + 4294967296);
                                    false -> W0
                                end, WStk),
                                Mark,
                                SrcM,
                                HcF,
                                HcS,
                                Misc,
                                BytesRev,
                                Ncells
                            );
                            false -> Info = xa_qs_atom_info(Top, al_at(Misc, 0), al_at(Misc, 3), al_at(Misc, 4), al_at(Misc, 5)),
                            Lbl = al_nth(0, Info),
                            Tag = al_nth(1, Info),
                            M1 = vec_set(
                                vec_set(vec_set(vec_set(Misc, 0, al_nth(2, Info)), 3, al_nth(3, Info)), 4, al_nth(4, Info)),
                                5,
                                al_nth(5, Info)
                            ),
                            Hit_1 = maps:get(Lbl, SrcM, nil),
                            case (not (Hit_1 =:= nil orelse Hit_1 =:= [])) of
                                true ->
                                    xa_qs_hc_u(
                                        Sq,
                                        RootsRev,
                                        Qid,
                                        Rem,
                                        al_cons((al_wrap((Hit_1 bsl 3)) bor Tag), WStk),
                                        Mark,
                                        SrcM,
                                        HcF,
                                        HcS,
                                        M1,
                                        BytesRev,
                                        Ncells
                                    );
                                false ->
                                    Idx = al_at(M1, 2),
                                    _Chk_1 = case (Idx >= 536870912) of
                                        true -> error("xa-qs-src-word: source table index overflow");
                                        false -> nil
                                    end,
                                    M2 = vec_set(vec_set(M1, 1, al_cons(Lbl, al_at(M1, 1))), 2, al_wrap((Idx + 1))),
                                    xa_qs_hc_u(
                                        Sq,
                                        RootsRev,
                                        Qid,
                                        Rem,
                                        al_cons((al_wrap((Idx bsl 3)) bor Tag), WStk),
                                        Mark,
                                        al_put(SrcM, Lbl, Idx),
                                        HcF,
                                        HcS,
                                        M2,
                                        BytesRev,
                                        Ncells
                                    )
                            end
                        end
                    end
                end
            end
    end.

%% Hash-cons every static quote of `sq` (`(qid . datum)` entries) into one shared DAG; returns `#(roots-fwd st)`.
xa_qs_images_loop(Sq, RootsRev, St) ->
    case (Sq =:= nil orelse Sq =:= []) of
        true -> al_vec([lists:reverse(RootsRev), St]);
        false ->
            Ent = al_car(Sq),
            S1 = al_at(St, 1),
            S7 = al_at(St, 7),
            S8 = al_at(St, 8),
            SrcM = case (al_len(S1) =:= 0) of
                true -> #{};
                false -> xa_air_copy_to_umap(maps:keys(S1), S1, #{})
            end,
            HcF = case (al_len(S7) =:= 0) of
                true -> #{};
                false -> xa_air_copy_to_umap(maps:keys(S7), S7, #{})
            end,
            HcS = case (al_len(S8) =:= 0) of
                true -> #{};
                false -> xa_air_copy_to_umap(maps:keys(S8), S8, #{})
            end,
            Misc = al_vec([al_at(St, 0), al_at(St, 2), al_at(St, 3), al_at(St, 4), al_at(St, 5), al_at(St, 6)]),
            xa_qs_hc_u(
                al_cdr(Sq),
                RootsRev,
                al_car(Ent),
                [al_cdr(Ent)],
                nil,
                al_vec([]),
                SrcM,
                HcF,
                HcS,
                Misc,
                al_at(St, 9),
                al_at(St, 10)
            )
    end.

%% Static quote entries of the emission-ordered quote list `rquos`, kept in order.
xa_qs_static_quos(Rquos, Acc) ->
    case (Rquos =:= nil orelse Rquos =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_qs_static_p(al_cdr(al_car(Rquos)))) of
            true -> xa_qs_static_quos(al_cdr(Rquos), al_cons(al_car(Rquos), Acc));
            false -> xa_qs_static_quos(al_cdr(Rquos), Acc)
        end
    end.

%% Build a map of static quote IDs for O(1) filtering in `xa-qs-eager-quos`.
xa_qs_qid_set(Sq, M) ->
    case (Sq =:= nil orelse Sq =:= []) of
        true -> M;
        false -> xa_qs_qid_set(al_cdr(Sq), al_put(M, al_car(al_car(Sq)), true))
    end.

%% The emission-ordered quote list `rquos` without the static entries in `sq-m`: the quotes `xa_init_program` builds.
xa_qs_eager_quos(Rquos, SqM, Acc) ->
    case (Rquos =:= nil orelse Rquos =:= []) of
        true -> lists:reverse(Acc);
        false -> case maps:is_key(al_car(al_car(Rquos)), SqM) of
            true -> xa_qs_eager_quos(al_cdr(Rquos), SqM, Acc);
            false -> xa_qs_eager_quos(al_cdr(Rquos), SqM, al_cons(al_car(Rquos), Acc))
        end
    end.

%% Prepend wide-fixnum 8-byte data slots onto reversed data accumulator `acc`.
% local
xa_qs_wide_items(Ws, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false ->
            W = al_car(Ws),
            xa_qs_wide_items(al_cdr(Ws), [[48, xa_qs_word_bytes(al_cdr(W))] | al_cons([0, al_car(W)], Acc)])
    end.

%% Prepend `(root-byte-off+1, &xq_<qid>)` pairs for each static quote onto reversed data accumulator `acc`.
% local
xa_qs_root_items(Roots, Mod, Acc) ->
    case (Roots =:= nil orelse Roots =:= []) of
        true -> Acc;
        false ->
            R = al_car(Roots),
            xa_qs_root_items(
                al_cdr(Roots),
                Mod,
                [[47, xa_obj_sym("xq_", al_car(R), Mod)] | al_cons([46, al_wrap((al_wrap((al_cdr(R) * 24)) + 1))], Acc)]
            )
    end.

%% Prepend the source table entries (labels in index order) onto `acc`.
xa_qs_src_items(Lbls, Acc) ->
    case (Lbls =:= nil orelse Lbls =:= []) of
        true -> Acc;
        false -> xa_qs_src_items(al_cdr(Lbls), al_cons([47, al_car(Lbls)], Acc))
    end.

%% User-data records for the compact global DAG (`xa_qs_state`, wide fixnums, `xa_qs_src`, `xa_qs_roots`, `xqp_all`)
%% followed by the 16-aligned `.bss` target buffer `xa_qs_cells` (moved to NOBITS by `xa-rt-bss-split`).
xa_qs_data(Roots, WideRev, Srcs, PackedBytes, Ncells, Mod) ->
    BssBytes = (al_wrap((al_wrap((Ncells * 24)) + 15)) band -16),
    lists:reverse(begin
    _Th1 = [
        [46, BssBytes],
        [46, xa_list_len(Roots)],
        [46, Ncells],
        [46, 0],
        [46, 0],
        [46, 0],
        [0, "xa_qs_state"],
        [50]
    ],
    _Th2 = xa_qs_wide_items(lists:reverse(WideRev), _Th1),
    _Th3 = al_cons([0, "xa_qs_src"], _Th2),
    _Th4 = xa_qs_src_items(Srcs, _Th3),
    _Th5 = al_cons([0, "xa_qs_roots"], _Th4),
    _Th6 = xa_qs_root_items(Roots, Mod, _Th5),
    _Th7 = al_cons([0, "xqp_all"], _Th6),
    _Th8 = al_cons([48, PackedBytes], _Th7),
    _Th9 = al_cons([51], _Th8),
    _Th10 = al_cons([0, "xa_qs_cells"], _Th9),
    al_cons([49, BssBytes], _Th10)
end).

%% Append one field unpack of `xa_qs_fix`: load u32 `[rdi+src-off]`, decode tag 1 (DAG cell), 2 (source slot),
%% 4 (static string), or sign-extended small fixnum / nil (7), and store the 64-bit value at `[rdx+dst-off]`.
xa_qs_fix_field_ir(SrcOff, DstOff, Sfx, Acc) ->
    La = (".Lxa_qs_fa" ++ Sfx),
    Lb = (".Lxa_qs_fb" ++ Sfx),
    Lc = (".Lxa_qs_fc" ++ Sfx),
    Le = (".Lxa_qs_fe" ++ Sfx),
    xa_asm(
        Acc,
        mov_rm32(0, 7, SrcOff),
        mov_rr(9, 0),
        and_ri(9, 7),
        cmp_ri(9, 1),
        jcc("ne", La),
        shr_ri(0, 3),
        imul_rri(0, 0, 24),
        add_rr(0, 6),
        add_ri(0, 1),
        jmp(Le),
        label(La),
        cmp_ri(9, 2),
        jcc("ne", Lb),
        shr_ri(0, 3),
        mov_rx64(0, 8, 0),
        mov_rm(0, 0, 0),
        jmp(Le),
        label(Lb),
        cmp_ri(9, 4),
        jcc("ne", Lc),
        shr_ri(0, 3),
        mov_rx64(0, 8, 0),
        add_ri(0, 2),
        jmp(Le),
        label(Lc),
        shl_ri(0, 32),
        sar_ri(0, 32),
        label(Le),
        mov_mr(2, DstOff, 0)
    ).

%% Raw `xa_qs_chk` / `xa_qs_fix` routines (forward IR). `xa_qs_chk` returns immediately when `[xa_qs_state]` is set;
%% otherwise it takes the spin lock at `[xa_qs_state+8]`, optionally kicks `rt_w2s_qs_pf_kick` on `xa_qs_cells`,
%% runs `xa_qs_fix` to unpack `xqp_all` into `.bss` `xa_qs_cells` and populate all `xq_*` root slots, publishes the
%% flag and unlocks while preserving flags and every register.
xa_qs_routines_ir() ->
    Pushfq = bytes_byte(156),
    Popfq = bytes_byte(157),
    A0 = xa_asm(
        nil,
        label("xa_qs_chk"),
        ascii(Pushfq),
        push(0),
        mov_rrip(0, "xa_qs_state"),
        test_rr(0, 0),
        jcc("e", ".Lxa_qs_slow"),
        pop(0),
        ascii(Popfq),
        ret(),
        label(".Lxa_qs_slow"),
        push(3),
        push(1),
        push(2),
        push(6),
        push(7),
        push(8),
        push(9),
        push(10),
        push(11),
        lea_rip(3, "xa_qs_state"),
        mov_rm(0, 3, 16),
        cmp_ri(0, 1),
        jcc("ne", ".Lxa_qs_retry"),
        mov_rgs(0, 224),
        push(0),
        mov_rr(3, 4),
        and_ri(4, -16),
        lea_rip(7, "xa_qs_state"),
        add_ri(7, 16),
        lea_rip(6, "xa_qs_cells"),
        mov_rm(2, 7, 24),
        add_rr(2, 6),
        call("rt_w2s_qs_pf_kick"),
        mov_rr(4, 3),
        pop(0),
        mov_gsr(224, 0),
        lea_rip(3, "xa_qs_state"),
        label(".Lxa_qs_retry"),
        mov_rm(0, 3, 0),
        test_rr(0, 0),
        jcc("ne", ".Lxa_qs_out"),
        mov_ri(0, 0),
        mov_ri(1, 1),
        lock_cmpxchg_mr(3, 8, 1),
        jcc("ne", ".Lxa_qs_spin"),
        mov_rm(0, 3, 0),
        test_rr(0, 0),
        jcc("ne", ".Lxa_qs_unlock"),
        call("xa_qs_fix"),
        mov_ri(0, 1),
        mov_mr(3, 0, 0),
        label(".Lxa_qs_unlock"),
        mov_ri(0, 0),
        mov_mr(3, 8, 0),
        jmp(".Lxa_qs_out"),
        label(".Lxa_qs_spin"),
        pause(),
        jmp(".Lxa_qs_retry"),
        label(".Lxa_qs_out"),
        pop(11),
        pop(10),
        pop(9),
        pop(8),
        pop(7),
        pop(6),
        pop(2),
        pop(1),
        pop(3),
        pop(0),
        ascii(Popfq),
        ret()
    ),
    xa_qs_fix_ir(A0).

%% Append leaf `xa_qs_fix` IR onto reversed accumulator `a0` and return the combined forward IR list.
%% Unpacks `xqp_all` into `.bss` `xa_qs_cells` and populates `xa_qs_roots` without touching `rsp`/`rbp`/XMM.
xa_qs_fix_ir(A0) ->
    A1 = xa_asm(
        A0,
        label("xa_qs_fix"),
        lea_rip(6, "xa_qs_cells"),
        mov_rr(2, 6),
        lea_rip(7, "xqp_all"),
        mov_rm(1, 3, 24),
        lea_rip(8, "xa_qs_src"),
        mov_ri(11, 6152),
        label(".Lxa_qs_cell"),
        test_rr(1, 1),
        jcc("e", ".Lxa_qs_roots"),
        mov_mr(2, 0, 11)
    ),
    A2 = xa_qs_fix_field_ir(4, 16, "d", xa_qs_fix_field_ir(0, 8, "a", A1)),
    lists:reverse(xa_asm(
    A2,
    add_ri(7, 8),
    add_ri(2, 24),
    sub_ri(1, 1),
    jmp(".Lxa_qs_cell"),
    label(".Lxa_qs_roots"),
    lea_rip(7, "xa_qs_roots"),
    mov_rm(1, 3, 32),
    label(".Lxa_qs_rloop"),
    test_rr(1, 1),
    jcc("e", ".Lxa_qs_done"),
    mov_rm(0, 7, 0),
    add_rr(0, 6),
    mov_rm(9, 7, 8),
    mov_mr(9, 0, 0),
    add_ri(7, 16),
    sub_ri(1, 1),
    jmp(".Lxa_qs_rloop"),
    label(".Lxa_qs_done"),
    ret()
)).

%% Startup IR run first in `xa_init_program` when the global DAG has 64Ki+ cells: it calls `rt_w2s_qs_prefault`
%% over the `.bss` cell buffer `[xa_qs_cells, xa_qs_cells + bss_bytes)`.
xa_qs_prefault_ir() ->
    lists:reverse(xa_asm(
    nil,
    lea_rip(7, "xa_qs_state"),
    add_ri(7, 16),
    lea_rip(6, "xa_qs_cells"),
    mov_rm(2, 7, 24),
    add_rr(2, 6),
    call("rt_w2s_qs_prefault")
)).

%% `xa-air-m4b-compile-init-program` for the par-fused M4b paths, whose workers rewrote every static quote slot load
%% (`xa-qs-rewrite-ir`). Returns `((cmod . sst) . qs-data)`: static quotes are hash-consed into one compact global
%% DAG unpacked lazily into `.bss` `xa_qs_cells`, while small quotes stay in `xa_init_program`.
xa_air_m4b_compile_init_program_qs(Cmod, TopFn, Sst) ->
    Qmod0 = xa_cmod_upd(Cmod, ':code', nil, ':cold', nil),
    Sq = xa_qs_static_quos(lists:reverse(xa_cmod_xcmquos(Qmod0)), nil),
    case (Sq =:= nil orelse Sq =:= []) of
        true -> [xa_air_m4b_init_program_core(Qmod0, lists:reverse(xa_cmod_xcmquos(Qmod0)), TopFn, Sst, nil)];
        false ->
            St0 = al_vec([Qmod0, #{}, nil, 0, #{}, nil, 0, #{}, #{}, nil, 0]),
            Ir = xa_qs_images_loop(Sq, nil, St0),
            St1 = al_at(Ir, 1),
            Qmod1 = al_at(St1, 0),
            Ncells = al_at(St1, 10),
            PreIr = case al_truthy(xa_qs_prefault_p(Ncells)) of
                true -> xa_qs_prefault_ir();
                false -> nil
            end,
            Eager = xa_qs_eager_quos(lists:reverse(xa_cmod_xcmquos(Qmod1)), xa_qs_qid_set(Sq, #{}), nil),
            Ipr = xa_air_m4b_init_program_core(Qmod1, Eager, TopFn, Sst, PreIr),
            Sst2 = xa_stream_add_ir(xa_qs_routines_ir(), 4194304, al_cdr(Ipr)),
            Packed = bytes_concat(lists:reverse(al_at(St1, 9))),
            al_cons(al_cons(al_car(Ipr), Sst2), xa_qs_data(al_at(Ir, 0), al_at(St1, 5), lists:reverse(al_at(St1, 2)), Packed, Ncells, Qmod1))
    end.

%% Build pooled AOT data, then append the separately laid-out static quote images when present.
xa_air_m4b_user_data_qs(Mod, Qsd) ->
    Data = xa_build_user_data_pooled(Mod),
    case (Qsd =:= nil orelse Qsd =:= []) of
        true -> Data;
        false -> xa_append_fast(Data, Qsd)
    end.

%% Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
xa_air_m4b_compile_init_program(Cmod, TopFn, Sst) ->
    Qmod0 = xa_cmod_upd(Cmod, ':code', nil, ':cold', nil),
    xa_air_m4b_init_program_core(Qmod0, lists:reverse(xa_cmod_xcmquos(Qmod0)), TopFn, Sst, nil).

%% Init program body over the code-reset module `qmod0`, building the emission-ordered quotes `rquos`; the forward
%% IR `pre-ir` runs right after the prologue, before symbol interning.
xa_air_m4b_init_program_core(Qmod0, Rquos, TopFn, Sst, PreIr) ->
    Initregs = [3, 14, 15],
    Ctx0 = make_xa_fnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, Initregs, 0, nil),
    case (xa_list_len(Rquos) >= 16) of
        true ->
            Pi = xa_init_preintern_quotes(Rquos, 0, 0, 0, nil, Qmod0),
            Maxs = al_nth(0, Pi),
            Totw = al_nth(1, Pi),
            Wquos = al_nth(2, Pi),
            Smod2 = al_nth(3, Pi),
            Nslots0 = (3 + Maxs),
            Nslots = case ((Nslots0 band 1) =:= 0) of
                true -> al_wrap((Nslots0 + 1));
                false -> Nslots0
            end,
            Objpfx = xa_cmod_xcmobjpfx(Smod2),
            Pbuf0 = xa_asm(nil, label("xa_init_program")),
            Pbuf1 = xa_rt_pro_with(Nslots, 0, Pbuf0),
            Pbuf2 = xa_init_syms_buf(lists:reverse(xa_cmod_xcmsymord(Smod2)), Objpfx, xa_rev_prepend(PreIr, Pbuf1)),
            Pbuf3 = xa_init_bigs_buf(lists:reverse(xa_cmod_xcmbigord(Smod2)), Objpfx, Pbuf2),
            Sst1 = xa_stream_add_ir(xa_peephole_for_mod(lists:reverse(Pbuf3), Smod2), 4194304, Sst),
            Sst2 = xa_init_stream_par_quotes(Wquos, Rquos, Totw, 0, xa_cmod_o2_p(Smod2), Smod2, 4194304, Sst1),
            Fbuf = xa_asm(nil, call("rt_freeze_const_globals")),
            Topcode = case al_null(xa_cmod_xcmtops(Smod2)) of
                true -> nil;
                false -> xa_asm(nil, call(("xfn_" ++ TopFn)))
            end,
            Tpr = xa_emit_init_topcode(Topcode, true, Smod2, Fbuf),
            Smod2b = al_cdr(Tpr),
            Tbuf = xa_rt_epi_onto(al_car(Tpr)),
            Sst3 = xa_stream_add_ir(xa_peephole_for_mod(lists:reverse(Tbuf), Smod2b), 4194304, Sst2),
            Smod3 = xa_cmod_upd(Smod2b, ':code', nil),
            al_cons(Smod3, Sst3);
        false ->
            Rq = xa_init_quotes_loop(Rquos, Ctx0, Qmod0),
            Ctx2 = al_car(Rq),
            Qmod1 = al_cdr(Rq),
            Quocode = lists:reverse(xa_cmod_xcmcode(Qmod1)),
            Smod2_1 = xa_cmod_upd(Qmod1, ':code', nil),
            Objpfx_1 = xa_cmod_xcmobjpfx(Smod2_1),
            Nslots0_1 = (3 + xa_fnctx_xfcmaxslot(Ctx2)),
            Nslots_1 = case ((Nslots0_1 band 1) =:= 0) of
                true -> al_wrap((Nslots0_1 + 1));
                false -> Nslots0_1
            end,
            Buf = xa_asm(nil, label("xa_init_program")),
            Buf_1 = xa_rt_pro_with(Nslots_1, 0, Buf),
            Buf_2 = xa_init_syms_buf(lists:reverse(xa_cmod_xcmsymord(Smod2_1)), Objpfx_1, xa_rev_prepend(PreIr, Buf_1)),
            Buf_3 = xa_init_bigs_buf(lists:reverse(xa_cmod_xcmbigord(Smod2_1)), Objpfx_1, Buf_2),
            Buf_4 = xa_rev_prepend(Quocode, Buf_3),
            Buf_5 = xa_asm(Buf_4, call("rt_freeze_const_globals")),
            Topcode_1 = case al_null(xa_cmod_xcmtops(Smod2_1)) of
                true -> nil;
                false -> xa_asm(nil, call(("xfn_" ++ TopFn)))
            end,
            Tpr_1 = xa_emit_init_topcode(Topcode_1, true, Smod2_1, Buf_5),
            Smod2b_1 = al_cdr(Tpr_1),
            Buf_6 = xa_rt_epi_onto(al_car(Tpr_1)),
            Opt = xa_peephole_for_mod(lists:reverse(Buf_6), Smod2b_1),
            Sst2_1 = xa_stream_add_ir(Opt, 4194304, Sst),
            Smod3_1 = xa_cmod_upd(Smod2b_1, ':code', nil),
            al_cons(Smod3_1, Sst2_1)
    end.

%% Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
xa_air_m4b_bclo_target_fns(Refs, Tbl, Acc) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Acc;
        false ->
            Hit = xa_sb_get(al_car(Refs), Tbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_air_m4b_bclo_target_fns(al_cdr(Refs), Tbl, Acc);
                false -> xa_air_m4b_bclo_target_fns(al_cdr(Refs), Tbl, al_cons(al_nth(0, al_cdr(Hit)), Acc))
            end
    end.

%% Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
xa_air_m4b_merge_bclos_loop(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            case al_null(xa_sb_get(X, Seen)) of
                true -> xa_air_m4b_merge_bclos_loop(al_cdr(Xs), xa_sb_put(X, true, Seen), al_cons(X, Acc));
                false -> xa_air_m4b_merge_bclos_loop(al_cdr(Xs), Seen, Acc)
            end
    end.

%% Merge two builtin-closure reference lists without duplicates.
xa_air_m4b_merge_bclos(A, B) ->
    xa_air_m4b_merge_bclos_loop(xa_append_fast(A, B), #{}, nil).

%% Runtime functions the fixed M4b trampolines, startup and CLI paths call in every static ELF, whatever the program.
xa_air_m4b_static_rt_roots() ->
    [
        "rt_gc_run",
        "rt_intern_buf",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_arity_clo",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth",
        "rt_fatal_str",
        "rt_b_vec",
        "rt_arena_unwind_to",
        "rt_arena_unwind_to_depth",
        "rt_sigaction_ign_pipe",
        "rt_init_main_stk",
        "rt_w1s_init_heap",
        "rt_freeze_const_globals",
        "rt_find_export",
        "rt_write_cstr",
        "rt_write_all",
        "rt_w1s_str_from_cstr",
        "rt_b_cons",
        "rt_b_reverse",
        "rt_prim_oob",
        "rt_sb_stack_err",
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_cli_env_telemetry",
        "rt_print_profile"
    ].

%% Minimal startup roots for compact shaken static ELFs (`dd-p` adds `m4b_parse_cli_dashdash` deps when `cli-args` is live).
xa_air_m4b_static_rt_roots_compact(DdP) ->
    Base = [
        "rt_intern_buf",
        "rt_freeze_const_globals",
        "rt_sigaction_ign_pipe",
        "rt_init_main_stk",
        "rt_w1s_init_heap",
        "rt_find_export",
        "rt_write_cstr",
        "rt_write_all",
        "rt_cli_env_telemetry",
        "rt_print_profile",
        "rt_fatal_str",
        "rt_call_clo"
    ],
    case al_truthy(DdP) of
        true -> ["rt_w1s_str_from_cstr" | al_cons("rt_b_cons", Base)];
        false -> Base
    end.

%% Runtime calls only the generic startup dispatcher emits; an exported xa-cli-main already owns argument handling.
xa_air_m4b_generic_cli_roots() ->
    [
        "rt_cstr_to_num",
        "rt_b_parse_lisp",
        "rt_cli_args_list",
        "rt_apply_list",
        "rt_w1s_str_from_cstr",
        "rt_b_cons",
        "rt_b_reverse",
        "rt_cli_file_arg",
        "rt_cli_aln_file_arg",
        "rt_cli_aln_manifest",
        "rt_cli_validate_flags",
        "rt_cli_run_repl",
        "rt_cli_run_comp_daemon",
        "rt_cli_emit_result"
    ].

%% Check every exported function in `names` against `funs`: mode `'zero` requires arity == 0, `'repl` checks arity == 2 or -1.
% local
xa_air_m4b_exports_arity_loop(Names, Cmod, Funs, Mode) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> (Mode =:= zero);
        false ->
            Nm = al_car(Names),
            case (not al_truthy(xa_air_m4b_export_p(Cmod, Nm))) of
                true -> xa_air_m4b_exports_arity_loop(al_cdr(Names), Cmod, Funs, Mode);
                false ->
                    Rec = xa_sb_get_val(Nm, Funs),
                    Ar = case (is_list(Rec) andalso Rec =/= []) of
                        true -> al_nth(1, Rec);
                        false -> -1
                    end,
                    case (Mode =:= zero) of
                        true -> case (is_number(Ar) andalso (Ar =:= 0)) of
                            true -> xa_air_m4b_exports_arity_loop(al_cdr(Names), Cmod, Funs, Mode);
                            false -> nil
                        end;
                        false -> case (is_number(Ar) andalso ((Ar =:= 2) orelse (Ar =:= -1))) of
                            true -> true;
                            false -> xa_air_m4b_exports_arity_loop(al_cdr(Names), Cmod, Funs, Mode)
                        end
                    end
            end
    end.

%% True when every exported function in `cmod` has fixed arity 0 (so CLI argument flags cannot invoke any export).
xa_air_m4b_exports_all_zero_p(Cmod) ->
    case (not (Cmod =:= nil orelse Cmod =:= [])) of
        true ->
            xa_air_m4b_exports_arity_loop(xa_cmod_xcmfunord(Cmod), Cmod, xa_cmod_xcmfuns(Cmod), zero);
        false -> nil
    end.

%% True when at least one exported function in `cmod` can serve as a 2-arg `--repl-step` handler (arity 2 or variadic).
xa_air_m4b_exports_has_repl_step_p(Cmod) ->
    case (not (Cmod =:= nil orelse Cmod =:= [])) of
        true ->
            xa_air_m4b_exports_arity_loop(xa_cmod_xcmfunord(Cmod), Cmod, xa_cmod_xcmfuns(Cmod), repl);
        false -> nil
    end.

%% Compute the shaken x86-64 trampoline bitmask from `cli-main-p`, kept runtime set `rt-kept`, `u-refs`, and `bclo-refs0`.
xa_air_m4b_tramp_mask_from_kept(CliMainP, RtKept, URefs, BcloRefs0) ->
    M0 = case al_truthy(CliMainP) of
        true -> 1;
        false -> 0
    end,
    M1 = case al_truthy(xa_sb_has_p("rt_gc_run", RtKept)) of
        true -> (M0 bor 2);
        false -> M0
    end,
    TryP = case xa_sb_has_p("rt_b_xa_try", RtKept) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_air_rt_refs_use_try_p(URefs) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xa_sb_has_p("rt_w2p_try_fresh_arena", RtKept) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            xa_sb_has_p("rt_w2p_exec_future_inline_try", RtKept)
                    end
            end
    end,
    CatchP = case (not al_truthy(TryP)) of
        true ->
            case xa_sb_has_p("rt_catch_barrier", RtKept) of
                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                _ ->
                    case xa_sb_has_p("rt_unwind_return", RtKept) of
                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                        _ ->
                            case xa_sb_has_p("rt_bad_ret", RtKept) of
                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                _ ->
                                    case xa_sb_has_p("rt_w2p_call_clo_barrier", RtKept) of
                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                        _ ->
                                            case xa_air_rt_in_list_p("rt_catch_barrier", URefs) of
                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                _ ->
                                                    xa_air_rt_in_list_p("rt_unwind_return", URefs)
                                            end
                                    end
                            end
                    end
            end;
        false -> nil
    end,
    M2 = case al_truthy(TryP) of
        true -> (M1 bor 4);
        false -> case al_truthy(CatchP) of
            true -> (M1 bor 1024);
            false -> M1
        end
    end,
    M3 = case (al_truthy(xa_sb_has_p("rt_clone_thread", RtKept)) orelse
        al_truthy(xa_sb_has_p("rt_pal_spawn_thread", RtKept)) orelse
        al_truthy(xa_sb_has_p("rt_pal_thread_spawn", RtKept))) of
        true -> (M2 bor 8);
        false -> M2
    end,
    M4 = case (al_truthy(xa_sb_has_p("rt_tail_guard", RtKept)) orelse
        al_truthy(xa_sb_has_p("rt_tail_guard_chk", RtKept)) orelse
        al_truthy(xa_air_rt_in_list_p("rt_tail_guard", URefs))) of
        true -> (M3 bor 32);
        false -> M3
    end,
    M5 = case (al_truthy(xa_sb_has_p("rt_call_clo_vec", RtKept)) orelse
        al_truthy(xa_sb_has_p("rt_b_apply", RtKept)) orelse
        al_truthy(xa_sb_has_p("rt_w1s_apply", RtKept)) orelse
        al_truthy(xa_sb_has_p("rt_apply_list", RtKept)) orelse
        al_truthy(xa_sb_has_p("rt_apply_list_plain", RtKept)) orelse
        al_truthy(xa_sb_has_p("rt_w2p_task_vec_entry", RtKept)) orelse
        al_truthy(xa_sb_has_p("rt_call_clo_task_vec", RtKept))) of
        true -> (M4 bor 64);
        false -> M4
    end,
    M6 = case (al_truthy(xa_sb_has_p("rt_b_cli_args", RtKept)) orelse
        al_truthy(xa_air_rt_in_list_p("rt_b_cli_args", URefs)) orelse
        al_truthy(xa_air_rt_in_list_p("rt_clo_cli_args", BcloRefs0))) of
        true -> (M5 bor 128);
        false -> M5
    end,
    SbljP = case TryP of
        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
        _ ->
            case xa_sb_has_p("rt_fatal_str", RtKept) of
                AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                _ ->
                    case xa_sb_has_p("rt_b_error", RtKept) of
                        AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                        _ ->
                            case xa_sb_has_p("rt_w2s_error_uncaught", RtKept) of
                                AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                _ ->
                                    case xa_sb_has_p("rt_sb_longjmp", RtKept) of
                                        AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                        _ ->
                                            case xa_sb_has_p("rt_jit_invoke_tramp", RtKept) of
                                                AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                _ ->
                                                    xa_sb_has_p("rt_w2p_actor_catch", RtKept)
                                            end
                                    end
                            end
                    end
            end
    end,
    M7 = case al_truthy(SbljP) of
        true -> (M6 bor 256);
        false -> M6
    end,
    case (al_truthy(xa_sb_has_p("rt_crc32c_raw", RtKept)) orelse
        al_truthy(xa_sb_has_p("rt_crc32c_hw", RtKept))) of
        true -> (M7 bor 512);
        false -> M7
    end.

%% Prove the startup lookup for export name `nm` succeeds using the exact export rules of `xa-build-user-data`.
xa_air_m4b_export_p(Cmod, Nm) ->
    case al_truthy(xa_sb_has_p(Nm, xa_cmod_xcmfuns(Cmod))) of
        true ->
            case al_truthy(xa_str_in_list_p(Nm, xa_cmod_xcmfunord(Cmod))) of
                true ->
                    begin
                        Exps = xa_cmod_xcmexports(Cmod),
                        case (Exps =:= nil orelse Exps =:= []) of
                            true -> al_null(xa_sb_get_val(Nm, xa_cmod_xcmlocals(Cmod)));
                            false -> xa_str_in_list_p(Nm, Exps)
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Prove the startup lookup succeeds using the same export rules as xa-build-user-data, not mere name presence.
xa_air_m4b_main_export_p(Cmod) ->
    xa_air_m4b_export_p(Cmod, "xa-cli-main").

%% True when `cmod` exports both `--compile-daemon` hooks (`xa-daemon-prefix` and `xa-daemon-compile`).
xa_air_m4b_daemon_export_p(Cmod) ->
    case al_truthy(xa_air_m4b_export_p(Cmod, "xa-daemon-prefix")) of
        true ->
            xa_air_m4b_export_p(Cmod, "xa-daemon-compile");
        false -> nil
    end.

%% Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
xa_air_m4b_extra_roots_opts(Cmod, BcloRefs, BcloTbl, UsesJitP) ->
    Base = xa_air_m4b_static_rt_roots(),
    R0a = case al_truthy(xa_air_m4b_main_export_p(Cmod)) of
        true -> Base;
        false -> xa_rev_prepend(xa_air_m4b_generic_cli_roots(), Base)
    end,
    R0 = case al_truthy(UsesJitP) of
        true -> ["rt_sandbox_worker_main" | ["rt_w2s_jit_cli_exec" | al_cons("rt_w2s_jit_cli_cleanup", R0a)]];
        false -> R0a
    end,
    _Th1 = case al_null(xa_cmod_xcmbigord(Cmod)) of
        true -> R0;
        false -> al_cons("rt_cstr_to_num", R0)
    end,
    _Th2 = xa_air_rt_scan_quos_roots(xa_cmod_xcmquos(Cmod), nil, _Th1),
    xa_air_m4b_bclo_target_fns(BcloRefs, BcloTbl, _Th2).

%% True when the shaken runtime retains any SHA-256 routine that calls `rt_sha256_blocks_shani`.
% local
xa_rt_shani_needed_p(RtNames) ->
    xa_air_m4b_rt_shani_needed_p(RtNames).

%% Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
%% `rt-names` is the name -> t membership map of the kept runtime routines.
xa_air_m4b_nonjit_stubs_ir(RtNames) ->
    A0 = nil,
    A1 = case al_null(xa_sb_has_p("rt_sandbox_worker_main", RtNames)) of
        true -> xa_asm(A0, label("rt_sandbox_worker_main"), mov_ri(7, 1), mov_ri(0, 231), syscall());
        false -> A0
    end,
    A2 = case (not (al_truthy(xa_sb_has_p("rt_w2s_jit_cli_exec", RtNames)) orelse
        al_truthy(xa_sb_has_p("rt_aot_jit_cli_exec", RtNames)))) of
        true -> xa_asm(A1, label("rt_w2s_jit_cli_exec"), mov_ri(7, 1), mov_ri(0, 231), syscall());
        false -> A1
    end,
    A3 = case al_null(xa_sb_has_p("rt_w2s_jit_cli_cleanup", RtNames)) of
        true -> xa_asm(A2, label("rt_w2s_jit_cli_cleanup"), ret());
        false -> A2
    end,
    Base = lists:reverse(xa_air_m4b_standalone_jit_stubs(xa_air_rt_standalone_jit_alts(), RtNames, A3)),
    WithShani = case al_truthy(xa_rt_shani_needed_p(RtNames)) of
        true -> xa_append_fast(Base, lists:reverse(xa_air_m4b_tramp_shani_only_ir(nil)));
        false -> Base
    end,
    WithAead = case al_truthy(xa_rt_aead_needed_p(RtNames)) of
        true -> xa_append_fast(WithShani, xa_rt_aead_x64_ir());
        false -> WithShani
    end,
    WithEcc = case al_truthy(xa_rt_ecc_needed_p(RtNames)) of
        true -> xa_append_fast(WithAead, xa_rt_ecc_x64_ir());
        false -> WithAead
    end,
    WithModexp = case al_truthy(xa_rt_modexp_needed_p(RtNames)) of
        true -> xa_append_fast(WithEcc, xa_rt_modexp_x64_ir());
        false -> WithEcc
    end,
    case al_truthy(xa_rt_ffi_bmi2_needed_p(RtNames)) of
        true -> xa_append_fast(WithModexp, xa_rt_ffi_bmi2_x64_ir());
        false -> WithModexp
    end.

%% Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
xa_air_m4b_jit_err_i64_stubs(I, Acc) ->
    case (I > 15) of
        true -> Acc;
        false ->
            xa_air_m4b_jit_err_i64_stubs(
                (I + 1),
                xa_asm(Acc, label(("rt_err_i64_r" ++ al_str(I))), jmp("rt_err_not_num"))
            )
    end.

%% Emit JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) and AEAD + ECC HW leaves for M4b.
xa_air_m4b_jit_compat_ir() ->
    xa_append_fast(
        lists:reverse(xa_air_m4b_jit_err_i64_stubs(
            0,
            xa_asm(
                nil,
                label("rt_bytes_notstr"),
                jmp("rt_err_not_str"),
                label("rt_f64_xmm0_to_int"),
                movq_rx(1, 0),
                shr_ri(1, 52),
                and_ri(1, 2047),
                cmp_ri(1, 2047),
                jcc("e", "rt_err_type"),
                cvttsd2si_rx(7, 0),
                mov_ri(1, 1),
                shl_ri(1, 63),
                cmp_rr(7, 1),
                jcc("ne", "rt_i64_to_val"),
                movq_rx(1, 0),
                mov_ri(2, 50144),
                shl_ri(2, 48),
                cmp_rr(1, 2),
                jcc("ne", "rt_err_type"),
                jmp("rt_i64_to_val")
            )
        )),
        xa_append_fast(
            lists:reverse(xa_air_m4b_tramp_shani_only_ir(nil)),
            xa_append_fast(
                xa_rt_aead_x64_ir(),
                xa_append_fast(xa_rt_ecc_x64_ir(), xa_append_fast(xa_rt_modexp_x64_ir(), xa_rt_ffi_bmi2_x64_ir()))
            )
        )
    ).

%% Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
xa_air_m4b_dedup_refs_loop(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Seen, Acc);
        false ->
            X = al_car(Xs),
            case (is_list(X) andalso al_null(xa_sb_get(X, Seen))) of
                true -> xa_air_m4b_dedup_refs_loop(al_cdr(Xs), xa_sb_put(X, true, Seen), al_cons(X, Acc));
                false -> xa_air_m4b_dedup_refs_loop(al_cdr(Xs), Seen, Acc)
            end
    end.

%% Scan newly prepended prefix `[cur .. stop)` of a bclo accumulator for full-runtime references in O(delta).
% local
xa_air_m4b_any_full_rt_until_p(Cur, Stop) ->
    case ((Cur =:= nil orelse Cur =:= []) orelse (Cur =:= Stop)) of
        true -> nil;
        false -> case al_truthy(xa_air_m4b_full_runtime_ref_p(al_car(Cur))) of
            true -> true;
            false -> xa_air_m4b_any_full_rt_until_p(al_cdr(Cur), Stop)
        end
    end.

%% Lower one fused worker chunk `hfuncs` through H-opt -> H2L -> L-opt -> optional `--profile` fid tag,
%% collecting runtime-shaker refs, builtin-closure refs, and JIT usage while returning `(list lfuncs jit bseen bacc rt-acc)`.
% local
xa_air_m4b_par_fused_lower_loop(Hfuncs, DataKinds, BcloTbl, JitP, BcloSeen, BcloAcc, RtSeen, RtAcc, Pctx, KdCtx, Acc) ->
    case (Hfuncs =:= nil orelse Hfuncs =:= []) of
        true -> [lists:reverse(Acc), JitP, BcloSeen, BcloAcc, RtAcc];
        false ->
            It = al_car(Hfuncs),
            Afn3 = case (al_car(It) =:= 'ptw-l') of
                true -> xa_air_opt_l_fn_post(xa_air_opt_kd_apply_one(al_cdr(It), KdCtx));
                false ->
                    xa_air_opt_l_fn(
                        xa_air_opt_kd_apply_one(
                            xa_air_h2l_fn_with_data(xa_air_opt_h_fn_dk(It, DataKinds), DataKinds),
                            KdCtx
                        )
                    )
            end,
            Afn4 = case (Pctx =:= nil orelse Pctx =:= []) of
                true -> Afn3;
                false -> xa_air_attach_prof_fid_one(Afn3, al_car(Pctx), al_cdr(Pctx))
            end,
            Blks = xa_air_fn_blocks(Afn3),
            Nb = xa_air_v_nblks(Blks),
            FnRefs = case al_truthy(JitP) of
                true -> nil;
                false -> xa_air_rt_shake_scan_blks(Blks, 0, Nb, nil)
            end,
            Br = case al_truthy(JitP) of
                true -> al_cons(BcloSeen, BcloAcc);
                false -> xa_air_rt_collect_blks_bclos(Blks, 0, Nb, BcloTbl, BcloSeen, BcloAcc)
            end,
            NbSeen = al_car(Br),
            NbAcc = al_cdr(Br),
            Jit1 = case JitP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_air_rt_jit_fn_name_p(xa_air_fn_name(Afn3)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xa_air_m4b_any_full_runtime_ref_p(FnRefs) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    xa_air_m4b_any_full_rt_until_p(NbAcc, BcloAcc)
                            end
                    end
            end,
            Rr = case al_truthy(Jit1) of
                true -> al_cons(RtSeen, RtAcc);
                false -> xa_air_m4b_dedup_refs_loop(FnRefs, RtSeen, RtAcc)
            end,
            xa_air_m4b_par_fused_lower_loop(
                al_cdr(Hfuncs),
                DataKinds,
                BcloTbl,
                Jit1,
                NbSeen,
                NbAcc,
                al_car(Rr),
                al_cdr(Rr),
                Pctx,
                KdCtx,
                al_cons(Afn4, Acc)
            )
    end.

%% Compile and stream already-lowered chunk `lfuncs` with chunk-wide GC and no-heap-regs facts.
% local
xa_air_m4b_par_fused_be_loop(Lfuncs, FnLblMap, DataMap, Mod, Sst, Sdefs, Target, NogcFns, NhrCtx) ->
    case (Lfuncs =:= nil orelse Lfuncs =:= []) of
        true -> [Mod, Sst, Sdefs];
        false ->
            Res = xa_be_x64_compile_fn_with_facts_nhr(
                al_car(Lfuncs),
                FnLblMap,
                DataMap,
                Mod,
                nil,
                nil,
                Target,
                nil,
                NogcFns,
                NhrCtx
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewMod = al_nth(1, Payload),
                    Opt0 = xa_peephole_o2(IrList),
                    Qsl = xa_qs_new_lbls(xa_cmod_xcmquos(NewMod), xa_cmod_xcmquos(Mod), NewMod, nil),
                    Opt = case (Qsl =:= nil orelse Qsl =:= []) of
                        true -> Opt0;
                        false -> xa_qs_rewrite_ir(Opt0, Qsl, nil)
                    end,
                    Streamed = xa_par_stream_fn(Opt, Sst, Sdefs),
                    Nsst = al_car(Streamed),
                    Nsdefs = al_cdr(Streamed),
                    xa_air_m4b_par_fused_be_loop(
                        al_cdr(Lfuncs),
                        FnLblMap,
                        DataMap,
                        xa_par_reset_code(NewMod),
                        Nsst,
                        Nsdefs,
                        Target,
                        NogcFns,
                        NhrCtx
                    )
            end
    end.

%% Streaming 1-pass fused M4b worker loop for large chunks (>32 fns): drops each AIR-L function immediately after
%% codegen so nursery/GC pressure stays O(1), while still unlocking local no-heap-regs via a hoisted target descriptor.
% local
xa_air_m4b_par_fused_stream_loop(Hfuncs, DataKinds, FnLblMap, DataMap, BcloTbl, Mod, Sst, Sdefs, Target, NhrCtx, JitP, BcloSeen, BcloAcc, RtSeen, RtAcc, Pctx, KdCtx) ->
    case (Hfuncs =:= nil orelse Hfuncs =:= []) of
        true -> [Mod, Sst, Sdefs, JitP, BcloSeen, BcloAcc, RtAcc];
        false ->
            It = al_car(Hfuncs),
            Afn3 = case (al_car(It) =:= 'ptw-l') of
                true -> xa_air_opt_l_fn_post(xa_air_opt_kd_apply_one(al_cdr(It), KdCtx));
                false ->
                    xa_air_opt_l_fn(
                        xa_air_opt_kd_apply_one(
                            xa_air_h2l_fn_with_data(xa_air_opt_h_fn_dk(It, DataKinds), DataKinds),
                            KdCtx
                        )
                    )
            end,
            Afn4 = case (Pctx =:= nil orelse Pctx =:= []) of
                true -> Afn3;
                false -> xa_air_attach_prof_fid_one(Afn3, al_car(Pctx), al_cdr(Pctx))
            end,
            Blks = xa_air_fn_blocks(Afn3),
            Nb = xa_air_v_nblks(Blks),
            FnRefs = case al_truthy(JitP) of
                true -> nil;
                false -> xa_air_rt_shake_scan_blks(Blks, 0, Nb, nil)
            end,
            Br = case al_truthy(JitP) of
                true -> al_cons(BcloSeen, BcloAcc);
                false -> xa_air_rt_collect_blks_bclos(Blks, 0, Nb, BcloTbl, BcloSeen, BcloAcc)
            end,
            NbSeen = al_car(Br),
            NbAcc = al_cdr(Br),
            Jit1 = case JitP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_air_rt_jit_fn_name_p(xa_air_fn_name(Afn3)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xa_air_m4b_any_full_runtime_ref_p(FnRefs) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    xa_air_m4b_any_full_rt_until_p(NbAcc, BcloAcc)
                            end
                    end
            end,
            Rr = case al_truthy(Jit1) of
                true -> al_cons(RtSeen, RtAcc);
                false -> xa_air_m4b_dedup_refs_loop(FnRefs, RtSeen, RtAcc)
            end,
            Res = xa_be_x64_compile_fn_with_facts_nhr(
                Afn4,
                FnLblMap,
                DataMap,
                Mod,
                nil,
                nil,
                Target,
                nil,
                nil,
                NhrCtx
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewMod = al_nth(1, Payload),
                    Opt0 = xa_peephole_o2(IrList),
                    Qsl = xa_qs_new_lbls(xa_cmod_xcmquos(NewMod), xa_cmod_xcmquos(Mod), NewMod, nil),
                    Opt = case (Qsl =:= nil orelse Qsl =:= []) of
                        true -> Opt0;
                        false -> xa_qs_rewrite_ir(Opt0, Qsl, nil)
                    end,
                    Streamed = xa_par_stream_fn(Opt, Sst, Sdefs),
                    Nsst = al_car(Streamed),
                    Nsdefs = al_cdr(Streamed),
                    xa_air_m4b_par_fused_stream_loop(
                        al_cdr(Hfuncs),
                        DataKinds,
                        FnLblMap,
                        DataMap,
                        BcloTbl,
                        xa_par_reset_code(NewMod),
                        Nsst,
                        Nsdefs,
                        Target,
                        NhrCtx,
                        Jit1,
                        NbSeen,
                        NbAcc,
                        al_car(Rr),
                        al_cdr(Rr),
                        Pctx,
                        KdCtx
                    )
            end
    end.

%% Fused M4b worker inner loop: uses 2-pass chunk-wide nogc/no-heap-regs GFP for small chunks (<=32 fns) and
%% 1-pass zero-retention streaming with hoisted local no-heap-regs for large chunks.
xa_air_m4b_par_fused_chunk_loop(Hfuncs, DataKinds, FnLblMap, DataMap, BcloTbl, Mod, Sst, Sdefs, Target, JitP, BcloSeen, BcloAcc, RtSeen, RtAcc, Pctx, KdCtx) ->
    case (xa_list_len(Hfuncs) > 32) of
        true ->
            xa_air_m4b_par_fused_stream_loop(
                Hfuncs,
                DataKinds,
                FnLblMap,
                DataMap,
                BcloTbl,
                Mod,
                Sst,
                Sdefs,
                Target,
                al_cons(local, xa_air_ra_target_x64_for_nhr(Target)),
                JitP,
                BcloSeen,
                BcloAcc,
                RtSeen,
                RtAcc,
                Pctx,
                KdCtx
            );
        false ->
            Lr = xa_air_m4b_par_fused_lower_loop(
                Hfuncs,
                DataKinds,
                BcloTbl,
                JitP,
                BcloSeen,
                BcloAcc,
                RtSeen,
                RtAcc,
                Pctx,
                KdCtx,
                nil
            ),
            Lfuncs = al_nth(0, Lr),
            NogcFns = xa_be_x64_compute_nogc_fns(Lfuncs),
            NhrCtx = xa_be_x64_mk_nhr_ctx(Lfuncs, Target),
            Br = xa_air_m4b_par_fused_be_loop(Lfuncs, FnLblMap, DataMap, Mod, Sst, Sdefs, Target, NogcFns, NhrCtx),
            [
                al_nth(0, Br),
                al_nth(1, Br),
                al_nth(2, Br),
                al_nth(1, Lr),
                al_nth(2, Lr),
                al_nth(3, Lr),
                al_nth(4, Lr)
            ]
    end.

%% Whether source-level instrumentation requires preserving M4b calls as written.
xa_air_m4b_no_inline_p(Cmod, Prof) ->
    case Prof of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_cmod_trace_fn(Cmod) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_cmod_contracts_p(Cmod)
            end
    end.

%% Find private inlinees using the -O2 inliner's 95-node AST screen, without admitting a self-recursive peel.
xa_air_m4b_inline_candidates(Names, Funs, Counts, Utbl, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Name = al_car(Names),
            Count = xa_o2_cc_get(Name, Counts),
            Rec = xa_sb_get_val(Name, Funs),
            Body = al_nth(3, Rec),
            Uniq = al_cdr(xa_uq_utbl_get(Name, Utbl)),
            Cost = case ((Count > 0) andalso
                (Count =< 3) andalso
                (al_nth(1, Rec) =< 6) andalso
                (is_list(Body) andalso Body =/= []) andalso
                al_null(al_cdr(Body)) andalso
                (Uniq =:= nil orelse Uniq =:= [])) of
                true -> xa_o2_inline_ast_loop(Body, Name, Funs, 0, 0, 0);
                false -> nil
            end,
            xa_air_m4b_inline_candidates(
                al_cdr(Names),
                Funs,
                Counts,
                Utbl,
                case (al_truthy(Cost) andalso
                    (al_nth(1, Cost) =:= 0) andalso
                    ((Count =:= 1) orelse (al_car(Cost) =< 35))) of
                    true -> al_put(Acc, Name, Count);
                    false -> Acc
                end
            )
    end.

%% Thin inlinee screen over every definition the private screen did not pick: called at least once, non-recursive, at
%% most 8 parameters, none unique, and a single-form body of at most 16 AST nodes (accessor-style getters and the thin
%% wrappers a module exports over its private kernels). Maps a private name to 0 and any other name to -1; the lowered
%% body must still fit the thin AIR budget (`xa-air-m4b-thin-fits-p`).
% local
xa_air_m4b_inline_thin_cands(Names, Funs, Counts, Utbl, Privs, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Name = al_car(Names),
            Rec = xa_sb_get_val(Name, Funs),
            Body = al_nth(3, Rec),
            Cost = case ((not maps:is_key(Name, Acc)) andalso
                (xa_o2_cc_get(Name, Counts) > 0) andalso
                is_number(al_nth(1, Rec)) andalso
                (al_nth(1, Rec) =< 8) andalso
                (is_list(Body) andalso Body =/= []) andalso
                al_null(al_cdr(Body)) andalso
                al_null(al_cdr(xa_uq_utbl_get(Name, Utbl)))) of
                true -> xa_o2_inline_ast_loop(Body, Name, Funs, 0, 0, 0);
                false -> nil
            end,
            xa_air_m4b_inline_thin_cands(
                al_cdr(Names),
                Funs,
                Counts,
                Utbl,
                Privs,
                case (al_truthy(Cost) andalso
                    (al_nth(1, Cost) =:= 0) andalso
                    (al_car(Cost) =< case al_truthy(xa_sb_has_p(Name, Privs)) of
                        true -> 28;
                        false -> 16
                    end)) of
                    true ->
                        al_put(Acc, Name, case al_truthy(xa_sb_has_p(Name, Privs)) of
                    true -> 0;
                    false -> -1
                end);
                    false -> Acc
                end
            )
    end.

%% Reuse the -O2 inliner's call-site cost estimate for private callees (count >= 1) and add the thin screen's entries
%% (0 for private, -1 for exported names). Dead-definition removal separately proves there are no references.
xa_air_m4b_inline_plan(Cmod) ->
    Locals = xa_cmod_xcmlocals(Cmod),
    Names = xa_cmod_xcmfunord(Cmod),
    Exports = xa_build_name_set(xa_cmod_xcmexports(Cmod), nil),
    Private = xa_air_m4b_inline_private(Names, Locals, Exports, nil),
    Funs = xa_cmod_xcmfuns(Cmod),
    Utbl = xa_cmod_utbl(Cmod),
    Counts = xa_o2_cc_defuns(Names, Funs, xa_o2_cc_scan(xa_cmod_xcmtops(Cmod), "", Funs, #{})),
    xa_air_m4b_inline_thin_cands(
        Names,
        Funs,
        Counts,
        Utbl,
        xa_build_name_set(Private, nil),
        case (Private =:= nil orelse Private =:= []) of
            true -> #{};
            false -> xa_air_m4b_inline_candidates(Private, Funs, Counts, Utbl, #{})
        end
    ).

%% Collect only private definitions which are not named in an explicit export list.
xa_air_m4b_inline_private(Names, Locals, Exports, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Name = al_car(Names),
            xa_air_m4b_inline_private(
                al_cdr(Names),
                Locals,
                Exports,
                case (al_truthy(xa_sb_get_val(Name, Locals)) andalso (not al_truthy(xa_sb_has_p(Name, Exports)))) of
                    true -> al_cons(Name, Acc);
                    false -> Acc
                end
            )
    end.

%% Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
xa_air_m4b_inline_safe_insts(Insts, I, N, Vt, Kinds) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            case (not ((Op =:= "h.catch.enter") orelse
                (Op =:= "h.catch.exit") orelse
                (Op =:= "h.arena.enter") orelse
                (Op =:= "h.arena.exit") orelse
                (Op =:= "h.clo.new") orelse
                (Op =:= "h.case") orelse
                (Op =:= "call.clo") orelse
                (Op =:= "h.mv.call") orelse
                ((Op =:= "call.rt") andalso
                    al_truthy(xa_air_v_fbip_rt_p(xa_air_v_callee_name(xa_air_inst_args(Ins))))))) of
                true ->
                    case (not al_truthy(xa_air_v_is_consuming_p(Ins))) of
                        true ->
                            case (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(Ins), "unique"))) of
                                true ->
                                    case (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(Ins), Vt))) of
                                        true ->
                                            case al_truthy(xa_air_m4b_inline_data_ok_p(xa_air_inst_args(Ins), Kinds)) of
                                                true ->
                                                    xa_air_m4b_inline_safe_insts(Insts, al_wrap((I + 1)), N, Vt, Kinds);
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
    end.

%% `xa-air-opt-h-inline-data-ok-p` that also admits a boxed `f64` literal (immutable shared data, as the single M4b data
%% list makes every label module-wide), so an `f64` kernel comparing against `0.0` stays inlinable.
% local
xa_air_m4b_inline_data_ok_p(Args, Kinds) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case ((xa_air_v_op_tag(al_car(Args)) =:= 'imm-data') andalso
            (maps:get(al_str(xa_air_v_op_arg1(al_car(Args))), Kinds, nil) =:= "f64")) of
            true -> xa_air_m4b_inline_data_ok_p(al_cdr(Args), Kinds);
            false -> case al_truthy(xa_air_opt_h_inline_data_ok_p([al_car(Args)], Kinds)) of
                true -> xa_air_m4b_inline_data_ok_p(al_cdr(Args), Kinds);
                false -> nil
            end
        end
    end.

%% Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
xa_air_m4b_inline_returning_block(Blk, Sigs, Nrets, Rets, Used, Next) ->
    Term = xa_air_blk_term(Blk),
    Args = xa_air_term_args(Term),
    Op = xa_air_term_op(Term),
    Sig = case (Op =:= "tailcall") of
        true -> xa_sb_get_val(xa_air_v_callee_name(Args), Sigs);
        false -> nil
    end,
    Tret = case (al_truthy(Sig) andalso (xa_list_len(Sig) > 5) andalso al_pairp(al_nth(5, Sig))) of
        true -> al_cdr(al_nth(5, Sig));
        false -> "val"
    end,
    case (not al_truthy(xa_air_v_tailcall_op_p(Op))) of
        true -> al_cons(Blk, Next);
        false -> case (al_truthy(Sig) andalso
            al_null(xa_air_term_attrs(Term)) andalso
            (al_nth(1, Sig) =:= Nrets) andalso
            (((Nrets =:= 1) andalso (Tret =:= al_car(Rets))) orelse
                ((Nrets > 1) andalso al_truthy(al_nth(4, Sig))))) of
            true -> Fr = xa_air_m4b_inline_results(Rets, Used, Next, nil),
            Dsts = al_car(Fr),
            C = xa_air_mk_inst(
                Dsts,
                "call",
                Args,
                xa_air_m4b_inline_call_facts(Sig, Nrets, Tret),
                xa_air_term_src(Term),
                case (Nrets > 1) of
                    true -> [["mv-exact", true]];
                    false -> nil
                end
            ),
            Insts = xa_air_blk_insts(Blk),
            Ni = xa_air_list_to_vec(lists:reverse(al_cons(C, xa_air_opt_vec_to_rev_list(Insts, 0, al_len(Insts), nil)))),
            Ret = xa_air_mk_term("ret", xa_air_m4b_inline_result_ops(Dsts, nil), xa_air_term_src(Term), nil),
            al_cons(xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    Ni,
    Ret,
    xa_air_blk_attrs(Blk)
), al_cdr(Fr));
            false -> nil
        end
    end.

%% The fact a normalized single-value `val` tail call's result carries: the one its target's single return guard proves
%% (as `xa-air-l-emit-call1` gives every direct call), so a join of an inlined chain keeps the result's `f64` kind.
% local
xa_air_m4b_inline_call_facts(Sig, Nrets, Tret) ->
    Rg = case ((Nrets =:= 1) andalso (Tret =:= "val")) of
        true -> al_nth(3, Sig);
        false -> nil
    end,
    F = case ((is_list(Rg) andalso Rg =/= []) andalso al_null(al_cdr(Rg))) of
        true -> xa_air_l_retguard_fact(al_car(Rg));
        false -> nil
    end,
    case (F =:= nil orelse F =:= []) of
        true -> nil;
        false -> [F]
    end.

%% Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
xa_air_m4b_inline_results(Rets, Used, Next, Acc) ->
    case (Rets =:= nil orelse Rets =:= []) of
        true -> al_cons(lists:reverse(Acc), Next);
        false ->
            Fr = xa_air_opt_fresh_var("inlret", Next, Used),
            xa_air_m4b_inline_results(al_cdr(Rets), Used, al_cdr(Fr), al_cons([al_car(Fr), al_car(Rets)], Acc))
    end.

%% Project SSA variables from a fixed-width result list.
xa_air_m4b_inline_result_ops(Dsts, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_m4b_inline_result_ops(al_cdr(Dsts), al_cons([var, al_car(al_car(Dsts))], Acc))
    end.

%% Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
xa_air_m4b_inline_callee_blocks(Blocks, I, N, Vt, Kinds, Sigs, Nrets, Rets, Next, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_at(Blocks, I),
            Ins = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            Op = xa_air_term_op(Term),
            case ((not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler"))) andalso
                al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(Blk), Vt)) andalso
                al_truthy(xa_air_m4b_inline_safe_insts(Ins, 0, al_len(Ins), Vt, Kinds)) andalso
                al_truthy(case (Op =:= "ret") of
                    true -> (al_null(xa_air_term_attrs(Term)) andalso (xa_list_len(xa_air_term_args(Term)) =:= Nrets));
                    false ->
                        case (Op =:= "jump") of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case (Op =:= "br") of
                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                    _ ->
                                        case (Op =:= "switch") of
                                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                            _ ->
                                                case (Op =:= "trap") of
                                                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                    _ ->
                                                        xa_air_v_tailcall_op_p(Op)
                                                end
                                        end
                                end
                        end
                end)) of
                true ->
                    R = xa_air_m4b_inline_returning_block(Blk, Sigs, Nrets, Rets, Vt, Next),
                    case al_truthy(R) of
                        true ->
                            xa_air_m4b_inline_callee_blocks(
                                Blocks,
                                al_wrap((I + 1)),
                                N,
                                Vt,
                                Kinds,
                                Sigs,
                                Nrets,
                                Rets,
                                al_cdr(R),
                                al_cons(al_car(R), Acc)
                            );
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks. A callee
%% must also pass xa-air-m4b-inline-capfree-p (`fmap` maps names to functions), so a clone never moves a capability.
xa_air_m4b_inline_air_candidates(Fns, Plan, Sigs, Kinds, Fmap, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Fns),
            Name = xa_air_fn_name(Fn),
            Sig = case maps:is_key(Name, Plan) of
                true -> xa_sb_get_val(Name, Sigs);
                false -> nil
            end,
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            Rets = xa_air_fn_rets(Fn),
            Nrets = case al_truthy(Sig) of
                true -> al_nth(1, Sig);
                false -> 0
            end,
            New = case (al_truthy(Sig) andalso
                (Nrets > 0) andalso
                (xa_list_len(Rets) =:= Nrets) andalso
                ((Nrets =:= 1) orelse al_truthy(al_nth(4, Sig))) andalso
                (Nb =< 16) andalso
                (xa_air_fn_caps(Fn) =:= 0) andalso
                (not al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(Fn))) andalso
                al_truthy(xa_air_opt_h_inline_acyclic_p(Blocks, xa_air_fn_blkidx(Fn))) andalso
                al_truthy(xa_air_m4b_inline_capfree_p(Fn, Fmap))) of
                true ->
                    xa_air_m4b_inline_callee_blocks(
                        Blocks,
                        0,
                        Nb,
                        xa_air_fn_valtbl(Fn),
                        Kinds,
                        Sigs,
                        Nrets,
                        Rets,
                        0,
                        nil
                    );
                false -> nil
            end,
            xa_air_m4b_inline_air_candidates(
                al_cdr(Fns),
                Plan,
                Sigs,
                Kinds,
                Fmap,
                case al_truthy(New) of
                    true -> al_put(Acc, Name, xa_air_opt_rebuild_fn(Fn, xa_air_list_to_vec(New)));
                    false -> Acc
                end
            )
    end.

%% True when `fn` is pure under an empty capability grant: the AIR verifier's capability walk (xa-air-v-caps-eff-blks,
%% zero caps, unprivileged) finds no `(cap ...)` / `(caps ...)` attribute, privileged op, unproven-pure dynamic call or
%% call of a function holding a capability (`fmap` maps names to functions). Inlining such a body into any caller,
%% under any `--caps` grant, adds no capability use to it.
% local
xa_air_m4b_inline_capfree_p(Fn, Fmap) ->
    Bs = xa_air_fn_blocks(Fn),
    al_null(al_cdr(xa_air_v_caps_eff_blks(Bs, 0, al_len(Bs), nil, 0, Fmap, xa_air_fn_name(Fn), 0, nil))).

%% The inline plan `acc` with the raw worker of each dual-entry function among `names` (the xa-air-l-dual-target of its
%% signature in `sigs`) given its wrapper's plan entry: every direct call of the function enters the worker, so the
%% inliner takes the worker there, and a call site it skips still passes `f64` arguments unboxed.
% local
xa_air_m4b_inline_plan_duals(Names, Sigs, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            W = xa_air_l_dual_target(xa_sb_get_val(al_car(Names), Sigs)),
            xa_air_m4b_inline_plan_duals(
                al_cdr(Names),
                Sigs,
                case is_list(W) of
                    true -> al_put(Acc, W, maps:get(al_car(Names), Acc, nil));
                    false -> Acc
                end
            )
    end.

%% Thin AIR budget: a normalized private `def-` inlinee of at most 20 instructions over at most 10 blocks (or an
%% exported cross-module thin callee of at most 8 instructions over at most 8 blocks).
% local
xa_air_m4b_thin_fits_p(Fn, PrivP) ->
    Blocks = xa_air_fn_blocks(Fn),
    ((al_len(Blocks) =< case al_truthy(PrivP) of
            true -> 10;
            false -> 8
        end) andalso
        (xa_air_opt_h_inline_count_insts_blks(Blocks, 0, al_len(Blocks), 0) =< case al_truthy(PrivP) of
            true -> 20;
            false -> 8
        end)).

%% Split the normalized candidates `cands` (names `names`): thin ones join the thin set and inline under the per-caller
%% thin cap, other ones stay only when the private screen picked them (plan count >= 1). Returns `(cands . thin)`.
% local
xa_air_m4b_inline_thin_split(Names, Cands, Plan, Acc, Thin) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Acc, Thin);
        false ->
            Nm = al_car(Names),
            Fn = maps:get(Nm, Cands, nil),
            Pv = maps:get(Nm, Plan, nil),
            Tp = xa_air_m4b_thin_fits_p(Fn, (is_number(Pv) andalso (Pv >= 0))),
            xa_air_m4b_inline_thin_split(
                al_cdr(Names),
                Cands,
                Plan,
                case (al_truthy(Tp) orelse (is_number(Pv) andalso (Pv > 0))) of
                    true -> al_put(Acc, Nm, Fn);
                    false -> Acc
                end,
                case al_truthy(Tp) of
                    true -> al_put(Thin, Nm, true);
                    false -> Thin
                end
            )
    end.

%% The entries of map `m` whose names `keep` holds.
% local
xa_air_m4b_inline_sub_map(Names, M, Keep, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false -> case maps:is_key(al_car(Names), Keep) of
            true -> xa_air_m4b_inline_sub_map(
                al_cdr(Names),
                M,
                Keep,
                al_put(Acc, al_car(Names), maps:get(al_car(Names), M, nil))
            );
            false -> xa_air_m4b_inline_sub_map(al_cdr(Names), M, Keep, Acc)
        end
    end.

%% Collapse thin-to-thin chains once, keeping an expanded body within the private (28/14) or exported (16/12) cap.
% local
xa_air_m4b_inline_thin_chain(Names, Cands, Thin, Tcands, Plan, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Names),
            Fn = maps:get(Nm, Cands, nil),
            Pv = maps:get(Nm, Plan, nil),
            PrivP = (is_number(Pv) andalso (Pv >= 0)),
            Nf = case maps:is_key(Nm, Thin) of
                true -> al_car(xa_air_m4b_inline_air_fns([Fn], Tcands, Thin, nil));
                false -> Fn
            end,
            Nbs = xa_air_fn_blocks(Nf),
            xa_air_m4b_inline_thin_chain(
                al_cdr(Names),
                Cands,
                Thin,
                Tcands,
                Plan,
                al_put(Acc, Nm, case ((not (Nf =:= Fn)) andalso
                    (al_len(Nbs) =< case al_truthy(PrivP) of
                        true -> 14;
                        false -> 12
                    end) andalso
                    (xa_air_opt_h_inline_count_insts_blks(Nbs, 0, al_len(Nbs), 0) =< case al_truthy(PrivP) of
                        true -> 28;
                        false -> 16
                    end)) of
                    true -> Nf;
                    false -> Fn
                end)
            )
    end.

%% Final candidate set for one compile: the private picks plus thin callees with their thin chains collapsed.
%% Returns `(cands . thin)`.
% local
xa_air_m4b_inline_final_cands(Cands0, Plan) ->
    Ct = xa_air_m4b_inline_thin_split(maps:keys(Cands0), Cands0, Plan, #{}, #{}),
    Cands = al_car(Ct),
    Thin = al_cdr(Ct),
    case (al_len(Thin) =:= 0) of
        true -> Ct;
        false ->
            al_cons(xa_air_m4b_inline_thin_chain(
    maps:keys(Cands),
    Cands,
    Thin,
    xa_air_m4b_inline_sub_map(maps:keys(Cands), Cands, Thin, #{}),
    Plan,
    #{}
), Thin)
    end.

%% Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
xa_air_m4b_inline_call_candidate(Ins, Caller, Candidates) ->
    Args = xa_air_inst_args(Ins),
    Name = case (xa_air_inst_op(Ins) =:= "call") of
        true -> xa_air_v_callee_name(Args);
        false -> nil
    end,
    Cand = case (al_truthy(Name) andalso (not (Name =:= xa_air_fn_name(Caller)))) of
        true -> maps:get(Name, Candidates, nil);
        false -> nil
    end,
    Attrs = xa_air_inst_attrs(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    Vt = xa_air_fn_valtbl(Caller),
    case (al_truthy(Cand) andalso
        ((Attrs =:= nil orelse Attrs =:= []) orelse (Attrs =:= [["mv-exact", true]])) andalso
        (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(Ins), "unique"))) andalso
        (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(Dsts, Vt))) andalso
        al_truthy(xa_air_opt_h_inline_dsts_match_p(Dsts, xa_air_fn_rets(Cand))) andalso
        al_truthy(xa_air_opt_h_inline_args_match_p(al_cdr(Args), xa_air_fn_params(Cand), Vt))) of
        true -> Cand;
        false -> nil
    end.

%% Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
%% `ctx` is `(vt cnt used-bnames b-cnt out n-private thin n-thin cold)`: at most 3 private and 16 thin sites per caller,
%% and no thin site in a cold block (`cold` marks the original block being scanned), where inlining buys nothing.
xa_air_m4b_inline_block(Ins, I, N, CurName, Params, Attrs, Term, Caller, Candidates, Acc, Ctx) ->
    case (I >= N) of
        true ->
            [
                al_cons(xa_air_mk_blk(0, CurName, Params, xa_air_list_to_vec(lists:reverse(Acc)), Term, Attrs), al_nth(4, Ctx)),
                al_nth(0, Ctx),
                al_nth(1, Ctx),
                al_nth(2, Ctx),
                al_nth(3, Ctx),
                al_nth(5, Ctx),
                al_nth(7, Ctx)
            ];
        false ->
            Site = al_at(Ins, I),
            Cand0 = xa_air_m4b_inline_call_candidate(Site, Caller, Candidates),
            ThinP = case al_truthy(Cand0) of
                true ->
                    maps:is_key(xa_air_fn_name(Cand0), al_nth(6, Ctx));
                false -> nil
            end,
            Cand = case (Cand0 =:= nil orelse Cand0 =:= []) of
                true -> nil;
                false -> case al_truthy(ThinP) of
                    true -> case ((al_nth(7, Ctx) < 16) andalso (not al_truthy(al_nth(8, Ctx)))) of
                        true -> Cand0;
                        false -> nil
                    end;
                    false -> case (al_nth(5, Ctx) < 3) of
                        true -> Cand0;
                        false -> nil
                    end
                end
            end,
            case (Cand =:= nil orelse Cand =:= []) of
                true ->
                    xa_air_m4b_inline_block(
                        Ins,
                        al_wrap((I + 1)),
                        N,
                        CurName,
                        Params,
                        Attrs,
                        Term,
                        Caller,
                        Candidates,
                        al_cons(Site, Acc),
                        Ctx
                    );
                false ->
                    Blocks = xa_air_fn_blocks(Cand),
                    Src = xa_air_inst_src(Site),
                    Abn = xa_air_opt_h_inline_alloc_bnames(Blocks, 0, al_len(Blocks), al_nth(2, Ctx), al_nth(3, Ctx), #{}),
                    Bmap = al_nth(2, Abn),
                    Post = xa_air_opt_fresh_var("inljoin", al_nth(1, Abn), al_nth(0, Abn)),
                    Entry = maps:get(xa_air_blk_name(al_at(Blocks, 0)), Bmap, nil),
                    Args = al_cdr(xa_air_inst_args(Site)),
                    Bp = xa_air_opt_h_inline_bind_params(
                        xa_air_fn_params(Cand),
                        Args,
                        Src,
                        al_nth(0, Ctx),
                        xa_air_fn_valtbl(Caller),
                        al_nth(1, Ctx),
                        #{},
                        Acc,
                        0
                    ),
                    Jmp = xa_air_mk_term("jump", [['blk-ref', Entry, nil]], Src, nil),
                    Pre = xa_air_mk_blk(0, CurName, Params, xa_air_list_to_vec(lists:reverse(al_nth(4, Bp))), Jmp, Attrs),
                    Crpo = al_car(xa_air_opt_blks_rpo(Blocks, xa_air_fn_blkidx(Cand))),
                    Cl = xa_air_opt_h_inline_clone_blks_rpo(
                        Crpo,
                        Blocks,
                        Bmap,
                        al_car(Post),
                        xa_dws_inl_ctx(Src, xa_air_fn_name(Cand), al_car(Post)),
                        al_nth(0, Bp),
                        al_nth(1, Bp),
                        al_nth(2, Bp),
                        al_nth(3, Bp),
                        0,
                        #{}
                    ),
                    Out = xa_air_m4b_inline_clones(al_nth(5, Cl), 0, al_nth(4, Cl), al_cons(Pre, al_nth(4, Ctx))),
                    PostParams = xa_air_m4b_inline_post_params(xa_air_inst_dsts(Site), xa_air_inst_facts(Site), nil),
                    Next = [
                        al_nth(0, Cl),
                        al_nth(2, Cl),
                        al_put(al_nth(0, Abn), al_car(Post), true),
                        al_cdr(Post),
                        Out,
                        case al_truthy(ThinP) of
                            true -> al_nth(5, Ctx);
                            false -> al_wrap((al_nth(5, Ctx) + 1))
                        end,
                        al_nth(6, Ctx),
                        case al_truthy(ThinP) of
                            true -> al_wrap((al_nth(7, Ctx) + 1));
                            false -> al_nth(7, Ctx)
                        end,
                        al_nth(8, Ctx)
                    ],
                    xa_air_m4b_inline_block(
                        Ins,
                        al_wrap((I + 1)),
                        N,
                        al_car(Post),
                        PostParams,
                        nil,
                        Term,
                        Caller,
                        Candidates,
                        nil,
                        Next
                    )
            end
    end.

%% Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
xa_air_m4b_inline_clones(Blks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xa_air_m4b_inline_clones(Blks, al_wrap((I + 1)), N, al_cons(maps:get(I, Blks, nil), Acc))
    end.

%% Bind the original call result names, including all MV slots, on the continuation block.
xa_air_m4b_inline_post_params(Dsts, Facts, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Dsts),
            xa_air_m4b_inline_post_params(
                al_cdr(Dsts),
                Facts,
                al_cons([xa_air_v_dst_name(D), xa_air_v_dst_type(D), Facts], Acc)
            )
    end.

%% Walk only original blocks and preserve the original function when no call was changed.
xa_air_m4b_inline_blocks(Blocks, I, N, Caller, Candidates, Ctx) ->
    case (I >= N) of
        true ->
            case ((al_nth(5, Ctx) =:= 0) andalso (al_nth(7, Ctx) =:= 0)) of
                true -> Caller;
                false -> xa_air_opt_rebuild_fn(Caller, xa_air_list_to_vec(lists:reverse(al_nth(4, Ctx))))
            end;
        false ->
            Blk = al_at(Blocks, I),
            Ins = xa_air_blk_insts(Blk),
            R = xa_air_m4b_inline_block(
                Ins,
                0,
                al_len(Ins),
                xa_air_blk_name(Blk),
                xa_air_blk_params(Blk),
                xa_air_blk_attrs(Blk),
                xa_air_blk_term(Blk),
                Caller,
                Candidates,
                nil,
                Ctx
            ),
            xa_air_m4b_inline_blocks(
                Blocks,
                al_wrap((I + 1)),
                N,
                Caller,
                Candidates,
                [
                    al_nth(1, R),
                    al_nth(2, R),
                    al_nth(3, R),
                    al_nth(4, R),
                    al_nth(0, R),
                    al_nth(5, R),
                    al_nth(6, Ctx),
                    al_nth(6, R),
                    case (al_wrap((I + 1)) < N) of
                        true ->
                            xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(Blocks, al_wrap((I + 1)))), "cold");
                        false -> nil
                    end
                ]
            )
    end.

%% Rewrite one caller with a small per-function expansion budget (`thin` names thin callees) and jump merging,
%% skipping callers with zero matching `call` sites before allocating block-name maps.
xa_air_m4b_inline_air_one(Fn, Candidates, Thin) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case ((Nb =< 0) orelse
        (not al_truthy(xa_air_opt_h_inline_has_site_p(Blocks, 0, Nb, Candidates, xa_air_fn_name(Fn))))) of
        true -> Fn;
        false ->
            Nf = xa_air_m4b_inline_blocks(
                Blocks,
                0,
                Nb,
                Fn,
                Candidates,
                [
                    xa_air_fn_valtbl(Fn),
                    0,
                    xa_air_opt_h_inline_seed_bnames(Blocks, 0, Nb, #{}),
                    0,
                    nil,
                    0,
                    Thin,
                    0,
                    xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(Blocks, 0)), "cold")
                ]
            ),
            case (Nf =:= Fn) of
                true -> Fn;
                false -> xa_air_m4b_merge_jumps(Nf)
            end
    end.

%% Rewrite callers with a small per-function expansion budget (`thin` names the thin callees), retaining original
%% exported definitions.
xa_air_m4b_inline_air_fns(Fns, Candidates, Thin, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_m4b_inline_air_fns(
                al_cdr(Fns),
                Candidates,
                Thin,
                al_cons(xa_air_m4b_inline_air_one(al_car(Fns), Candidates, Thin), Acc)
            )
    end.

%% Count each terminator edge into a block (`blk-ref`, also inside `sw-arm`) in `cnt`.
% local
xa_air_m4b_mj_count(Ops, Cnt) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Cnt;
        false -> case (al_pairp(al_car(Ops)) andalso (al_car(al_car(Ops)) =:= 'blk-ref')) of
            true -> O = maps:get(al_nth(1, al_car(Ops)), Cnt, nil),
            xa_air_m4b_mj_count(
                al_cdr(Ops),
                al_put(Cnt, al_nth(1, al_car(Ops)), case (O =:= nil orelse O =:= []) of
                    true -> 1;
                    false -> al_wrap((O + 1))
                end)
            );
            false -> case (al_pairp(al_car(Ops)) andalso (al_car(al_car(Ops)) =:= 'sw-arm')) of
                true -> xa_air_m4b_mj_count(al_cons(al_nth(2, al_car(Ops)), al_cdr(Ops)), Cnt);
                false -> xa_air_m4b_mj_count(al_cdr(Ops), Cnt)
            end
        end
    end.

%% True when an instruction of `insts` from `i` on opens or closes a catch or arena region or names a block (`h.case`).
% local
xa_air_m4b_mj_region_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(begin
            Op = al_str(xa_air_inst_op(al_at(Insts, I))),
            ((Op =:= "h.catch.enter") orelse
                (Op =:= "h.catch.exit") orelse
                (Op =:= "h.arena.enter") orelse
                (Op =:= "h.arena.exit") orelse
                (Op =:= "h.case"))
        end) of
            true -> true;
            false -> xa_air_m4b_mj_region_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% True when no instruction of `insts` from `i` on is pinned (`h.refine` or a flag-4 op): the AIR verifier keeps those
%% in the leading prefix of their own block, justified by its entry edge.
% local
xa_air_m4b_mj_unpinned_p(Insts, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            Op = xa_air_inst_op(al_at(Insts, I)),
            Info = xa_air_op_info(Op),
            ((Info =:= nil orelse Info =:= []) orelse
                (al_str(Op) =:= "h.refine") orelse
                (not ((xa_air_v_op_flags(Info) band 4) =:= 0)))
        end) of
            true -> nil;
            false -> xa_air_m4b_mj_unpinned_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% Predecessor-edge count of every block name, and whether some instruction opens a region or names a block (such a
%% function is left alone). Returns `(cnt . region)`.
% local
xa_air_m4b_mj_scan(Blocks, B, Nb, Cnt, Region) ->
    case (B >= Nb) of
        true -> al_cons(Cnt, Region);
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Insts = xa_air_blk_insts(Blk),
            xa_air_m4b_mj_scan(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                case (Term =:= nil orelse Term =:= []) of
                    true -> Cnt;
                    false -> xa_air_m4b_mj_count(xa_air_term_args(Term), Cnt)
                end,
                case Region of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xa_air_m4b_mj_region_p(Insts, 0, al_len(Insts))
                end
            )
    end.

%% True when every fact of `pfs` (a block parameter's facts) is `equal` to one of `afs` (its argument's facts).
% local
xa_air_m4b_mj_facts_in_p(Pfs, Afs) ->
    case (Pfs =:= nil orelse Pfs =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_m4b_mj_mem_p(al_car(Pfs), Afs)) of
            true -> xa_air_m4b_mj_facts_in_p(al_cdr(Pfs), Afs);
            false -> nil
        end
    end.

%% True when `x` is `equal` to an element of `xs`.
% local
xa_air_m4b_mj_mem_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xa_air_m4b_mj_mem_p(X, al_cdr(Xs))
        end
    end.

%% Facts value `nm` is known to carry: its value-table facts, plus the kind an `h.check` defining it proves (the check
%% traps otherwise), which AIR-H facts only record later.
% local
xa_air_m4b_mj_arg_facts(Nm, Vt, Blocks) ->
    Ve = xa_air_v_val_entry(Nm, Vt),
    Fs = al_nth(2, Ve),
    Ins = case ((is_list(Ve) andalso Ve =/= []) andalso
        (al_nth(5, Ve) =:= "h.check") andalso
        is_number(al_nth(3, Ve)) andalso
        is_number(al_nth(4, Ve))) of
        true -> al_at(xa_air_blk_insts(al_at(Blocks, al_nth(3, Ve))), al_nth(4, Ve));
        false -> nil
    end,
    A0 = case (Ins =:= nil orelse Ins =:= []) of
        true -> nil;
        false -> al_car(xa_air_inst_args(Ins))
    end,
    K = case ((is_list(A0) andalso A0 =/= []) andalso (xa_air_v_op_tag(A0) =:= 'imm-kind')) of
        true -> al_str(xa_air_v_op_arg1(A0));
        false -> nil
    end,
    case (K =:= nil orelse K =:= []) of
        true -> Fs;
        false -> case (K =:= "fix") of
            true -> al_cons("fix", Fs);
            false -> al_cons(["kind", K], Fs)
        end
    end.

%% Bind the parameters `ps` of a block being absorbed to its edge arguments `args` (resolved through the substitution
%% built so far) in `subst`; nil when an argument is not a variable or is not known (`xa-air-m4b-mj-arg-facts`) to carry
%% a fact its parameter carries, so no fact is ever lost.
% local
xa_air_m4b_mj_bind(Ps, Args, Vt, Blocks, Subst) ->
    A = case (is_list(Args) andalso Args =/= []) of
        true -> xa_air_opt_subst_resolve(al_car(Args), Subst, 0);
        false -> nil
    end,
    case ((Ps =:= nil orelse Ps =:= []) andalso (Args =:= nil orelse Args =:= [])) of
        true -> Subst;
        false -> case ((Ps =:= nil orelse Ps =:= []) orelse (Args =:= nil orelse Args =:= [])) of
            true -> nil;
            false -> case (not (xa_air_v_op_tag(A) =:= var)) of
                true -> nil;
                false -> case (not al_truthy(xa_air_m4b_mj_facts_in_p(
                    al_nth(2, al_car(Ps)),
                    xa_air_m4b_mj_arg_facts(xa_air_v_op_arg1(A), Vt, Blocks)
                ))) of
                    true -> nil;
                    false -> xa_air_m4b_mj_bind(al_cdr(Ps), al_cdr(Args), Vt, Blocks, al_put(Subst, al_nth(0, al_car(Ps)), A))
                end
            end
        end
    end.

%% Index of the block that terminator `term` of block `self` may absorb: the target of an unconditional `jump` that no
%% other edge enters, holding no pinned instruction, and neither the entry, a handler nor a loop header; else nil.
% local
xa_air_m4b_mj_target(Term, Self, Entry, Blocks, Blkidx, Cnt, Absorbed) ->
    Targs = case ((not (Term =:= nil orelse Term =:= [])) andalso (al_str(xa_air_term_op(Term)) =:= "jump")) of
        true -> xa_air_term_args(Term);
        false -> nil
    end,
    R = case ((is_list(Targs) andalso Targs =/= []) andalso
        al_null(al_cdr(Targs)) andalso
        al_pairp(al_car(Targs)) andalso
        (al_car(al_car(Targs)) =:= 'blk-ref')) of
        true -> al_car(Targs);
        false -> nil
    end,
    Nm = case (R =:= nil orelse R =:= []) of
        true -> nil;
        false -> al_nth(1, R)
    end,
    Ci = case (Nm =:= nil orelse Nm =:= []) of
        true -> nil;
        false -> maps:get(Nm, Blkidx, nil)
    end,
    C = case (Ci =:= nil orelse Ci =:= []) of
        true -> nil;
        false -> al_at(Blocks, Ci)
    end,
    case ((not (C =:= nil orelse C =:= [])) andalso
        (not (Nm =:= Self)) andalso
        (not (Nm =:= Entry)) andalso
        (maps:get(Nm, Cnt, nil) =:= 1) andalso
        (not maps:is_key(Ci, Absorbed)) andalso
        (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(C), "handler"))) andalso
        (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(C), "loop-header"))) andalso
        al_truthy(xa_air_m4b_mj_unpinned_p(xa_air_blk_insts(C), 0, al_len(xa_air_blk_insts(C))))) of
        true -> Ci;
        false -> nil
    end.

%% Absorb the chain of single-entry jump targets that follows block `self` (reversed instructions `insts-rev`, current
%% terminator `term`), at most `fuel` blocks. Returns `(insts-rev term absorbed subst)`.
% local
xa_air_m4b_mj_chain(Self, InstsRev, Term, Blocks, Blkidx, Entry, Cnt, Vt, Absorbed, Subst, Fuel) ->
    Ci = case (Fuel =< 0) of
        true -> nil;
        false -> xa_air_m4b_mj_target(Term, Self, Entry, Blocks, Blkidx, Cnt, Absorbed)
    end,
    C = case (Ci =:= nil orelse Ci =:= []) of
        true -> nil;
        false -> al_at(Blocks, Ci)
    end,
    S2 = case (C =:= nil orelse C =:= []) of
        true -> nil;
        false ->
            xa_air_m4b_mj_bind(
                xa_air_blk_params(C),
                al_nth(2, al_car(xa_air_term_args(Term))),
                Vt,
                Blocks,
                Subst
            )
    end,
    case (S2 =:= nil orelse S2 =:= []) of
        true -> [InstsRev, Term, Absorbed, Subst];
        false ->
            xa_air_m4b_mj_chain(
                Self,
                xa_air_opt_vec_to_rev_list(xa_air_blk_insts(C), 0, al_len(xa_air_blk_insts(C)), InstsRev),
                xa_air_blk_term(C),
                Blocks,
                Blkidx,
                Entry,
                Cnt,
                Vt,
                al_put(Absorbed, Ci, true),
                S2,
                al_wrap((Fuel - 1))
            )
    end.

%% Visit the blocks of `rpo` in order, each absorbing its chain (absorbed blocks are skipped; a block's only
%% predecessor precedes it in RPO). Returns `(rewritten-map absorbed subst)`.
% local
xa_air_m4b_mj_loop(Rpo, Blocks, Blkidx, Entry, Cnt, Vt, Out, Absorbed, Subst) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [Out, Absorbed, Subst];
        false -> case maps:is_key(al_car(Rpo), Absorbed) of
            true -> xa_air_m4b_mj_loop(al_cdr(Rpo), Blocks, Blkidx, Entry, Cnt, Vt, Out, Absorbed, Subst);
            false -> B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            R = xa_air_m4b_mj_chain(
                xa_air_blk_name(Blk),
                xa_air_opt_vec_to_rev_list(Insts, 0, al_len(Insts), nil),
                xa_air_blk_term(Blk),
                Blocks,
                Blkidx,
                Entry,
                Cnt,
                Vt,
                Absorbed,
                Subst,
                64
            ),
            xa_air_m4b_mj_loop(
                al_cdr(Rpo),
                Blocks,
                Blkidx,
                Entry,
                Cnt,
                Vt,
                case (al_nth(1, R) =:= xa_air_blk_term(Blk)) of
                    true -> Out;
                    false ->
                        al_put(Out, B, xa_air_mk_blk(
                    B,
                    xa_air_blk_name(Blk),
                    xa_air_blk_params(Blk),
                    xa_air_list_to_vec(lists:reverse(al_nth(0, R))),
                    al_nth(1, R),
                    xa_air_blk_attrs(Blk)
                ))
                end,
                al_nth(2, R),
                al_nth(3, R)
            )
        end
    end.

%% Blocks `b`..`nb`-1 with the rewritten ones of `out`, dropping the absorbed ones.
% local
xa_air_m4b_mj_keep(Blocks, B, Nb, Out, Absorbed, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false -> case maps:is_key(B, Absorbed) of
            true -> xa_air_m4b_mj_keep(Blocks, al_wrap((B + 1)), Nb, Out, Absorbed, Acc);
            false -> xa_air_m4b_mj_keep(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Out,
                Absorbed,
                al_cons(begin
                    O = maps:get(B, Out, nil),
                    case (O =:= nil orelse O =:= []) of
                        true -> al_at(Blocks, B);
                        false -> O
                    end
                end, Acc)
            )
        end
    end.

%% In a function the M4b inliner rewrote, merge every block that a single unconditional `jump` enters into the block
%% ending in that jump, binding its parameters to the edge arguments. Inlining splits the caller around each clone; this
%% removes the split, the clone's entry-to-body hand-off and a single-return continuation, so the f64 join analysis
%% (`xa-air-h2l-fp-select`) sees no single-entry parameter that would keep an inlined helper's float boxed. A function
%% with a catch, arena or `h.case` region is left unchanged.
% local
xa_air_m4b_merge_jumps(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    Blkidx = xa_air_fn_blkidx(Fn),
    Sc = xa_air_m4b_mj_scan(Blocks, 0, Nb, #{}, nil),
    R = case al_truthy(al_cdr(Sc)) of
        true -> [nil, #{}, nil];
        false ->
            xa_air_m4b_mj_loop(
                al_car(xa_air_opt_blks_rpo(Blocks, Blkidx)),
                Blocks,
                Blkidx,
                xa_air_blk_name(al_at(Blocks, 0)),
                al_car(Sc),
                xa_air_fn_valtbl(Fn),
                #{},
                #{},
                #{}
            )
    end,
    case (al_len(al_nth(1, R)) =:= 0) of
        true -> Fn;
        false ->
            Kept = xa_air_m4b_mj_keep(Blocks, 0, Nb, al_nth(0, R), al_nth(1, R), nil),
            xa_air_opt_rebuild_fn(Fn, xa_air_opt_apply_subst_blks(Kept, 0, al_len(Kept), al_nth(2, R), nil))
    end.

%% Direct-spine AST node weight walker skipping atoms and single-tail pushes, capping at `lim`.
% local
% -spec xa_air_expr_weight_walk(any(), any(), integer(), integer()) -> integer().
xa_air_expr_weight_walk(X, Stk, W, Lim) ->
    case (W >= Lim) of
        true -> W;
        false -> case (is_list(X) andalso X =/= []) of
            true -> Hd = al_car(X),
            Tl = al_cdr(X),
            case (Hd =:= quote) of
                true -> W2 = al_wrap((W + 2)),
                case ((W2 >= Lim) orelse (Stk =:= nil orelse Stk =:= [])) of
                    true -> W2;
                    false -> xa_air_expr_weight_walk(al_car(Stk), al_cdr(Stk), W2, Lim)
                end;
                false -> case (is_list(Hd) andalso Hd =/= []) of
                    true -> xa_air_expr_weight_walk(
                        Hd,
                        case (is_list(Tl) andalso Tl =/= []) of
                            true -> al_cons(Tl, Stk);
                            false -> Stk
                        end,
                        al_wrap((W + 1)),
                        Lim
                    );
                    false -> case (is_list(Tl) andalso Tl =/= []) of
                        true -> xa_air_expr_weight_walk(Tl, Stk, al_wrap((W + 1)), Lim);
                        false -> case (Stk =:= nil orelse Stk =:= []) of
                            true -> al_wrap((W + 1));
                            false -> xa_air_expr_weight_walk(al_car(Stk), al_cdr(Stk), al_wrap((W + 1)), Lim)
                        end
                    end
                end
            end;
            false -> case (Stk =:= nil orelse Stk =:= []) of
                true -> W;
                false -> xa_air_expr_weight_walk(al_car(Stk), al_cdr(Stk), W, Lim)
            end
        end
    end.

%% Estimate unquoted AST node weight of an expression, skipping inside `(quote ...)` and capping at `lim`.
xa_air_expr_weight_loop(Stk, W, Lim) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (W >= Lim)) of
        true -> W;
        false -> xa_air_expr_weight_walk(al_car(Stk), al_cdr(Stk), W, Lim)
    end.

%% Compute unquoted AST compilation weight for a scanned definition record `(fname params retcnt caps body ...)`.
xa_air_def_weight(D) ->
    xa_air_expr_weight_loop([al_nth(4, D)], 1, 2500).

%% Sum AIR block instruction counts across a function's block vector to weight parallel compilation chunks.
xa_air_hfn_blks_weight(Blks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_hfn_blks_weight(
                Blks,
                al_wrap((I + 1)),
                N,
                al_wrap((Acc + al_wrap((2 + al_len(xa_air_blk_insts(al_at(Blks, I)))))))
            )
    end.

%% Compute total AIR instruction weight for an already-lowered AIR-H function (or `'ptw-l` pre-lowered entry).
xa_air_hfn_weight(Afn) ->
    Blks = xa_air_fn_blocks(
        case (al_car(Afn) =:= 'ptw-l') of
            true -> al_cdr(Afn);
            false -> Afn
        end
    ),
    xa_air_hfn_blks_weight(Blks, 0, al_len(Blks), 1).

%% Sum total AIR-H instruction counts across a list of lowered functions for O(n) inline size guarding.
xa_air_m4b_count_fns_insts(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false -> xa_air_m4b_count_fns_insts(al_cdr(Fns), al_wrap((Acc + xa_air_hfn_weight(al_car(Fns)))))
    end.

%% Stable descending merge of two `(weight . item)` lists sorted by non-increasing fixnum weight.
xa_air_wmerge_desc(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_rev_prepend(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_rev_prepend(Acc, A);
            false -> case (al_car(al_car(A)) >= al_car(al_car(B))) of
                true -> xa_air_wmerge_desc(al_cdr(A), B, al_cons(al_car(A), Acc));
                false -> xa_air_wmerge_desc(A, al_cdr(B), al_cons(al_car(B), Acc))
            end
        end
    end.

%% Merge adjacent pairs of descending sorted runs into a single pass of bottom-up merge sort.
xa_air_wmerge_pass_desc(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse(al_cons(al_car(Runs), Acc));
            false -> xa_air_wmerge_pass_desc(
                al_cdr(al_cdr(Runs)),
                al_cons(xa_air_wmerge_desc(al_car(Runs), al_nth(1, Runs), nil), Acc)
            )
        end
    end.

%% Split `(weight . item)` pairs into maximal non-increasing runs for bottom-up natural merge sort.
xa_air_wruns_desc(Xs, CurRev, Runs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(case (CurRev =:= nil orelse CurRev =:= []) of
    true -> Runs;
    false -> al_cons(lists:reverse(CurRev), Runs)
end);
        false -> case ((CurRev =:= nil orelse CurRev =:= []) orelse (al_car(al_car(CurRev)) >= al_car(al_car(Xs)))) of
            true -> xa_air_wruns_desc(al_cdr(Xs), al_cons(al_car(Xs), CurRev), Runs);
            false -> xa_air_wruns_desc(al_cdr(Xs), [al_car(Xs)], al_cons(lists:reverse(CurRev), Runs))
        end
    end.

%% Repeatedly merge descending run lists until a single globally sorted list remains.
xa_air_wmsort_runs_desc(Runs) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xa_air_wmsort_runs_desc(xa_air_wmerge_pass_desc(Runs, nil))
        end
    end.

%% Deterministically sort `(weight . item)` pairs by non-increasing fixnum weight (preserving input order on ties).
xa_air_wsort_desc(Xs) ->
    xa_air_wmsort_runs_desc(xa_air_wruns_desc(Xs, nil, nil)).

%% Attach unquoted AST weights to scanned defs in module order.
xa_air_weight_defs_loop(Defs, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Defs),
            xa_air_weight_defs_loop(al_cdr(Defs), al_cons(al_cons(xa_air_def_weight(D), D), Acc))
    end.

%% Attach AIR instruction weights to lowered AIR-H functions in module order.
xa_air_weight_hfns_loop(Hfns, Acc) ->
    case (Hfns =:= nil orelse Hfns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Hfns),
            xa_air_weight_hfns_loop(al_cdr(Hfns), al_cons(al_cons(xa_air_hfn_weight(F), F), Acc))
    end.

%% Maps each pre-certification function name to its original weight so LPT chunking preserves exact baseline layout.
% local
% !unique: Acc: !map, -> !map
% -spec xa_air_hfn_weight_map(any(), map()) -> map().
xa_air_hfn_weight_map(Hfns, Acc) ->
    case (Hfns =:= nil orelse Hfns =:= []) of
        true -> Acc;
        false ->
            F = al_car(Hfns),
            xa_air_hfn_weight_map(al_cdr(Hfns), al_put(Acc, xa_air_fn_name(F), xa_air_hfn_weight(F)))
    end.

%% Pairs each function in `hfns` with its pre-certification weight from `wmap` (falling back to current weight).
% local
xa_air_weight_hfns_orig_loop(Hfns, Wmap, Acc) ->
    case (Hfns =:= nil orelse Hfns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Hfns),
            Af = case (al_car(F) =:= 'ptw-l') of
                true -> al_cdr(F);
                false -> F
            end,
            W0 = maps:get(xa_air_fn_name(Af), Wmap, nil),
            xa_air_weight_hfns_orig_loop(
                al_cdr(Hfns),
                Wmap,
                al_cons(al_cons(case (W0 =:= nil orelse W0 =:= []) of
                    true -> xa_air_hfn_weight(Af);
                    false -> W0
                end, F), Acc)
            )
    end.

%% Find the bucket index in `[0, k)` with minimum current load (breaking ties by smallest index).
xa_air_lpt_min_idx(Loads, I, K, BestI, BestV) ->
    case (I >= K) of
        true -> BestI;
        false ->
            V = al_at(Loads, I),
            case (V < BestV) of
                true -> xa_air_lpt_min_idx(Loads, al_wrap((I + 1)), K, I, V);
                false -> xa_air_lpt_min_idx(Loads, al_wrap((I + 1)), K, BestI, BestV)
            end
    end.

%% Greedily assign descending weighted items to the lightest of `k` buckets (deterministic LPT scheduling).
xa_air_lpt_assign(Witems, Loads, Bmap, K) ->
    case (Witems =:= nil orelse Witems =:= []) of
        true -> al_cons(Loads, Bmap);
        false ->
            Wi = al_car(Witems),
            W = al_car(Wi),
            It = al_cdr(Wi),
            Bi = xa_air_lpt_min_idx(Loads, 1, K, 0, al_at(Loads, 0)),
            Nloads = i64_vec_set(Loads, Bi, al_wrap((al_at(Loads, Bi) + W))),
            Cur = xa_sb_get_val(Bi, Bmap),
            Nbmap = xa_sb_put(Bi, al_cons(It, Cur), Bmap),
            xa_air_lpt_assign(al_cdr(Witems), Nloads, Nbmap, K)
    end.

%% Collect non-empty LPT buckets as `(load . forward-items)` pairs for heaviest-first work-stealing ordering.
xa_air_lpt_collect(Loads, Bmap, I, K, Acc) ->
    case (I >= K) of
        true -> lists:reverse(Acc);
        false ->
            Rev = xa_sb_get_val(I, Bmap),
            case (Rev =:= nil orelse Rev =:= []) of
                true -> xa_air_lpt_collect(Loads, Bmap, al_wrap((I + 1)), K, Acc);
                false ->
                    xa_air_lpt_collect(
                        Loads,
                        Bmap,
                        al_wrap((I + 1)),
                        K,
                        al_cons(al_cons(al_at(Loads, I), lists:reverse(Rev)), Acc)
                    )
            end
    end.

%% Strip total-load keys from sorted LPT buckets to produce the final chunk list (heaviest chunk first).
xa_air_lpt_strip_loads(Wbuckets, Acc) ->
    case (Wbuckets =:= nil orelse Wbuckets =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_lpt_strip_loads(al_cdr(Wbuckets), al_cons(al_cdr(al_car(Wbuckets)), Acc))
    end.

%% Partition weighted items into up to `nchunks` deterministic LPT buckets ordered heaviest-first for `pmap-vec`.
xa_air_lpt_partition(Witems, Nchunks) ->
    case (Witems =:= nil orelse Witems =:= []) of
        true -> nil;
        false ->
            N = xa_list_len(Witems),
            K = case (N < Nchunks) of
                true -> N;
                false -> Nchunks
            end,
            Sorted = xa_air_wsort_desc(Witems),
            Res = xa_air_lpt_assign(Sorted, al_vec(lists:duplicate(K, 0)), #{}, K),
            RawB = xa_air_lpt_collect(al_car(Res), al_cdr(Res), 0, K, nil),
            xa_air_lpt_strip_loads(xa_air_wsort_desc(RawB), nil)
    end.

%% Choose deterministic user chunk count fitting per-chunk allocations inside the 16 MiB worker nursery.
xa_air_choose_nchunks(N, UnifiedJitP) ->
    case (N >= 256) of
        true -> 16;
        false -> case (N >= 48) of
            true -> case al_truthy(UnifiedJitP) of
                true -> 11;
                false -> 12
            end;
            false -> case al_truthy(UnifiedJitP) of
                true -> 7;
                false -> 8
            end
        end
    end.

%% Lower a list of scanned definitions to AIR-H, using LPT-balanced parallel chunks from 64 defs on.
xa_air_m4b_lower_defs_par(Defs, Sigs, TopFn, PureClo) ->
    N = xa_list_len(Defs),
    case (N >= 64) of
        true ->
            K = case (N >= 160) of
                true -> 16;
                false -> 8
            end,
            Chunks = xa_air_lpt_partition(xa_air_weight_defs_loop(Defs, nil), K),
            Tasks = xa_air_mk_lower_tasks(Chunks, 0, Sigs, TopFn, PureClo, nil),
            xa_air_merge_lower_chunks(pmap_vec('xa-air-par-lower-chunk', Tasks), 0, nil, nil);
        false ->
            R = xa_air_par_lower_chunk([0, Defs, Sigs, TopFn, PureClo]),
            case al_truthy(xa_air_err_p(R)) of
                true -> error(al_cdr(R));
                false -> al_cdr(R)
            end
    end.

%% Pack LPT def chunks into a vector of `xa-air-par-lower-chunk` tasks with disjoint data-label base IDs.
xa_air_mk_lower_tasks(Chunks, Idx, Sigs, TopFn, PureClo, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_mk_lower_tasks(
                al_cdr(Chunks),
                al_wrap((Idx + 1)),
                Sigs,
                TopFn,
                PureClo,
                al_cons([(al_wrap((Idx + 1)) * 1000000), al_car(Chunks), Sigs, TopFn, PureClo], Acc)
            )
    end.

%% Prove a private definition has no remaining direct call, tail call, or closure reference.
xa_air_m4b_inline_live_name(Op, Args, Candidates, Live) ->
    case (al_truthy(xa_air_v_call_op_p(Op)) orelse (Op =:= "h.clo.new")) of
        true ->
            Name = xa_air_v_callee_name(Args),
            case maps:is_key(Name, Candidates) of
                true -> al_put(Live, Name, true);
                false -> Live
            end;
        false -> Live
    end.

%% Accumulate candidate references in one lowered instruction vector.
xa_air_m4b_inline_live_insts(Ins, I, N, Candidates, Live) ->
    case (I >= N) of
        true -> Live;
        false ->
            In = al_at(Ins, I),
            xa_air_m4b_inline_live_insts(
                Ins,
                al_wrap((I + 1)),
                N,
                Candidates,
                xa_air_m4b_inline_live_name(xa_air_inst_op(In), xa_air_inst_args(In), Candidates, Live)
            )
    end.

%% Include terminators so a surviving tail call keeps its target and closure metadata.
xa_air_m4b_inline_live_blocks(Blocks, I, N, Candidates, Live) ->
    case (I >= N) of
        true -> Live;
        false ->
            B = al_at(Blocks, I),
            Ins = xa_air_blk_insts(B),
            Term = xa_air_blk_term(B),
            Next = xa_air_m4b_inline_live_name(xa_air_term_op(Term), xa_air_term_args(Term), Candidates, Live),
            xa_air_m4b_inline_live_blocks(
                Blocks,
                al_wrap((I + 1)),
                N,
                Candidates,
                xa_air_m4b_inline_live_insts(Ins, 0, al_len(Ins), Candidates, Next)
            )
    end.

%% Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
xa_air_m4b_inline_live_fns(Fns, Candidates, Live) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Live;
        false ->
            Blocks = xa_air_fn_blocks(al_car(Fns)),
            xa_air_m4b_inline_live_fns(
                al_cdr(Fns),
                Candidates,
                xa_air_m4b_inline_live_blocks(Blocks, 0, al_len(Blocks), Candidates, Live)
            )
    end.

%% Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
xa_air_m4b_inline_shake_fns(Fns, Candidates, Live, Dead, Kept) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(lists:reverse(Kept), Dead);
        false ->
            Fn = al_car(Fns),
            Name = xa_air_fn_name(Fn),
            case (maps:is_key(Name, Candidates) andalso
                (not maps:is_key(Name, Live)) andalso
                (not al_truthy(xa_fp_std_hook_p(Name))) andalso
                (not al_truthy(xa_air_rt_jit_fn_name_p(Name)))) of
                true -> xa_air_m4b_inline_shake_fns(al_cdr(Fns), Candidates, Live, al_put(Dead, Name, true), Kept);
                false -> xa_air_m4b_inline_shake_fns(al_cdr(Fns), Candidates, Live, Dead, al_cons(Fn, Kept))
            end
    end.

%% Drop closure and backtrace data for the private definitions removed from codegen.
xa_air_m4b_inline_keep_ord(Names, Dead, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_m4b_inline_keep_ord(
                al_cdr(Names),
                Dead,
                case maps:is_key(al_car(Names), Dead) of
                    true -> Acc;
                    false -> al_cons(al_car(Names), Acc)
                end
            )
    end.

%% Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
xa_air_m4b_worker_cmod(Mod, Prof) ->
    make_xa_cmod(
        nil,
        nil,
        xa_cmod_xcmid(Mod),
        case al_truthy(Prof) of
            true -> xa_cmod_xcmfuns(Mod);
            false -> nil
        end,
        nil,
        nil,
        nil,
        nil,
        nil,
        xa_cmod_xcmsyms(Mod),
        nil,
        xa_cmod_xcmstrs(Mod),
        nil,
        xa_cmod_xcmbigs(Mod),
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        xa_cmod_xcmprof(Mod),
        xa_cmod_xcmobjpfx(Mod),
        xa_cmod_xcmpure(Mod),
        xa_cmod_o2_p(Mod),
        xa_cmod_xcmqlbls(Mod),
        xa_cmod_xcmdbg(Mod)
    ).

%% Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
%% registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
xa_air_m4b_par_fused_chunk(Task) ->
    K = al_nth(0, Task),
    BaseId = al_nth(1, Task),
    BaseDid = al_nth(2, Task),
    ChunkDefs = al_nth(3, Task),
    Cmodp = al_nth(4, Task),
    FnSigs = al_nth(5, Task),
    FlmIn = al_nth(6, Task),
    FnLblMap0 = case ((not (FlmIn =:= nil orelse FlmIn =:= [])) andalso maps:is_key('xa-fpx-preconditions', FlmIn)) of
        true -> FlmIn;
        false -> xa_be_x64_fpx_label_map(FlmIn)
    end,
    TopFn = al_nth(7, Task),
    Wopts = al_nth(8, Task),
    InitJitP = al_nth(0, Wopts),
    Prof = al_nth(1, Wopts),
    InlineP = al_nth(2, Wopts),
    PureClo = al_nth(3, Wopts),
    Wt4 = al_cdr(al_cdr(al_cdr(al_cdr(Wopts)))),
    HoistBclo = case (is_list(Wt4) andalso Wt4 =/= []) of
        true -> al_car(Wt4);
        false -> nil
    end,
    HoistTgt = case ((is_list(Wt4) andalso Wt4 =/= []) andalso al_pairp(al_cdr(Wt4))) of
        true -> al_car(al_cdr(Wt4));
        false -> nil
    end,
    St0 = xa_air_l_mk_st(FnSigs, #{}, nil, BaseDid),
    St0a = xa_air_l_st_set_opts(St0, PureClo, nil, nil, TopFn),
    Lr = xa_air_l_lower_defs_loop(ChunkDefs, St0a, nil),
    case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false ->
            Hfuncs = al_car(al_cdr(Lr)),
            ChunkData = al_cdr(al_cdr(Lr)),
            DataMap = xa_air_build_data_map_loop(ChunkData, #{}),
            DataKinds = xa_air_h2l_build_data_kinds(ChunkData, #{}),
            Hfuncs1 = case al_truthy(InlineP) of
                true -> xa_air_opt_h_known_clo_local(Hfuncs);
                false -> Hfuncs
            end,
            Objpfx = xa_cat3("_c", al_str(K), "_"),
            FnLblMap = xa_air_reg_lifted_lams_pfx_loop(Hfuncs1, FnLblMap0, Objpfx, 0),
            M0 = xa_cmod_upd(
                Cmodp,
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
                xa_air_emit_lam_clos_loop(Hfuncs1, FnLblMap, TopFn, FnLblMap0, nil),
                ':dbg',
                xa_dws_dbg_worker(xa_cmod_xcmdbg(Cmodp), BaseId)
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
            Res = xa_air_m4b_par_fused_chunk_loop(
                Hfuncs1,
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
                nil
            ),
            Mf = al_nth(0, Res),
            Csst = al_nth(1, Res),
            Sdefs = al_nth(2, Res),
            Jit0 = al_nth(3, Res),
            Bseen0 = al_nth(4, Res),
            Bacc0 = al_nth(5, Res),
            RtRefs = al_nth(6, Res),
            B1 = case (al_truthy(Jit0) orelse (ChunkData =:= nil orelse ChunkData =:= [])) of
                true -> al_cons(Bseen0, Bacc0);
                false -> xa_air_rt_scan_sexp_bclos(ChunkData, BcloTbl, Bseen0, Bacc0)
            end,
            Mfd = xa_cmod_xcmdata(Mf),
            Mfq = xa_cmod_xcmquos(Mf),
            B2 = case (al_truthy(Jit0) orelse (Mfd =:= nil orelse Mfd =:= [])) of
                true -> B1;
                false -> xa_air_rt_scan_sexp_bclos(Mfd, BcloTbl, al_car(B1), al_cdr(B1))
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
            ]
    end.

%% Sum cons-cell counts of all static quote images (`>= xa-qs-min-cells` cells) in `(qid . qv)` list `quos`.
% local
xa_air_m4b_qs_cells_sum(Quos, Acc) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> Acc;
        false ->
            Qv = al_cdr(al_car(Quos)),
            N = case (is_list(Qv) andalso Qv =/= []) of
                true -> xa_qs_cells_loop([Qv], 0);
                false -> -1
            end,
            xa_air_m4b_qs_cells_sum(
                al_cdr(Quos),
                case (N >= xa_qs_min_cells()) of
                    true -> al_wrap((Acc + N));
                    false -> Acc
                end
            )
    end.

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

%% Checked twin of `xa-compile-air-m4b-cmod-elf-chk`: the same `-O2` inline plan and inlining decisions, then one
%% sequential finish that verifies the optimized user AIR and every function's backend IR before emission.
% !caps: (!jit !try)
xa_air_m4b_verified_cmod_elf(Cmod, Prof) ->
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod), 0),
    NoInl = xa_air_m4b_no_inline_p(Cmod, Prof),
    InlineP = case al_truthy(xa_cmod_o2_p(Cmod)) of
        true ->
            ((not al_truthy(xa_cmod_sandbox_p(Cmod))) andalso (NoInl =:= nil orelse NoInl =:= []));
        false -> nil
    end,
    Plan = case al_truthy(InlineP) of
        true -> xa_air_m4b_inline_plan(Cmod);
        false -> #{}
    end,
    case (al_len(Plan) > 0) of
        true ->
            Pk = xa_air_m4b_o2_inline_pick(Cmod, Plan, TopFn),
            xa_air_m4b_finish_hmod_ir(
                al_nth(0, Pk),
                TopFn,
                nil,
                nil,
                true,
                xa_air_mk_mod("module", al_nth(2, Pk), al_nth(1, Pk), ["target-independent"]),
                true
            );
        false ->
            Lr = xa_air_l_lower_mod_cmod_opts(Cmod, TopFn, ["module", true, nil]),
            Hmod = case al_truthy(xa_air_err_p(Lr)) of
                true -> error(al_cdr(Lr));
                false -> al_cdr(Lr)
            end,
            xa_air_m4b_finish_hmod_ir(Cmod, TopFn, Prof, InlineP, NoInl, Hmod, true)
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
    Res = xa_air_m4b_par_fused_chunk_loop(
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
        KdCtx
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
        false -> fun xa_air_m4b_par_fused_chunk/1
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
    Wcr = xa_air_wproof_certify_fns_opt(Hfuncs, xa_air_h2l_build_data_kinds(ModData, #{})),
    DataKinds = al_cdr(Wcr),
    KdCtx = xa_air_opt_kd_collect_seeds(al_car(Wcr), ModData),
    Ptw = case (Prof =:= nil orelse Prof =:= []) of
        true -> xa_air_pwf_ptw_par_prep(al_car(Wcr), DataKinds, ModData, FnLblMap0);
        false -> [al_car(Wcr), nil, nil]
    end,
    RegFns = case al_null(al_nth(2, Ptw)) of
        true -> Hfuncs;
        false -> xa_append_fast(Hfuncs, al_nth(2, Ptw))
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
    Hjit = xa_air_m4b_hfuncs_jit_p(Hfuncs),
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
        false -> xa_air_weight_hfns_orig_loop(UHfns, xa_air_hfn_weight_map(Hfuncs, #{}), nil)
    end,
    UChunks = xa_air_lpt_partition(UWeighted, Nchunks),
    KUser = xa_list_len(UChunks),
    Target = xa_air_ra_target_x64(),
    Wopts = [PreJitP, Prof, BcloTbl, Target, KdCtx],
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

%% `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
%% the parallel codegen wave, or before codegen on the sequential paths. A `--caps` build inlines like any other: the
%% frontend has already checked the whole program against its grant, and every inlinee is capability-free
%% (xa-air-m4b-inline-capfree-p); only the sandbox (whose step budget counts calls) keeps its calls.
% !caps: (!jit !try)
xa_compile_air_m4b_cmod_elf_chk(Cmod, Prof, Chk) ->
    Enabled = case al_truthy(xa_cmod_o2_p(Cmod)) of
        true ->
            ((not al_truthy(xa_cmod_sandbox_p(Cmod))) andalso
                (not al_truthy(xa_air_m4b_no_inline_p(Cmod, Prof))));
        false -> nil
    end,
    Plan = case al_truthy(Enabled) of
        true -> xa_air_m4b_inline_plan(Cmod);
        false -> #{}
    end,
    case (al_len(Plan) > 0) of
        true -> xa_air_m4b_o2_inline_single_pass(Cmod, Plan, Chk);
        false -> xa_compile_air_m4b_cmod_elf_plan(Cmod, Prof, Chk)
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
                Wopts = [PreJitP, Prof, InlineP, xa_air_l_cmod_pure_clo_p(Cmod0, true), BcloTbl, Target],
                Nchunks = xa_air_choose_nchunks(xa_list_len(Defs), PreJitP),
                UChunks = xa_air_lpt_partition(xa_air_weight_defs_loop(Defs, nil), Nchunks),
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
                        UTasks_1 = xa_air_m4b_mk_def_tasks(UChunks, 0, Id0, Cmodw, FnSigs, FnLblMap0, TopFn, Wopts, nil, nil),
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

